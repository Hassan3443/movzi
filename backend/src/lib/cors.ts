/**
 * Cross-origin access for the browser app.
 *
 * The API is same-origin for the demo shell, but a Flutter web build is served from
 * somewhere else entirely, and a browser will not let it call this API without CORS. Two
 * rules shape this file:
 *
 *   off by default    nothing is allowed unless MOVZI_CORS_ORIGINS names it, so shipping
 *                     without the variable cannot open the API to every page on the web.
 *   never a wildcard  the origin is echoed only when it is on the list. No
 *                     `Access-Control-Allow-Origin: *`, and no reflection of whatever
 *                     Origin header arrives.
 *
 * Development also allows http://localhost:<port> and http://127.0.0.1:<port> on any port,
 * because `flutter run -d chrome` picks a random one. That allowance needs MOVZI_DEV=1 and
 * is never part of a deployment.
 */
import type { FastifyInstance, FastifyReply, FastifyRequest } from 'fastify';

/** Methods the app uses. OPTIONS is here for the preflight itself. */
const ALLOWED_METHODS = 'GET,POST,PATCH,DELETE,OPTIONS';

/**
 * The request headers the app actually sends: the bearer token, JSON bodies, the
 * idempotency key on mutations, and the two the browser adds on its own.
 */
const ALLOWED_HEADERS = 'authorization,content-type,idempotency-key,accept,accept-language';

/** How long a browser may cache one preflight answer, in seconds. */
const MAX_AGE_SECONDS = 600;

const DEV_ORIGIN = /^http:\/\/(localhost|127\.0\.0\.1)(:\d{1,5})?$/;

export interface CorsOptions {
  /** Exact origins from MOVZI_CORS_ORIGINS. */
  origins: string[];
  /** MOVZI_DEV=1: also allow any localhost / 127.0.0.1 port. */
  dev: boolean;
}

export function originAllowed(origin: string, opts: CorsOptions): boolean {
  const value = origin.trim().toLowerCase();
  if (opts.origins.some((o) => o.toLowerCase() === value)) return true;
  return opts.dev && DEV_ORIGIN.test(value);
}

/**
 * Answers the preflight and stamps the CORS headers, before authentication: a preflight
 * carries no Authorization header, so it must never reach the auth hook.
 *
 * A disallowed origin gets no CORS headers at all (the browser then blocks the response)
 * and its preflight is a plain 403, which is what the browser reports as a CORS failure.
 */
export function registerCors(app: FastifyInstance, opts: CorsOptions): void {
  const decide = (req: FastifyRequest): { origin: string; allowed: boolean } | null => {
    const origin = req.headers.origin;
    if (!origin) return null;
    // The demo shell is served from this origin, so only the API needs to answer for it.
    if (!req.url.startsWith('/api/')) return null;
    return { origin, allowed: originAllowed(origin, opts) };
  };

  app.addHook('onRequest', async (req: FastifyRequest, reply: FastifyReply) => {
    const decision = decide(req);
    if (!decision) return;

    if (!decision.allowed) {
      if (req.method === 'OPTIONS') {
        reply.code(403).send({
          error: {
            code: 'forbidden',
            message: `Origin ${decision.origin} is not allowed to call this API`,
          },
        });
      }
      return;
    }

    reply.header('access-control-allow-origin', decision.origin);
    // The answer depends on the Origin header, so caches must not share it. Appended to any
    // Vary already on the reply (compression, for one) rather than replacing it.
    const existing = String(reply.getHeader('vary') ?? '');
    if (!/\borigin\b/i.test(existing)) {
      reply.header('vary', existing ? `${existing}, Origin` : 'Origin');
    }

    if (req.method === 'OPTIONS') {
      reply.header('access-control-allow-methods', ALLOWED_METHODS);
      reply.header('access-control-allow-headers', ALLOWED_HEADERS);
      reply.header('access-control-max-age', String(MAX_AGE_SECONDS));
      reply.code(204).send();
    }
  });
}
