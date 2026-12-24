import type { DB } from '../db/index.js';
import { walletFor, ledgerTotals, checkJobLedgerInvariant } from '../domain/ledger.js';
import { DRIVERS } from './data.js';
import { BUSINESS_SEED } from './business.js';

export interface SeedSummary {
  zones: number;
  users: number;
  drivers: number;
  shippers: number;
  fleets: number;
  kycOpen: number;
  jobs: number;
  jobsCompleted: number;
  jobsInFlight: number;
  jobsCancelled: number;
  jobsWaiting: number;
  ratings: number;
  ledgerRows: number;
  ledgerRowsWithJob: number;
  ledgerCommission: number;
  ledgerCashCommission: number;
  ledgerPayout: number;
  gmv: number;
  takeRate: number;
  activeDrivers: number;
}

function fail(message: string): never {
  throw new Error(`Seed consistency check failed: ${message}`);
}

/**
 * Every number in the seed has to add up. The seed runs this and refuses to finish
 * quietly if the ledger, the ratings or the state history disagree with the jobs.
 */
export function verifySeed(db: DB): SeedSummary {
  const count = (sql: string, ...params: unknown[]) =>
    (db.prepare(sql).get(...params) as { n: number }).n;

  // 1. Money splits correctly on every job.
  // An approved adjustment grows the charge and is a ledger line of its own, so the job's
  // own split is commission + base payout + approved adjustments.
  const badSplit = db
    .prepare(
      `SELECT j.id, j.price_total, j.commission, j.driver_payout FROM jobs j
       WHERE j.price_total <> j.commission + j.driver_payout +
         COALESCE((SELECT SUM(a.amount) FROM job_adjustments a
                   WHERE a.job_id = j.id AND a.status = 'approved'), 0)`,
    )
    .all() as { id: string; price_total: number; commission: number; driver_payout: number }[];
  if (badSplit.length) {
    fail(`${badSplit.length} job(s) where total != commission + payout + adjustments, e.g. ${badSplit[0].id}`);
  }

  // 2. Per job, the ledger sums to the customer charge minus the driver payout.
  const ledgerJobs = db.prepare('SELECT DISTINCT job_id FROM ledger_entries WHERE job_id IS NOT NULL').all() as {
    job_id: string;
  }[];
  for (const { job_id } of ledgerJobs) {
    const check = checkJobLedgerInvariant(db, job_id);
    if (!check.ok) {
      fail(
        `job ${job_id}: platform rows ${check.actual} (expected ${check.expected}) and rows allocate ${check.allocated} of a ${check.charge} charge`,
      );
    }
  }

  // 3. The ledger total equals the jobs total.
  const jobTotals = db
    .prepare(
      // Delivered is in this set because the ledger is written at delivery: the
      // driver is paid for the move whether or not the customer has confirmed it.
      "SELECT COALESCE(SUM(commission),0) AS commission, COALESCE(SUM(driver_payout),0) AS payout, COALESCE(SUM(price_total),0) AS gmv FROM jobs WHERE status IN ('completed','disputed','delivered')",
    )
    .get() as { commission: number; payout: number; gmv: number };
  const totals = ledgerTotals(db);
  const platformCredits = totals.commission;
  const expectedPlatform = jobTotals.gmv - jobTotals.payout - totals.adjustment;
  if (platformCredits !== expectedPlatform) {
    fail(`ledger platform rows ${platformCredits} != job charge minus driver share ${expectedPlatform}`);
  }
  if (totals.commission !== jobTotals.commission) {
    fail(`ledger commission ${totals.commission} != job commission ${jobTotals.commission}`);
  }

  // 4. Completed jobs carry proof, a rating and full timestamps.
  const missingProof = count(
    "SELECT count(*) AS n FROM jobs j LEFT JOIN proofs p ON p.job_id = j.id WHERE j.status IN ('completed','disputed','delivered') AND p.id IS NULL",
  );
  if (missingProof) fail(`${missingProof} completed job(s) without a proof of delivery`);
  const missingRating = count(
    "SELECT count(*) AS n FROM jobs j LEFT JOIN ratings r ON r.job_id = j.id WHERE j.status IN ('completed','disputed') AND r.id IS NULL",
  );
  if (missingRating) fail(`${missingRating} completed job(s) without a rating`);
  // A delivered move has no completed_at by design: the customer's confirmation is
  // what completes it. It is required of the ones that got there.
  const missingStamps = count(
    "SELECT count(*) AS n FROM jobs WHERE status IN ('completed','disputed') AND (assigned_at IS NULL OR delivered_at IS NULL OR completed_at IS NULL)",
  );
  const missingDeliveredStamps = count(
    "SELECT count(*) AS n FROM jobs WHERE status = 'delivered' AND (assigned_at IS NULL OR delivered_at IS NULL)",
  );
  if (missingDeliveredStamps) fail(`${missingDeliveredStamps} delivered job(s) missing state timestamps`);
  if (missingStamps) fail(`${missingStamps} completed job(s) missing state timestamps`);

  // 5. Driver rating aggregates equal the ratings.
  const driverMismatch = db
    .prepare(
      `SELECT d.user_id, d.rating_sum, d.rating_count,
              COALESCE((SELECT SUM(stars) FROM ratings r WHERE r.driver_id = d.user_id), 0) AS real_sum,
              (SELECT count(*) FROM ratings r WHERE r.driver_id = d.user_id) AS real_count
       FROM drivers d
       WHERE d.rating_sum <> COALESCE((SELECT SUM(stars) FROM ratings r WHERE r.driver_id = d.user_id), 0)
          OR d.rating_count <> (SELECT count(*) FROM ratings r WHERE r.driver_id = d.user_id)`,
    )
    .all();
  if (driverMismatch.length) fail(`${driverMismatch.length} driver rating aggregate(s) do not match the ratings table`);

  // 6. The event history of every job is one legal chain.
  const jobIds = db.prepare('SELECT id FROM jobs').all() as { id: string }[];
  for (const { id } of jobIds) {
    const events = db
      .prepare('SELECT from_state, to_state FROM job_events WHERE job_id = ? ORDER BY at ASC, rowid ASC')
      .all(id) as { from_state: string | null; to_state: string | null }[];
    let previous: string | null = null;
    for (const e of events) {
      if (e.to_state === null) continue;
      if (previous !== null && e.from_state !== previous) {
        fail(`job ${id}: event chain jumps from ${previous} to ${e.from_state ?? 'null'}`);
      }
      previous = e.to_state;
    }
    const job = db.prepare('SELECT status FROM jobs WHERE id = ?').get(id) as { status: string };
    if (previous !== job.status) fail(`job ${id}: last event state ${previous} != job status ${job.status}`);
  }

  // 7. Wallets: balance is settled wallet earnings minus settled deductions.
  for (const { user_id } of db.prepare('SELECT user_id FROM drivers').all() as { user_id: string }[]) {
    const wallet = walletFor(db, user_id);
    const expectedBalance = (
      db
        .prepare(
          `SELECT COALESCE(SUM(CASE WHEN kind IN ('payout','adjustment') AND channel='wallet' AND status='settled' THEN amount ELSE 0 END),0)
                + COALESCE(SUM(CASE WHEN kind IN ('reversal','cancellation_fee') AND status='settled' THEN amount ELSE 0 END),0)
                - COALESCE(SUM(CASE WHEN kind='deduction' AND status='settled' THEN amount ELSE 0 END),0) AS b
           FROM ledger_entries WHERE driver_id = ?`,
        )
        .get(user_id) as { b: number }
    ).b;
    if (wallet.balance !== expectedBalance) fail(`driver ${user_id}: wallet balance ${wallet.balance} != ${expectedBalance}`);
  }

  // 8. Stats derive from the jobs, so they must equal the job table.
  const summary: SeedSummary = {
    zones: count('SELECT count(*) AS n FROM zones'),
    users: count('SELECT count(*) AS n FROM users'),
    drivers: count('SELECT count(*) AS n FROM drivers'),
    shippers: count("SELECT count(*) AS n FROM users WHERE role = 'shipper'"),
    fleets: count('SELECT count(*) AS n FROM fleets'),
    kycOpen: count("SELECT count(*) AS n FROM kyc_submissions WHERE status = 'submitted'"),
    jobs: count('SELECT count(*) AS n FROM jobs'),
    // Moves that reached the door and were paid for: a delivered move carries the
    // same two ledger rows as a completed one, because the money settles at delivery.
    jobsCompleted: count("SELECT count(*) AS n FROM jobs WHERE status IN ('completed','disputed','delivered')"),
    jobsInFlight: count(
      "SELECT count(*) AS n FROM jobs WHERE status IN ('requested','assigned','en_route_pickup','at_pickup','loaded','in_transit','at_dropoff')",
    ),
    jobsCancelled: count("SELECT count(*) AS n FROM jobs WHERE status = 'cancelled'"),
    jobsWaiting: count("SELECT count(*) AS n FROM jobs WHERE status = 'requested' AND driver_id IS NULL"),
    ratings: count('SELECT count(*) AS n FROM ratings'),
    ledgerRows: count('SELECT count(*) AS n FROM ledger_entries'),
    // Every completed job owns exactly two rows (its commission and its payout). The two
    // settlement markers a job can also carry - payout_settled, and the deduction that
    // recovers cash commission out of a payout - are counted separately, not as job rows.
    ledgerRowsWithJob: count(
      "SELECT count(*) AS n FROM ledger_entries WHERE job_id IS NOT NULL AND kind NOT IN ('payout_settled','deduction')",
    ),
    ledgerCommission: totals.commission,
    ledgerCashCommission: totals.cashCommission,
    ledgerPayout: totals.payout,
    gmv: jobTotals.gmv,
    takeRate: Math.round((totals.takeRate || 0) * 1000) / 1000,
    activeDrivers: count("SELECT count(*) AS n FROM drivers WHERE kyc_status = 'approved' AND available = 1"),
  };

  if (summary.zones !== 14) fail(`expected 14 zones, got ${summary.zones}`);
  if (summary.drivers !== DRIVERS.length) fail(`expected ${DRIVERS.length} drivers, got ${summary.drivers}`);
  // Seven now: one of them has booked nothing, which is the state a new customer's
  // home shows and the demo has to be able to open.
  if (summary.shippers !== 7 + BUSINESS_SEED.shippers) {
    fail(`expected ${7 + BUSINESS_SEED.shippers} shippers, got ${summary.shippers}`);
  }
  if (summary.kycOpen !== 2) fail(`expected 2 open KYC submissions, got ${summary.kycOpen}`);
  if (summary.jobsWaiting !== 5 + BUSINESS_SEED.waiting) {
    fail(`expected ${5 + BUSINESS_SEED.waiting} jobs waiting for a driver, got ${summary.jobsWaiting}`);
  }
  // Two more historical cases: one delivered and waiting on the customer's
  // confirmation, one cancelled after loading so the returns board has a case.
  if (summary.jobs !== 20 + BUSINESS_SEED.jobs) {
    fail(`expected ${20 + BUSINESS_SEED.jobs} jobs (the personal demo plus the Business workspace), got ${summary.jobs}`);
  }
  // 13 with the delivered move, which is paid for and not yet confirmed.
  if (summary.jobsCompleted !== 13 + BUSINESS_SEED.completed) {
    fail(`expected ${13 + BUSINESS_SEED.completed} completed jobs, got ${summary.jobsCompleted}`);
  }
  if (summary.ledgerRowsWithJob !== summary.jobsCompleted * 2) {
    fail(`expected ${summary.jobsCompleted * 2} job-linked ledger rows, got ${summary.ledgerRowsWithJob}`);
  }

  return summary;
}
