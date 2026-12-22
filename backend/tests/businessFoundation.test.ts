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
  createOrganization,
  invite,
  quoteFor,
  signIn,
} from './businessHelpers.js';

/**
 * Section 3, 4, 5, 14, 17: one identity, many workspaces, and a role that is
 * checked on the server. The account-and-workspace scenarios of section 26.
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

describe('business foundation: identity, workspaces and roles', () => {
  it('creates a company for an existing personal account and keeps the personal history', async () => {
    const token = await signIn(app, OWNER_PHONE);
    // A personal move first: the account is a customer before it is a company.
    const personalQuote = await app.inject({
      method: 'POST',
      url: '/api/v1/quotes',
      headers: auth(token),
      payload: {
        pickupZoneId: 'zn_nasr_city',
        dropoffZoneId: 'zn_heliopolis',
        pickupAddress: '١٢ ش عباس العقاد',
        dropoffAddress: '٥ ش بغداد',
        scheduledAt: new Date(Date.now() + 86_400_000).toISOString(),
        items: [{ category: 'fridge', quantity: 1 }],
        needsLoadingHelp: false,
        stairsFloors: 0,
        photoIds: [],
      },
    });
    expect(personalQuote.statusCode).toBe(200);
    const personal = await app.inject({
      method: 'POST',
      url: '/api/v1/jobs',
      headers: auth(token),
      payload: {
        quoteId: personalQuote.json().quoteId,
        paymentMethod: 'online',
        receiverName: 'منى حسن',
        receiverPhone: '+201000000010',
      },
    });
    expect(personal.statusCode).toBe(200);

    const org = await createOrganization(app, token);
    expect(org.id).toMatch(/^org_/);

    // The personal move is still there, and it is not part of the company.
    const personalJobs = await app.inject({ method: 'GET', url: '/api/v1/jobs', headers: auth(token) });
    expect(personalJobs.json().jobs.length).toBeGreaterThanOrEqual(1);
    const businessJobs = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${org.id}/shipments`,
      headers: auth(token),
    });
    expect(businessJobs.json().shipments).toHaveLength(0);
  });

  it('does not create a second company when the same request is retried', async () => {
    const token = await signIn(app, OWNER_PHONE);
    const first = await createOrganization(app, token, { name: 'شركة الأمل' });
    const second = await createOrganization(app, token, { name: 'شركة الأمل' });
    expect(second.id).toBe(first.id);
  });

  it('lists the personal workspace and every company the person is in', async () => {
    const ownerToken = await signIn(app, OWNER_PHONE);
    const org = await createOrganization(app, ownerToken, { name: 'شركة الأمل' });
    const managerToken = await signIn(app, MANAGER_PHONE);
    const invitation = await invite(app, ownerToken, org.id, MANAGER_PHONE, 'manager');
    await acceptInvitation(app, managerToken, invitation.id);

    const res = await app.inject({
      method: 'GET',
      url: '/api/v1/business/workspaces',
      headers: auth(managerToken),
    });
    expect(res.statusCode).toBe(200);
    const body = res.json();
    expect(body.personal.kind).toBe('personal');
    const workspace = body.workspaces.find((w: { organizationId: string }) => w.organizationId === org.id);
    expect(workspace.role).toBe('manager');
    expect(workspace.capabilities).toContain('shipments.create');
    expect(workspace.capabilities).not.toContain('team.manage');
  });

  it('lets one person hold a role in two companies without a second account', async () => {
    const managerToken = await signIn(app, MANAGER_PHONE);
    const second = await createOrganization(app, managerToken, { name: 'شركة النيل للتوزيع' });
    const res = await app.inject({
      method: 'GET',
      url: '/api/v1/business/workspaces',
      headers: auth(managerToken),
    });
    const ids = res.json().workspaces.map((w: { organizationId: string }) => w.organizationId);
    expect(ids).toContain(second.id);
    // Two companies at once, from one phone number.
    expect(ids.length).toBeGreaterThanOrEqual(2);
  });

  it('answers 404 for a company the caller is not in, and never leaks that it exists', async () => {
    const ownerToken = await signIn(app, OWNER_PHONE);
    const org = await createOrganization(app, ownerToken, { name: 'شركة خاصة' });
    const outsider = await signIn(app, OUTSIDER_PHONE);
    const res = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${org.id}`,
      headers: auth(outsider),
    });
    expect(res.statusCode).toBe(404);
    const invented = await app.inject({
      method: 'GET',
      url: '/api/v1/business/organizations/org_does_not_exist',
      headers: auth(outsider),
    });
    expect(invented.statusCode).toBe(404);
    // Same answer, so an outsider cannot tell a real id from a made-up one.
    expect(invented.json().error.code).toBe(res.json().error.code);
  });

  it('keeps two companies apart: neither can read the other', async () => {
    const a = await signIn(app, OWNER_PHONE);
    const orgA = await createOrganization(app, a, { name: 'الشركة الأولى' });
    const b = await signIn(app, OUTSIDER_PHONE);
    const orgB = await createOrganization(app, b, { name: 'الشركة التانية' });
    await addBranch(app, a, orgA.id, { name: 'مخزن الأولى' });
    await addBranch(app, b, orgB.id, { name: 'مخزن التانية' });

    const branchesA = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgA.id}/branches`,
      headers: auth(a),
    });
    const names = branchesA.json().branches.map((x: { name: string }) => x.name);
    expect(names).toContain('مخزن الأولى');
    expect(names).not.toContain('مخزن التانية');

    const crossRead = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${orgB.id}/branches`,
      headers: auth(a),
    });
    expect(crossRead.statusCode).toBe(404);
  });

  it('removes access the moment a membership is revoked', async () => {
    const ownerToken = await signIn(app, OWNER_PHONE);
    const org = await createOrganization(app, ownerToken, { name: 'شركة الإلغاء' });
    const dispatcherToken = await signIn(app, DISPATCHER_PHONE);
    const invitation = await invite(app, ownerToken, org.id, DISPATCHER_PHONE, 'dispatcher');
    await acceptInvitation(app, dispatcherToken, invitation.id);

    const before = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${org.id}`,
      headers: auth(dispatcherToken),
    });
    expect(before.statusCode).toBe(200);

    const team = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${org.id}/team`,
      headers: auth(ownerToken),
    });
    const member = team
      .json()
      .members.find((m: { phone: string }) => m.phone === DISPATCHER_PHONE);
    const removed = await app.inject({
      method: 'DELETE',
      url: `/api/v1/business/organizations/${org.id}/team/${member.id}`,
      headers: auth(ownerToken),
    });
    expect(removed.statusCode).toBe(200);

    const after = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${org.id}`,
      headers: auth(dispatcherToken),
    });
    expect(after.statusCode).toBe(404);
  });

  it('only accepts an invitation on the number it was sent to', async () => {
    const ownerToken = await signIn(app, OWNER_PHONE);
    const org = await createOrganization(app, ownerToken, { name: 'شركة الدعوات' });
    const invitation = await invite(app, ownerToken, org.id, ACCOUNTANT_PHONE, 'accountant');
    const wrongToken = await signIn(app, OUTSIDER_PHONE);
    const refused = await app.inject({
      method: 'POST',
      url: `/api/v1/business/invitations/${invitation.id}/accept`,
      headers: auth(wrongToken),
    });
    expect(refused.statusCode).toBe(403);

    const accountantToken = await signIn(app, ACCOUNTANT_PHONE);
    const mine = await app.inject({
      method: 'GET',
      url: '/api/v1/business/invitations',
      headers: auth(accountantToken),
    });
    expect(mine.json().invitations.map((i: { id: string }) => i.id)).toContain(invitation.id);
    const accepted = await acceptInvitation(app, accountantToken, invitation.id);
    expect(accepted.organization.role).toBe('accountant');
  });

  it('changes a role and refuses to remove the last owner', async () => {
    const ownerToken = await signIn(app, OWNER_PHONE);
    const org = await createOrganization(app, ownerToken, { name: 'شركة الأدوار' });
    const managerToken = await signIn(app, MANAGER_PHONE);
    const invitation = await invite(app, ownerToken, org.id, MANAGER_PHONE, 'manager');
    await acceptInvitation(app, managerToken, invitation.id);

    const team = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${org.id}/team`,
      headers: auth(ownerToken),
    });
    const ownerMember = team.json().members.find((m: { role: string }) => m.role === 'owner');
    const demote = await app.inject({
      method: 'PATCH',
      url: `/api/v1/business/organizations/${org.id}/team/${ownerMember.id}`,
      headers: auth(ownerToken),
      payload: { role: 'manager' },
    });
    expect(demote.statusCode).toBe(409);
    expect(demote.json().error.code).toBe('last_owner');

    const managerMember = team.json().members.find((m: { phone: string }) => m.phone === MANAGER_PHONE);
    const promote = await app.inject({
      method: 'PATCH',
      url: `/api/v1/business/organizations/${org.id}/team/${managerMember.id}`,
      headers: auth(ownerToken),
      payload: { role: 'dispatcher' },
    });
    expect(promote.statusCode).toBe(200);
    expect(promote.json().member.role).toBe('dispatcher');
  });

  it('refuses team management to everyone but the owner', async () => {
    const ownerToken = await signIn(app, OWNER_PHONE);
    const org = await createOrganization(app, ownerToken, { name: 'شركة الصلاحيات' });
    const managerToken = await signIn(app, MANAGER_PHONE);
    const invitation = await invite(app, ownerToken, org.id, MANAGER_PHONE, 'manager');
    await acceptInvitation(app, managerToken, invitation.id);

    const attempt = await app.inject({
      method: 'POST',
      url: `/api/v1/business/organizations/${org.id}/team/invitations`,
      headers: auth(managerToken),
      payload: { phone: '+201000000199', role: 'dispatcher' },
    });
    expect(attempt.statusCode).toBe(403);
    expect(attempt.json().error.code).toBe('role_forbidden');
  });
});

describe('business branches: one main branch at a time', () => {
  it('moves the main branch and clears the previous one in the same call', async () => {
    const token = await signIn(app, OWNER_PHONE);
    const org = await createOrganization(app, token, 'شركة الفرع الأساسي');
    const first = await addBranch(app, token, org.id, 'مخزن مدينة نصر');
    const second = await addBranch(app, token, org.id, 'معرض العبور');

    const setSecond = await app.inject({
      method: 'PATCH',
      url: `/api/v1/business/organizations/${org.id}/branches/${second.id}`,
      headers: auth(token),
      payload: { isPreferred: true },
    });
    expect(setSecond.statusCode).toBe(200);
    expect(setSecond.json().branch.isPreferred).toBe(true);

    const setFirst = await app.inject({
      method: 'PATCH',
      url: `/api/v1/business/organizations/${org.id}/branches/${first.id}`,
      headers: auth(token),
      payload: { isPreferred: true },
    });
    expect(setFirst.statusCode).toBe(200);

    const list = await app.inject({
      method: 'GET',
      url: `/api/v1/business/organizations/${org.id}/branches`,
      headers: auth(token),
    });
    const branches = list.json().branches as { id: string; isPreferred: boolean }[];
    // Exactly one main branch, and it is the one just set.
    expect(branches.filter((b) => b.isPreferred)).toHaveLength(1);
    expect(branches.find((b) => b.isPreferred)!.id).toBe(first.id);
  });
});

describe('business booking: the company can declare the load', () => {
  it('prices from the weight and volume the person entered, not from the rules', async () => {
    const token = await signIn(app, OWNER_PHONE);
    const estimated = await quoteFor(app, token, {
      items: [{ category: 'boxes', quantity: 2 }],
    });
    // Two boxes are a small load by the rules. Declared at 1,200 kg they are not.
    const declared = await quoteFor(app, token, {
      items: [{ category: 'boxes', quantity: 2 }],
      weightKg: 1200,
      volumeM3: 6,
    });
    expect(declared.estimate.weightKg).toBe(1200);
    expect(declared.estimate.volumeM3).toBe(6);
    // The vehicle is chosen from the declared load, so it is not the small one.
    expect(declared.vehicle.code).not.toBe(estimated.vehicle.code);
    expect(declared.total).toBeGreaterThan(estimated.total);
  });
});
