import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { OPS_PHONE, auth, login, makeApp, type Harness } from './helpers.js';

/**
 * Audit page 11: ops could approve a driver while a required paper had never opened.
 * The screen's "approve anyway" is gone, and the server now refuses an approval that
 * does not declare every paper as seen - so no client can approve a document nobody
 * looked at.
 */
let h: Harness;
let ops: string;

/** A driver the seed leaves with a submitted KYC: Sayed, V2, Giza. */
const DRIVER = 'usr_drv_sayed';

beforeAll(async () => {
  h = await makeApp();
  ops = await login(h.app, OPS_PHONE);
});

afterAll(async () => {
  await h.app.close();
});

const approve = (body: Record<string, unknown>) =>
  h.app.inject({
    method: 'POST',
    url: `/api/v1/ops/kyc/${DRIVER}/approve`,
    headers: auth(ops),
    payload: body,
  });

describe('approving a driver without opening every paper', () => {
  it('never applies a stale review to newer documents', async () => {
    for (const action of ['approve','reject']) {
      const res = await h.app.inject({method:'POST', url:`/api/v1/ops/kyc/${DRIVER}/${action}`, headers:auth(ops),
        payload: {submissionId:'outdated-submission', reason:'Retake the document'}});
      expect(res.statusCode).toBe(409);
    }
  });
  it('refuses an approval that names no papers, and says which ones', async () => {
    const res = await approve({});
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('paper_not_reviewed');
    expect(res.json().error.details.papers.length).toBeGreaterThan(0);
    const driver = h.db.prepare('SELECT kyc_status FROM drivers WHERE user_id = ?').get(DRIVER) as {
      kyc_status: string;
    };
    expect(driver.kyc_status).not.toBe('approved');
  });

  it('refuses when one paper of the five is left out', async () => {
    const res = await approve({
      reviewedPapers: ['idFront', 'idBack', 'licence', 'vehicleRegistration'],
    });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.details.papers).toEqual(['vehiclePhoto']);
  });

  it('approves once every paper is declared, and records who reviewed and when', async () => {
    const res = await approve({
      reviewedPapers: ['idFront', 'idBack', 'licence', 'vehicleRegistration', 'vehiclePhoto'],
    });
    expect(res.statusCode).toBe(200);
    expect(res.json().kycStatus).toBe('approved');
    expect(res.json().reviewedAt).toBeTruthy();

    const row = h.db
      .prepare('SELECT reviewed_by, reviewed_at, reviewed_papers FROM kyc_submissions WHERE driver_id = ?')
      .get(DRIVER) as { reviewed_by: string | null; reviewed_at: string | null; reviewed_papers: string | null };
    expect(row.reviewed_by).toBeTruthy();
    expect(row.reviewed_at).toBeTruthy();
    expect(JSON.parse(row.reviewed_papers!)).toContain('vehiclePhoto');
  });
});
