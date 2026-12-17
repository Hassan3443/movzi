/**
 * PRODUCT §3: commission a driver owes in cash is recovered from the next digital payout.
 * The wallet used to settle payouts in full and leave the debt standing, so a driver could
 * keep earning into the wallet while the platform's cash commission never came back.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import {
  DRIVER_PHONE,
  SHIPPER_PHONE,
  auth,
  capturePickupCondition,
  login,
  makeApp,
  makeJob,
  multipart,
  pngBuffer,
  type Harness,
} from './helpers.js';
import { commissionOwedFor, settleDuePayouts, walletFor } from '../src/domain/ledger.js';

let h: Harness;
let shipper: string;
let driver: string;
let png: Buffer;

const DRIVER_ID = 'usr_drv_mahmoud';

beforeAll(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  driver = await login(h.app, DRIVER_PHONE);
  png = await pngBuffer();
});

afterAll(async () => {
  await h.app.close();
});

const advance = (id: string, to: string) =>
  h.app.inject({ method: 'POST', url: `/api/v1/jobs/${id}/advance`, headers: auth(driver), payload: { to } });

/** A completed online job: its payout is a pending wallet row the settlement will pick up. */
async function completedOnlineJob() {
  const { job } = await makeJob(h.app, shipper, { paymentMethod: 'online' });
  await h.app.inject({ method: 'POST', url: `/api/v1/jobs/${job.id}/accept`, headers: auth(driver) });
  for (const to of ['en_route_pickup', 'at_pickup']) expect((await advance(job.id, to)).statusCode).toBe(200);
  expect((await capturePickupCondition(h.app, driver, job.id, png)).statusCode).toBe(200);
  for (const to of ['loaded', 'in_transit', 'at_dropoff']) expect((await advance(job.id, to)).statusCode).toBe(200);
  const view = await h.app.inject({ method: 'GET', url: `/api/v1/jobs/${job.id}`, headers: auth(shipper) });
  await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/pod/otp`,
    headers: auth(driver),
    payload: { code: view.json().podOtp },
  });
  const body = multipart({ lat: String(view.json().dropoff.lat), lng: String(view.json().dropoff.lng) }, [
    { field: 'photos', filename: 'p.png', mime: 'image/png', data: png },
    { field: 'signature', filename: 's.png', mime: 'image/png', data: png },
  ]);
  const res = await h.app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${job.id}/pod`,
    headers: { ...auth(driver), ...body.headers },
    payload: body.payload,
  });
  expect(res.statusCode).toBe(200);
  return res.json().job;
}

/** A cash job's unpaid commission, written the way writeJobLedger writes it. */
function cashDebt(amount: number, id: string) {
  h.db
    .prepare(
      `INSERT INTO ledger_entries (id, job_id, driver_id, kind, amount, channel, status, note, created_at, settled_at)
       VALUES (?, NULL, ?, 'cash_commission_owed', ?, 'cash', 'pending', 'test cash commission', ?, NULL)`,
    )
    .run(id, DRIVER_ID, amount, new Date(Date.now() - 86_400_000).toISOString());
}

describe('commission owed is recovered from the next wallet payout', () => {
  it('lands the payout net of the debt and settles the debt once', async () => {
    const job = await completedOnlineJob();
    const owedBefore = commissionOwedFor(h.db, DRIVER_ID);
    cashDebt(60, 'led_debt_small');
    const before = walletFor(h.db, DRIVER_ID);
    expect(commissionOwedFor(h.db, DRIVER_ID)).toBe(owedBefore + 60);

    // The payout window is over as far as this call is concerned.
    const credited = settleDuePayouts(h.db, DRIVER_ID, 0);

    const after = walletFor(h.db, DRIVER_ID);
    expect(commissionOwedFor(h.db, DRIVER_ID)).toBe(owedBefore);
    expect(after.balance - before.balance).toBe(credited);
    // The payout was worth more than the debt, so the debt is what was taken.
    expect(credited).toBe(job.pricing.driverPayout - 60);
    expect(after.balance - before.balance).toBe(job.pricing.driverPayout - 60);

    const deduction = h.db
      .prepare("SELECT amount, channel, status FROM ledger_entries WHERE driver_id = ? AND kind = 'deduction'")
      .get(DRIVER_ID) as { amount: number; channel: string; status: string } | undefined;
    expect(deduction).toEqual({ amount: 60, channel: 'wallet', status: 'settled' });

    // Settling again takes nothing more: the debt is gone and the payout is settled.
    const again = settleDuePayouts(h.db, DRIVER_ID, 0);
    expect(again).toBe(0);
    expect(commissionOwedFor(h.db, DRIVER_ID)).toBe(owedBefore);
  });

  it('never takes more than the payout is worth', async () => {
    const job = await completedOnlineJob();
    cashDebt(1_000_000, 'led_debt_huge');
    const before = walletFor(h.db, DRIVER_ID);

    const credited = settleDuePayouts(h.db, DRIVER_ID, 0);

    // A debt bigger than the payout stays where it is: no negative wallet, no partial row.
    expect(credited).toBe(job.pricing.driverPayout);
    expect(walletFor(h.db, DRIVER_ID).balance - before.balance).toBe(job.pricing.driverPayout);
    expect(commissionOwedFor(h.db, DRIVER_ID)).toBeGreaterThanOrEqual(1_000_000);
    h.db.prepare("DELETE FROM ledger_entries WHERE id = 'led_debt_huge'").run();
  });
});
