import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { DB } from '../db/index.js';
import { makeAuth, normalizePhone, type Role } from '../lib/auth.js';
import { ApiError, forbidden, unauthorized } from '../lib/errors.js';
import { newId, newLoginOtp, newToken, hashToken } from '../lib/ids.js';
import { cooldownSeconds, enforceLimit, peek, spend, startCooldown } from '../lib/rateLimit.js';
import { isoFromNow, nowIso } from '../lib/time.js';
import { parse } from '../lib/validate.js';
import { config } from '../config.js';
import { driverProfileJson } from '../domain/drivers.js';

const RequestBody = z.object({ phone: z.string().min(6) });
const VerifyBody = z.object({
  requestId: z.string().min(1),
  // The login code is six digits. The four-digit receiver code is a different flow
  // (`POST /jobs/:id/pod/otp`), so it is not accepted here.
  code: z.string().regex(/^\d{6}$/, 'the login code is 6 digits'),
  role: z.enum(['shipper', 'driver', 'ops', 'admin']).optional(),
  name: z.string().min(1).max(120).optional(),
});

/** Ops and admin accounts are never hard-locked out of their own sign-in. */
function isPrivilegedPhone(db: DB, phone: string): boolean {
  const row = db.prepare('SELECT role FROM users WHERE phone = ?').get(phone) as
    | { role: string }
    | undefined;
  return row?.role === 'ops' || row?.role === 'admin';
}

const PhoneChangeBody = z.object({
  phone: z.string().min(6).max(30),
});

const ProfileBody = z.object({
  name: z.string().min(2).max(80).optional(),
  email: z.string().email().max(160).optional().or(z.literal('')),
});

function publicUser(row: {
  id: string;
  phone: string;
  name: string;
  role: string;
  email?: string | null;
}) {
  return {
    id: row.id,
    phone: row.phone,
    name: row.name,
    role: row.role,
    email: row.email ?? null,
  };
}

export function registerAuthRoutes(app: FastifyInstance, db: DB, auth: ReturnType<typeof makeAuth>) {
  app.post('/auth/otp/request', async (req, reply) => {
    const body = parse(RequestBody, req.body);
    const phone = normalizePhone(body.phone);
    if (!phone) {
      throw new ApiError(
        400,
        'validation_error',
        'phone: must be an Egyptian mobile number, for example +201000000001 or 01000000001',
      );
    }
    // Two budgets, both spent before any code is written: one phone cannot burn SMS
    // credit, and one client cannot spread that over a list of phones. The per-IP
    // budget leans on the proxy header, so the per-phone one is the hard limit.
    enforceLimit(reply, [
      [`otp:request:phone:${phone}`, config.otpRequestPerPhone],
      [`otp:request:ip:${req.ip}`, config.otpRequestPerIp],
    ]);
    const requestId = newId('otp');
    const code = newLoginOtp();
    const expiresAt = isoFromNow(config.otpTtlSeconds * 1000);
    db.prepare(
      `INSERT INTO otp_requests (id, phone, code, role, name, expires_at, consumed_at, created_at)
       VALUES (?, ?, ?, NULL, NULL, ?, NULL, ?)`,
    ).run(requestId, phone, code, expiresAt, nowIso());

    return {
      requestId,
      expiresAt,
      // The length travels with the request so the client never hard-codes a
      // number the server can change: the two agree because the server says it.
      codeLength: code.length,
      // Whether a text actually went out. There is no gateway in this path, so
      // this is 'none' and the screen stops saying it sent a code (audit page 13).
      // The day MOVZI_SMS_URL is set and something dispatches, this becomes 'sms'.
      delivery: config.smsUrl ? 'sms' : 'none',
      // Only in dev: the demo has no SMS gateway, so the code is returned here.
      ...(config.dev ? { devCode: code } : {}),
    };
  });

  app.post('/auth/otp/verify', async (req, reply) => {
    const body = parse(VerifyBody, req.body);
    const row = db
      .prepare('SELECT * FROM otp_requests WHERE id = ?')
      .get(body.requestId) as
      | {
          id: string;
          phone: string;
          code: string;
          expires_at: string;
          consumed_at: string | null;
          attempts: number;
        }
      | undefined;

    if (!row) throw unauthorized('Unknown OTP request. Request a new code.');

    const phone = row.phone;
    const address = req.ip;
    // The ops and admin numbers are the ones worth locking, and the ops number is in the
    // README, so those accounts never take a hard lock: they get a pause that grows.
    const privileged = isPrivilegedPhone(db, phone);
    // A pause on an ops or admin number is keyed by phone AND address. The ops number is in
    // the README, so anyone can spend an address's budget against it; a phone-wide pause
    // would hand them the operator's own sign-in for the length of the pause. Keyed this
    // way, the pause stops the address that earned it and leaves the operator's alone.
    const cooldownKey = privileged
      ? `otp:cooldown:${phone}:${address}`
      : `otp:cooldown:${phone}`;

    const cooling = cooldownSeconds(cooldownKey);
    if (cooling > 0) {
      reply.header('retry-after', String(cooling));
      throw new ApiError(429, 'rate_limited', `Too many wrong codes. Try again in ${cooling} seconds.`);
    }

    // Only a wrong code spends from these, so signing in does not eat into them, and none
    // of them is keyed on the request id: asking for a fresh code must not hand back
    // another budget of guesses. The guessing budget is per number AND per address, so an
    // attacker spends their own address's allowance and leaves the number's owner a full
    // one. The daily counter is the backstop against a distributed attack.
    const pairKey = `otp:verify:pair:${phone}:${address}`;
    const addressKey = `otp:verify:ip:${address}`;
    const dayKey = `otp:verify:phone-day:${phone}`;
    const pairWait = peek(pairKey, config.otpVerifyPerPhone, config.otpWindowSeconds);
    const addressWait = peek(addressKey, config.otpVerifyPerIp, config.otpWindowSeconds);

    if (pairWait > 0 || addressWait > 0) {
      if (privileged && pairWait > 0 && addressWait === 0) {
        // A pause that doubles with each repeat, never the cooldown of a hard lock.
        // Per address as well, so the pause this address earns does not grow the next one's.
        const trips = spend(`otp:ops-trips:${phone}:${address}`, 86_400);
        const seconds = Math.min(
          config.otpCooldownSeconds,
          config.otpOpsDelaySeconds * 2 ** (trips - 1),
        );
        startCooldown(cooldownKey, seconds);
        reply.header('retry-after', String(seconds));
        throw new ApiError(
          429,
          'rate_limited',
          `Too many wrong codes. Try again in ${seconds} seconds.`,
        );
      }
      const wait = Math.max(pairWait, addressWait);
      reply.header('retry-after', String(wait));
      throw new ApiError(429, 'rate_limited', `Too many wrong codes. Try again in ${wait} seconds.`);
    }
    if (row.consumed_at) throw unauthorized('This code was already used. Request a new code.');
    if (Date.parse(row.expires_at) < Date.now()) {
      throw new ApiError(401, 'otp_expired', 'This code has expired. Request a new one.');
    }
    if (row.attempts >= config.otpMaxAttempts) {
      throw new ApiError(
        429,
        'otp_locked',
        'Too many wrong codes on this request. Request a new code.',
      );
    }
    if (row.code !== body.code.trim()) {
      const attempts = row.attempts + 1;
      db.prepare('UPDATE otp_requests SET attempts = ? WHERE id = ?').run(attempts, row.id);
      spend(pairKey, config.otpWindowSeconds);
      spend(addressKey, config.otpWindowSeconds);
      const dayTrips = spend(dayKey, 86_400);
      let paused = '';
      if (!privileged && dayTrips >= config.otpVerifyPerPhoneDay) {
        // The ceiling is spent: pause the number briefly rather than shut it for the day.
        startCooldown(cooldownKey, config.otpCooldownSeconds);
        paused = ` This number is paused for ${Math.round(config.otpCooldownSeconds / 60)} minutes.`;
      }
      const left = Math.max(0, config.otpMaxAttempts - attempts);
      throw new ApiError(
        401,
        'otp_invalid',
        (left > 0
          ? `Wrong code. ${left} attempt${left === 1 ? '' : 's'} left on this request.`
          : 'Wrong code. This request is locked; request a new code.') + paused,
      );
    }

    // A closed account keeps its row for the other side of its moves, but the
    // number is no longer a way in. Saying so is better than a silent new
    // account appearing on the same number.
    const existing = db.prepare('SELECT closed_at FROM users WHERE phone = ?').get(row.phone) as
      | { closed_at: string | null }
      | undefined;
    if (existing?.closed_at) {
      throw new ApiError(403, 'account_closed', 'This account is closed');
    }

    let user = db
      .prepare('SELECT id, phone, name, role FROM users WHERE phone = ?')
      .get(row.phone) as { id: string; phone: string; name: string; role: Role } | undefined;

    const isNewUser = !user;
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

    return { token, user: publicUser(user), isNewUser };
  });

  // Demo account switcher. Only when MOVZI_DEMO=1: it names the seeded phones so
  // a visitor never has to type an OTP. Otherwise this route returns 404.
  app.get('/demo/accounts', async () => {
    if (!config.demo) throw new ApiError(404, 'not_found', 'Not found');
    const { SEED_ACCOUNTS, DRIVERS } = await import('../seed/data.js');
    // The switcher must only offer accounts the demo sign-in can actually open:
    // /demo/session refuses ops and admin on purpose.
    const exists = db.prepare("SELECT 1 FROM users WHERE id = ? AND phone = ? AND role = 'driver' AND closed_at IS NULL");
    return SEED_ACCOUNTS.filter((a) => {
      if (a.role !== 'driver') return a.role !== 'ops' && a.role !== 'admin';
      const driver = DRIVERS.find(d => d.phone === a.phone);
      return driver && exists.get(driver.id, a.phone);
    });
  });

  /**
   * The public demo's sign-in. A seeded phone gets a short-lived token without an
   * OTP, so the deployed demo needs no SMS gateway and the API never has to echo
   * a code back to the browser. Only the phones the seed creates, and never the
   * ops or admin account.
   */
  app.post('/demo/session', async (req) => {
    if (!config.demo) throw new ApiError(404, 'not_found', 'Not found');
    const body = parse(RequestBody, req.body);
    const phone = normalizePhone(body.phone);
    if (!phone) throw new ApiError(400, 'invalid_phone', 'That is not an Egyptian mobile number');
    const { SEED_ACCOUNTS, DRIVERS } = await import('../seed/data.js');
    const seeded = SEED_ACCOUNTS.find((a) => a.phone === phone);
    if (!seeded) throw forbidden('Only the seeded demo accounts can sign in this way');
    if (seeded.role === 'ops' || seeded.role === 'admin') {
      throw forbidden('The ops account is not available through the demo sign-in');
    }
    const user = db
      .prepare('SELECT id, phone, name, role FROM users WHERE phone = ? AND closed_at IS NULL')
      .get(phone) as { id: string; phone: string; name: string; role: Role } | undefined;
    if (!user || user.role !== seeded.role ||
        (seeded.role === 'driver' && !DRIVERS.some(d => d.id === user.id && d.phone === phone))) {
      throw new ApiError(404, 'not_found', 'That demo account is not seeded on this server');
    }
    const token = newToken();
    const at = nowIso();
    const expiresAt = isoFromNow(config.demoTokenTtlMinutes * 60 * 1000);
    db.prepare('INSERT INTO tokens (token_hash, user_id, created_at) VALUES (?, ?, ?)').run(hashToken(token), user.id, at);
    db.prepare('INSERT INTO demo_tokens (token_hash, expires_at, created_at) VALUES (?, ?, ?)').run(hashToken(token), expiresAt, at);
    return { token, user: publicUser(user), expiresAt };
  });

  /**
   * The account screen's own facts: the name the app greets you by and the
   * optional email support replies to. The phone is the login, so changing it
   * is its own verified flow, not a field on this one.
   */
  app.patch('/me', async (req) => {
    const user = req.user!;
    const body = parse(ProfileBody, req.body);
    const row = db.prepare('SELECT * FROM users WHERE id = ?').get(user.id) as {
      id: string;
      phone: string;
      name: string;
      role: Role;
      email: string | null;
      company_name: string | null;
      is_b2b: number;
      created_at: string;
    };
    if (!row) throw new ApiError(404, 'not_found', 'User not found');
    const name = body.name === undefined ? row.name : body.name.trim();
    const email = body.email === undefined ? row.email : body.email.trim() || null;
    if (name.length < 2) throw new ApiError(400, 'validation_error', 'name: at least 2 characters');
    db.prepare('UPDATE users SET name = ?, email = ? WHERE id = ?').run(name, email, user.id);
    return {
      user: {
        ...publicUser({ ...row, name, email }),
        companyName: row.company_name,
        isB2b: Boolean(row.is_b2b),
        createdAt: row.created_at,
      },
    };
  });

  /**
   * Closing the account, not erasing it. Two things block it: a move that has
   * not finished (the other side is still waiting on it, and a driver mid-trip
   * cannot vanish) and, for a driver, money still owed on the ledger. When it
   * does close, the row stays so completed moves keep their other half, the
   * tokens die, and the number can no longer sign in.
   */
  app.post('/me/close', async (req) => {
    const user = req.user!;
    const open = db
      .prepare(
        `SELECT COUNT(*) AS n FROM jobs
          WHERE (shipper_id = ? OR driver_id = ?)
            AND status NOT IN ('completed','cancelled','expired')`,
      )
      .get(user.id, user.id) as { n: number };
    if (open.n > 0) {
      throw new ApiError(409, 'open_move', 'There is a move that has not finished');
    }
    if (user.role === 'driver') {
      const owed = db
        .prepare("SELECT COUNT(*) AS n FROM ledger_entries WHERE driver_id = ? AND status = 'pending'")
        .get(user.id) as { n: number };
      if (owed.n > 0) {
        throw new ApiError(409, 'money_owed', 'There is money still owed on this account');
      }
    }
    const at = nowIso();
    db.prepare('UPDATE users SET closed_at = ? WHERE id = ?').run(at, user.id);
    db.prepare('DELETE FROM tokens WHERE user_id = ?').run(user.id);
    return { closed: true, closedAt: at };
  });

  /**
   * Changing the phone is changing the login, so it is verified against the new
   * number: a code goes to the number being added, and the account only moves
   * once that code comes back. The old number keeps working until then.
   */
  app.post('/me/phone/request', async (req, reply) => {
    const user = req.user!;
    const body = parse(PhoneChangeBody, req.body);
    const phone = normalizePhone(body.phone);
    if (!phone) {
      throw new ApiError(
        400,
        'validation_error',
        'phone: must be an Egyptian mobile number, for example +201000000001 or 01000000001',
      );
    }
    if (phone === user.phone) {
      throw new ApiError(400, 'validation_error', 'phone: that is already your number');
    }
    const taken = db.prepare('SELECT id FROM users WHERE phone = ?').get(phone) as
      | { id: string }
      | undefined;
    if (taken) throw new ApiError(409, 'conflict', 'That number already has an account');
    enforceLimit(reply, [[`otp:phone-change:${user.id}`, config.otpRequestPerPhone]]);
    const requestId = newId('otp');
    const code = newLoginOtp();
    const expiresAt = isoFromNow(config.otpTtlSeconds * 1000);
    db.prepare(
      `INSERT INTO otp_requests (id, phone, code, role, name, purpose, user_id, expires_at, consumed_at, created_at)
       VALUES (?, ?, ?, NULL, NULL, 'phone_change', ?, ?, NULL, ?)`,
    ).run(requestId, phone, code, user.id, expiresAt, nowIso());
    return {
      requestId,
      expiresAt,
      phone,
      codeLength: code.length,
      // Same as the login route: nothing dispatches an SMS here, and the response
      // says so rather than letting the screen claim a message went out.
      delivery: config.smsUrl ? 'sms' : 'none',
      ...(config.dev ? { devCode: code } : {}),
    };
  });

  app.post('/me/phone/verify', async (req) => {
    const user = req.user!;
    const body = parse(VerifyBody, req.body);
    const row = db
      .prepare(
        "SELECT * FROM otp_requests WHERE id = ? AND purpose = 'phone_change' AND user_id = ?",
      )
      .get(body.requestId, user.id) as
      | { id: string; phone: string; code: string; expires_at: string; consumed_at: string | null }
      | undefined;
    if (!row) throw unauthorized('Unknown verification request. Send a new code.');
    if (row.consumed_at) throw new ApiError(409, 'conflict', 'That code was already used');
    if (new Date(row.expires_at).getTime() < Date.now()) {
      throw new ApiError(400, 'validation_error', 'That code has expired. Send a new one.');
    }
    if (row.code !== body.code.trim()) {
      throw new ApiError(400, 'validation_error', 'That code is not right');
    }
    const taken = db.prepare('SELECT id FROM users WHERE phone = ?').get(row.phone) as
      | { id: string }
      | undefined;
    if (taken && taken.id !== user.id) {
      throw new ApiError(409, 'conflict', 'That number already has an account');
    }
    db.transaction(() => {
      db.prepare('UPDATE users SET phone = ? WHERE id = ?').run(row.phone, user.id);
      db.prepare('UPDATE otp_requests SET consumed_at = ? WHERE id = ?').run(nowIso(), row.id);
    })();
    const fresh = db.prepare('SELECT * FROM users WHERE id = ?').get(user.id) as {
      id: string;
      phone: string;
      name: string;
      role: Role;
      email: string | null;
      company_name: string | null;
      is_b2b: number;
      created_at: string;
    };
    return {
      user: {
        ...publicUser(fresh),
        companyName: fresh.company_name,
        isB2b: Boolean(fresh.is_b2b),
        createdAt: fresh.created_at,
      },
    };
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
