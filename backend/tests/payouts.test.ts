import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { DRIVER_PHONE, OPS_PHONE, SHIPPER_PHONE, auth, login, makeApp, makeJob, multipart, pngBuffer, type Harness } from './helpers.js';
import { walletFor } from '../src/domain/ledger.js';

/**
 * Audit page 10: the payout request had no completion path. Hassan approved the shape
 * on 19 Dec 2026: three destinations, the amount reserved out of available so it cannot
 * be spent twice, ops pays by hand with a reference, a failed transfer releases the
 * reservation with a reason, and every transition is keyed so a lost reply cannot pay
 * twice.
 */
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

/** A completed online job, so the driver has wallet money to ask for. */
async function completedJob() {
  const { job } = await makeJob(h.app, shipper, { paymentMethod: 'online' });
  await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
  const advance = (to: string) =>
    h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/advance`, headers: auth(driver), payload: { to } });
  await advance('en_route_pickup');
  await advance('at_pickup');
  const condition = multipart(
    { lat: String(job.pickup.lat), lng: String(job.pickup.lng) },
    [{ field: 'photos', filename: 'c.png', mime: 'image/png', data: png }],
  );
  await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/condition`,
    headers: { ...auth(driver), ...condition.headers },
    payload: condition.payload,
  });
  for (const to of ['loaded', 'in_transit', 'at_dropoff']) await advance(to);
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
    { field: 'signature', filename: 's.png', mime: 'image/png', data: png },
  ]);
  const proof = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/pod`,
    headers: { ...auth(driver), ...body.headers },
    payload: body.payload,
  });
  expect(proof.statusCode).toBe(200);
  return job;
}

/**
 * Wallet money that has already settled. A completed job's payout is pending for an hour
 * (the fast-payout window), so a test that earns and withdraws in the same second would
 * be asking for money the wallet does not hold yet; this is the settled version of the
 * same row.
 */
let creditSeq = 0;
function credit(amount: number) {
  const at = new Date().toISOString();
  creditSeq += 1;
  h.db
    .prepare(
      `INSERT INTO ledger_entries (id, job_id, driver_id, kind, amount, channel, status, note, created_at, settled_at)
       VALUES (?, NULL, 'usr_drv_mahmoud', 'payout', ?, 'wallet', 'settled', 'test credit', ?, ?)`,
    )
    .run(`led_payout_test_${creditSeq}`, amount, at, at);
}

const request = (channel = 'instapay') =>
  h.app.inject({
    method: 'POST',
    url: '/api/v1/driver/payouts',
    headers: auth(driver),
    payload: { channel, destination: channel === 'bank' ? 'EG380019000500000000263180002' : 'mahmoud@instapay' },
  });

const pay = (id: string, reference = 'TRX-9911') =>
  h.app.inject({ method: 'POST', url: `/api/v1/ops/payouts/${id}/pay`, headers: auth(ops), payload: { reference } });

const fail = (id: string, reason = 'InstaPay handle does not exist') =>
  h.app.inject({ method: 'POST', url: `/api/v1/ops/payouts/${id}/fail`, headers: auth(ops), payload: { reason } });

const wallet = () => walletFor(h.db, 'usr_drv_mahmoud');

describe('a payout request end to end', () => {
  it('reserves the amount out of available, and refuses a second open request', async () => {
    await completedJob();
    const before = wallet();
    expect(before.available).toBeGreaterThanOrEqual(100);

    const created = await request('instapay');
    expect(created.statusCode).toBe(200);
    expect(created.json().request.status).toBe('requested');
    expect(created.json().request.amount).toBe(before.available);

    const after = wallet();
    // The balance is untouched; the reservation is what moved.
    expect(after.balance).toBe(before.balance);
    expect(after.reserved).toBe(before.available);
    expect(after.available).toBe(0);

    const second = await request('wallet');
    expect(second.statusCode).toBe(409);
    expect(second.json().error.code).toBe('payout_already_open');
  });

  it('closes the reservation with one ledger entry when ops records the reference', async () => {
    const list = await h.app.inject({ method: 'GET', url: '/api/v1/ops/payouts', headers: auth(ops) });
    const open = list.json().payouts.find((p: { status: string }) => p.status === 'requested');
    expect(open).toBeTruthy();
    expect(list.json().openTotal).toBeGreaterThan(0);
    const before = wallet();

    const paid = await pay(open.id, 'TRN-4410');
    expect(paid.statusCode).toBe(200);
    expect(paid.json().payout.status).toBe('paid');
    expect(paid.json().payout.reference).toBe('TRN-4410');

    const rows = h.db
      .prepare("SELECT kind, amount, status FROM ledger_entries WHERE id = ?")
      .get(paid.json().payout.ledgerEntryId) as { kind: string; amount: number; status: string };
    expect(rows).toMatchObject({ kind: 'payout_withdrawal', amount: open.amount, status: 'settled' });

    const after = wallet();
    expect(after.balance).toBe(before.balance - open.amount);
    expect(after.reserved).toBe(0);

    // Paying it again is refused with the reference that already exists.
    const twice = await pay(open.id, 'TRN-9999');
    expect(twice.statusCode).toBe(409);
    expect(twice.json().error.code).toBe('payout_already_paid');
    expect(twice.json().error.details.reference).toBe('TRN-4410');
    const count = h.db
      .prepare("SELECT count(*) AS n FROM ledger_entries WHERE kind = 'payout_withdrawal'")
      .get() as { n: number };
    expect(count.n).toBe(1);
  });

  it('releases the money back to available when the transfer fails, with a reason', async () => {
    credit(400); // the paid-out wallet is empty; give it money to ask for
    const created = await request('bank');
    expect(created.statusCode).toBe(200);
    const id = created.json().request.id;
    const held = wallet();
    expect(held.reserved).toBeGreaterThan(0);
    expect(held.available).toBe(0);

    const failed = await fail(id, 'Bank rejected the IBAN');
    expect(failed.statusCode).toBe(200);
    expect(failed.json().payout.status).toBe('failed');

    const released = wallet();
    expect(released.reserved).toBe(0);
    expect(released.available).toBe(released.balance);

    // The driver reads the reason, and can ask again.
    const mine = await h.app.inject({ method: 'GET', url: '/api/v1/driver/payouts', headers: auth(driver) });
    const row = mine.json().requests.find((r: { id: string }) => r.id === id);
    expect(row.status).toBe('failed');
    expect(row.failureReason).toBe('Bank rejected the IBAN');
    expect(mine.json().canRequest).toBe(true);
  });

  it('refuses a payout with no reference', async () => {
    credit(400);
    const created = await request('instapay');
    const id = created.json().request.id;
    const res = await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/payouts/${id}/pay`,
      headers: auth(ops),
      payload: {},
    });
    expect(res.statusCode).toBe(400);
    expect(res.json().error.message).toContain('reference');
  });

  it('offers the three destinations and the terms', async () => {
    const res = await h.app.inject({ method: 'GET', url: '/api/v1/driver/payouts', headers: auth(driver) });
    expect(res.statusCode).toBe(200);
    expect(res.json().terms.channels).toEqual(['instapay', 'wallet', 'bank']);
    expect(res.json().terms.minAmount).toBe(100);
    expect(typeof res.json().available).toBe('number');
    expect(typeof res.json().reserved).toBe('number');
  });
});
