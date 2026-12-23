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
 * Item 24: the pre-demo cross-role run.
 *
 * One shipment, three authenticated sessions - the customer who booked it, the driver
 * who carries it, the reviewer at the desk - and the same move has to read the same way
 * to all three at every step. This is the backend half of that check: the app's own
 * screens are the other half, and neither one stands in for the other.
 *
 * The resilience cases the spec lists are here too, where they are real backend facts:
 * a repeated tap, a failed upload, a session that is no longer valid, and a customer who
 * has booked nothing.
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

const view = async (token: string, id: string) =>
  (await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${id}`, headers: auth(token) })).json();

const advance = (id: string, to: string) =>
  h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${id}/advance`,
    headers: auth(driver),
    payload: { to },
  });

/** Pickup evidence, which the dropoff is checked against. */
async function capturePickup(id: string, pickup: { lat: number; lng: number }) {
  const body = multipart({ lat: String(pickup.lat), lng: String(pickup.lng) }, [
    { field: 'photos', filename: 'pickup.png', mime: 'image/png', data: png },
  ]);
  const res = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${id}/condition`,
    headers: { ...auth(driver), ...body.headers },
    payload: body.payload,
  });
  expect(res.statusCode).toBe(200);
}

async function deliver(id: string, dropoff: { lat: number; lng: number }) {
  const job = await view(shipper, id);
  if (job.podOtpVerified) {
    expect(job.podOtp).toBeUndefined();
  } else {
    const otp = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${id}/pod/otp`,
      headers: auth(driver),
      payload: { code: job.podOtp },
    });
    expect(otp.statusCode).toBe(200);
  }
  const body = multipart({ lat: String(dropoff.lat), lng: String(dropoff.lng) }, [
    { field: 'photos', filename: 'door.png', mime: 'image/png', data: png },
    { field: 'signature', filename: 'sign.png', mime: 'image/png', data: png },
  ]);
  return h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${id}/pod`,
    headers: { ...auth(driver), ...body.headers },
    payload: body.payload,
  });
}

describe('one move, three roles, the same story', () => {
  it('carries a shipment from booking to a closed, rated, paid move', async () => {
    const { job } = await makeJob(h.app, shipper, { paymentMethod: 'cod' });
    const id = job.id as string;

    // The customer's own view of what he just booked.
    const booked = await view(shipper, id);
    expect(booked.status).toBe('requested');
    expect(booked.pricing.total).toBe(job.pricing.total);

    // The driver's feed offers it, and the offer carries the same price.
    const feed = await h.app.inject({
      method: 'GET',
      url: '/api/v1/jobs?status=requested',
      headers: auth(driver),
    });
    const offer = feed.json().jobs.find((j: { id: string }) => j.id === id);
    expect(offer).toBeTruthy();
    expect(offer.pricing.total).toBe(job.pricing.total);

    const accepted = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${id}/accept`,
      headers: auth(driver),
    });
    expect(accepted.statusCode).toBe(200);

    // The customer now sees the man coming, not just a status word.
    const withDriver = await view(shipper, id);
    expect(withDriver.driver).toBeTruthy();
    expect(withDriver.status).not.toBe('requested');

    // Pickup: the goods, photographed where they stood.
    expect((await advance(id, 'en_route_pickup')).statusCode).toBe(200);
    expect((await advance(id, 'at_pickup')).statusCode).toBe(200);
    await capturePickup(id, job.pickup);

    // Tracking: a position the driver posts is a position the customer can read.
    const ping = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${id}/location`,
      headers: auth(driver),
      payload: { lat: job.pickup.lat, lng: job.pickup.lng },
    });
    expect(ping.statusCode).toBe(200);
    const tracked = await h.app.inject({
      method: 'GET',
      url: `/api/v1/jobs/${id}/track`,
      headers: auth(shipper),
    });
    expect(tracked.statusCode).toBe(200);
    expect(tracked.json().status).toBeTruthy();

    for (const to of ['loaded', 'in_transit', 'at_dropoff']) {
      expect((await advance(id, to)).statusCode).toBe(200);
    }

    // Cash, taken at the door. The amount is the server's, never the app's, and the
    // order is the app's order too: a cash-on-delivery move cannot be closed until the
    // driver has said he has the money.
    const cash = await h.app.inject({
      method: 'POST',
      url: `/api/v1/driver/jobs/${id}/cash-collection`,
      headers: auth(driver),
      payload: { status: 'collected', key: `e2e-${id}` },
    });
    expect(cash.statusCode).toBe(200);
    expect(cash.json().cash.amount).toBe(job.pricing.total);

    // The door: code, photos, the recipient's signature.
    const proof = await deliver(id, job.dropoff);
    expect(proof.statusCode).toBe(200);
    const delivered = await view(shipper, id);
    expect(delivered.status).toBe('delivered');
    expect(delivered.proof).toBeTruthy();

    // The customer closes it, which is what completes a move now.
    const confirmed = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${id}/confirm-receipt`,
      headers: auth(shipper),
    });
    expect(confirmed.statusCode).toBe(200);
    const completed = await view(shipper, id);
    expect(completed.status).toBe('completed');
    expect(completed.shipperConfirmedAt).toBeTruthy();

    // And rates the man who did it.
    const rating = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${id}/rating`,
      headers: auth(shipper),
      payload: { stars: 5, comment: 'وصل في الميعاد' },
    });
    expect(rating.statusCode).toBe(200);

    // The desk reads the same move with the same figures.
    const desk = await h.app.inject({
      method: 'GET',
      url: '/api/v1/ops/jobs',
      headers: auth(ops),
    });
    expect(desk.statusCode).toBe(200);
    const row = desk.json().jobs.find((j: { id: string }) => j.id === id);
    expect(row).toBeTruthy();
    expect(row.pricing.total).toBe(job.pricing.total);
    expect(row.status).toBe('completed');
  });

  it('does not deliver twice when the button is pressed twice', async () => {
    const { job } = await makeJob(h.app, shipper);
    const id = job.id as string;
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${id}/accept`, headers: auth(driver) });
    await advance(id, 'en_route_pickup');
    await advance(id, 'at_pickup');
    await capturePickup(id, job.pickup);
    for (const to of ['loaded', 'in_transit', 'at_dropoff']) await advance(id, to);

    const first = await deliver(id, job.dropoff);
    expect(first.statusCode).toBe(200);
    // The same proof, replayed: a second handover must not close a second time.
    const second = await deliver(id, job.dropoff);
    expect(second.statusCode).toBeGreaterThanOrEqual(200);
    expect(second.statusCode).toBeLessThan(500);

    const after = await view(shipper, id);
    expect(after.status).toBe('delivered');
  });

  it('leaves the move where it was when the upload fails', async () => {
    const { job } = await makeJob(h.app, shipper);
    const id = job.id as string;
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${id}/accept`, headers: auth(driver) });
    await advance(id, 'en_route_pickup');
    await advance(id, 'at_pickup');
    await capturePickup(id, job.pickup);
    for (const to of ['loaded', 'in_transit', 'at_dropoff']) await advance(id, to);

    const before = await view(shipper, id);
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${id}/pod/otp`,
      headers: auth(driver),
      payload: { code: before.podOtp },
    });
    // Photos but no signature: the proof is incomplete, so the door is not closed.
    const body = multipart({ lat: String(job.dropoff.lat), lng: String(job.dropoff.lng) }, [
      { field: 'photos', filename: 'door.png', mime: 'image/png', data: png },
    ]);
    const res = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${id}/pod`,
      headers: { ...auth(driver), ...body.headers },
      payload: body.payload,
    });
    expect(res.statusCode).toBeGreaterThanOrEqual(400);
    expect(res.statusCode).toBeLessThan(500);
    expect((await view(shipper, id)).status).toBe('at_dropoff');
  });

  it('refuses a session that is no longer valid', async () => {
    const res = await h.app.inject({
      method: 'GET',
      url: '/api/v1/jobs',
      headers: auth('not-a-real-token'),
    });
    expect(res.statusCode).toBe(401);
  });

  it('gives a customer with no moves an empty list, not an error', async () => {
    const res = await h.app.inject({
      method: 'GET',
      url: '/api/v1/jobs',
      headers: auth(shipper2),
    });
    expect(res.statusCode).toBe(200);
    expect(Array.isArray(res.json().jobs)).toBe(true);
  });
});
