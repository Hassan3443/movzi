/**
 * A stranger who knows a number must not be able to shut that number's owner out.
 *
 * The guessing budget is therefore per number AND per address: an attacker spends their
 * own address's allowance, and the owner keeps a full one from their own network. A
 * distributed attack can still spend the number's daily backstop, but that costs a short
 * cooldown rather than a lock until the window ends. Ops and admin numbers never take a
 * hard lock at all, because locking them is the most damaging version of this.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';

let app: FastifyInstance;

const PAIR = 3;
const DAY = 5;
const COOLDOWN = 2;
const OPS_DELAY = 1;
const OPS_PHONE = '+201000000001';

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

beforeAll(async () => {
  const { makeApp } = await import('./helpers.js');
  process.env.MOVZI_TRUST_PROXY = '1';
  process.env.MOVZI_OTP_MAX_ATTEMPTS = '10';
  process.env.MOVZI_OTP_REQUEST_PER_PHONE = '20';
  process.env.MOVZI_OTP_REQUEST_PER_IP = '200';
  process.env.MOVZI_OTP_VERIFY_PER_PHONE = String(PAIR);
  process.env.MOVZI_OTP_VERIFY_PER_IP = '100';
  process.env.MOVZI_OTP_VERIFY_PER_PHONE_DAY = String(DAY);
  process.env.MOVZI_OTP_COOLDOWN_SECONDS = String(COOLDOWN);
  process.env.MOVZI_OTP_OPS_DELAY_SECONDS = String(OPS_DELAY);
  const h = await makeApp();
  app = h.app;
});

afterAll(async () => {
  await app.close();
});

const requestCode = (phone: string, from: string) =>
  app.inject({
    method: 'POST',
    url: '/api/v1/auth/otp/request',
    headers: { 'x-forwarded-for': from },
    payload: { phone },
  });

const verify = (requestId: string, code: string, from: string) =>
  app.inject({
    method: 'POST',
    url: '/api/v1/auth/otp/verify',
    headers: { 'x-forwarded-for': from },
    payload: { requestId, code },
  });

const wrong = async (requestId: string, from: string) => verify(requestId, '000000', from);

describe('the guessing budget belongs to the address that spends it', () => {
  const phone = '+201000000071';
  const attacker = '203.0.113.1';
  const owner = '203.0.113.2';
  let requestId = '';

  it('lets one address burn its own allowance without touching another', async () => {
    requestId = (await requestCode(phone, attacker)).json().requestId;
    for (let i = 0; i < PAIR; i++) {
      expect((await wrong(requestId, attacker)).statusCode).toBe(401);
    }
    // The attacker is now out of budget...
    const blocked = await wrong(requestId, attacker);
    expect(blocked.statusCode).toBe(429);
    // ...and the owner, from another address, still gets a full allowance.
    expect((await wrong(requestId, owner)).statusCode).toBe(401);
    expect((await wrong(requestId, owner)).statusCode).toBe(401);
  });

  it('pauses the number briefly once the daily backstop is spent, not for the day', async () => {
    // Five wrong codes so far, which is the daily backstop in this test's settings.
    const paused = await wrong(requestId, '203.0.113.3');
    expect(paused.statusCode).toBe(429);
    expect(paused.json().error.code).toBe('rate_limited');
    expect(Number(paused.headers['retry-after'])).toBe(COOLDOWN);
  });

  it('lets the owner back in once the pause is over', async () => {
    await sleep(COOLDOWN * 1000 + 250);
    const fresh = await requestCode(phone, owner);
    expect(fresh.statusCode).toBe(200);
    const ok = await verify(fresh.json().requestId, fresh.json().devCode, owner);
    expect(ok.statusCode).toBe(200);
    expect(ok.json().token).toBeTruthy();
  });
});

describe('ops and admin numbers', () => {
  it('are paused for a moment that grows, and are never shut out', async () => {
    const attacker = '198.51.100.1';
    const other = '198.51.100.2';
    const first = await requestCode(OPS_PHONE, attacker);
    expect(first.statusCode).toBe(200);
    const requestId = first.json().requestId;

    for (let i = 0; i < PAIR; i++) {
      expect((await wrong(requestId, attacker)).statusCode).toBe(401);
    }
    const paused = await wrong(requestId, attacker);
    expect(paused.statusCode).toBe(429);
    expect(Number(paused.headers['retry-after'])).toBe(OPS_DELAY);

    await sleep(OPS_DELAY * 1000 + 250);
    // Spend the rest of the daily backstop from a second address: a normal number would be
    // in a cooldown now, an ops number is not.
    expect((await wrong(requestId, other)).statusCode).toBe(401);
    expect((await wrong(requestId, other)).statusCode).toBe(401);

    const fresh = await requestCode(OPS_PHONE, other);
    expect(fresh.statusCode).toBe(200);
    const ok = await verify(fresh.json().requestId, fresh.json().devCode, other);
    expect(ok.statusCode).toBe(200);
    expect(ok.json().user.role).toBe('ops');
  });
});

describe('the ops pause follows the address that earned it', () => {
  it('does not lock the operator out from their own address while a stranger is paused', async () => {
    const adminPhone = '+201000000002';
    const attacker = '198.51.100.21';
    const operator = '198.51.100.22';

    const asked = await requestCode(adminPhone, attacker);
    expect(asked.statusCode).toBe(200);
    const requestId = asked.json().requestId;
    for (let i = 0; i < PAIR; i++) {
      expect((await wrong(requestId, attacker)).statusCode).toBe(401);
    }
    const paused = await wrong(requestId, attacker);
    expect(paused.statusCode).toBe(429);

    // No sleep: the pause is live. It belongs to the attacker's address, so the operator's
    // own sign-in from their own network goes through.
    const fresh = await requestCode(adminPhone, operator);
    expect(fresh.statusCode).toBe(200);
    const ok = await verify(fresh.json().requestId, fresh.json().devCode, operator);
    expect(ok.statusCode).toBe(200);
    expect(ok.json().user.role).toBe('admin');
  });
});
