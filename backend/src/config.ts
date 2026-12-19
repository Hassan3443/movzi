import fs from 'node:fs';
import path from 'node:path';

/** Minimal .env loader: no dependency, no surprises. Real env always wins. */
function loadEnvFile(file: string) {
  if (!fs.existsSync(file)) return;
  for (const raw of fs.readFileSync(file, 'utf8').split('\n')) {
    const line = raw.trim();
    if (!line || line.startsWith('#')) continue;
    const eq = line.indexOf('=');
    if (eq === -1) continue;
    const key = line.slice(0, eq).trim();
    let value = line.slice(eq + 1).trim();
    if (
      (value.startsWith('"') && value.endsWith('"')) ||
      (value.startsWith("'") && value.endsWith("'"))
    ) {
      value = value.slice(1, -1);
    }
    if (process.env[key] === undefined) process.env[key] = value;
  }
}

const root = process.cwd();
loadEnvFile(path.join(root, '.env'));

function num(name: string, fallback: number): number {
  const v = process.env[name];
  if (v === undefined || v === '') return fallback;
  const n = Number(v);
  return Number.isFinite(n) ? n : fallback;
}

export const config = {
  root,
  port: num('PORT', 4000),
  host: process.env.HOST ?? '0.0.0.0',
  dbPath: process.env.MOVZI_DB ?? path.join(root, 'data', 'movzi.db'),
  uploadsDir: process.env.MOVZI_UPLOADS ?? path.join(root, 'data', 'uploads'),
  publicDir: path.join(root, 'public'),
  /**
   * The URL of an SMS gateway, if one is ever wired. Nothing dispatches a message
   * today, so this is empty and the OTP response says `delivery: 'none'` instead of
   * the client assuming a text arrived (audit page 13).
   */
  smsUrl: process.env.MOVZI_SMS_URL ?? '',
  /** MOVZI_DEV=1 returns the OTP code in the response so a local dev needs no SMS. */
  dev: process.env.MOVZI_DEV === '1',
  /**
   * MOVZI_DEMO=1 opens the demo switcher and /demo/session, which mints a short
   * token for a seeded phone without any OTP. It never signs in ops or admin.
   */
  demo: process.env.MOVZI_DEMO === '1',
  /**
   * Which hops in front of the app are ours, so `req.ip` is the real client and a forged
   * X-Forwarded-For cannot buy a fresh rate-limit bucket. `cloudflare` trusts Cloudflare's
   * published ranges plus the private ranges of a platform load balancer; `none` trusts
   * nothing (local development); a number is a plain hop count for hosts that document one.
   */
  trustProxy: process.env.MOVZI_TRUST_PROXY ?? 'cloudflare',
  /**
   * Browser origins allowed to call the API, comma-separated. Empty means none: the demo
   * shell is same-origin, so a deployment that ships nothing here is not open to the web.
   * A Flutter web build served elsewhere needs its origin listed.
   */
  corsOrigins: (process.env.MOVZI_CORS_ORIGINS ?? '')
    .split(',')
    .map((o) => o.trim())
    .filter(Boolean),
  /** How long a demo session token lives. Short on purpose: it is a shared demo. */
  demoTokenTtlMinutes: num('MOVZI_DEMO_TOKEN_TTL_MINUTES', 60),
  otpTtlSeconds: num('MOVZI_OTP_TTL_SECONDS', 300),
  /** Wrong codes allowed against a single OTP request before it locks. */
  otpMaxAttempts: num('MOVZI_OTP_MAX_ATTEMPTS', 5),
  /** Every OTP budget below counts inside this window, in seconds. */
  otpWindowSeconds: num('MOVZI_OTP_WINDOW_SECONDS', 900),
  /** Codes a single phone may request per window (SMS cost and code grinding). */
  otpRequestPerPhone: num('MOVZI_OTP_REQUEST_PER_PHONE', 5),
  /** Codes a single IP may request per window, so one client cannot rotate phones. */
  otpRequestPerIp: num('MOVZI_OTP_REQUEST_PER_IP', 30),
  /**
   * Wrong codes one phone may spend from one address per window. Keyed on the pair, not
   * on the phone, so an attacker burns their own allowance and leaves the number's owner
   * a full one. Requesting a new code does not reset it.
   */
  otpVerifyPerPhone: num('MOVZI_OTP_VERIFY_PER_PHONE', 10),
  otpVerifyPerIp: num('MOVZI_OTP_VERIFY_PER_IP', 40),
  /**
   * Wrong codes a phone may spend in a day, across every code it asks for. The 15-minute
   * budgets alone still allow about a thousand guesses a day; this is the ceiling.
   */
  otpVerifyPerPhoneDay: num('MOVZI_OTP_VERIFY_PER_PHONE_DAY', 200),
  /**
   * When the daily ceiling trips, the number pauses for this long instead of staying
   * locked until the window ends. A stranger can spend a number's budget; they should not
   * be able to shut it for a day.
   */
  otpCooldownSeconds: num('MOVZI_OTP_COOLDOWN_SECONDS', 900),
  /**
   * Ops and admin numbers are never hard-locked. Each trip costs this pause, doubling per
   * repeat up to the cooldown above.
   */
  otpOpsDelaySeconds: num('MOVZI_OTP_OPS_DELAY_SECONDS', 60),
  quoteTtlMinutes: num('MOVZI_QUOTE_TTL_MINUTES', 30),
  tokenTtlDays: num('MOVZI_TOKEN_TTL_DAYS', 30),
  commissionRate: 0.15,
  podGeofenceMeters: num('MOVZI_POD_GEOFENCE_METERS', 500),
  /** Fast payout: earnings settle to the wallet this long after completion. */
  payoutSettleMinutes: num('MOVZI_PAYOUT_SETTLE_MINUTES', 60),
  /** Cash commission cap: a driver over this balance stops receiving new jobs. */
  commissionCapEgp: num('MOVZI_COMMISSION_CAP_EGP', 2000),
  currency: 'EGP',
  timezone: 'Africa/Cairo',
} as const;

export type Config = typeof config;
