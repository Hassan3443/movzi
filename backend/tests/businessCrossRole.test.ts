import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { makeApp, auth, multipart, pngBuffer, type Harness } from './helpers.js';
import {
  OWNER_PHONE,
  addBranch,
  bookShipment,
  quoteFor,
  signIn,
} from './businessHelpers.js';

/**
 * Section 20 and 26 (cross-application): one business shipment carried by a real
 * driver, watched by the company, finished by its owner and investigated by ops.
 *
 * The point of the test is that all four see the same move: the driver gets a
 * badge and the branch, never the company's internal note; the company's
 * dashboard and reports move with the job's state; the driver's wallet is written
 * by the same ledger the personal product uses; and ops can open the shipment.
 */

const DRIVER_PHONE = '+201000000020';
const OPS_PHONE = '+201000000001';

let harness: Harness;
let app: FastifyInstance;

beforeAll(async () => {
  harness = await makeApp();
  app = harness.app;
});

afterAll(async () => {
  await app.close();
});

describe('cross-application: business to driver to operations', () => {
  it('carries one company shipment through every role', async () => {
    const ownerToken = await signIn(app, OWNER_PHONE);
    const driverToken = await signIn(app, DRIVER_PHONE);
    const opsToken = await signIn(app, OPS_PHONE);
    const png = await pngBuffer();

    const orgRes = await app.inject({
      method: 'POST',
      url: '/api/v1/business/organizations',
      headers: auth(ownerToken),
      payload: { name: 'السعداوي للأثاث', category: 'furniture', area: 'العبور' },
    });
    const orgId = orgRes.json().organization.id;
    const branch = await addBranch(app, ownerToken, orgId, { name: 'معرض العبور' });

    // A load that fits the smallest class, so the seeded V1 driver can take it.
    const quote = await quoteFor(app, ownerToken, { items: [{ category: 'boxes', quantity: 3 }] });
    const booked = await bookShipment(app, ownerToken, orgId, branch.id, {
      quote,
      orderRef: 'ORD-9001',
      internalNotes: 'ده كلام داخلي للشركة بس',
      driverInstructions: 'اتصل قبل الوصول',
    });
    const jobId = booked.shipment.id;
    expect(booked.shipment.status).toBe('requested');

    // ---- the driver's side -------------------------------------------------
    const feed = await app.inject({ method: 'GET', url: '/api/v1/jobs', headers: auth(driverToken) });
    expect(feed.statusCode).toBe(200);
    const offer = feed.json().jobs.find((j: { id: string }) => j.id === jobId);
    expect(offer).toBeTruthy();
    // The badge and the branch reach the driver; the company's note does not.
    expect(offer.business.badge).toBe('طلب بيزنس');
    expect(offer.business.organizationName).toBe('السعداوي للأثاث');
    expect(offer.business.branchName).toBe('معرض العبور');
    expect(JSON.stringify(offer)).not.toContain('ده كلام داخلي');

    const accepted = await app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/accept`,
      headers: auth(driverToken),
    });
    expect(accepted.statusCode).toBe(200);
    expect(accepted.json().status).toBe('assigned');

    // ---- the company's dashboard follows -----------------------------------
    const dash = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}/dashboard`,
      headers: auth(ownerToken),
    });
    const active = dash.json().activeShipments.find((s: { id: string }) => s.id === jobId);
    expect(active.status).toBe('assigned');
    expect(active.driverId).toBeTruthy();

    // ---- the move itself ---------------------------------------------------
    const job = (
      await app.inject({ method: 'GET', url: `/api/v1/jobs/${jobId}`, headers: auth(driverToken) })
    ).json();
    const pickup = job.pickup as { lat: number; lng: number };
    const dropoff = job.dropoff as { lat: number; lng: number };

    const advance = (to: string) =>
      app.inject({
        method: 'POST',
        url: `/api/v1/jobs/${jobId}/advance`,
        headers: auth(driverToken),
        payload: { to },
      });

    expect((await advance('en_route_pickup')).statusCode).toBe(200);
    expect((await advance('at_pickup')).statusCode).toBe(200);
    const condition = multipart({ lat: String(pickup.lat), lng: String(pickup.lng) }, [
      { field: 'photos', filename: 'pickup.png', mime: 'image/png', data: png },
    ]);
    const conditioned = await app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/condition`,
      headers: { ...auth(driverToken), ...condition.headers },
      payload: condition.payload,
    });
    expect(conditioned.statusCode).toBe(200);
    expect((await advance('loaded')).statusCode).toBe(200);
    expect((await advance('in_transit')).statusCode).toBe(200);

    // Tracking: the company can follow the move it booked.
    const tracked = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}/shipments/${jobId}`,
      headers: auth(ownerToken),
    });
    expect(tracked.json().shipment.status).toBe('in_transit');

    expect((await advance('at_dropoff')).statusCode).toBe(200);

    // The delivery code is readable once the van is at the door, so it is read now.
    const atDoor = (
      await app.inject({ method: 'GET', url: `/api/v1/business/organizations/${orgId}/shipments/${jobId}/delivery-code`, headers: auth(ownerToken) })
    ).json();
    const otp = await app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/pod/otp`,
      headers: auth(driverToken),
      payload: { code: atDoor.code },
    });
    expect(otp.statusCode).toBe(200);
    const proof = multipart({ lat: String(dropoff.lat), lng: String(dropoff.lng) }, [
      { field: 'photos', filename: 'door.png', mime: 'image/png', data: png },
      { field: 'signature', filename: 'sign.png', mime: 'image/png', data: png },
    ]);
    const delivered = await app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/pod`,
      headers: { ...auth(driverToken), ...proof.headers },
      payload: proof.payload,
    });
    expect(delivered.statusCode).toBe(200);

    // The owner confirms receipt: the company closes its own move.
    const confirmed = await app.inject({
      method: 'POST',
      url: `/api/v1/business/organizations/${orgId}/shipments/${jobId}/confirm-receipt`,
      headers: auth(ownerToken),
    });
    expect(confirmed.statusCode).toBe(200);
    expect(confirmed.json().shipment.status).toBe('completed');

    // ---- the company's numbers move with it --------------------------------
    const after = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}/dashboard`,
      headers: auth(ownerToken),
    });
    expect(after.json().today.delivered).toBe(1);
    expect(after.json().today.spent).toBe(quote.total);

    const report = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}/reports?from=${encodeURIComponent(
        new Date(Date.now() - 86_400_000).toISOString(),
      )}&to=${encodeURIComponent(new Date(Date.now() + 86_400_000).toISOString())}`,
      headers: auth(ownerToken),
    });
    expect(report.json().totals.completed).toBe(1);
    expect(report.json().totals.completedCost).toBe(quote.total);
    expect(report.json().totals.completionRate).toBe(100);

    // ---- the driver's money is written by the same ledger ------------------
    const wallet = await app.inject({
      method: 'GET',
      url: '/api/v1/driver/wallet',
      headers: auth(driverToken),
    });
    expect(wallet.statusCode).toBe(200);
    const walletBody = JSON.stringify(wallet.json());
    expect(walletBody).toContain(jobId);

    // ---- ops can open the shipment and the company -------------------------
    const opsList = await app.inject({
      method: 'GET',
      url: '/api/v1/ops/businesses',
      headers: auth(opsToken),
    });
    expect(opsList.statusCode).toBe(200);
    expect(opsList.json().businesses.map((b: { id: string }) => b.id)).toContain(orgId);

    const opsDetail = await app.inject({
      method: 'GET',
      url: `/api/v1/ops/businesses/${orgId}`,
      headers: auth(opsToken),
    });
    expect(opsDetail.statusCode).toBe(200);
    const detail = opsDetail.json();
    expect(detail.shipments.map((s: { id: string }) => s.id)).toContain(jobId);
    expect(detail.members[0].role).toBe('owner');
    // The company's private customer directory is not part of what ops reads.
    expect(detail.customers).toBeUndefined();

    const opsJob = await app.inject({
      method: 'GET',
      url: `/api/v1/jobs/${jobId}`,
      headers: auth(opsToken),
    });
    expect(opsJob.statusCode).toBe(200);
    expect(opsJob.json().business.organizationName).toBe('السعداوي للأثاث');
  });

  it('suspends a company from operations and refuses its members until restored', async () => {
    const ownerToken = await signIn(app, OWNER_PHONE);
    const opsToken = await signIn(app, OPS_PHONE);
    const orgRes = await app.inject({
      method: 'POST',
      url: '/api/v1/business/organizations',
      headers: auth(ownerToken),
      payload: { name: 'شركة الإيقاف', category: 'furniture' },
    });
    const orgId = orgRes.json().organization.id;

    const suspend = await app.inject({
      method: 'POST',
      url: `/api/v1/ops/businesses/${orgId}/suspend`,
      headers: auth(opsToken),
      payload: { reason: 'شكاوى متكررة على التحميل' },
    });
    expect(suspend.statusCode).toBe(200);

    const refused = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}`,
      headers: auth(ownerToken),
    });
    expect(refused.statusCode).toBe(403);
    expect(refused.json().error.code).toBe('org_suspended');

    const restore = await app.inject({
      method: 'POST',
      url: `/api/v1/ops/businesses/${orgId}/restore`,
      headers: auth(opsToken),
    });
    expect(restore.statusCode).toBe(200);
    const back = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}`,
      headers: auth(ownerToken),
    });
    expect(back.statusCode).toBe(200);

    // The suspension is in the company's own audit trail, with its reason.
    const auditRes = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}/audit`,
      headers: auth(ownerToken),
    });
    const actions = auditRes.json().events.map((e: { action: string }) => e.action);
    expect(actions).toContain('organization.suspended');
    expect(actions).toContain('organization.restored');
  });

  it('keeps a driver out of the business API', async () => {
    const driverToken = await signIn(app, DRIVER_PHONE);
    const res = await app.inject({
      method: 'GET',
      url: '/api/v1/business/workspaces',
      headers: auth(driverToken),
    });
    // A driver has no memberships: the list is their personal account only, and
    // every company route answers 404 rather than showing a company they are not in.
    expect(res.statusCode).toBe(200);
    expect(res.json().workspaces).toHaveLength(0);
  });
});
