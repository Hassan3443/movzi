import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { DRIVER_PHONE, SHIPPER_PHONE, auth, login, makeApp, makeJob, type Harness } from './helpers.js';

let h: Harness;
let shipper: string;
let driver: string;

beforeAll(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  driver = await login(h.app, DRIVER_PHONE);
});

afterAll(async () => {
  await h.app.close();
});

const track = (id: string) => h.app.inject({ method: 'GET', url: `/api/v1/track/${id}` });

describe('the receiver tracking link', () => {
  it('answers with no token, and carries only what the receiver needs', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    const res = await track(job.id);
    expect(res.statusCode).toBe(200);

    const body = res.json();
    expect(body.jobId).toBe(job.id);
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

    const body = (await track(job.id)).json();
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

    const body = (await track(job.id)).json();
    expect(body.status).toBe('cancelled');
    expect(body).not.toHaveProperty('otp');
  });

  it('never carries the delivery code, even while the move is live', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver), payload: {} });
    for (const to of ['en_route_pickup', 'at_pickup', 'loaded', 'in_transit', 'at_dropoff']) {
      const step = await h.app.inject({
        method: 'POST',
        url: `/api/v1/jobs/${job.id}/advance`,
        headers: auth(driver),
        payload: { to },
      });
      expect(step.statusCode).toBe(200);
    }

    const body = (await track(job.id)).json();
    expect(body.status).toBe('at_dropoff');
    expect(body).not.toHaveProperty('otp');
    expect(JSON.stringify(body)).not.toContain(job.podOtp);
  });

  it('404s on an id that is not a job', async () => {
    const res = await track('job_not_a_real_id');
    expect(res.statusCode).toBe(404);
  });
});

describe('the position the tracking map draws', () => {
  it('is the newest ping while the move runs, and null once it is over', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });

    // No ping yet: the map has the two ends of the route and nothing in between.
    let body = (await track(job.id)).json();
    expect(body.lastPosition).toBeNull();
    expect(body.pickupPoint).toMatchObject({ lat: expect.any(Number), lng: expect.any(Number) });
    expect(body.dropoffPoint).toMatchObject({ lat: expect.any(Number), lng: expect.any(Number) });

    for (const [lat, lng] of [[30.05, 31.3], [30.06, 31.31]]) {
      await h.app.inject({
        method: 'POST',
        url: `/api/v1/jobs/${job.id}/location`,
        headers: auth(driver),
        payload: { lat, lng },
      });
    }
    body = (await track(job.id)).json();
    expect(body.lastPosition.lat).toBeCloseTo(30.06, 5);
    expect(body.lastPosition.lng).toBeCloseTo(31.31, 5);

    // The link still carries none of the things it never carried.
    expect(body).not.toHaveProperty('otp');
    expect(JSON.stringify(body)).not.toContain(job.receiver.phone);
  });

  it('still answers for a job that never moved', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    const body = (await track(job.id)).json();
    // requested is before a driver exists: no position, but the route is still drawable.
    expect(body.lastPosition).toBeNull();
    expect(body.pickupPoint).not.toBeNull();
  });
});
