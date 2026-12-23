/**
 * The demo's main flow, end to end, and the two public links it hands out.
 *
 * The flow broke in a way no test could see: the simulator never captured the pickup
 * baseline and the proof of delivery carried one at the door, so a demo could not be
 * finished. These tests run the flow the way the demo runs it, and pin the two links the
 * customer and the receiver hold to different credentials.
 */
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import {
  auth,
  capturePickupCondition,
  login,
  makeApp,
  makeJob,
  multipart,
  pngBuffer,
  SHIPPER_PHONE,
} from './helpers.js';

let app: FastifyInstance;
let shipper: string;
let driver: string;

beforeEach(async () => {
  const h = await makeApp();
  app = h.app;
  shipper = await login(app, SHIPPER_PHONE, 'shipper');
  driver = await login(app, '+201000000020', 'driver');
});

afterEach(async () => {
  await app.close();
});

const advance = (jobId: string, to: string) =>
  app.inject({ method: 'POST', url: `/api/v1/jobs/${jobId}/advance`, headers: auth(driver), payload: { to } });

const view = async (jobId: string, token: string) =>
  (await app.inject({ method: 'GET', url: `/api/v1/jobs/${jobId}`, headers: auth(token) })).json();

async function toDropoff(jobId: string, png: Buffer) {
  await app.inject({ method: 'POST', url: `/api/v1/jobs/${jobId}/accept`, headers: auth(driver) });
  for (const to of ['en_route_pickup', 'at_pickup']) expect((await advance(jobId, to)).statusCode).toBe(200);
  expect((await capturePickupCondition(app, driver, jobId, png)).statusCode).toBe(200);
  for (const to of ['loaded', 'in_transit', 'at_dropoff']) expect((await advance(jobId, to)).statusCode).toBe(200);
}

describe('the demo flow reaches a delivered move', () => {
  it('records the baseline at the pickup and delivers with photos at the door', async () => {
    const png = await pngBuffer();
    const { job } = await makeJob(app, shipper);
    await toDropoff(job.id, png);

    const asShipper = await view(job.id, shipper);
    const asDriver = await view(job.id, driver);
    expect(asShipper.podOtp).toMatch(/^\d{4}$/);
    // The code is the receiver's, so it reaches the shipper and never the driver's copy.
    expect(asDriver.podOtp).toBeUndefined();

    const otp = await app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/pod/otp`,
      headers: auth(driver),
      payload: { code: asShipper.podOtp },
    });
    expect(otp.statusCode).toBe(200);

    const dropoff = asShipper.dropoff as { lat: number; lng: number };
    const body = multipart(
      {
        lat: String(dropoff.lat),
        lng: String(dropoff.lng),
        signature: `data:image/png;base64,${png.toString('base64')}`,
      },
      [{ field: 'photos', filename: 'pod.png', mime: 'image/png', data: png }],
    );
    const proof = await app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/pod`,
      headers: { ...auth(driver), ...body.headers },
      payload: body.payload,
    });
    expect(proof.statusCode).toBe(200);
    expect((await view(job.id, shipper)).status).toBe('delivered');
  });

  it('refuses the pickup baseline at the door, where it would prove nothing', async () => {
    const png = await pngBuffer();
    const { job } = await makeJob(app, shipper);
    await toDropoff(job.id, png);

    const asShipper = await view(job.id, shipper);
    await app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/pod/otp`,
      headers: auth(driver),
      payload: { code: asShipper.podOtp },
    });
    const dropoff = asShipper.dropoff as { lat: number; lng: number };
    const body = multipart(
      {
        lat: String(dropoff.lat),
        lng: String(dropoff.lng),
        signature: `data:image/png;base64,${png.toString('base64')}`,
      },
      [
        { field: 'photos', filename: 'pod.png', mime: 'image/png', data: png },
        { field: 'conditionPhotos', filename: 'pickup.png', mime: 'image/png', data: png },
      ],
    );
    const proof = await app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/pod`,
      headers: { ...auth(driver), ...body.headers },
      payload: body.payload,
    });
    expect(proof.statusCode).toBe(422);
    expect(proof.json().error.code).toBe('pod_condition');
  });
});

describe('the receipt is its own link', () => {
  it('opens with the receipt token and not with the tracking token', async () => {
    const { job } = await makeJob(app, shipper);
    const asShipper = await view(job.id, shipper);
    expect(asShipper.receiptToken).toBeTruthy();
    expect(asShipper.trackingToken).toBeTruthy();
    expect(asShipper.receiptToken).not.toBe(asShipper.trackingToken);

    const viaTracking = await app.inject({ method: 'GET', url: `/receipt/${asShipper.trackingToken}` });
    expect(viaTracking.statusCode).toBe(404);

    const viaReceipt = await app.inject({ method: 'GET', url: `/receipt/${asShipper.receiptToken}` });
    expect(viaReceipt.statusCode).toBe(200);
    expect(viaReceipt.body).toContain('Mona Hassan');

    // A driver is handed the tracking link, and must not be handed the receipt's.
    const asDriver = await view(job.id, driver);
    expect(asDriver.receiptToken).toBeUndefined();
  });
});

describe('the tracking link watches a van on the road, not a doorstep', () => {
  it('carries no job id and no position while the van is at either end', async () => {
    const png = await pngBuffer();
    const { job } = await makeJob(app, shipper);
    const tracking = (await view(job.id, shipper)).trackingToken as string;
    await app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
    for (const to of ['en_route_pickup', 'at_pickup']) await advance(job.id, to);

    const pickup = (await view(job.id, driver)).pickup as { lat: number; lng: number };
    await app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/location`,
      headers: auth(driver),
      payload: { lat: pickup.lat, lng: pickup.lng },
    });

    const atKerb = (await app.inject({ method: 'GET', url: `/api/v1/track/${tracking}` })).json();
    expect(atKerb.jobId).toBeUndefined();
    // A ping exists, and the forwarded link still shows no dot on the shipper's doorstep.
    expect(atKerb.lastPosition).toBeNull();

    await capturePickupCondition(app, driver, job.id, png);
    await advance(job.id, 'loaded');
    expect((await app.inject({ method: 'GET', url: `/api/v1/track/${tracking}` })).json().lastPosition).toBeNull();

    await advance(job.id, 'in_transit');
    await app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/location`,
      headers: auth(driver),
      payload: { lat: pickup.lat + 0.01, lng: pickup.lng },
    });
    const onTheRoad = (await app.inject({ method: 'GET', url: `/api/v1/track/${tracking}` })).json();
    expect(onTheRoad.lastPosition).toBeTruthy();
    expect(onTheRoad.lastPosition.lat).toBeCloseTo(pickup.lat + 0.01, 4);
  });
});
