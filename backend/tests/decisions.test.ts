import { afterEach, beforeEach, describe, expect, it } from 'vitest';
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
import { walletFor } from '../src/domain/ledger.js';

/**
 * Hassan's four decisions (20 Dec 2026): working areas, the cash collection at the
 * door, appeals against a resolved complaint, and the paged operations queues. Each
 * block below is the rule as he wrote it, checked against the backend that enforces it.
 */
let h: Harness;
let shipper: string;
let driver: string;
let ops: string;
let png: Buffer;

beforeEach(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  driver = await login(h.app, DRIVER_PHONE);
  ops = await login(h.app, OPS_PHONE);
  png = await pngBuffer();
});

afterEach(async () => {
  await h.app.close();
});

const advance = (id: string, to: string) =>
  h.app.inject({ method: 'POST', url: `/api/v1/jobs/${id}/advance`, headers: auth(driver), payload: { to } });

/** A job driven all the way to the door. The cash is recorded only when asked for. */
async function jobAtDoor(paymentMethod: 'cod' | 'online' = 'online') {
  const { job } = await makeJob(h.app, shipper, { paymentMethod });
  const accepted = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/accept`,
    headers: auth(driver),
  });
  expect(accepted.statusCode).toBe(200);
  for (const to of ['en_route_pickup', 'at_pickup']) await advance(job.id, to);
  const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
  const condition = multipart({ lat: String(view.json().pickup.lat), lng: String(view.json().pickup.lng) }, [
    { field: 'photos', filename: 'c.png', mime: 'image/png', data: png },
  ]);
  const captured = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/condition`,
    headers: { ...auth(driver), ...condition.headers },
    payload: condition.payload,
  });
  expect(captured.statusCode).toBe(200);
  for (const to of ['loaded', 'in_transit', 'at_dropoff']) await advance(job.id, to);
  const atDoor = await h.app.inject({
    method: 'GET',
    url: `/api/v1/jobs/${job.id}`,
    headers: auth(shipper),
  });
  const { podOtp, dropoff } = atDoor.json();
  await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/pod/otp`,
    headers: auth(driver),
    payload: { code: podOtp },
  });
  return { job: atDoor.json(), dropoff };
}

function submitProof(jobId: string, dropoff: { lat: number; lng: number }) {
  const body = multipart({ lat: String(dropoff.lat), lng: String(dropoff.lng) }, [
    { field: 'photos', filename: 'p.png', mime: 'image/png', data: png },
    { field: 'signature', filename: 's.png', mime: 'image/png', data: png },
  ]);
  return h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${jobId}/pod`,
    headers: { ...auth(driver), ...body.headers },
    payload: body.payload,
  });
}

describe('1A working areas', () => {
  it('starts every driver on all areas, with the supported list beside it', async () => {
    const res = await h.app.inject({ method: 'GET', url: '/api/v1/driver/areas', headers: auth(driver) });
    expect(res.statusCode).toBe(200);
    const body = res.json();
    expect(body.all).toBe(true);
    expect(body.zoneIds).toEqual([]);
    expect(body.zones.length).toBeGreaterThan(1);
  });

  it('narrows the open offers to the chosen pickup areas and keeps my own jobs', async () => {
    const put = await h.app.inject({
      method: 'PUT',
      url: '/api/v1/driver/areas',
      headers: auth(driver),
      payload: { all: false, zoneIds: ['zn_nasr_city'] },
    });
    expect(put.statusCode).toBe(200);
    expect(put.json().all).toBe(false);

    const inside = await makeJob(h.app, shipper, { paymentMethod: 'online', pickupZoneId: 'zn_nasr_city' });
    const outside = await makeJob(h.app, shipper, {
      paymentMethod: 'online',
      pickupZoneId: 'zn_heliopolis',
      dropoffZoneId: 'zn_maadi',
    });
    const list = await h.app.inject({ method: 'GET', url: '/api/v1/jobs', headers: auth(driver) });
    const ids = (list.json().jobs as { id: string }[]).map((j) => j.id);
    expect(ids).toContain(inside.job.id);
    expect(ids).not.toContain(outside.job.id);

    // A job already accepted is never filtered out by a later change of areas.
    const accepted = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${outside.job.id}/accept`,
      headers: auth(driver),
    });
    expect(accepted.statusCode).toBe(200);
    const after = await h.app.inject({ method: 'GET', url: '/api/v1/jobs', headers: auth(driver) });
    expect((after.json().jobs as { id: string }[]).map((j) => j.id)).toContain(outside.job.id);

    const reset = await h.app.inject({
      method: 'PUT',
      url: '/api/v1/driver/areas',
      headers: auth(driver),
      payload: { all: true },
    });
    expect(reset.json().all).toBe(true);
  });

  it('refuses an empty list and an area that does not exist', async () => {
    const empty = await h.app.inject({
      method: 'PUT',
      url: '/api/v1/driver/areas',
      headers: auth(driver),
      payload: { all: false, zoneIds: [] },
    });
    expect(empty.statusCode).toBe(400);
    expect(empty.json().error.code).toBe('areas_empty');
    const unknown = await h.app.inject({
      method: 'PUT',
      url: '/api/v1/driver/areas',
      headers: auth(driver),
      payload: { all: false, zoneIds: ['zn_nowhere'] },
    });
    expect(unknown.statusCode).toBe(400);
  });
});

describe('2 cash collection at the door', () => {
  it('refuses to complete a cash job nobody confirmed, and never invents the money', async () => {
    const { job, dropoff } = await jobAtDoor('cod');
    const before = walletFor(h.db, 'usr_drv_mahmoud');
    const res = await submitProof(job.id, dropoff);
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('cash_collection_required');
    expect(walletFor(h.db, 'usr_drv_mahmoud').balance).toBe(before.balance);
    expect(
      h.db.prepare('SELECT count(*) AS n FROM ledger_entries WHERE job_id = ?').get(job.id) as { n: number },
    ).toEqual({ n: 0 });
  });

  it('records the collection once, replays the same key, and refuses a second confirmation', async () => {
    const { job, dropoff } = await jobAtDoor('cod');
    const first = await h.app.inject({
      method: 'POST',
      url: `/api/v1/driver/jobs/${job.id}/cash-collection`,
      headers: auth(driver),
      payload: { status: 'collected', key: `key-${job.id}` },
    });
    expect(first.statusCode).toBe(200);
    expect(first.json().cash.status).toBe('collected');
    expect(first.json().cash.amount).toBe(job.pricing.total);

    const replay = await h.app.inject({
      method: 'POST',
      url: `/api/v1/driver/jobs/${job.id}/cash-collection`,
      headers: auth(driver),
      payload: { status: 'collected', key: `key-${job.id}` },
    });
    expect(replay.statusCode).toBe(200);
    expect(replay.json().replayed).toBe(true);

    const second = await h.app.inject({
      method: 'POST',
      url: `/api/v1/driver/jobs/${job.id}/cash-collection`,
      headers: auth(driver),
      payload: { status: 'collected', key: `other-${job.id}` },
    });
    expect(second.statusCode).toBe(409);
    expect(second.json().error.code).toBe('cash_already_confirmed');

    const done = await submitProof(job.id, dropoff);
    expect(done.statusCode).toBe(200);
    expect(done.json().job.status).toBe('delivered');
    const rows = h.db
      .prepare("SELECT kind FROM ledger_entries WHERE job_id = ? AND kind = 'cash_commission_owed'")
      .all(job.id) as { kind: string }[];
    expect(rows).toHaveLength(1);
    expect(done.json().job.cash.status).toBe('collected');
  });

  it('takes an exception instead of a false confirmation', async () => {
    const { job, dropoff } = await jobAtDoor('cod');
    const missing = await h.app.inject({
      method: 'POST',
      url: `/api/v1/driver/jobs/${job.id}/cash-collection`,
      headers: auth(driver),
      payload: { status: 'refused' },
    });
    expect(missing.statusCode).toBe(400);
    const refused = await h.app.inject({
      method: 'POST',
      url: `/api/v1/driver/jobs/${job.id}/cash-collection`,
      headers: auth(driver),
      payload: { status: 'refused', note: 'Customer refused to pay and shut the door', key: `k2-${job.id}` },
    });
    expect(refused.statusCode).toBe(200);
    expect(refused.json().cash.status).toBe('refused');
    expect(refused.json().cash.outstanding).toBe(job.pricing.total);
    const done = await submitProof(job.id, dropoff);
    expect(done.statusCode).toBe(200);
    expect(h.db.prepare('SELECT status FROM jobs WHERE id=?').get(job.id).status).toBe('disputed');
    expect(h.db.prepare('SELECT count(*) n FROM ledger_entries WHERE job_id=?').get(job.id).n).toBe(0);
  });

  it('a prepaid job has no cash to collect', async () => {
    const { job } = await jobAtDoor('online');
    const res = await h.app.inject({
      method: 'POST',
      url: `/api/v1/driver/jobs/${job.id}/cash-collection`,
      headers: auth(driver),
      payload: { status: 'collected', key: `k3-${job.id}` },
    });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('cash_not_applicable');
  });
});

describe('3 appeals', () => {
  async function resolvedComplaint() {
    const { job, dropoff } = await jobAtDoor('online');
    const done = await submitProof(job.id, dropoff);
    expect(done.statusCode).toBe(200);
    const dispute = multipart(
      { reason: 'The wardrobe arrived cracked down one side' },
      [{ field: 'photos', filename: 'd.png', mime: 'image/png', data: png }],
    );
    const raised = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/dispute`,
      headers: { ...auth(shipper), ...dispute.headers },
      payload: dispute.payload,
    });
    expect(raised.statusCode).toBe(200);
    const decided = await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/jobs/${job.id}/resolve`,
      headers: auth(ops),
      payload: { outcome: 'upheld_driver', note: 'The photos at pickup show the crack already there' },
    });
    expect(decided.statusCode).toBe(200);
    return job;
  }

  it('lets the customer appeal once inside the window, with a reason', async () => {
    const job = await resolvedComplaint();
    const state = await h.app.inject({
      method: 'GET',
      url: `/api/v1/jobs/${job.id}/appeal`,
      headers: auth(shipper),
    });
    expect(state.statusCode).toBe(200);
    expect(state.json().eligible).toBe(true);
    expect(state.json().windowHours).toBe(72);

    const raised = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/appeal`,
      headers: auth(shipper),
      payload: { reason: 'The crack is new: it is on the other side from the pickup photo' },
    });
    expect(raised.statusCode).toBe(200);
    expect(raised.json().appeal.status).toBe('open');
    const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
    expect(view.json().dispute.outcome).toBe('upheld_driver');

    const again = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/appeal`,
      headers: auth(shipper),
      payload: { reason: 'One more look please, the decision is still wrong' },
    });
    expect(again.statusCode).toBe(409);
    expect(again.json().error.code).toBe('appeal_already_appealed');
  });

  it('closes the window when it has passed', async () => {
    const job = await resolvedComplaint();
    h.db.prepare("UPDATE app_settings SET value = '1' WHERE key = 'appeal_window_hours'").run();
    h.db
      .prepare('UPDATE jobs SET resolved_at = ? WHERE id = ?')
      .run(new Date(Date.now() - 3 * 3600_000).toISOString(), job.id);
    const state = await h.app.inject({
      method: 'GET',
      url: `/api/v1/jobs/${job.id}/appeal`,
      headers: auth(shipper),
    });
    expect(state.json().eligible).toBe(false);
    expect(state.json().reason).toBe('window_closed');
    const raised = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/appeal`,
      headers: auth(shipper),
      payload: { reason: 'Please look at this again, the crack was new' },
    });
    expect(raised.statusCode).toBe(409);
    expect(raised.json().error.code).toBe('appeal_window_closed');
    h.db.prepare("UPDATE app_settings SET value = '72' WHERE key = 'appeal_window_hours'").run();
  });

  it('a decision needs a different operator, and a second decision is refused', async () => {
    const job = await resolvedComplaint();
    const raised = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/appeal`,
      headers: auth(shipper),
      payload: { reason: 'The crack is on the other side from the pickup photo' },
    });
    const appealId = raised.json().appeal.id as string;

    const self = await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/appeals/${appealId}/decide`,
      headers: auth(ops),
      payload: { outcome: 'overturned', note: 'Reversing my own decision' },
    });
    expect(self.statusCode).toBe(409);
    expect(self.json().error.code).toBe('appeal_needs_another_operator');

    const otherPhone = '+201000000077';
    h.db
      .prepare(
        "INSERT INTO users (id, phone, name, role, created_at) VALUES ('usr_ops_two', ?, 'Hala Fathy', 'ops', ?)",
      )
      .run(otherPhone, new Date().toISOString());
    const otherOps = await login(h.app, otherPhone);
    const decided = await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/appeals/${appealId}/decide`,
      headers: auth(otherOps),
      payload: {
        outcome: 'overturned',
        note: 'The crack is not in the pickup photos: refund agreed',
        settlement: { amount: 150, paidTo: 'shipper' },
      },
    });
    expect(decided.statusCode).toBe(200);
    expect(decided.json().appeal.status).toBe('overturned');

    const twice = await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/appeals/${appealId}/decide`,
      headers: auth(otherOps),
      payload: { outcome: 'upheld', note: 'changed my mind' },
    });
    expect(twice.statusCode).toBe(409);
    expect(twice.json().error.code).toBe('appeal_already_decided');

    const corrections = h.db
      .prepare("SELECT count(*) AS n FROM job_events WHERE job_id = ? AND type = 'appeal_settlement'")
      .get(job.id) as { n: number };
    expect(corrections.n).toBe(1);
    const queue = await h.app.inject({
      method: 'GET',
      url: '/api/v1/ops/appeals?status=all',
      headers: auth(ops),
    });
    expect(queue.json().appeals.some((a: { id: string }) => a.id === appealId)).toBe(true);
  });
});

describe('4 paged operations queues', () => {
  it('returns a page, a total and a stable order, and searches on the server', async () => {
    const first = await h.app.inject({
      method: 'GET',
      url: '/api/v1/ops/kyc?status=all&pageSize=20&page=1',
      headers: auth(ops),
    });
    expect(first.statusCode).toBe(200);
    const body = first.json();
    expect(body.pageSize).toBe(20);
    expect(body.page).toBe(1);
    expect(typeof body.total).toBe('number');
    expect(body.queue.length).toBeLessThanOrEqual(20);
    expect(body.counts.pending).toBeGreaterThanOrEqual(0);

    const again = await h.app.inject({
      method: 'GET',
      url: '/api/v1/ops/kyc?status=all&pageSize=20&page=1',
      headers: auth(ops),
    });
    expect(again.json().queue.map((r: { submissionId: string }) => r.submissionId)).toEqual(
      body.queue.map((r: { submissionId: string }) => r.submissionId),
    );

    const search = await h.app.inject({
      method: 'GET',
      url: '/api/v1/ops/kyc?status=all&q=كريم',
      headers: auth(ops),
    });
    expect(search.statusCode).toBe(200);
    expect(search.json().total).toBeLessThanOrEqual(body.total);
  });

  it('pages every queue with the same contract', async () => {
    const urls = [
      '/api/v1/ops/disputes?page=1&pageSize=20',
      '/api/v1/ops/appeals?status=all&page=1&pageSize=20',
      '/api/v1/ops/returns?status=all&page=1&pageSize=20',
      '/api/v1/ops/payouts?status=all&page=1&pageSize=20',
      '/api/v1/ops/remittances?status=all&page=1&pageSize=20',
    ];
    for (const url of urls) {
      const res = await h.app.inject({ method: 'GET', url, headers: auth(ops) });
      expect(res.statusCode, url).toBe(200);
      const body = res.json();
      expect(body.pageSize, url).toBe(20);
      expect(typeof body.total, url).toBe('number');
      expect(typeof body.pages, url).toBe('number');
      expect(typeof body.hasMore, url).toBe('boolean');
    }
  });
});
