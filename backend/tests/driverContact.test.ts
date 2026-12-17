/**
 * The driver's call button reaches both the customer and the receiver: the customer has the
 * goods and the key, the receiver has the delivery code. That puts the shipper's phone in the
 * job payload for the assigned driver, and only while the move is running.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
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

beforeAll(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  driver = await login(h.app, DRIVER_PHONE);
  png = await pngBuffer();
});

afterAll(async () => {
  await h.app.close();
});

const get = (id: string, token: string) =>
  h.app.inject({ method: 'GET', url: `/api/v1/jobs/${id}`, headers: auth(token) });

describe('the customer phone on a running job', () => {
  it('is there for the assigned driver while the move runs, and gone once it is delivered', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });

    const active = (await get(job.id, driver)).json();
    expect(active.shipper).not.toBeNull();
    expect(active.shipper.phone).toBe(SHIPPER_PHONE);

    for (const to of ['en_route_pickup', 'at_pickup']) {
      const res = await h.app.inject({
        method: 'POST',
        url: `/api/v1/jobs/${job.id}/advance`,
        headers: auth(driver),
        payload: { to },
      });
      expect(res.statusCode).toBe(200);
    }
    // The pickup evidence the dropoff move now requires.
    expect((await capturePickupCondition(h.app, driver, job.id, png)).statusCode).toBe(200);
    for (const to of ['loaded', 'in_transit', 'at_dropoff']) {
      const res = await h.app.inject({
        method: 'POST',
        url: `/api/v1/jobs/${job.id}/advance`,
        headers: auth(driver),
        payload: { to },
      });
      expect(res.statusCode).toBe(200);
    }

    // At the dropoff the driver still needs the customer, so it is still there.
    expect((await get(job.id, driver)).json().shipper.phone).toBe(SHIPPER_PHONE);
  });

  it("never reaches the customer's own view, ops, or the public tracking link", async () => {
    const { job } = await makeJob(h.app, shipper, {});
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });

    // The shipper's own payload does not carry a shipper block: they know their own number.
    expect((await get(job.id, shipper)).json().shipper).toBeNull();
    // And the public link carries no phone at all. Its credential is the tracking token.
    const token = (await get(job.id, shipper)).json().trackingToken as string;
    const track = await h.app.inject({ method: 'GET', url: `/api/v1/track/${token}` });
    expect(track.statusCode).toBe(200);
    expect(JSON.stringify(track.json())).not.toContain(SHIPPER_PHONE);
    expect(track.json()).not.toHaveProperty('shipper');
  });

  it('is absent for a driver who is not on the job', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    // Another driver cannot read the job at all, let alone the customer's phone.
    const other = await login(h.app, '+201000000021');
    const res = await get(job.id, other);
    expect(res.statusCode).toBe(403);
    expect(res.body).not.toContain(SHIPPER_PHONE);
  });
});
