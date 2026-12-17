/**
 * Ops dispatching by hand used to skip the commission-cap check that a driver meets when
 * they accept an offer themselves, so the one route that can hand out work bypassed the
 * rule that stops a driver in debt from taking more.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { OPS_PHONE, SHIPPER_PHONE, auth, login, makeApp, makeJob, type Harness } from './helpers.js';
import { commissionOwedFor, walletFor } from '../src/domain/ledger.js';

let h: Harness;
let shipper: string;
let ops: string;

const DRIVER_ID = 'usr_drv_mahmoud'; // V1, approved

beforeAll(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  ops = await login(h.app, OPS_PHONE);
});

afterAll(async () => {
  await h.app.close();
});

const assign = (jobId: string, driverId: string) =>
  h.app.inject({
    method: 'POST',
    url: `/api/v1/ops/jobs/${jobId}/assign`,
    headers: auth(ops),
    payload: { driverId },
  });

describe('ops dispatch meets the same rules as accepting', () => {
  it('refuses a driver whose cash commission is over the cap', async () => {
    const { job } = await makeJob(h.app, shipper, {});
    expect(job.vehicle.code).toBe('V1');
    const cap = walletFor(h.db, DRIVER_ID).commissionCap;
    const owed = commissionOwedFor(h.db, DRIVER_ID);
    h.db
      .prepare(
        `INSERT INTO ledger_entries (id, job_id, driver_id, kind, amount, channel, status, note, created_at, settled_at)
         VALUES ('led_dispatch_cap', NULL, ?, 'cash_commission_owed', ?, 'cash', 'pending', 'test debt', ?, NULL)`,
      )
      .run(DRIVER_ID, cap - owed + 500, new Date().toISOString());

    const refused = await assign(job.id, DRIVER_ID);
    expect(refused.statusCode).toBe(409);
    expect(refused.json().error.code).toBe('commission_cap_reached');
    const still = h.db.prepare('SELECT driver_id, status FROM jobs WHERE id = ?').get(job.id) as {
      driver_id: string | null;
      status: string;
    };
    expect(still.driver_id).toBeNull();
    expect(still.status).toBe('requested');

    h.db.prepare("DELETE FROM ledger_entries WHERE id = 'led_dispatch_cap'").run();
    const allowed = await assign(job.id, DRIVER_ID);
    expect(allowed.statusCode).toBe(200);
    expect(allowed.json().driverId).toBe(DRIVER_ID);
  });

  it('still refuses a driver whose class does not match', async () => {
    const { job } = await makeJob(h.app, shipper, { items: [{ category: 'stock', quantity: 400 }] });
    expect(job.vehicle.code).toBe('V3');
    const refused = await assign(job.id, DRIVER_ID);
    expect(refused.statusCode).toBe(409);
    expect(refused.json().error.message).toContain('V3');
  });
});
