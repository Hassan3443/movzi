/**
 * `trustProxy: true` made req.ip whatever the client put in X-Forwarded-For, so a
 * rotating header bought a fresh rate-limit bucket on every request. These tests pin the
 * replacement: only our own hops are trusted, so the left of the header is ignored.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import Fastify, { type FastifyInstance } from 'fastify';
import { isTrustedProxy, trustProxySetting } from '../src/lib/proxyTrust.js';

let app: FastifyInstance;

beforeAll(async () => {
  const { makeApp } = await import('./helpers.js');
  // One hop in front of us, as a host that documents a single load balancer.
  process.env.MOVZI_TRUST_PROXY = '1';
  process.env.MOVZI_OTP_REQUEST_PER_PHONE = '100';
  process.env.MOVZI_OTP_REQUEST_PER_IP = '3';
  process.env.MOVZI_OTP_VERIFY_PER_PHONE = '100';
  process.env.MOVZI_OTP_VERIFY_PER_IP = '100';
  const h = await makeApp({ seed: false });
  app = h.app;
});

afterAll(async () => {
  await app.close();
});

const requestCode = (phone: string, forwardedFor: string) =>
  app.inject({
    method: 'POST',
    url: '/api/v1/auth/otp/request',
    headers: { 'x-forwarded-for': forwardedFor },
    payload: { phone },
  });

describe('trusted proxy ranges', () => {
  it('trusts the platform and Cloudflare, and nothing else', () => {
    expect(isTrustedProxy('10.1.2.3')).toBe(true);
    expect(isTrustedProxy('172.16.0.9')).toBe(true);
    expect(isTrustedProxy('::ffff:10.0.0.5')).toBe(true);
    expect(isTrustedProxy('173.245.48.7')).toBe(true); // Cloudflare
    expect(isTrustedProxy('2606:4700::1')).toBe(true); // Cloudflare
    expect(isTrustedProxy('8.8.8.8')).toBe(false);
    expect(isTrustedProxy('2001:4860::1')).toBe(false);
    expect(isTrustedProxy('')).toBe(false);
  });

  it('reads MOVZI_TRUST_PROXY, and refuses a value it does not understand', () => {
    expect(trustProxySetting('none')).toBe(false);
    const cloudflare = trustProxySetting('cloudflare');
    expect(typeof cloudflare).toBe('function');
    if (typeof cloudflare === 'function') {
      expect(cloudflare('10.0.0.1', 0)).toBe(true);
      expect(cloudflare('8.8.8.8', 1)).toBe(false);
    }
    expect(() => trustProxySetting('trust-everything')).toThrow();
  });
});

describe('the production-shaped chain', () => {
  it('walks past our own hops and returns the address the platform appended', async () => {
    // Peer is the platform load balancer, then a Cloudflare edge, then the address the
    // platform appended for the client, then an entry the client made up.
    const bare = Fastify({ trustProxy: trustProxySetting('cloudflare') });
    bare.get('/ip', async (req) => ({ ip: req.ip }));
    const res = await bare.inject({
      method: 'GET',
      url: '/ip',
      headers: { 'x-forwarded-for': '1.2.3.4, 203.0.113.9, 173.245.48.7' },
    });
    expect(res.json().ip).toBe('203.0.113.9');
    await bare.close();
  });
});

describe('a forged X-Forwarded-For', () => {
  it('does not buy a fresh per-IP bucket when the left of the header rotates', async () => {
    // Same address appended by the proxy, a different made-up address in front each time.
    for (let i = 1; i <= 3; i++) {
      const res = await requestCode(`+20100000020${i}`, `198.51.100.${i}, 203.0.113.9`);
      expect(res.statusCode).toBe(200);
    }
    const overLimit = await requestCode('+201000000204', '198.51.100.4, 203.0.113.9');
    expect(overLimit.statusCode).toBe(429);
    expect(overLimit.json().error.code).toBe('rate_limited');
  });

  it('still tells real clients apart by the address the proxy appended', async () => {
    const statuses = [];
    for (let i = 1; i <= 3; i++) {
      const res = await requestCode(`+20100000030${i}`, `203.0.113.${i}`);
      statuses.push(res.statusCode);
    }
    expect(statuses).toEqual([200, 200, 200]);
  });
});
