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
import { commissionOwedFor, walletFor } from '../src/domain/ledger.js';

/**
 * Audit page 8: a cancellation before pickup appeared in the ops returns board as a
 * return, because the filter keyed on the driver's amount, which every job has from
 * booking. And the cash compensation was booked as collected the moment the move was
 * cancelled, though nobody had been handed anything.
 *
 * These tests pin the two facts the product now decides on: a recorded pickup, and a
 * payment event.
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

const advance = (jobId: string, to: string) =>
  h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${jobId}/advance`,
    headers: auth(driver),
    payload: { to },
  });

async function acceptedJob(payment: 'cod' | 'online' = 'cod') {
  const { job } = await makeJob(h.app, shipper, { paymentMethod: payment });
  const accepted = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/accept`,
    headers: auth(driver),
  });
  expect(accepted.statusCode).toBe(200);
  return accepted.json();
}

/** Walks a job to `loaded`, which is the state that records the pickup. */
async function loadedJob(payment: 'cod' | 'online' = 'cod') {
  const job = await acceptedJob(payment);
  for (const to of ['en_route_pickup', 'at_pickup']) await advance(job.id, to);
  const condition = multipart(
    { lat: String(job.pickup.lat), lng: String(job.pickup.lng) },
    [{ field: 'photos', filename: 'c.png', mime: 'image/png', data: png }],
  );
  const captured = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/condition`,
    headers: { ...auth(driver), ...condition.headers },
    payload: condition.payload,
  });
  expect(captured.statusCode).toBe(200);
  const loaded = await advance(job.id, 'loaded');
  expect(loaded.statusCode).toBe(200);
  return loaded.json();
}

const cancel = (jobId: string, reason = 'customer changed their mind') =>
  h.app.inject({ method: 'POST', url: `/api/v1/jobs/${jobId}/cancel`, headers: auth(shipper), payload: { reason } });

describe('a cancellation before pickup', () => {
  it('is free, has nothing to return, and never reaches the returns board', async () => {
    const job = await acceptedJob('cod');
    const cancelled = await cancel(job.id);
    expect(cancelled.statusCode).toBe(200);

    const body = cancelled.json();
    expect(body.cancellation).not.toBeNull();
    expect(body.cancellation.charge).toBe(0);
    expect(body.cancellation.compensation).toMatchObject({ amount: 0, status: 'not_due' });
    expect(body.cancellation.returnRequired).toBe(false);
    expect(body.cancellation.return).toBeNull();

    const board = await h.app.inject({ method: 'GET', url: '/api/v1/ops/returns?status=all', headers: auth(ops) });
    expect(board.statusCode).toBe(200);
    expect(board.json().returns.map((r: { id: string }) => r.id)).not.toContain(job.id);

    const rows = h.db.prepare('SELECT count(*) AS n FROM ledger_entries WHERE job_id = ?').get(job.id) as { n: number };
    expect(rows.n).toBe(0);
  });
});

describe('a cancellation after a recorded pickup', () => {
  it('charges the shipper, owes the driver in cash, and opens one return', async () => {
    const job = await loadedJob('cod');
    const cancelled = await cancel(job.id);
    expect(cancelled.statusCode).toBe(200);
    const body = cancelled.json();

    expect(body.cancellation.charge).toBe(body.pricing.total);
    expect(body.cancellation.compensation.amount).toBe(body.pricing.driverPayout);
    // Cash: the driver has not been handed it, so it is owed, not collected.
    expect(body.cancellation.compensation.status).toBe('owed');
    expect(body.cancellation.compensation.collectedAt).toBeNull();
    expect(body.cancellation.returnRequired).toBe(true);
    expect(body.cancellation.return).toBeNull();

    const board = await h.app.inject({ method: 'GET', url: '/api/v1/ops/returns', headers: auth(ops) });
    const row = board.json().returns.find((r: { id: string }) => r.id === job.id);
    expect(row).toBeTruthy();
    expect(row.open).toBe(true);
    expect(row.compensation).toBe(body.pricing.driverPayout);
    expect(row.compensationStatus).toBe('owed');

    // The platform's share of a cash charge is not a debt until the driver is paid.
    const feeRow = h.db
      .prepare("SELECT status FROM ledger_entries WHERE job_id = ? AND kind = 'cancellation_fee'")
      .get(job.id) as { status: string };
    expect(feeRow.status).toBe('pending');
  });

  it('settles only on a recorded payment, and then the platform share is owed', async () => {
    const job = await loadedJob('cod');
    await cancel(job.id);
    const owedBefore = commissionOwedFor(h.db, job.driverId);

    const collected = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/cancellation/collect`,
      headers: auth(driver),
      payload: { method: 'cash' },
    });
    expect(collected.statusCode).toBe(200);
    expect(collected.json().collectedAt).toBeTruthy();

    const feeRow = h.db
      .prepare("SELECT status, settled_at FROM ledger_entries WHERE job_id = ? AND kind = 'cancellation_fee'")
      .get(job.id) as { status: string; settled_at: string | null };
    expect(feeRow.status).toBe('settled');
    expect(feeRow.settled_at).toBeTruthy();

    // Now that he holds the money, his share of it is commission he owes.
    expect(commissionOwedFor(h.db, job.driverId)).toBeGreaterThan(owedBefore);

    const again = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/cancellation/collect`,
      headers: auth(driver),
      payload: { method: 'cash' },
    });
    expect(again.statusCode).toBe(409);
    expect(again.json().error.code).toBe('already_collected');
  });

  it('credits the driver at once when the shipper paid online, because the money is held', async () => {
    const job = await loadedJob('online');
    const cancelled = await cancel(job.id);
    const body = cancelled.json();
    expect(body.cancellation.compensation.status).toBe('collected');
    expect(body.cancellation.platformFee.status).toBe('settled');

    const fee = h.db
      .prepare("SELECT status, channel FROM ledger_entries WHERE job_id = ? AND kind = 'cancellation_fee'")
      .get(job.id) as { status: string; channel: string };
    expect(fee).toMatchObject({ status: 'settled', channel: 'wallet' });
  });

  it('closes the return once, with who brought it back and when', async () => {
    const job = await loadedJob('cod');
    await cancel(job.id);

    const first = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/return`,
      headers: auth(driver),
      payload: { receiver: 'Hoda Kamel', note: 'left with the building guard' },
    });
    expect(first.statusCode).toBe(200);
    expect(first.json().returnedAt).toBeTruthy();
    expect(first.json().job.cancellation.return.receiver).toBe('Hoda Kamel');

    const twice = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/return`,
      headers: auth(driver),
      payload: {},
    });
    expect(twice.statusCode).toBe(409);
    expect(twice.json().error.code).toBe('return_already_recorded');

    // The board moves it from open to closed, and it is still there to read.
    const open = await h.app.inject({ method: 'GET', url: '/api/v1/ops/returns', headers: auth(ops) });
    expect(open.json().returns.map((r: { id: string }) => r.id)).not.toContain(job.id);
    const closed = await h.app.inject({ method: 'GET', url: '/api/v1/ops/returns?status=closed', headers: auth(ops) });
    const row = closed.json().returns.find((r: { id: string }) => r.id === job.id);
    expect(row).toBeTruthy();
    expect(row.open).toBe(false);
    expect(row.receiver).toBe('Hoda Kamel');
  });

  it('refuses a return on a move that was never picked up', async () => {
    const job = await acceptedJob('cod');
    await cancel(job.id);
    const res = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/return`,
      headers: auth(driver),
      payload: {},
    });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('return_not_required');
  });

  it('keeps an open return on the board however old the move is', async () => {
    const job = await loadedJob('cod');
    await cancel(job.id);
    // A week old, still not returned: the board must not age it out.
    h.db
      .prepare('UPDATE jobs SET created_at = ?, cancelled_at = ? WHERE id = ?')
      .run(new Date(Date.now() - 7 * 86_400_000).toISOString(), new Date(Date.now() - 7 * 86_400_000).toISOString(), job.id);
    const board = await h.app.inject({ method: 'GET', url: '/api/v1/ops/returns', headers: auth(ops) });
    expect(board.json().returns.map((r: { id: string }) => r.id)).toContain(job.id);
  });

  it('never shows a phantom payout in the driver wallet for money he has not been given', async () => {
    const job = await loadedJob('cod');
    await cancel(job.id);
    const wallet = walletFor(h.db, job.driverId);
    expect(wallet.owedToYou).toBeGreaterThanOrEqual(job.pricing.driverPayout);
    const phantom = wallet.entries.filter(
      (e) => e.jobId === job.id && e.kind === 'cancellation_fee' && e.status === 'settled',
    );
    expect(phantom).toHaveLength(0);
  });
});

/**
 * Hassan's three tiers (19 Dec 2026): free before a driver reaches the door, a trip fee
 * of 10% of the move (30 EGP floor, 100 EGP ceiling, all to the driver, no commission)
 * once he is there and nothing is loaded, and the move's total with a return after
 * loading.
 */
describe('the trip fee before loading', () => {
  /** A job whose driver has recorded the arrival at the pickup and not loaded. */
  async function atPickup(payment: 'cod' | 'online' = 'cod') {
    const job = await acceptedJob(payment);
    for (const to of ['en_route_pickup', 'at_pickup']) await advance(job.id, to);
    return job;
  }

  it('charges 10% of the move, all to the driver, with no return and no commission', async () => {
    const job = await atPickup('cod');
    const cancelled = await cancel(job.id);
    expect(cancelled.statusCode).toBe(200);
    const body = cancelled.json();
    const expectedFee = Math.min(100, Math.max(30, Math.round(body.pricing.total * 0.1)));

    expect(body.cancellation.tier).toBe('trip_fee');
    expect(body.cancellation.charge).toBe(expectedFee);
    expect(body.cancellation.compensation.amount).toBe(expectedFee);
    expect(body.cancellation.compensation.status).toBe('owed');
    expect(body.cancellation.platformFee.amount).toBe(0);
    expect(body.cancellation.returnRequired).toBe(false);

    const rows = h.db
      .prepare('SELECT kind, amount, status FROM ledger_entries WHERE job_id = ?')
      .all(job.id) as { kind: string; amount: number; status: string }[];
    // One row: the fee. No commission, because MOVZI takes nothing on a move that
    // never happened.
    expect(rows).toHaveLength(1);
    expect(rows[0]).toMatchObject({ kind: 'cancellation_fee', amount: expectedFee, status: 'pending' });

    const board = await h.app.inject({ method: 'GET', url: '/api/v1/ops/returns?status=all', headers: auth(ops) });
    expect(board.json().returns.map((r: { id: string }) => r.id)).not.toContain(job.id);
  });

  it('settles the trip fee online, because the money is held', async () => {
    const job = await atPickup('online');
    const cancelled = await cancel(job.id);
    const body = cancelled.json();
    expect(body.cancellation.tier).toBe('trip_fee');
    expect(body.cancellation.compensation.status).toBe('collected');
    const row = h.db
      .prepare("SELECT kind, status, channel FROM ledger_entries WHERE job_id = ?")
      .get(job.id) as { kind: string; status: string; channel: string };
    expect(row).toMatchObject({ kind: 'cancellation_fee', status: 'settled', channel: 'wallet' });
  });

  it('floors the fee at 30 and caps it at 100', async () => {
    // The fee is a function of the move's total; exercise the boundaries directly so
    // the arithmetic is pinned without having to book a 1,000 EGP move.
    const { tripFeeFor } = await import('../src/domain/cancellation.js');
    expect(tripFeeFor(200)).toBe(30); // 20 -> floored
    expect(tripFeeFor(300)).toBe(30); // exactly the floor
    expect(tripFeeFor(450)).toBe(45); // in the band
    expect(tripFeeFor(1000)).toBe(100); // exactly the ceiling
    expect(tripFeeFor(1400)).toBe(100); // capped
  });

  it('is free while the driver is still on his way, and free with no driver', async () => {
    // Assigned, not arrived: the fee starts when the arrival is recorded.
    const assigned = await acceptedJob('cod');
    const first = await cancel(assigned.id);
    expect(first.json().cancellation.tier).toBe('free');
    expect(first.json().cancellation.charge).toBe(0);

    // No driver at all.
    const { job } = await makeJob(h.app, shipper, { paymentMethod: 'cod' });
    const second = await cancel(job.id);
    expect(second.json().cancellation.tier).toBe('free');
    expect(second.json().cancellation.charge).toBe(0);
  });

  it('keeps the after-loading tier unchanged: the total, the share, the return', async () => {
    const job = await loadedJob('cod');
    const body = (await cancel(job.id)).json();
    expect(body.cancellation.tier).toBe('after_loading');
    expect(body.cancellation.charge).toBe(body.pricing.total);
    expect(body.cancellation.compensation.amount).toBe(body.pricing.driverPayout);
    expect(body.cancellation.platformFee.amount).toBe(body.pricing.commission);
    expect(body.cancellation.returnRequired).toBe(true);
  });
});
