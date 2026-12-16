import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import {
  DRIVER_PHONE,
  DRIVER2_PHONE,
  OPS_PHONE,
  SHIPPER2_PHONE,
  SHIPPER_PHONE,
  auth,
  login,
  makeApp,
  makeJob,
  type Harness,
} from './helpers.js';

let h: Harness;
let shipper: string;
let shipper2: string;
let driver: string;
let driver2: string;
let ops: string;

beforeAll(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  shipper2 = await login(h.app, SHIPPER2_PHONE);
  driver = await login(h.app, DRIVER_PHONE);
  driver2 = await login(h.app, DRIVER2_PHONE);
  ops = await login(h.app, OPS_PHONE);
});

afterAll(async () => {
  await h.app.close();
});

describe('auth', () => {
  it('requests an OTP and returns a dev code only in dev mode', async () => {
    const res = await h.app.inject({
      method: 'POST',
      url: '/api/v1/auth/otp/request',
      payload: { phone: '01000000010' },
    });
    expect(res.statusCode).toBe(200);
    const body = res.json();
    expect(body.requestId).toBeTruthy();
    expect(body.expiresAt).toBeTruthy();
    expect(body.devCode).toMatch(/^\d{6}$/);
  });

  it('rejects a phone that is not Egyptian', async () => {
    const res = await h.app.inject({
      method: 'POST',
      url: '/api/v1/auth/otp/request',
      payload: { phone: '12345' },
    });
    expect(res.statusCode).toBe(400);
    expect(res.json().error.code).toBe('validation_error');
  });

  it('rejects a wrong code', async () => {
    const req = await h.app.inject({
      method: 'POST',
      url: '/api/v1/auth/otp/request',
      payload: { phone: SHIPPER_PHONE },
    });
    const { requestId, devCode } = req.json();
    const res = await h.app.inject({
      method: 'POST',
      url: '/api/v1/auth/otp/verify',
      payload: { requestId, code: devCode === '999999' ? '111111' : '999999' },
    });
    expect(res.statusCode).toBe(401);
    expect(res.json().error.code).toBe('otp_invalid');
  });

  it('rejects an expired code', async () => {
    const req = await h.app.inject({
      method: 'POST',
      url: '/api/v1/auth/otp/request',
      payload: { phone: SHIPPER_PHONE },
    });
    const { requestId, devCode } = req.json();
    h.db.prepare('UPDATE otp_requests SET expires_at = ? WHERE id = ?').run(
      new Date(Date.now() - 60_000).toISOString(),
      requestId,
    );
    const res = await h.app.inject({
      method: 'POST',
      url: '/api/v1/auth/otp/verify',
      payload: { requestId, code: devCode },
    });
    expect(res.statusCode).toBe(401);
    expect(res.json().error.code).toBe('otp_expired');
  });

  it('refuses to reuse a consumed code', async () => {
    const req = await h.app.inject({
      method: 'POST',
      url: '/api/v1/auth/otp/request',
      payload: { phone: SHIPPER_PHONE },
    });
    const { requestId, devCode } = req.json();
    const first = await h.app.inject({
      method: 'POST',
      url: '/api/v1/auth/otp/verify',
      payload: { requestId, code: devCode },
    });
    expect(first.statusCode).toBe(200);
    const second = await h.app.inject({
      method: 'POST',
      url: '/api/v1/auth/otp/verify',
      payload: { requestId, code: devCode },
    });
    expect(second.statusCode).toBe(401);
  });

  it('creates a driver profile in pending_kyc on driver signup', async () => {
    const req = await h.app.inject({
      method: 'POST',
      url: '/api/v1/auth/otp/request',
      payload: { phone: '+201055500001' },
    });
    const { requestId, devCode } = req.json();
    const res = await h.app.inject({
      method: 'POST',
      url: '/api/v1/auth/otp/verify',
      payload: { requestId, code: devCode, role: 'driver', name: 'New Driver' },
    });
    expect(res.statusCode).toBe(200);
    expect(res.json().user.role).toBe('driver');
    const me = await h.app.inject({
      method: 'GET',
      url: '/api/v1/me',
      headers: auth(res.json().token),
    });
    expect(me.json().driverProfile.kycStatus).toBe('pending_kyc');
  });

  it('does not let anyone self-register as ops or admin', async () => {
    const req = await h.app.inject({
      method: 'POST',
      url: '/api/v1/auth/otp/request',
      payload: { phone: '+201055500002' },
    });
    const { requestId, devCode } = req.json();
    const res = await h.app.inject({
      method: 'POST',
      url: '/api/v1/auth/otp/verify',
      payload: { requestId, code: devCode, role: 'ops' },
    });
    expect(res.statusCode).toBe(403);
  });

  it('requires a bearer token', async () => {
    const res = await h.app.inject({ method: 'GET', url: '/api/v1/jobs' });
    expect(res.statusCode).toBe(401);
    const bad = await h.app.inject({
      method: 'GET',
      url: '/api/v1/jobs',
      headers: { authorization: 'Bearer nonsense' },
    });
    expect(bad.statusCode).toBe(401);
  });

  it('returns the signed-in user with the driver profile', async () => {
    const res = await h.app.inject({ method: 'GET', url: '/api/v1/me', headers: auth(driver) });
    expect(res.json().user.role).toBe('driver');
    expect(res.json().driverProfile.vehicleCode).toBe('V1');
    expect(res.json().driverProfile.kycStatus).toBe('approved');
  });
});

describe('role isolation', () => {
  it('stops a shipper reading another shipper job', async () => {
    const { job } = await makeJob(h.app, shipper);
    const own = await h.app.inject({
      method: 'GET',
      url: `/api/v1/jobs/${job.id}`,
      headers: auth(shipper),
    });
    expect(own.statusCode).toBe(200);

    const other = await h.app.inject({
      method: 'GET',
      url: `/api/v1/jobs/${job.id}`,
      headers: auth(shipper2),
    });
    expect(other.statusCode).toBe(403);
    expect(other.json().error.code).toBe('forbidden');

    // And the list is scoped, not just the detail route.
    const list = await h.app.inject({ method: 'GET', url: '/api/v1/jobs', headers: auth(shipper2) });
    const ids = list.json().jobs.map((j: { id: string }) => j.id);
    expect(ids).not.toContain(job.id);
  });

  it('stops a driver reading another driver job', async () => {
    const { job } = await makeJob(h.app, shipper);
    const accepted = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/accept`,
      headers: auth(driver),
    });
    expect(accepted.statusCode).toBe(200);

    const stranger = await h.app.inject({
      method: 'GET',
      url: `/api/v1/jobs/${job.id}`,
      headers: auth(driver2),
    });
    expect(stranger.statusCode).toBe(403);
    expect(stranger.json().error.code).toBe('forbidden');

    const list = await h.app.inject({ method: 'GET', url: '/api/v1/jobs', headers: auth(driver2) });
    const ids = list.json().jobs.map((j: { id: string }) => j.id);
    expect(ids).not.toContain(job.id);
  });

  it('keeps drivers out of ops routes and shippers out of driver routes', async () => {
    for (const [token, url] of [
      [driver, '/api/v1/ops/stats'],
      [shipper, '/api/v1/ops/kyc'],
      [shipper, '/api/v1/driver/wallet'],
      [driver, '/api/v1/driver/kyc'],
    ] as [string, string][]) {
      const res = await h.app.inject({ method: 'GET', url, headers: auth(token) });
      expect([403, 404, 405]).toContain(res.statusCode);
    }
    const opsStats = await h.app.inject({ method: 'GET', url: '/api/v1/ops/stats', headers: auth(ops) });
    expect(opsStats.statusCode).toBe(200);
  });
});
