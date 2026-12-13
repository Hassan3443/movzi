import { createHash } from 'node:crypto';
import type { FastifyInstance, FastifyReply, FastifyRequest } from 'fastify';
import type { DB } from '../db/index.js';
import { ApiError } from './errors.js';

const MUTATIONS = new Set(['POST', 'PATCH', 'PUT', 'DELETE']);

/** Stable hash of the request body, so a retry with a different payload is a conflict. */
function hashBody(body: unknown): string {
  return createHash('sha256').update(JSON.stringify(body ?? null)).digest('hex').slice(0, 32);
}

/**
 * Idempotency-Key replay (SPEC §7): drivers retry on bad networks. The first
 * successful response for a key is stored and replayed verbatim.
 *
 * Multipart routes are excluded because the body stream is consumed during parsing;
 * the proof and KYC endpoints are naturally idempotent by job/driver identity.
 */
export function registerIdempotency(app: FastifyInstance, db: DB) {
  app.addHook('preHandler', async (req: FastifyRequest, reply: FastifyReply) => {
    if (!MUTATIONS.has(req.method)) return;
    if (!req.url.startsWith('/api/v1')) return;
    if ((req.headers['content-type'] ?? '').includes('multipart/form-data')) return;

    const raw = req.headers['idempotency-key'];
    const key = Array.isArray(raw) ? raw[0] : raw;
    if (!key) return;
    if (key.length > 200) throw new ApiError(400, 'validation_error', 'Idempotency-Key is too long');

    const userId = req.user?.id ?? 'anonymous';
    const path = req.url.split('?')[0];
    const requestHash = hashBody(req.body);
    const existing = db
      .prepare(
        'SELECT method, path, status_code, request_hash, response FROM idempotency WHERE key = ? AND user_id = ?',
      )
      .get(key, userId) as
      | { method: string; path: string; status_code: number; request_hash: string; response: string }
      | undefined;

    if (existing) {
      if (existing.method !== req.method || existing.path !== path || existing.request_hash !== requestHash) {
        throw new ApiError(
          409,
          'idempotency_conflict',
          `Idempotency-Key "${key}" was already used for a different ${existing.method} ${existing.path} request. ` +
            'Use a fresh key for a different request.',
        );
      }
      reply
        .code(existing.status_code)
        .header('Idempotency-Replayed', 'true')
        .type('application/json')
        .send(existing.response);
      return reply;
    }

    req.idempotencyKey = key;
  });

  app.addHook('onSend', async (req: FastifyRequest, reply: FastifyReply, payload) => {
    if (!req.idempotencyKey) return payload;
    if (reply.statusCode < 200 || reply.statusCode >= 300) return payload;
    if (typeof payload !== 'string') return payload;
    const userId = req.user?.id ?? 'anonymous';
    try {
      db.prepare(
        `INSERT OR IGNORE INTO idempotency (key, user_id, method, path, status_code, request_hash, response, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
      ).run(
        req.idempotencyKey,
        userId,
        req.method,
        req.url.split('?')[0],
        reply.statusCode,
        hashBody(req.body),
        payload,
        new Date().toISOString(),
      );
    } catch {
      // A replay that lost a race is harmless: the first response still wins.
    }
    return payload;
  });
}
