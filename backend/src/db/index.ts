import Database from 'better-sqlite3';
import fs from 'node:fs';
import path from 'node:path';
import { config } from '../config.js';
import { newTrackingToken } from '../lib/ids.js';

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
  // Two CHECK constraints had to grow, and SQLite cannot alter one: the ledger gains
  // `payout_withdrawal` (money leaving the wallet when a payout is paid) and a payout
  // request gains `failed` plus its reference. Both tables are rebuilt once, guarded by
  // the old definition, so an existing database upgrades without losing a row.
  rebuildLedgerForWithdrawals(db);
  rebuildPayoutRequests(db);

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
