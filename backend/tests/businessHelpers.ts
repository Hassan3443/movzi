import type { FastifyInstance } from 'fastify';
import { auth, login } from './helpers.js';

/**
 * Shared setup for the MOVZI Business suites. Every helper goes through the HTTP
 * API rather than writing rows, so the tests exercise the same path a client does:
 * membership checks, permission checks and all.
 */

export const OWNER_PHONE = '+201000000101';
export const MANAGER_PHONE = '+201000000102';
export const DISPATCHER_PHONE = '+201000000103';
export const ACCOUNTANT_PHONE = '+201000000104';
export const OUTSIDER_PHONE = '+201000000105';

export async function signIn(app: FastifyInstance, phone: string): Promise<string> {
  return login(app, phone);
}

export async function createOrganization(
  app: FastifyInstance,
  token: string,
  over: Record<string, unknown> = {},
) {
  const res = await app.inject({
    method: 'POST',
    url: '/api/v1/business/organizations',
    headers: auth(token),
    payload: {
      name: 'السعداوي للأثاث',
      category: 'furniture',
      governorate: 'القاهرة',
      area: 'العبور',
      address: 'المنطقة الصناعية، معرض السعداوي',
      contactName: 'حسن أشرف',
      monthlyVolume: '21-50',
      cargoCategories: ['furniture', 'boxes'],
      branchesDeclared: 3,
      ...over,
    },
  });
  if (res.statusCode !== 200) throw new Error(`create org failed: ${res.statusCode} ${res.body}`);
  return res.json().organization as { id: string; name: string };
}

export async function addBranch(
  app: FastifyInstance,
  token: string,
  orgId: string,
  over: Record<string, unknown> = {},
) {
  const res = await app.inject({
    method: 'POST',
    url: `/api/v1/business/organizations/${orgId}/branches`,
    headers: auth(token),
    payload: {
      name: 'مخزن مدينة نصر',
      kind: 'warehouse',
      governorate: 'القاهرة',
      area: 'مدينة نصر',
      address: '٧ ش مصطفى النحاس',
      contactName: 'سيد النجار',
      contactPhone: '+201000000103',
      loadingInstructions: 'المخزن في البدروم، فيه رامب',
      ...over,
    },
  });
  if (res.statusCode !== 200) throw new Error(`add branch failed: ${res.statusCode} ${res.body}`);
  return res.json().branch as { id: string; name: string; address: string };
}

export async function addCustomer(
  app: FastifyInstance,
  token: string,
  orgId: string,
  over: Record<string, unknown> = {},
) {
  const res = await app.inject({
    method: 'POST',
    url: `/api/v1/business/organizations/${orgId}/customers`,
    headers: auth(token),
    payload: {
      name: 'شركة النور للتجارة',
      phone: '+201112223334',
      address: {
        label: 'المخزن',
        area: 'مدينة نصر',
        address: '٧ ش مصطفى النحاس',
        floor: '0',
        hasElevator: true,
      },
      ...over,
    },
  });
  if (res.statusCode !== 200) throw new Error(`add customer failed: ${res.statusCode} ${res.body}`);
  return res.json().customer as { id: string; name: string; phone: string; addresses: unknown[] };
}

export async function addTemplate(
  app: FastifyInstance,
  token: string,
  orgId: string,
  over: Record<string, unknown> = {},
) {
  const res = await app.inject({
    method: 'POST',
    url: `/api/v1/business/organizations/${orgId}/templates`,
    headers: auth(token),
    payload: {
      name: 'غرفة نوم كاملة',
      items: [
        { category: 'wardrobe', quantity: 1, lengthCm: 180, widthCm: 60, heightCm: 220, weightKg: 90 },
        { category: 'bed', quantity: 1, lengthCm: 200, widthCm: 160, heightCm: 60, weightKg: 80 },
      ],
      loadingHelp: true,
      ...over,
    },
  });
  if (res.statusCode !== 200) throw new Error(`add template failed: ${res.statusCode} ${res.body}`);
  return res.json().template as { id: string; name: string; items: unknown[] };
}

export async function quoteFor(
  app: FastifyInstance,
  token: string,
  over: Record<string, unknown> = {},
) {
  const res = await app.inject({
    method: 'POST',
    url: '/api/v1/quotes',
    headers: auth(token),
    payload: {
      pickupZoneId: 'zn_nasr_city',
      dropoffZoneId: 'zn_heliopolis',
      pickupAddress: '٧ ش مصطفى النحاس، مدينة نصر',
      dropoffAddress: '٣١ ش بغداد، مصر الجديدة',
      scheduledAt: new Date(Date.now() + 3 * 3600_000).toISOString(),
      items: over.items ?? [{ category: 'fridge', quantity: 1 }],
      needsLoadingHelp: over.needsLoadingHelp ?? false,
      stairsFloors: 0,
      photoIds: [],
      ...(over.weightKg !== undefined ? { weightKg: over.weightKg } : {}),
      ...(over.volumeM3 !== undefined ? { volumeM3: over.volumeM3 } : {}),
    },
  });
  if (res.statusCode !== 200) throw new Error(`quote failed: ${res.statusCode} ${res.body}`);
  return res.json();
}

export async function bookShipment(
  app: FastifyInstance,
  token: string,
  orgId: string,
  locationId: string,
  over: Record<string, unknown> = {},
) {
  const quote = (over.quote as Record<string, unknown>) ?? (await quoteFor(app, token));
  const res = await app.inject({
    method: 'POST',
    url: `/api/v1/business/organizations/${orgId}/shipments`,
    headers: auth(token),
    payload: {
      quoteId: quote.quoteId,
      locationId,
      paymentMethod: 'online',
      paymentResponsibility: 'company',
      receiverName: 'شركة النور للتجارة',
      receiverPhone: '+201112223334',
      orderRef: 'ORD-2001',
      ...over,
      quote: undefined,
    },
  });
  if (res.statusCode !== 200) throw new Error(`book failed: ${res.statusCode} ${res.body}`);
  return { quote, shipment: res.json().shipment };
}

/** A company with an owner and its main branch, ready to book against. */
export async function seededCompany(app: FastifyInstance) {
  const ownerToken = await signIn(app, OWNER_PHONE);
  const org = await createOrganization(app, ownerToken);
  const branches = await app.inject({
    method: 'GET',
    url: `/api/v1/business/organizations/${org.id}/branches`,
    headers: auth(ownerToken),
  });
  const mainBranch = branches.json().branches[0] as { id: string };
  return { ownerToken, org, mainBranchId: mainBranch.id };
}

export async function invite(
  app: FastifyInstance,
  token: string,
  orgId: string,
  phone: string,
  role: string,
) {
  const res = await app.inject({
    method: 'POST',
    url: `/api/v1/business/organizations/${orgId}/team/invitations`,
    headers: auth(token),
    payload: { phone, role },
  });
  if (res.statusCode !== 200) throw new Error(`invite failed: ${res.statusCode} ${res.body}`);
  return res.json().invitation as { id: string };
}

export async function acceptInvitation(app: FastifyInstance, token: string, invitationId: string) {
  const res = await app.inject({
    method: 'POST',
    url: `/api/v1/business/invitations/${invitationId}/accept`,
    headers: auth(token),
  });
  if (res.statusCode !== 200) throw new Error(`accept failed: ${res.statusCode} ${res.body}`);
  return res.json();
}
