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

/**
 * A page of a queue, as the operations desks ask for it (decision 4). The desks offer
 * 20, 50 and 100 records; anything else is clamped to the default rather than trusted,
 * because a caller asking for 10 000 rows is asking for the whole table in memory.
 */
export interface PageQuery {
  page: number;
  pageSize: number;
  search: string | null;
}

export const PAGE_SIZES = [20, 50, 100] as const;
export const DEFAULT_PAGE_SIZE = 20;

export function parsePage(q: Record<string, unknown>): PageQuery {
  const rawSize = Number(q.pageSize ?? 20);
  const pageSize = (PAGE_SIZES as readonly number[]).includes(rawSize) ? rawSize : DEFAULT_PAGE_SIZE;
  const rawPage = Number(q.page ?? 1);
  const page = Number.isFinite(rawPage) ? Math.max(1, Math.floor(rawPage)) : 1;
  const rawSearch = typeof q.q === 'string' ? q.q.trim() : '';
  return { page, pageSize, search: rawSearch ? rawSearch.slice(0, 120) : null };
}

export interface PageMeta {
  page: number;
  pageSize: number;
  total: number;
  pages: number;
  hasMore: boolean;
}

/** The counts the desk shows beside the rows: current page, total, whether more follow. */
export function pageMeta(total: number, q: PageQuery): PageMeta {
  const pages = Math.max(1, Math.ceil(total / q.pageSize));
  return {
    page: q.page,
    pageSize: q.pageSize,
    total,
    pages,
    hasMore: q.page * q.pageSize < total,
  };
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
