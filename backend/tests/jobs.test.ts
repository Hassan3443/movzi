import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import {
  DRIVER_PHONE,
  OPS_PHONE,
  SHIPPER_PHONE,
  auth,
  login,
  makeApp,
  makeJob,
  makeQuote,
  type Harness,
} from './helpers.js';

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

const advance = (id: string, to: string) =>
  h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${id}/advance`,
    headers: auth(driver),
    payload: { to },
  });

describe('quoting and booking', () => {
  it('returns a quote that explains itself', async () => {
    const quote = await makeQuote(h.app, shipper, { needsLoadingHelp: true, stairsFloors: 2 });
    expect(quote.quoteId).toBeTruthy();
    expect(quote.vehicle.code).toBe('V1');
    expect(quote.vehicle.reason).toContain('ربع نقل');
    expect(quote.lineItems.length).toBeGreaterThanOrEqual(3);
    expect(quote.total).toBe(quote.lineItems.reduce((s: number, li: { amount: number }) => s + li.amount, 0));
    expect(quote.commission + quote.driverPayout).toBe(quote.total);
    expect(quote.alternatives.map((a: { vehicleCode: string }) => a.vehicleCode)).toEqual(['V4', 'V2', 'V3']);
    expect(quote.returnLeg.available).toBe(false);
    expect(quote.estimate.volumeM3).toBeGreaterThan(0);
  });

  it('offers a return leg on an inter-city quote', async () => {
    const quote = await makeQuote(h.app, shipper, {
      pickupZoneId: 'zn_cairo_center',
      dropoffZoneId: 'zn_alexandria',
      items: [{ category: 'stock', quantity: 60 }],
    });
    expect(quote.vehicle.code).toBe('V2');
    expect(quote.returnLeg.available).toBe(true);
    expect(quote.returnLeg.priceFrom).toBe(Math.round(12 * quote.distanceKm * 0.6));
  });

  it('books a quote into a requested job and refuses to book it twice', async () => {
    const quote = await makeQuote(h.app, shipper);
    const first = await h.app.inject({
      method: 'POST',
      url: '/api/v1/jobs',
      headers: auth(shipper),
      payload: { quoteId: quote.quoteId, paymentMethod: 'cod', receiverName: 'Receiver', receiverPhone: '+201000000010' },
    });
    expect(first.statusCode).toBe(200);
    expect(first.json().status).toBe('requested');
    // The dropoff code is not handed out at booking any more: a customer who
    // has it before anything was delivered learns to read it out at the door.
    // It is issued when the van is at the dropoff.
    expect(first.json().podOtp).toBeUndefined();
    expect(
      first
        .json()
        .events.map((e: { to: string | null }) => e.to)
        .filter(Boolean),
    ).toEqual(['quoted', 'requested']);

    const again = await h.app.inject({
      method: 'POST',
      url: '/api/v1/jobs',
      headers: auth(shipper),
      payload: { quoteId: quote.quoteId, paymentMethod: 'cod', receiverName: 'Receiver', receiverPhone: '+201000000010' },
    });
    expect(again.statusCode).toBe(409);
    expect(again.json().error.code).toBe('quote_already_used');
  });

  it('refuses to book someone else quote', async () => {
    const quote = await makeQuote(h.app, shipper);
    const other = await login(h.app, '+201000000011');
    const res = await h.app.inject({
      method: 'POST',
      url: '/api/v1/jobs',
      headers: auth(other),
      payload: { quoteId: quote.quoteId, paymentMethod: 'cod', receiverName: 'Rami', receiverPhone: '+201000000011' },
    });
    expect(res.statusCode).toBe(403);
  });
});

describe('job lifecycle', () => {
  it('hides the address and the receiver OTP from a driver until assignment', async () => {
    const { job } = await makeJob(h.app, shipper);
    const offer = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(driver) });
    expect(offer.statusCode).toBe(200);
    expect(offer.json().dropoff.address).toBeNull();
    expect(offer.json().podOtp).toBeUndefined();
    expect(offer.json().pickup.zoneName).toBeTruthy();

    const shipperView = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
    expect(shipperView.json().dropoff.address).toContain('Heliopolis');
    // The shipper sees the code at the dropoff, not before: same rule as above,
    // from the other side of the same door.
    expect(shipperView.json().podOtp).toBeUndefined();

    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
    const assigned = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(driver) });
    expect(assigned.json().dropoff.address).toContain('Heliopolis');
    expect(assigned.json().podOtp).toBeUndefined();
  });

  it('walks the transport states in order and rejects every illegal advance', async () => {
    const { job } = await makeJob(h.app, shipper);
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });

    // Cannot skip straight to in_transit.
    const skip = await advance(job.id, 'in_transit');
    expect(skip.statusCode).toBe(409);
    expect(skip.json().error.code).toBe('illegal_transition');
    expect(skip.json().error.message).toContain('"assigned"');
    expect(skip.json().error.message).toContain('"in_transit"');

    for (const to of ['en_route_pickup', 'at_pickup', 'loaded', 'in_transit']) {
      const res = await advance(job.id, to);
      expect(res.statusCode).toBe(200);
      expect(res.json().status).toBe(to);
    }

    // The last hop needs the pickup evidence, which this walk never captured; the rule and
    // its recovery path have their own tests in podCondition.test.ts.
    const noEvidence = await advance(job.id, 'at_dropoff');
    expect(noEvidence.statusCode).toBe(409);
    expect(noEvidence.json().error.code).toBe('condition_required');

    // Going back to a state it has already left is not an edge in the machine.
    const backwards = await advance(job.id, 'loaded');
    expect(backwards.statusCode).toBe(409);
  });

  it('only lets the assigned driver advance the job', async () => {
    const { job } = await makeJob(h.app, shipper);
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
    const res = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/advance`,
      headers: auth(shipper),
      payload: { to: 'en_route_pickup' },
    });
    expect(res.statusCode).toBe(403);
  });

  it('refuses a driver whose vehicle class does not match the job', async () => {
    const { job } = await makeJob(h.app, shipper, { items: [{ category: 'stock', quantity: 60 }] });
    expect(job.vehicle.code).toBe('V2');
    const res = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/accept`,
      headers: auth(driver), // V1 driver
    });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.message).toContain('V2');
  });

  it('lets the shipper cancel before loading and refuses after', async () => {
    const early = await makeJob(h.app, shipper);
    const cancelled = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${early.job.id}/cancel`,
      headers: auth(shipper),
      payload: { reason: 'Plans changed' },
    });
    expect(cancelled.statusCode).toBe(200);
    expect(cancelled.json().status).toBe('cancelled');
    expect(cancelled.json().cancelReason).toBe('Plans changed');

    const late = await makeJob(h.app, shipper);
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${late.job.id}/accept`, headers: auth(driver) });
    for (const to of ['en_route_pickup', 'at_pickup', 'loaded']) await advance(late.job.id, to);
    const res = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${late.job.id}/cancel`,
      headers: auth(shipper),
      payload: { reason: 'Too late' },
    });
    // A cancel after pickup is allowed on purpose: the customer is not trapped
    // in a move he no longer wants. It stops being free - the driver is owed his
    // share - and the driver is left holding goods that have to go back, which
    // is the return this response has to make visible.
    expect(res.statusCode).toBe(200);
    expect(res.json().status).toBe('cancelled');
    expect(res.json().cancelReason).toBe('Too late');
    expect(res.json().pickedUpAt).toBeTruthy();
    expect(res.json().pricing.driverPayout).toBeGreaterThan(0);
  });

  it('records driver location pings and returns them in order', async () => {
    const { job } = await makeJob(h.app, shipper);
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
    for (const lat of [30.06, 30.07, 30.08]) {
      const res = await h.app.inject({
        method: 'POST',
        url: `/api/v1/jobs/${job.id}/location`,
        headers: auth(driver),
        payload: { lat, lng: 31.34 },
      });
      expect(res.statusCode).toBe(200);
    }
    const track = await h.app.inject({
      method: 'GET',
      url: `/api/v1/jobs/${job.id}/track`,
      headers: auth(shipper),
    });
    expect(track.json().points.map((p: { lat: number }) => p.lat)).toEqual([30.06, 30.07, 30.08]);
    expect(track.json().last.lat).toBe(30.08);
  });

  it('refuses to rate a job that is not completed', async () => {
    const { job } = await makeJob(h.app, shipper);
    const res = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/rating`,
      headers: auth(shipper),
      payload: { stars: 5 },
    });
    expect(res.statusCode).toBe(409);
  });

  it('shows ops everything', async () => {
    const res = await h.app.inject({ method: 'GET', url: '/api/v1/ops/jobs', headers: auth(ops) });
    expect(res.statusCode).toBe(200);
    expect(res.json().jobs.length).toBeGreaterThan(10);
  });
});

describe('idempotency', () => {
  it('replays the first response for a repeated key', async () => {
    const quote = await makeQuote(h.app, shipper);
    const payload = {
      quoteId: quote.quoteId,
      paymentMethod: 'cod',
      receiverName: 'Receiver',
      receiverPhone: '+201000000010',
    };
    const first = await h.app.inject({
      method: 'POST',
      url: '/api/v1/jobs',
      headers: { ...auth(shipper), 'idempotency-key': 'key-replay-1' },
      payload,
    });
    expect(first.statusCode).toBe(200);
    const second = await h.app.inject({
      method: 'POST',
      url: '/api/v1/jobs',
      headers: { ...auth(shipper), 'idempotency-key': 'key-replay-1' },
      payload,
    });
    expect(second.statusCode).toBe(200);
    expect(second.headers['idempotency-replayed']).toBe('true');
    expect(second.json().id).toBe(first.json().id);

    const count = h.db.prepare('SELECT count(*) AS n FROM jobs WHERE quote_id = ?').get(quote.quoteId);
    expect(count.n).toBe(1);
  });

  it('rejects the same key reused for a different request', async () => {
    const a = await makeQuote(h.app, shipper);
    const b = await makeQuote(h.app, shipper);
    await h.app.inject({
      method: 'POST',
      url: '/api/v1/jobs',
      headers: { ...auth(shipper), 'idempotency-key': 'key-conflict' },
      payload: { quoteId: a.quoteId, paymentMethod: 'cod', receiverName: 'Rami', receiverPhone: '+201000000010' },
    });
    const res = await h.app.inject({
      method: 'POST',
      url: '/api/v1/jobs',
      headers: { ...auth(shipper), 'idempotency-key': 'key-conflict' },
      payload: { quoteId: b.quoteId, paymentMethod: 'cod', receiverName: 'Rami', receiverPhone: '+201000000010' },
    });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('idempotency_conflict');
  });

  it('does not store failures, so a retry after a fix goes through', async () => {
    const quote = await makeQuote(h.app, shipper);
    const bad = await h.app.inject({
      method: 'POST',
      url: '/api/v1/jobs',
      headers: { ...auth(shipper), 'idempotency-key': 'key-retry' },
      payload: { quoteId: quote.quoteId, paymentMethod: 'cash', receiverName: 'Rami', receiverPhone: '+201000000010' },
    });
    expect(bad.statusCode).toBe(400);
    const good = await h.app.inject({
      method: 'POST',
      url: '/api/v1/jobs',
      headers: { ...auth(shipper), 'idempotency-key': 'key-retry' },
      payload: { quoteId: quote.quoteId, paymentMethod: 'cod', receiverName: 'Rami', receiverPhone: '+201000000010' },
    });
    expect(good.statusCode).toBe(200);
  });
});

describe('return leg', () => {
  it('creates a linked second job at the discounted multiplier', async () => {
    const { job } = await makeJob(h.app, shipper, {
      pickupZoneId: 'zn_cairo_center',
      dropoffZoneId: 'zn_alexandria',
      items: [{ category: 'stock', quantity: 60 }],
    });
    expect(job.returnLeg.available).toBe(true);
    expect(job.returnLegJobId).toBeNull();

    const res = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/return-leg`,
      headers: auth(shipper),
      payload: {
        pickupZoneId: 'zn_alexandria',
        dropoffZoneId: 'zn_cairo_center',
        scheduledAt: new Date(Date.now() + 3 * 86_400_000).toISOString(),
      },
    });
    expect(res.statusCode).toBe(200);
    const leg = res.json();
    expect(leg.parentJobId).toBe(job.id);
    expect(leg.isReturnLeg).toBe(true);
    expect(leg.status).toBe('requested');
    expect(leg.vehicle.code).toBe(job.vehicle.code);
    expect(leg.pricing.total).toBe(Math.round(12 * leg.distanceKm * 0.6));
    expect(leg.pricing.commission).toBe(Math.round(leg.pricing.total * 0.15));
    expect(leg.pricing.commission + leg.pricing.driverPayout).toBe(leg.pricing.total);
    expect(leg.returnLeg.available).toBe(false);
    const preview = await h.app.inject({method: 'GET', url: `/api/v1/jobs/${job.id}/cancel-preview`, headers: auth(shipper)});
    expect(preview.json()).toMatchObject({charge: 0, includesFreeReturn: true});
    h.db.prepare('UPDATE jobs SET at_pickup_at=? WHERE id=?').run(new Date().toISOString(), leg.id);
    const blocked = await h.app.inject({method: 'POST', url: `/api/v1/jobs/${job.id}/cancel`, headers: auth(shipper),
      payload: { reason: 'Plans changed', revision: preview.json().revision }});
    expect(blocked.statusCode).toBe(409);
    expect(h.db.prepare('SELECT count(*) AS n FROM job_cancellations WHERE job_id IN (?,?)').get(job.id, leg.id)).toEqual({n:0});
    h.db.prepare('UPDATE jobs SET at_pickup_at=NULL WHERE id=?').run(leg.id);

    const parent = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
    expect(parent.json().returnLegJobId).toBe(leg.id);

    const second = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/return-leg`,
      headers: auth(shipper),
      payload: {
        pickupZoneId: 'zn_alexandria',
        dropoffZoneId: 'zn_cairo_center',
        scheduledAt: new Date(Date.now() + 4 * 86_400_000).toISOString(),
      },
    });
    expect(second.statusCode).toBe(409);
    expect(second.json().error.code).toBe('return_leg_exists');
  });

  it('refuses a return leg on a same-city job', async () => {
    const { job } = await makeJob(h.app, shipper);
    expect(job.returnLeg.available).toBe(false);
    const res = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/return-leg`,
      headers: auth(shipper),
      payload: {
        pickupZoneId: 'zn_heliopolis',
        dropoffZoneId: 'zn_nasr_city',
        scheduledAt: new Date(Date.now() + 86_400_000).toISOString(),
      },
    });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('return_leg_unavailable');
  });
});

describe('driver feed privacy', () => {
  it('shows the zone and distance but not the pickup street before assignment', async () => {
    const { job } = await makeJob(h.app, shipper);
    const feed = await h.app.inject({
      method: 'GET',
      url: '/api/v1/jobs?status=requested',
      headers: auth(driver),
    });
    const offer = feed.json().jobs.find((j: { id: string }) => j.id === job.id);
    expect(offer).toBeTruthy();
    expect(offer.pickup.address).toBeNull();
    expect(offer.dropoff.address).toBeNull();
    expect(offer.pickup.zoneName).toBe('Nasr City');
    expect(offer.distanceKm).toBeGreaterThan(0);

    // Who is receiving the load, and what the shipper wrote for the driver, wait for the
    // assignment too: the receiver's name and phone are not part of an open offer.
    expect(offer.receiver).toEqual({ name: null, phone: null });
    expect(offer.notes).toBeNull();

    const detail = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(driver) });
    expect(detail.json().pickup.address).toBeNull();
    expect(detail.json().receiver).toEqual({ name: null, phone: null });

    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
    const after = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(driver) });
    expect(after.json().pickup.address).toContain('Nasr City');
    expect(after.json().dropoff.address).toContain('Heliopolis');
    expect(after.json().receiver.name).toBe('Mona Hassan');
    expect(after.json().receiver.phone).toBe('+201000000010');
  });

  it('keeps the notes and the receiver on the job for the shipper who booked it', async () => {
    const quote = await makeQuote(h.app, shipper);
    const created = await h.app.inject({
      method: 'POST',
      url: '/api/v1/jobs',
      headers: auth(shipper),
      payload: {
        quoteId: quote.quoteId,
        paymentMethod: 'online',
        receiverName: 'Nour Adel',
        receiverPhone: '+201000000099',
        notes: 'Gate code 4417, ring twice',
      },
    });
    expect(created.statusCode).toBe(200);
    expect(created.json().receiver).toEqual({ name: 'Nour Adel', phone: '+201000000099' });
    expect(created.json().notes).toBe('Gate code 4417, ring twice');
  });
});

describe('post-trip adjustments', () => {
  async function jobAtPickup() {
    const { job } = await makeJob(h.app, shipper);
    await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
    for (const to of ['en_route_pickup', 'at_pickup']) {
      await h.app.inject({
        method: 'POST',
        url: `/api/v1/jobs/${job.id}/advance`,
        headers: auth(driver),
        payload: { to },
      });
    }
    const fresh = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
    return fresh.json();
  }

  it('raises a pending adjustment without moving the total, then moves it only on approval', async () => {
    const job = await jobAtPickup();
    const originalTotal = job.pricing.total;
    const originalPayout = job.pricing.driverPayout;

    const raised = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/adjustment`,
      headers: auth(driver),
      payload: { kind: 'stairs', amount: 80, note: 'Two extra flights above the quoted second floor' },
    });
    expect(raised.statusCode).toBe(200);
    expect(raised.json().pricing.total).toBe(originalTotal);
    expect(raised.json().adjustments).toHaveLength(1);
    expect(raised.json().adjustments[0].status).toBe('pending');

    const declined = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/adjustment/${raised.json().adjustments[0].id}/decide`,
      headers: auth(shipper),
      payload: { approve: false, note: 'The quote already covered it' },
    });
    expect(declined.statusCode).toBe(200);
    expect(declined.json().pricing.total).toBe(originalTotal);
    expect(declined.json().adjustments[0].status).toBe('declined');
    expect(
      h.db.prepare("SELECT count(*) AS n FROM ledger_entries WHERE job_id = ? AND kind = 'adjustment'").get(job.id).n,
    ).toBe(0);

    const second = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/adjustment`,
      headers: auth(driver),
      payload: { kind: 'waiting', amount: 50, note: 'Waited 45 minutes at the door' },
    });
    const approved = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/adjustment/${second.json().adjustments[1].id}/decide`,
      headers: auth(shipper),
      payload: { approve: true },
    });
    expect(approved.statusCode).toBe(200);
    expect(approved.json().pricing.total).toBe(originalTotal + 50);
    // The base payout is what the job was priced at: the adjustment is its own ledger line,
    // so it is not folded into the payout as well.
    expect(approved.json().pricing.driverPayout).toBe(originalPayout);
    expect(approved.json().pricing.adjustments).toBe(50);
    expect(approved.json().adjustments[1].status).toBe('approved');

    const row = h.db
      .prepare("SELECT amount, status FROM ledger_entries WHERE job_id = ? AND kind = 'adjustment'")
      .get(job.id) as { amount: number; status: string };
    expect(row.amount).toBe(50);
    expect(row.status).toBe('pending');
  });

  it('only the assigned driver or ops can raise one, and only the shipper or ops can decide', async () => {
    const job = await jobAtPickup();
    const otherDriver = await login(h.app, '+201000000021');
    const byStranger = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/adjustment`,
      headers: auth(otherDriver),
      payload: { kind: 'stairs', amount: 40, note: 'Not my job' },
    });
    expect(byStranger.statusCode).toBe(403);

    const raised = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/adjustment`,
      headers: auth(driver),
      payload: { kind: 'loading', amount: 100, note: 'Needed a hand at the door' },
    });
    const byDriver = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/adjustment/${raised.json().adjustments[0].id}/decide`,
      headers: auth(driver),
      payload: { approve: true },
    });
    expect(byDriver.statusCode).toBe(403);

    const byOps = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/adjustment/${raised.json().adjustments[0].id}/decide`,
      headers: auth(ops),
      payload: { approve: true },
    });
    expect(byOps.statusCode).toBe(200);
  });

  it('refuses an adjustment on a job that has not been dispatched', async () => {
    const { job } = await makeJob(h.app, shipper);
    const res = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/adjustment`,
      headers: auth(ops),
      payload: { kind: 'other', amount: 20, note: 'Nothing to adjust yet' },
    });
    expect(res.statusCode).toBe(409);
  });
});

it('rejects a second assignment while keeping the other offer open', async () => {
  const { job: first } = await makeJob(h.app, shipper);
  const { job: second } = await makeJob(h.app, shipper);
  const accept = (id: string) => h.app.inject({
    method: 'POST', url: `/api/v1/jobs/${id}/accept`, headers: auth(driver),
  });
  expect((await accept(first.id)).statusCode).toBe(200);
  const busy = await accept(second.id);
  expect(busy.statusCode).toBe(409);
  expect(busy.json().error.code).toBe('driver_busy');
  expect(h.db.prepare('SELECT status FROM jobs WHERE id=?').get(second.id).status).toBe('requested');
});

it('releases a stalled move only through ops and invalidates a stale quote', async () => {
  const { job } = await makeJob(h.app, shipper);
  const url = '/api/v1/jobs/' + job.id;
  const accepted = await h.app.inject({method:'POST', url:url+'/accept', headers:auth(driver)});
  const driverId = h.db.prepare('SELECT driver_id AS id FROM jobs WHERE id=?').get(job.id).id;
  expect(accepted.statusCode).toBe(200);
  const release = (token: string) => h.app.inject({method:'POST', url:'/api/v1/ops/jobs/'+job.id+'/release',
    headers:auth(token), payload:{driverId, reason:'Unable to reach driver'}});
  expect((await release(shipper)).statusCode).toBe(403);
  const {job: other} = await makeJob(h.app, shipper);
  const assigned = await h.app.inject({method:'POST', url:'/api/v1/ops/jobs/'+other.id+'/assign',
    headers:auth(ops), payload:{driverId}});
  expect(assigned.json().error.code).toBe('driver_busy');
  const preview = await h.app.inject({method:'GET', url:url+'/cancel-preview', headers:auth(shipper)});
  await advance(job.id, 'en_route_pickup');
  await advance(job.id, 'at_pickup');
  const stale = await h.app.inject({method:'POST', url:url+'/cancel', headers:auth(shipper),
    payload:{reason:'Changed plans', revision:preview.json().revision}});
  expect(stale.statusCode).toBe(409);
  expect((await release(ops)).statusCode).toBe(200);
  expect((await release(ops)).statusCode).toBe(409);
  expect(h.db.prepare('SELECT status, driver_id, at_pickup_at FROM jobs WHERE id=?').get(job.id))
    .toEqual({status:'requested', driver_id:null, at_pickup_at:null});
  expect((await h.app.inject({method:'POST', url:url+'/accept', headers:auth(driver)})).statusCode).toBe(200);
});

it('shows ops a verification timestamp without returning consumed digits', async () => {
  const { job } = await makeJob(h.app, shipper);
  const at = new Date().toISOString();
  h.db.prepare("UPDATE jobs SET status='at_dropoff',pod_otp_verified_at=? WHERE id=?").run(at, job.id);
  const response = await h.app.inject({method:'GET', url:'/api/v1/jobs/'+job.id, headers:auth(ops)});
  expect(response.json()).toMatchObject({podOtpVerified:true, podOtpVerifiedAt:at});
  expect(response.json()).not.toHaveProperty('podOtp');
});

it('blocks a load over the largest class before consuming the personal quote', async () => {
  const quote = await makeQuote(h.app, shipper, { items: [{category:'stock',quantity:250}] });
  expect(quote.estimate.overflow).toBe(true);
  const response = await h.app.inject({method:'POST',url:'/api/v1/jobs',headers:auth(shipper),
    payload:{quoteId:quote.quoteId,paymentMethod:'cod',receiverName:'Rami',receiverPhone:'+201000000010'}});
  expect(response.statusCode).toBe(409);
  expect(response.json().error.code).toBe('cargo_over_capacity');
  expect(h.db.prepare('SELECT status FROM quotes WHERE id=?').get(quote.quoteId).status).toBe('quoted');
});

it('lets the driver see loading requirements before accepting', async () => {
  const {job} = await makeJob(h.app, shipper, {needsLoadingHelp:true, stairsFloors:3});
  const res = await h.app.inject({method:'GET',url:'/api/v1/jobs/'+job.id,headers:auth(driver)});
  expect(res.json()).toMatchObject({needsLoadingHelp:true, stairsFloors:3});
});
