import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { makeApp, auth, type Harness } from './helpers.js';
import {
  ACCOUNTANT_PHONE,
  DISPATCHER_PHONE,
  MANAGER_PHONE,
  OUTSIDER_PHONE,
  OWNER_PHONE,
  acceptInvitation,
  addBranch,
  bookShipment,
  createOrganization,
  invite,
  quoteFor,
  signIn,
} from './businessHelpers.js';

/**
 * Section 2 of the refinement brief: the permission matrix, tested the way the
 * complaint arrived.
 *
 * Page 8 of the last coverage PDF was labelled "dispatcher" and showed the owner's
 * role, the company's spending and the cancellation buttons. Every test here signs
 * in as a different person on its own session - its own token, its own request -
 * and asserts two things: that the endpoint answers like the role, and that the
 * money fields are not in the body at all. A hidden widget cannot pass these, and
 * neither can a screenshot.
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

let orgSeq = 0;

/**
 * A company with all four roles invited and accepted, each on its own session.
 * The name is unique per call: creating a company is idempotent by owner and
 * name, so a fixed name would hand the second test the first test's company and
 * the invitation would come back "already a member".
 */
async function fourRoleCompany() {
  orgSeq += 1;
  const ownerToken = await signIn(app, OWNER_PHONE);
  const org = await createOrganization(app, ownerToken, { name: `شركة النور ${orgSeq}` });
  const branch = await addBranch(app, ownerToken, org.id, { name: 'مخزن العبور' });

  const sessions: Record<string, string> = { owner: ownerToken };
  const members: Record<string, { id: string; userId: string }> = {};
  for (const [role, phone] of [
    ['manager', MANAGER_PHONE],
    ['dispatcher', DISPATCHER_PHONE],
    ['accountant', ACCOUNTANT_PHONE],
  ] as const) {
    const invitation = await invite(app, ownerToken, org.id, phone, role);
    const token = await signIn(app, phone);
    await acceptInvitation(app, token, invitation.id);
    sessions[role] = token;
  }
  const team = await app.inject({
    method: 'GET',
    url: `/api/v1/business/organizations/${org.id}/team`,
    headers: auth(ownerToken),
  });
  for (const row of team.json().members as { id: string; userId: string; role: string }[]) {
    members[row.role] = { id: row.id, userId: row.userId };
  }
  return { ownerToken, org, branch, sessions, members };
}

const get = (url: string, token: string) => app.inject({ method: 'GET', url, headers: auth(token) });
const post = (url: string, token: string, payload: Record<string, unknown> = {}) =>
  app.inject({ method: 'POST', url, headers: auth(token), payload });

/** Every key path in a body, so "is the price anywhere in here" is one assertion. */
function keysDeep(value: unknown, prefix = ''): string[] {
  if (Array.isArray(value)) return value.flatMap((v, i) => keysDeep(v, `${prefix}[${i}]`));
  if (value && typeof value === 'object') {
    return Object.entries(value as Record<string, unknown>).flatMap(([k, v]) => [
      `${prefix}.${k}`,
      ...keysDeep(v, `${prefix}.${k}`),
    ]);
  }
  return [];
}

describe('section 2: the permission matrix holds on the server', () => {
  it('a dispatcher books with a quote and never receives company spending', async () => {
    const { ownerToken, org, branch, sessions } = await fourRoleCompany();
    const dispatcher = sessions.dispatcher;

    // History the dispatcher must not be able to price: the owner books first.
    await bookShipment(app, ownerToken, org.id, branch.id, { orderRef: 'ORD-5001' });

    // The dispatcher books their own move. They see its quotation - the price of
    // the booking on the screen - and nothing else.
    const quote = await quoteFor(app, dispatcher);
    const booked = await post(`/api/v1/business/organizations/${org.id}/shipments`, dispatcher, {
      quoteId: quote.quoteId,
      locationId: branch.id,
      paymentMethod: 'online',
      paymentResponsibility: 'company',
      receiverName: 'شركة الأمل',
      receiverPhone: '+201112223334',
      orderRef: 'ORD-5002',
    });
    expect(booked.statusCode).toBe(200);
    const created = booked.json().shipment;
    expect(typeof created.quoteTotal).toBe('number');
    expect(created.quoteTotal).toBeGreaterThan(0);
    // The quotation is not the cost: no historical spend, no pricing block, no cash.
    const createdKeys = keysDeep(created);
    expect(createdKeys).not.toContain('.pricing');
    expect(createdKeys).not.toContain('.cost');
    expect(createdKeys).not.toContain('.cash');
    expect(createdKeys).not.toContain('.internalNotes');

    // The list: not one item carries a price, and no amount survives anywhere.
    const list = await get(`/api/v1/business/organizations/${org.id}/shipments`, dispatcher);
    expect(list.statusCode).toBe(200);
    const shipments = list.json().shipments as Record<string, unknown>[];
    expect(shipments.length).toBeGreaterThanOrEqual(2);
    for (const s of shipments) {
      const keys = keysDeep(s);
      expect(keys).not.toContain('.cost');
      expect(keys).not.toContain('.pricing');
      expect(keys).not.toContain('.cash');
      expect(keys).not.toContain('.internalNotes');
    }

    // The dashboard: the two money tiles are absent, not null.
    const dash = await get(`/api/v1/business/organizations/${org.id}/dashboard`, dispatcher);
    expect(dash.statusCode).toBe(200);
    const today = dash.json().today as Record<string, unknown>;
    expect(Object.keys(today)).not.toContain('spent');
    expect(Object.keys(today)).not.toContain('estimatedActiveCost');

    // Reports: readable (a dispatcher may count moves) and not financial.
    const reports = await get(`/api/v1/business/organizations/${org.id}/reports`, dispatcher);
    expect(reports.statusCode).toBe(200);
    const body = reports.json();
    expect(body.canSeeFinancials).toBe(false);
    const reportKeys = keysDeep(body.totals);
    expect(reportKeys).not.toContain('.totals.completedCost');
    expect(reportKeys).not.toContain('.totals.averageCompletedCost');
    for (const b of body.byBranch as Record<string, unknown>[]) {
      expect(Object.keys(b)).not.toContain('cost');
    }
    for (const s of body.series as Record<string, unknown>[]) {
      expect(Object.keys(s)).not.toContain('cost');
    }

    // And the actions the matrix withholds are refused by the API, not hidden.
    const cancel = await post(
      `/api/v1/business/organizations/${org.id}/shipments/${created.id}/cancel`,
      dispatcher,
      { reason: 'test' },
    );
    expect(cancel.statusCode).toBe(403);
    expect(cancel.json().error.code).toBe('role_forbidden');

    expect((await get(`/api/v1/business/organizations/${org.id}/audit`, dispatcher)).statusCode).toBe(403);
    const inviteAttempt = await post(
      `/api/v1/business/organizations/${org.id}/team/invitations`,
      dispatcher,
      { phone: OUTSIDER_PHONE, role: 'manager' },
    );
    expect(inviteAttempt.statusCode).toBe(403);
  });

  it('an accountant reads every cost, exports it, and cannot book or cancel', async () => {
    const { ownerToken, org, branch, sessions } = await fourRoleCompany();
    const accountant = sessions.accountant;
    const booked = await bookShipment(app, ownerToken, org.id, branch.id, { orderRef: 'ORD-6001' });
    const jobId = booked.shipment.id;

    const reports = await get(`/api/v1/business/organizations/${org.id}/reports`, accountant);
    expect(reports.statusCode).toBe(200);
    const body = reports.json();
    expect(body.canSeeFinancials).toBe(true);
    expect(typeof body.totals.completedCost).toBe('number');

    const detail = await get(`/api/v1/business/organizations/${org.id}/shipments/${jobId}`, accountant);
    expect(detail.statusCode).toBe(200);
    expect(typeof detail.json().shipment.cost).toBe('number');
    expect(typeof detail.json().shipment.pricing.total).toBe('number');

    const csv = await get(`/api/v1/business/organizations/${org.id}/reports.csv`, accountant);
    expect(csv.statusCode).toBe(200);
    expect(csv.body.split('\r\n').length).toBeGreaterThan(1);

    const book = await post(`/api/v1/business/organizations/${org.id}/shipments`, accountant, {
      quoteId: (await quoteFor(app, accountant)).quoteId,
      locationId: branch.id,
      paymentMethod: 'online',
      paymentResponsibility: 'company',
      receiverName: 'شركة الأمل',
      receiverPhone: '+201112223334',
    });
    expect(book.statusCode).toBe(403);
    const cancel = await post(
      `/api/v1/business/organizations/${org.id}/shipments/${jobId}/cancel`,
      accountant,
      { reason: 'test' },
    );
    expect(cancel.statusCode).toBe(403);
  });

  it('a manager runs the work but does not manage the team or the company', async () => {
    const { ownerToken, org, branch, sessions } = await fourRoleCompany();
    const manager = sessions.manager;
    const booked = await bookShipment(app, ownerToken, org.id, branch.id, { orderRef: 'ORD-7001' });

    const cancel = await post(
      `/api/v1/business/organizations/${org.id}/shipments/${booked.shipment.id}/cancel`,
      manager,
      { reason: 'العميل غيّر ميعاده' },
    );
    expect(cancel.statusCode).toBe(200);

    const settings = await app.inject({
      method: 'PATCH',
      url: `/api/v1/business/organizations/${org.id}`,
      headers: auth(manager),
      payload: { name: 'اسم تاني' },
    });
    expect(settings.statusCode).toBe(403);
    const inviteAttempt = await post(
      `/api/v1/business/organizations/${org.id}/team/invitations`,
      manager,
      { phone: OUTSIDER_PHONE, role: 'dispatcher' },
    );
    expect(inviteAttempt.statusCode).toBe(403);

    // A manager does read the company's money: that is the difference from a dispatcher.
    const reports = await get(`/api/v1/business/organizations/${org.id}/reports`, manager);
    expect(reports.json().canSeeFinancials).toBe(true);
  });

  it('the owner holds every capability the matrix grants', async () => {
    const { ownerToken, org, sessions } = await fourRoleCompany();
    const settings = await app.inject({
      method: 'PATCH',
      url: `/api/v1/business/organizations/${org.id}`,
      headers: auth(ownerToken),
      payload: { name: 'شركة النور للتجارة والشحن' },
    });
    expect(settings.statusCode).toBe(200);
    const inviteAttempt = await post(
      `/api/v1/business/organizations/${org.id}/team/invitations`,
      ownerToken,
      { phone: OUTSIDER_PHONE, role: 'dispatcher' },
    );
    expect(inviteAttempt.statusCode).toBe(200);
    const audit = await get(`/api/v1/business/organizations/${org.id}/audit`, ownerToken);
    expect(audit.statusCode).toBe(200);
    const reports = await get(`/api/v1/business/organizations/${org.id}/reports`, ownerToken);
    expect(reports.json().canSeeFinancials).toBe(true);
    expect(sessions.owner).toBe(ownerToken);
  });

  it('the workspaces endpoint reports each role with the capabilities it really has', async () => {
    const { sessions } = await fourRoleCompany();
    const dispatcher = await get('/api/v1/business/workspaces', sessions.dispatcher);
    expect(dispatcher.statusCode).toBe(200);
    const company = (dispatcher.json().workspaces as Record<string, any>[]).find(
      (w) => w.kind === 'business',
    );
    expect(company.role).toBe('dispatcher');
    expect(company.roleLabel).toBe('منظّم نقلات');
    expect(company.capabilities).toContain('shipments.quote');
    expect(company.capabilities).not.toContain('shipments.costs');
    expect(company.capabilities).not.toContain('reports.financial');
  });

  it('one company never reads another company', async () => {
    const first = await fourRoleCompany();
    const outsiderToken = await signIn(app, OUTSIDER_PHONE);
    const other = await createOrganization(app, outsiderToken, { name: 'شركة تانية خالص' });
    const otherBranch = await addBranch(app, outsiderToken, other.id, { name: 'فرع تاني' });
    const theirs = await bookShipment(app, outsiderToken, other.id, otherBranch.id, {
      orderRef: 'ORD-8001',
    });

    // Their own company works.
    expect((await get(`/api/v1/business/organizations/${other.id}/dashboard`, outsiderToken)).statusCode).toBe(200);
    // The first company does not, on any route that names it.
    for (const path of [
      '',
      '/dashboard',
      '/shipments',
      '/reports',
      '/team',
      '/branches',
      '/customers',
      '/templates',
    ]) {
      const res = await get(`/api/v1/business/organizations/${first.org.id}${path}`, outsiderToken);
      expect(res.statusCode, path).toBeGreaterThanOrEqual(403);
      expect(res.statusCode, path).toBeLessThan(500);
    }
    // And one company's shipment id is not readable through the other's workspace.
    const crossed = await get(
      `/api/v1/business/organizations/${first.org.id}/shipments/${theirs.shipment.id}`,
      outsiderToken,
    );
    expect(crossed.statusCode).toBeGreaterThanOrEqual(403);
    expect(crossed.statusCode).toBeLessThan(500);
  });

  it('suspending or removing a member takes effect on their next request', async () => {
    const { ownerToken, org, branch, sessions, members } = await fourRoleCompany();
    const dispatcher = sessions.dispatcher;
    const accountant = sessions.accountant;

    // Working before.
    expect((await get(`/api/v1/business/organizations/${org.id}/shipments`, dispatcher)).statusCode).toBe(200);

    const suspended = await post(
      `/api/v1/business/organizations/${org.id}/team/${members.dispatcher.id}/suspend`,
      ownerToken,
    );
    expect(suspended.statusCode).toBe(200);
    // Same token, same session, next request: refused. Nothing is cached on the server.
    const afterSuspend = await get(`/api/v1/business/organizations/${org.id}/shipments`, dispatcher);
    expect(afterSuspend.statusCode).toBe(403);

    const restored = await post(
      `/api/v1/business/organizations/${org.id}/team/${members.dispatcher.id}/restore`,
      ownerToken,
    );
    expect(restored.statusCode).toBe(200);
    expect((await get(`/api/v1/business/organizations/${org.id}/shipments`, dispatcher)).statusCode).toBe(200);

    // Removing is final for that session: the workspace disappears and the money
    // does not leak on the way out.
    const removed = await app.inject({
      method: 'DELETE',
      url: `/api/v1/business/organizations/${org.id}/team/${members.accountant.id}`,
      headers: auth(ownerToken),
    });
    expect(removed.statusCode).toBe(200);
    // A removed member is told nothing about a company they are no longer in: the
    // server answers "not found", which is also why the org id stops leaking.
    const accountantReports = await get(`/api/v1/business/organizations/${org.id}/reports`, accountant);
    expect([403, 404]).toContain(accountantReports.statusCode);
    const workspaces = await get('/api/v1/business/workspaces', accountant);
    const stillListed = (workspaces.json().workspaces as Record<string, any>[]).some(
      (w) => w.organizationId === org.id,
    );
    expect(stillListed).toBe(false);

    // And the owner still runs the company.
    const booked = await bookShipment(app, ownerToken, org.id, branch.id, { orderRef: 'ORD-9009' });
    expect(booked.shipment.orderRef).toBe('ORD-9009');
  });
});
