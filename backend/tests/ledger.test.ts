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
  const advance = (to: string) =>
    h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/advance`,
      headers: auth(driver),
      payload: { to },
    });
  await advance('en_route_pickup');
  await advance('at_pickup');
  // The goods at pickup: the proof of delivery checks this baseline exists.
  const atPickup = await h.app.inject({
    method: 'GET',
    url: `/api/v1/jobs/${job.id}`,
    headers: auth(shipper),
  });
  const condition = multipart(
    { lat: String(atPickup.json().pickup.lat), lng: String(atPickup.json().pickup.lng) },
    [{ field: 'photos', filename: 'c.png', mime: 'image/png', data: png }],
  );
  const captured = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/condition`,
    headers: { ...auth(driver), ...condition.headers },
    payload: condition.payload,
  });
  expect(captured.statusCode).toBe(200);
  for (const to of ['loaded', 'in_transit', 'at_dropoff']) await advance(to);
  const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
  const { podOtp, dropoff } = view.json();
  if (payment === 'cod') {
    // The door no longer closes on an unrecorded collection: the driver confirms what
    // was taken, and only then is the delivery completed.
    const cash = await h.app.inject({
      method: 'POST',
      url: `/api/v1/driver/jobs/${job.id}/cash-collection`,
      headers: auth(driver),
      payload: { status: 'collected', key: `test-${job.id}` },
    });
    expect(cash.statusCode).toBe(200);
  }
  await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/pod/otp`,
    headers: auth(driver),
    payload: { code: podOtp },
  });
  const body = multipart({ lat: String(dropoff.lat), lng: String(dropoff.lng) }, [
    { field: 'photos', filename: 'p.png', mime: 'image/png', data: png },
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

  it('records a remittance as a claim: the debt stands until ops confirms', async () => {
    const owedBefore = commissionOwedFor(h.db, 'usr_drv_mahmoud');
    expect(owedBefore).toBeGreaterThan(0);
    const countRows = () =>
      (
        h.db
          .prepare("SELECT count(*) AS n FROM ledger_entries WHERE driver_id = 'usr_drv_mahmoud'")
          .get() as { n: number }
      ).n;
    const countRemittances = () =>
      (
        h.db
          .prepare(
            "SELECT count(*) AS n FROM ledger_entries WHERE driver_id = 'usr_drv_mahmoud' AND kind = 'remittance'",
          )
          .get() as { n: number }
      ).n;
    const rowsBefore = countRows();
    const remittancesBefore = countRemittances();
    const walletBefore = await h.app.inject({
      method: 'GET',
      url: '/api/v1/driver/wallet',
      headers: auth(driver),
    });

    const res = await h.app.inject({
      method: 'POST',
      url: '/api/v1/driver/remittance',
      headers: auth(driver),
      payload: { amount: owedBefore, method: 'cash', reference: 'office-cash-1' },
    });
    expect(res.statusCode).toBe(200);
    expect(res.json().pending).toBe(true);
    expect(res.json().claim.status).toBe('pending');
    expect(res.json().remitted).toBe(0);
    // Nothing moved in the ledger: no row written, debt unchanged, still over the cap.
    expect(commissionOwedFor(h.db, 'usr_drv_mahmoud')).toBe(owedBefore);
    expect(countRows()).toBe(rowsBefore);
    expect(countRemittances()).toBe(remittancesBefore);
    // The claim does not change the answer either: the driver's standing is the same.
    expect(res.json().canTakeJobs).toBe(
      walletBefore.json().commissionOwed <= walletBefore.json().commissionCap,
    );

    const again = await h.app.inject({
      method: 'POST',
      url: '/api/v1/driver/remittance',
      headers: auth(driver),
      payload: { amount: 100 },
    });
    expect(again.statusCode).toBe(409);

    // The driver cannot settle it themselves.
    const asDriver = await h.app.inject({
      method: 'GET',
      url: '/api/v1/ops/remittances',
      headers: auth(driver),
    });
    expect(asDriver.statusCode).toBe(403);

    const queue = await h.app.inject({
      method: 'GET',
      url: '/api/v1/ops/remittances',
      headers: auth(ops),
    });
    expect(queue.statusCode).toBe(200);
    const claim = queue
      .json()
      .claims.find((c: { reference: string }) => c.reference === 'office-cash-1');
    expect(claim.driverId).toBe('usr_drv_mahmoud');
    expect(claim.amount).toBe(owedBefore);
    expect(claim.commissionOwed).toBe(owedBefore);

    const confirmed = await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/remittances/${claim.id}/confirm`,
      headers: auth(ops),
    });
    expect(confirmed.statusCode).toBe(200);
    expect(confirmed.json().allocated).toBe(owedBefore);
    expect(confirmed.json().remainingOwed).toBe(0);
    expect(commissionOwedFor(h.db, 'usr_drv_mahmoud')).toBe(0);

    const remittance = h.db
      .prepare(
        "SELECT amount, status FROM ledger_entries WHERE driver_id = 'usr_drv_mahmoud' AND kind = 'remittance' ORDER BY created_at DESC, id DESC LIMIT 1",
      )
      .get() as { amount: number; status: string };
    expect(remittance.amount).toBe(owedBefore);
    expect(remittance.status).toBe('settled');

    // Confirming twice cannot settle the same claim against the debt again.
    const twice = await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/remittances/${claim.id}/confirm`,
      headers: auth(ops),
    });
    expect(twice.statusCode).toBe(409);
  });

  it('stops new jobs over the cap until ops confirms the payment', async () => {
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

    // Claiming the payment is allowed while over the cap, but it does not lift it.
    const owed = commissionOwedFor(h.db, 'usr_drv_mahmoud');
    const claimRes = await h.app.inject({
      method: 'POST',
      url: '/api/v1/driver/remittance',
      headers: auth(driver),
      payload: { amount: owed, reference: 'cap-test-1' },
    });
    expect(claimRes.statusCode).toBe(200);
    const stillBlocked = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/accept`,
      headers: auth(driver),
    });
    expect(stillBlocked.statusCode).toBe(409);

    // Ops confirms the money arrived, and the driver is free to work again.
    const confirmed = await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/remittances/${claimRes.json().claim.id}/confirm`,
      headers: auth(ops),
    });
    expect(confirmed.statusCode).toBe(200);
    const accepted = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/accept`,
      headers: auth(driver),
    });
    expect(accepted.statusCode).toBe(200);
  });

  it('rejecting a claim leaves the debt exactly where it was', async () => {
    h.db
      .prepare(
        `INSERT INTO ledger_entries (id, job_id, driver_id, kind, amount, channel, status, note, created_at, settled_at)
         VALUES ('led_reject_test', NULL, 'usr_drv_mahmoud', 'cash_commission_owed', 300, 'cash', 'pending', 'test debt', ?, NULL)`,
      )
      .run(new Date().toISOString());
    const owed = commissionOwedFor(h.db, 'usr_drv_mahmoud');
    const claim = await h.app.inject({
      method: 'POST',
      url: '/api/v1/driver/remittance',
      headers: auth(driver),
      payload: { amount: 100, reference: 'reject-test-1' },
    });
    expect(claim.statusCode).toBe(200);

    const rejected = await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/remittances/${claim.json().claim.id}/reject`,
      headers: auth(ops),
      payload: { reason: 'No cash was handed in at the office' },
    });
    expect(rejected.statusCode).toBe(200);
    expect(rejected.json().claim.status).toBe('rejected');
    expect(rejected.json().claim.decisionNote).toBe('No cash was handed in at the office');
    expect(commissionOwedFor(h.db, 'usr_drv_mahmoud')).toBe(owed);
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
