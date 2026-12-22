import type { DB } from '../db/index.js';
import { nowIso } from '../lib/time.js';

/**
 * References a person can read out loud (Hassan's decision 6).
 *
 * A job id is `job_01J8XK…`, a driver is an account id, a complaint is a flag on a job.
 * None of them belongs in a sentence a customer says to support, so every operational
 * entity gets a short reference of its own: MVZ-2481, CMP-1024, KYC-1024, RET-1024,
 * APL-1024. The database id stays the key everything joins on; the reference is what
 * people see, copy and search.
 *
 * One counter per entity type, bumped inside the transaction that inserts the row, so
 * two requests arriving at the same instant cannot take the same number. The unique
 * index on `reference` is the backstop: if anything ever did collide, the insert fails
 * and the caller retries rather than two cases sharing a number.
 */

export type RefType = 'job' | 'complaint' | 'kyc' | 'return' | 'appeal';

export const REF_PREFIX: Record<RefType, string> = {
  job: 'MVZ',
  complaint: 'CMP',
  kyc: 'KYC',
  return: 'RET',
  appeal: 'APL',
};

/** Four digits holds 9,999 cases of each kind, which is more than the demo will ever see. */
const WIDTH = 4;

export function formatReference(type: RefType, n: number): string {
  return `${REF_PREFIX[type]}-${String(n).padStart(WIDTH, '0')}`;
}

/** The reference for one entity, or null if it has none yet. Never writes. */
export function referenceFor(db: DB, type: RefType, entityId: string): string | null {
  const row = db
    .prepare('SELECT reference FROM entity_references WHERE entity_type = ? AND entity_id = ?')
    .get(type, entityId) as { reference: string } | undefined;
  return row?.reference ?? null;
}

/** One query for a whole page, so a list of twenty jobs is not twenty lookups. */
export function referencesFor(db: DB, type: RefType, entityIds: string[]): Map<string, string> {
  const out = new Map<string, string>();
  if (!entityIds.length) return out;
  const marks = entityIds.map(() => '?').join(',');
  const rows = db
    .prepare(
      `SELECT entity_id, reference FROM entity_references
       WHERE entity_type = ? AND entity_id IN (${marks})`,
    )
    .all(type, ...entityIds) as { entity_id: string; reference: string }[];
  for (const r of rows) out.set(r.entity_id, r.reference);
  return out;
}

/**
 * The reference for an entity, creating it the first time it is asked for.
 *
 * Lazy on purpose: every place that creates a job, a complaint, a submission, a return
 * or an appeal would otherwise have to remember to mint one, and the first one to forget
 * is a case with no reference on the screen that needs it. Idempotent, so asking twice
 * returns the same string.
 */
export function ensureReference(db: DB, type: RefType, entityId: string): string {
  const existing = referenceFor(db, type, entityId);
  if (existing) return existing;

  const mint = db.transaction((t: RefType, id: string): string => {
    // Another request may have minted it between the read above and this transaction.
    const again = referenceFor(db, t, id);
    if (again) return again;

    db.prepare('INSERT INTO reference_counters (entity_type, next) VALUES (?, 1) ON CONFLICT(entity_type) DO NOTHING').run(t);
    const row = db
      .prepare('UPDATE reference_counters SET next = next + 1 WHERE entity_type = ? RETURNING next')
      .get(t) as { next: number };
    const reference = formatReference(t, row.next - 1);
    db.prepare(
      'INSERT INTO entity_references (entity_type, entity_id, reference, created_at) VALUES (?, ?, ?, ?)',
    ).run(t, id, reference, nowIso());
    return reference;
  });

  return mint(type, entityId);
}

/** The same, for a list, in one transaction. */
export function ensureReferences(db: DB, type: RefType, entityIds: string[]): Map<string, string> {
  const out = referencesFor(db, type, entityIds);
  const missing = entityIds.filter((id) => !out.has(id));
  if (missing.length) {
    db.transaction(() => {
      for (const id of missing) out.set(id, ensureReference(db, type, id));
    })();
  }
  return out;
}

/**
 * Number everything that already exists, oldest first, so an upgraded database reads
 * like a system that has been handing out references all along instead of one where
 * every old case is numbered after every new one.
 */
export function backfillReferences(db: DB): void {
  const sources: { type: RefType; sql: string }[] = [
    { type: 'job', sql: 'SELECT id, created_at FROM jobs ORDER BY created_at ASC, id ASC' },
    {
      // A complaint is the dispute on a job: one per job, so the job id is the key.
      type: 'complaint',
      sql: 'SELECT id, COALESCE(dispute_raised_at, created_at) AS created_at FROM jobs WHERE dispute_flagged = 1 ORDER BY created_at ASC, id ASC',
    },
    { type: 'kyc', sql: 'SELECT id, submitted_at AS created_at FROM kyc_submissions ORDER BY submitted_at ASC, id ASC' },
    {
      // A return case only exists where goods have to go back.
      type: 'return',
      sql: 'SELECT job_id AS id, created_at FROM job_cancellations WHERE return_required = 1 ORDER BY created_at ASC, job_id ASC',
    },
    { type: 'appeal', sql: 'SELECT id, created_at FROM dispute_appeals ORDER BY created_at ASC, id ASC' },
  ];

  db.transaction(() => {
    for (const s of sources) {
      const rows = db.prepare(s.sql).all() as { id: string }[];
      for (const r of rows) ensureReference(db, s.type, r.id);
    }
  })();
}
