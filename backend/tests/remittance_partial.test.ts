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
    expect(recordRemittance(db, 'driver', 100)).toMatchObject({remainingOwed: 400, settledRows: 1});
    expect(() => recordRemittance(db, 'driver', 401)).toThrow(RangeError);
    expect(commissionOwedFor(db, 'driver')).toBe(400);
    expect(recordRemittance(db, 'driver', 400).remainingOwed).toBe(0);
    expect(db.prepare("SELECT SUM(amount) AS total FROM ledger_entries WHERE job_id='move' AND status='settled'").get()).toEqual({ total: 500 });
    db.exec(`INSERT INTO ledger_entries (id,job_id,driver_id,kind,amount,channel,status,created_at)
      VALUES ('second','b','driver','cash_commission_owed',200,'cash','pending','2026-01-02'),
             ('third','c','driver','cash_commission_owed',300,'cash','pending','2026-01-03')`);
    expect(() => recordRemittance(db, 'driver', 501)).toThrow(RangeError);
    expect(commissionOwedFor(db, 'driver')).toBe(500);
    expect(recordRemittance(db, 'driver', 250)).toMatchObject({settledRows: 2, remainingOwed: 250});
    expect(db.prepare("SELECT amount FROM ledger_entries WHERE id='third'").get()).toEqual({amount: 250});
    expect(() => recordRemittance(db, 'driver', 0.5)).toThrow(RangeError);
    expect(commissionOwedFor(db, 'driver')).toBe(250);
  } finally {
    db.close();
  }
});
