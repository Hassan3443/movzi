import type { DB } from '../db/index.js';
import { ApiError, badRequest, conflict, forbidden } from '../lib/errors.js';
import { nowIso } from '../lib/time.js';
import { newId } from '../lib/ids.js';
import type { JobRow } from './jobs.js';

/**
 * Cash collection at the door (decision 2).
 *
 * Delivering the goods and taking the money are two facts, and the app used to record
 * only the first. This table records the second, on its own, so a completed cash job
 * says what the driver actually collected instead of assuming the price was paid.
 *
 * Nothing here writes a ledger row. The cash commission the driver owes the platform
 * is already written by writeJobLedger when the job completes; a second write from
 * this flow would deduct the commission twice and put cash in the wallet, where it
 * does not belong.
 */

export const CASH_STATUSES = ['collected', 'partial', 'refused', 'wrong_amount'] as const;
export type CashStatus = (typeof CASH_STATUSES)[number];

export interface CashRow {
  job_id: string;
  driver_id: string;
  amount: number;
  status: CashStatus;
  collected_amount: number | null;
  note: string | null;
  idempotency_key: string | null;
  confirmed_at: string;
  created_at: string;
}

export function cashFor(db: DB, jobId: string): CashRow | null {
  return (
    (db.prepare('SELECT * FROM cash_collections WHERE job_id = ?').get(jobId) as
      | CashRow
      | undefined) ?? null
  );
}

export function cashJson(row: CashRow | null) {
  if (!row) return null;
  return {
    status: row.status,
    amount: row.amount,
    collectedAmount: row.collected_amount,
    note: row.note,
    confirmedAt: row.confirmed_at,
    // What is still owed after a part payment. Zero on a full collection.
    outstanding:
      row.status === 'partial'
        ? Math.max(0, row.amount - (row.collected_amount ?? 0))
        : row.status === 'collected'
          ? 0
          : row.amount,
  };
}

/**
 * What a job at the door has to show before it can be completed: a collection the
 * driver confirmed, or an exception they reported. Either is a recorded fact; neither
 * can be inferred from the delivery.
 */
export function cashGate(db: DB, job: JobRow): { ok: boolean; reason?: string; cash: CashRow | null } {
  if (job.payment_method !== 'cod') return { ok: true, cash: null };
  const cash = cashFor(db, job.id);
  if (!cash) {
    return {
      ok: false,
      reason:
        'This is a cash job and the driver has not recorded what was collected. Confirm the collection or report an exception first.',
      cash: null,
    };
  }
  return { ok: true, cash };
}

export function confirmCash(
  db: DB,
  opts: {
    job: JobRow;
    driverId: string;
    status: CashStatus;
    collectedAmount?: number | null;
    note?: string | null;
    key?: string | null;
    at?: string;
  },
): { cash: CashRow; replayed: boolean } {
  const { job, driverId, status } = opts;
  if (job.payment_method !== 'cod') {
    throw conflict(
      'This job is prepaid: there is no cash to collect at the door.',
      'cash_not_applicable',
    );
  }
  if (job.driver_id !== driverId) {
    throw forbidden('Only the driver on this job can record the collection');
  }
  // The amount is the job's, not the caller's: a driver typing a different figure into
  // a request body must not be able to make the platform expect less money.
  const amount = job.price_total;
  let collectedAmount: number | null = null;
  if (status === 'partial') {
    const value = opts.collectedAmount;
    if (typeof value !== 'number' || !Number.isInteger(value) || value <= 0 || value >= amount) {
      throw badRequest(
        `collectedAmount: a part payment is a whole amount between 1 and ${amount - 1} EGP`,
      );
    }
    collectedAmount = value;
  }
  const note = opts.note?.trim() || null;
  if ((status === 'refused' || status === 'wrong_amount') && !note) {
    throw new ApiError(400, 'note_required', 'note: say what happened at the door');
  }

  const existing = cashFor(db, job.id);
  if (existing) {
    // A retry of the same confirmation is not a second one: the driver's phone
    // replays its queue after a lost reply, and the amount does not change.
    if (opts.key && existing.idempotency_key === opts.key) return { cash: existing, replayed: true };
    throw conflict(
      'The collection for this job has already been recorded. A correction is an ops decision, not a second confirmation.',
      'cash_already_confirmed',
    );
  }

  const at = opts.at ?? nowIso();
  const row: CashRow = {
    job_id: job.id,
    driver_id: driverId,
    amount,
    status,
    collected_amount: collectedAmount,
    note,
    idempotency_key: opts.key ?? null,
    confirmed_at: at,
    created_at: at,
  };
  db.transaction(() => {
    db.prepare(
      `INSERT INTO cash_collections (job_id, driver_id, amount, status, collected_amount, note, idempotency_key, confirmed_at, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    ).run(
      row.job_id,
      row.driver_id,
      row.amount,
      row.status,
      row.collected_amount,
      row.note,
      row.idempotency_key,
      row.confirmed_at,
      row.created_at,
    );
    db.prepare(
      'INSERT INTO job_events (id, job_id, type, actor_id, actor_role, payload, at) VALUES (?, ?, ?, ?, ?, ?, ?)',
    ).run(
      newId('evt'),
      row.job_id,
      'cash_collection',
      driverId,
      'driver',
      JSON.stringify({ status: row.status, amount: row.amount, collectedAmount: row.collected_amount }),
      at,
    );
  })();
  return { cash: row, replayed: false };
}
