/**
 * A request refused on one budget must not spend another. The limiter used to take as it
 * went, so a client blocked on its per-address budget still burned a per-phone allowance,
 * which is the budget that protects a number's owner.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { makeApp } from './helpers.js';

// helpers opens these wide for the rest of the suite; this file wants them tight, and sets
// them after that import so they win. Config is read when makeApp builds the app.
process.env.MOVZI_TRUST_PROXY = '1';
process.env.MOVZI_OTP_REQUEST_PER_PHONE = '1';
process.env.MOVZI_OTP_REQUEST_PER_IP = '1';

let app: FastifyInstance;

beforeAll(async () => {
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

describe('the limiter spends nothing when it refuses', () => {
  it('leaves the per-phone allowance alone when the per-address budget is gone', async () => {
    const blockedAddress = '203.0.113.50';
    const otherAddress = '203.0.113.51';
    const spentPhone = '+201000000081';
    const freshPhone = '+201000000082';

    // Uses up the address's only request and the first phone's only request.
    expect((await requestCode(spentPhone, blockedAddress)).statusCode).toBe(200);

    // Refused on the address, and it must not charge the second phone for the attempt.
    const refused = await requestCode(freshPhone, blockedAddress);
    expect(refused.statusCode).toBe(429);
    expect(refused.json().error.code).toBe('rate_limited');

    // From another address the second phone still has its full allowance.
    const allowed = await requestCode(freshPhone, otherAddress);
    expect(allowed.statusCode).toBe(200);
    expect(allowed.json().requestId).toBeTruthy();
  });
});

describe('enforceLimit itself', () => {
  it('peeks every budget before spending any', async () => {
    const { enforceLimit, peek, resetRateLimits, take } = await import('../src/lib/rateLimit.js');
    resetRateLimits();
    const reply = { header: () => reply } as never;

    take('budget:phone', 2, 60); // 1 of 2 spent
    take('budget:ip', 1, 60); // the address budget is now spent
    expect(() =>
      enforceLimit(reply, [
        ['budget:phone', 2, 60],
        ['budget:ip', 1, 60],
      ]),
    ).toThrow();
    // The phone budget was not touched by the refusal.
    expect(peek('budget:phone', 2, 60)).toBe(0);
    // A request that passes spends every budget in the list.
    enforceLimit(reply, [
      ['budget:phone2', 2, 60],
      ['budget:ip2', 1, 60],
    ]);
    expect(peek('budget:phone2', 1, 60)).toBeGreaterThan(0);
    resetRateLimits();
  });
});
