/**
 * Small in-process counters used by the OTP routes.
 *
 * Fixed windows per key, kept in memory. That is enough to stop code grinding and SMS
 * burn on one instance and it costs nothing to read. A multi-instance deployment would
 * need the counters in the database; nothing else here would change.
 *
 * Two shapes of budget:
 *   take   spends a hit whether or not the caller succeeds (a request costs an SMS)
 *   peek   reports whether a budget is spent, and spend records the failure afterwards,
 *          so only wrong codes consume a guessing budget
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

function bucketFor(key: string, windowSeconds: number, now: number): Bucket {
  const existing = buckets.get(key);
  if (existing && existing.resetAt > now) return existing;
  if (!existing && buckets.size > MAX_KEYS) sweep(now);
  const fresh: Bucket = { count: 0, resetAt: now + windowSeconds * 1000 };
  buckets.set(key, fresh);
  return fresh;
}

/** Spends one hit. Returns 0 when allowed, else the seconds left in the window. */
export function take(key: string, limit: number, windowSeconds: number): number {
  const now = Date.now();
  const bucket = bucketFor(key, windowSeconds, now);
  if (bucket.count >= limit) return Math.max(1, Math.ceil((bucket.resetAt - now) / 1000));
  bucket.count += 1;
  return 0;
}

/** Whether a budget is spent, without spending it. 0 means there is room left. */
export function peek(key: string, limit: number, windowSeconds: number): number {
  const now = Date.now();
  const bucket = buckets.get(key);
  if (!bucket || bucket.resetAt <= now) return 0;
  if (bucket.count < limit) return 0;
  return Math.max(1, Math.ceil((bucket.resetAt - now) / 1000));
}

/** Records one failed attempt against a budget and returns the new count. */
export function spend(key: string, windowSeconds: number): number {
  const now = Date.now();
  const bucket = bucketFor(key, windowSeconds, now);
  bucket.count += 1;
  return bucket.count;
}

/**
 * Blocks a key outright for a fixed period. Used where a counter that has run out should
 * cost a pause rather than a lock that lasts until the window ends.
 */
export function startCooldown(key: string, seconds: number): void {
  buckets.set(key, { count: Number.MAX_SAFE_INTEGER, resetAt: Date.now() + seconds * 1000 });
}

/** Seconds left on a cooldown, or 0 when there is none. */
export function cooldownSeconds(key: string): number {
  const bucket = buckets.get(key);
  if (!bucket || bucket.resetAt <= Date.now()) return 0;
  return Math.max(1, Math.ceil((bucket.resetAt - Date.now()) / 1000));
}

export type Budget = [key: string, limit: number, windowSeconds?: number];

/**
 * Spends one hit from every budget in `checks`, and none of them if any is exhausted.
 *
 * Every budget is peeked before any is spent. Spending as we go meant a request refused on
 * its last budget still burned the earlier ones: a client hammering from one address quietly
 * ate the per-phone allowances as well, and the number's owner found their own budget gone.
 */
export function enforceLimit(
  reply: FastifyReply,
  checks: Budget[],
  windowSeconds: number = config.otpWindowSeconds,
): void {
  let wait = 0;
  for (const [key, limit, window] of checks) {
    wait = Math.max(wait, peek(key, limit, window ?? windowSeconds));
  }
  if (wait > 0) {
    reply.header('retry-after', String(wait));
    throw new ApiError(429, 'rate_limited', `Too many attempts. Try again in ${wait} seconds.`);
  }
  // Nothing is spent above, so every budget in the list is known to have room right now.
  for (const [key, limit, window] of checks) take(key, limit, window ?? windowSeconds);
}

/** Test helper: forget every window. Not used by the running server. */
export function resetRateLimits(): void {
  buckets.clear();
}
