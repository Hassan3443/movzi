/**
 * The 15-minute windows alone still allow roughly a thousand guesses a day, which is a
 * real chance against a six-digit code. This pins the daily ceiling on a phone, and that
 * a fresh code does not lift it.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';

let app: FastifyInstance;
const DAY_LIMIT = 4;

beforeAll(async () => {
  const { makeApp } = await import('./helpers.js');
  process.env.MOVZI_OTP_MAX_ATTEMPTS = '10';
  process.env.MOVZI_OTP_REQUEST_PER_PHONE = '10';
  process.env.MOVZI_OTP_REQUEST_PER_IP = '100';
  process.env.MOVZI_OTP_VERIFY_PER_PHONE = '100';
  process.env.MOVZI_OTP_VERIFY_PER_IP = '100';
  process.env.MOVZI_OTP_VERIFY_PER_PHONE_DAY = String(DAY_LIMIT);
  const h = await makeApp({ seed: false });
  app = h.app;
});

afterAll(async () => {
  await app.close();
});

const requestCode = (phone: string) =>
  app.inject({ method: 'POST', url: '/api/v1/auth/otp/request', payload: { phone } });

const verify = (requestId: string, code: string) =>
  app.inject({ method: 'POST', url: '/api/v1/auth/otp/verify', payload: { requestId, code } });

describe('daily OTP ceiling', () => {
  it('stops a phone after the daily budget of wrong codes, across codes', async () => {
    const phone = '+201000000091';
    const first = await requestCode(phone);
    expect(first.statusCode).toBe(200);

    for (let i = 0; i < DAY_LIMIT; i++) {
      const res = await verify(first.json().requestId, '000000');
      expect(res.statusCode).toBe(401);
    }

    const blocked = await verify(first.json().requestId, '000000');
    expect(blocked.statusCode).toBe(429);
    expect(blocked.json().error.code).toBe('rate_limited');
    // A day-long window, not the fifteen-minute one.
    expect(Number(blocked.headers['retry-after'])).toBeGreaterThan(3600);

    // A new code for the same phone does not reopen guessing.
    const second = await requestCode(phone);
    expect(second.statusCode).toBe(200);
    const afterNewCode = await verify(second.json().requestId, '000000');
    expect(afterNewCode.statusCode).toBe(429);
    expect(afterNewCode.json().error.code).toBe('rate_limited');
  });

  it('does not spend the daily budget on a successful sign-in', async () => {
    const phone = '+201000000092';
    for (let i = 0; i < 3; i++) {
      const req = await requestCode(phone);
      const ok = await verify(req.json().requestId, req.json().devCode);
      expect(ok.statusCode).toBe(200);
    }
    // Three sign-ins later the phone still has its full budget of wrong guesses.
    const req = await requestCode(phone);
    for (let i = 0; i < DAY_LIMIT; i++) {
      const res = await verify(req.json().requestId, '000000');
      expect(res.statusCode).toBe(401);
    }
    const blocked = await verify(req.json().requestId, '000000');
    expect(blocked.statusCode).toBe(429);
  });
});
