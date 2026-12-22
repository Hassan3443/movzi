/**
 * schema.sql is applied to every database, old or new, and it can only create things that
 * do not exist. A column added later has to be added by migrate(), and anything that
 * references that column - the tracking token's unique index - has to be created after it.
 * Without this the first deploy onto an existing database fails with "no such column".
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { openDb, migrate, type DB } from '../src/db/index.js';
import { seed } from '../src/seed/seed.js';

import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { config } from '../src/config.js';

let db: DB;

beforeAll(() => {
  db = openDb(':memory:');
  const uploadsDir = config.uploadsDir;
  const scratch = mkdtempSync(join(tmpdir(), 'movzi-migration-'));
  try {
    Object.assign(config, { uploadsDir: scratch });
    seed(db);
  } finally {
    Object.assign(config, { uploadsDir });
    rmSync(scratch, { recursive: true, force: true });
  }
  // Make it look like a database from before the tracking token: no index, no column.
  db.exec('DROP INDEX IF EXISTS jobs_tracking_token');
  db.exec('ALTER TABLE jobs DROP COLUMN tracking_token');
});

afterAll(() => {
  db.close();
});

describe('upgrading a database that predates the tracking token', () => {
  it('adds the column, a token per job and the unique index', () => {
    const columns = db.prepare("PRAGMA table_info('jobs')").all() as { name: string }[];
    expect(columns.some((c) => c.name === 'tracking_token')).toBe(false);

    expect(() => migrate(db)).not.toThrow();

    const after = db.prepare("PRAGMA table_info('jobs')").all() as { name: string }[];
    expect(after.some((c) => c.name === 'tracking_token')).toBe(true);

    const rows = db.prepare('SELECT id, tracking_token FROM jobs').all() as {
      id: string;
      tracking_token: string | null;
    }[];
    expect(rows.length).toBeGreaterThan(0);
    for (const r of rows) {
      expect(r.tracking_token).toBeTruthy();
      expect(r.tracking_token!.length).toBe(16);
    }
    // One token each, not one token shared by every row.
    expect(new Set(rows.map((r) => r.tracking_token)).size).toBe(rows.length);

    const index = db
      .prepare("SELECT name FROM sqlite_master WHERE type = 'index' AND name = 'jobs_tracking_token'")
      .get() as { name: string } | undefined;
    expect(index?.name).toBe('jobs_tracking_token');
  });

  it('is safe to run again', () => {
    const before = db.prepare('SELECT id, tracking_token FROM jobs ORDER BY id').all();
    expect(() => migrate(db)).not.toThrow();
    expect(db.prepare('SELECT id, tracking_token FROM jobs ORDER BY id').all()).toEqual(before);
  });
});
