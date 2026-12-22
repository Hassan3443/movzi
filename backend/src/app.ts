import path from 'node:path';
import Fastify, { type FastifyInstance } from 'fastify';
import multipart from '@fastify/multipart';
import rateLimit from '@fastify/rate-limit';
import fastifyStatic from '@fastify/static';
import { config } from './config.js';
import { migrate, openDb, type DB } from './db/index.js';
import { ApiError } from './lib/errors.js';
import { makeAuth } from './lib/auth.js';
import { trustProxySetting } from './lib/proxyTrust.js';
import { registerCors } from './lib/cors.js';
import { registerIdempotency } from './lib/idempotency.js';
import { registerAuthRoutes } from './routes/auth.js';
import { registerZoneRoutes } from './routes/zones.js';
import { registerQuoteRoutes } from './routes/quotes.js';
import { registerJobRoutes } from './routes/jobs.js';
import { registerPodRoutes } from './routes/pod.js';
import { registerDriverRoutes } from './routes/driver.js';
import { registerOpsRoutes, registerOpsBusinessRoutes } from './routes/ops.js';
import { registerUploadRoutes } from './routes/uploads.js';
import { registerReceiptRoutes } from './routes/receipt.js';
import { registerTrackRoutes } from './routes/track.js';
import { registerComplaintRoutes } from './routes/complaints.js';
import { registerCaseworkRoutes } from './routes/casework.js';
import {
  registerBusinessRoutes,
  registerBusinessLocationRoutes,
  registerBusinessShipmentRoutes,
  registerBusinessOverviewRoutes,
} from './routes/business.js';

export interface BuildOptions {
  db?: DB;
  dbPath?: string;
  logger?: boolean;
}

export async function buildApp(opts: BuildOptions = {}): Promise<FastifyInstance> {
  const db = opts.db ?? openDb(opts.dbPath ?? config.dbPath);
  migrate(db);

  const app = Fastify({
    logger: opts.logger ?? false,
    bodyLimit: 2 * 1024 * 1024,
    trustProxy: trustProxySetting(config.trustProxy),
  });

  await app.register(multipart, {
    limits: { fileSize: 10 * 1024 * 1024, files: 8, fields: 30 },
  });

  // Opt-in only: a route asks for a limit in its own config, nothing else is capped.
  await app.register(rateLimit, { global: false });

  const auth = makeAuth(db);

  app.setErrorHandler((err, req, reply) => {
    if (err instanceof ApiError) {
      reply.code(err.status).type('application/json').send(err.toBody());
      return;
    }
    const anyErr = err as { statusCode?: number; code?: string; message?: string; validation?: unknown };
    if (anyErr.validation) {
      reply.code(400).send({
        error: { code: 'validation_error', message: anyErr.message ?? 'Invalid request' },
      });
      return;
    }
    if (anyErr.statusCode && anyErr.statusCode >= 400 && anyErr.statusCode < 500) {
      reply.code(anyErr.statusCode).send({
        error: { code: anyErr.code === 'FST_ERR_CTP_INVALID_JSON_BODY' ? 'validation_error' : 'validation_error', message: anyErr.message ?? 'Bad request' },
      });
      return;
    }
    req.log?.error?.(err);
    // eslint-disable-next-line no-console
    console.error('[movzi] unhandled error', err);
    reply.code(500).send({ error: { code: 'internal_error', message: 'Something went wrong' } });
  });

  // CORS before authentication: a browser's preflight carries no Authorization header, so
  // it has to be answered before the auth hook can reject it.
  registerCors(app, { origins: config.corsOrigins, dev: config.dev });

  // Authentication is global and fail-closed: a route is public only if it is listed.
  app.addHook('onRequest', auth.authenticate);
  registerIdempotency(app, db);

  app.get('/api/v1/health', async () => ({ ok: true, service: 'movzi', version: '1.0.0' }));

  // Public, read-only runtime facts the browser needs before it acts. `demo` is what lets
  // the demo simulate a position, and the UI has to say so on screen when it does.
  app.get('/api/v1/config', async () => ({
    demo: config.demo,
    currency: config.currency,
    podGeofenceMeters: config.podGeofenceMeters,
  }));

  registerUploadRoutes(app, db, auth);
  registerReceiptRoutes(app, db);

  await app.register(
    async (api) => {
      registerAuthRoutes(api, db, auth);
      registerZoneRoutes(api, db);
      registerQuoteRoutes(api, db, auth);
      registerJobRoutes(api, db, auth);
      registerPodRoutes(api, db, auth);
      registerDriverRoutes(api, db, auth);
      registerOpsRoutes(api, db, auth);
      registerOpsBusinessRoutes(api, db, auth);
      registerTrackRoutes(api, db);
      registerComplaintRoutes(api, db, auth);
      registerCaseworkRoutes(api, db, auth);
      // MOVZI Business. Four modules, one company: workspaces, the company itself,
      // its branches and customers, its shipments, and its numbers.
      registerBusinessRoutes(api, db, auth);
      registerBusinessLocationRoutes(api, db, auth);
      registerBusinessShipmentRoutes(api, db, auth);
      registerBusinessOverviewRoutes(api, db, auth);
    },
    { prefix: '/api/v1' },
  );

  // The demo app. Plain HTML/CSS/JS, no build step.
  await app.register(fastifyStatic, {
    root: config.publicDir,
    prefix: '/',
    index: ['index.html'],
    wildcard: false,
  });
  app.setNotFoundHandler((req, reply) => {
    if (req.method === 'GET' && !req.url.startsWith('/api/') && !req.url.startsWith('/uploads/')) {
      return reply.sendFile('index.html');
    }
    reply.code(404).send({ error: { code: 'not_found', message: `No route for ${req.method} ${req.url}` } });
  });

  app.addHook('onClose', async () => {
    if (!opts.db) db.close();
  });

  return app;
}

export { config };
