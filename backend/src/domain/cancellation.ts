/**
 * What a cancellation costs, who owes it, and whether the goods have to go back.
 *
 * The audit's page 8 finding: the whole edge of the product read the cancellation
 * out of `jobs.driver_payout`, which exists from the moment the job is booked. So a
 * move cancelled before pickup - free, nothing to return - showed up in the ops
 * returns board, and a move cancelled after pickup showed the driver's share as if
 * it had already been collected. This module is the one place that answers:
 *
 *   charge          what the shipper is charged for cancelling (0 before pickup)
 *   compensation    the driver's share of that charge, and whether he has it yet
 *   platformFee     MOVZI's share of that charge
 *   returnRequired  the goods are on the van: they go back (recorded pickup only)
 *   return          who brought them back, when, and the evidence
 *
 * The server returns all of it on the job (`cancellation`), and every edge - the
 * ops board, the driver's screen, the shipper's card - reads those fields instead
 * of guessing from an amount.
 *
 * The fee policy itself is provisional: after a recorded pickup the shipper pays
 * the move's total, the driver keeps his full share of it and MOVZI takes the same
 * commission it would have taken on a completed move. Nothing is charged before a
 * pickup, because nothing has been driven.
 */
import type { DB } from '../db/index.js';
import { conflict, notFound } from '../lib/errors.js';
import { nowIso } from '../lib/time.js';
import { recordEvent, type JobRow } from './jobs.js';

export type CompensationStatus = 'not_due' | 'owed' | 'collected';

export interface CancellationRow {
  job_id: string;
  pickup_recorded_at: string | null;
  charge: number;
  compensation: number;
  platform_fee: number;
  channel: 'wallet' | 'cash';
  compensation_status: CompensationStatus;
  collected_at: string | null;
  collected_by: string | null;
  collect_method: string | null;
  tier: CancellationTier;
  return_required: number;
  returned_at: string | null;
  returned_by: string | null;
  return_receiver: string | null;
  return_proof: string | null;
  return_note: string | null;
  created_at: string;
}

export type CancellationTier = 'free' | 'trip_fee' | 'after_loading';

export interface CancellationTerms {
  tier: CancellationTier;
  charge: number;
  compensation: number;
  platformFee: number;
  channel: 'wallet' | 'cash';
  compensationStatus: CompensationStatus;
  returnRequired: boolean;
  pickupRecordedAt: string | null;
}

/**
 * The trip fee before loading: exactly 10% of the move's total, whatever the move costs
 * (Hassan, 19 Dec 2026 - no floor and no cap). All of it goes to the driver: MOVZI takes
 * no commission on a move that never happened. The fee pays for the trip to the door,
 * not for the move.
 */
export const TRIP_FEE_RATE = 0.1;

import { applyTransition, loadJob } from './jobs.js';
import { isLegal } from './stateMachine.js';
import { writeCancellationLedger } from './ledger.js';

/**
 * Cancelling a move, in the one place both products do it.
 *
 * Lifted out of POST /jobs/:id/cancel when business shipments arrived: a company
 * manager cancels a move a dispatcher booked, and the terms - the free window, the
 * trip fee after pickup, the return of the goods, and the return leg that moves with
 * its parent - must not depend on which screen pressed the button. The caller has
 * already decided that this person may cancel; this function decides what it costs.
 */
// Preview and commit evaluate the same terms. Never silently bill a second move.
export function cancellationPreview(db: DB, job: JobRow) {
  const child = db.prepare("SELECT * FROM jobs WHERE parent_job_id=? AND status NOT IN ('completed','cancelled','expired','disputed') LIMIT 1").get(job.id) as JobRow | undefined;
  const terms = termsFor(job);
  for (const leg of child ? [job, child] : [job]) {
    if (db.prepare("SELECT 1 FROM cash_collections WHERE job_id=? AND (status='collected' OR collected_amount>0)").get(leg.id)) {
      throw conflict('Cash already received. Contact support before cancelling.');
    }
  }
  if (child && (termsFor(child).charge > 0 || child.delivered_at || child.picked_up_at)) {
    throw conflict('Review and cancel the return leg separately first.', 'return_leg_in_flight');
  }
  return { charge: terms.charge, returnRequired: terms.returnRequired, includesFreeReturn: Boolean(child),
    revision: JSON.stringify([job.id, job.status, terms.charge, child?.id, child?.status]) };
}

export function cancelJob(
  db: DB,
  job: JobRow,
  input: { actorId: string; actorRole: 'shipper' | 'ops' | 'admin'; reason: string; revision?: string },
): JobRow {
  const actor = input.actorRole;
  const preview = cancellationPreview(db, job);
  if (input.revision !== undefined && input.revision !== preview.revision) {
    throw conflict('Cancellation terms changed. Check the fee again.');
  }
  // A discounted return leg is one booking with its parent: cancelling the parent must
  // not leave the cheap second half live. The two move together or neither does.
  const child = db.prepare('SELECT * FROM jobs WHERE parent_job_id = ?').get(job.id) as
    | JobRow
    | undefined;
  const childLive = Boolean(
    child && !['completed', 'cancelled', 'expired', 'disputed'].includes(child.status),
  );
  if (child && childLive && !isLegal(child.status, 'cancelled', actor)) {
    throw conflict(
      `This job's return leg (${child.id}) is ${child.status} and only MOVZI ops can cancel it from there. ` +
        'Cancel the return leg first, or ask ops to cancel the pair.',
      'return_leg_in_flight',
    );
  }

  // Past pickup the driver has already driven, so the cancel carries his compensation.
  const cancelPair = db.transaction(() => {
    const done = applyTransition(db, job, 'cancelled', actor, {
      actorId: input.actorId,
      type: 'cancelled',
      payload: { reason: input.reason },
    });
    db.prepare('UPDATE jobs SET cancel_reason = ? WHERE id = ?').run(input.reason, job.id);
    const accountForCancellation = (move: JobRow) => {
      db.prepare("UPDATE job_adjustments SET status = 'declined', decided_by = ?, decided_at = ? WHERE job_id = ? AND status = 'pending'")
        .run(input.actorId, nowIso(), move.id);
      const terms = recordCancellation(db, move);
      if (terms.charge > 0 && move.driver_id) {
        writeCancellationLedger(
          db,
          {
            id: move.id,
            driver_id: move.driver_id,
            price_total: move.price_total,
            commission: move.commission,
            driver_payout: move.driver_payout,
            payment_method: move.payment_method,
            completed_at: null,
          },
          {
            charge: terms.charge,
            compensation: terms.compensation,
            platformFee: terms.platform_fee,
            channel: terms.channel,
            tier: terms.tier,
          },
        );
      }
    };
    accountForCancellation(done);
    if (child && childLive) {
      applyTransition(db, child, 'cancelled', actor, {
        actorId: input.actorId,
        type: 'cancelled_with_parent',
        payload: { reason: `Parent job ${job.id} was cancelled`, parentJobId: job.id },
      });
      db.prepare('UPDATE jobs SET cancel_reason = ? WHERE id = ?').run(
        `Parent job ${job.id} was cancelled`,
        child.id,
      );
      accountForCancellation(loadJob(db, child.id)!);
    }
    return done;
  });
  return cancelPair();
}

export function tripFeeFor(priceTotal: number): number {
  return Math.round(priceTotal * TRIP_FEE_RATE);
}

export function loadCancellation(db: DB, jobId: string): CancellationRow | undefined {
  return db.prepare('SELECT * FROM job_cancellations WHERE job_id = ?').get(jobId) as
    | CancellationRow
    | undefined;
}

/**
 * The terms of cancelling this job right now. Pure: it reads the job, decides, and
 * writes nothing. A pickup that was recorded is the only thing that makes a charge
 * and a return: `picked_up_at` is stamped by the state machine when the van is
 * loaded, so it cannot be inferred from a price or a status list.
 */
export function termsFor(job: JobRow): CancellationTerms {
  const pickupRecordedAt = job.picked_up_at ?? null;
  const atPickup = job.at_pickup_at ?? null;
  const channel: 'wallet' | 'cash' = job.payment_method === 'online' ? 'wallet' : 'cash';
  // The wallet is MOVZI's money: an online shipper paid at booking, so a charge is the
  // driver's the moment it is made. Cash is not collected until a payment event says so.
  const collected = channel === 'wallet' ? 'collected' : 'owed';

  // After loading: the goods are on the van and have to go back. The shipper pays the
  // move's total, the driver keeps his share and MOVZI takes its commission.
  if (pickupRecordedAt) {
    return {
      tier: 'after_loading',
      charge: job.price_total,
      compensation: job.driver_payout,
      platformFee: job.commission,
      channel,
      compensationStatus: collected,
      returnRequired: true,
      pickupRecordedAt,
    };
  }

  // The driver made the trip to the door and nothing was loaded: a trip fee, all of it
  // to him. Nothing moves, so there is no return.
  if (atPickup) {
    const fee = tripFeeFor(job.price_total);
    return {
      tier: 'trip_fee',
      charge: fee,
      compensation: fee,
      platformFee: 0,
      channel,
      compensationStatus: collected,
      returnRequired: false,
      pickupRecordedAt: null,
    };
  }

  // Nothing has been driven to the door yet: free, and nothing to return. This covers
  // both "no driver assigned" and a driver who is still on his way, which Hassan's
  // three tiers do not name separately; the fee starts when the arrival is recorded.
  return {
    tier: 'free',
    charge: 0,
    compensation: 0,
    platformFee: 0,
    channel,
    compensationStatus: 'not_due',
    returnRequired: false,
    pickupRecordedAt: null,
  };
}

/** One row per cancelled job, written in the same transaction as the cancellation. */
export function recordCancellation(db: DB, job: JobRow, at = nowIso()): CancellationRow {
  const terms = termsFor(job);
  db.prepare(
    `INSERT INTO job_cancellations
       (job_id, pickup_recorded_at, charge, compensation, platform_fee, channel, tier,
        compensation_status, collected_at, collected_by, collect_method,
        return_required, returned_at, returned_by, return_receiver, return_proof, return_note, created_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, NULL, ?, NULL, NULL, NULL, NULL, NULL, ?)
     ON CONFLICT(job_id) DO NOTHING`,
  ).run(
    job.id,
    terms.pickupRecordedAt,
    terms.charge,
    terms.compensation,
    terms.platformFee,
    terms.channel,
    terms.tier,
    terms.compensationStatus,
    // The wallet credit happens with the cancellation, so its own payment event is
    // the online payment that already happened at booking.
    terms.compensationStatus === 'collected' ? at : null,
    terms.returnRequired ? 1 : 0,
    at,
  );
  return loadCancellation(db, job.id)!;
}

/**
 * The cancellation as the API returns it. Every job carries the field, cancelled or
 * not: `null` means "this move has not been cancelled", and a cancelled move always
 * has numbers, including the explicit zeros of a free cancellation before pickup.
 */
function feeStatus(channel: 'wallet' | 'cash', status: CompensationStatus): 'not_due' | 'owed' | 'settled' {
  if (status === 'not_due') return 'not_due';
  if (channel === 'wallet') return 'settled';
  // Cash: the platform's share becomes a debt only once the driver holds the money.
  return status === 'collected' ? 'owed' : 'not_due';
}

export function cancellationJson(db: DB, job: JobRow) {
  if (job.status !== 'cancelled') return null;
  const row = loadCancellation(db, job.id);
  if (row) {
    return {
      tier: row.tier,
      charge: row.charge,
      compensation: {
        amount: row.compensation,
        to: 'driver' as const,
        status: row.compensation_status,
        collectedAt: row.collected_at,
        method: row.collect_method,
      },
      platformFee: { amount: row.platform_fee, status: feeStatus(row.channel, row.compensation_status) },
      returnRequired: Boolean(row.return_required),
      return: row.returned_at
        ? {
            recordedAt: row.returned_at,
            recordedBy: row.returned_by,
            receiver: row.return_receiver,
            proof: row.return_proof,
            note: row.return_note,
          }
        : null,
      pickupRecordedAt: row.pickup_recorded_at,
      // Rows written before this table existed are read the old way, once, and the
      // number says so: ops can see a legacy return without a bulk rewrite of
      // history that may not have been a fee at all.
      legacy: false,
    };
  }
  const legacyTerms = termsFor(job);
  return {
    tier: legacyTerms.tier,
    charge: legacyTerms.charge,
    compensation: {
      amount: legacyTerms.compensation,
      to: 'driver' as const,
      status: legacyTerms.compensationStatus,
      collectedAt: null,
      method: null,
    },
    platformFee: {
      amount: legacyTerms.platformFee,
      status: feeStatus(legacyTerms.channel, legacyTerms.compensationStatus),
    },
    returnRequired: legacyTerms.returnRequired,
    return: null,
    pickupRecordedAt: legacyTerms.pickupRecordedAt,
    legacy: true,
  };
}

export interface ReturnInput {
  receiver?: string | null;
  note?: string | null;
  proof?: string | null;
}

/**
 * The goods are back with the sender. Only a cancelled move that was picked up has
 * anything to return; recording it twice is a conflict, not a second return, and the
 * row keeps who said so, when, who took delivery and the evidence.
 */
export function recordReturn(
  db: DB,
  job: JobRow,
  input: ReturnInput,
  actor: { id: string; role: 'driver' | 'ops' | 'admin' },
): CancellationRow {
  const row = loadCancellation(db, job.id);
  if (job.status !== 'cancelled') {
    throw conflict(`Only a cancelled move can be returned; this one is ${job.status}`, 'return_not_allowed');
  }
  if (!row) throw notFound('This cancellation has no return to record');
  if (!row.return_required) {
    throw conflict(
      'This move was cancelled before it was picked up, so there is nothing to bring back',
      'return_not_required',
    );
  }
  if (row.returned_at) {
    throw conflict('This return has already been recorded', 'return_already_recorded');
  }
  const at = nowIso();
  db.prepare(
    `UPDATE job_cancellations
        SET returned_at = ?, returned_by = ?, return_receiver = ?, return_proof = ?, return_note = ?
      WHERE job_id = ? AND returned_at IS NULL`,
  ).run(at, actor.id, input.receiver?.trim() || null, input.proof ?? null, input.note?.trim() || null, job.id);
  recordEvent(db, {
    jobId: job.id,
    type: 'returned',
    actorId: actor.id,
    actorRole: actor.role,
    payload: {
      receiver: input.receiver?.trim() || null,
      proof: input.proof ?? null,
      note: input.note?.trim() || null,
    },
    at,
  });
  return loadCancellation(db, job.id)!;
}

/**
 * The shipper handed the driver the cash compensation. This is a payment event, and
 * it is the only thing that settles a cash cancellation fee: until it happens the
 * fee is owed, not collected, and the platform's share of it is not owed either.
 */
export function collectCompensation(
  db: DB,
  job: JobRow,
  input: { method?: string | null },
  actor: { id: string; role: 'driver' | 'ops' | 'admin' },
): CancellationRow {
  const row = loadCancellation(db, job.id);
  if (!row) throw notFound('This move has no cancellation charge');
  if (row.channel !== 'cash') {
    throw conflict('This cancellation was paid through the wallet, so it is already settled', 'already_collected');
  }
  if (row.compensation_status === 'not_due') {
    throw conflict('Nothing was charged for this cancellation', 'nothing_to_collect');
  }
  if (row.compensation_status === 'collected') {
    throw conflict('This compensation has already been recorded as collected', 'already_collected');
  }
  const at = nowIso();
  const method = input.method?.trim() || 'cash';
  db.transaction(() => {
    db.prepare(
      `UPDATE ledger_entries SET status = 'settled', settled_at = ?
        WHERE job_id = ? AND kind = 'cancellation_fee' AND status = 'pending'`,
    ).run(at, job.id);
    db.prepare(
      `UPDATE job_cancellations
          SET compensation_status = 'collected', collected_at = ?, collected_by = ?, collect_method = ?
        WHERE job_id = ?`,
    ).run(at, actor.id, method, job.id);
    recordEvent(db, {
      jobId: job.id,
      type: 'cancellation_collected',
      actorId: actor.id,
      actorRole: actor.role,
      payload: { amount: row.compensation, method, fee: row.platform_fee },
      at,
    });
  })();
  return loadCancellation(db, job.id)!;
}
