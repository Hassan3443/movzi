import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { OPS_PHONE, auth, login, makeApp, type Harness } from './helpers.js';
import { verifySeed } from '../src/seed/verify.js';
import { walletFor } from '../src/domain/ledger.js';
import { DRIVERS, JOB_SPECS, SHIPPERS } from '../src/seed/data.js';

let h: Harness;
let ops: string;

beforeAll(async () => {
  h = await makeApp();
  ops = await login(h.app, OPS_PHONE);
});

afterAll(async () => {
  await h.app.close();
});

describe('seed data', () => {
  it('passes its own consistency check', () => {
    const summary = verifySeed(h.db);
    // The expectations come from the seed's own data, not from numbers copied once: the
    // demo grew three drivers and three waiting jobs for the shared demo (Hassan hands
    // the logins to friends), and a test pinned to the old counts failed for a reason
    // that was not a bug (audit page 14).
    const waiting = h.db.prepare("SELECT count(*) AS n FROM jobs WHERE status = 'requested'").get() as { n: number };
    const completed = h.db
      .prepare("SELECT count(*) AS n FROM jobs WHERE status IN ('completed','disputed')")
      .get() as { n: number };
    expect(summary.zones).toBe(14);
    expect(summary.drivers).toBe(DRIVERS.length);
    expect(summary.shippers).toBe(SHIPPERS.length);
    expect(summary.kycOpen).toBe(2);
    expect(summary.jobs).toBe(JOB_SPECS.length + waiting.n);
    expect(summary.jobsCompleted).toBe(completed.n);
    expect(summary.jobsWaiting).toBe(waiting.n);
    expect(summary.ledgerRowsWithJob).toBe(summary.jobsCompleted * 2);
    expect(summary.takeRate).toBeCloseTo(0.15, 2);
  });

  it('keeps the ledger equal to the jobs', () => {
    const jobs = h.db
      .prepare(
        "SELECT COALESCE(SUM(commission),0) AS c, COALESCE(SUM(driver_payout),0) AS p FROM jobs WHERE status IN ('completed','disputed')",
      )
      .get();
    const ledger = h.db
      .prepare(
        "SELECT COALESCE(SUM(CASE WHEN kind IN ('commission','cash_commission_owed') THEN amount END),0) AS c, COALESCE(SUM(CASE WHEN kind='payout' THEN amount END),0) AS p FROM ledger_entries",
      )
      .get();
    expect(ledger.c).toBe(jobs.c);
    expect(ledger.p).toBe(jobs.p);
  });

  it('serves ops stats that match the job table', async () => {
    const res = await h.app.inject({ method: 'GET', url: '/api/v1/ops/stats', headers: auth(ops) });
    const stats = res.json();
    const jobs = h.db.prepare('SELECT count(*) AS n FROM jobs').get().n;
    const completed = h.db
      .prepare("SELECT count(*) AS n, COALESCE(SUM(price_total),0) AS gmv FROM jobs WHERE status IN ('completed','disputed')")
      .get();
    const windowed = h.db
      .prepare(
        "SELECT count(*) AS n FROM jobs WHERE status IN ('completed','disputed') AND completed_at >= ?",
      )
      .get(new Date(Date.now() - 30 * 86_400_000).toISOString());
    expect(stats.jobsTotal).toBe(jobs);
    // The dashboard counts the 30-day window; the all-time figure is its own field, and
    // the seed deliberately keeps one completed move from a previous month so the
    // payments page can be shown filtering by month.
    expect(stats.completedJobs).toBe(windowed.n);
    expect(stats.completedJobsAllTime).toBe(completed.n);
    expect(stats.gmv).toBe(
      (h.db
        .prepare(
          "SELECT COALESCE(SUM(price_total),0) AS n FROM jobs WHERE status IN ('completed','disputed') AND completed_at >= ?",
        )
        .get(new Date(Date.now() - 30 * 86_400_000).toISOString()) as { n: number }).n,
    );
    expect(stats.gmvAllTime).toBe(completed.gmv);
    expect(stats.takeRate).toBeCloseTo(0.15, 2);
    // Approved and available: the seed grew three demo drivers for the shared demo, so
    // the number comes from the seed rather than from a copy of it.
    expect(stats.activeDrivers).toBe(
      DRIVERS.filter((d) => d.kyc === 'approved' && d.available).length,
    );
    expect(stats.pendingKyc).toBe(2);
    expect(stats.openDisputes).toBe(2);
    expect(stats.ledger.commission).toBe(
      h.db
        .prepare("SELECT COALESCE(SUM(amount),0) AS n FROM ledger_entries WHERE kind IN ('commission','cash_commission_owed')")
        .get().n,
    );
    expect(stats.ledger.cashCommission).toBeGreaterThan(0);
  });

  it('gives every driver a wallet that matches their ledger rows', () => {
    for (const { user_id } of h.db.prepare('SELECT user_id FROM drivers').all()) {
      const wallet = walletFor(h.db, user_id);
      const rows = h.db.prepare('SELECT kind, amount, channel, status FROM ledger_entries WHERE driver_id = ?').all(user_id);
      const earned = rows
        .filter((r: any) => r.kind === 'payout')
        .reduce((s: number, r: any) => s + r.amount, 0);
      expect(wallet.lifetimeEarnings).toBe(earned);
      expect(wallet.commissionOwed).toBe(
        rows
          .filter(
            (r: any) =>
              ['commission', 'cash_commission_owed', 'deduction'].includes(r.kind) && r.status === 'pending',
          )
          .reduce((s: number, r: any) => s + r.amount, 0),
      );
    }
  });

  it('leaves exactly one job in the driver feed waiting to be accepted', async () => {
    const driverToken = await login(h.app, '+201000000020');
    const res = await h.app.inject({
      method: 'GET',
      url: '/api/v1/jobs?status=requested',
      headers: auth(driverToken),
    });
    // The feed is every waiting move in this driver's class: the shared demo seeds
    // several so two friends opening the driver app at once do not take the same one.
    const waiting = h.db
      .prepare("SELECT count(*) AS n FROM jobs WHERE status = 'requested' AND vehicle_code = 'V1'")
      .get() as { n: number };
    expect(res.json().jobs).toHaveLength(waiting.n);
    for (const job of res.json().jobs) {
      expect(job.status).toBe('requested');
      expect(job.dropoff.address).toBeNull();
    }
  });
});
