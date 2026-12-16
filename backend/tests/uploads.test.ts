/**
 * /uploads used to be a public directory with a year-long cache: anyone holding a URL
 * could read a driver's ID card. These tests pin the rule that replaced it - a token is
 * required, and the file is readable only by its owner or by ops.
 */
import fs from 'node:fs';
import path from 'node:path';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { auth, login, makeApp, pngBuffer, type Harness } from './helpers.js';

let h: Harness;
let ops: string;
let driverPhone: string;
let driverToken: string;

beforeAll(async () => {
  h = await makeApp();
  ops = await login(h.app, '+201000000001');
});

afterAll(async () => {
  await h.app.close();
});

const get = (url: string, token?: string) =>
  h.app.inject({ method: 'GET', url, headers: token ? auth(token) : {} });

function kycDocument() {
  const row = h.db
    .prepare(
      "SELECT driver_id, id_front FROM kyc_submissions WHERE id_front IS NOT NULL ORDER BY submitted_at DESC LIMIT 1",
    )
    .get() as { driver_id: string; id_front: string } | undefined;
  expect(row).toBeTruthy();
  return row!;
}

describe('/uploads access', () => {
  it('refuses an unauthenticated read of a KYC document', async () => {
    const { id_front } = kycDocument();
    const res = await get(id_front);
    expect(res.statusCode).toBe(401);
    expect(res.json().error.code).toBe('unauthorized');
  });

  it('serves it to the driver who uploaded it, without public caching', async () => {
    const { driver_id, id_front } = kycDocument();
    const phone = (
      h.db.prepare('SELECT phone FROM users WHERE id = ?').get(driver_id) as { phone: string }
    ).phone;
    driverPhone = phone;
    driverToken = await login(h.app, phone);

    const res = await get(id_front, driverToken);
    expect(res.statusCode).toBe(200);
    expect(res.headers['cache-control']).toContain('no-store');
    expect(res.headers['cache-control']).not.toContain('public');
    expect(res.rawPayload.length).toBeGreaterThan(0);
  });

  it('serves it to ops, who has to review it', async () => {
    const { id_front } = kycDocument();
    const res = await get(id_front, ops);
    expect(res.statusCode).toBe(200);
    expect(res.rawPayload.length).toBeGreaterThan(0);
  });

  it('refuses it to another signed-in account', async () => {
    const { id_front } = kycDocument();
    const stranger = await login(h.app, '+201000000055');
    const res = await get(id_front, stranger);
    expect(res.statusCode).toBe(403);
    expect(res.json().error.code).toBe('forbidden');
  });

  it('serves a proof photo to both sides of the job and to nobody else', async () => {
    const proof = h.db
      .prepare(
        `SELECT p.id AS proof_id, p.job_id, j.shipper_id, j.driver_id
         FROM proofs p JOIN jobs j ON j.id = p.job_id
         WHERE j.driver_id IS NOT NULL LIMIT 1`,
      )
      .get() as { proof_id: string; job_id: string; shipper_id: string; driver_id: string };
    expect(proof).toBeTruthy();

    // The row is set up directly so this test is only about the access rule.
    const name = `proof-access-${Math.random().toString(36).slice(2)}.png`;
    const uploads = process.env.MOVZI_UPLOADS!;
    fs.mkdirSync(uploads, { recursive: true });
    fs.writeFileSync(path.join(uploads, name), await pngBuffer());
    const url = `/uploads/${name}`;
    h.db.prepare('UPDATE proofs SET photos = ? WHERE id = ?').run(JSON.stringify([url]), proof.proof_id);

    const shipperToken = await login(
      h.app,
      (h.db.prepare('SELECT phone FROM users WHERE id = ?').get(proof.shipper_id) as { phone: string }).phone,
    );
    const jobDriverToken = await login(
      h.app,
      (h.db.prepare('SELECT phone FROM users WHERE id = ?').get(proof.driver_id) as { phone: string }).phone,
    );

    expect((await get(url, shipperToken)).statusCode).toBe(200);
    expect((await get(url, jobDriverToken)).statusCode).toBe(200);
    expect((await get(url, ops)).statusCode).toBe(200);

    const stranger = await login(h.app, '+201000000056');
    expect((await get(url, stranger)).statusCode).toBe(403);
  });

  it('refuses a path that climbs out of the uploads directory', async () => {
    const res = await get('/uploads/..%2F..%2Fetc%2Fpasswd', ops);
    expect(res.statusCode).toBe(404);
  });

  it('refuses a file no table owns, even to a signed-in account', async () => {
    const uploads = process.env.MOVZI_UPLOADS!;
    fs.writeFileSync(path.join(uploads, 'orphan-file.png'), await pngBuffer());
    const res = await get('/uploads/orphan-file.png', driverToken);
    expect(res.statusCode).toBe(403);
  });
});
