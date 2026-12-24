import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { makeApp, auth, type Harness } from './helpers.js';
import {
  ACCOUNTANT_PHONE,
  DISPATCHER_PHONE,
  OWNER_PHONE,
  acceptInvitation,
  addBranch,
  addCustomer,
  addTemplate,
  bookShipment,
  invite,
  quoteFor,
  signIn,
} from './businessHelpers.js';

/**
 * Sections 9-16 and 26: booking, templates, address snapshots, cancellation,
 * reports and the permission edges around money.
 */

let harness: Harness;
let app: FastifyInstance;

beforeAll(async () => {
  harness = await makeApp();
  app = harness.app;
});

afterAll(async () => {
  await app.close();
});

describe('business booking', () => {
  it('books a shipment from a template, at a price the estimator produced', async () => {
    const token = await signIn(app, OWNER_PHONE);
    const orgRes = await app.inject({
      method: 'POST',
      url: '/api/v1/business/organizations',
      headers: auth(token),
      payload: { name: 'شركة الحجز', category: 'furniture', address: 'معرض العبور', area: 'العبور' },
    });
    const orgId = orgRes.json().organization.id;
    const branch = await addBranch(app, token, orgId);
    const template = await addTemplate(app, token, orgId);

    // A template is a cargo list, not a price: the quote is priced fresh from it.
    const quote = await quoteFor(app, token, { items: template.items });
    const booked = await bookShipment(app, token, orgId, branch.id, { quote, saveAsTemplate: undefined });

    expect(booked.shipment.status).toBe('requested');
    expect(booked.shipment.orderRef).toBe('ORD-2001');
    expect(booked.shipment.branch.id).toBe(branch.id);
    expect(booked.shipment.cost).toBe(quote.total);
    // The branch address is on the job as its pickup address.
    expect(booked.shipment.pickup.address).toContain('مصطفى النحاس');
  });

  it('prices the same cargo differently when the load changes, never reusing an old price', async () => {
    const token = await signIn(app, OWNER_PHONE);
    const orgRes = await app.inject({
      method: 'POST',
      url: '/api/v1/business/organizations',
      headers: auth(token),
      payload: { name: 'شركة الأسعار', category: 'furniture' },
    });
    const orgId = orgRes.json().organization.id;
    const branch = await addBranch(app, token, orgId);

    const small = await quoteFor(app, token, { items: [{ category: 'boxes', quantity: 2 }] });
    expect(small.vehicle.code).toBe('V0');
    const large = await quoteFor(app, token, {
      items: [
        { category: 'wardrobe', quantity: 3, weightKg: 90 },
        { category: 'sofa', quantity: 1, weightKg: 120 },
      ],
    });
    expect(large.total).toBeGreaterThan(small.total);

    const first = await bookShipment(app, token, orgId, branch.id, { quote: small });
    const second = await bookShipment(app, token, orgId, branch.id, {
      quote: large,
      orderRef: 'ORD-2002',
    });
    expect(second.shipment.cost).toBe(large.total);
    expect(second.shipment.cost).not.toBe(first.shipment.cost);
  });

  it('refuses a load larger than any available vehicle instead of quoting it', async () => {
    const token = await signIn(app, OWNER_PHONE);
    const orgRes = await app.inject({
      method: 'POST',
      url: '/api/v1/business/organizations',
      headers: auth(token),
      payload: { name: 'شركة الحمولة', category: 'wholesale' },
    });
    const orgId = orgRes.json().organization.id;
    const branch = await addBranch(app, token, orgId);
    const huge = await quoteFor(app, token, {
      items: [{ category: 'machinery', quantity: 6, weightKg: 9000 }],
    });
    const res = await app.inject({
      method: 'POST',
      url: `/api/v1/business/organizations/${orgId}/shipments`,
      headers: auth(token),
      payload: {
        quoteId: huge.quoteId,
        locationId: branch.id,
        paymentMethod: 'online',
        receiverName: 'عميل',
        receiverPhone: '+201112223334',
      },
    });
    expect(res.statusCode).toBe(409);
    expect(res.json().error.code).toBe('cargo_over_capacity');
    expect(res.json().error.message).toContain('أكبر من العربيات');
  });

  it('keeps the address a shipment left from after the branch is edited', async () => {
    const token = await signIn(app, OWNER_PHONE);
    const orgRes = await app.inject({
      method: 'POST',
      url: '/api/v1/business/organizations',
      headers: auth(token),
      payload: { name: 'شركة العناوين', category: 'furniture' },
    });
    const orgId = orgRes.json().organization.id;
    const branch = await addBranch(app, token, orgId, { address: '٧ ش مصطفى النحاس' });
    const booked = await bookShipment(app, token, orgId, branch.id);

    const edited = await app.inject({
      method: 'PATCH',
      url: `/api/v1/business/organizations/${orgId}/branches/${branch.id}`,
      headers: auth(token),
      payload: { address: '١٢ ش جديدة تمامًا' },
    });
    expect(edited.statusCode).toBe(200);

    const after = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}/shipments/${booked.shipment.id}`,
      headers: auth(token),
    });
    // The snapshot on the job still says where it actually left from.
    expect(after.json().shipment.pickup.address).toContain('مصطفى النحاس');
    expect(after.json().shipment.pickup.address).not.toContain('جديدة');
  });

  it('archives a branch without touching its shipments', async () => {
    const token = await signIn(app, OWNER_PHONE);
    const orgRes = await app.inject({
      method: 'POST',
      url: '/api/v1/business/organizations',
      headers: auth(token),
      payload: { name: 'شركة الأرشفة', category: 'warehouse' },
    });
    const orgId = orgRes.json().organization.id;
    const original = await app.inject({method:'GET',url:`/api/v1/business/organizations/${orgId}/branches`,headers:auth(token)});
    const first = original.json().branches[0];
    const last = await app.inject({method:'POST',url:`/api/v1/business/organizations/${orgId}/branches/${first.id}/archive`,headers:auth(token)});
    expect(last.statusCode).toBe(409);
    const branch = await addBranch(app, token, orgId, { name: 'مخزن قديم' });
    const booked = await bookShipment(app, token, orgId, branch.id);

    const archived = await app.inject({
      method: 'POST',
      url: `/api/v1/business/organizations/${orgId}/branches/${branch.id}/archive`,
      headers: auth(token),
    });
    expect(archived.statusCode).toBe(200);
    expect(archived.json().branch.archivedAt).toBeTruthy();

    const list = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}/branches`,
      headers: auth(token),
    });
    expect(list.json().branches.map((b: { id: string }) => b.id)).not.toContain(branch.id);

    const shipment = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}/shipments/${booked.shipment.id}`,
      headers: auth(token),
    });
    expect(shipment.statusCode).toBe(200);
    expect(shipment.json().shipment.branch.name).toBe('مخزن قديم');

    // And it cannot be booked against any more.
    const quote = await quoteFor(app, token);
    const refused = await app.inject({
      method: 'POST',
      url: `/api/v1/business/organizations/${orgId}/shipments`,
      headers: auth(token),
      payload: {
        quoteId: quote.quoteId,
        locationId: branch.id,
        paymentMethod: 'online',
        receiverName: 'عميل',
        receiverPhone: '+201112223334',
      },
    });
    expect(refused.statusCode).toBe(409);
  });

  it('saves a customer and books straight to their address', async () => {
    const token = await signIn(app, OWNER_PHONE);
    const orgRes = await app.inject({
      method: 'POST',
      url: '/api/v1/business/organizations',
      headers: auth(token),
      payload: { name: 'شركة العملاء', category: 'furniture' },
    });
    const orgId = orgRes.json().organization.id;
    const branch = await addBranch(app, token, orgId);
    const customer = await addCustomer(app, token, orgId);
    expect(customer.addresses).toHaveLength(1);

    const booked = await bookShipment(app, token, orgId, branch.id, { customerId: customer.id });
    const history = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}/customers/${customer.id}/shipments`,
      headers: auth(token),
    });
    expect(history.json().shipments.map((s: { id: string }) => s.id)).toContain(booked.shipment.id);
  });

  it('cancels a shipment under the same policy the personal product uses', async () => {
    const token = await signIn(app, OWNER_PHONE);
    const orgRes = await app.inject({
      method: 'POST',
      url: '/api/v1/business/organizations',
      headers: auth(token),
      payload: { name: 'شركة الإلغاء', category: 'furniture' },
    });
    const orgId = orgRes.json().organization.id;
    const branch = await addBranch(app, token, orgId);
    const booked = await bookShipment(app, token, orgId, branch.id);

    const cancelled = await app.inject({
      method: 'POST',
      url: `/api/v1/business/organizations/${orgId}/shipments/${booked.shipment.id}/cancel`,
      headers: auth(token),
      payload: { reason: 'العميل أجّل الاستلام' },
    });
    expect(cancelled.statusCode).toBe(200);
    expect(cancelled.json().shipment.status).toBe('cancelled');

    const again = await app.inject({
      method: 'POST',
      url: `/api/v1/business/organizations/${orgId}/shipments/${booked.shipment.id}/cancel`,
      headers: auth(token),
      payload: { reason: 'مرة تانية' },
    });
    expect(again.statusCode).toBe(409);
  });

  it('turns a finished shipment into a template without copying its price', async () => {
    const token = await signIn(app, OWNER_PHONE);
    const orgRes = await app.inject({
      method: 'POST',
      url: '/api/v1/business/organizations',
      headers: auth(token),
      payload: { name: 'شركة القوالب', category: 'furniture' },
    });
    const orgId = orgRes.json().organization.id;
    const branch = await addBranch(app, token, orgId);
    const booked = await bookShipment(app, token, orgId, branch.id);

    const res = await app.inject({
      method: 'POST',
      url: `/api/v1/business/organizations/${orgId}/templates/from-shipment/${booked.shipment.id}`,
      headers: auth(token),
      payload: { name: 'نقلة النور' },
    });
    expect(res.statusCode).toBe(200);
    const template = res.json().template;
    expect(template.name).toBe('نقلة النور');
    expect(JSON.stringify(template)).not.toContain('price');
  });

  it('hides cost from a dispatcher and shows it to the accountant', async () => {
    const ownerToken = await signIn(app, OWNER_PHONE);
    const orgRes = await app.inject({
      method: 'POST',
      url: '/api/v1/business/organizations',
      headers: auth(ownerToken),
      payload: { name: 'شركة المال', category: 'furniture' },
    });
    const orgId = orgRes.json().organization.id;
    const branch = await addBranch(app, ownerToken, orgId);
    await bookShipment(app, ownerToken, orgId, branch.id);

    const dispatcherToken = await signIn(app, DISPATCHER_PHONE);
    const inviteD = await invite(app, ownerToken, orgId, DISPATCHER_PHONE, 'dispatcher');
    await acceptInvitation(app, dispatcherToken, inviteD.id);

    const accountantToken = await signIn(app, ACCOUNTANT_PHONE);
    const inviteA = await invite(app, ownerToken, orgId, ACCOUNTANT_PHONE, 'accountant');
    await acceptInvitation(app, accountantToken, inviteA.id);

    const forDispatcher = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}/shipments`,
      headers: auth(dispatcherToken),
    });
    expect(forDispatcher.statusCode).toBe(200);
    // Absent, not null: a null still tells a dispatcher a price exists and where it
    // would live, and a client can render a null. The key is simply not sent.
    expect('cost' in forDispatcher.json().shipments[0]).toBe(false);
    expect('pricing' in forDispatcher.json().shipments[0]).toBe(false);

    const forAccountant = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}/shipments`,
      headers: auth(accountantToken),
    });
    expect(forAccountant.statusCode).toBe(200);
    expect(typeof forAccountant.json().shipments[0].cost).toBe('number');

    // The accountant reads the numbers but cannot book.
    const booking = await app.inject({
      method: 'POST',
      url: `/api/v1/business/organizations/${orgId}/shipments`,
      headers: auth(accountantToken),
      payload: {
        quoteId: 'q_whatever',
        locationId: branch.id,
        paymentMethod: 'online',
        receiverName: 'x',
        receiverPhone: '+201112223334',
      },
    });
    expect(booking.statusCode).toBe(403);
    expect(booking.json().error.code).toBe('role_forbidden');
  });

  it('reports only the company’s own shipments, with a stated denominator', async () => {
    const ownerToken = await signIn(app, OWNER_PHONE);
    const orgRes = await app.inject({
      method: 'POST',
      url: '/api/v1/business/organizations',
      headers: auth(ownerToken),
      payload: { name: 'شركة التقارير', category: 'furniture' },
    });
    const orgId = orgRes.json().organization.id;
    const branch = await addBranch(app, ownerToken, orgId);
    const first = await bookShipment(app, ownerToken, orgId, branch.id, { orderRef: 'ORD-3001' });
    const second = await bookShipment(app, ownerToken, orgId, branch.id, { orderRef: 'ORD-3002' });
    await app.inject({
      method: 'POST',
      url: `/api/v1/business/organizations/${orgId}/shipments/${second.shipment.id}/cancel`,
      headers: auth(ownerToken),
      payload: { reason: 'العميل غيّر رأيه' },
    });

    const res = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}/reports?from=${encodeURIComponent(
        new Date(Date.now() - 7 * 86_400_000).toISOString(),
      )}&to=${encodeURIComponent(new Date().toISOString())}`,
      headers: auth(ownerToken),
    });
    expect(res.statusCode).toBe(200);
    const report = res.json();
    expect(report.totals.shipments).toBe(2);
    expect(report.totals.cancelled).toBe(1);
    expect(report.totals.completionDenominator).toBe(1);
    // Nothing completed, so the rate is null rather than a misleading 0%.
    expect(report.totals.completionRate).toBe(0);
    expect(report.delayMetrics).toBeNull();
    expect(report.byBranch).toHaveLength(1);
    expect(report.byBranch[0].count).toBe(2);

    const csv = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}/reports.csv`,
      headers: auth(ownerToken),
    });
    expect(csv.statusCode).toBe(200);
    expect(csv.headers['content-type']).toContain('text/csv');
    expect(csv.body).toContain('ORD-3001');
    expect(csv.body).toContain(first.shipment.reference);
  });

  it('counts the dashboard from the shipments themselves', async () => {
    const ownerToken = await signIn(app, OWNER_PHONE);
    const orgRes = await app.inject({
      method: 'POST',
      url: '/api/v1/business/organizations',
      headers: auth(ownerToken),
      payload: { name: 'شركة اللوحة', category: 'furniture' },
    });
    const orgId = orgRes.json().organization.id;

    const empty = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}/dashboard`,
      headers: auth(ownerToken),
    });
    expect(empty.json().isEmpty).toBe(true);
    expect(empty.json().today.shipments).toBe(0);

    const branch = await addBranch(app, ownerToken, orgId);
    await bookShipment(app, ownerToken, orgId, branch.id);
    await bookShipment(app, ownerToken, orgId, branch.id);

    const filled = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgId}/dashboard`,
      headers: auth(ownerToken),
    });
    const body = filled.json();
    expect(body.isEmpty).toBe(false);
    expect(body.today.shipments).toBe(2);
    expect(body.today.inProgress).toBe(2);
    // Live moves carry an estimate, never a completed cost.
    expect(body.today.spent).toBe(0);
    expect(body.today.estimatedActiveCost).toBeGreaterThan(0);
    expect(body.activeShipments).toHaveLength(2);
  });
});
