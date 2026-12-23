import Database from 'better-sqlite3';
import { existsSync } from 'node:fs';
import { resolve } from 'node:path';
import { demoState } from './health.js';

// Recover into a NEW file only. Never overwrite the live DB or its WAL.
const [source, target] = process.argv.slice(2);
if (!source || !target || ['', '-wal', '-shm'].some(s => existsSync(target + s))) {
  throw new Error('Usage: npm run demo:copy -- verified-backup.db NEW-destination.db');
}
const backup = new Database(resolve(source), { readonly: true, fileMustExist: true });
try {
  if (demoState(backup) !== 'ready') throw new Error('Empty demo backup');
  backup.prepare('VACUUM INTO ?').run(resolve(target));
} finally {
  backup.close();
}
const copy = new Database(resolve(target), { readonly: true, fileMustExist: true });
try {
  if (demoState(copy) !== 'ready') throw new Error('Invalid restored database');
  console.log('Verified demo copy. Set MOVZI_DB to', resolve(target), 'before restart.');
} finally {
  copy.close();
}
