import { randomBytes, randomUUID, createHash } from 'node:crypto';

const ALPHABET = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

export function newId(prefix: string): string {
  const bytes = randomBytes(10);
  let out = '';
  for (const b of bytes) out += ALPHABET[b % 32];
  return `${prefix}_${out}`;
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

/** Four-digit receiver OTP. Random, never derived from the job id. */
export function newOtp(): string {
  return String(1000 + (randomBytes(2).readUInt16BE(0) % 9000));
}
