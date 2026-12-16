import { randomBytes, randomUUID, createHash } from 'node:crypto';

const ALPHABET = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

export function newId(prefix: string): string {
  const bytes = randomBytes(10);
  let out = '';
  for (const b of bytes) out += ALPHABET[b % 32];
  return `${prefix}_${out}`;
}

/**
 * The credential in a public tracking link. 128 random bits in the URL, so the link is
 * unguessable, and separate from the job id: a job id is handed to every driver the job is
 * offered to, and one of them must not be able to keep watching whoever won it.
 */
export function newTrackingToken(): string {
  const bytes = randomBytes(16);
  let out = '';
  for (const b of bytes) out += ALPHABET[b % 32];
  return out;
}

export function newToken(): string {
  return randomBytes(32).toString('hex');
}

export function hashToken(token: string): string {
  return createHash('sha256').update(token).digest('hex');
}

export function uuid(): string {
  return randomUUID();
}

/**
 * Six-digit login OTP. This code is the only way into an account without an SMS, so it
 * gets 1,000,000 possibilities rather than the delivery code's 10,000.
 */
export function newLoginOtp(): string {
  return String(100000 + (randomBytes(4).readUInt32BE(0) % 900000));
}

/**
 * Four-digit receiver OTP: it is read out loud at the door, so it stays short. Random,
 * never derived from the job id.
 */
export function newPodOtp(): string {
  return String(1000 + (randomBytes(2).readUInt16BE(0) % 9000));
}
