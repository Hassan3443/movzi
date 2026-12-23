import type { DB } from '../db/index.js';
import { conflict, notFound } from '../lib/errors.js';
import { newId, newPodOtp, newTrackingToken } from '../lib/ids.js';
import { isPast, nowIso } from '../lib/time.js';
import { applyTransition, loadJob, recordEvent, type JobRow } from './jobs.js';

/**
 * One place that turns a priced quote into a job.
 *
 * It was lifted out of POST /jobs when business booking arrived, so the personal
 * product and the business product cannot drift into two booking engines: the
 * quote is claimed the same conditional way, the state machine takes the same
 * `booked` step, and the same events are recorded. Business adds columns to the
 * row it writes; it does not add a second way to write one.
 */

export interface BookableQuote {
  estimator_overflow?: number;
  volume_m3?: number;
  weight_kg?: number;
  id: string;
  shipper_id: string;
  status: string;
  expires_at: string;
  pickup_zone_id: string;
  dropoff_zone_id: string;
  pickup_address: string;
  dropoff_address: string;
  scheduled_at: string;
  distance_km: number;
  vehicle_code: string;
  items: string;
  line_items: string;
  subtotal: number;
  total: number;
  commission: number;
  driver_payout: number;
  return_leg: string;
}

export interface BookActor {
  id: string;
  role: string;
}

/** The company facts a business booking adds to the row. Absent for a personal one. */
export interface BookOrganization {
  id: string;
  locationId: string | null;
  orderRef: string | null;
  paymentResponsibility: 'company' | 'recipient';
  driverInstructions: string | null;
  internalNotes: string | null;
  createdByUserId: string;
}

export interface BookInput {
  quote: BookableQuote;
  actor: BookActor;
  receiverName: string;
  receiverPhone: string;
  notes?: string | null;
  paymentMethod: 'cod' | 'online';
  organization?: BookOrganization | null;
}

export function loadQuote(db: DB, quoteId: string): BookableQuote {
  const quote = db.prepare('SELECT * FROM quotes WHERE id = ?').get(quoteId) as
    | BookableQuote
    | undefined;
  if (!quote) throw notFound('Quote not found');
  return quote;
}

/** The guards every booking shares, before a row is written. */
export function assertQuoteBookable(quote: BookableQuote): void {
  if (quote.status === 'booked') {
    throw conflict('This quote has already been booked into a job', 'quote_already_used');
  }
  if (quote.status !== 'quoted') {
    throw conflict(`This quote is ${quote.status} and cannot be booked`);
  }
  if (quote.estimator_overflow) {
    throw conflict('الحمولة أكبر من العربيات المتاحة حاليًا.', 'cargo_over_capacity',
      {volumeM3: quote.volume_m3, weightKg: quote.weight_kg});
  }
  if (isPast(quote.expires_at)) {
    throw conflict('This quote has expired. Request a fresh quote.', 'quote_expired');
  }
}

export function bookFromQuote(db: DB, input: BookInput): JobRow {
  const { quote, actor, organization } = input;
  assertQuoteBookable(quote);

  const pickupZone = db.prepare('SELECT city FROM zones WHERE id = ?').get(quote.pickup_zone_id) as
    | { city: string }
    | undefined;
  const dropoffZone = db.prepare('SELECT city FROM zones WHERE id = ?').get(quote.dropoff_zone_id) as
    | { city: string }
    | undefined;
  // Long inter-city corridors are also open to bids (SPEC §2).
  const metro = new Set(['Cairo', 'Giza']);
  const biddable =
    Boolean(pickupZone && dropoffZone && pickupZone.city !== dropoffZone.city &&
      !(metro.has(pickupZone.city) && metro.has(dropoffZone.city))) ||
    quote.distance_km >= 120;

  const id = newId('job');
  const at = nowIso();
  const podOtp = newPodOtp();

  const book = db.transaction(() => {
    // Claim the quote with one conditional write: a second booking of the same quote,
    // however it is raced, changes no rows and gets a 409 instead of a second job.
    const claim = db
      .prepare("UPDATE quotes SET status = 'booked' WHERE id = ? AND status = 'quoted'")
      .run(quote.id);
    if (claim.changes !== 1) {
      throw conflict('This quote has already been booked into a job', 'quote_already_used');
    }
    db.prepare(
      `INSERT INTO jobs (id, quote_id, shipper_id, driver_id, status, payment_method, receiver_name, receiver_phone,
        notes, pickup_zone_id, dropoff_zone_id, pickup_address, dropoff_address, scheduled_at, distance_km,
        vehicle_code, items, line_items, price_subtotal, price_total, commission, driver_payout, return_leg,
        pod_otp, tracking_token, receipt_token, biddable, created_at, updated_at,
        organization_id, created_by_user_id, pickup_location_id, order_ref, payment_responsibility,
        booking_source, driver_instructions, internal_notes, assigned_employee_id)
       VALUES (@id, @quote_id, @shipper_id, NULL, 'quoted', @payment_method, @receiver_name, @receiver_phone,
        @notes, @pickup_zone_id, @dropoff_zone_id, @pickup_address, @dropoff_address, @scheduled_at, @distance_km,
        @vehicle_code, @items, @line_items, @price_subtotal, @price_total, @commission, @driver_payout, @return_leg,
        @pod_otp, @tracking_token, @receipt_token, @biddable, @created_at, @updated_at,
        @organization_id, @created_by_user_id, @pickup_location_id, @order_ref, @payment_responsibility,
        @booking_source, @driver_instructions, @internal_notes, @assigned_employee_id)`,
    ).run({
      id,
      quote_id: quote.id,
      shipper_id: quote.shipper_id,
      payment_method: input.paymentMethod,
      receiver_name: input.receiverName,
      receiver_phone: input.receiverPhone,
      notes: input.notes ?? null,
      pickup_zone_id: quote.pickup_zone_id,
      dropoff_zone_id: quote.dropoff_zone_id,
      pickup_address: quote.pickup_address,
      dropoff_address: quote.dropoff_address,
      scheduled_at: quote.scheduled_at,
      distance_km: quote.distance_km,
      vehicle_code: quote.vehicle_code,
      items: quote.items,
      line_items: quote.line_items,
      price_subtotal: quote.subtotal,
      price_total: quote.total,
      commission: quote.commission,
      driver_payout: quote.driver_payout,
      return_leg: quote.return_leg,
      pod_otp: podOtp,
      tracking_token: newTrackingToken(),
      receipt_token: newTrackingToken(),
      biddable: biddable ? 1 : 0,
      created_at: at,
      updated_at: at,
      organization_id: organization?.id ?? null,
      created_by_user_id: organization ? organization.createdByUserId : null,
      pickup_location_id: organization?.locationId ?? null,
      order_ref: organization?.orderRef ?? null,
      // A personal move keeps the receiver paying, which is what the product did before
      // this column existed.
      payment_responsibility: organization ? organization.paymentResponsibility : 'recipient',
      booking_source: organization ? 'business' : 'personal',
      driver_instructions: organization?.driverInstructions ?? null,
      internal_notes: organization?.internalNotes ?? null,
      // The employee who books a company shipment starts as the one responsible for
      // it. It is a separate reference from the creator so it can move without the
      // audit trail losing who booked it.
      assigned_employee_id: organization ? organization.createdByUserId : null,
    });

    recordEvent(db, {
      jobId: id,
      type: 'created',
      actorId: actor.id,
      actorRole: actor.role as 'shipper' | 'driver' | 'ops' | 'admin',
      to: 'quoted',
      payload: { quoteId: quote.id, total: quote.total },
    });

    let job = loadJob(db, id)!;
    job = applyTransition(db, job, 'requested', 'shipper', {
      actorId: actor.id,
      type: 'booked',
      payload: {
        paymentMethod: input.paymentMethod,
        biddable,
        ...(organization ? { organizationId: organization.id, orderRef: organization.orderRef } : {}),
      },
    });

    const eligible = db
      .prepare(
        `SELECT count(*) AS n FROM drivers d JOIN users u ON u.id = d.user_id
         WHERE d.kyc_status = 'approved' AND d.vehicle_code = ? AND d.available = 1`,
      )
      .get(quote.vehicle_code) as { n: number };
    recordEvent(db, {
      jobId: id,
      type: 'offered',
      actorRole: 'system',
      payload: { eligibleDrivers: eligible.n, vehicleCode: quote.vehicle_code, biddable },
    });
    return job;
  });

  try {
    return book();
  } catch (err) {
    // The unique index on quote_id is the last line of defence behind the conditional
    // claim. If it fires, the quote already has a job and the answer is the same 409.
    const e = err as { code?: string; message?: string };
    if (e.code === 'SQLITE_CONSTRAINT_UNIQUE' && String(e.message).includes('jobs.quote_id')) {
      throw conflict('This quote has already been booked into a job', 'quote_already_used');
    }
    throw err;
  }
}
