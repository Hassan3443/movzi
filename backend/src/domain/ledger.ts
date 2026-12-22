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
  | 'cancellation_fee'
  | 'payout_withdrawal';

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

/**
 * A commission row that rides on a cash cancellation the driver has not collected
 * yet is not a debt: he has not been handed the money it is a share of. Every read
 * of "what the driver owes" excludes those rows until the payment event lands.
 */
const NOT_CONTINGENT = `NOT (kind = 'cash_commission_owed' AND job_id IN (
  SELECT job_id FROM job_cancellations
   WHERE channel = 'cash' AND compensation_status = 'owed'
))`;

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

/**
 * The ledger for a job cancelled after pickup.
 *
 * The driver has already driven for this load, so the cancellation is not free: the
 * shipper pays the driver's full compensation for the trip - the job's own driver_payout,
 * not a flat charge and not a percentage invented here - and the platform's share of the
 * charge is the same commission it would have taken had the trip finished. Both sides are
 * written as their own rows, which is what keeps the per-job invariant true for a job that
 * never completed.
 *
 * A wallet fee is settled at once: the shipper paid MOVZI online at booking, so the
 * platform is holding the money and the driver's share is his now.
 *
 * A cash fee is NOT collected. The shipper owes the driver, and nothing has been
 * handed over until a payment event says so: the row is written pending, and
 * `collectCompensation` in domain/cancellation.ts settles it. Until then the
 * platform's share of it is not owed either (see `contingent` below), because a
 * driver cannot owe commission on money he has not been given.
 */
export function writeCancellationLedger(
  db: DB,
  job: JobMoney,
  terms: {
    charge: number;
    compensation: number;
    platformFee: number;
    channel: 'wallet' | 'cash';
    tier?: string;
  },
  at = new Date().toISOString(),
): LedgerRow[] {
  const digital = terms.channel === 'wallet';
  const channel = terms.channel;
  const tripFee = terms.tier === 'trip_fee';
  const rows: LedgerRow[] = [];
  // A trip fee is the driver's in full: the move never happened, so MOVZI takes nothing
  // on it and there is no commission row at all.
  if (terms.platformFee > 0) {
    rows.push({
      id: newId('led'),
      job_id: job.id,
      driver_id: job.driver_id,
      kind: digital ? 'commission' : 'cash_commission_owed',
      amount: terms.platformFee,
      channel,
      status: digital ? 'settled' : 'pending',
      note: digital
        ? `Platform share of a trip cancelled after pickup (${terms.charge} EGP charge)`
        : `Platform share of a cash cancellation charge, due once the driver collects it (${terms.charge} EGP charge)`,
      created_at: at,
      settled_at: digital ? at : null,
    });
  }
  if (terms.compensation > 0) {
    rows.push({
      id: newId('led'),
      job_id: job.id,
      driver_id: job.driver_id,
      kind: 'cancellation_fee',
      amount: terms.compensation,
      channel,
      status: digital ? 'settled' : 'pending',
      note: tripFee
        ? digital
          ? `Trip fee for a move cancelled at the door, to wallet (${terms.compensation} EGP)`
          : `Trip fee owed by the shipper for a move cancelled at the door (${terms.compensation} EGP); not collected until a payment event says so`
        : digital
          ? `Compensation for a trip cancelled after pickup, to wallet (${terms.compensation} EGP)`
          : `Owed by the shipper to the driver for a trip cancelled after pickup (${terms.compensation} EGP); not collected until a payment event says so`,
      created_at: at,
      settled_at: digital ? at : null,
    });
  }
  if (!rows.length) return rows;
  const insert = insertRow(db);
  db.transaction((list: LedgerRow[]) => list.forEach((r) => insert.run(r)))(rows);
  return rows;
}

/**
 * Recovers cash commission owed to MOVZI out of a wallet payout (PRODUCT §3).
 *
 * A driver who paid cash fares owes the platform its commission, and a later digital payout
 * is where that debt gets collected: the payout lands net of it. Debt rows are settled
 * oldest first, and only whole rows that fit inside the payout are taken, so a payout never
 * pays out more debt than it is worth. Returns what was deducted.
 */
function recoverDebtFromPayout(
  db: DB,
  driverId: string,
  available: number,
  jobId: string | null,
  at: string,
): number {
  if (available <= 0) return 0;
  const debts = db
    .prepare(
      `SELECT id, amount FROM ledger_entries
       WHERE driver_id = ? AND status = 'pending'
         AND kind IN ('cash_commission_owed','commission','deduction')
         AND ${NOT_CONTINGENT}
       ORDER BY created_at ASC, id ASC`,
    )
    .all(driverId) as { id: string; amount: number }[];
  const settle = db.prepare("UPDATE ledger_entries SET status = 'settled', settled_at = ? WHERE id = ?");
  let left = available;
  let deducted = 0;
  for (const debt of debts) {
    if (debt.amount > left) continue; // whole rows only: never take more than the payout
    settle.run(at, debt.id);
    left -= debt.amount;
    deducted += debt.amount;
  }
  if (deducted > 0) {
    insertRow(db).run({
      id: newId('led'),
      job_id: jobId,
      driver_id: driverId,
      kind: 'deduction',
      amount: deducted,
      channel: 'wallet',
      status: 'settled',
      note: `Cash commission owed deducted from this payout (${deducted} EGP)`,
      created_at: at,
      settled_at: at,
    });
  }
  return deducted;
}

/**
 * Fast payout: wallet earnings settle `payoutSettleMinutes` after completion.
 *
 * Each due row lands net of any cash commission the driver still owes, so the debt is
 * collected from the money the platform is holding instead of waiting for a remittance.
 * Returns the amount that actually reached the wallet.
 */
export function settleDuePayouts(db: DB, driverId: string, settleMinutes = config.payoutSettleMinutes): number {
  const cutoff = new Date(Date.now() - settleMinutes * 60_000).toISOString();
  // An approved adjustment is the driver's money too, so it settles on the same clock as
  // the payout it was raised against.
  const due = db
    .prepare(
      `SELECT id, job_id, amount FROM ledger_entries
       WHERE driver_id = ? AND kind IN ('payout','adjustment') AND status = 'pending'
         AND channel = 'wallet' AND created_at <= ?`,
    )
    .all(driverId, cutoff) as { id: string; job_id: string | null; amount: number }[];
  if (!due.length) return 0;
  const at = new Date().toISOString();
  const upd = db.prepare('UPDATE ledger_entries SET status = ?, settled_at = ? WHERE id = ?');
  const insert = insertRow(db);
  let credited = 0;
  db.transaction((rows: typeof due) => {
    for (const r of rows) {
      upd.run('settled', at, r.id);
      const deducted = recoverDebtFromPayout(db, driverId, r.amount, r.job_id, at);
      credited += r.amount - deducted;
      insert.run({
        id: newId('led'),
        job_id: r.job_id,
        driver_id: driverId,
        kind: 'payout_settled',
        amount: 0,
        channel: 'wallet',
        status: 'settled',
        note:
          deducted > 0
            ? `Entry ${r.id} landed in the wallet, less ${deducted} EGP of commission owed`
            : `Entry ${r.id} landed in the wallet`,
        created_at: at,
        settled_at: at,
      });
    }
  })(due);
  return credited;
}

export interface RemittanceResult {
  allocated: number;
  remainingOwed: number;
  settledRows: number;
  /** The remittance row this settlement wrote, so a claim can point at it. */
  entryId: string | null;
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
         AND ${NOT_CONTINGENT}
       ORDER BY created_at ASC, id ASC`,
    )
    .all(driverId) as { id: string; amount: number }[];

  let left = amount;
  const settle = db.prepare('UPDATE ledger_entries SET status = ?, settled_at = ? WHERE id = ?');
  const at = new Date().toISOString();
  let settledRows = 0;
  const entryId = amount > 0 ? newId('led') : null;

  db.transaction(() => {
    for (const debt of debts) {
      if (left <= 0) break;
      const applied = Math.min(left, debt.amount);
      if (applied < debt.amount) {
        // Keep the original row pending for the remainder. The settled slice
        // preserves the job, channel and total amount for reconciliation.
        db.prepare(`INSERT INTO ledger_entries
          (id,job_id,driver_id,kind,amount,channel,status,note,created_at,settled_at)
          SELECT ?,job_id,driver_id,kind,?,channel,'settled',note,created_at,?
          FROM ledger_entries WHERE id=? AND status='pending'`)
          .run(newId('led'), applied, at, debt.id);
        db.prepare("UPDATE ledger_entries SET amount = amount - ? WHERE id = ? AND status = 'pending'")
          .run(applied, debt.id);
      } else {
        settle.run('settled', at, debt.id);
      }
      left -= applied;
      settledRows += 1;
    }
    if (left !== 0 || !Number.isSafeInteger(amount) || amount < 0) {
      throw new RangeError('Remittance must match outstanding whole EGP debt');
    }
    if (amount > 0 && entryId) {
      insertRow(db).run({
        id: entryId,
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

  return { allocated: amount, remainingOwed: commissionOwedFor(db, driverId), settledRows, entryId };
}

export type RemittanceStatus = 'pending' | 'confirmed' | 'rejected';
export type RemittanceMethod = 'cash' | 'wallet' | 'bank';

export interface RemittanceClaim {
  id: string;
  driverId: string;
  amount: number;
  method: RemittanceMethod;
  reference: string;
  status: RemittanceStatus;
  note: string | null;
  decisionNote: string | null;
  createdAt: string;
  decidedAt: string | null;
  decidedBy: string | null;
  ledgerEntryId: string | null;
}

interface ClaimRow {
  id: string;
  driver_id: string;
  amount: number;
  method: RemittanceMethod;
  reference: string;
  status: RemittanceStatus;
  note: string | null;
  decision_note: string | null;
  created_at: string;
  decided_at: string | null;
  decided_by: string | null;
  ledger_entry_id: string | null;
}

function toClaim(row: ClaimRow): RemittanceClaim {
  return {
    id: row.id,
    driverId: row.driver_id,
    amount: row.amount,
    method: row.method,
    reference: row.reference,
    status: row.status,
    note: row.note,
    decisionNote: row.decision_note,
    createdAt: row.created_at,
    decidedAt: row.decided_at,
    decidedBy: row.decided_by,
    ledgerEntryId: row.ledger_entry_id,
  };
}

export function remittanceClaim(db: DB, claimId: string): RemittanceClaim | null {
  const row = db.prepare('SELECT * FROM remittance_claims WHERE id = ?').get(claimId) as
    | ClaimRow
    | undefined;
  return row ? toClaim(row) : null;
}

/** The claim a driver is waiting on, if any. One open claim per driver. */
export function pendingRemittanceFor(db: DB, driverId: string): RemittanceClaim | null {
  const row = db
    .prepare(
      "SELECT * FROM remittance_claims WHERE driver_id = ? AND status = 'pending' ORDER BY created_at DESC LIMIT 1",
    )
    .get(driverId) as ClaimRow | undefined;
  return row ? toClaim(row) : null;
}

export function pendingRemittancesFor(db: DB, driverId: string): RemittanceClaim[] {
  const rows = db
    .prepare(
      "SELECT * FROM remittance_claims WHERE driver_id = ? AND status = 'pending' ORDER BY created_at ASC",
    )
    .all(driverId) as ClaimRow[];
  return rows.map(toClaim);
}

export interface OpsRemittanceClaim extends RemittanceClaim {
  driverName: string;
  driverPhone: string;
  commissionOwed: number;
}

export function remittanceClaims(db: DB, status: RemittanceStatus | 'all' = 'pending'): OpsRemittanceClaim[] {
  const rows = db
    .prepare(
      `SELECT c.*, u.name AS driver_name, u.phone AS driver_phone
       FROM remittance_claims c JOIN users u ON u.id = c.driver_id
       ${status === 'all' ? '' : 'WHERE c.status = ?'}
       ORDER BY c.created_at ASC`,
    )
    .all(...(status === 'all' ? [] : [status])) as (ClaimRow & {
    driver_name: string;
    driver_phone: string;
  })[];
  return rows.map((r) => ({
    ...toClaim(r),
    driverName: r.driver_name,
    driverPhone: r.driver_phone,
    commissionOwed: commissionOwedFor(db, r.driver_id),
  }));
}

/**
 * One page of remittance claims, with the total the desk shows beside it. The rows and
 * the count run the same WHERE, so the number never disagrees with the list under it.
 */
export function remittanceClaimsPage(
  db: DB,
  status: RemittanceStatus | 'all',
  opts: { limit: number; offset: number; search?: string | null },
): { claims: OpsRemittanceClaim[]; total: number } {
  const where: string[] = [];
  const params: unknown[] = [];
  if (status !== 'all') {
    where.push('c.status = ?');
    params.push(status);
  }
  if (opts.search) {
    where.push('(u.name LIKE ? OR u.phone LIKE ? OR c.reference LIKE ?)');
    const like = `%${opts.search}%`;
    params.push(like, like, like);
  }
  const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';
  const total = (
    db
      .prepare(
        `SELECT count(*) AS n FROM remittance_claims c JOIN users u ON u.id = c.driver_id ${whereSql}`,
      )
      .get(...params) as { n: number }
  ).n;
  const rows = db
    .prepare(
      `SELECT c.*, u.name AS driver_name, u.phone AS driver_phone
       FROM remittance_claims c JOIN users u ON u.id = c.driver_id
       ${whereSql}
       ORDER BY (c.status = 'pending') DESC, c.created_at ASC, c.id ASC
       LIMIT ? OFFSET ?`,
    )
    .all(...params, opts.limit, opts.offset) as (ClaimRow & {
    driver_name: string;
    driver_phone: string;
  })[];
  return {
    total,
    claims: rows.map((r) => ({
      ...toClaim(r),
      driverName: r.driver_name,
      driverPhone: r.driver_phone,
      commissionOwed: commissionOwedFor(db, r.driver_id),
    })),
  };
}

/**
 * The driver says they paid commission back. This writes no ledger row: a claim is a
 * request for ops to check, and until they confirm it the debt stands. That is what
 * stops a driver from clearing their own debt by typing a number.
 */
export function requestRemittance(
  db: DB,
  input: { driverId: string; amount: number; method: RemittanceMethod; reference: string; note?: string },
): RemittanceClaim {
  const id = newId('rmt');
  db.prepare(
    `INSERT INTO remittance_claims (id, driver_id, amount, method, reference, status, note, created_at)
     VALUES (?, ?, ?, ?, ?, 'pending', ?, ?)`,
  ).run(id, input.driverId, input.amount, input.method, input.reference, input.note ?? null, new Date().toISOString());
  return remittanceClaim(db, id)!;
}

/**
 * Ops confirms the money arrived. Only now does the debt settle, oldest first, and only
 * up to what is still owed: a claim larger than the debt allocates the debt and the note
 * records the difference instead of inventing credit.
 */
export function confirmRemittance(
  db: DB,
  claimId: string,
  opsUserId: string,
): { claim: RemittanceClaim; allocated: number; settledRows: number; remainingOwed: number } {
  const claim = remittanceClaim(db, claimId);
  if (!claim) throw new Error(`No remittance claim ${claimId}`);
  const owed = commissionOwedFor(db, claim.driverId);
  const allocated = Math.min(claim.amount, owed);
  const at = new Date().toISOString();
  const note =
    `${claim.method} remittance ${claim.reference}` +
    (allocated < claim.amount ? ` (claimed ${claim.amount} EGP, ${allocated} EGP was owed)` : '');
  // One transaction: the debt rows, the remittance row and the claim either all move
  // together or none of them do. A half-confirmed claim would leave money unaccounted.
  const result = db.transaction(() => {
    const settled = allocated > 0 ? recordRemittance(db, claim.driverId, allocated, note) : null;
    db.prepare(
      `UPDATE remittance_claims
       SET status = 'confirmed', decided_at = ?, decided_by = ?, ledger_entry_id = ?
       WHERE id = ? AND status = 'pending'`,
    ).run(at, opsUserId, settled?.entryId ?? null, claim.id);
    return settled;
  })();
  return {
    claim: remittanceClaim(db, claimId)!,
    allocated: result?.allocated ?? 0,
    settledRows: result?.settledRows ?? 0,
    remainingOwed: commissionOwedFor(db, claim.driverId),
  };
}

/** Ops says the payment never arrived. The debt stays exactly where it was. */
export function rejectRemittance(
  db: DB,
  claimId: string,
  opsUserId: string,
  reason: string,
): RemittanceClaim {
  db.prepare(
    `UPDATE remittance_claims
     SET status = 'rejected', decided_at = ?, decided_by = ?, decision_note = ?
     WHERE id = ? AND status = 'pending'`,
  ).run(new Date().toISOString(), opsUserId, reason, claimId);
  return remittanceClaim(db, claimId)!;
}

export function commissionOwedFor(db: DB, driverId: string): number {
  const row = db
    .prepare(
      `SELECT COALESCE(SUM(amount), 0) AS owed FROM ledger_entries
       WHERE driver_id = ? AND status = 'pending'
         AND kind IN ('cash_commission_owed','commission','deduction')
         AND ${NOT_CONTINGENT}`,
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
  /** Compensation a shipper still owes in cash for a cancelled-after-pickup move. */
  owedToYou: number;
  /** Money held for a payout request that has not been paid or failed yet. */
  reserved: number;
  /** What the driver can actually ask for: balance minus what is already reserved. */
  available: number;
  entries: WalletEntry[];
}

/** A payout request that is still holding money: requested or being processed. */
export function reservedFor(db: DB, driverId: string): number {
  const row = db
    .prepare(
      "SELECT COALESCE(SUM(amount), 0) AS n FROM payout_requests WHERE driver_id = ? AND status IN ('requested','processing')",
    )
    .get(driverId) as { n: number };
  return row.n;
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
  const commissionOwed = commissionOwedFor(db, driverId);
  let lifetimeEarnings = 0;
  let owedToYou = 0;

  for (const r of rows) {
    if (r.kind === 'payout' || r.kind === 'adjustment') {
      lifetimeEarnings += r.amount;
      if (r.channel === 'wallet') {
        if (r.status === 'settled') balance += r.amount;
        else pendingPayout += r.amount;
      }
    }
    // A fee collected in cash is already in the driver's hand; only the wallet channel
    // moves the wallet balance.
    if ((r.kind === 'reversal' || r.kind === 'cancellation_fee') && r.status === 'settled' && r.channel === 'wallet') {
      balance += r.amount;
    }
    // A cash cancellation fee that nobody has collected yet is money owed to the
    // driver, not money he has: it is reported on its own line.
    if (r.kind === 'cancellation_fee' && r.status === 'pending' && r.channel === 'cash') {
      owedToYou += r.amount;
    }
    if (r.kind === 'deduction' && r.status === 'settled') balance -= r.amount;
    // A paid payout leaves the wallet: one row, written when ops recorded the transfer.
    if (r.kind === 'payout_withdrawal' && r.status === 'settled') balance -= r.amount;
  }

  const completed = db
    .prepare("SELECT count(*) AS n FROM jobs WHERE driver_id = ? AND status IN ('completed','disputed')")
    .get(driverId) as { n: number };

  const reserved = reservedFor(db, driverId);
  return {
    balance,
    pendingPayout,
    commissionOwed,
    commissionCap: config.commissionCapEgp,
    jobsCompleted: completed.n,
    lifetimeEarnings,
    owedToYou,
    reserved,
    available: Math.max(0, balance - reserved),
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
         COALESCE(SUM(CASE WHEN kind = 'deduction' AND status = 'settled' THEN amount END), 0) AS deducted,
         COALESCE(SUM(CASE WHEN kind = 'adjustment' THEN amount END), 0) AS adjustment,
         COALESCE(SUM(CASE WHEN kind IN ('cash_commission_owed','commission','deduction') AND status = 'pending' AND ${NOT_CONTINGENT} THEN amount END), 0) AS commission_owed,
         COUNT(DISTINCT job_id) AS jobs
       FROM ledger_entries`,
    )
    .get() as {
    commission: number;
    cash_commission: number;
    payout: number;
    remittance: number;
    deducted: number;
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
    // Commission recovered out of payouts rather than by remittance.
    deducted: row.deducted,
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
 *   commission + cash_commission_owed == price_total - driver_payout - adjustment
 *
 * An approved adjustment grows the charge and is its own pass-through line; jobs.driver_payout
 * stays the base payout the job was priced at, so the adjustment is settled once, from its
 * own row, instead of also being folded into the payout.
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
  // A cancelled move is judged on what the cancellation charged, not on the move's
  // total: a free cancellation charges nothing, and a trip fee charges only the fee.
  const cancellation = db
    .prepare('SELECT charge, compensation FROM job_cancellations WHERE job_id = ?')
    .get(jobId) as { charge: number; compensation: number } | undefined;
  const charge = cancellation ? cancellation.charge : job.price_total;
  const driverShare = cancellation ? cancellation.compensation : job.driver_payout;
  const expected = charge - driverShare - sums.adjustment;
  return {
    ok: sums.platform === expected && sums.allocated === charge,
    expected,
    actual: sums.platform,
    allocated: sums.allocated,
    charge,
  };
}
