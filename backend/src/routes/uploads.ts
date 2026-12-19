import fs from 'node:fs';
import path from 'node:path';
import type { FastifyInstance } from 'fastify';
import { config } from '../config.js';
import { forbidden, notFound, unauthorized } from '../lib/errors.js';
import { makeAuth } from '../lib/auth.js';
import { verifyFileSignature } from '../lib/signed.js';
import type { DB } from '../db/index.js';

const TYPES: Record<string, string> = {
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.webp': 'image/webp',
  '.pdf': 'application/pdf',
};

/**
 * Who may read an uploaded file: ops and admin see everything, everyone else sees only
 * files they own. Ownership comes from the tables that record who uploaded what, so a
 * file with no owner row (or one this code does not know about) is not readable.
 */
export function canReadFile(db: DB, user: { id: string; role: string }, file: string): boolean {
  if (user.role === 'ops' || user.role === 'admin') return true;
  const url = `/uploads/${file}`;

  const photo = db.prepare('SELECT owner_id FROM photos WHERE path = ?').get(url) as
    | { owner_id: string }
    | undefined;
  if (photo) return photo.owner_id === user.id;

  const kyc = db
    .prepare(
      `SELECT driver_id FROM kyc_submissions
       WHERE id_front = ? OR id_back = ? OR licence = ? OR vehicle_registration = ? OR vehicle_photo = ?
       ORDER BY submitted_at DESC LIMIT 1`,
    )
    .get(url, url, url, url, url) as { driver_id: string } | undefined;
  if (kyc) return kyc.driver_id === user.id;

  // Proof of delivery photos and the signature belong to both sides of the job.
  const proof = db
    .prepare(
      `SELECT j.shipper_id, j.driver_id FROM proofs p JOIN jobs j ON j.id = p.job_id
       WHERE p.photos LIKE ? OR p.condition_photos LIKE ? OR p.signature_path = ?
       LIMIT 1`,
    )
    .get(`%${file}%`, `%${file}%`, url) as { shipper_id: string; driver_id: string | null } | undefined;
  if (proof) return proof.shipper_id === user.id || proof.driver_id === user.id;

  return false;
}

/**
 * Read-only serving for uploaded evidence: KYC documents and proof-of-delivery photos.
 * Every request needs a bearer token and the caller must own the file or be ops, so a
 * leaked or shared URL is not enough. Caching is private: a shared cache must not keep
 * a document after the token that fetched it has gone.
 */
export function registerUploadRoutes(app: FastifyInstance, db: DB, auth: ReturnType<typeof makeAuth>) {
  // A signed URL, so an <img> tag can show a proof photo without a bearer token.
  // The signature covers the file name and an expiry; nothing else is public.
  app.get('/public/proof/:file', async (req, reply) => {
    const { file } = req.params as { file: string };
    const { exp, sig } = req.query as { exp?: string; sig?: string };
    if (!/^[A-Za-z0-9_-]+\.[a-z0-9]+$/.test(file)) throw notFound('File not found');
    if (!verifyFileSignature(file, exp, sig)) throw forbidden('This link has expired');

    const dir = path.resolve(config.uploadsDir);
    const full = path.join(dir, file);
    if (!full.startsWith(dir + path.sep)) throw notFound('File not found');
    if (!fs.existsSync(full)) throw notFound('File not found');

    const type = TYPES[path.extname(file).toLowerCase()] ?? 'application/octet-stream';
    reply.header('cache-control', 'private, max-age=600');
    reply.header('x-content-type-options', 'nosniff');
    // The signature is the permission and no cookie rides along, so any origin may
    // read it. Without this the app's own origin is refused and every thumbnail
    // falls back to a placeholder - which is what the customer was seeing.
    reply.header('access-control-allow-origin', '*');
    return reply.type(type).send(fs.createReadStream(full));
  });

  app.get('/uploads/:file', async (req, reply) => {
    const header = req.headers.authorization;
    const token = header?.startsWith('Bearer ') ? header.slice('Bearer '.length).trim() : '';
    if (!token) throw unauthorized('Sign in to read this file');
    const user = auth.userForToken(token);
    if (!user) throw unauthorized('Bearer token is invalid or expired');

    const { file } = req.params as { file: string };
    if (!/^[A-Za-z0-9_-]+\.[a-z0-9]+$/.test(file)) throw notFound('File not found');
    if (!canReadFile(db, user, file)) throw forbidden('This file belongs to another account');

    const dir = path.resolve(config.uploadsDir);
    const full = path.join(dir, file);
    if (!full.startsWith(dir + path.sep)) throw notFound('File not found');
    if (!fs.existsSync(full)) throw notFound('File not found');

    const type = TYPES[path.extname(file).toLowerCase()] ?? 'application/octet-stream';
    reply.header('cache-control', 'private, no-store');
    reply.header('x-content-type-options', 'nosniff');
    return reply.type(type).send(fs.createReadStream(full));
  });
}
