import type { FastifyReply, FastifyRequest } from 'fastify';
import type { DB } from '../db/index.js';
import { hashToken } from './ids.js';
import { forbidden, unauthorized } from './errors.js';
import { config } from '../config.js';

export type Role = 'shipper' | 'driver' | 'ops' | 'admin';

export interface AuthUser {
  id: string;
  phone: string;
  name: string;
  role: Role;
}

declare module 'fastify' {
  interface FastifyRequest {
    user?: AuthUser;
    idempotencyKey?: string;
  }
}

export const PUBLIC_PATHS = new Set([
  'POST /api/v1/auth/otp/request',
  'POST /api/v1/auth/otp/verify',
  'GET /api/v1/zones',
  'GET /api/v1/vehicles',
  'GET /api/v1/health',
  'GET /api/v1/demo/accounts',
  'GET /api/v1/config',
  'GET /api/v1/pricing/example',
  // The price before sign-in: the landing page's one call to action. Writes nothing.
  'POST /api/v1/pricing/estimate',
  'POST /api/v1/demo/session',
  'GET /api/v1/demo/stats',
  'GET /api/v1/track/:jobId',
]);

export function normalizePhone(raw: string): string | null {
  let d = String(raw).trim().replace(/[\s\-()]/g, '').replace(/^\+/, '');
  if (d.startsWith('0020')) d = d.slice(4);
  if (d.startsWith('20') && d.length >= 12) d = d.slice(2);
  if (d.startsWith('0')) d = d.slice(1);
  if (!/^1[0125]\d{8}$/.test(d)) return null;
  return `+20${d}`;
}

export function makeAuth(db: DB) {
  function userForToken(token: string): AuthUser | null {
    const row = db
      .prepare(
        `SELECT u.id, u.phone, u.name, u.role, t.created_at
         FROM tokens t JOIN users u ON u.id = t.user_id WHERE t.token_hash = ?`,
      )
      .get(hashToken(token)) as
      | { id: string; phone: string; name: string; role: Role; created_at: string }
      | undefined;
    if (!row) return null;
    const ageDays = (Date.now() - Date.parse(row.created_at)) / 86_400_000;
    if (ageDays > config.tokenTtlDays) return null;
    // Demo sessions are short on purpose; every other token has no row here.
    const demo = db
      .prepare('SELECT expires_at FROM demo_tokens WHERE token_hash = ?')
      .get(hashToken(token)) as { expires_at: string } | undefined;
    if (demo && Date.parse(demo.expires_at) <= Date.now()) return null;
    db.prepare('UPDATE tokens SET last_used_at = ? WHERE token_hash = ?').run(
      new Date().toISOString(),
      hashToken(token),
    );
    return { id: row.id, phone: row.phone, name: row.name, role: row.role };
  }

  /** Global onRequest hook: everything under /api/v1 needs a bearer token unless public. */
  async function authenticate(req: FastifyRequest, _reply: FastifyReply) {
    if (!req.url.startsWith('/api/v1')) return;
    const routePath = req.routeOptions?.url ?? req.url.split('?')[0];
    const signature = `${req.method} ${routePath}`;
    if (PUBLIC_PATHS.has(signature)) return;

    const header = req.headers.authorization;
    if (!header || !header.startsWith('Bearer ')) throw unauthorized();
    const token = header.slice('Bearer '.length).trim();
    if (!token) throw unauthorized();
    const user = userForToken(token);
    if (!user) throw unauthorized('Bearer token is invalid or expired');
    req.user = user;
  }

  function requireRole(...roles: Role[]) {
    return async (req: FastifyRequest, _reply: FastifyReply) => {
      if (!req.user) throw unauthorized();
      if (!roles.includes(req.user.role)) {
        throw forbidden(`This route is for ${roles.join(' or ')} accounts; you are signed in as ${req.user.role}.`);
      }
    };
  }

  return { authenticate, requireRole, userForToken };
}
