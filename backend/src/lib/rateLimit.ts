/**
 * Small in-process counter used by the OTP routes.
 *
 * It is deliberately not a framework: fixed windows per key, kept in memory. That is
 * enough to stop code grinding and SMS burn on one instance, and it costs nothing to
 * read. A multi-instance deployment would need the counter in the database; nothing
 * else in this file would change.
 */
import type { FastifyReply } from 'fastify';
import { ApiError } from './errors.js';
import { config } from '../config.js';

interface Bucket {
  count: number;
  resetAt: number;
}

const buckets = new Map<string, Bucket>();
const MAX_KEYS = 20_000;

function sweep(now: number): void {
  for (const [key, bucket] of buckets) {
    if (bucket.resetAt <= now) buckets.delete(key);
  }
}

/** Counts one hit against `key`. Returns 0 when allowed, else seconds until reset. */
export function hit(key: string, limit: number, windowSeconds: number): number {
  const now = Date.now();
  const bucket = buckets.get(key);
  if (!bucket || bucket.resetAt <= now) {
    if (buckets.size > MAX_KEYS) sweep(now);
    buckets.set(key, { count: 1, resetAt: now + windowSeconds * 1000 });
    return 0;
  }
  if (bucket.count >= limit) return Math.max(1, Math.ceil((bucket.resetAt - now) / 1000));
  bucket.count += 1;
  return 0;
}

/**
 * Spends one hit from every budget in `checks`. The first exhausted budget throws a
 * 429 with a Retry-After header, so a caller learns how long the window has left.
 * All budgets are checked in the order given, so pass the tightest one first.
 */
export function enforceLimit(
  reply: FastifyReply,
  checks: [key: string, limit: number][],
  windowSeconds: number = config.otpWindowSeconds,
): void {
  for (const [key, limit] of checks) {
    const wait = hit(key, limit, windowSeconds);
    if (wait > 0) {
      reply.header('retry-after', String(wait));
      throw new ApiError(
        429,
        'rate_limited',
        `Too many attempts. Try again in ${wait} seconds.`,
      );
    }
  }
}

/** Test helper: forget every window. Not used by the running server. */
export function resetRateLimits(): void {
  buckets.clear();
}
