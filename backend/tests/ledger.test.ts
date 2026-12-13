import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import {
  DRIVER_PHONE,
  OPS_PHONE,
  SHIPPER_PHONE,
  auth,
  login,
  makeApp,
  makeJob,
  multipart,
  pngBuffer,
  type Harness,
} from './helpers.js';
import { checkJobLedgerInvariant, commissionOwedFor, walletFor } from '../src/domain/ledger.js';

let h: Harness;
let shipper: string;
let driver: string;
let ops: string;
let png: Buffer;

beforeAll(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  driver = await login(h.app, DRIVER_PHONE);
  ops = await login(h.app, OPS_PHONE);
  png = await pngBuffer();
});

afterAll(async () => {
  await h.app.close();
});

async function completeJob(payment: 'cod' | 'online') {
  const { job } = await makeJob(h.app, shipper, { paymentMethod: payment });
  await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
  for (const to of ['en_route_pickup', 'at_pickup', 'loaded', 'in_transit', 'at_dropoff']) {
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/advance`,
      headers: auth(driver),
      payload: { to },
    });
  }
  const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
  const { podOtp, dropoff } = view.json();
  await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/pod/otp`,
    headers: auth(driver),
    payload: { code: podOtp },
  });
  const body = multipart({ lat: String(dropoff.lat), lng: String(dropoff.lng) }, [
    { field: 'photos', filename: 'p.png', mime: 'image/png', data: png },
    { field: 'conditionPhotos', filename: 'c.png', mime: 'image/png', data: png },
    { field: 'signature', filename: 's.png', mime: 'image/png', data: png },
  ]);
  const res = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/pod`,
    headers: { ...auth(driver), ...body.headers },
    payload: body.payload,
  });
  expect(res.statusCode).toBe(200);
  return res.json().job;
}

describe('cash ledger and remittance', () => {
  it('books cash commission as a debt instead of netting it against a payout that never comes', async () => {
    const before = walletFor(h.db, 'usr_drv_mahmoud');
    const job = await completeJob('cod');
    const rows = h.db
      .prepare('SELECT kind, amount, status, channel FROM ledger_entries WHERE job_id = ? ORDER BY kind')
      .all(job.id) as { kind: string; amount: number; status: string; channel: string }[];

    expect(rows.map((r) => r.kind).sort()).toEqual(['cash_commission_owed', 'payout']);
    const owed = rows.find((r) => r.kind === 'cash_commission_owed')!;
    const payout = rows.find((r) => r.kind === 'payout')!;
    expect(owed.status).toBe('pending');
    expect(payout.status).toBe('settled');
    expect(payout.channel).toBe('cash');

    const after = walletFor(h.db, 'usr_drv_mahmoud');
    expect(after.balance).toBe(before.balance); // cash never touches the wallet
    expect(after.commissionOwed).toBe(before.commissionOwed + job.pricing.commission);

    const check = checkJobLedgerInvariant(h.db, job.id);
    expect(check.ok).toBe(true);
    expect(check.actual).toBe(check.charge - job.pricing.driverPayout);
  });

  it('lets the driver remit the debt and come back under the cap', async () => {
    const owedBefore = commissionOwedFor(h.db, 'usr_drv_mahmoud');
    expect(owedBefore).toBeGreaterThan(0);

    const res = await h.app.inject({
      method: 'POST',
      url: '/api/v1/driver/remittance',
      headers: auth(driver),
      payload: { amount: owedBefore, method: 'cash', reference: 'office-cash-1' },
    });
    expect(res.statusCode).toBe(200);
    expect(res.json().remitted).toBe(owedBefore);
    expect(res.json().remainingOwed).toBe(0);
    expect(res.json().canTakeJobs).toBe(true);
    expect(commissionOwedFor(h.db, 'usr_drv_mahmoud')).toBe(0);

    const remittance = h.db
      .prepare("SELECT amount, status FROM ledger_entries WHERE driver_id = 'usr_drv_mahmoud' AND kind = 'remittance'")
      .get() as { amount: number; status: string };
    expect(remittance.amount).toBe(owedBefore);
    expect(remittance.status).toBe('settled');

    const again = await h.app.inject({
      method: 'POST',
      url: '/api/v1/driver/remittance',
      headers: auth(driver),
      payload: { amount: 100 },
    });
    expect(again.statusCode).toBe(409);
  });

  it('stops new jobs over the cap but never blocks settling', async () => {
    const cap = walletFor(h.db, 'usr_drv_mahmoud').commissionCap;
    h.db
      .prepare(
        `INSERT INTO ledger_entries (id, job_id, driver_id, kind, amount, channel, status, note, created_at, settled_at)
         VALUES ('led_cap_test', NULL, 'usr_drv_mahmoud', 'cash_commission_owed', ?, 'cash', 'pending', 'test debt', ?, NULL)`,
      )
      .run(cap + 500, new Date().toISOString());

    const { job } = await makeJob(h.app, shipper);
    const blocked = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/accept`,
      headers: auth(driver),
    });
    expect(blocked.statusCode).toBe(409);
    expect(blocked.json().error.code).toBe('commission_cap_reached');

    // Settling is the way out, and it is allowed while over the cap.
    const owed = commissionOwedFor(h.db, 'usr_drv_mahmoud');
    const remit = await h.app.inject({
      method: 'POST',
      url: '/api/v1/driver/remittance',
      headers: auth(driver),
      payload: { amount: owed },
    });
    expect(remit.statusCode).toBe(200);

    const accepted = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/accept`,
      headers: auth(driver),
    });
    expect(accepted.statusCode).toBe(200);
  });

  it('holds the per-job invariant across every seeded job', () => {
    const jobs = h.db.prepare('SELECT DISTINCT job_id FROM ledger_entries WHERE job_id IS NOT NULL').all() as {
      job_id: string;
    }[];
    expect(jobs.length).toBeGreaterThan(10);
    for (const { job_id } of jobs) {
      const check = checkJobLedgerInvariant(h.db, job_id);
      expect({ job: job_id, ok: check.ok, actual: check.actual, expected: check.expected }).toEqual({
        job: job_id,
        ok: true,
        actual: check.expected,
        expected: check.expected,
      });
    }
  });

  it('shows the ledger to ops with the new kinds', async () => {
    const res = await h.app.inject({ method: 'GET', url: '/api/v1/ops/ledger', headers: auth(ops) });
    expect(res.statusCode).toBe(200);
    expect(res.json().totals.cashCommission).toBeGreaterThan(0);
    expect(res.json().entries.some((e: { kind: string }) => e.kind === 'remittance')).toBe(true);
  });
});
