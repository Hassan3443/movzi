import fs from 'node:fs';
import path from 'node:path';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { OPS_PHONE, auth, login, makeApp, type Harness } from './helpers.js';

/**
 * Hassan's Part 1.5: a driver must never be approved without the documents.
 *
 * The gate that existed refused to approve a paper the reviewer had not opened, but it
 * read the list of papers off the submission itself - so a submission carrying nothing
 * had nothing missing, and approved. These tests ask the question from the requirement
 * side: five papers, each present, owned, readable and reviewed.
 */
let h: Harness;
let ops: string;

const PAPERS = ['idFront', 'idBack', 'licence', 'vehicleRegistration', 'vehiclePhoto'] as const;
const COLUMN: Record<string, string> = {
  idFront: 'id_front',
  idBack: 'id_back',
  licence: 'licence',
  vehicleRegistration: 'vehicle_registration',
  vehiclePhoto: 'vehicle_photo',
};

let seq = 0;

/** A driver with no history, and a submission shaped exactly as the test needs. */
function makeDriver(opts: { papers?: Partial<Record<(typeof PAPERS)[number], string | null>>; documents?: string | null } = {}) {
  seq += 1;
  const id = `usr_drv_gate${seq}`;
  const phone = `+2099${String(seq).padStart(7, '0')}`;
  h.db
    .prepare(
      `INSERT INTO users (id, phone, name, role, company_name, is_b2b, created_at)
       VALUES (?, ?, ?, 'driver', NULL, 0, ?)`,
    )
    .run(id, phone, `Gate Driver ${seq}`, new Date().toISOString());
  h.db
    .prepare(
      `INSERT INTO drivers (user_id, vehicle_code, plate, kyc_status, kyc_reason, available, zone_id, fleet_id,
         rating_sum, rating_count, created_at)
       VALUES (?, 'V2', 'س ط ع 1234', 'submitted', NULL, 0, 'zn_nasr_city', NULL, 0, 0, ?)`,
    )
    .run(id, new Date().toISOString());
  const cols: Record<string, string | null> = {
    id_front: opts.papers?.idFront ?? null,
    id_back: opts.papers?.idBack ?? null,
    licence: opts.papers?.licence ?? null,
    vehicle_registration: opts.papers?.vehicleRegistration ?? null,
    vehicle_photo: opts.papers?.vehiclePhoto ?? null,
  };
  const submissionId = `kyc_gate_${seq}`;
  h.db
    .prepare(
      `INSERT INTO kyc_submissions (id, driver_id, vehicle_code, plate, id_front, id_back, licence,
         vehicle_registration, vehicle_photo, status, reason, submitted_at, documents)
       VALUES (?, ?, 'V2', 'س ط ع 1234', ?, ?, ?, ?, ?, 'submitted', NULL, ?, ?)`,
    )
    .run(
      submissionId,
      id,
      cols.id_front,
      cols.id_back,
      cols.licence,
      cols.vehicle_registration,
      cols.vehicle_photo,
      new Date().toISOString(),
      opts.documents ?? null,
    );
  return { id, submissionId };
}

/** A real file in the uploads directory, so "readable" is a fact and not a guess. */
function paperFile(name: string): string {
  fs.mkdirSync(path.join(process.env.MOVZI_UPLOADS!, ''), { recursive: true });
  const file = `${name}.png`;
  fs.writeFileSync(path.join(process.env.MOVZI_UPLOADS!, file), Buffer.from([0x89, 0x50, 0x4e, 0x47, 1, 2, 3]));
  return `/uploads/${file}`;
}

/** Five real papers, owned by nobody else. */
function fivePapers(tag: string): Record<(typeof PAPERS)[number], string> {
  return {
    idFront: paperFile(`${tag}-1`),
    idBack: paperFile(`${tag}-2`),
    licence: paperFile(`${tag}-3`),
    vehicleRegistration: paperFile(`${tag}-4`),
    vehiclePhoto: paperFile(`${tag}-5`),
  };
}

const approve = (driverId: string, body: Record<string, unknown>) =>
  h.app.inject({
    method: 'POST',
    url: `/api/v1/ops/kyc/${driverId}/approve`,
    headers: auth(ops),
    payload: body,
  });

const kycStatus = (driverId: string) =>
  (h.db.prepare('SELECT kyc_status FROM drivers WHERE user_id = ?').get(driverId) as { kyc_status: string })
    .kyc_status;

beforeAll(async () => {
  h = await makeApp();
  ops = await login(h.app, OPS_PHONE);
});

afterAll(async () => {
  await h.app.close();
});

describe('a driver with no documents at all', () => {
  it('cannot be approved, and the refusal says there is nothing to approve', async () => {
    const d = makeDriver();
    const res = await approve(d.id, { reviewedPapers: [...PAPERS] });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('kyc_no_documents');
    expect(res.json().error.details.blockingCount).toBe(5);
    expect(res.json().error.details.missing).toEqual([...PAPERS]);
    expect(kycStatus(d.id)).not.toBe('approved');
  });

  it('cannot be approved even when the reviewer declares all five as opened', async () => {
    const d = makeDriver();
    // The exact hole the audit found: an empty list of present papers made the old
    // check pass. Declaring the papers does not conjure them.
    const res = await approve(d.id, {
      reviewedPapers: ['idFront', 'idBack', 'licence', 'vehicleRegistration', 'vehiclePhoto'],
    });
    expect(res.statusCode).toBe(409);
    expect(kycStatus(d.id)).toBe('submitted');
  });
});

describe('a driver missing one paper', () => {
  it('cannot be approved, and the refusal names the paper', async () => {
    const papers = fivePapers('missing-one');
    const d = makeDriver({
      papers: {
        idFront: papers.idFront,
        idBack: papers.idBack,
        licence: papers.licence,
        vehicleRegistration: papers.vehicleRegistration,
        vehiclePhoto: null,
      },
    });
    const res = await approve(d.id, { reviewedPapers: ['idFront', 'idBack', 'licence', 'vehicleRegistration'] });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('kyc_missing_documents');
    expect(res.json().error.details.missing).toEqual(['vehiclePhoto']);
    expect(res.json().error.details.blockingCount).toBe(1);
    expect(kycStatus(d.id)).toBe('submitted');
  });
});

describe('a paper the last review rejected', () => {
  it('stops the approval until it is redone', async () => {
    const papers = fivePapers('rejected');
    const d = makeDriver({
      papers,
      documents: JSON.stringify({
        idFront: { status: 'approved' },
        idBack: { status: 'approved' },
        licence: { status: 'rejected', reason: 'الصورة مش واضحة' },
        vehicleRegistration: { status: 'approved' },
        vehiclePhoto: { status: 'approved' },
      }),
    });
    const res = await approve(d.id, { reviewedPapers: [...PAPERS] });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('kyc_unresolved_documents');
    expect(res.json().error.details.unresolved).toEqual(['licence']);
    expect(kycStatus(d.id)).toBe('submitted');
  });
});

describe('a paper still pending review', () => {
  it('stops the approval', async () => {
    const papers = fivePapers('pending');
    const d = makeDriver({
      papers,
      documents: JSON.stringify({ idFront: { status: 'pending' } }),
    });
    const res = await approve(d.id, { reviewedPapers: [...PAPERS] });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.details.unresolved).toEqual(['idFront']);
    expect(kycStatus(d.id)).toBe('submitted');
  });
});

describe('a paper that is not his', () => {
  it('stops the approval even when every paper exists and was opened', async () => {
    const owner = makeDriver({ papers: fivePapers('owned-by-a') });
    // The same five files, copied onto a second driver's submission: real files,
    // opened by the reviewer, and still not his to submit.
    const row = h.db.prepare('SELECT * FROM kyc_submissions WHERE id = ?').get(owner.submissionId) as Record<
      string,
      string | null
    >;
    const thief = makeDriver({
      papers: {
        idFront: row.id_front,
        idBack: row.id_back,
        licence: row.licence,
        vehicleRegistration: row.vehicle_registration,
        vehiclePhoto: row.vehicle_photo,
      },
    });
    const res = await approve(thief.id, { reviewedPapers: [...PAPERS] });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('kyc_unresolved_documents');
    expect(res.json().error.details.unresolved).toEqual([...PAPERS]);
    expect(kycStatus(thief.id)).toBe('submitted');
    // The owner is unaffected: his own submission is still approvable.
    const ok = await approve(owner.id, { reviewedPapers: [...PAPERS] });
    expect(ok.statusCode).toBe(200);
  });
});

describe('a paper whose file is gone', () => {
  it('stops the approval, because a paper nobody can open is not a paper', async () => {
    const papers = fivePapers('unreadable');
    const d = makeDriver({ papers });
    fs.rmSync(path.join(process.env.MOVZI_UPLOADS!, path.basename(papers.licence)));
    const res = await approve(d.id, { reviewedPapers: [...PAPERS] });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.details.unresolved).toEqual(['licence']);
    expect(kycStatus(d.id)).toBe('submitted');
  });
});

describe('all five papers present, owned, readable and approved', () => {
  it('approves, and records the reviewer and the papers he opened', async () => {
    const d = makeDriver({
      papers: fivePapers('all-good'),
      // What the reject route writes when it accepts four papers and sends one back:
      // every paper carries its own verdict.
      documents: JSON.stringify(Object.fromEntries(PAPERS.map((p) => [p, { status: 'approved' }]))),
    });
    const res = await approve(d.id, { reviewedPapers: [...PAPERS] });
    expect(res.statusCode).toBe(200);
    expect(res.json().kycStatus).toBe('approved');
    expect(kycStatus(d.id)).toBe('approved');
    const row = h.db.prepare('SELECT reviewed_by, reviewed_at, reviewed_papers FROM kyc_submissions WHERE id = ?').get(
      d.submissionId,
    ) as { reviewed_by: string; reviewed_at: string; reviewed_papers: string };
    expect(row.reviewed_by).toBeTruthy();
    expect(row.reviewed_at).toBeTruthy();
    expect(JSON.parse(row.reviewed_papers)).toEqual([...PAPERS]);
  });
});

describe('two reviewers deciding the same submission', () => {
  it('applies one decision and tells the second reviewer it is gone', async () => {
    const d = makeDriver({ papers: fivePapers('race') });
    const first = await approve(d.id, { reviewedPapers: [...PAPERS] });
    expect(first.statusCode).toBe(200);
    const second = await approve(d.id, { reviewedPapers: [...PAPERS] });
    expect(second.statusCode).toBe(409);
    // Either answer is a refusal - "already approved" from the status check, or
    // "another reviewer decided" from the guarded update. Both are correct; what
    // matters is that the second one does not apply a second decision.
    expect(['already_decided', 'conflict']).toContain(second.json().error.code);
    expect(kycStatus(d.id)).toBe('approved');
  });

  it('the queue shows the same readiness the route enforces', async () => {
    const d = makeDriver();
    const res = await h.app.inject({
      method: 'GET',
      url: '/api/v1/ops/kyc?status=submitted&pageSize=100',
      headers: auth(ops),
    });
    expect(res.statusCode).toBe(200);
    const row = (res.json().queue as Array<Record<string, any>>).find((r) => r.driverId === d.id);
    expect(row).toBeTruthy();
    expect(row!.approval.canApprove).toBe(false);
    expect(row!.approval.blockingCount).toBe(5);
    expect(row!.approval.reason).toBe('no_documents');
  });
});
