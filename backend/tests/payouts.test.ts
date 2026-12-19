import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { DRIVER_PHONE, OPS_PHONE, SHIPPER_PHONE, auth, login, makeApp, makeJob, multipart, pngBuffer, type Harness } from './helpers.js';
import { walletFor } from '../src/domain/ledger.js';

/**
 * Audit page 10: the payout request had no completion path. It took the ask, showed
 * it, and nothing in the shipped code moved it to paid, moved the balance, or failed
 * it. The decision recorded here: the ask is closed until the payout route is decided
 * (that is Hassan's call), and the balance stays exactly where it is.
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

/** A completed online job, so the driver has a real wallet balance to ask for. */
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

describe('a payout request while the payout route is unfinished', () => {
  it('is refused, with a reason, and leaves the wallet alone', async () => {
    await completedJob();
    const before = walletFor(h.db, 'usr_drv_mahmoud');
    expect(before.balance).toBeGreaterThanOrEqual(100);

    const res = await h.app.inject({
      method: 'POST',
      url: '/api/v1/driver/payouts',
      headers: auth(driver),
      payload: { channel: 'instapay', destination: 'mahmoud@instapay' },
    });
    expect(res.statusCode).toBe(503);
    expect(res.json().error.code).toBe('payout_unavailable');
    expect(res.json().error.message.length).toBeGreaterThan(20);

    const rows = h.db
      .prepare('SELECT count(*) AS n FROM payout_requests WHERE driver_id = ?')
      .get('usr_drv_mahmoud') as { n: number };
    expect(rows.n).toBe(0);
    expect(walletFor(h.db, 'usr_drv_mahmoud').balance).toBe(before.balance);
  });

  it('still shows the balance and says the ask is closed', async () => {
    const res = await h.app.inject({ method: 'GET', url: '/api/v1/driver/payouts', headers: auth(driver) });
    expect(res.statusCode).toBe(200);
    expect(res.json().available).toBe(false);
    expect(res.json().canRequest).toBe(false);
    expect(res.json().unavailableReason).toMatch(/payout/i);
    expect(res.json().balance).toBeGreaterThan(0);
  });
});
