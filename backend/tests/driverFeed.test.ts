/**
 * The driver feed. Reported as broken on the app: a ربع نقل driver in Nasr City saw
 * "no moves right now" while the database held a matching unassigned job. This pins the
 * server side of that: a job the driver could take appears in the feed, and one they could
 * not take does not. The app's own bug was in parsing the envelope, not here.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { DRIVER_PHONE, DRIVER2_PHONE, SHIPPER_PHONE, auth, login, makeApp, makeJob, type Harness } from './helpers.js';

let h: Harness;
let shipper: string;
let v1Driver: string; // Mahmoud, V1, Nasr City
let v2Driver: string; // Tarek, V2, Maadi

beforeAll(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  v1Driver = await login(h.app, DRIVER_PHONE);
  v2Driver = await login(h.app, DRIVER2_PHONE);
});

afterAll(async () => {
  await h.app.close();
});

const feed = async (token: string) => {
  const res = await h.app.inject({
    method: 'GET',
    url: '/api/v1/jobs?status=requested',
    headers: auth(token),
  });
  expect(res.statusCode).toBe(200);
  return res.json().jobs as { id: string; vehicle: { code: string }; pickup: { zoneId: string } }[];
};

describe('the driver feed', () => {
  it('matches both new classes across cities without a special range limit', async () => {
    for (const [code, phone, category, quantity] of [
      ['V0', '+201000000044', 'cartons', 3],
      ['V4', '+201000000045', 'stock', 30],
    ] as const) {
      const token = await login(h.app, phone);
      const { job } = await makeJob(h.app, shipper, {
        pickupZoneId: 'zn_nasr_city', dropoffZoneId: 'zn_alexandria',
        items: [{ category, quantity }],
      });
      expect(job.vehicle.code).toBe(code);
      expect((await feed(token)).map(j => j.id)).toContain(job.id);
      expect((await feed(v1Driver)).map(j => j.id)).not.toContain(job.id);
    }
  });

  it('offers a driver the unassigned job in their own class, and not one in another', async () => {
    const { job: light } = await makeJob(h.app, shipper, { pickupZoneId: 'zn_nasr_city', dropoffZoneId: 'zn_heliopolis' });
    expect(light.vehicle.code).toBe('V1');
    const { job: jumbo } = await makeJob(h.app, shipper, {
      pickupZoneId: 'zn_nasr_city',
      dropoffZoneId: 'zn_heliopolis',
      items: [{ category: 'stock', quantity: 100 }],
    });
    expect(jumbo.vehicle.code).toBe('V3');

    const ids = (await feed(v1Driver)).map((j) => j.id);
    expect(ids).toContain(light.id);
    expect(ids).not.toContain(jumbo.id);
    // The seeded moves still waiting for a driver are there too: this is the exact
    // case the walkthrough reported as missing. The id is read from the feed's own
    // data rather than named here, because a test that names a seed row breaks the
    // next time the demo data drifts, and that false alarm costs someone an evening.
    const seeded = (await feed(v1Driver)).filter((j) => j.id.startsWith('job_seed_'));
    expect(seeded.length).toBeGreaterThan(0);
  });

  it('shows the same job to every driver whose class matches, and only while unassigned', async () => {
    const { job } = await makeJob(h.app, shipper, {
      pickupZoneId: 'zn_nasr_city',
      dropoffZoneId: 'zn_heliopolis',
      items: [{ category: 'stock', quantity: 60 }],
    });
    expect(job.vehicle.code).toBe('V2');
    const tarek = (await feed(v2Driver)).map((j) => j.id);
    expect(tarek).toContain(job.id);
    expect((await feed(v1Driver)).map((j) => j.id)).not.toContain(job.id);

    // Once it is taken it leaves the feed.
    expect(
      (await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(v2Driver) })).statusCode,
    ).toBe(200);
    expect((await feed(v2Driver)).map((j) => j.id)).not.toContain(job.id);
  });
});
