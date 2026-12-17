/**
 * MOVZI_DEV=1 also allows any localhost or 127.0.0.1 port, because `flutter run -d chrome`
 * serves the app on a random one. That allowance must not exist without dev mode, which is
 * what cors.test.ts checks.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { makeApp } from './helpers.js';

process.env.MOVZI_DEV = '1';
process.env.MOVZI_CORS_ORIGINS = '';

let app: FastifyInstance;

beforeAll(async () => {
  app = (await makeApp()).app;
});

afterAll(async () => {
  await app.close();
});

const get = (origin: string) =>
  app.inject({ method: 'GET', url: '/api/v1/zones', headers: { origin } });

const preflight = (origin: string) =>
  app.inject({
    method: 'OPTIONS',
    url: '/api/v1/jobs',
    headers: { origin, 'access-control-request-method': 'POST' },
  });

describe('development', () => {
  it('allows any localhost or 127.0.0.1 port', async () => {
    for (const origin of ['http://localhost:54321', 'http://127.0.0.1:8080']) {
      expect((await get(origin)).headers['access-control-allow-origin']).toBe(origin);
      expect((await preflight(origin)).statusCode).toBe(204);
    }
  });

  it('still refuses a remote origin, dev mode or not', async () => {
    expect((await get('https://evil.example')).headers['access-control-allow-origin']).toBeUndefined();
    expect((await preflight('https://evil.example')).statusCode).toBe(403);
    // localhost is the allowance, not "anything that mentions localhost".
    expect((await get('https://localhost:3000')).headers['access-control-allow-origin']).toBeUndefined();
    expect((await get('http://localhost.evil.test')).headers['access-control-allow-origin']).toBeUndefined();
  });
});
