import { PassThrough } from 'node:stream';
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

const advance = (id: string, to: string) =>
  h.app.inject({ method: 'POST', url: `/api/v1/jobs/${id}/advance`, headers: auth(driver), payload: { to } });

/** A job at the dropoff with its pickup condition captured and the receiver code verified. */
async function jobAtDropoff() {
  const { job } = await makeJob(h.app, shipper, { paymentMethod: 'online' });
  await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
  for (const to of ['en_route_pickup', 'at_pickup']) expect((await advance(job.id, to)).statusCode).toBe(200);
  const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
  const condition = multipart(
    { lat: String(view.json().pickup.lat), lng: String(view.json().pickup.lng) },
    [{ field: 'photos', filename: 'c.png', mime: 'image/png', data: png }],
  );
  expect(
    (
      await h.app.inject({
        method: 'POST',
        url: `/api/v1/jobs/${job.id}/condition`,
        headers: { ...auth(driver), ...condition.headers },
        payload: condition.payload,
      })
    ).statusCode,
  ).toBe(200);
  for (const to of ['loaded', 'in_transit', 'at_dropoff']) expect((await advance(job.id, to)).statusCode).toBe(200);
  const fresh = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
  const otp = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/pod/otp`,
    headers: auth(driver),
    payload: { code: fresh.json().podOtp },
  });
  expect(otp.statusCode).toBe(200);
  return fresh.json();
}

describe('proof of delivery arriving while the job changes underneath it', () => {
  it('refuses to complete a job that was cancelled during the upload, and pays nothing', async () => {
    const job = await jobAtDropoff();
    const body = multipart({ lat: String(job.dropoff.lat), lng: String(job.dropoff.lng) }, [
      { field: 'photos', filename: 'p.png', mime: 'image/png', data: png },
      { field: 'signature', filename: 's.png', mime: 'image/png', data: png },
    ]);

    // Hold the multipart body open so the handler is inside the upload, past its first read
    // of the job, when ops cancel it.
    const upload = new PassThrough();
    const pending = h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/pod`,
      headers: { ...auth(driver), ...body.headers },
      payload: upload,
    });
    await new Promise((r) => setTimeout(r, 30));
    const cancelled = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/cancel`,
      headers: auth(ops),
      payload: { reason: 'receiver refused the load' },
    });
    expect(cancelled.statusCode).toBe(200);
    upload.end(body.payload);

    const res = await pending;
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('illegal_transition');
    // "now" is the in-transaction recheck talking: the handler had already passed its first
    // look at the job when ops cancelled it.
    expect(res.json().error.message).toContain('now cancelled');

    const after = h.db.prepare('SELECT status FROM jobs WHERE id = ?').get(job.id) as { status: string };
    expect(after.status).toBe('cancelled');
    // The job was loaded when ops cancelled it, so the cancellation carries the driver's
    // compensation and the platform's share - two ledger rows, and no payout: the trip
    // never finished. The test used to expect no rows at all, which was true only while a
    // cancellation at the door was free; the audit (page 8) is explicit that a cancel after
    // a recorded pickup costs the shipper and pays the driver.
    const ledger = h.db
      .prepare('SELECT kind, status FROM ledger_entries WHERE job_id = ? ORDER BY kind')
      .all(job.id) as { kind: string; status: string }[];
    const cash = job.paymentMethod === 'cod';
    expect(ledger.map((r) => r.kind)).toEqual([
      'cancellation_fee',
      cash ? 'cash_commission_owed' : 'commission',
    ]);
    // Online: MOVZI held the money from booking, so both rows are settled. Cash: the
    // shipper owes the driver, and nothing is collected until a payment event says so.
    expect(ledger.every((r) => r.status === (cash ? 'pending' : 'settled'))).toBe(true);
    const payout = h.db
      .prepare("SELECT count(*) AS n FROM ledger_entries WHERE job_id = ? AND kind = 'payout'")
      .get(job.id) as { n: number };
    expect(payout.n).toBe(0);
    const proofs = h.db.prepare('SELECT count(*) AS n FROM proofs WHERE job_id = ?').get(job.id) as { n: number };
    expect(proofs.n).toBe(0);
  });

  it('still completes a job that nobody touched while the proof uploaded', async () => {
    const job = await jobAtDropoff();
    const body = multipart({ lat: String(job.dropoff.lat), lng: String(job.dropoff.lng) }, [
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
    expect(res.json().job.status).toBe('delivered');
  });
});
