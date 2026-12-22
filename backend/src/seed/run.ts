import { openDb } from '../db/index.js';
import { config } from '../config.js';
import { seed } from './seed.js';
import { verifySeed } from './verify.js';
import { SEED_ACCOUNTS } from './data.js';

const db = openDb(config.dbPath);

/**
 * The seed DROPS every table. `seed:prod` used to run on every start of the Render
 * service, which is fine for a demo whose disk is wiped anyway and catastrophic for a
 * deployment that holds real moves (audit page 13). Two guards, both cheap:
 *
 *   1. MOVZI_DEMO=1 - only the demo service may run it at all.
 *   2. the database has to look like a seed database: every account in it is one the
 *      seed itself creates. A database with a single real sign-up is refused.
 *
 * Seeding a fresh database is unaffected: there is nothing to lose.
 */
function assertSafeToSeed(): void {
  if (!config.demo) {
    throw new Error(
      'seed:prod refuses to run without MOVZI_DEMO=1. The seed drops every table; a ' +
        'deployment that holds real moves must not run it. See docs/DEPLOY.md.',
    );
  }
  const table = db
    .prepare("SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'users'")
    .get() as { name: string } | undefined;
  if (!table) return; // a fresh file: nothing to lose
  const seeded = new Set(SEED_ACCOUNTS.map((a) => a.phone));
  const strangers = (db.prepare('SELECT phone FROM users').all() as { phone: string }[]).filter(
    (row) => !seeded.has(row.phone),
  );
  if (strangers.length) {
    throw new Error(
      `seed:prod refuses to run: this database holds ${strangers.length} account(s) the seed ` +
        'does not create, so it is not a demo database. Point MOVZI_DB at a demo database, or ' +
        'seed a separate one. See docs/DEPLOY.md.',
    );
  }
}

try {
  const existing = db.prepare("SELECT 1 FROM sqlite_master WHERE type='table' AND name='users'").get();
  if (config.demo && process.argv.includes('--if-empty') && existing) {
    console.log('Existing demo schema found. Skipping destructive seed.');
  } else {
    assertSafeToSeed();
    seed(db);
    const summary = verifySeed(db);
    // eslint-disable-next-line no-console
    console.log('MOVZI seed complete.\n');
    console.table(summary);
    console.log('\nDemo accounts (one tap in the web app, or OTP on any phone):');
    for (const a of SEED_ACCOUNTS) console.log(`  ${a.role.padEnd(7)} ${a.phone}  ${a.name}`);
    console.log('\nAll numbers above are checked against the jobs table by verifySeed().');
  }
} catch (err) {
  // eslint-disable-next-line no-console
  console.error(err instanceof Error ? err.message : err);
  process.exitCode = 1;
} finally {
  db.close();
}
