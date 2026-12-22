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

/**
 * Audit page 11: deciding one dispute wrote two events, and a different decision sent
 * to an already-closed dispute changed the result. Two reviewers on the same complaint
 * now produce one decision, the second is shown the saved one, and the money the
 * decision moves is a tracked line of its own.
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

/** A completed job, then a dispute on it: the state ops actually reviews. */
async function disputedJob() {
  const { job } = await makeJob(h.app, shipper);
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

  const dispute = multipart(
    { reason: 'The wardrobe arrived with a broken door.' },
    [{ field: 'photos', filename: 'd.png', mime: 'image/png', data: png }],
  );
  const raised = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/dispute`,
    headers: { ...auth(shipper), ...dispute.headers },
    payload: dispute.payload,
  });
  expect(raised.statusCode).toBe(200);
  return raised.json();
}

const decide = (jobId: string, payload: Record<string, unknown>) =>
  h.app.inject({ method: 'POST', url: `/api/v1/ops/jobs/${jobId}/resolve`, headers: auth(ops), payload });

const events = (jobId: string, type: string) =>
  h.db.prepare('SELECT * FROM job_events WHERE job_id = ? AND type = ? ORDER BY at').all(jobId, type) as {
    id: string;
    payload: string;
  }[];

describe('deciding a dispute', () => {
  it('writes one decision event, not two', async () => {
    const job = await disputedJob();
    const res = await decide(job.id, { outcome: 'upheld_shipper', note: 'Door was damaged in transit', amount: 150 });
    expect(res.statusCode).toBe(200);
    expect(res.json().status).toBe('completed');
    expect(events(job.id, 'dispute_resolved')).toHaveLength(1);
  });

  it('refuses a second, different decision and shows the saved one', async () => {
    const job = await disputedJob();
    const first = await decide(job.id, { outcome: 'upheld_shipper', note: 'Door was damaged in transit', amount: 150 });
    expect(first.statusCode).toBe(200);

    const second = await decide(job.id, { outcome: 'split', note: 'Maybe both sides are right', amount: 75 });
    expect(second.statusCode).toBe(409);
    expect(second.json().error.code).toBe('dispute_already_resolved');
    expect(second.json().error.details).toMatchObject({ outcome: 'upheld_shipper' });

    const saved = h.db
      .prepare('SELECT dispute_outcome FROM jobs WHERE id = ?')
      .get(job.id) as { dispute_outcome: string };
    expect(saved.dispute_outcome).toBe('upheld_shipper');
    expect(events(job.id, 'dispute_resolved')).toHaveLength(1);
  });

  it('replays the same decision when the reviewer retries with the same key', async () => {
    const job = await disputedJob();
    const payload = {
      outcome: 'upheld_driver',
      note: 'Photos show the goods arrived as loaded',
      decisionKey: 'dispute-key-1',
    };
    const first = await decide(job.id, payload);
    expect(first.statusCode).toBe(200);
    const retry = await decide(job.id, payload);
    expect(retry.statusCode).toBe(200);
    expect(retry.json().dispute.outcome).toBe('upheld_driver');
    expect(events(job.id, 'dispute_resolved')).toHaveLength(1);
  });

  it('tracks the money a decision moves, instead of only a note', async () => {
    const job = await disputedJob();
    const res = await decide(job.id, {
      outcome: 'upheld_shipper',
      note: 'Broken door, refunding the repair',
      amount: 200,
      paidTo: 'shipper',
    });
    expect(res.statusCode).toBe(200);
    expect(res.json().dispute.settlement).toMatchObject({ amount: 200, paidTo: 'shipper', status: 'pending' });
    expect(events(job.id, 'dispute_settlement')).toHaveLength(1);

    const list = await h.app.inject({ method: 'GET', url: '/api/v1/ops/disputes', headers: auth(ops) });
    const row = list.json().disputes.find((d: { jobId: string }) => d.jobId === job.id);
    expect(row.settlement).toMatchObject({ amount: 200, status: 'pending' });
    expect(row.resolvedBy).toBeTruthy();
  });

  it('will not record money going nowhere', async () => {
    const job = await disputedJob();
    const res = await decide(job.id, { outcome: 'split', note: 'Both sides carry a share', amount: 100 });
    expect(res.statusCode).toBe(400);
    expect(res.json().error.message).toContain('paidTo');
  });
});
