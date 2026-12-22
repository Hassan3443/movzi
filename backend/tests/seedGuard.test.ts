import { describe, expect, it } from 'vitest';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { openDb, migrate } from '../src/db/index.js';

/**
 * Audit page 13: the deploy ran `seed:prod` on every start, and the seed drops every
 * table. A real deployment would have wiped itself on its first restart. The seed now
 * refuses to run against a database that is not a demo database.
 */
const run = (dbPath: string, env: Record<string, string>) =>
  spawnSync(process.execPath, ['--import', 'tsx', 'src/seed/run.ts'], {
    cwd: path.resolve(__dirname, '..'),
    env: { ...process.env, MOVZI_DB: dbPath, MOVZI_UPLOADS: path.join(os.tmpdir(), 'movzi-guard'), ...env },
    encoding: 'utf8',
  });

describe('the seed will not wipe a database that is not a demo', () => {
  it('refuses without MOVZI_DEMO=1', () => {
    const dbPath = path.join(os.tmpdir(), `movzi-guard-${process.pid}-${Math.random()}.db`);
    const result = run(dbPath, { MOVZI_DEMO: '' });
    expect(result.status).not.toBe(0);
    expect(`${result.stdout}${result.stderr}`).toContain('MOVZI_DEMO=1');
  });

  it('refuses a database that holds an account the seed does not create', () => {
    const dbPath = path.join(os.tmpdir(), `movzi-guard-real-${process.pid}-${Math.random()}.db`);
    const db = openDb(dbPath);
    migrate(db);
    db.prepare("INSERT INTO users (id, phone, name, role, created_at) VALUES ('u1', '+201999999999', 'Real Customer', 'shipper', ?)").run(
      new Date().toISOString(),
    );
    db.close();
    const result = run(dbPath, { MOVZI_DEMO: '1' });
    expect(result.status).not.toBe(0);
    expect(`${result.stdout}${result.stderr}`).toContain('not a demo database');
    // And the account is still there.
    const after = openDb(dbPath);
    const rows = after.prepare('SELECT count(*) AS n FROM users').get() as { n: number };
    expect(rows.n).toBe(1);
    after.close();
  });

  it('seeds a fresh demo database', () => {
    const dbPath = path.join(os.tmpdir(), `movzi-guard-fresh-${process.pid}-${Math.random()}.db`);
    const result = run(dbPath, { MOVZI_DEMO: '1' });
    expect(result.status).toBe(0);
    expect(result.stdout).toContain('MOVZI seed complete');
  });
});
