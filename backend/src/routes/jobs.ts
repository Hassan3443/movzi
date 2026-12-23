import type { FastifyInstance } from 'fastify';
import fs from 'node:fs';
import path from 'node:path';
import { z } from 'zod';
import type { DB } from '../db/index.js';
import { ApiError, badRequest, conflict, forbidden, notFound } from '../lib/errors.js';
import { newId, newPodOtp, newTrackingToken } from '../lib/ids.js';
import { isPast, nowIso } from '../lib/time.js';
import { IsoDate, parse, zNum } from '../lib/validate.js';
import { encodeCursor, keyset, nextCursorFor, parsePaging } from '../lib/http.js';
import { makeAuth } from '../lib/auth.js';
import {
  applyTransition,
  driverIneligibility,
  isEligibleDriver,
  loadJob,
  recordEvent,
  serializeJob,
  type JobRow,
  type Viewer,
} from '../domain/jobs.js';
import { TRANSPORT_STATES, isJobState, isLegal, type JobState } from '../domain/stateMachine.js';
import { walletFor, writeCancellationLedger } from '../domain/ledger.js';
import { cancellationPreview, cancelJob, collectCompensation, recordReturn } from '../domain/cancellation.js';
import { filesFor, readMultipart } from '../lib/multipart.js';
import { config } from '../config.js';
import { bookFromQuote, loadQuote } from '../domain/booking.js';
import { findZone } from '../domain/zones.js';
import { distanceBetween } from '../domain/distance.js';
import { RETURN_LEG_MULTIPLIER, priceReturnLeg } from '../domain/pricing.js';
import { can, type OrgRole } from '../domain/organizations.js';
import { shipmentResponsibility } from '../domain/businessShipments.js';
import { openOfferAreas } from '../domain/areas.js';
import { appealEligibility, appealJson, raiseAppeal } from '../domain/appeals.js';
import type { VehicleCode } from '../domain/vehicles.js';

const JobBody = z.object({
  quoteId: z.string().min(1),
  paymentMethod: z.enum(['cod', 'online']),
  receiverName: z.string().min(2).max(120),
  receiverPhone: z.string().min(6).max(30),
  notes: z.string().max(500).optional(),
});

const AppealBody = z.object({
  reason: z.string().min(1).max(1000),
});

const AdvanceBody = z.object({
  to: z.enum(['en_route_pickup', 'at_pickup', 'loaded', 'in_transit', 'at_dropoff']),
});

const CancelBody = z.object({ revision: z.string().max(512).optional(), reason: z.string().min(2).max(300) });
const ReturnBody = z.object({
  receiver: z.string().min(2).max(120).optional(),
  note: z.string().max(300).optional(),
  proof: z.string().max(300).optional(),
});
const CollectBody = z.object({ method: z.enum(['cash', 'instapay', 'wallet']).optional() });
const LocationBody = z.object({
  lat: zNum(z.number().min(-90).max(90)),
  lng: zNum(z.number().min(-180).max(180)),
  at: IsoDate.optional(),
});
const BidBody = z.object({ amount: zNum(z.number().int().min(50).max(100000)) });
const AdjustmentBody = z.object({
  kind: z.enum(['stairs', 'loading', 'waiting', 'other']),
  amount: zNum(z.number().int().positive().max(50000)),
  note: z.string().min(3).max(300),
});
const DecideBody = z.object({ approve: z.boolean(), note: z.string().max(300).optional() });

const ReturnLegBody = z.object({
  pickupZoneId: z.string().min(1),
  dropoffZoneId: z.string().min(1),
  scheduledAt: IsoDate,
  pickupAddress: z.string().min(3).max(300).optional(),
  dropoffAddress: z.string().min(3).max(300).optional(),
});

export function jobListJson(db: DB, job: JobRow, viewer: Viewer) {
  return serializeJob(db, job, viewer);
}

function canViewJob(db: DB, job: JobRow, viewer: Viewer): boolean {
  if (viewer.role === 'ops' || viewer.role === 'admin') return true;
  if (viewer.role === 'shipper') return !job.organization_id && job.shipper_id === viewer.id;
  if (job.driver_id === viewer.id) return true;
  // A driver may look at an unassigned offer if it is in their class.
  if (job.driver_id === null && job.status === 'requested') {
    const d = db.prepare('SELECT vehicle_code FROM drivers WHERE user_id = ?').get(viewer.id) as
      | { vehicle_code: string | null }
      | undefined;
    return Boolean(d && d.vehicle_code === job.vehicle_code);
  }
  return false;
}

function assertDriverEligible(db: DB, driverId: string, job: JobRow) {
  const blocked = driverIneligibility(db, driverId, job.vehicle_code);
  if (!blocked) return;
  if (blocked.code === 'no_profile') throw forbidden('No driver profile for this account');
  if (blocked.code === 'kyc_required') {
    throw conflict(
      `Your KYC is ${(blocked.kycStatus ?? '').replace('_', ' ')}. Only approved drivers can take jobs.`,
      'kyc_required',
    );
  }
  if (blocked.code === 'vehicle_mismatch') {
    throw conflict(
      `This job needs a ${job.vehicle_code} vehicle and your registered class is ${blocked.driverVehicle ?? 'none'}.`,
    );
  }
  throw conflict(
    `Cash commission owed (${blocked.owed} EGP) is over the ${blocked.cap} EGP cap. ` +
      'Settle the balance to receive new jobs.',
    'commission_cap_reached',
  );
}

export function registerJobRoutes(
  app: FastifyInstance,
  db: DB,
  auth: ReturnType<typeof makeAuth>,
) {
  app.post('/jobs', { preHandler: [auth.requireRole('shipper', 'ops', 'admin')] }, async (req) => {
    const body = parse(JobBody, req.body);
    const quote = loadQuote(db, body.quoteId);
    if (req.user!.role === 'shipper' && quote.shipper_id !== req.user!.id) {
      throw forbidden('This quote belongs to another shipper');
    }
    // The row, the state machine and the events all come from one shared booking path, so
    // a business booking and this one cannot become two different engines.
    const booked = bookFromQuote(db, {
      quote,
      actor: req.user!,
      receiverName: body.receiverName,
      receiverPhone: body.receiverPhone,
      notes: body.notes ?? null,
      paymentMethod: body.paymentMethod,
    });
    return serializeJob(db, booked, req.user!, { events: true, otp: true });
  });

  app.get('/jobs', async (req) => {
    const viewer = req.user!;
    const q = req.query as Record<string, unknown>;
    const { limit, cursor } = parsePaging(q);
    const where: string[] = [];
    const params: unknown[] = [];

    if (viewer.role === 'shipper') {
      where.push('shipper_id = ? AND organization_id IS NULL');
      params.push(viewer.id);
    } else if (viewer.role === 'driver') {
      const d = db.prepare('SELECT vehicle_code FROM drivers WHERE user_id = ?').get(viewer.id) as
        | { vehicle_code: string | null }
        | undefined;
      // An open offer reaches only the drivers who work in its pickup area (decision
      // 1A). The filter sits on the unassigned branch on purpose: a job this driver has
      // already accepted stays on their list whatever they do to their areas later.
      const areas = openOfferAreas(db, viewer.id);
      const areaClause = areas.length ? ` AND pickup_zone_id IN (${areas.map(() => '?').join(',')})` : '';
      where.push(`(driver_id = ? OR (driver_id IS NULL AND status = ? AND vehicle_code = ?${areaClause}))`);
      params.push(viewer.id, 'requested', d?.vehicle_code ?? '∅', ...areas);
    }

    if (typeof q.status === 'string' && q.status) {
      const statuses = q.status.split(',').map((s) => s.trim()).filter(Boolean);
      for (const s of statuses) if (!isJobState(s)) throw badRequest(`status: unknown state "${s}"`);
      where.push(`status IN (${statuses.map(() => '?').join(',')})`);
      params.push(...statuses);
    }

    const page = keyset(cursor);
    const sql =
      `SELECT * FROM jobs WHERE ${where.length ? where.join(' AND ') : '1 = 1'}${page.sql}
       ORDER BY created_at DESC, id DESC LIMIT ?`;
    const rows = db.prepare(sql).all(...params, ...page.params, limit + 1) as JobRow[];
    const pageRows = rows.slice(0, limit);

    return {
      jobs: pageRows.map((j) => serializeJob(db, j, viewer)),
      nextCursor: rows.length > limit ? encodeCursor(pageRows[pageRows.length - 1].created_at, pageRows[pageRows.length - 1].id) : null,
    };
  });

  app.get('/jobs/:id', async (req) => {
    const { id } = req.params as { id: string };
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    if (!canViewJob(db, job, req.user!)) {
      throw forbidden(
        req.user!.role === 'driver'
          ? 'This job is assigned to another driver'
          : 'This job belongs to another shipper',
      );
    }
    return serializeJob(db, job, req.user!, { events: true, otp: true });
  });

  /**
   * Return leg: a second job on the same corridor at the 0.6 multiplier, linked to the
   * parent. One per parent, and only while the parent is still live.
   */
  app.post('/jobs/:id/return-leg', async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(ReturnLegBody, req.body);
    const parent = loadJob(db, id);
    if (!parent) throw notFound('Job not found');
    const isOps = req.user!.role === 'ops' || req.user!.role === 'admin';
    if (!isOps && !(req.user!.role === 'shipper' && !parent.organization_id && parent.shipper_id === req.user!.id)) {
      throw forbidden('Only the shipper who booked the job or MOVZI ops can add a return leg');
    }
    const parentQuote = parent.quote_id
      ? (db.prepare('SELECT return_leg FROM quotes WHERE id = ?').get(parent.quote_id) as
          | { return_leg: string }
          | undefined)
      : undefined;
    // A return leg is the discounted second half of one trip. If it could carry a return
    // leg of its own, the 0.6 multiplier would chain: each leg would be booked against the
    // same original quote, on any corridor, for ever. One parent, one discounted leg.
    if (parent.is_return_leg) {
      throw conflict(
        `Job ${parent.id} is itself a return leg of ${parent.parent_job_id}: a return leg cannot have a return leg.`,
        'return_leg_chain',
      );
    }
    const offered = parentQuote ? JSON.parse(parentQuote.return_leg) : JSON.parse(parent.return_leg);
    if (!offered?.available) {
      throw conflict('This job was not quoted with a return leg: it is a same-city trip.', 'return_leg_unavailable');
    }
    if (['completed', 'cancelled', 'expired'].includes(parent.status)) {
      throw conflict(
        `A return leg cannot be added once the parent job is ${parent.status}`,
        'illegal_transition',
      );
    }
    const existing = db.prepare('SELECT id FROM jobs WHERE parent_job_id = ?').get(parent.id) as
      | { id: string }
      | undefined;
    if (existing) {
      throw conflict(
        `This job already has a return leg (${existing.id}). Only one return leg is allowed per job.`,
        'return_leg_exists',
      );
    }
    const pickup = findZone(body.pickupZoneId);
    const dropoff = findZone(body.dropoffZoneId);
    if (!pickup) throw badRequest(`pickupZoneId: unknown zone "${body.pickupZoneId}"`);
    if (!dropoff) throw badRequest(`dropoffZoneId: unknown zone "${body.dropoffZoneId}"`);
    if (pickup.id === dropoff.id) throw badRequest('pickupZoneId and dropoffZoneId are the same zone');
    // The discount belongs to bringing the same vehicle back, so the leg has to be the
    // parent's corridor in reverse. Without this the 0.6 price was available on any route.
    if (pickup.id !== parent.dropoff_zone_id || dropoff.id !== parent.pickup_zone_id) {
      throw new ApiError(
        400,
        'return_leg_corridor',
        `A return leg runs the parent's corridor in reverse: ${parent.dropoff_zone_id} to ${parent.pickup_zone_id}.`,
      );
    }

    const distance = distanceBetween(pickup.id, dropoff.id, db);
    const price = priceReturnLeg({ vehicleCode: parent.vehicle_code as VehicleCode, distanceKm: distance.km });
    const scheduledAt = new Date(body.scheduledAt).toISOString();
    const newIdValue = newId('job');
    const at = nowIso();
    const podOtp = newPodOtp();
    const parentItems = JSON.parse(parent.items);
    const returnLegMeta = {
      available: false,
      note: `Return leg of ${parent.id}: ${distance.km} km at ${RETURN_LEG_MULTIPLIER}× the per-km rate.`,
    };

    const create = db.transaction(() => {
      db.prepare(
        `INSERT INTO jobs (id, quote_id, shipper_id, driver_id, status, payment_method, receiver_name, receiver_phone,
          notes, pickup_zone_id, dropoff_zone_id, pickup_address, dropoff_address, scheduled_at, distance_km,
          vehicle_code, items, line_items, price_subtotal, price_total, commission, driver_payout, return_leg,
          parent_job_id, is_return_leg, pod_otp, tracking_token, receipt_token, biddable, created_at, updated_at)
         VALUES (@id, @quote_id, @shipper_id, NULL, 'quoted', @payment_method, @receiver_name, @receiver_phone,
          @notes, @pickup_zone_id, @dropoff_zone_id, @pickup_address, @dropoff_address, @scheduled_at, @distance_km,
          @vehicle_code, @items, @line_items, @price_subtotal, @price_total, @commission, @driver_payout, @return_leg,
          @parent_job_id, 1, @pod_otp, @tracking_token, @receipt_token, 0, @created_at, @updated_at)`,
      ).run({
        id: newIdValue,
        quote_id: parent.quote_id,
        shipper_id: parent.shipper_id,
        payment_method: parent.payment_method,
        receiver_name: parent.receiver_name,
        receiver_phone: parent.receiver_phone,
        notes: parent.notes,
        pickup_zone_id: pickup.id,
        dropoff_zone_id: dropoff.id,
        pickup_address: body.pickupAddress ?? parent.dropoff_address,
        dropoff_address: body.dropoffAddress ?? parent.pickup_address,
        scheduled_at: scheduledAt,
        distance_km: distance.km,
        vehicle_code: parent.vehicle_code,
        items: JSON.stringify(parentItems),
        line_items: JSON.stringify(price.lineItems),
        price_subtotal: price.subtotal,
        price_total: price.total,
        commission: price.commission,
        driver_payout: price.driverPayout,
        return_leg: JSON.stringify(returnLegMeta),
        parent_job_id: parent.id,
        pod_otp: podOtp,
        tracking_token: newTrackingToken(),
        receipt_token: newTrackingToken(),
        created_at: at,
        updated_at: at,
      });
      recordEvent(db, {
        jobId: newIdValue,
        type: 'created',
        actorId: req.user!.id,
        actorRole: req.user!.role,
        to: 'quoted',
        payload: { returnLegOf: parent.id, total: price.total },
        at,
      });
    });
    create();

    let job = loadJob(db, newIdValue)!;
    job = applyTransition(db, job, 'requested', 'shipper', {
      actorId: req.user!.id,
      type: 'booked',
      payload: { paymentMethod: parent.payment_method, returnLegOf: parent.id },
      at: nowIso(),
    });
    recordEvent(db, {
      jobId: job.id,
      type: 'return_leg_created',
      actorId: req.user!.id,
      actorRole: req.user!.role,
      payload: { parentJobId: parent.id, distanceKm: distance.km, total: price.total },
    });

    return serializeJob(db, loadJob(db, job.id)!, req.user!, { events: true, otp: true });
  });

  /**
   * Post-trip charges discovered at the door. Nothing is re-priced silently: the driver
   * (or ops) raises a pending adjustment, the shipper approves or declines, and only an
   * approval moves the job total and writes a ledger row.
   */
  app.post('/jobs/:id/adjustment', async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(AdjustmentBody, req.body);
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    const isOps = req.user!.role === 'ops' || req.user!.role === 'admin';
    const isDriver = req.user!.role === 'driver' && job.driver_id === req.user!.id;
    if (!isOps && !isDriver) throw forbidden('Only the assigned driver or MOVZI ops can raise an adjustment');
    if (['cancelled', 'expired', 'requested', 'quoted'].includes(job.status)) {
      throw conflict(`An adjustment cannot be raised while the job is ${job.status}`, 'illegal_transition');
    }
    const id2 = newId('adj');
    db.prepare(
      `INSERT INTO job_adjustments (id, job_id, kind, amount, note, status, created_by, created_at)
       VALUES (?, ?, ?, ?, ?, 'pending', ?, ?)`,
    ).run(id2, job.id, body.kind, body.amount, body.note, req.user!.id, nowIso());
    recordEvent(db, {
      jobId: job.id,
      type: 'adjustment_requested',
      actorId: req.user!.id,
      actorRole: req.user!.role,
      payload: { adjustmentId: id2, kind: body.kind, amount: body.amount, note: body.note },
    });
    return serializeJob(db, loadJob(db, job.id)!, req.user!, { events: true, otp: isOps });
  });

  app.post('/jobs/:id/adjustment/:adjustmentId/decide', async (req) => {
    const { id, adjustmentId } = req.params as { id: string; adjustmentId: string };
    const body = parse(DecideBody, req.body);
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    const isOps = req.user!.role === 'ops' || req.user!.role === 'admin';
    if (!isOps && !(req.user!.role === 'shipper' && !job.organization_id && job.shipper_id === req.user!.id)) {
      throw forbidden('Only the shipper who booked the job or MOVZI ops can decide an adjustment');
    }
    const adjustment = db.prepare('SELECT * FROM job_adjustments WHERE id = ? AND job_id = ?').get(adjustmentId, job.id) as
      | { id: string; amount: number; status: string; kind: string; note: string }
      | undefined;
    if (!adjustment) throw notFound('Adjustment not found');
    if (adjustment.status !== 'pending') throw conflict(`This adjustment is already ${adjustment.status}`);

    const at = nowIso();
    if (!body.approve) {
      db.prepare("UPDATE job_adjustments SET status = 'declined', decided_by = ?, decided_at = ? WHERE id = ?").run(
        req.user!.id,
        at,
        adjustment.id,
      );
      recordEvent(db, {
        jobId: job.id,
        type: 'adjustment_declined',
        actorId: req.user!.id,
        actorRole: req.user!.role,
        payload: { adjustmentId: adjustment.id, amount: adjustment.amount, note: body.note },
        at,
      });
      return serializeJob(db, loadJob(db, job.id)!, req.user!, { events: true, otp: isOps });
    }

    if (['cancelled','expired','requested','quoted'].includes(job.status)) {
      throw conflict('Cannot approve an adjustment at this stage', 'adjustment_not_allowed');
    }
    // The charge grows; the driver's base payout does not. The adjustment is its own ledger
    // row and the driver is paid it once, from that row. Folding it into driver_payout as
    // well (which is what this used to do) counted the same money twice at completion and
    // never reached the wallet at all if the job had already completed.
    const walletAdjustment = job.payment_method === 'online';
    const jobCompleted = ['completed', 'disputed'].includes(job.status);
    // A wallet adjustment waits with the job's payout for the same window; one approved
    // after completion is settled on the spot, because that payout has already landed.
    const settledNow = !walletAdjustment || jobCompleted;
    const approve = db.transaction(() => {
      db.prepare(
        "UPDATE job_adjustments SET status = 'approved', decided_by = ?, decided_at = ? WHERE id = ?",
      ).run(req.user!.id, at, adjustment.id);
      db.prepare('UPDATE jobs SET price_total = price_total + ?, updated_at = ? WHERE id = ?').run(
        adjustment.amount,
        at,
        job.id,
      );
      db.prepare(
        `INSERT INTO ledger_entries (id, job_id, driver_id, kind, amount, channel, status, note, created_at, settled_at)
         VALUES (?, ?, ?, 'adjustment', ?, ?, ?, ?, ?, ?)`,
      ).run(
        newId('led'),
        job.id,
        job.driver_id,
        adjustment.amount,
        walletAdjustment ? 'wallet' : 'cash',
        settledNow ? 'settled' : 'pending',
        `Approved ${adjustment.kind} adjustment: ${adjustment.note}`,
        at,
        settledNow ? at : null,
      );
      recordEvent(db, {
        jobId: job.id,
        type: 'adjustment_approved',
        actorId: req.user!.id,
        actorRole: req.user!.role,
        payload: { adjustmentId: adjustment.id, amount: adjustment.amount },
        at,
      });
    });
    approve();
    return serializeJob(db, loadJob(db, job.id)!, req.user!, { events: true, otp: isOps });
  });

  app.post('/jobs/:id/accept', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const { id } = req.params as { id: string };
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    if (job.driver_id && job.driver_id !== req.user!.id) {
      throw forbidden('This job is assigned to another driver');
    }
    assertDriverEligible(db, req.user!.id, job);
    if (db.prepare(`SELECT 1 FROM jobs WHERE driver_id = ? AND id <> ?
      AND status IN ('assigned','en_route_pickup','at_pickup','loaded','in_transit','at_dropoff') LIMIT 1`)
      .get(req.user!.id, id)) throw conflict('Finish the current move first', 'driver_busy');
    applyTransition(db, job, 'assigned', 'driver', {
      actorId: req.user!.id,
      type: 'accepted',
      payload: { driverId: req.user!.id },
    });
    db.prepare('UPDATE jobs SET driver_id = ? WHERE id = ?').run(req.user!.id, job.id);
    return serializeJob(db, loadJob(db, job.id)!, req.user!, { events: true, otp: false });
  });

  app.post('/jobs/:id/bid', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(BidBody, req.body);
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    if (!job.biddable) throw conflict('This job is not open to bids');
    if (job.status !== 'requested') {
      throw conflict(`Bids close once the job is ${job.status}`, 'illegal_transition');
    }
    assertDriverEligible(db, req.user!.id, job);
    const bidId = newId('bid');
    db.prepare(
      'INSERT INTO bids (id, job_id, driver_id, amount, status, created_at) VALUES (?, ?, ?, ?, ?, ?)',
    ).run(bidId, job.id, req.user!.id, body.amount, 'pending', nowIso());
    recordEvent(db, {
      jobId: job.id,
      type: 'bid',
      actorId: req.user!.id,
      actorRole: 'driver',
      payload: { amount: body.amount, bidId },
    });
    return { bidId, jobId: job.id, driverId: req.user!.id, amount: body.amount, status: 'pending' };
  });

  app.post('/jobs/:id/advance', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(AdvanceBody, req.body);
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    if (job.driver_id !== req.user!.id) {
      throw forbidden('Only the assigned driver can advance this job');
    }
    // The goods have to be photographed at pickup before the van leaves: the proof of
    // delivery checks that baseline, so a job that reaches the dropoff without one cannot
    // be delivered at all. Refuse the move instead of stranding the job at the door.
    if (body.to === 'at_dropoff') {
      const baseline = db
        .prepare('SELECT photos FROM job_conditions WHERE job_id = ?')
        .get(job.id) as { photos: string } | undefined;
      if (!baseline || (JSON.parse(baseline.photos) as string[]).length === 0) {
        throw conflict(
          'The goods at pickup have not been photographed. Capture them with POST /jobs/{id}/condition before arriving at the dropoff.',
          'condition_required',
        );
      }
    }
    const updated = applyTransition(db, job, body.to as JobState, 'driver', {
      actorId: req.user!.id,
      payload: { to: body.to },
    });
    return serializeJob(db, updated, req.user!, { events: true, otp: false });
  });

  app.get('/jobs/:id/cancel-preview', async (req) => {
    const { id } = req.params as { id: string };
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    const isOps = req.user!.role === 'ops' || req.user!.role === 'admin';
    const isOwner = req.user!.role === 'shipper' && !job.organization_id && job.shipper_id === req.user!.id;
    if (!isOps && !isOwner) throw forbidden('Only the shipper who booked the job or MOVZI ops can cancel it');
    return cancellationPreview(db, job);
  });

  app.post('/jobs/:id/cancel', async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(CancelBody, req.body);
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    const isOps = req.user!.role === 'ops' || req.user!.role === 'admin';
    const isOwner = req.user!.role === 'shipper' && !job.organization_id && job.shipper_id === req.user!.id;
    if (!isOps && !isOwner) throw forbidden('Only the shipper who booked the job or MOVZI ops can cancel it');
    const updated = cancelJob(db, job, {
      revision: body.revision,
      actorId: req.user!.id,
      actorRole: isOps ? (req.user!.role as 'ops' | 'admin') : 'shipper',
      reason: body.reason,
    });
    return serializeJob(db, loadJob(db, updated.id)!, req.user!, { events: true, otp: true });
  });

  /**
   * The goods are back with the sender. The app has always offered this button on a
   * move cancelled after pickup, and until now there was no route behind it: the ops
   * returns board read a `returned` event that nothing could write, so a return could
   * never be closed. The assigned driver records it, and ops can record it for him.
   */
  app.post('/jobs/:id/return', async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(ReturnBody, req.body ?? {});
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    const isOps = req.user!.role === 'ops' || req.user!.role === 'admin';
    const isDriver = req.user!.role === 'driver' && job.driver_id === req.user!.id;
    if (!isOps && !isDriver) {
      throw forbidden('Only the driver carrying the goods or MOVZI ops can record a return');
    }
    const row = db.transaction(() =>
      recordReturn(
        db,
        job,
        { receiver: body.receiver, note: body.note, proof: body.proof },
        { id: req.user!.id, role: isOps ? (req.user!.role as 'ops' | 'admin') : 'driver' },
      ),
    )();
    return {
      jobId: job.id,
      returnedAt: row.returned_at,
      returnedBy: row.returned_by,
      receiver: row.return_receiver,
      proof: row.return_proof,
      job: serializeJob(db, loadJob(db, job.id)!, req.user!, { events: true, otp: true }),
    };
  });

  /**
   * The shipper handed over the cash compensation for a move cancelled after pickup.
   * A payment event, recorded by the driver who received it (or by ops on his word):
   * it settles the fee in the ledger and turns the platform's share into commission he
   * owes. Before this, the fee was booked as collected the moment the move was cancelled,
   * which is money nobody had been given.
   */
  app.post('/jobs/:id/cancellation/collect', async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(CollectBody, req.body ?? {});
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    const isOps = req.user!.role === 'ops' || req.user!.role === 'admin';
    const isDriver = req.user!.role === 'driver' && job.driver_id === req.user!.id;
    if (!isOps && !isDriver) {
      throw forbidden('Only the driver who was paid or MOVZI ops can record this payment');
    }
    const row = db.transaction(() =>
      collectCompensation(
        db,
        job,
        { method: body.method ?? null },
        { id: req.user!.id, role: isOps ? (req.user!.role as 'ops' | 'admin') : 'driver' },
      ),
    )();
    return {
      jobId: job.id,
      compensation: row.compensation,
      collectedAt: row.collected_at,
      method: row.collect_method,
      job: serializeJob(db, loadJob(db, job.id)!, req.user!, { events: true, otp: true }),
    };
  });

  /**
   * The shipper says something went wrong. The reason is his own sentence and it
   * is required: ops cannot act on "something happened", and the driver needs to
   * read what he is being accused of. Photos are optional because a missing box
   * can be described and a damaged one can be photographed, and one of those two
   * cases is always in a hurry.
   *
   * The job leaves the normal flow: it moves to `disputed`, the driver's screen
   * stops offering the next step, and the ops dispute queue picks it up.
   */
  for (const route of ['/jobs/:id/dispute', '/business/organizations/:orgId/shipments/:id/dispute']) {
    app.post(route, async (req) => {
      const { orgId } = req.params as { orgId?: string };
      const { id } = req.params as { id: string };
      const job = loadJob(db, id);
      if (!job) throw notFound('Job not found');
      const isOps = req.user!.role === 'ops' || req.user!.role === 'admin';
      const isOwner = req.user!.role === 'shipper' && !job.organization_id && job.shipper_id === req.user!.id;
      if ((orgId && orgId !== job.organization_id) || (!orgId && job.organization_id && !isOps)) {
        throw notFound('Job not found');
      }
      // A company's shipment belongs to the company: an owner, manager or the
      // dispatcher responsible for it can raise the complaint, under the same
      // membership rule as every other business route. Someone outside the company
      // gets the same not-found a stranger gets everywhere else.
      let viaBusiness = false;
      if (!isOps && !isOwner) {
        // The job row carries the company; the responsibility row is the one place
        // that reads it back with the same shape every business route uses.
        const organizationId = shipmentResponsibility(db, job.id).organizationId;
        const membership = organizationId
          ? (db
              .prepare(
                `SELECT role FROM organization_memberships
                  WHERE organization_id = ? AND user_id = ? AND status = 'active'`,
              )
              .get(organizationId, req.user!.id) as { role: OrgRole } | undefined)
          : undefined;
        if (membership && can(membership.role, 'complaints.create')) {
          if (membership.role === 'dispatcher') {
            const responsibility = shipmentResponsibility(db, job.id);
            if (responsibility.assignedEmployeeId !== req.user!.id) {
              throw forbidden('A dispatcher can raise a complaint on the shipments they are responsible for');
            }
          }
          viaBusiness = true;
        }
      }
      if (!isOps && !isOwner && !viaBusiness) {
        throw notFound('Job not found');
      }
      const body = await readMultipart(req);
      const reason = (body.fields.reason ?? '').trim();
      if (reason.length < 3) {
        throw badRequest('A dispute needs a reason: say what went wrong (at least 3 characters)');
      }
      if (reason.length > 500) throw badRequest('Keep the reason under 500 characters');
      const photos = filesFor(body, 'photos');
      if (photos.length > 4) throw badRequest(`Too many photos (${photos.length}). Attach up to 4.`);
      // A stable identifier, not a label: the app localises the words, and ops reads
      // the same category whatever language the customer was using.
      const category = (body.fields.category ?? '').trim();
      const categories = [
        'damaged',
        'missing',
        'not_delivered',
        'amount',
        'driver',
        'other',
      ];
      if (category && !categories.includes(category)) {
        throw badRequest(`Unknown problem category "${category}"`);
      }
      // The transition is the customer's own dispute from the state machine's point
      // of view: the company is the customer here, whichever of its people filed it.
      const actor = isOps ? (req.user!.role as 'ops' | 'admin') : 'shipper';
      if (!isLegal(job.status, 'disputed', actor)) {
        throw conflict(
          `A ${job.status} job cannot be disputed. Disputes open once the driver has delivered the load.`,
          'dispute_not_allowed',
        );
      }
      if (job.resolved_at || job.dispute_outcome) {
        throw conflict('This complaint has been decided. Use the appeal process.', 'dispute_resolved');
      }
      if (job.dispute_flagged && job.status === 'disputed') {
        throw conflict('This job is already under dispute; MOVZI ops is reviewing it', 'already_disputed');
      }

      const urls: string[] = [];
      if (photos.length) {
        fs.mkdirSync(config.uploadsDir, { recursive: true });
        for (const photo of photos) {
          const photoId = newId('dsp');
          const ext = photo.mime.includes('png') ? 'png' : 'jpg';
          fs.writeFileSync(path.join(config.uploadsDir, `${photoId}.${ext}`), photo.buffer);
          urls.push(`/uploads/${photoId}.${ext}`);
        }
      }

      const at = nowIso();
      const updated = db.transaction(() => {
        db.prepare(
          `UPDATE jobs SET dispute_flagged = 1, dispute_reason = ?, dispute_photos = ?,
             dispute_raised_by = ?, dispute_raised_at = ? WHERE id = ?`,
        ).run(reason, JSON.stringify(urls), req.user!.id, at, job.id);
        return applyTransition(db, loadJob(db, job.id)!, 'disputed', actor, {
          actorId: req.user!.id,
          type: 'dispute_raised',
          payload: { reason, photos: urls.length, category: category || null },
          at,
        });
      })();
      // Never return the personal pricing/tokens envelope to an employee.
      if (viaBusiness) return { id, status: updated.status };
      return serializeJob(db, loadJob(db, updated.id)!, req.user!, { events: true, otp: true });
    });
  }

  /**
   * The complaint's appeal state (decision 3): whether this customer can appeal, how
   * long is left, and what happened to an appeal already raised. The app shows this
   * instead of deciding for itself whether the button belongs on the screen.
   */
  app.get('/jobs/:id/appeal', async (req) => {
    const { id } = req.params as { id: string };
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    if (!canViewJob(db, job, req.user!)) {
      // Same answer as an id that does not exist. A 403 here told the caller that
      // this move is real and belongs to someone else, which is an existence oracle
      // for every job id in the system.
      throw notFound('Job not found');
    }
    const check = appealEligibility(db, job);
    return {
      eligible: check.eligible,
      reason: check.reason,
      windowHours: check.windowHours,
      perComplaint: check.perComplaint,
      appealsUsed: check.appealsUsed,
      resolvedAt: check.resolvedAt,
      deadline: check.deadline,
      appeal: check.appeal,
    };
  });

  /**
   * The customer's own confirmation that the goods arrived. The driver's POD closes the
   * move; this records that the person who owns the goods accepted them - until now the
   * button existed and called nothing, so the only party on record was the driver.
   *
   * A fact, not a transition: nothing moves, nothing is released, the driver's flow is
   * untouched. Calling it twice changes nothing and returns the same job.
   */
  app.post(
    '/jobs/:id/confirm-receipt',
    { preHandler: [auth.requireRole('shipper')] },
    async (req) => {
      const { id } = req.params as { id: string };
      const job = loadJob(db, id);
      if (!job) throw notFound('Job not found');
      if (job.organization_id || job.shipper_id !== req.user!.id) {
        throw forbidden('Only the shipper who booked the move can confirm its receipt');
      }
      if (!['delivered', 'completed'].includes(job.status)) {
        throw conflict(
          `A ${job.status} move has no delivery to confirm yet`,
          'receipt_not_confirmable',
        );
      }
      // A complaint under review is not something a confirmation can paper over: the
      // goods are in dispute, and only the decision closes that. Confirming receipt
      // stays possible once the complaint is decided.
      if (job.dispute_flagged && !job.resolved_at) {
        throw conflict(
          'This move has a complaint under review. Confirming receipt cannot close it; the decision does.',
          'already_disputed',
        );
      }
      const existing = db
        .prepare(
          "SELECT at FROM job_events WHERE job_id = ? AND type = 'shipper_confirmed' LIMIT 1",
        )
        .get(job.id) as { at: string } | undefined;
      const at = nowIso();
      const updated = db.transaction(() => {
        if (!existing) {
          recordEvent(db, {
            jobId: job.id,
            type: 'shipper_confirmed',
            actorId: req.user!.id,
            actorRole: 'shipper',
            payload: { status: job.status },
            at,
          });
        }
        // The consequence: the move is finished. What it does not do is just as much the
        // rule - it moves no money, releases no compensation and touches no complaint.
        if (job.status === 'delivered') {
          return applyTransition(db, loadJob(db, job.id)!, 'completed', 'shipper', {
            actorId: req.user!.id,
            type: 'receipt_confirmed',
            payload: { by: 'shipper' },
            at,
          });
        }
        return loadJob(db, job.id)!;
      })();
      return serializeJob(db, updated, req.user!, { events: true, otp: true });
    },
  );

  app.post('/jobs/:id/appeal', { preHandler: [auth.requireRole('shipper')] }, async (req) => {
    const { id } = req.params as { id: string };
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    if (job.organization_id) throw notFound('Use the company case workflow');
    const contentType = String(req.headers['content-type'] ?? '');
    let reason = '';
    const urls: string[] = [];
    if (contentType.includes('multipart/form-data')) {
      const body = await readMultipart(req);
      reason = (body.fields.reason ?? '').trim();
      const photos = filesFor(body, 'photos');
      if (photos.length > 4) throw badRequest(`Too many photos (${photos.length}). Attach up to 4.`);
      if (photos.length) {
        fs.mkdirSync(config.uploadsDir, { recursive: true });
        for (const photo of photos) {
          const photoId = newId('apl');
          const ext = photo.mime.includes('png') ? 'png' : 'jpg';
          fs.writeFileSync(path.join(config.uploadsDir, `${photoId}.${ext}`), photo.buffer);
          urls.push(`/uploads/${photoId}.${ext}`);
        }
      }
    } else {
      reason = parse(AppealBody, req.body).reason;
    }
    const row = raiseAppeal(db, { job, userId: req.user!.id, reason, evidence: urls });
    return {
      appeal: appealJson(row),
      job: serializeJob(db, loadJob(db, id)!, req.user!, { events: true, otp: true }),
    };
  });

  app.post('/jobs/:id/location', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(LocationBody, req.body);
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    if (job.driver_id !== req.user!.id) throw forbidden('Only the assigned driver can post a location');
    const active = ['assigned', ...TRANSPORT_STATES].includes(job.status);
    if (!active) throw conflict(`Location pings are only accepted while the job is active, not ${job.status}`);
    const count = db.prepare('SELECT count(*) AS n FROM job_track WHERE job_id = ?').get(job.id) as { n: number };
    const at = body.at ? new Date(body.at).toISOString() : nowIso();
    db.prepare('INSERT INTO job_track (id, job_id, lat, lng, at, seq) VALUES (?, ?, ?, ?, ?, ?)').run(
      newId('trk'),
      job.id,
      body.lat,
      body.lng,
      at,
      count.n + 1,
    );
    return { ok: true, point: { lat: body.lat, lng: body.lng, at } };
  });

  app.get('/jobs/:id/track', async (req) => {
    const { id } = req.params as { id: string };
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    if (!canViewJob(db, job, req.user!)) throw forbidden('You cannot see this job');
    const points = db
      .prepare('SELECT lat, lng, at, seq FROM job_track WHERE job_id = ? ORDER BY seq ASC')
      .all(job.id) as { lat: number; lng: number; at: string; seq: number }[];
    return {
      jobId: job.id,
      status: job.status,
      points: points.map((p) => ({ lat: p.lat, lng: p.lng, at: p.at, seq: p.seq })),
      last: points.length ? { lat: points[points.length - 1].lat, lng: points[points.length - 1].lng, at: points[points.length - 1].at } : null,
    };
  });

  // Exposed so ops can see live dispatch state on one screen without N calls.
  app.get('/ops/dispatch', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const rows = db
      .prepare("SELECT * FROM jobs WHERE status IN ('requested','assigned','en_route_pickup','at_pickup','loaded','in_transit','at_dropoff') ORDER BY scheduled_at ASC")
      .all() as JobRow[];
    const drivers = db
      .prepare(
        `SELECT u.id, u.name, d.vehicle_code, d.available, d.zone_id, d.kyc_status
         FROM drivers d JOIN users u ON u.id = d.user_id WHERE d.kyc_status = 'approved'`,
      )
      .all();
    return { jobs: rows.map((j) => serializeJob(db, j, req.user!)), drivers, commissionCap: config.commissionCapEgp };
  });
}
