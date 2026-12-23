/**
 * The ops live map polls /ops/positions every 15 seconds. It must carry one row per running
 * move with the last position the driver reported, must not leak finished moves, and must be
 * closed to anyone who is not ops.
 */
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { DRIVER_PHONE, OPS_PHONE, SHIPPER_PHONE, auth, login, makeApp, makeJob, type Harness } from './helpers.js';

let h: Harness;
let shipper: string;
let driver: string;
let ops: string;

beforeEach(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  driver = await login(h.app, DRIVER_PHONE);
  ops = await login(h.app, OPS_PHONE);
});

afterEach(async () => {
  await h.app.close();
});

const positions = (token: string) =>
  h.app.inject({ method: 'GET', url: '/api/v1/ops/positions', headers: auth(token) });

describe('GET /ops/positions', () => {
  it('refuses a driver and a customer', async () => {
    expect((await positions(driver)).statusCode).toBe(403);
    expect((await positions(shipper)).statusCode).toBe(403);
  });

  it('lists a running move with the last reported position', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/location`,
      headers: auth(driver),
      payload: { lat: 30.05, lng: 31.34 },
    });
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/location`,
      headers: auth(driver),
      payload: { lat: 30.06, lng: 31.35 },
    });

    const res = await positions(ops);
    expect(res.statusCode).toBe(200);
    const body = res.json();
    const row = body.jobs.find((j: { jobId: string }) => j.jobId === job.id);
    expect(row).toBeTruthy();
    expect(row.status).toBe('assigned');
    expect(row.driver.name).toBe('Mahmoud Abdel-Rahman');
    // The newest ping wins, not the first one.
    expect(row.last.lat).toBeCloseTo(30.06, 5);
    expect(row.last.lng).toBeCloseTo(31.35, 5);
    expect(body.generatedAt).toBeTruthy();
  });

  it('has a null position for a move nobody has pinged yet, and drops finished moves', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
    let row = (await positions(ops)).json().jobs.find((j: { jobId: string }) => j.jobId === job.id);
    expect(row.last).toBeNull();

    for (const to of ['en_route_pickup', 'at_pickup', 'loaded', 'in_transit', 'at_dropoff']) {
      await h.app.inject({
        method: 'POST',
        url: `/api/v1/jobs/${job.id}/advance`,
        headers: auth(driver),
        payload: { to },
      });
    }
    // Still in flight at the dropoff: still on the map.
    row = (await positions(ops)).json().jobs.find((j: { jobId: string }) => j.jobId === job.id);
    expect(row).toBeTruthy();

    // Finished moves are off the map: the seed carries completed ones, and none of them show.
    const all = (await positions(ops)).json().jobs as { status: string }[];
    expect(all.length).toBeGreaterThan(0);
    expect(all.every((j) => ['assigned', 'en_route_pickup', 'at_pickup', 'loaded', 'in_transit', 'at_dropoff'].includes(j.status))).toBe(true);
  });
});
