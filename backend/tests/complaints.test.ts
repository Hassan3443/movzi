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
 * The customer's own view of a complaint (coverage spec §9-10).
 *
 * These routes exist because a shipper could raise a complaint and then had no way to
 * read it back: the only complaint list in the system was the ops desk's. The tests
 * that matter here are not the happy path, they are the two ways this could leak -
 * a list that returns someone else's cases, and a detail route that says "forbidden"
 * for a job that exists, which tells the caller the id is real.
 */
let h: Harness;
let shipper: string;
let shipper2: string;
let driver: string;
let ops: string;
let png: Buffer;

beforeAll(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  shipper2 = await login(h.app, SHIPPER2_PHONE);
  driver = await login(h.app, DRIVER_PHONE);
  ops = await login(h.app, OPS_PHONE);
  png = await pngBuffer();
});

afterAll(async () => {
  await h.app.close();
});

/** A delivered job with a complaint on it, for whichever customer booked it. */
async function complaintFor(customer: string, reason: string) {
  const { job } = await makeJob(h.app, customer);
  await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
  const advance = (to: string) =>
    h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/advance`, headers: auth(driver), payload: { to } });
  await advance('en_route_pickup');
  await advance('at_pickup');
  const condition = multipart({ lat: String(job.pickup.lat), lng: String(job.pickup.lng) }, [
    { field: 'photos', filename: 'c.png', mime: 'image/png', data: png },
  ]);
  await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/condition`,
    headers: { ...auth(driver), ...condition.headers },
    payload: condition.payload,
  });
  for (const to of ['loaded', 'in_transit', 'at_dropoff']) await advance(to);
  const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(customer) });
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
  await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/pod`,
    headers: { ...auth(driver), ...body.headers },
    payload: body.payload,
  });
  const dispute = multipart({ reason }, [{ field: 'photos', filename: 'd.png', mime: 'image/png', data: png }]);
  const raised = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/dispute`,
    headers: { ...auth(customer), ...dispute.headers },
    payload: dispute.payload,
  });
  expect(raised.statusCode).toBe(200);
  return job.id as string;
}

const list = (token: string, query = '') =>
  h.app.inject({ method: 'GET', url: `/api/v1/complaints${query}`, headers: auth(token) });
const detail = (token: string, id: string) =>
  h.app.inject({ method: 'GET', url: `/api/v1/complaints/${id}`, headers: auth(token) });

describe('a customer reads their own complaints', () => {
  it('lists the complaint with the move it is about', async () => {
    const jobId = await complaintFor(shipper, 'The wardrobe arrived with a broken door.');
    const res = await list(shipper);
    expect(res.statusCode).toBe(200);
    const body = res.json();
    const row = body.complaints.find((c: { jobId: string }) => c.jobId === jobId);
    expect(row).toBeTruthy();
    expect(row.state).toBe('open');
    expect(row.reason).toContain('broken door');
    expect(row.pickup).toBeTruthy();
    expect(row.dropoff).toBeTruthy();
    // The customer's own photo, signed so an image tag can load it.
    expect(row.photos[0]).toContain('exp=');
    expect(body.counts.open).toBeGreaterThan(0);
  });

  it('never lists another customer\'s complaint', async () => {
    const mine = await complaintFor(shipper, 'A scratch on the table top.');
    const theirs = await complaintFor(shipper2, 'The mirror came cracked in two.');

    const asShipper = (await list(shipper)).json().complaints.map((c: { jobId: string }) => c.jobId);
    const asShipper2 = (await list(shipper2)).json().complaints.map((c: { jobId: string }) => c.jobId);

    expect(asShipper).toContain(mine);
    expect(asShipper).not.toContain(theirs);
    expect(asShipper2).toContain(theirs);
    expect(asShipper2).not.toContain(mine);

    // The counts are scoped too: a chip must not promise a case the list cannot show.
    const counts = (await list(shipper)).json().counts;
    expect(counts.all).toBe(asShipper.length);
  });

  it('filters by state on the server, not in the app', async () => {
    const jobId = await complaintFor(shipper, 'Two legs of the chair are loose.');
    const open = (await list(shipper, '?state=open')).json();
    expect(open.complaints.every((c: { state: string }) => c.state !== 'resolved')).toBe(true);

    await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/jobs/${jobId}/resolve`,
      headers: auth(ops),
      payload: { outcome: 'upheld_shipper', note: 'Loose legs confirmed', amount: 90 },
    });

    const resolved = (await list(shipper, '?state=resolved')).json();
    expect(resolved.complaints.map((c: { jobId: string }) => c.jobId)).toContain(jobId);
    const openAgain = (await list(shipper, '?state=open')).json();
    expect(openAgain.complaints.map((c: { jobId: string }) => c.jobId)).not.toContain(jobId);
  });

  it('answers 404, not 403, for a complaint that belongs to someone else', async () => {
    const theirs = await complaintFor(shipper2, 'The box was opened before it reached me.');
    const mine = await complaintFor(shipper, 'One drawer is missing a handle.');

    const other = await detail(shipper, theirs);
    const missing = await detail(shipper, 'job_does_not_exist_at_all');
    expect(other.statusCode).toBe(404);
    expect(missing.statusCode).toBe(404);
    // Identical, so the refusal cannot be used to tell a real id from a fake one.
    expect(other.json()).toEqual(missing.json());

    // A job that exists but carries no complaint is also a 404 here.
    const { job } = await makeJob(h.app, shipper);
    expect((await detail(shipper, job.id)).statusCode).toBe(404);

    const own = await detail(shipper, mine);
    expect(own.statusCode).toBe(200);
  });

  it('gives the customer the timeline, the decision and the money it promised', async () => {
    const jobId = await complaintFor(shipper, 'The lamp shade is dented on one side.');
    const before = (await detail(shipper, jobId)).json();
    const steps = before.timeline.map((s: { type: string; state: string }) => `${s.type}:${s.state}`);
    expect(steps).toContain('dispute_raised:done');
    // A decision that has not happened is not drawn as done.
    expect(steps).toContain('dispute_decision:pending');

    await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/jobs/${jobId}/resolve`,
      headers: auth(ops),
      payload: { outcome: 'upheld_shipper', note: 'Dent confirmed from the photos', amount: 120 },
    });

    const after = (await detail(shipper, jobId)).json();
    expect(after.complaint.state).toBe('resolved');
    expect(after.complaint.outcome).toBe('upheld_shipper');
    expect(after.complaint.note).toBe('Dent confirmed from the photos');
    // Approved and paid are two different facts, and the screen needs both.
    expect(after.complaint.compensation).toMatchObject({ amount: 120, status: 'pending' });
    expect(after.timeline.some((s: { type: string }) => s.type === 'dispute_resolved')).toBe(true);
    expect(after.timeline.some((s: { type: string; state: string }) => s.type === 'dispute_decision' && s.state === 'pending')).toBe(false);
  });

  it('says whether the customer can still appeal, and the appeal route does not confirm other people\'s jobs', async () => {
    const jobId = await complaintFor(shipper, 'The desk surface has a deep cut.');
    const theirs = await complaintFor(shipper2, 'A shelf bracket arrived bent.');

    // Not decided yet: there is nothing to appeal, and the route says why.
    const open = (await detail(shipper, jobId)).json();
    expect(open.appeal.eligible).toBe(false);
    expect(open.appeal.reason).toBe('not_resolved');

    await h.app.inject({
      method: 'POST',
      url: `/api/v1/ops/jobs/${jobId}/resolve`,
      headers: auth(ops),
      payload: { outcome: 'split', note: 'Partial refund agreed', amount: 60, paidTo: 'shipper' },
    });
    const decided = (await detail(shipper, jobId)).json();
    expect(decided.appeal.eligible).toBe(true);
    expect(decided.appeal.windowHours).toBeGreaterThan(0);
    expect(decided.appeal.deadline).toBeTruthy();

    // The appeal route used to answer 403 for someone else's job: that confirmed the id.
    const probe = await h.app.inject({
      method: 'GET',
      url: `/api/v1/jobs/${theirs}/appeal`,
      headers: auth(shipper),
    });
    expect(probe.statusCode).toBe(404);
  });
});
