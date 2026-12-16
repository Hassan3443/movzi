import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { DRIVER_PHONE, SHIPPER_PHONE, auth, login, makeApp, makeJob, type Harness } from './helpers.js';

let h: Harness;
let shipper: string;
let driver: string;

beforeAll(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
  driver = await login(h.app, DRIVER_PHONE); // Mahmoud, V1, KYC approved
});

afterAll(async () => {
  await h.app.close();
});

const patchProfile = (payload: Record<string, unknown>) =>
  h.app.inject({ method: 'PATCH', url: '/api/v1/driver/profile', headers: auth(driver), payload });

describe('changing the vehicle on an approved driver', () => {
  it('leaves the approval alone when nothing about the vehicle changes', async () => {
    const before = await h.app.inject({ method: 'GET', url: '/api/v1/driver/profile', headers: auth(driver) });
    const same = await patchProfile({ plate: before.json().driverProfile.plate, vehicleCode: 'V1' });
    expect(same.statusCode).toBe(200);
    expect(same.json().reverificationRequired).toBe(false);
    expect(same.json().driverProfile.kycStatus).toBe('approved');
  });

  it('sends an approved driver back for KYC when the class or plate changes', async () => {
    const res = await patchProfile({ vehicleCode: 'V3', plate: 'XYZ 1234' });
    expect(res.statusCode).toBe(200);
    expect(res.json().reverificationRequired).toBe(true);
    expect(res.json().driverProfile.kycStatus).toBe('pending_kyc');
    expect(res.json().message).toMatch(/KYC/i);

    const row = h.db
      .prepare("SELECT kyc_status, kyc_reason, available FROM drivers WHERE user_id = 'usr_drv_mahmoud'")
      .get() as { kyc_status: string; kyc_reason: string | null; available: number };
    expect(row.kyc_status).toBe('pending_kyc');
    expect(row.kyc_reason).toBeTruthy();
    expect(row.available).toBe(0);
  });

  it('does not let that driver take work in the new class on the old approval', async () => {
    // A load big enough to price as a jumbo: the class the driver just switched to.
    const { job } = await makeJob(h.app, shipper, {
      pickupZoneId: 'zn_cairo_center',
      dropoffZoneId: 'zn_alexandria',
      items: [{ category: 'stock', quantity: 400 }],
    });
    expect(job.vehicle.code).toBe('V3');
    const accept = await h.app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${job.id}/accept`,
      headers: auth(driver),
    });
    expect(accept.statusCode).toBe(409);
    expect(accept.json().error.code).toBe('kyc_required');
  });
});
