import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import {
  DRIVER_PHONE,
  SHIPPER_PHONE,
  auth,
  login,
  makeApp,
  makeJob,
  multipart,
  pngBuffer,
  type Harness,
} from './helpers.js';
import { checkJobLedgerInvariant, walletFor } from '../src/domain/ledger.js';

let h: Harness;
let shipper: string;
let driver: string;
let png: Buffer;

beforeAll(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  driver = await login(h.app, DRIVER_PHONE);
  png = await pngBuffer();
});

afterAll(async () => {
  await h.app.close();
});

const advance = (id: string, to: string) =>
  h.app.inject({ method: 'POST', url: `/api/v1/jobs/${id}/advance`, headers: auth(driver), payload: { to } });

async function jobAtPickup(payment: 'cod' | 'online') {
  const { job } = await makeJob(h.app, shipper, { paymentMethod: payment });
  await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
  for (const to of ['en_route_pickup', 'at_pickup']) expect((await advance(job.id, to)).statusCode).toBe(200);
  const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
  const condition = multipart(
    { lat: String(view.json().pickup.lat), lng: String(view.json().pickup.lng) },
    [{ field: 'photos', filename: 'c.png', mime: 'image/png', data: png }],
  );
  const captured = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/condition`,
    headers: { ...auth(driver), ...condition.headers },
    payload: condition.payload,
  });
  expect(captured.statusCode).toBe(200);
  return view.json();
}

async function raise(id: string, amount: number) {
  const res = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${id}/adjustment`,
    headers: auth(driver),
    payload: { kind: 'stairs', amount, note: `Extra ${amount} EGP at the door` },
  });
  expect(res.statusCode).toBe(200);
  return res.json().adjustments.at(-1).id as string;
}

async function decide(id: string, adjustmentId: string) {
  const res = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${id}/adjustment/${adjustmentId}/decide`,
    headers: auth(shipper),
    payload: { approve: true },
  });
  expect(res.statusCode).toBe(200);
  return res.json();
}

async function complete(id: string, dropoff: { lat: number; lng: number }) {
  for (const to of ['loaded', 'in_transit', 'at_dropoff']) expect((await advance(id, to)).statusCode).toBe(200);
  const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${id}`, headers: auth(shipper) });
  // A cash job records what was collected before the door closes.
  if (view.json().paymentMethod === 'cod') {
    const cash = await h.app.inject({
      method: 'POST',
      url: `/api/v1/driver/jobs/${id}/cash-collection`,
      headers: auth(driver),
      payload: { status: 'collected', key: `test-${id}` },
    });
    expect(cash.statusCode).toBe(200);
  }
  await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${id}/pod/otp`,
    headers: auth(driver),
    payload: { code: view.json().podOtp },
  });
  const body = multipart({ lat: String(dropoff.lat), lng: String(dropoff.lng) }, [
    { field: 'photos', filename: 'p.png', mime: 'image/png', data: png },
    { field: 'signature', filename: 's.png', mime: 'image/png', data: png },
  ]);
  const res = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${id}/pod`,
    headers: { ...auth(driver), ...body.headers },
    payload: body.payload,
  });
  expect(res.statusCode).toBe(200);
  // Delivered, then confirmed: the adjustment rules key on the move being finished,
  // and the customer's confirmation is what finishes it (decision 2).
  await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${id}/confirm-receipt`, headers: auth(shipper) });
  const done = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${id}`, headers: auth(shipper) });
  return done.json();
}

describe('an approved adjustment is paid once', () => {
  it('settles into the wallet once, not once as a payout and once as its own row', async () => {
    const job = await jobAtPickup('online');
    const before = walletFor(h.db, 'usr_drv_mahmoud');
    await decide(job.id, await raise(job.id, 70));

    const completed = await complete(job.id, job.dropoff);
    expect(completed.pricing.total).toBe(job.pricing.total + 70);
    expect(completed.pricing.driverPayout).toBe(job.pricing.driverPayout);
    expect(completed.pricing.adjustments).toBe(70);

    const rows = h.db
      .prepare("SELECT kind, amount, channel, status FROM ledger_entries WHERE job_id = ? ORDER BY kind")
      .all(job.id) as { kind: string; amount: number; channel: string; status: string }[];
    expect(rows.map((r) => r.kind).sort()).toEqual(['adjustment', 'commission', 'payout']);
    expect(rows.find((r) => r.kind === 'payout')!.amount).toBe(job.pricing.driverPayout);
    expect(rows.find((r) => r.kind === 'adjustment')!.amount).toBe(70);
    expect(rows.find((r) => r.kind === 'adjustment')!.status).toBe('pending');

    const after = walletFor(h.db, 'usr_drv_mahmoud');
    expect(after.pendingPayout - before.pendingPayout).toBe(job.pricing.driverPayout + 70);

    // The whole charge is allocated once: base payout + adjustment + commission.
    const check = checkJobLedgerInvariant(h.db, job.id);
    expect(check.ok).toBe(true);
    expect(check.allocated).toBe(completed.pricing.total);
    expect(check.actual).toBe(completed.pricing.commission);
  });

  it('reaches the wallet when it is approved after the job completed', async () => {
    const job = await jobAtPickup('online');
    const completed = await complete(job.id, job.dropoff);
    const before = walletFor(h.db, 'usr_drv_mahmoud');

    const decided = await decide(job.id, await raise(job.id, 40));
    expect(decided.pricing.total).toBe(completed.pricing.total + 40);
    expect(decided.pricing.driverPayout).toBe(completed.pricing.driverPayout);

    const after = walletFor(h.db, 'usr_drv_mahmoud');
    // The payout window is long over for this job, so the adjustment lands at once.
    expect(after.balance - before.balance).toBe(40);
    expect(after.lifetimeEarnings - before.lifetimeEarnings).toBe(40);

    const row = h.db
      .prepare("SELECT amount, channel, status FROM ledger_entries WHERE job_id = ? AND kind = 'adjustment'")
      .get(job.id) as { amount: number; channel: string; status: string };
    expect(row).toEqual({ amount: 40, channel: 'wallet', status: 'settled' });
    expect(checkJobLedgerInvariant(h.db, job.id).ok).toBe(true);
  });

  it('pays a cash adjustment in cash, without inventing wallet credit', async () => {
    const job = await jobAtPickup('cod');
    const before = walletFor(h.db, 'usr_drv_mahmoud');
    await decide(job.id, await raise(job.id, 25));
    const completed = await complete(job.id, job.dropoff);
    expect(completed.pricing.adjustments).toBe(25);

    const after = walletFor(h.db, 'usr_drv_mahmoud');
    expect(after.balance).toBe(before.balance);
    expect(after.pendingPayout).toBe(before.pendingPayout);
    const row = h.db
      .prepare("SELECT channel, status FROM ledger_entries WHERE job_id = ? AND kind = 'adjustment'")
      .get(job.id) as { channel: string; status: string };
    expect(row).toEqual({ channel: 'cash', status: 'settled' });
    expect(checkJobLedgerInvariant(h.db, job.id).ok).toBe(true);
  });
});
