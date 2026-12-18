import crypto from 'node:crypto';
import { config } from '../config.js';

/**
 * A URL that carries its own permission: an expiry and an HMAC over the file name
 * and that expiry. Proof photos have to reach an <img> tag, and an image tag cannot
 * carry a bearer token, so the file is served from a path that proves itself.
 *
 * The secret is per-deployment (`MOVZI_FILE_SECRET`). In development it falls back
 * to a fixed string so a local run works without setup; that fallback is never
 * acceptable outside dev, and the value it signs with is not a credential anyone
 * can use against a real deployment.
 */
const DEV_KEY = 'movzi-dev-file-secret';

/**
 * A host is a run that says so: `NODE_ENV=production`, or Render, which sets
 * `RENDER=true` on every service. A laptop says neither.
 */
const hosted = process.env.NODE_ENV === 'production' || Boolean(process.env.RENDER);

const SECRET = process.env.MOVZI_FILE_SECRET || (hosted ? '' : DEV_KEY);

/**
 * Fail closed on a host. A signing key written into the source is not a key: with
 * it anyone who can read the repo can forge a link to a stranger's delivery
 * photos. A laptop keeps the dev key so `cp .env.example .env` still runs; a host
 * that has none refuses to start, loudly, with the reason in the log.
 */
if (!SECRET) {
  throw new Error(
    'MOVZI_FILE_SECRET is required on a host: proof photos are served from signed URLs, ' +
      'and a key in the source would let anyone forge one. Generate one with `openssl rand -base64 32`.',
  );
}

export const FILE_URL_TTL_SECONDS = 60 * 60; // an hour is enough to look at a receipt

function mac(file: string, exp: number): string {
  return crypto.createHmac('sha256', SECRET).update(`${file}:${exp}`).digest('base64url');
}

/** A signed path for `file`, or the plain path when no secret is configured. */
export function signedFilePath(file: string, ttlSeconds = FILE_URL_TTL_SECONDS): string {
  if (!SECRET) return `/uploads/${file}`;
  const exp = Math.floor(Date.now() / 1000) + ttlSeconds;
  return `/public/proof/${file}?exp=${exp}&sig=${mac(file, exp)}`;
}

/** True when the signature is ours and has not expired. */
export function verifyFileSignature(file: string, exp: string | undefined, sig: string | undefined): boolean {
  if (!SECRET) return false;
  const expNum = Number(exp);
  if (!Number.isFinite(expNum) || !sig) return false;
  if (expNum < Math.floor(Date.now() / 1000)) return false;
  const expected = mac(file, expNum);
  if (expected.length !== sig.length) return false;
  return crypto.timingSafeEqual(Buffer.from(expected), Buffer.from(sig));
}
