import { expect, it } from 'vitest';
import { openDb, migrate } from '../src/db/index.js';
import { commissionOwedFor, recordRemittance } from '../src/domain/ledger.js';

it('preserves partial debt, rolls back overpayment and accepts the remainder', () => {
  const db = openDb(':memory:');
  try {
    migrate(db);
    db.exec('PRAGMA foreign_keys=OFF');
    db.exec(`INSERT INTO ledger_entries (id,job_id,driver_id,kind,amount,channel,status,created_at)
      VALUES ('original','move','driver','cash_commission_owed',500,'cash','pending','2026-01-01')`);
    expect(recordRemittance(db, 'driver', 100).remainingOwed).toBe(400);
    expect(() => recordRemittance(db, 'driver', 401)).toThrow(RangeError);
    expect(commissionOwedFor(db, 'driver')).toBe(400);
    expect(recordRemittance(db, 'driver', 400).remainingOwed).toBe(0);
    expect(db.prepare("SELECT SUM(amount) AS total FROM ledger_entries WHERE job_id='move' AND status='settled'").get()).toEqual({ total: 500 });
  } finally {
    db.close();
  }
});
