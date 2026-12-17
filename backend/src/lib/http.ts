import type { FastifyRequest } from 'fastify';
import { badRequest } from './errors.js';

export interface Paging {
  limit: number;
  cursor: string | null;
}

export function parsePaging(q: Record<string, unknown>): Paging {
  const rawLimit = Number(q.limit ?? 20);
  const limit = Number.isFinite(rawLimit) ? Math.min(100, Math.max(1, Math.floor(rawLimit))) : 20;
  const cursor = typeof q.cursor === 'string' && q.cursor ? q.cursor : null;
  return { limit, cursor };
}

export function encodeCursor(createdAt: string, id: string): string {
  return Buffer.from(`${createdAt}|${id}`, 'utf8').toString('base64url');
}

export function decodeCursor(cursor: string | null): { createdAt: string; id: string } | null {
  if (!cursor) return null;
  try {
    const [createdAt, id] = Buffer.from(cursor, 'base64url').toString('utf8').split('|');
    if (!createdAt || !id) return null;
    return { createdAt, id };
  } catch {
    throw badRequest('Invalid cursor');
  }
}

/** WHERE fragment + params for keyset pagination over (created_at DESC, id DESC). */
export function keyset(cursor: string | null, prefix = ''): { sql: string; params: string[] } {
  const c = decodeCursor(cursor);
  if (!c) return { sql: '', params: [] };
  const p = prefix ? `${prefix}.` : '';
  return {
    sql: ` AND (${p}created_at < ? OR (${p}created_at = ? AND ${p}id < ?))`,
    params: [c.createdAt, c.createdAt, c.id],
  };
}

export function nextCursorFor(
  rows: { created_at: string; id: string }[],
  limit: number,
): string | null {
  if (rows.length < limit) return null;
  const last = rows[rows.length - 1];
  return encodeCursor(last.created_at, last.id);
}

export function body<T>(req: FastifyRequest): T {
  if (!req.body || typeof req.body !== 'object') throw badRequest('JSON body required');
  return req.body as T;
}
