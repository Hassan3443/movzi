/**
 * Commission and payout ledger (SPEC §3 P1).
 *
 * Every row is a platform-side entry for one driver. The kinds:
 *   commission            platform's 15% on a digital job, settled at completion
 *   cash_commission_owed  platform's 15% on a cash job, pending until the driver remits it
 *   payout                the driver's 85%; `wallet` settles after the payout window,
 *                         `cash` is already in the driver's hand
 *   payout_settled        audit marker written when a pending wallet payout lands
 *   deduction             commission taken out of a wallet payout
 *   remittance            the driver paying owed commission back
 *   reversal              commission returned to the driver
 *   adjustment            an approved post-trip charge (passes through to the driver)
 *   cancellation_fee      compensation for a job cancelled after dispatch
 *
 * Per-job invariant (checked by verifySeed and by a test over the whole seed):
 *   sum(commission + cash_commission_owed + adjustment) - sum(payout)
 *     == job.price_total - job.driver_payout
 */
import type { DB } from '../db/index.js';
import { newId } from '../lib/ids.js';
import { config } from '../config.js';

export type LedgerKind =
  | 'commission'
  | 'cash_commission_owed'
  | 'payout'
  | 'payout_settled'
  | 'deduction'
  | 'remittance'
  | 'reversal'
  | 'adjustment'
  | 'cancellation_fee';

export interface JobMoney {
  id: string;
  driver_id: string;
  price_total: number;
  commission: number;
  driver_payout: number;
  payment_method: 'cod' | 'online';
  completed_at: string | null;
}

export interface LedgerRow {
  id: string;
  job_id: string | null;
  driver_id: string;
  kind: LedgerKind;
  amount: number;
  channel: 'wallet' | 'cash';
  status: 'pending' | 'settled';
  note: string;
  created_at: string;
  settled_at: string | null;
}

const insertRow = (db: DB) =>
  db.prepare(
    `INSERT INTO ledger_entries (id, job_id, driver_id, kind, amount, channel, status, note, created_at, settled_at)
     VALUES (@id, @job_id, @driver_id, @kind, @amount, @channel, @status, @note, @created_at, @settled_at)`,
  );

export function writeJobLedger(db: DB, job: JobMoney): LedgerRow[] {
  const at = job.completed_at ?? new Date().toISOString();
  const digital = job.payment_method === 'online';
  const channel: 'wallet' | 'cash' = digital ? 'wallet' : 'cash';

  const rows: LedgerRow[] = [
    digital
      ? {
          id: newId('led'),
          job_id: job.id,
          driver_id: job.driver_id,
          kind: 'commission',
          amount: job.commission,
          channel,
          status: 'settled',
          note: `Platform commission 15% of ${job.price_total} EGP`,
          created_at: at,
          settled_at: at,
        }
      : {
          id: newId('led'),
          job_id: job.id,
          driver_id: job.driver_id,
          kind: 'cash_commission_owed',
          amount: job.commission,
          channel,
          status: 'pending',
          note: `Cash job: 15% commission of ${job.price_total} EGP owed to MOVZI`,
          created_at: at,
          settled_at: null,
        },
    {
      id: newId('led'),
      job_id: job.id,
      driver_id: job.driver_id,
      kind: 'payout',
      amount: job.driver_payout,
      channel,
      status: digital ? 'pending' : 'settled',
      note: digital ? 'Driver payout 85% to wallet' : 'Driver payout 85%, collected in cash',
      created_at: at,
      settled_at: digital ? null : at,
    },
  ];

  const insert = insertRow(db);
  db.transaction((list: LedgerRow[]) => list.forEach((r) => insert.run(r)))(rows);
  return rows;
}

/** Fast payout: wallet earnings settle `payoutSettleMinutes` after completion. */
export function settleDuePayouts(db: DB, driverId: string, settleMinutes = config.payoutSettleMinutes): number {
  const cutoff = new Date(Date.now() - settleMinutes * 60_000).toISOString();
  const due = db
    .prepare(
      `SELECT id, job_id, amount FROM ledger_entries
       WHERE driver_id = ? AND kind = 'payout' AND status = 'pending' AND channel = 'wallet' AND created_at <= ?`,
    )
    .all(driverId, cutoff) as { id: string; job_id: string | null; amount: number }[];
  if (!due.length) return 0;
  const at = new Date().toISOString();
  const upd = db.prepare('UPDATE ledger_entries SET status = ?, settled_at = ? WHERE id = ?');
  const insert = insertRow(db);
  db.transaction((rows: typeof due) => {
    for (const r of rows) {
      upd.run('settled', at, r.id);
      insert.run({
        id: newId('led'),
        job_id: r.job_id,
        driver_id: driverId,
        kind: 'payout_settled',
        amount: 0,
        channel: 'wallet',
        status: 'settled',
        note: `Payout ${r.id} landed in the wallet`,
        created_at: at,
        settled_at: at,
      });
    }
  })(due);
  return due.reduce((s, r) => s + r.amount, 0);
}

export interface RemittanceResult {
  allocated: number;
  remainingOwed: number;
  settledRows: number;
}

/**
 * The driver pays back commission they owe. Allocated oldest debt first, so a driver
 * over the cap can always clear the balance and take jobs again.
 */
export function recordRemittance(
  db: DB,
  driverId: string,
  amount: number,
  note = 'Commission remittance',
): RemittanceResult {
  const debts = db
    .prepare(
      `SELECT id, amount FROM ledger_entries
       WHERE driver_id = ? AND status = 'pending'
         AND kind IN ('cash_commission_owed','commission','deduction')
       ORDER BY created_at ASC, id ASC`,
    )
    .all(driverId) as { id: string; amount: number }[];

  let left = amount;
  const settle = db.prepare('UPDATE ledger_entries SET status = ?, settled_at = ? WHERE id = ?');
  const at = new Date().toISOString();
  let settledRows = 0;

  db.transaction(() => {
    for (const debt of debts) {
      if (left <= 0) break;
      settle.run('settled', at, debt.id);
      left -= debt.amount;
      settledRows += 1;
    }
    if (amount > 0) {
      insertRow(db).run({
        id: newId('led'),
        job_id: null,
        driver_id: driverId,
        kind: 'remittance',
        amount,
        channel: 'wallet',
        status: 'settled',
        note,
        created_at: at,
        settled_at: at,
      });
    }
  })();

  return { allocated: amount, remainingOwed: commissionOwedFor(db, driverId), settledRows };
}

export function commissionOwedFor(db: DB, driverId: string): number {
  const row = db
    .prepare(
      `SELECT COALESCE(SUM(amount), 0) AS owed FROM ledger_entries
       WHERE driver_id = ? AND status = 'pending'
         AND kind IN ('cash_commission_owed','commission','deduction')`,
    )
    .get(driverId) as { owed: number };
  return row.owed;
}

export interface WalletEntry {
  id: string;
  jobId: string | null;
  kind: LedgerKind;
  amount: number;
  channel: 'wallet' | 'cash';
  status: 'pending' | 'settled';
  note: string;
  createdAt: string;
  settledAt: string | null;
}

export interface Wallet {
  balance: number;
  pendingPayout: number;
  commissionOwed: number;
  commissionCap: number;
  jobsCompleted: number;
  lifetimeEarnings: number;
  entries: WalletEntry[];
}

export function walletFor(db: DB, driverId: string): Wallet {
  settleDuePayouts(db, driverId);
  const rows = db
    .prepare(
      `SELECT id, job_id, kind, amount, channel, status, note, created_at, settled_at
       FROM ledger_entries WHERE driver_id = ? ORDER BY created_at DESC, id DESC`,
    )
    .all(driverId) as {
    id: string;
    job_id: string | null;
    kind: LedgerKind;
    amount: number;
    channel: 'wallet' | 'cash';
    status: 'pending' | 'settled';
    note: string;
    created_at: string;
    settled_at: string | null;
  }[];

  let balance = 0;
  let pendingPayout = 0;
  let commissionOwed = 0;
  let lifetimeEarnings = 0;

  for (const r of rows) {
    if (r.kind === 'payout') {
      lifetimeEarnings += r.amount;
      if (r.channel === 'wallet') {
        if (r.status === 'settled') balance += r.amount;
        else pendingPayout += r.amount;
      }
    }
    if ((r.kind === 'reversal' || r.kind === 'cancellation_fee') && r.status === 'settled') balance += r.amount;
    if (r.kind === 'deduction' && r.status === 'settled') balance -= r.amount;
    if (
      r.status === 'pending' &&
      (r.kind === 'cash_commission_owed' || r.kind === 'commission' || r.kind === 'deduction')
    ) {
      commissionOwed += r.amount;
    }
  }

  const completed = db
    .prepare("SELECT count(*) AS n FROM jobs WHERE driver_id = ? AND status IN ('completed','disputed')")
    .get(driverId) as { n: number };

  return {
    balance,
    pendingPayout,
    commissionOwed,
    commissionCap: config.commissionCapEgp,
    jobsCompleted: completed.n,
    lifetimeEarnings,
    entries: rows.map((r) => ({
      id: r.id,
      jobId: r.job_id,
      kind: r.kind,
      amount: r.amount,
      channel: r.channel,
      status: r.status,
      note: r.note,
      createdAt: r.created_at,
      settledAt: r.settled_at,
    })),
  };
}

export function ledgerTotals(db: DB) {
  const row = db
    .prepare(
      `SELECT
         COALESCE(SUM(CASE WHEN kind = 'commission' THEN amount END), 0) AS commission,
         COALESCE(SUM(CASE WHEN kind = 'cash_commission_owed' THEN amount END), 0) AS cash_commission,
         COALESCE(SUM(CASE WHEN kind = 'payout' THEN amount END), 0) AS payout,
         COALESCE(SUM(CASE WHEN kind = 'remittance' THEN amount END), 0) AS remittance,
         COALESCE(SUM(CASE WHEN kind = 'adjustment' THEN amount END), 0) AS adjustment,
         COALESCE(SUM(CASE WHEN kind IN ('cash_commission_owed','commission') AND status = 'pending' THEN amount END), 0) AS commission_owed,
         COUNT(DISTINCT job_id) AS jobs
       FROM ledger_entries`,
    )
    .get() as {
    commission: number;
    cash_commission: number;
    payout: number;
    remittance: number;
    adjustment: number;
    commission_owed: number;
    jobs: number;
  };
  const platform = row.commission + row.cash_commission;
  return {
    commission: platform,
    digitalCommission: row.commission,
    cashCommission: row.cash_commission,
    payout: row.payout,
    remittance: row.remittance,
    adjustment: row.adjustment,
    commissionOwed: row.commission_owed,
    jobs: row.jobs,
    takeRate: platform + row.payout > 0 ? platform / (platform + row.payout) : 0,
  };
}

/**
 * Per-job invariant, used by the seed check and the tests.
 *
 * Every job's charge is fully allocated across its ledger rows:
 *   commission + cash_commission_owed + payout + adjustment + cancellation_fee == price_total
 * and the platform's share is exactly the customer charge minus what the driver takes:
 *   commission + cash_commission_owed == price_total - driver_payout
 * An approved adjustment is its own line, added to both the charge and the driver's
 * share, so it keeps the identity true (it is passed through in full).
 */
export function checkJobLedgerInvariant(
  db: DB,
  jobId: string,
): { ok: boolean; expected: number; actual: number; allocated: number; charge: number } {
  const job = db
    .prepare('SELECT price_total, driver_payout FROM jobs WHERE id = ?')
    .get(jobId) as { price_total: number; driver_payout: number } | undefined;
  if (!job) return { ok: false, expected: 0, actual: 0, allocated: 0, charge: 0 };
  const sums = db
    .prepare(
      `SELECT
         COALESCE(SUM(CASE WHEN kind IN ('commission','cash_commission_owed') THEN amount ELSE 0 END), 0) AS platform,
         COALESCE(SUM(CASE WHEN kind = 'adjustment' THEN amount ELSE 0 END), 0) AS adjustment,
         COALESCE(SUM(CASE WHEN kind IN ('payout','adjustment','commission','cash_commission_owed','cancellation_fee') THEN amount ELSE 0 END), 0) AS allocated
       FROM ledger_entries WHERE job_id = ?`,
    )
    .get(jobId) as { platform: number; adjustment: number; allocated: number };
  const expected = job.price_total - job.driver_payout;
  return {
    ok: sums.platform === expected && sums.allocated === job.price_total,
    expected,
    actual: sums.platform,
    allocated: sums.allocated,
    charge: job.price_total,
  };
}
