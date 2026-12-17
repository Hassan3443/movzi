/**
 * The OTP routes are the only way into the product without a session, so these tests
 * pin the budgets that keep a code from being guessed: a wrong-code cap per request,
 * and per-phone and per-IP windows that a new code does not reset.
 */
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';

let app: FastifyInstance;
let reset: () => void;

const LIMITS = {
  attempts: 3,
  requestPerPhone: 2,
  requestPerIp: 4,
  verifyPerPhone: 6,
  verifyPerIp: 14,
  verifyPerPhoneDay: 100,
};

beforeAll(async () => {
  // helpers.ts opens these budgets wide for the rest of the suite; tighten them here,
  // before the first import of config.js reads them.
  const { makeApp } = await import('./helpers.js');
  process.env.MOVZI_OTP_MAX_ATTEMPTS = String(LIMITS.attempts);
  process.env.MOVZI_OTP_REQUEST_PER_PHONE = String(LIMITS.requestPerPhone);
  process.env.MOVZI_OTP_REQUEST_PER_IP = String(LIMITS.requestPerIp);
  process.env.MOVZI_OTP_VERIFY_PER_PHONE = String(LIMITS.verifyPerPhone);
  process.env.MOVZI_OTP_VERIFY_PER_IP = String(LIMITS.verifyPerIp);
  process.env.MOVZI_OTP_VERIFY_PER_PHONE_DAY = String(LIMITS.verifyPerPhoneDay);
  const rl = await import('../src/lib/rateLimit.js');
  reset = rl.resetRateLimits;
  const h = await makeApp({ seed: false });
  app = h.app;
});

afterAll(async () => {
  await app.close();
});

beforeEach(() => reset());

const requestCode = (phone: string) =>
  app.inject({ method: 'POST', url: '/api/v1/auth/otp/request', payload: { phone } });

const verify = (requestId: string, code: string) =>
  app.inject({ method: 'POST', url: '/api/v1/auth/otp/verify', payload: { requestId, code } });

describe('OTP guessing', () => {
  it('locks one request after the wrong-code cap, even for the right code', async () => {
    const phone = '+201000000061';
    const req = await requestCode(phone);
    expect(req.statusCode).toBe(200);
    const { requestId, devCode } = req.json();

    for (let i = 0; i < LIMITS.attempts; i++) {
      const res = await verify(requestId, '000000');
      expect(res.statusCode).toBe(401);
      expect(res.json().error.code).toBe('otp_invalid');
    }

    const overCap = await verify(requestId, '000000');
    expect(overCap.statusCode).toBe(429);
    expect(overCap.json().error.code).toBe('otp_locked');

    // The request is spent: the real code no longer opens it.
    const rightCode = await verify(requestId, devCode);
    expect(rightCode.statusCode).toBe(429);
    expect(rightCode.json().error.code).toBe('otp_locked');
  });

  it('does not hand back a fresh budget when the phone asks for a new code', async () => {
    const phone = '+201000000062';
    let guesses = 0;
    let blocked: Awaited<ReturnType<typeof verify>> | null = null;

    for (let round = 0; round < LIMITS.requestPerPhone && !blocked; round++) {
      const req = await requestCode(phone);
      expect(req.statusCode).toBe(200);
      for (let i = 0; i < LIMITS.attempts + 1 && !blocked; i++) {
        const res = await verify(req.json().requestId, '000000');
        if (res.statusCode === 429 && res.json().error.code === 'rate_limited') blocked = res;
        else if (res.statusCode === 401) guesses += 1; // only a wrong code spends a budget
      }
    }

    expect(blocked).not.toBeNull();
    expect(blocked!.headers['retry-after']).toBeDefined();
    // Six wrong guesses across two codes in total, not a fresh budget for each code.
    expect(guesses).toBe(LIMITS.verifyPerPhone);

    // And the phone cannot keep generating codes to work around it.
    const third = await requestCode(phone);
    expect(third.statusCode).toBe(429);
    expect(third.json().error.code).toBe('rate_limited');
  });

  it('caps code requests per IP so one client cannot rotate phones', async () => {
    for (let i = 0; i < LIMITS.requestPerIp; i++) {
      const res = await requestCode(`+20100000008${i}`);
      expect(res.statusCode).toBe(200);
    }
    const overLimit = await requestCode('+201000000089');
    expect(overLimit.statusCode).toBe(429);
    expect(overLimit.json().error.code).toBe('rate_limited');
    expect(overLimit.headers['retry-after']).toBeDefined();
  });

  it('still signs in the right code after a single mistake', async () => {
    const phone = '+201000000063';
    const req = await requestCode(phone);
    const { requestId, devCode } = req.json();

    const wrong = await verify(requestId, '000000');
    expect(wrong.statusCode).toBe(401);
    expect(wrong.json().error.message).toContain('2 attempts left');

    const ok = await verify(requestId, devCode);
    expect(ok.statusCode).toBe(200);
    expect(ok.json().token).toBeTruthy();
    expect(ok.json().user.phone).toBe(phone);
  });
});
