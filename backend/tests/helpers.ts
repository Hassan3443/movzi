import os from 'node:os';
import path from 'node:path';
import type { FastifyInstance } from 'fastify';

const stamp = `${process.pid}-${Math.random().toString(36).slice(2)}`;
const dbPath = path.join(os.tmpdir(), `movzi-test-${stamp}.db`);
process.env.MOVZI_DB = dbPath;
process.env.MOVZI_UPLOADS = path.join(os.tmpdir(), `movzi-uploads-${stamp}`);
process.env.MOVZI_DEV = '1';
// The OTP hardening budgets are real limits and the suite signs in dozens of times from
// one address. They are opened wide here; tests/authHardening.test.ts sets them tight.
process.env.MOVZI_OTP_REQUEST_PER_PHONE = '10000';
process.env.MOVZI_OTP_REQUEST_PER_IP = '10000';
process.env.MOVZI_OTP_VERIFY_PER_PHONE = '10000';
process.env.MOVZI_OTP_VERIFY_PER_IP = '10000';

export interface Harness {
  app: FastifyInstance;
  db: any;
}

export async function makeApp(opts: { seed?: boolean } = {}): Promise<Harness> {
  const { buildApp } = await import('../src/app.js');
  const { openDb, migrate } = await import('../src/db/index.js');
  const db = openDb(dbPath);
  migrate(db);
  if (opts.seed !== false) {
    const { seed } = await import('../src/seed/seed.js');
    seed(db);
  }
  const app = await buildApp({ db });
  await app.ready();
  return { app, db };
}

export async function login(app: FastifyInstance, phone: string, role?: string): Promise<string> {
  const req = await app.inject({
    method: 'POST',
    url: '/api/v1/auth/otp/request',
    payload: { phone },
  });
  const body = req.json();
  const verify = await app.inject({
    method: 'POST',
    url: '/api/v1/auth/otp/verify',
    payload: { requestId: body.requestId, code: body.devCode, ...(role ? { role } : {}) },
  });
  if (verify.statusCode !== 200) throw new Error(`login failed: ${verify.body}`);
  return verify.json().token;
}

export const auth = (token: string) => ({ authorization: `Bearer ${token}` });

export interface QuoteOverrides {
  pickupZoneId?: string;
  dropoffZoneId?: string;
  items?: unknown[];
  needsLoadingHelp?: boolean;
  stairsFloors?: number;
}

export async function makeQuote(app: FastifyInstance, token: string, over: QuoteOverrides = {}) {
  const res = await app.inject({
    method: 'POST',
    url: '/api/v1/quotes',
    headers: auth(token),
    payload: {
      pickupZoneId: over.pickupZoneId ?? 'zn_nasr_city',
      dropoffZoneId: over.dropoffZoneId ?? 'zn_heliopolis',
      pickupAddress: '12 Abbas El Akkad, Nasr City',
      dropoffAddress: '5 Baghdad St, Heliopolis',
      scheduledAt: new Date(Date.now() + 86_400_000).toISOString(),
      items: over.items ?? [{ category: 'fridge', quantity: 1 }],
      needsLoadingHelp: over.needsLoadingHelp ?? false,
      stairsFloors: over.stairsFloors ?? 0,
      photoIds: [],
    },
  });
  if (res.statusCode !== 200) throw new Error(`quote failed: ${res.body}`);
  return res.json();
}

export async function makeJob(
  app: FastifyInstance,
  token: string,
  over: QuoteOverrides & { paymentMethod?: 'cod' | 'online' } = {},
) {
  const quote = await makeQuote(app, token, over);
  const res = await app.inject({
    method: 'POST',
    url: '/api/v1/jobs',
    headers: auth(token),
    payload: {
      quoteId: quote.quoteId,
      paymentMethod: over.paymentMethod ?? 'online',
      receiverName: 'Mona Hassan',
      receiverPhone: '+201000000010',
    },
  });
  if (res.statusCode !== 200) throw new Error(`job failed: ${res.body}`);
  return { quote, job: res.json() };
}

/** Multipart body builder so inject() can post files without a client library. */
export function multipart(
  fields: Record<string, string>,
  files: { field: string; filename: string; mime: string; data: Buffer }[],
): { payload: Buffer; headers: Record<string, string> } {
  const boundary = `----movzi${Math.random().toString(16).slice(2)}`;
  const parts: Buffer[] = [];
  for (const [name, value] of Object.entries(fields)) {
    parts.push(Buffer.from(`--${boundary}\r\nContent-Disposition: form-data; name="${name}"\r\n\r\n${value}\r\n`));
  }
  for (const f of files) {
    parts.push(
      Buffer.concat([
        Buffer.from(
          `--${boundary}\r\nContent-Disposition: form-data; name="${f.field}"; filename="${f.filename}"\r\nContent-Type: ${f.mime}\r\n\r\n`,
        ),
        f.data,
        Buffer.from('\r\n'),
      ]),
    );
  }
  parts.push(Buffer.from(`--${boundary}--\r\n`));
  return {
    payload: Buffer.concat(parts),
    headers: { 'content-type': `multipart/form-data; boundary=${boundary}` },
  };
}

/**
 * The goods at pickup, which every job must have before it can reach the dropoff: the proof
 * of delivery checks the baseline. Reads the pickup point itself so callers do not need it.
 */
export async function capturePickupCondition(
  app: FastifyInstance,
  driverToken: string,
  jobId: string,
  png: Buffer,
) {
  const view = await app.inject({ method: 'GET', url: `/api/v1/jobs/${jobId}`, headers: auth(driverToken) });
  const pickup = view.json().pickup as { lat: number; lng: number };
  const body = multipart({ lat: String(pickup.lat), lng: String(pickup.lng) }, [
    { field: 'photos', filename: 'c.png', mime: 'image/png', data: png },
  ]);
  return app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${jobId}/condition`,
    headers: { ...auth(driverToken), ...body.headers },
    payload: body.payload,
  });
}

export async function pngBuffer(): Promise<Buffer> {
  const { encodePng } = await import('../src/seed/images.js');
  return encodePng(8, 8, () => [200, 240, 75]);
}

export const SHIPPER_PHONE = '+201000000010';
export const SHIPPER2_PHONE = '+201000000011';
export const DRIVER_PHONE = '+201000000020';
export const DRIVER2_PHONE = '+201000000021';
export const OPS_PHONE = '+201000000001';

/**
 * The customer's confirmation, which is what completes a move now (decision 2): the
 * driver's proof leaves the job at delivered, and the person who owns the goods closes it.
 * Tests that walk a move to its end call this rather than expecting the proof to do it.
 */
export async function confirmReceipt(app: FastifyInstance, token: string, jobId: string) {
  const res = await app.inject({
    method: 'POST',
    url: `/api/v1/jobs/${jobId}/confirm-receipt`,
    headers: auth(token),
  });
  if (res.statusCode !== 200) throw new Error(`confirm receipt failed: ${res.body}`);
  return res.json();
}
