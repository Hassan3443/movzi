/**
 * The browser app is served from a different origin than the API, so it needs CORS. The
 * rules that matter: nothing is allowed unless it is configured, the origin is echoed and
 * never wildcarded, and a preflight is answered before authentication can reject it (a
 * preflight carries no Authorization header).
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { makeApp } from './helpers.js';

// helpers turns dev mode on for the whole suite; a deployment does not, and this file is
// about the deployed rules. Config is read once, so it is set here, after that import.
// The development allowance has its own file, corsDev.test.ts.
process.env.MOVZI_DEV = '0';
process.env.MOVZI_CORS_ORIGINS = 'https://app.movzi.example, https://admin.movzi.example';

let app: FastifyInstance;

beforeAll(async () => {
  app = (await makeApp()).app;
});

afterAll(async () => {
  await app.close();
});

const preflight = (target: FastifyInstance, origin: string, path = '/api/v1/jobs') =>
  target.inject({
    method: 'OPTIONS',
    url: path,
    headers: {
      origin,
      'access-control-request-method': 'POST',
      'access-control-request-headers': 'authorization,content-type,idempotency-key',
    },
  });

const get = (target: FastifyInstance, origin: string) =>
  target.inject({ method: 'GET', url: '/api/v1/zones', headers: { origin } });

describe('a configured origin', () => {
  it('gets the header on a real request, echoed and never wildcarded', async () => {
    const res = await get(app, 'https://app.movzi.example');
    expect(res.statusCode).toBe(200);
    expect(res.headers['access-control-allow-origin']).toBe('https://app.movzi.example');
    expect(res.headers['vary']).toContain('Origin');
  });

  it('gets a preflight answer before authentication runs', async () => {
    const res = await preflight(app, 'https://app.movzi.example');
    expect(res.statusCode).toBe(204);
    expect(res.headers['access-control-allow-origin']).toBe('https://app.movzi.example');
    expect(String(res.headers['access-control-allow-headers'])).toContain('authorization');
    expect(String(res.headers['access-control-allow-methods'])).toContain('POST');
    expect(Number(res.headers['access-control-max-age'])).toBeGreaterThan(0);
  });
});

describe('an origin that is not configured', () => {
  it('gets no CORS header at all', async () => {
    const res = await get(app, 'https://evil.example');
    expect(res.statusCode).toBe(200);
    expect(res.headers['access-control-allow-origin']).toBeUndefined();
  });

  it('is refused its preflight', async () => {
    const res = await preflight(app, 'https://evil.example');
    expect(res.statusCode).toBe(403);
    expect(res.headers['access-control-allow-origin']).toBeUndefined();
    expect(res.json().error.code).toBe('forbidden');
  });

  it('is not let in by a lookalike host or a different scheme', async () => {
    for (const origin of ['https://app.movzi.example.evil.test', 'http://app.movzi.example']) {
      expect((await get(app, origin)).headers['access-control-allow-origin']).toBeUndefined();
    }
  });
});

describe('same-origin and non-browser callers', () => {
  it('are unaffected: no Origin header, no CORS handling', async () => {
    const res = await app.inject({ method: 'GET', url: '/api/v1/zones' });
    expect(res.statusCode).toBe(200);
    expect(res.headers['access-control-allow-origin']).toBeUndefined();
  });

  it('leaves the static shell alone', async () => {
    const res = await app.inject({ method: 'GET', url: '/', headers: { origin: 'https://evil.example' } });
    expect(res.statusCode).toBe(200);
    expect(res.headers['access-control-allow-origin']).toBeUndefined();
  });
});
