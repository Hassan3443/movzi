import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import {
  DRIVER_PHONE,
  OPS_PHONE,
  SHIPPER2_PHONE,
  SHIPPER_PHONE,
  auth,
  login,
  makeApp,
  makeJob,
  multipart,
  pngBuffer,
  type Harness,
} from './helpers.js';

/**
 * The customer's confirmation is what completes a delivered move (Hassan's decision:
 * the driver records delivery, the person who owns the goods says they arrived).
 *
 * The happy path is already walked end to end by e2eCrossRole. What this file pins down
 * is the edges: who may not do it, when it may not be done, and what a second tap does.
 * Those are the cases a demo never shows and a real customer hits first.
 */
let h: Harness;
let shipper: string;
let shipper2: string;
let driver: string;
let png: Buffer;

beforeAll(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  shipper2 = await login(h.app, SHIPPER2_PHONE);
  driver = await login(h.app, DRIVER_PHONE);
  png = await pngBuffer();
}, 60000);

afterAll(async () => {
  await h.app.close();
}, 30000);

const confirm = (token: string, id: string) =>
  h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${id}/confirm-receipt`,
    headers: auth(token),
  });

const view = async (token: string, id: string) => {
  const res = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${id}`, headers: auth(token) });
  expect(res.statusCode).toBe(200);
  return res.json();
};

/** A cash job walked to `delivered`: the state the customer is asked to confirm from. */
async function deliveredJob(): Promise<{ id: string; total: number }> {
  const { job } = await makeJob(h.app, shipper, { paymentMethod: 'cod' });
  const id = job.id as string;
  const advance = (to: string) =>
    h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${id}/advance`,
      headers: auth(driver),
      payload: { to },
    });

  expect((await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${id}/accept`,
    headers: auth(driver),
  })).statusCode).toBe(200);
  expect((await advance('en_route_pickup')).statusCode).toBe(200);
  expect((await advance('at_pickup')).statusCode).toBe(200);

  const condition = multipart({ lat: String(job.pickup.lat), lng: String(job.pickup.lng) }, [
    { field: 'photos', filename: 'pickup.png', mime: 'image/png', data: png },
  ]);
  expect((await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${id}/condition`,
    headers: { ...auth(driver), ...condition.headers },
    payload: condition.payload,
  })).statusCode).toBe(200);

  for (const to of ['loaded', 'in_transit', 'at_dropoff']) {
    expect((await advance(to)).statusCode).toBe(200);
  }

  // Cash at the door, then the proof. A cash job cannot be delivered without it.
  expect((await h.app.inject({
    method: 'POST',
    url: `/api/v1/driver/jobs/${id}/cash-collection`,
    headers: auth(driver),
    payload: { status: 'collected', key: `confirm-${id}` },
  })).statusCode).toBe(200);

  const before = await view(shipper, id);
  expect((await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${id}/pod/otp`,
    headers: auth(driver),
    payload: { code: before.podOtp },
  })).statusCode).toBe(200);

  const proof = multipart({ lat: String(job.dropoff.lat), lng: String(job.dropoff.lng) }, [
    { field: 'photos', filename: 'door.png', mime: 'image/png', data: png },
    { field: 'signature', filename: 'sign.png', mime: 'image/png', data: png },
  ]);
  expect((await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${id}/pod`,
    headers: { ...auth(driver), ...proof.headers },
    payload: proof.payload,
  })).statusCode).toBe(200);

  const delivered = await view(shipper, id);
  expect(delivered.status).toBe('delivered');
  return { id, total: job.pricing.total as number };
}

describe('the customer confirms receipt', () => {
  it('completes a delivered move and leaves the money exactly where it was', async () => {
    const { id, total } = await deliveredJob();
    const ledgerBefore = h.db
      .prepare('SELECT count(*) AS n FROM ledger_entries WHERE job_id = ?')
      .get(id) as { n: number };
    const cashBefore = h.db
      .prepare('SELECT status, amount FROM cash_collections WHERE job_id = ?')
      .get(id) as { status: string; amount: number };

    const res = await confirm(shipper, id);
    expect(res.statusCode).toBe(200);
    const job = res.json();
    expect(job.status).toBe('completed');
    expect(job.shipperConfirmedAt).toBeTruthy();
    expect(job.completedAt).toBeTruthy();

    // The confirmation moves the move, not the money: no ledger row, no cash flag,
    // no payout. The delivery settled those, and it stays settled.
    const ledgerAfter = h.db
      .prepare('SELECT count(*) AS n FROM ledger_entries WHERE job_id = ?')
      .get(id) as { n: number };
    expect(ledgerAfter.n).toBe(ledgerBefore.n);
    const cashAfter = h.db
      .prepare('SELECT status, amount FROM cash_collections WHERE job_id = ?')
      .get(id) as { status: string; amount: number };
    expect(cashAfter).toEqual(cashBefore);
    expect(cashAfter.amount).toBe(total);
  });

  it('keeps operations closure separate from a later customer confirmation', async () => {
    const { id } = await deliveredJob();
    const ops = await login(h.app, OPS_PHONE);
    const closed = await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/jobs/${id}/complete`,
      headers: auth(ops),
      payload: { note: 'Customer unavailable at delivery' },
    });
    expect(closed.statusCode).toBe(200);
    for (const token of [shipper, driver]) {
      expect(await view(token, id)).toMatchObject({ status: 'completed', shipperConfirmedAt: null });
    }
    const later = await confirm(shipper, id);
    expect(later.statusCode).toBe(200);
    expect(later.json().shipperConfirmedAt).toBeTruthy();
    expect((await view(driver, id)).shipperConfirmedAt).toBe(later.json().shipperConfirmedAt);
  });

  it('refuses a driver, and refuses a customer who did not book it', async () => {
    const { id } = await deliveredJob();

    const byDriver = await confirm(driver, id);
    expect(byDriver.statusCode).toBe(403);
    expect(byDriver.json().error.code).toBe('forbidden');

    const byOtherShipper = await confirm(shipper2, id);
    expect(byOtherShipper.statusCode).toBe(403);

    // Neither refusal moved the job.
    expect((await view(shipper, id)).status).toBe('delivered');
  });

  it('refuses a move that has not been delivered yet', async () => {
    const { job } = await makeJob(h.app, shipper);
    const res = await confirm(shipper, job.id as string);
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('receipt_not_confirmable');
    expect((await view(shipper, job.id as string)).status).toBe('requested');
  });

  it('is idempotent: a second tap changes nothing and records nothing twice', async () => {
    const { id } = await deliveredJob();

    const first = await confirm(shipper, id);
    expect(first.statusCode).toBe(200);
    const confirmedAt = first.json().shipperConfirmedAt;

    const second = await confirm(shipper, id);
    expect(second.statusCode).toBe(200);
    expect(second.json().status).toBe('completed');
    // The same stamp, not a new one: the second call is a replay, not a second fact.
    expect(second.json().shipperConfirmedAt).toBe(confirmedAt);

    const events = h.db
      .prepare("SELECT count(*) AS n FROM job_events WHERE job_id = ? AND type = 'shipper_confirmed'")
      .get(id) as { n: number };
    expect(events.n).toBe(1);
    const transitions = h.db
      .prepare("SELECT count(*) AS n FROM job_events WHERE job_id = ? AND type = 'receipt_confirmed'")
      .get(id) as { n: number };
    expect(transitions.n).toBe(1);
  });

  it('refuses to paper over an open complaint', async () => {
    const { id } = await deliveredJob();
    // A complaint under review, as the desk holds it: the flag the endpoint reads.
    // The route that raises it has its own tests; this one is about the guard.
    h.db
      .prepare("UPDATE jobs SET dispute_flagged = 1, dispute_reason = 'damaged on arrival', dispute_raised_at = ? WHERE id = ?")
      .run(new Date().toISOString(), id);
    expect((await view(shipper, id)).dispute).toBeTruthy();

    const res = await confirm(shipper, id);
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('already_disputed');
    expect((await view(shipper, id)).status).toBe('delivered');
  });
});
