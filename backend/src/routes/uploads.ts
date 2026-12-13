import fs from 'node:fs';
import path from 'node:path';
import type { FastifyInstance } from 'fastify';
import { config } from '../config.js';
import { notFound } from '../lib/errors.js';

const TYPES: Record<string, string> = {
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.webp': 'image/webp',
  '.pdf': 'application/pdf',
};

/**
 * Read-only serving for uploaded evidence. Photo ids are 80-bit random, so the URL is
 * unguessable and can be used directly in an <img> tag, which cannot send a bearer token.
 */
export function registerUploadRoutes(app: FastifyInstance) {
  app.get('/uploads/:file', async (req, reply) => {
    const { file } = req.params as { file: string };
    if (!/^[A-Za-z0-9_-]+\.[a-z0-9]+$/.test(file)) throw notFound('File not found');
    const dir = path.resolve(config.uploadsDir);
    const full = path.join(dir, file);
    if (!full.startsWith(dir + path.sep)) throw notFound('File not found');
    if (!fs.existsSync(full)) throw notFound('File not found');
    const type = TYPES[path.extname(file).toLowerCase()] ?? 'application/octet-stream';
    reply.header('cache-control', 'public, max-age=31536000, immutable');
    return reply.type(type).send(fs.createReadStream(full));
  });
}
