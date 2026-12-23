import Database from 'better-sqlite3';
import fs from 'node:fs';
import path from 'node:path';
import { config } from '../config.js';
import { newTrackingToken } from '../lib/ids.js';
import { backfillReferences } from '../domain/references.js';

export type DB = Database.Database;

export function openDb(dbPath: string = config.dbPath): DB {
  if (dbPath !== ':memory:') fs.mkdirSync(path.dirname(dbPath), { recursive: true });
  const db = new Database(dbPath);
  db.pragma('journal_mode = WAL');
  db.pragma('foreign_keys = ON');
  return db;
}

/** Applies the checked-in schema. Idempotent: every statement is IF NOT EXISTS. */
export function migrate(db: DB): void {
  const schema = fs.readFileSync(new URL('./schema.sql', import.meta.url), 'utf8');
  db.exec(schema);
  // schema.sql is IF NOT EXISTS only, so it cannot add a column to a database that
  // already exists. Additive column changes go here, guarded by PRAGMA table_info.
  addColumnIfMissing(db, 'otp_requests', 'attempts', 'INTEGER NOT NULL DEFAULT 0');
  addColumnIfMissing(db, 'kyc_submissions', 'documents', 'TEXT');
  // Which papers the reviewer declared as opened. The approval is refused without it.
  addColumnIfMissing(db, 'kyc_submissions', 'reviewed_papers', 'TEXT');
  // Page 11's account screen: the review asks for an optional email beside the
  // phone, because support replies to one and the phone is the login.
  addColumnIfMissing(db, 'users', 'email', 'TEXT');
  addColumnIfMissing(db, 'users', 'closed_at', 'TEXT');
  // A code is not always a sign-in: changing the phone on an existing account
  // sends one to the new number, and the row has to say which account asked.
  addColumnIfMissing(db, 'otp_requests', 'purpose', 'TEXT');
  addColumnIfMissing(db, 'otp_requests', 'user_id', 'TEXT');
  // A dispute is a shipper's own sentence plus whatever he photographed, and the
  // person it came from: ops cannot judge a complaint it cannot read or trace.
  addColumnIfMissing(db, 'jobs', 'dispute_photos', 'TEXT');
  addColumnIfMissing(db, 'jobs', 'dispute_raised_by', 'TEXT');
  addColumnIfMissing(db, 'jobs', 'dispute_raised_at', 'TEXT');
  // The key a reviewer sent with a decision, so a lost reply can be retried without
  // writing a second decision onto a dispute that is already closed.
  addColumnIfMissing(db, 'jobs', 'dispute_decision_key', 'TEXT');
  // The arrival at the pickup, for the cancellation fee before loading.
  addColumnIfMissing(db, 'jobs', 'at_pickup_at', 'TEXT');
  // A driver who has never opened the preferences takes work in every supported area.
  // That is what the app did before the preference existed, and an upgrade must not
  // quietly shrink the work someone sees.
  addColumnIfMissing(db, 'drivers', 'areas_all', 'INTEGER NOT NULL DEFAULT 1');
  // The public tracking link used to be the job id. Existing rows get a token of their own
  // so no link that is already in someone's WhatsApp stops working.
  const addedToken = addColumnIfMissing(db, 'jobs', 'tracking_token', 'TEXT');
  const missing = db
    .prepare('SELECT id FROM jobs WHERE tracking_token IS NULL')
    .all() as { id: string }[];
  if (missing.length) {
    const set = db.prepare('UPDATE jobs SET tracking_token = ? WHERE id = ?');
    db.transaction((list: { id: string }[]) => {
      for (const r of list) set.run(newTrackingToken(), r.id);
    })(missing);
  }
  // The index lives here, not in schema.sql: schema.sql is applied to old databases too, and
  // it cannot reference a column that the ALTER above has not added yet. Creating it after
  // the column (and its backfill) is what makes this upgrade work on a live database.
  if (addedToken || missing.length) {
    db.exec('CREATE UNIQUE INDEX IF NOT EXISTS jobs_tracking_token ON jobs(tracking_token)');
  }
  // A receipt is the shipper's document: it names the receiver, both street addresses and
  // every line of the price. The tracking link is handed to the receiver and gets forwarded,
  // so it cannot be the credential for it. Rows get a second token of their own.
  const addedReceipt = addColumnIfMissing(db, 'jobs', 'receipt_token', 'TEXT');
  const missingReceipt = db
    .prepare('SELECT id FROM jobs WHERE receipt_token IS NULL')
    .all() as { id: string }[];
  if (missingReceipt.length) {
    const setReceipt = db.prepare('UPDATE jobs SET receipt_token = ? WHERE id = ?');
    db.transaction((list: { id: string }[]) => {
      for (const r of list) setReceipt.run(newTrackingToken(), r.id);
    })(missingReceipt);
  }
  if (addedReceipt || missingReceipt.length) {
    db.exec('CREATE UNIQUE INDEX IF NOT EXISTS jobs_receipt_token ON jobs(receipt_token)');
  }
  // MOVZI Business (Dec 21 2026). A job keeps its place in the personal product and gains
  // an optional company behind it: the organization it belongs to, the person who booked
  // it, the branch it started from, the company's own order number, and who pays the
  // transportation. All nullable, so every existing job stays exactly what it was and no
  // personal query changes shape.
  addColumnIfMissing(db, 'jobs', 'organization_id', 'TEXT REFERENCES organizations(id)');
  addColumnIfMissing(db, 'jobs', 'created_by_user_id', 'TEXT REFERENCES users(id)');
  addColumnIfMissing(db, 'jobs', 'pickup_location_id', 'TEXT REFERENCES organization_locations(id)');
  addColumnIfMissing(db, 'jobs', 'order_ref', 'TEXT');
  addColumnIfMissing(db, 'jobs', 'payment_responsibility', "TEXT NOT NULL DEFAULT 'recipient'");
  addColumnIfMissing(db, 'jobs', 'booking_source', "TEXT NOT NULL DEFAULT 'personal'");
  addColumnIfMissing(db, 'jobs', 'driver_instructions', 'TEXT');
  addColumnIfMissing(db, 'jobs', 'internal_notes', 'TEXT');
  // Responsibility, separate from creation (Hassan, 21 Dec): the employee who booked
  // a shipment keeps that credit forever, and the employee answerable for it now is a
  // reference that can move. A shipment belongs to the company, so losing an employee
  // never loses the shipment.
  addColumnIfMissing(db, 'jobs', 'assigned_employee_id', 'TEXT REFERENCES users(id)');
  addColumnIfMissing(db, 'jobs', 'confirmation_actor_user_id', 'TEXT REFERENCES users(id)');
  addColumnIfMissing(db, 'jobs', 'confirmation_at', 'TEXT');
  addColumnIfMissing(db, 'jobs', 'reassignment_required', 'INTEGER NOT NULL DEFAULT 0');
  // Backward compatibility: an existing business shipment whose creator is still there
  // starts with that creator responsible for it. Additive, no row rewritten otherwise.
  db.exec(
    `UPDATE jobs SET assigned_employee_id = created_by_user_id
      WHERE organization_id IS NOT NULL AND assigned_employee_id IS NULL
        AND created_by_user_id IS NOT NULL AND reassignment_required = 0
        AND EXISTS (SELECT 1 FROM organization_memberships om WHERE om.organization_id=jobs.organization_id
                    AND om.user_id=jobs.created_by_user_id AND om.status='active'
                    AND om.role IN ('owner','manager','dispatcher'))`,
  );
  db.exec(
    'CREATE INDEX IF NOT EXISTS jobs_org_assignee_idx ON jobs (organization_id, assigned_employee_id)',
  );
  // The quote carries the company too, so a business draft is priced once and the job it
  // becomes can be attributed without a second lookup or a client-supplied id.
  addColumnIfMissing(db, 'quotes', 'organization_id', 'TEXT REFERENCES organizations(id)');
  addColumnIfMissing(db, 'quotes', 'created_by_user_id', 'TEXT REFERENCES users(id)');
  // Every business shipment query is scoped by company and sorted by time.
  db.exec(
    'CREATE INDEX IF NOT EXISTS jobs_org_idx ON jobs (organization_id, created_at DESC)',
  );
  db.exec('CREATE INDEX IF NOT EXISTS jobs_org_branch_idx ON jobs (pickup_location_id)');

  // Two CHECK constraints had to grow, and SQLite cannot alter one: the ledger gains
  // `payout_withdrawal` (money leaving the wallet when a payout is paid) and a payout
  // request gains `failed` plus its reference. Both tables are rebuilt once, guarded by
  // the old definition, so an existing database upgrades without losing a row.
  rebuildLedgerForWithdrawals(db);
  rebuildPayoutRequests(db);

  // The appeal rules are business settings, not constants: they live in the database so
  // ops can change the window without a deploy. Inserted only when absent, so a value
  // someone has already changed survives every restart.
  const seedSetting = db.prepare(
    'INSERT INTO app_settings (key, value, updated_at) VALUES (?, ?, ?) ON CONFLICT(key) DO NOTHING',
  );
  seedSetting.run('appeal_window_hours', '72', new Date().toISOString());
  seedSetting.run('appeals_per_complaint', '1', new Date().toISOString());

  // References (decision 6): number everything that already exists, oldest first. The
  // counters live in the database, so this is a no-op on every start after the first.
  backfillReferences(db);

  const applied = db.prepare('SELECT id FROM migrations WHERE id = 1').get();
  if (!applied) {
    db.prepare('INSERT INTO migrations (id, name, applied_at) VALUES (1, ?, ?)').run(
      '001_initial',
      new Date().toISOString(),
    );
  }
}

function rebuildLedgerForWithdrawals(db: DB): void {
  const row = db
    .prepare("SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'ledger_entries'")
    .get() as { sql: string } | undefined;
  if (!row || row.sql.includes('payout_withdrawal')) return;
  db.exec(`
    ALTER TABLE ledger_entries RENAME TO ledger_entries_old;
    CREATE TABLE ledger_entries (
      id TEXT PRIMARY KEY,
      job_id TEXT REFERENCES jobs(id),
      driver_id TEXT NOT NULL REFERENCES users(id),
      kind TEXT NOT NULL CHECK (kind IN (
        'commission','cash_commission_owed','payout','payout_settled',
        'deduction','remittance','reversal','adjustment','cancellation_fee','payout_withdrawal'
      )),
      amount INTEGER NOT NULL,
      channel TEXT NOT NULL CHECK (channel IN ('wallet','cash')),
      status TEXT NOT NULL CHECK (status IN ('pending','settled')),
      note TEXT,
      created_at TEXT NOT NULL,
      settled_at TEXT
    );
    INSERT INTO ledger_entries SELECT * FROM ledger_entries_old;
    DROP TABLE ledger_entries_old;
    CREATE INDEX IF NOT EXISTS ledger_driver_idx ON ledger_entries(driver_id, created_at DESC);
  `);
}

function rebuildPayoutRequests(db: DB): void {
  const row = db
    .prepare("SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'payout_requests'")
    .get() as { sql: string } | undefined;
  if (!row || row.sql.includes("'failed'")) return;
  db.exec(`
    ALTER TABLE payout_requests RENAME TO payout_requests_old;
    CREATE TABLE payout_requests (
      id TEXT PRIMARY KEY,
      driver_id TEXT NOT NULL REFERENCES users(id),
      amount INTEGER NOT NULL,
      channel TEXT NOT NULL CHECK (channel IN ('instapay','wallet','bank')),
      destination TEXT NOT NULL,
      status TEXT NOT NULL CHECK (status IN ('requested','processing','paid','failed')),
      reference TEXT,
      failure_reason TEXT,
      requested_at TEXT NOT NULL,
      decided_at TEXT,
      decided_by TEXT,
      paid_at TEXT,
      ledger_entry_id TEXT
    );
    INSERT INTO payout_requests (id, driver_id, amount, channel, destination, status, requested_at, paid_at)
      SELECT id, driver_id, amount, channel, destination, status, requested_at, paid_at FROM payout_requests_old;
    DROP TABLE payout_requests_old;
    CREATE INDEX IF NOT EXISTS payout_driver_idx ON payout_requests(driver_id, requested_at DESC);
  `);
}

function addColumnIfMissing(db: DB, table: string, column: string, definition: string): boolean {
  const rows = db.prepare(`PRAGMA table_info('${table}')`).all() as { name: string }[];
  if (!rows.length) return false; // table not there yet: schema.sql will create it
  if (rows.some((r) => r.name === column)) return false;
  db.exec(`ALTER TABLE ${table} ADD COLUMN ${column} ${definition}`);
  return true;
}

/** Drops every table. Used by the seed and by tests. */
export function resetDb(db: DB): void {
  const tables = db
    .prepare("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'")
    .all() as { name: string }[];
  db.pragma('foreign_keys = OFF');
  for (const t of tables) db.exec(`DROP TABLE IF EXISTS "${t.name}"`);
  db.pragma('foreign_keys = ON');
}
