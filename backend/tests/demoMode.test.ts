/**
 * The demo switcher must not offer an account the demo sign-in refuses: with the ops card
 * on the landing page, a visitor clicked it and got a 403 toast.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';

let app: FastifyInstance;

beforeAll(async () => {
  const { makeApp } = await import('./helpers.js');
  process.env.MOVZI_DEMO = '1';
  const h = await makeApp();
  app = h.app;
});

afterAll(async () => {
  await app.close();
});

describe('demo mode', () => {
  it('lists only the accounts the demo sign-in can open', async () => {
    const res = await app.inject({ method: 'GET', url: '/api/v1/demo/accounts' });
    expect(res.statusCode).toBe(200);
    const accounts = res.json() as { role: string; phone: string }[];
    expect(accounts.length).toBeGreaterThan(0);
    expect(accounts.some((a) => a.role === 'ops' || a.role === 'admin')).toBe(false);
    expect(accounts.some((a) => a.role === 'shipper')).toBe(true);
    expect(accounts.some((a) => a.role === 'driver')).toBe(true);
  });

  it('still refuses to mint an ops session', async () => {
    const res = await app.inject({
      method: 'POST',
      url: '/api/v1/demo/session',
      payload: { phone: '+201000000001' },
    });
    expect(res.statusCode).toBe(403);
  });
});
