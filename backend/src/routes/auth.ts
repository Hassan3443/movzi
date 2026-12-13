import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { DB } from '../db/index.js';
import { makeAuth, normalizePhone, type Role } from '../lib/auth.js';
import { ApiError, forbidden, unauthorized } from '../lib/errors.js';
import { newId, newOtp, newToken, hashToken } from '../lib/ids.js';
import { isoFromNow, nowIso } from '../lib/time.js';
import { parse } from '../lib/validate.js';
import { config } from '../config.js';
import { driverProfileJson } from '../domain/drivers.js';

const RequestBody = z.object({ phone: z.string().min(6) });
const VerifyBody = z.object({
  requestId: z.string().min(1),
  code: z.string().min(4).max(6),
  role: z.enum(['shipper', 'driver', 'ops', 'admin']).optional(),
  name: z.string().min(1).max(120).optional(),
});

function publicUser(row: { id: string; phone: string; name: string; role: string }) {
  return { id: row.id, phone: row.phone, name: row.name, role: row.role };
}

export function registerAuthRoutes(app: FastifyInstance, db: DB, auth: ReturnType<typeof makeAuth>) {
  app.post('/auth/otp/request', async (req) => {
    const body = parse(RequestBody, req.body);
    const phone = normalizePhone(body.phone);
    if (!phone) {
      throw new ApiError(
        400,
        'validation_error',
        'phone: must be an Egyptian mobile number, for example +201000000001 or 01000000001',
      );
    }
    const requestId = newId('otp');
    const code = newOtp();
    const expiresAt = isoFromNow(config.otpTtlSeconds * 1000);
    db.prepare(
      `INSERT INTO otp_requests (id, phone, code, role, name, expires_at, consumed_at, created_at)
       VALUES (?, ?, ?, NULL, NULL, ?, NULL, ?)`,
    ).run(requestId, phone, code, expiresAt, nowIso());

    return {
      requestId,
      expiresAt,
      // Only in dev: the demo has no SMS gateway. Production sends the code by SMS.
      ...(config.dev ? { devCode: code } : {}),
    };
  });

  app.post('/auth/otp/verify', async (req) => {
    const body = parse(VerifyBody, req.body);
    const row = db
      .prepare('SELECT * FROM otp_requests WHERE id = ?')
      .get(body.requestId) as
      | { id: string; phone: string; code: string; expires_at: string; consumed_at: string | null }
      | undefined;

    if (!row) throw unauthorized('Unknown OTP request. Request a new code.');
    if (row.consumed_at) throw unauthorized('This code was already used. Request a new code.');
    if (Date.parse(row.expires_at) < Date.now()) {
      throw new ApiError(401, 'otp_expired', 'This code has expired. Request a new one.');
    }
    if (row.code !== body.code.trim()) {
      throw new ApiError(401, 'otp_invalid', 'Wrong code.');
    }

    let user = db
      .prepare('SELECT id, phone, name, role FROM users WHERE phone = ?')
      .get(row.phone) as { id: string; phone: string; name: string; role: Role } | undefined;

    if (!user) {
      const role: Role = body.role ?? 'shipper';
      if (role === 'ops' || role === 'admin') {
        throw forbidden(
          'Ops and admin accounts are provisioned by MOVZI, not self-registered. Ask an admin to create the account.',
        );
      }
      const id = newId('usr');
      db.prepare(
        'INSERT INTO users (id, phone, name, role, company_name, is_b2b, created_at) VALUES (?, ?, ?, ?, NULL, 0, ?)',
      ).run(id, row.phone, body.name ?? (role === 'driver' ? 'Driver' : 'Shipper'), role, nowIso());
      if (role === 'driver') {
        db.prepare(
          `INSERT INTO drivers (user_id, vehicle_code, plate, kyc_status, available, rating_sum, rating_count, created_at)
           VALUES (?, NULL, NULL, 'pending_kyc', 0, 0, 0, ?)`,
        ).run(id, nowIso());
      }
      user = { id, phone: row.phone, name: body.name ?? (role === 'driver' ? 'Driver' : 'Shipper'), role };
    }

    db.prepare('UPDATE otp_requests SET consumed_at = ? WHERE id = ?').run(nowIso(), row.id);
    const token = newToken();
    db.prepare('INSERT INTO tokens (token_hash, user_id, created_at) VALUES (?, ?, ?)').run(
      hashToken(token),
      user.id,
      nowIso(),
    );

    return { token, user: publicUser(user) };
  });

  // Demo account switcher. Only in dev: it names the seeded phones so a reviewer
  // never has to type an OTP. In production this route returns 404.
  app.get('/demo/accounts', async () => {
    if (!config.dev) throw new ApiError(404, 'not_found', 'Not found');
    const { SEED_ACCOUNTS } = await import('../seed/data.js');
    return SEED_ACCOUNTS;
  });

  app.get('/me', async (req) => {
    const user = req.user!;
    const row = db.prepare('SELECT * FROM users WHERE id = ?').get(user.id) as {
      id: string;
      phone: string;
      name: string;
      role: Role;
      company_name: string | null;
      is_b2b: number;
      created_at: string;
    };
    return {
      user: {
        ...publicUser(row),
        companyName: row.company_name,
        isB2b: Boolean(row.is_b2b),
        createdAt: row.created_at,
      },
      ...(row.role === 'driver' ? { driverProfile: driverProfileJson(db, row.id) } : {}),
    };
  });
}
