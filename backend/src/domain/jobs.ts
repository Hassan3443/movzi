import type { DB } from '../db/index.js';
import { signedFilePath } from '../lib/signed.js';
import { newId } from '../lib/ids.js';
import { nowIso } from '../lib/time.js';
import { findZone } from './zones.js';
import { walletFor } from './ledger.js';
import { cancellationJson } from './cancellation.js';
import { jobBusinessBlock } from './organizations.js';
import { ensureReference } from './references.js';
import {
  assertTransition,
  nextStates,
  type ActorRole,
  type JobState,
} from './stateMachine.js';

export interface JobRow {
  id: string;
  quote_id: string | null;
  shipper_id: string;
  organization_id?: string | null;
  driver_id: string | null;
  status: JobState;
  payment_method: 'cod' | 'online';
  receiver_name: string;
  receiver_phone: string;
  notes: string | null;
  pickup_zone_id: string;
  dropoff_zone_id: string;
  pickup_address: string;
  dropoff_address: string;
  scheduled_at: string;
  distance_km: number;
  vehicle_code: string;
  items: string;
  line_items: string;
  price_subtotal: number;
  price_total: number;
  commission: number;
  driver_payout: number;
  return_leg: string;
  parent_job_id: string | null;
  is_return_leg: number;
  pod_otp: string;
  pod_otp_verified_at: string | null;
  tracking_token: string | null;
  receipt_token: string | null;
  biddable: number;
  created_at: string;
  updated_at: string;
  assigned_at: string | null;
  at_pickup_at: string | null;
  picked_up_at: string | null;
  delivered_at: string | null;
  completed_at: string | null;
  cancelled_at: string | null;
  cancel_reason: string | null;
  on_time: number | null;
  dispute_flagged: number;
  dispute_reason: string | null;
  dispute_photos: string | null;
  dispute_raised_by: string | null;
  dispute_raised_at: string | null;
  dispute_outcome: string | null;
  dispute_note: string | null;
  resolved_at: string | null;
  resolved_by: string | null;
  dispute_decision_key: string | null;
}

export interface Viewer {
  id: string;
  role: 'shipper' | 'driver' | 'ops' | 'admin';
}

export function loadJob(db: DB, id: string): JobRow | undefined {
  return db.prepare('SELECT * FROM jobs WHERE id = ?').get(id) as JobRow | undefined;
}

export function recordEvent(
  db: DB,
  e: {
    jobId: string;
    type: string;
    actorId?: string | null;
    actorRole?: ActorRole | null;
    from?: JobState | null;
    to?: JobState | null;
    payload?: Record<string, unknown>;
    at?: string;
  },
): void {
  db.prepare(
    `INSERT INTO job_events (id, job_id, type, actor_id, actor_role, from_state, to_state, payload, at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  ).run(
    newId('evt'),
    e.jobId,
    e.type,
    e.actorId ?? null,
    e.actorRole ?? null,
    e.from ?? null,
    e.to ?? null,
    JSON.stringify(e.payload ?? {}),
    e.at ?? nowIso(),
  );
}

const STATE_TIMESTAMP: Partial<Record<JobState, string>> = {
  assigned: 'assigned_at',
  // The arrival at the door is what a cancellation fee keys on before loading: the
  // driver has made the trip but the goods never moved.
  at_pickup: 'at_pickup_at',
  loaded: 'picked_up_at',
  delivered: 'delivered_at',
  completed: 'completed_at',
  cancelled: 'cancelled_at',
};

/**
 * The only writer of jobs.status. Asserts the edge, stamps the state timestamp and
 * records the audit event, all in one transaction.
 */
export function applyTransition(
  db: DB,
  job: JobRow,
  to: JobState,
  actor: ActorRole,
  opts: { actorId?: string | null; type?: string; payload?: Record<string, unknown>; at?: string } = {},
): JobRow {
  assertTransition(job.status, to, actor);
  const at = opts.at ?? nowIso();
  const stampColumn = STATE_TIMESTAMP[to];
  const sets = ['status = ?', 'updated_at = ?'];
  const values: unknown[] = [to, at];
  if (stampColumn) {
    sets.push(`${stampColumn} = ?`);
    values.push(at);
  }
  values.push(job.id);
  db.prepare(`UPDATE jobs SET ${sets.join(', ')} WHERE id = ?`).run(...values);
  recordEvent(db, {
    jobId: job.id,
    type: opts.type ?? `status:${to}`,
    actorId: opts.actorId ?? null,
    actorRole: actor,
    from: job.status,
    to,
    payload: opts.payload,
    at,
  });
  return loadJob(db, job.id)!;
}

export interface RatingJson {
  stars: number;
  tags: string[];
  comment: string | null;
  createdAt: string;
}

export interface ProofJson {
  id: string;
  photos: string[];
  signatureUrl: string;
  lat: number;
  lng: number;
  distanceM: number;
  otpVerified: boolean;
  createdAt: string;
  acceptedAt: string | null;
}

export function driverSummary(db: DB, driverId: string | null) {
  if (!driverId) return null;
  const row = db
    .prepare(
      `SELECT u.id, u.name, u.phone, d.vehicle_code, d.plate, d.kyc_status, d.rating_sum, d.rating_count,
              d.fleet_id, f.name AS fleet_name
       FROM users u LEFT JOIN drivers d ON d.user_id = u.id LEFT JOIN fleets f ON f.id = d.fleet_id
       WHERE u.id = ?`,
    )
    .get(driverId) as
    | {
        id: string;
        name: string;
        phone: string;
        vehicle_code: string | null;
        plate: string | null;
        kyc_status: string | null;
        rating_sum: number | null;
        rating_count: number | null;
        fleet_id: string | null;
        fleet_name: string | null;
      }
    | undefined;
  if (!row) return null;
  return {
    id: row.id,
    name: row.name,
    phone: row.phone,
    vehicleCode: row.vehicle_code,
    plate: row.plate,
    kycStatus: row.kyc_status,
    rating: row.rating_count ? Math.round((row.rating_sum! / row.rating_count) * 10) / 10 : null,
    ratingCount: row.rating_count ?? 0,
    fleetId: row.fleet_id,
    fleetName: row.fleet_name,
  };
}

function zoneJson(id: string) {
  const z = findZone(id);
  return z
    ? { zoneId: z.id, zoneName: z.name, zoneNameAr: z.nameAr, city: z.city, lat: z.lat, lng: z.lng }
    : { zoneId: id, zoneName: id, zoneNameAr: id, city: 'Unknown', lat: 0, lng: 0 };
}

/**
 * The job as the API returns it. Addresses are hidden from a driver until the job is
 * assigned to them (SPEC §5), and the receiver OTP is shown to the shipper and ops
 * only — the driver gets it from the receiver.
 */
export function serializeJob(
  db: DB,
  job: JobRow,
  viewer: Viewer,
  opts: { events?: boolean; otp?: boolean } = {},
) {
  const isOwnerShipper = viewer.role === 'shipper' && job.shipper_id === viewer.id;
  const isAssignedDriver = viewer.role === 'driver' && job.driver_id === viewer.id;
  const isOps = viewer.role === 'ops' || viewer.role === 'admin';
  // Everything that describes the goods' door: the two addresses, who is receiving them and
  // what the shipper wrote for the driver. A driver browsing an unassigned offer in their
  // class is not that driver yet, so none of it is theirs to see (SPEC §5).
  const canSeeAddress = isOwnerShipper || isAssignedDriver || isOps;
  // The delivery code is the proof that the goods reached the right hands. It used to
  // reach the shipper the moment the job was booked, hours before a driver existed, so a
  // code read out at booking time proved nothing. The shipper sees it once the van is at
  // the door; support can always read it out, which is the fallback when the receiver has
  // no phone to hand.
  // The code is readable from the moment the van is on its way to the door: the receiver
  // has to have it in hand when the driver arrives, and a delivery that waits for the
  // arrival ping to reach a phone with no signal is a delivery that cannot finish.
  const otpDue = !job.pod_otp_verified_at && ['in_transit', 'at_dropoff'].includes(job.status);
  const canSeeOtp = (isOwnerShipper || isOps) && opts.otp !== false && otpDue;

  const pickup = zoneJson(job.pickup_zone_id);
  const dropoff = zoneJson(job.dropoff_zone_id);
  const rating = db.prepare('SELECT * FROM ratings WHERE job_id = ?').get(job.id) as
    | { id: string; stars: number; tags: string; comment: string | null; created_at: string }
    | undefined;
  const condition = db.prepare('SELECT * FROM job_conditions WHERE job_id = ?').get(job.id) as
    | {
        photos: string;
        lat: number;
        lng: number;
        distance_m: number;
        captured_at: string;
      }
    | undefined;
  const adjustments = db
    .prepare('SELECT * FROM job_adjustments WHERE job_id = ? ORDER BY created_at ASC')
    .all(job.id) as {
    id: string;
    kind: string;
    amount: number;
    note: string;
    status: string;
    created_at: string;
    decided_at: string | null;
  }[];
  // What the driver is paid on top of the job's own payout: approved adjustments only,
  // each of them settled from its own ledger row.
  const approvedAdjustments = adjustments
    .filter((a) => a.status === 'approved')
    .reduce((sum, a) => sum + a.amount, 0);
  const waiverEvent = db
    .prepare(
      "SELECT payload FROM job_events WHERE job_id = ? AND type = 'pod_photos_waived' ORDER BY at DESC LIMIT 1",
    )
    .get(job.id) as { payload: string } | undefined;
  const photosWaivedReason: string | null = waiverEvent
    ? ((JSON.parse(waiverEvent.payload) as { reason?: string }).reason ?? 'capture_failed')
    : null;
  const settlementEvent = job.dispute_flagged
    ? (db
        .prepare(
          "SELECT payload FROM job_events WHERE job_id = ? AND type = 'dispute_settlement' ORDER BY at DESC LIMIT 1",
        )
        .get(job.id) as { payload: string } | undefined)
    : undefined;
  const disputeSettlement = settlementEvent
    ? (JSON.parse(settlementEvent.payload) as {
        amount: number;
        paidTo: 'shipper' | 'driver';
        status: string;
      })
    : null;
  const proof = db.prepare('SELECT * FROM proofs WHERE job_id = ?').get(job.id) as
    | {
        id: string;
        photos: string;
        signature_path: string;
        lat: number;
        lng: number;
        distance_m: number;
        otp_verified: number;
        created_at: string;
        accepted_at: string | null;
      }
    | undefined;

  const actor: ActorRole =
    viewer.role === 'driver' && isAssignedDriver ? 'driver' : (viewer.role as ActorRole);

  const actions = {
    canAccept:
      viewer.role === 'driver' && job.status === 'requested' && job.driver_id === null,
    canAdvance: viewer.role === 'driver' && isAssignedDriver
      ? nextStates(job.status, 'driver').filter((s) =>
          ['en_route_pickup', 'at_pickup', 'loaded', 'in_transit', 'at_dropoff'].includes(s),
        )
      : [],
    canCancel:
      (isOwnerShipper || isOps) &&
      nextStates(job.status, isOwnerShipper ? 'shipper' : 'ops').includes('cancelled'),
    canRate: isOwnerShipper && job.status === 'completed' && !rating,
    canSubmitProof: viewer.role === 'driver' && isAssignedDriver && job.status === 'at_dropoff',
    // The condition photos are a pickup task, not a delivery one.
    canCaptureCondition:
      viewer.role === 'driver' &&
      isAssignedDriver &&
      // At the dropoff only as the recovery path, for a job that arrived without a baseline.
      (['at_pickup', 'loaded', 'in_transit'].includes(job.status) ||
        (job.status === 'at_dropoff' && !condition)),
  };

  /**
   * The driver's call button has to reach the customer as well as the receiver: the customer
   * has the goods and the key, the receiver has the delivery code. So the shipper's phone
   * rides along with an active job to the driver it was assigned to, and only there - it is
   * gone once the move is delivered, and it never reaches the public tracking link.
   */
  const CALLABLE = new Set(['assigned', 'en_route_pickup', 'at_pickup', 'loaded', 'in_transit', 'at_dropoff']);
  // A cancellation after pickup leaves the driver holding goods that have to go
  // back to the sender, so the sender's phone stays reachable for exactly that
  // case. It is the same exception the driver's screen makes: the delivery is
  // over, but the return is not, and a driver with someone's sofa needs a number.
  // The test is the recorded return, not the driver's share: a free cancellation
  // carries no amount and still needs the number until the goods are back.
  const cancellation = cancellationJson(db, job);
  const returning = cancellation !== null && cancellation.returnRequired && cancellation.return === null;
  const shipperContact =
    viewer.role === 'driver' && isAssignedDriver && (CALLABLE.has(job.status) || returning)
      ? (db.prepare('SELECT name, phone FROM users WHERE id = ?').get(job.shipper_id) as
          | { name: string; phone: string }
          | undefined)
      : undefined;

  // What the driver confirmed at the door (decision 2) and the customer's appeal, if
  // any (decision 3). Both are read here so every edge shows the same fact: a job that
  // says it is completed while the cash is unrecorded would be the app disagreeing
  // with its own backend.
  const cash = db
    .prepare('SELECT * FROM cash_collections WHERE job_id = ?')
    .get(job.id) as
    | {
        amount: number;
        status: string;
        collected_amount: number | null;
        note: string | null;
        confirmed_at: string;
      }
    | undefined;
  const appeal = db
    .prepare('SELECT * FROM dispute_appeals WHERE job_id = ? ORDER BY created_at DESC LIMIT 1')
    .get(job.id) as
    | {
        id: string;
        status: string;
        reason: string;
        evidence: string | null;
        created_at: string;
        decided_at: string | null;
        decided_by: string | null;
        decision_note: string | null;
        original_decision_by: string | null;
      }
    | undefined;

  const loading = job.quote_id && (isAssignedDriver || (viewer.role === 'driver' && job.status === 'requested'))
    ? db.prepare('SELECT needs_loading_help, stairs_floors FROM quotes WHERE id=?').get(job.quote_id) as
      { needs_loading_help: number; stairs_floors: number } | undefined
    : undefined;
  return {
    ...(loading ? { needsLoadingHelp: Boolean(loading.needs_loading_help), stairsFloors: loading.stairs_floors } : {}),
    id: job.id,
    // What a person says out loud: MVZ-2481, not job_01J8XK. Minted on first read, so a
    // job created before references existed gets one the first time anyone looks at it.
    reference: ensureReference(db, 'job', job.id),
    // The company behind a business move, for the driver's card and for ops. Null on a
    // personal one, which is every job booked before this existed. It carries the
    // branch, the company's own order number and what the driver may read; never the
    // company's internal notes or its prices (section 20).
    business: jobBusinessBlock(db, job.id),
    status: job.status,
    quoteId: job.quote_id,
    shipperId: job.shipper_id,
    shipper: shipperContact ? { name: shipperContact.name, phone: shipperContact.phone } : null,
    driverId: job.driver_id,
    driver: driverSummary(db, job.driver_id),
    paymentMethod: job.payment_method,
    receiver: canSeeAddress
      ? { name: job.receiver_name, phone: job.receiver_phone }
      : { name: null, phone: null },
    notes: canSeeAddress ? job.notes : null,
    pickup: { ...pickup, address: canSeeAddress ? job.pickup_address : null },
    dropoff: { ...dropoff, address: canSeeAddress ? job.dropoff_address : null },
    scheduledAt: job.scheduled_at,
    distanceKm: job.distance_km,
    vehicle: { code: job.vehicle_code },
    items: JSON.parse(job.items),
    pricing: {
      lineItems: JSON.parse(job.line_items),
      subtotal: job.price_subtotal,
      total: job.price_total,
      commission: job.commission,
      driverPayout: job.driver_payout,
      // Approved post-trip charges: the charge grew by this and so did the driver's money,
      // but not through driverPayout.
      adjustments: approvedAdjustments,
    },
    returnLeg: JSON.parse(job.return_leg),
    // What the cancellation costs, who owes it and whether the goods go back. Null on a
    // move that was not cancelled. This is the field the edges read instead of an amount.
    cancellation,
    // A complaint is the dispute on this move, and it has its own reference: the same
    // move can be MVZ-2481 and CMP-1024, and support reads one or the other depending
    // on what the customer called about.
    complaintReference: job.dispute_flagged ? ensureReference(db, 'complaint', job.id) : null,
    // The cash the driver says they took. Null on a prepaid job and on a cash job whose
    // collection nobody has confirmed yet.
    cash: cash
      ? {
          status: cash.status,
          amount: cash.amount,
          collectedAmount: cash.collected_amount,
          note: cash.note,
          confirmedAt: cash.confirmed_at,
          outstanding:
            cash.status === 'partial'
              ? Math.max(0, cash.amount - (cash.collected_amount ?? 0))
              : cash.status === 'collected'
                ? 0
                : cash.amount,
        }
      : null,
    appeal: appeal
      ? {
          id: appeal.id,
          reference: ensureReference(db, 'appeal', appeal.id),
          status: appeal.status,
          reason: appeal.reason,
          evidence: appeal.evidence ? (JSON.parse(appeal.evidence) as string[]) : [],
          createdAt: appeal.created_at,
          decidedAt: appeal.decided_at,
          decidedBy: appeal.decided_by,
          decisionNote: appeal.decision_note,
          reviewedByOriginalOperator:
            appeal.decided_by !== null && appeal.decided_by === appeal.original_decision_by,
        }
      : null,
    parentJobId: job.parent_job_id,
    isReturnLeg: Boolean(job.is_return_leg),
    returnLegJobId:
      (
        db
          .prepare('SELECT id FROM jobs WHERE parent_job_id = ? ORDER BY created_at ASC LIMIT 1')
          .get(job.id) as { id: string } | undefined
      )?.id ?? null,
    biddable: Boolean(job.biddable),
    condition: condition
      ? {
          photos: JSON.parse(condition.photos),
          lat: condition.lat,
          lng: condition.lng,
          distanceM: condition.distance_m,
          capturedAt: condition.captured_at,
        }
      : null,
    podOtp: canSeeOtp ? job.pod_otp : undefined,
    // The public link's credential. The shipper shares it with the receiver; ops can read
    // it out. It never reaches a driver, and it is not the job id.
    trackingToken: isOwnerShipper || isOps ? job.tracking_token : undefined,
    // The receipt's own credential: the shipper's document, never the link the receiver
    // holds. Same audience as the tracking token, different token.
    receiptToken: isOwnerShipper || isOps ? job.receipt_token : undefined,
    podOtpVerified: Boolean(job.pod_otp_verified_at),
    ...(isOps ? { podOtpVerifiedAt: job.pod_otp_verified_at ?? null } : {}),
    createdAt: job.created_at,
    updatedAt: job.updated_at,
    assignedAt: job.assigned_at,
    atPickupAt: job.at_pickup_at,
    pickedUpAt: job.picked_up_at,
    // The customer's own confirmation that the goods arrived, recorded as an event
    // because it is a fact about the delivery, not a state the move passes through.
    // The driver's POD closes the move; this says the person who owns the goods
    // accepted them. Null on every move nobody has confirmed yet.
    shipperConfirmedAt:
      (
        db
          .prepare(
            "SELECT at FROM job_events WHERE job_id = ? AND type = 'shipper_confirmed' ORDER BY at ASC LIMIT 1",
          )
          .get(job.id) as { at: string } | undefined
      )?.at ?? null,
    deliveredAt: job.delivered_at,
    completedAt: job.completed_at,
    cancelledAt: job.cancelled_at,
    cancelReason: job.cancel_reason,
    onTime: job.on_time === null ? null : Boolean(job.on_time),
    dispute: job.dispute_flagged
      ? {
          flagged: true,
          reason: job.dispute_reason,
          // The category the customer picked when they reported it, from the event
          // that raised the complaint. Null on complaints raised before the app
          // asked, and on any that came in without one.
          category: (() => {
            const row = db
              .prepare(
                "SELECT payload FROM job_events WHERE job_id = ? AND type = 'dispute_raised' ORDER BY at DESC LIMIT 1",
              )
              .get(job.id) as { payload: string } | undefined;
            if (!row) return null;
            try {
              const parsed = JSON.parse(row.payload) as { category?: unknown };
              return typeof parsed.category === 'string' && parsed.category.length
                ? parsed.category
                : null;
            } catch {
              return null;
            }
          })(),
          photos: job.dispute_photos ? (JSON.parse(job.dispute_photos) as string[]) : [],
          raisedBy: job.dispute_raised_by,
          raisedAt: job.dispute_raised_at,
          outcome: job.dispute_outcome,
          note: job.dispute_note,
          resolvedAt: job.resolved_at,
          resolvedBy: job.resolved_by,
          // What the decision moves and to whom, tracked until someone pays it. Null
          // when the decision moved no money.
          settlement: disputeSettlement,
        }
      : null,
    adjustments: adjustments.map((a) => ({
      id: a.id,
      kind: a.kind,
      amount: a.amount,
      note: a.note,
      status: a.status,
      createdAt: a.created_at,
      decidedAt: a.decided_at,
    })),
    rating: rating
      ? {
          stars: rating.stars,
          tags: JSON.parse(rating.tags),
          comment: rating.comment,
          createdAt: rating.created_at,
        }
      : null,
    proof: proof
      ? {
          id: proof.id,
          // Signed URLs: an image tag cannot send a bearer token, and these are the
          // photos a customer has to be able to look at.
          photos: (JSON.parse(proof.photos) as string[]).map((p) =>
            p.startsWith('/uploads/') ? signedFilePath(p.slice('/uploads/'.length)) : p,
          ),
          signatureUrl: proof.signature_path,
          lat: proof.lat,
          lng: proof.lng,
          distanceM: proof.distance_m,
          otpVerified: Boolean(proof.otp_verified),
          // A delivery closed without photos says so, with the reason the app
          // observed. The customer must never assume evidence exists and find
          // nothing when they look for it.
          photosWaived: photosWaivedReason !== null,
          photosWaivedReason: photosWaivedReason ?? undefined,
          createdAt: proof.created_at,
          acceptedAt: proof.accepted_at,
        }
      : null,
    actions,
    events: opts.events
      ? (
          db
            .prepare('SELECT * FROM job_events WHERE job_id = ? ORDER BY at ASC, rowid ASC')
            .all(job.id) as {
            id: string;
            type: string;
            actor_id: string | null;
            actor_role: string | null;
            from_state: string | null;
            to_state: string | null;
            payload: string;
            at: string;
          }[]
        ).map((e) => ({
          id: e.id,
          type: e.type,
          actorId: e.actor_id,
          actorRole: e.actor_role,
          from: e.from_state,
          to: e.to_state,
          payload: JSON.parse(e.payload),
          at: e.at,
        }))
      : undefined,
  };
}

export type Ineligibility = 'no_profile' | 'kyc_required' | 'vehicle_mismatch' | 'commission_cap_reached';

export interface IneligibilityDetail {
  code: Ineligibility;
  kycStatus?: string;
  driverVehicle?: string | null;
  owed?: number;
  cap?: number;
}

/**
 * Why this driver cannot take this job class, or null when they can. One function, because
 * the same three rules have to hold wherever a job is handed out: a driver accepting an
 * offer, and ops dispatching by hand. Manual dispatch used to check two of the three.
 */
export function driverIneligibility(
  db: DB,
  driverId: string,
  vehicleCode: string,
): IneligibilityDetail | null {
  const d = db
    .prepare('SELECT kyc_status, vehicle_code FROM drivers WHERE user_id = ?')
    .get(driverId) as { kyc_status: string; vehicle_code: string | null } | undefined;
  if (!d) return { code: 'no_profile' };
  if (d.kyc_status !== 'approved') return { code: 'kyc_required', kycStatus: d.kyc_status };
  if (d.vehicle_code !== vehicleCode) {
    return { code: 'vehicle_mismatch', driverVehicle: d.vehicle_code };
  }
  const wallet = walletFor(db, driverId);
  if (wallet.commissionOwed > wallet.commissionCap) {
    return { code: 'commission_cap_reached', owed: wallet.commissionOwed, cap: wallet.commissionCap };
  }
  return null;
}

/** Eligibility to be offered a job: approved KYC, matching class, no commission cap breach. */
export function isEligibleDriver(db: DB, driverId: string, vehicleCode: string): boolean {
  return driverIneligibility(db, driverId, vehicleCode) === null;
}
