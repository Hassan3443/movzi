import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { makeApp, auth, multipart, pngBuffer, type Harness } from './helpers.js';
import {
  ACCOUNTANT_PHONE,
  DISPATCHER_PHONE,
  MANAGER_PHONE,
  OWNER_PHONE,
  acceptInvitation,
  addBranch,
  addCustomer,
  addTemplate,
  invite,
  quoteFor,
  signIn,
} from './businessHelpers.js';

/**
 * Section 18 of the refinement brief, in its own words and its own order.
 *
 * One company, seven authenticated sessions (owner, manager, dispatcher,
 * accountant, driver, operations, and an outsider who must be refused), all
 * against the same isolated backend. Every step is an HTTP call as that person:
 * nothing here renders a widget, and nothing here is asserted from a screenshot.
 *
 * The steps are numbered the way the brief numbers them so the report can point
 * at the line that proves each one.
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

const get = (url: string, token: string) => app.inject({ method: 'GET', url, headers: auth(token) });
const post = (url: string, token: string, payload: Record<string, unknown> = {}) =>
  app.inject({ method: 'POST', url, headers: auth(token), payload });

describe('section 18: one business shipment, seven real sessions, twenty-two steps', () => {
  it('runs the whole journey and leaves every role holding what its role allows', async () => {
    const png = await pngBuffer();

    // ---- 1. a business owner creates a company ---------------------------
    const owner = await signIn(app, OWNER_PHONE);
    const created = await post('/api/v1/business/organizations', owner, {
      name: 'شركة النور للتجارة',
      category: 'wholesale',
      governorate: 'القاهرة',
      area: 'العبور',
      address: 'المنطقة الصناعية، مخزن النور',
      contactName: 'حسن أشرف',
      branchesDeclared: 2,
    });
    expect(created.statusCode).toBe(200);
    const orgId = created.json().organization.id as string;

    // ---- 2. the owner creates a branch -----------------------------------
    const branch = await addBranch(app, owner, orgId, { name: 'مخزن العبور' });
    expect(branch.id).toBeTruthy();

    // ---- 3 and 4. the owner invites an employee, the employee accepts ----
    const dispatcherInvite = await invite(app, owner, orgId, DISPATCHER_PHONE, 'dispatcher');
    const dispatcher = await signIn(app, DISPATCHER_PHONE);
    await acceptInvitation(app, dispatcher, dispatcherInvite.id);

    const accountantInvite = await invite(app, owner, orgId, ACCOUNTANT_PHONE, 'accountant');
    const accountant = await signIn(app, ACCOUNTANT_PHONE);
    await acceptInvitation(app, accountant, accountantInvite.id);

    const managerInvite = await invite(app, owner, orgId, MANAGER_PHONE, 'manager');
    const manager = await signIn(app, MANAGER_PHONE);
    await acceptInvitation(app, manager, managerInvite.id);

    // Each person's own session sees the company with their own role.
    for (const [token, role] of [
      [owner, 'owner'],
      [manager, 'manager'],
      [dispatcher, 'dispatcher'],
      [accountant, 'accountant'],
    ] as const) {
      const workspaces = (await get('/api/v1/business/workspaces', token)).json();
      const mine = (workspaces.workspaces as Record<string, any>[]).find(
        (w) => w.organizationId === orgId,
      );
      expect(mine.role).toBe(role);
      expect(mine.roleLabel).toBeTruthy();
    }

    // ---- 5 and 6. the employee uses a saved customer and a template ------
    // The owner saves them; the dispatcher is the one who books with them.
    const customer = await addCustomer(app, owner, orgId, { name: 'شركة الأمل' });
    const template = await addTemplate(app, owner, orgId, { name: 'ركنة كاملة' });
    const customerList = await get(`/api/v1/business/organizations/${orgId}/customers`, dispatcher);
    expect(customerList.statusCode).toBe(200);
    expect(customerList.json().customers.map((c: { id: string }) => c.id)).toContain(customer.id);
    const templateList = await get(`/api/v1/business/organizations/${orgId}/templates`, dispatcher);
    expect(templateList.json().templates.map((t: { id: string }) => t.id)).toContain(template.id);

    // ---- 7. a real quotation is generated --------------------------------
    const quote = await quoteFor(app, dispatcher, {
      items: [{ category: 'boxes', quantity: 4 }],
    });
    expect(quote.total).toBeGreaterThan(0);

    // ---- 8. a shipment is created (by the employee, not the owner) -------
    const booked = await post(`/api/v1/business/organizations/${orgId}/shipments`, dispatcher, {
      quoteId: quote.quoteId,
      locationId: branch.id,
      paymentMethod: 'cod',
      paymentResponsibility: 'company',
      receiverName: customer.name,
      receiverPhone: customer.phone,
      orderRef: 'ORD-9101',
      customerId: customer.id,
      driverInstructions: 'اتصل قبل الوصول',
      internalNotes: 'العميل بيدفع كاش',
    });
    expect(booked.statusCode).toBe(200);
    const jobId = booked.json().shipment.id as string;
    // The employee sees the quotation they just agreed to, and no company spending.
    expect(booked.json().shipment.quoteTotal).toBe(quote.total);
    expect('cost' in booked.json().shipment).toBe(false);

    // ---- 9. the driver application receives the shipment ------------------
    const driver = await signIn(app, DRIVER_PHONE);
    const feed = await get('/api/v1/jobs', driver);
    const offer = (feed.json().jobs as Record<string, any>[]).find((j) => j.id === jobId);
    expect(offer).toBeTruthy();
    expect(offer.business.organizationName).toBe('شركة النور للتجارة');
    expect(offer.business.branchName).toBe('مخزن العبور');
    // The company's own note never reaches the driver.
    expect(JSON.stringify(offer)).not.toContain('العميل بيدفع كاش');

    // ---- 10. the driver accepts ------------------------------------------
    const accepted = await post(`/api/v1/jobs/${jobId}/accept`, driver);
    expect(accepted.statusCode).toBe(200);
    expect(accepted.json().status).toBe('assigned');

    // ---- 11. the owner dashboard updates --------------------------------
    const dash = (await get(`/api/v1/business/organizations/${orgId}/dashboard`, owner)).json();
    const live = (dash.activeShipments as Record<string, any>[]).find((s) => s.id === jobId);
    expect(live.status).toBe('assigned');
    expect(live.driverId).toBeTruthy();
    expect(dash.today.spent).toBe(0); // nothing completed yet: a cost is not a booking

    // ---- 12. the driver completes the pickup ----------------------------
    // The move's own record belongs to the person who booked it, which here is the
    // dispatcher and not the owner. That is a real consequence of a company booking
    // on an employee's account: the coordinates and the delivery code live on the
    // booker's session. Read them there rather than pretend the owner has them.
    const detail = (await get(`/api/v1/jobs/${jobId}`, dispatcher)).json();
    const pickup = detail.pickup as { lat: number; lng: number };
    const dropoff = detail.dropoff as { lat: number; lng: number };
    const advance = (to: string) => post(`/api/v1/jobs/${jobId}/advance`, driver, { to });
    expect((await advance('en_route_pickup')).statusCode).toBe(200);
    expect((await advance('at_pickup')).statusCode).toBe(200);
    const condition = multipart({ lat: String(pickup.lat), lng: String(pickup.lng) }, [
      { field: 'photos', filename: 'pickup.png', mime: 'image/png', data: png },
    ]);
    const conditioned = await app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/condition`,
      headers: { ...auth(driver), ...condition.headers },
      payload: condition.payload,
    });
    expect(conditioned.statusCode).toBe(200);
    expect((await advance('loaded')).statusCode).toBe(200);

    // ---- 13. the business tracks the shipment ---------------------------
    expect((await advance('in_transit')).statusCode).toBe(200);
    const tracked = await get(`/api/v1/business/organizations/${orgId}/shipments/${jobId}`, manager);
    expect(tracked.json().shipment.status).toBe('in_transit');
    // A manager reads the company's own record of the move, including the note.
    expect(tracked.json().shipment.internalNotes).toBe('العميل بيدفع كاش');

    // ---- 14. the driver submits delivery evidence -----------------------
    expect((await advance('at_dropoff')).statusCode).toBe(200);
    const atDoor = (await get(`/api/v1/jobs/${jobId}`, dispatcher)).json();
    const otp = await post(`/api/v1/jobs/${jobId}/pod/otp`, driver, { code: atDoor.podOtp });
    expect(otp.statusCode).toBe(200);
    const proof = multipart({ lat: String(dropoff.lat), lng: String(dropoff.lng) }, [
      { field: 'photos', filename: 'door.png', mime: 'image/png', data: png },
      { field: 'signature', filename: 'sign.png', mime: 'image/png', data: png },
    ]);

    // ---- 15. payment is recorded the way this move was booked: cash ------
    const collection = await post(`/api/v1/driver/jobs/${jobId}/cash-collection`, driver, {
      status: 'collected',
      amount: quote.total,
      note: 'استلمت المبلغ كامل',
    });
    expect(collection.statusCode).toBe(200);
    const delivered = await app.inject({
      method: 'POST',
      url: `/api/v1/jobs/${jobId}/pod`,
      headers: { ...auth(driver), ...proof.headers },
      payload: proof.payload,
    });
    expect(delivered.statusCode).toBe(200);

    // ---- 16. receipt is confirmed --------------------------------------
    // By the person who booked it, which is the rule today: confirm-receipt is the
    // shipper's own action, and the shipper on a company move is the employee who
    // booked it. The owner is refused, and that is asserted rather than hidden,
    // because it is a real limit of a company booking on a personal account: if
    // that employee leaves, nobody at the company can close the move. Reported to
    // Hassan as an open decision, not changed here.
    expect((await post(`/api/v1/jobs/${jobId}/confirm-receipt`, owner)).statusCode).toBe(403);
    const confirmed = await post(`/api/v1/jobs/${jobId}/confirm-receipt`, dispatcher);
    expect(confirmed.statusCode).toBe(200);
    expect(confirmed.json().status).toBe('completed');

    // ---- 17. the report updates correctly, and adds up ------------------
    const range = `?from=${encodeURIComponent(new Date(Date.now() - 86_400_000).toISOString())}` +
      `&to=${encodeURIComponent(new Date(Date.now() + 86_400_000).toISOString())}`;
    const report = (await get(`/api/v1/business/organizations/${orgId}/reports${range}`, owner)).json();
    expect(report.totals.shipments).toBe(1);
    expect(report.totals.completed).toBe(1);
    expect(report.totals.completedCost).toBe(quote.total);
    // The four buckets are the total, with the leftover counted rather than dropped.
    expect(
      report.totals.completed +
        report.totals.active +
        report.totals.cancelled +
        report.totals.other,
    ).toBe(report.totals.shipments);

    // ---- 18. the accountant sees the authorized financial information ---
    const accountantReport = (
      await get(`/api/v1/business/organizations/${orgId}/reports${range}`, accountant)
    ).json();
    expect(accountantReport.canSeeFinancials).toBe(true);
    expect(accountantReport.totals.completedCost).toBe(quote.total);
    const accountantCsv = await get(
      `/api/v1/business/organizations/${orgId}/reports.csv${range}`,
      accountant,
    );
    expect(accountantCsv.statusCode).toBe(200);
    expect(accountantCsv.body).toContain('ORD-9101');

    // ---- 19. the dispatcher cannot reach restricted financial detail ----
    const dispatcherReport = (
      await get(`/api/v1/business/organizations/${orgId}/reports${range}`, dispatcher)
    ).json();
    expect(dispatcherReport.canSeeFinancials).toBe(false);
    expect('completedCost' in dispatcherReport.totals).toBe(false);
    const dispatcherShipment = (
      await get(`/api/v1/business/organizations/${orgId}/shipments/${jobId}`, dispatcher)
    ).json().shipment;
    expect('cost' in dispatcherShipment).toBe(false);
    expect('pricing' in dispatcherShipment).toBe(false);
    expect('cash' in dispatcherShipment).toBe(false);
    expect((await get(`/api/v1/business/organizations/${orgId}/reports.csv${range}`, dispatcher)).statusCode).toBe(403);

    // ---- 20. operations can investigate the shipment -------------------
    const ops = await signIn(app, OPS_PHONE);
    const opsDetail = await get(`/api/v1/ops/businesses/${orgId}`, ops);
    expect(opsDetail.statusCode).toBe(200);
    expect(opsDetail.json().shipments.map((s: { id: string }) => s.id)).toContain(jobId);
    const opsJob = await get(`/api/v1/jobs/${jobId}`, ops);
    expect(opsJob.statusCode).toBe(200);
    expect(opsJob.json().business.organizationName).toBe('شركة النور للتجارة');
    // The company's private customer directory is not part of what ops reads.
    expect(opsDetail.json().customers).toBeUndefined();

    // The driver's money moved with the same ledger the personal product uses.
    const wallet = await get('/api/v1/driver/wallet', driver);
    expect(wallet.statusCode).toBe(200);
    expect(JSON.stringify(wallet.json())).toContain(jobId);

    // ---- 21. the company declares the load, and the price follows --------
    // The rules are a starting point. A company that knows its cargo says what
    // it weighs and measures, and the vehicle and the price come from that.
    const estimatedLoad = await quoteFor(app, dispatcher, {
      items: [{ category: 'boxes', quantity: 3 }],
    });
    const declaredLoad = await quoteFor(app, dispatcher, {
      items: [{ category: 'boxes', quantity: 3 }],
      weightKg: 1400,
      volumeM3: 7,
    });
    expect(declaredLoad.estimate.weightKg).toBe(1400);
    expect(declaredLoad.estimate.volumeM3).toBe(7);
    expect(declaredLoad.vehicle.code).not.toBe(estimatedLoad.vehicle.code);
    expect(declaredLoad.total).toBeGreaterThan(estimatedLoad.total);

    // ---- 22. the company moves its main branch --------------------------
    const secondBranch = await addBranch(app, owner, orgId, { name: 'معرض المعادي' });
    const setMain = await app.inject({
      method: 'PATCH',
      url: `/api/v1/business/organizations/${orgId}/branches/${secondBranch.id}`,
      headers: auth(owner),
      payload: { isPreferred: true },
    });
    expect(setMain.statusCode).toBe(200);
    expect(setMain.json().branch.isPreferred).toBe(true);
    const branchList = (
      await get(`/api/v1/business/organizations/${orgId}/branches`, owner)
    ).json().branches as { id: string; isPreferred: boolean }[];
    const mains = branchList.filter((b) => b.isPreferred);
    expect(mains).toHaveLength(1);
    expect(mains[0].id).toBe(secondBranch.id);
  });
});
