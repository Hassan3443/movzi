/**
 * The condition photos used to be uploaded with the proof of delivery, at the door, where
 * they prove nothing about the goods before loading. They are captured at pickup now, and
 * the proof checks that a baseline exists instead of asking for one again.
 */
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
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

let h: Harness;
let shipper: string;
let driver: string;
let png: Buffer;

beforeEach(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  driver = await login(h.app, DRIVER_PHONE);
  png = await pngBuffer();
});

afterEach(async () => {
  await h.app.close();
});

const advance = (jobId: string, to: string) =>
  h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${jobId}/advance`,
    headers: auth(driver),
    payload: { to },
  });

/** A job accepted and driven to the pickup. */
async function atPickup() {
  const { job } = await makeJob(h.app, shipper);
  await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
  await advance(job.id, 'en_route_pickup');
  await advance(job.id, 'at_pickup');
  const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
  const body = view.json();
  return { jobId: job.id as string, lat: body.pickup.lat as number, lng: body.pickup.lng as number };
}

function capture(
  jobId: string,
  fields: Record<string, string>,
  photos = 1,
  token: string = driver,
) {
  const files = Array.from({ length: photos }, (_, i) => ({
    field: 'photos',
    filename: `pickup-${i}.png`,
    mime: 'image/png',
    data: png,
  }));
  const body = multipart(fields, files);
  return h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${jobId}/condition`,
    headers: { ...auth(token), ...body.headers },
    payload: body.payload,
  });
}

describe('pickup condition photos', () => {
  it('stores the goods at pickup and shows them on the job', async () => {
    const { jobId, lat, lng } = await atPickup();
    const res = await capture(jobId, { lat: String(lat), lng: String(lng) }, 2);
    expect(res.statusCode).toBe(200);
    expect(res.json().photos).toHaveLength(2);
    expect(res.json().photos[0]).toContain('/uploads/cnd_');
    expect(res.json().distanceM).toBeLessThan(500);

    const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${jobId}`, headers: auth(driver) });
    expect(view.json().condition.photos).toHaveLength(2);
    expect(view.json().condition.capturedAt).toBeTruthy();
    expect(view.json().actions.canCaptureCondition).toBe(true);
  });

  it('needs at least one photo and no more than four', async () => {
    const { jobId, lat, lng } = await atPickup();
    const none = await capture(jobId, { lat: String(lat), lng: String(lng) }, 0);
    expect(none.statusCode).toBe(422);
    expect(none.json().error.code).toBe('pod_condition');

    const tooMany = await capture(jobId, { lat: String(lat), lng: String(lng) }, 5);
    expect(tooMany.statusCode).toBe(422);
    expect(tooMany.json().error.message).toContain('between 1 and 4');
  });

  it('refuses photos taken away from the pickup zone', async () => {
    const { jobId, lat, lng } = await atPickup();
    const res = await capture(jobId, { lat: String(lat + 0.2), lng: String(lng + 0.2) });
    expect(res.statusCode).toBe(422);
    expect(res.json().error.code).toBe('pod_condition');
    expect(res.json().error.message).toContain('pickup zone');
  });

  it('refuses a capture before the driver is at the pickup', async () => {
    const { job } = await makeJob(h.app, shipper);
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
    const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
    const res = await capture(job.id, {
      lat: String(view.json().pickup.lat),
      lng: String(view.json().pickup.lng),
    });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('illegal_transition');
  });

  it('is only for the assigned driver', async () => {
    const { jobId, lat, lng } = await atPickup();
    const res = await capture(jobId, { lat: String(lat), lng: String(lng) }, 1, shipper);
    expect(res.statusCode).toBe(403);
  });

  it('accepts a queued capture that arrives in transit, and refuses a stale one', async () => {
    const { jobId, lat, lng } = await atPickup();
    await advance(jobId, 'loaded');
    await advance(jobId, 'in_transit');

    const stale = await capture(jobId, {
      lat: String(lat),
      lng: String(lng),
      capturedAt: new Date(Date.now() - 3 * 3_600_000).toISOString(),
    });
    expect(stale.statusCode).toBe(409);
    expect(stale.json().error.code).toBe('pod_stale');

    const replayed = await capture(jobId, {
      lat: String(lat),
      lng: String(lng),
      capturedAt: new Date(Date.now() - 5 * 60_000).toISOString(),
    });
    expect(replayed.statusCode).toBe(200);
  });
});

describe('a job cannot reach the dropoff without its pickup evidence', () => {
  async function inTransitWithoutCondition() {
    const { job } = await makeJob(h.app, shipper);
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
    for (const to of ['en_route_pickup', 'at_pickup', 'loaded', 'in_transit']) {
      expect((await advance(job.id, to)).statusCode).toBe(200);
    }
    const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
    return view.json();
  }

  it('refuses at_dropoff when the goods were never photographed at pickup', async () => {
    const job = await inTransitWithoutCondition();
    const res = await advance(job.id, 'at_dropoff');
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('condition_required');
    const after = h.db.prepare('SELECT status FROM jobs WHERE id = ?').get(job.id) as { status: string };
    expect(after.status).toBe('in_transit');
  });

  it('lets a job that was already stranded at the dropoff recover, flagged as late', async () => {
    const job = await inTransitWithoutCondition();
    // A job that got there before this check existed: put it at the dropoff directly.
    h.db.prepare("UPDATE jobs SET status = 'at_dropoff' WHERE id = ?").run(job.id);

    const condition = multipart(
      { lat: String(job.dropoff.lat), lng: String(job.dropoff.lng) },
      [{ field: 'photos', filename: 'c.png', mime: 'image/png', data: png }],
    );
    const captured = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/condition`,
      headers: { ...auth(driver), ...condition.headers },
      payload: condition.payload,
    });
    expect(captured.statusCode).toBe(200);
    expect(captured.json().photos).toHaveLength(1);

    const event = h.db
      .prepare("SELECT payload FROM job_events WHERE job_id = ? AND type = 'condition_captured_late'")
      .get(job.id) as { payload: string } | undefined;
    expect(event).toBeTruthy();
    expect(JSON.parse(event!.payload).late).toBe(true);

    // And the job can now be delivered instead of sitting there for ever.
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/pod/otp`,
      headers: auth(driver),
      payload: { code: job.podOtp },
    });
    const body = multipart({ lat: String(job.dropoff.lat), lng: String(job.dropoff.lng) }, [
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
    expect(proof.json().job.status).toBe('delivered');
  });
});
