import type { DB } from '../db/index.js';

// Never interpret a damaged schema as an empty database.
export function demoState(db: DB): 'empty' | 'ready' {
  const tables = new Set((db.prepare("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'").all() as { name: string }[]).map(r => r.name));
  if (!tables.size) return 'empty';
  for (const table of ['users','drivers','zones','jobs','job_events','ledger_entries']) {
    if (!tables.has(table)) throw new Error('Incomplete demo database: missing ' + table + '. See docs/demo-recovery.md');
  }
  if (db.pragma('quick_check', { simple: true }) !== 'ok' || db.prepare('PRAGMA foreign_key_check').get()) {
    throw new Error('Demo integrity check failed. See docs/demo-recovery.md');
  }
  for (const table of ['users','drivers','zones','jobs']) {
    if (!db.prepare('SELECT 1 FROM ' + table + ' LIMIT 1').get()) {
      throw new Error('Incomplete demo data in ' + table + '. See docs/demo-recovery.md');
    }
  }
  return 'ready';
}
