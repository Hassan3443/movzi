import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import {
  DRIVER_PHONE,
  SHIPPER_PHONE,
  auth,
  capturePickupCondition,
  login,
  makeApp,
  makeJob,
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

const track = (token: string) => h.app.inject({ method: 'GET', url: `/api/v1/track/${token}` });

/** The link's credential: the shipper's own view of the job carries it. */
async function tokenFor(jobId: string): Promise<string> {
  const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${jobId}`, headers: auth(shipper) });
  return view.json().trackingToken;
}

describe('the receiver tracking link', () => {
  it('answers with no token, and carries only what the receiver needs', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    const res = await track(await tokenFor(job.id));
    expect(res.statusCode).toBe(200);

    const body = res.json();
    // The job id is deliberately not in this response: it is the credential other routes
    // treat as sensitive, the link is handed to a receiver who forwards it, and the page
    // never reads it. The test used to require it (audit page 14: an old test expecting a
    // field that was removed on purpose).
    expect(body).not.toHaveProperty('jobId');
    expect(body.status).toBe('requested');
    expect(body.pickup.name).toBe('Nasr City');
    expect(body.pickup.nameAr).toBe('مدينة نصر');
    expect(body.dropoff.name).toBe('Heliopolis');
    expect(body.driverName).toBeNull();
    expect(body).not.toHaveProperty('otp');

    // The link is the only credential, so it must not carry the receiver, the
    // street addresses or the money.
    expect(body).not.toHaveProperty('receiver');
    expect(body).not.toHaveProperty('pricing');
    expect(body.pickup.address).toBeUndefined();
    expect(JSON.stringify(body)).not.toContain(job.receiver.phone);
  });

  it('names the driver, first name only, once the job is taken', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver), payload: {} });

    const body = (await track(await tokenFor(job.id))).json();
    expect(body.status).toBe('assigned');
    expect(body.driverName).toBe('Mahmoud');
    expect(body).not.toHaveProperty('otp');
  });

  it('drops the code once the move is over', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/cancel`,
      headers: auth(shipper),
      payload: { reason: 'changed my mind' },
    });

    const body = (await track(await tokenFor(job.id))).json();
    expect(body.status).toBe('cancelled');
    expect(body).not.toHaveProperty('otp');
  });

  it('never carries the delivery code, even while the move is live', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver), payload: {} });
    for (const to of ['en_route_pickup', 'at_pickup']) {
      const step = await h.app.inject({
        method: 'POST',
        url: `/api/v1/jobs/${job.id}/advance`,
        headers: auth(driver),
        payload: { to },
      });
      expect(step.statusCode).toBe(200);
    }
    expect((await capturePickupCondition(h.app, driver, job.id, png)).statusCode).toBe(200);
    for (const to of ['loaded', 'in_transit', 'at_dropoff']) {
      const step = await h.app.inject({
        method: 'POST',
        url: `/api/v1/jobs/${job.id}/advance`,
        headers: auth(driver),
        payload: { to },
      });
      expect(step.statusCode).toBe(200);
    }

    const body = (await track(await tokenFor(job.id))).json();
    expect(body.status).toBe('at_dropoff');
    expect(body).not.toHaveProperty('otp');
    expect(JSON.stringify(body)).not.toContain(job.podOtp);
  });

  it('404s on a token that is not a job', async () => {
    const res = await track('notarealtoken');
    expect(res.statusCode).toBe(404);
  });

  it('does not accept the job id as the credential', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    // A driver knows this id: it is on every offer they are shown. It must buy nothing.
    const byId = await track(job.id);
    expect(byId.statusCode).toBe(404);
    // The token is a different, longer secret.
    const token = await tokenFor(job.id);
    expect(token).toBeTruthy();
    expect(token).not.toBe(job.id);
    // 16 base32 characters: 80 bits of entropy, and not a ULID-shaped id.
    expect(token.length).toBe(16);
    expect((await track(token)).statusCode).toBe(200);
  });

  it('never shows the token to a driver, even the one who won the job', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    const offer = await h.app.inject({
      method: 'GET',
      url: `/api/v1/jobs?status=requested`,
      headers: auth(driver),
    });
    const seen = offer.json().jobs.find((j: { id: string }) => j.id === job.id);
    expect(seen).toBeTruthy();
    expect(seen.trackingToken).toBeUndefined();

    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/accept`,
      headers: auth(driver),
      payload: {},
    });
    const assigned = await h.app.inject({
      method: 'GET',
      url: `/api/v1/jobs/${job.id}`,
      headers: auth(driver),
    });
    expect(assigned.json().trackingToken).toBeUndefined();
  });

  it('keeps the token stable across the life of the job', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    const first = await tokenFor(job.id);
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver), payload: {} });
    expect(await tokenFor(job.id)).toBe(first);
    // Same link, same move, and still no job id in it.
    const body = (await track(first)).json();
    expect(body.status).toBe('assigned');
    expect(body).not.toHaveProperty('jobId');
  });
});

describe('the position the tracking map draws', () => {
  it('is the newest ping while the move runs, and null once it is over', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });

    // No ping yet: the map has the two ends of the route and nothing in between.
    let body = (await track(await tokenFor(job.id))).json();
    expect(body.lastPosition).toBeNull();
    expect(body.pickupPoint).toMatchObject({ lat: expect.any(Number), lng: expect.any(Number) });
    expect(body.dropoffPoint).toMatchObject({ lat: expect.any(Number), lng: expect.any(Number) });

    // The position is drawn only while the van is on the road: `assigned` is before the
    // driver sets off, so a ping recorded there is not shown. The move has to be
    // en_route_pickup for the map to have a dot at all.
    for (const [lat, lng] of [[30.05, 31.3], [30.06, 31.31]]) {
      await h.app.inject({
        method: 'POST',
        url: `/api/v1/jobs/${job.id}/location`,
        headers: auth(driver),
        payload: { lat, lng },
      });
    }
    body = (await track(await tokenFor(job.id))).json();
    expect(body.lastPosition).toBeNull();
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/advance`,
      headers: auth(driver),
      payload: { to: 'en_route_pickup' },
    });
    body = (await track(await tokenFor(job.id))).json();
    expect(body.lastPosition.lat).toBeCloseTo(30.06, 5);
    expect(body.lastPosition.lng).toBeCloseTo(31.31, 5);

    // The link still carries none of the things it never carried.
    expect(body).not.toHaveProperty('otp');
    expect(JSON.stringify(body)).not.toContain(job.receiver.phone);
  });

  it('still answers for a job that never moved', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    const body = (await track(await tokenFor(job.id))).json();
    // requested is before a driver exists: no position, but the route is still drawable.
    expect(body.lastPosition).toBeNull();
    expect(body.pickupPoint).not.toBeNull();
  });
});
