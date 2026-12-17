import { openDb } from '../db/index.js';
import { config } from '../config.js';
import { seed } from './seed.js';
import { verifySeed } from './verify.js';
import { SEED_ACCOUNTS } from './data.js';

const db = openDb(config.dbPath);
try {
  seed(db);
  const summary = verifySeed(db);
  // eslint-disable-next-line no-console
  console.log('MOVZI seed complete.\n');
  console.table(summary);
  console.log('\nDemo accounts (one tap in the web app, or OTP on any phone):');
  for (const a of SEED_ACCOUNTS) console.log(`  ${a.role.padEnd(7)} ${a.phone}  ${a.name}`);
  console.log('\nAll numbers above are checked against the jobs table by verifySeed().');
} catch (err) {
  // eslint-disable-next-line no-console
  console.error(err instanceof Error ? err.message : err);
  process.exitCode = 1;
} finally {
  db.close();
}
