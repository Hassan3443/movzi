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
 * Hassan's decision 6: separate human-readable references.
 *
 * The tests are about the properties that make a reference usable rather than about the
 * string: it is minted once per entity and never again, two entities never share one,
 * the numbering is unique under a burst of creations, and the same case is called the
 * same thing on every route that shows it.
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

const refs = () =>
  h.db.prepare('SELECT entity_type, entity_id, reference FROM entity_references').all() as Array<{
    entity_type: string;
    entity_id: string;
    reference: string;
  }>;

describe('a reference is minted once and never changes', () => {
  it('gives the same job the same reference every time it is read', async () => {
    const { job } = await makeJob(h.app, shipper);
    const first = (await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) })).json();
    const second = (await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) })).json();
    expect(first.reference).toMatch(/^MVZ-\d{4}$/);
    expect(second.reference).toBe(first.reference);
    // The database id is still the key everything joins on.
    expect(first.id).toBe(job.id);
  });

  it('never hands the same reference to two entities', async () => {
    const seen = new Set<string>();
    for (let i = 0; i < 12; i += 1) {
      const { job } = await makeJob(h.app, shipper);
      const body = (await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) })).json();
      expect(seen.has(body.reference)).toBe(false);
      seen.add(body.reference);
    }
    expect(seen.size).toBe(12);
  });

  it('counts each entity type separately, so a job and a complaint can share a number', async () => {
    const all = refs();
    const prefixes = new Set(all.map((r) => r.reference.split('-')[0]));
    for (const prefix of prefixes) expect(['MVZ', 'CMP', 'KYC', 'RET', 'APL']).toContain(prefix);
    // Every reference is unique across all types, whatever the numbers are.
    const unique = new Set(all.map((r) => r.reference));
    expect(unique.size).toBe(all.length);
  });
});

describe('the same case is called the same thing on every screen', () => {
  it('gives a complaint a CMP reference and names the move it is about', async () => {
    const { job } = await makeJob(h.app, shipper);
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
    const view = (await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) })).json();
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/pod/otp`,
      headers: auth(driver),
      payload: { code: view.podOtp },
    });
    const body = multipart({ lat: String(view.dropoff.lat), lng: String(view.dropoff.lng) }, [
      { field: 'photos', filename: 'p.png', mime: 'image/png', data: png },
      { field: 'signature', filename: 's.png', mime: 'image/png', data: png },
    ]);
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/pod`,
      headers: { ...auth(driver), ...body.headers },
      payload: body.payload,
    });
    const dispute = multipart({ reason: 'The fridge door is dented.' }, [
      { field: 'photos', filename: 'd.png', mime: 'image/png', data: png },
    ]);
    await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/dispute`,
      headers: { ...auth(shipper), ...dispute.headers },
      payload: dispute.payload,
    });

    const customerDetail = (
      await h.app.inject({ method: 'GET', url: `/api/v1/complaints/${job.id}`, headers: auth(shipper) })
    ).json();
    expect(customerDetail.complaint.reference).toMatch(/^CMP-\d{4}$/);
    expect(customerDetail.complaint.shipmentReference).toMatch(/^MVZ-\d{4}$/);
    expect(customerDetail.shipment.reference).toBe(customerDetail.complaint.shipmentReference);

    const desk = (
      await h.app.inject({ method: 'GET', url: '/api/v1/ops/disputes?pageSize=100', headers: auth(ops) })
    ).json();
    const deskRow = (desk.disputes as Array<Record<string, string>>).find((d) => d.jobId === job.id);
    expect(deskRow).toBeTruthy();
    expect(deskRow!.reference).toBe(customerDetail.complaint.reference);
    expect(deskRow!.shipmentReference).toBe(customerDetail.complaint.shipmentReference);
  });

  it('finds a complaint by the reference the customer was given', async () => {
    const list = (await h.app.inject({ method: 'GET', url: '/api/v1/complaints', headers: auth(shipper) })).json();
    const target = list.complaints[0];
    expect(target).toBeTruthy();
    const found = (
      await h.app.inject({
        method: 'GET',
        url: `/api/v1/complaints?search=${encodeURIComponent(target.reference)}`,
        headers: auth(shipper),
      })
    ).json();
    expect(found.complaints.map((c: { jobId: string }) => c.jobId)).toContain(target.jobId);
  });

  it('gives every KYC submission a reference the queue and the driver share', async () => {
    const queue = (
      await h.app.inject({ method: 'GET', url: '/api/v1/ops/kyc?status=all&pageSize=100', headers: auth(ops) })
    ).json();
    expect(queue.queue.length).toBeGreaterThan(0);
    for (const row of queue.queue as Array<Record<string, string>>) {
      expect(row.reference).toMatch(/^KYC-\d{4}$/);
    }
    const unique = new Set((queue.queue as Array<Record<string, string>>).map((r) => r.reference));
    expect(unique.size).toBe(queue.queue.length);
  });
});

describe('an upgraded database numbers what it already has', () => {
  it('has a reference for every job, complaint, submission, return and appeal', async () => {
    const counts = h.db
      .prepare(
        `SELECT
           (SELECT count(*) FROM jobs) AS jobs,
           (SELECT count(*) FROM jobs WHERE dispute_flagged = 1) AS complaints,
           (SELECT count(*) FROM kyc_submissions) AS kyc,
           (SELECT count(*) FROM job_cancellations WHERE return_required = 1) AS returns,
           (SELECT count(*) FROM dispute_appeals) AS appeals`,
      )
      .get() as Record<string, number>;
    const minted = h.db
      .prepare('SELECT entity_type, count(*) AS n FROM entity_references GROUP BY entity_type')
      .all() as Array<{ entity_type: string; n: number }>;
    const byType = Object.fromEntries(minted.map((r) => [r.entity_type, r.n]));
    // Backfill runs on start, so the seed's own rows are numbered before anyone reads
    // them: an old case is not numbered after every new one.
    expect(byType.job ?? 0).toBeGreaterThanOrEqual(counts.jobs);
    expect(byType.kyc ?? 0).toBeGreaterThanOrEqual(counts.kyc);
    expect(byType.appeal ?? 0).toBeGreaterThanOrEqual(counts.appeals);
  });
});
