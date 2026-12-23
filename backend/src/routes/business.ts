import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { DB } from '../db/index.js';
import { conflict, forbidden, notFound, badRequest } from '../lib/errors.js';
import { newId } from '../lib/ids.js';
import { hours, isPast, nowIso, startOfCairoDay } from '../lib/time.js';
import { IsoDate, parse, zBool, zNum } from '../lib/validate.js';
import { makeAuth, normalizePhone } from '../lib/auth.js';
import { bookFromQuote, loadQuote } from '../domain/booking.js';
import { applyTransition, loadJob, serializeJob } from '../domain/jobs.js';
import { appealEligibility, raiseAppeal } from '../domain/appeals.js';
import { cancellationPreview, cancelJob } from '../domain/cancellation.js';
import { ensureReference } from '../domain/references.js';
import {
  audit,
  can,
  capabilitiesFor,
  membershipsFor,
  membershipFor,
  membersOf,
  activeOwnerCount,
  requireCapability,
  ORG_ROLES,
  roleLabel,
  type OrgRole,
} from '../domain/organizations.js';
import { quoteJson, type QuoteRow } from './quotes.js';
import {
  assertActiveEmployee,
  forbiddenForRole,
  markReassignmentNeeded,
  mayConfirmReceipt,
  mayReadDeliveryCode,
  reassignShipment,
  recordCodeAccess,
  shipmentResponsibility,
} from '../domain/businessShipments.js';
import { notify } from '../domain/casework.js';
import { estimate } from '../domain/estimator.js';
import { priceJob } from '../domain/pricing.js';
import { distanceBetween } from '../domain/distance.js';
import { findZone } from '../domain/zones.js';
import { isoFromNow } from '../lib/time.js';

/**
 * MOVZI Business API.
 *
 * Everything here hangs off one company and one membership. The order of every
 * handler is the same and it is not negotiable: resolve the caller's membership,
 * ask the matrix whether the role may do this, and only then read or write.
 * No route trusts an organization id from the body, and no route lets a caller
 * name a company the caller is not in: [membershipFor] answers 404 for those.
 */

const CATEGORIES = [
  'furniture',
  'appliances',
  'wholesale',
  'ecommerce',
  'factory',
  'warehouse',
  'equipment',
  'other',
] as const;

const VOLUMES = ['1-5', '6-20', '21-50', '51-100', '100+', 'unknown'] as const;

const LOCATION_KINDS = ['showroom', 'branch', 'warehouse', 'factory', 'office', 'other'] as const;

const CreateOrgBody = z.object({
  name: z.string().min(2).max(120),
  category: z.enum(CATEGORIES),
  governorate: z.string().min(2).max(60).optional(),
  area: z.string().min(2).max(60).optional(),
  address: z.string().min(3).max(300).optional(),
  branchName: z.string().min(1).max(80).optional(),
  contactName: z.string().min(2).max(80).optional(),
  contactPhone: z.string().min(6).max(30).optional(),
  email: z.string().email().max(160).optional(),
  logoPhotoId: z.string().max(60).optional(),
  monthlyVolume: z.enum(VOLUMES).optional(),
  cargoCategories: z.array(z.string().max(40)).max(20).optional(),
  branchesDeclared: zNum(z.number().int().min(1).max(500)).optional(),
});

const PatchOrgBody = z.object({
  name: z.string().min(2).max(120).optional(),
  category: z.enum(CATEGORIES).optional(),
  governorate: z.string().min(2).max(60).optional(),
  area: z.string().min(2).max(60).optional(),
  logoPhotoId: z.string().max(60).nullable().optional(),
  monthlyVolume: z.enum(VOLUMES).optional(),
  cargoCategories: z.array(z.string().max(40)).max(20).optional(),
  branchesDeclared: zNum(z.number().int().min(1).max(500)).optional(),
});

const LocationBody = z.object({
  name: z.string().min(1).max(80),
  kind: z.enum(LOCATION_KINDS),
  governorate: z.string().max(60).optional(),
  area: z.string().max(60).optional(),
  address: z.string().min(3).max(300),
  lat: zNum(z.number().min(-90).max(90)).optional(),
  lng: zNum(z.number().min(-180).max(180)).optional(),
  contactName: z.string().max(80).optional(),
  contactPhone: z.string().max(30).optional(),
  loadingInstructions: z.string().max(500).optional(),
  floor: z.string().max(20).optional(),
  accessNotes: z.string().max(300).optional(),
});

const CustomerBody = z.object({
  name: z.string().min(2).max(120),
  phone: z.string().min(6).max(30),
  notes: z.string().max(500).optional(),
  address: z
    .object({
      label: z.string().max(40).optional(),
      governorate: z.string().max(60).optional(),
      area: z.string().min(1).max(60),
      address: z.string().min(3).max(300),
      floor: z.string().max(20).optional(),
      hasElevator: zBool().optional(),
      instructions: z.string().max(300).optional(),
      lat: zNum(z.number().min(-90).max(90)).optional(),
      lng: zNum(z.number().min(-180).max(180)).optional(),
      isDefault: zBool().optional(),
    })
    .optional(),
});

const AddressBody = z.object({
  label: z.string().max(40).optional(),
  governorate: z.string().max(60).optional(),
  area: z.string().min(1).max(60),
  address: z.string().min(3).max(300),
  floor: z.string().max(20).optional(),
  hasElevator: zBool().optional(),
  instructions: z.string().max(300).optional(),
  lat: zNum(z.number().min(-90).max(90)).optional(),
  lng: zNum(z.number().min(-180).max(180)).optional(),
  isDefault: zBool().optional(),
});

const TemplateItem = z.object({
  category: z.string().min(1).max(60),
  label: z.string().max(80).optional(),
  quantity: zNum(z.number().int().positive().max(500)),
  lengthCm: zNum(z.number().positive().max(2000)).optional(),
  widthCm: zNum(z.number().positive().max(2000)).optional(),
  heightCm: zNum(z.number().positive().max(2000)).optional(),
  weightKg: zNum(z.number().positive().max(20000)).optional(),
});

const TemplateBody = z.object({
  name: z.string().min(1).max(80),
  items: z.array(TemplateItem).min(1).max(40),
  loadingHelp: zBool(false),
  vehicleCode: z.string().max(20).optional(),
  handlingNotes: z.string().max(500).optional(),
  preferredLocationId: z.string().max(60).optional(),
});

const BookBody = z.object({
  quoteId: z.string().min(1),
  locationId: z.string().min(1),
  paymentMethod: z.enum(['cod', 'online']),
  paymentResponsibility: z.enum(['company', 'recipient']).default('recipient'),
  receiverName: z.string().min(2).max(120),
  receiverPhone: z.string().min(6).max(30),
  orderRef: z.string().max(60).optional(),
  driverInstructions: z.string().max(300).optional(),
  internalNotes: z.string().max(500).optional(),
  customerId: z.string().max(60).optional(),
  saveCustomer: zBool(false),
  saveAsTemplate: z.object({ name: z.string().min(1).max(80) }).optional(),
});

const InviteBody = z.object({
  phone: z.string().min(6).max(30),
  role: z.enum(['manager', 'dispatcher', 'accountant', 'owner']),
});

const RoleBody = z.object({ role: z.enum(['manager', 'dispatcher', 'accountant', 'owner']) });
const AssigneeBody = z.object({ employeeId: z.string().min(1) });

const ReasonBody = z.object({ revision: z.string().max(512).optional(), reason: z.string().min(3).max(300) });

const OpsSuspendBody = z.object({ reason: z.string().min(3).max(300) });

// ---------------------------------------------------------------------------
// JSON shapes
// ---------------------------------------------------------------------------

export function orgJson(db: DB, orgId: string, role: OrgRole) {
  const org = db.prepare('SELECT * FROM organizations WHERE id = ?').get(orgId) as
    | Record<string, any>
    | undefined;
  if (!org) throw notFound('Organization not found');
  const counts = db
    .prepare(
      `SELECT
         (SELECT count(*) FROM organization_locations WHERE organization_id = ? AND archived_at IS NULL) AS branches,
         (SELECT count(*) FROM organization_memberships WHERE organization_id = ? AND status = 'active') AS members,
         (SELECT count(*) FROM business_customers WHERE organization_id = ? AND archived_at IS NULL) AS customers,
         (SELECT count(*) FROM shipment_templates WHERE organization_id = ? AND archived_at IS NULL) AS templates,
         (SELECT count(*) FROM jobs WHERE organization_id = ?) AS shipments`,
    )
    .get(orgId, orgId, orgId, orgId, orgId) as Record<string, number>;
  return {
    id: org.id,
    name: org.name,
    category: org.category,
    governorate: org.governorate,
    area: org.area,
    logoPhotoId: org.logo_photo_id,
    verificationStatus: org.verification_status,
    status: org.status,
    statusReason: org.status_reason,
    monthlyVolume: org.monthly_volume,
    cargoCategories: org.cargo_categories ? JSON.parse(org.cargo_categories) : [],
    branchesDeclared: org.branches_declared,
    role,
    // The Arabic label, from the one place that maps a role to words. The app used
    // to hold its own copy of this map, which is how a screenshot ended up calling a
    // dispatcher "مالك الحساب": the label and the session could disagree.
    roleLabel: roleLabel(role),
    capabilities: capabilitiesFor(role),
    counts: {
      branches: counts.branches,
      members: counts.members,
      customers: counts.customers,
      templates: counts.templates,
      shipments: counts.shipments,
    },
    createdAt: org.created_at,
    updatedAt: org.updated_at,
  };
}

function locationJson(row: Record<string, any>) {
  return {
    id: row.id,
    name: row.name,
    kind: row.kind,
    governorate: row.governorate,
    area: row.area,
    address: row.address,
    lat: row.lat,
    lng: row.lng,
    contactName: row.contact_name,
    contactPhone: row.contact_phone,
    loadingInstructions: row.loading_instructions,
    floor: row.floor,
    accessNotes: row.access_notes,
    isPreferred: Boolean(row.is_preferred),
    archivedAt: row.archived_at,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function addressJson(row: Record<string, any>) {
  return {
    id: row.id,
    label: row.label,
    governorate: row.governorate,
    area: row.area,
    address: row.address,
    floor: row.floor,
    hasElevator: row.has_elevator === null ? null : Boolean(row.has_elevator),
    instructions: row.instructions,
    lat: row.lat,
    lng: row.lng,
    isDefault: Boolean(row.is_default),
  };
}

function customerJson(db: DB, row: Record<string, any>) {
  const addresses = db
    .prepare(
      'SELECT * FROM business_customer_addresses WHERE customer_id = ? ORDER BY is_default DESC, created_at ASC',
    )
    .all(row.id) as Record<string, any>[];
  return {
    id: row.id,
    name: row.name,
    phone: row.phone,
    notes: row.notes,
    archivedAt: row.archived_at,
    addresses: addresses.map(addressJson),
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function templateJson(row: Record<string, any>) {
  const items = db_items(row);
  return {
    id: row.id,
    name: row.name,
    items,
    loadingHelp: Boolean(row.loading_help),
    vehicleCode: row.vehicle_code,
    handlingNotes: row.handling_notes,
    preferredLocationId: row.preferred_location_id,
    archivedAt: row.archived_at,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

/** Template items come from the row's own stored JSON, which is the copy a booking prices. */
function db_items(row: Record<string, any>) {
  try {
    return JSON.parse(row.items);
  } catch {
    return [];
  }
}

/** Today in Cairo, as an inclusive ISO range. The business day is the customer's day. */
export function cairoDayRange(at: Date = new Date()): { from: string; to: string } {
  const start = startOfCairoDay(at);
  const end = new Date(start.getTime() + 24 * 3600_000 - 1);
  return { from: start.toISOString(), to: end.toISOString() };
}

const ACTIVE_STATES = [
  'requested',
  'assigned',
  'en_route_pickup',
  'at_pickup',
  'loaded',
  'in_transit',
  'at_dropoff',
];
const DONE_STATES = ['delivered', 'completed'];

/**
 * One business shipment, for the company's own screens.
 *
 * It is the customer view of the move (the same serializer the personal app
 * uses, called as the person who booked it) plus the company facts, with two
 * things removed on purpose: the platform's commission and the driver's payout
 * are not a company's business, and a role without the cost capability does not
 * get the price at all.
 */
export function businessShipmentJson(
  db: DB,
  jobId: string,
  opts: {
    canSeeCosts: boolean;
    /** The caller is the person booking this shipment right now: they see its quote. */
    canSeeQuote?: boolean;
  },
) {
  const row = db.prepare('SELECT * FROM jobs WHERE id = ?').get(jobId) as
    | (Record<string, any> & { shipper_id: string })
    | undefined;
  if (!row) throw notFound('Shipment not found');
  const base = serializeJob(db, row as any, { id: row.shipper_id, role: 'shipper' } as any, {
    events: false,
    otp: opts.canSeeCosts,
  }) as Record<string, any>;
  const creator = row.created_by_user_id
    ? (db.prepare('SELECT name FROM users WHERE id = ?').get(row.created_by_user_id) as
        | { name: string }
        | undefined)
    : undefined;
  const branch = row.pickup_location_id
    ? (db.prepare('SELECT * FROM organization_locations WHERE id = ?').get(row.pickup_location_id) as
        | Record<string, any>
        | undefined)
    : undefined;
  const pricing = base.pricing as Record<string, any> | undefined;
  const out: Record<string, any> = {
    ...base,
    // The company's own reference and the branch it left from, which is what its
    // staff search by. Both are snapshots on the job, not live joins.
    orderRef: row.order_ref,
    branch: branch ? { id: branch.id, name: branch.name, area: branch.area } : null,
    createdBy: creator ? { name: creator.name } : null,
    paymentResponsibility: row.payment_responsibility,
    bookingSource: row.booking_source,
    driverInstructions: row.driver_instructions,
    // Why a cancelled move was cancelled, so the company's list can offer the
    // reason instead of a dead card. It is the company's own note, never the
    // driver's or the recipient's.
    cancelReason: row.status === 'cancelled' ? (row.cancel_reason ?? null) : null,
    // Whether the company has a complaint open on this move. The app has read
    // this key all along and the server never sent it, so the indicator was
    // always false.
    disputeFlagged: Boolean(row.dispute_flagged),
    appealEligible: Boolean(row.resolved_at) && appealEligibility(db, row as any).eligible,
  };

  // Who is responsible now, and what the viewer may do about it. The creator is
  // kept forever; responsibility is the reference that moves.
  const responsibility = shipmentResponsibility(db, jobId);
  const assignee = responsibility.assignedEmployeeId
    ? (db
        .prepare('SELECT id, name, phone FROM users WHERE id = ?')
        .get(responsibility.assignedEmployeeId) as
        | { id: string; name: string; phone: string }
        | undefined)
    : undefined;
  const confirmation = db
    .prepare(
      `SELECT confirmation_actor_user_id, confirmation_at FROM jobs WHERE id = ?`,
    )
    .get(jobId) as { confirmation_actor_user_id: string | null; confirmation_at: string | null };
  const confirmActor = confirmation.confirmation_actor_user_id
    ? (db.prepare('SELECT name FROM users WHERE id = ?').get(confirmation.confirmation_actor_user_id) as
        | { name: string }
        | undefined)
    : undefined;
  const delivery = db
    .prepare('SELECT pod_otp_verified_at FROM jobs WHERE id = ?')
    .get(jobId) as { pod_otp_verified_at: string | null };
  // The delivery code never travels in the shipment payload. It has one endpoint,
  // it belongs to the receiver, and that endpoint stops answering once the code has
  // been verified. A copy here would outlive both rules.
  delete out.podOtp;
  out.responsibility = {
    assignedEmployee: assignee ? { id: assignee.id, name: assignee.name } : null,
    reassignmentRequired: responsibility.reassignmentRequired,
    // Whether the recipient has verified the delivery. The digits are never in
    // this payload: they have one endpoint, and it stops answering once this is set.
    recipientVerifiedAt: delivery.pod_otp_verified_at,
    confirmation: confirmation.confirmation_at
      ? {
          actorName: confirmActor?.name ?? null,
          at: confirmation.confirmation_at,
        }
      : null,
  };

  if (opts.canSeeCosts) {
    out.internalNotes = row.internal_notes;
    out.cost = pricing ? pricing.total : null;
    out.pricing = pricing
      ? { lineItems: pricing.lineItems, subtotal: pricing.subtotal, total: pricing.total }
      : null;
    return out;
  }

  // A role without 'shipments.costs' gets no money fields at all: absent, not
  // present-and-null. A null still tells the client that a price exists, where it
  // lives and that hiding it is a rendering choice; a missing key says the server
  // never sent it, which is the only version of this a client cannot undo.
  delete out.internalNotes;
  delete out.receiptToken;
  delete out.pricing;
  delete out.cash;
  if (out.cancellation && typeof out.cancellation === 'object') {
    // Who owes what for a cancellation is company spending too. The facts a
    // dispatcher does need (was it cancelled, does the load come back) stay.
    const c = { ...(out.cancellation as Record<string, any>) };
    delete c.charge;
    delete c.compensation;
    delete c.platformFee;
    out.cancellation = c;
  }
  // The quote for the booking being created, and nothing older than it.
  if (opts.canSeeQuote && pricing) out.quoteTotal = pricing.total;
  return out;
}

export { ACTIVE_STATES, DONE_STATES };

/** Everyone in the company who can reassign a shipment hears that one is waiting. */
function notifyReassigners(db: DB, organizationId: string, count: number): void {
  const rows = db
    .prepare(
      `SELECT user_id FROM organization_memberships
        WHERE organization_id = ? AND status = 'active' AND role IN ('owner','manager')`,
    )
    .all(organizationId) as { user_id: string }[];
  for (const row of rows) {
    notify(db, {
      userId: row.user_id,
      kind: 'business_reassignment',
      body: `عندك ${count} نقلة محتاجة تحديد مسؤول جديد`,
      reference: organizationId,
    });
  }
}

export function registerBusinessRoutes(app: FastifyInstance, db: DB, auth: ReturnType<typeof makeAuth>) {
  const org = (req: { params: unknown; user?: { id: string } }) =>
    (req.params as { orgId: string }).orgId;

  /** Every business route: the caller must be signed in. Membership decides the rest. */
  const member = (req: { params: unknown; user?: { id: string } }, capability?: Parameters<typeof can>[1]) =>
    requireCapability(db, req.user!.id, org(req), capability ?? 'org.view');

  // -------------------------------------------------------------------------
  // Workspaces and the company itself (sections 3, 5, 17)
  // -------------------------------------------------------------------------

  /**
   * What the workspace switcher shows: the personal account always, then every
   * company this person is in, with the role and what it may do. The active
   * workspace is the client's to remember; the server never guesses it.
   */
  app.get('/business/workspaces', async (req) => {
    const user = db.prepare('SELECT id, name, phone, email FROM users WHERE id = ?').get(req.user!.id) as
      | { id: string; name: string; phone: string; email: string | null }
      | undefined;
    if (!user) throw notFound('Account not found');
    const memberships = membershipsFor(db, user.id);
    return {
      personal: { kind: 'personal', name: user.name, phone: user.phone },
      workspaces: memberships.map((m) => ({
        kind: 'business',
        organizationId: m.organization_id,
        name: m.organization.name,
        category: m.organization.category,
        logoPhotoId: m.organization.logo_photo_id,
        role: m.role,
        roleLabel: roleLabel(m.role),
        capabilities: capabilitiesFor(m.role),
        verificationStatus: m.organization.verification_status,
        status: m.organization.status,
      })),
    };
  });

  /**
   * Business onboarding, transactional and idempotent (section 5).
   *
   * Idempotent twice over: the Idempotency-Key replay above covers a retried
   * request, and an owner who already has a company with the same name gets that
   * company back instead of a second one, which is what a double tap deserves.
   */
  app.post('/business/organizations', async (req) => {
    if (req.user!.role !== 'shipper') throw forbidden('A customer account is required.');
    const body = parse(CreateOrgBody, req.body);
    const userId = req.user!.id;
    const existing = db
      .prepare(
        `SELECT o.id FROM organizations o JOIN organization_memberships m ON m.organization_id = o.id
         WHERE m.user_id = ? AND m.role = 'owner' AND m.status = 'active' AND o.name = ?`,
      )
      .get(userId, body.name) as { id: string } | undefined;
    if (existing) {
      const m = membershipFor(db, userId, existing.id);
      return { organization: orgJson(db, existing.id, m.role), created: false };
    }

    const id = newId('org');
    const at = nowIso();
    const create = db.transaction(() => {
      db.prepare(
        `INSERT INTO organizations
           (id, name, category, governorate, area, logo_photo_id, verification_status, status,
            monthly_volume, cargo_categories, branches_declared, created_by, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, 'basic', 'active', ?, ?, ?, ?, ?, ?)`,
      ).run(
        id,
        body.name,
        body.category,
        body.governorate ?? null,
        body.area ?? null,
        body.logoPhotoId ?? null,
        body.monthlyVolume ?? null,
        body.cargoCategories ? JSON.stringify(body.cargoCategories) : null,
        body.branchesDeclared ?? null,
        userId,
        at,
        at,
      );
      db.prepare(
        `INSERT INTO organization_memberships
           (id, organization_id, user_id, role, status, joined_at, created_at, updated_at)
         VALUES (?, ?, ?, 'owner', 'active', ?, ?, ?)`,
      ).run(newId('omem'), id, userId, at, at, at);
      // The main branch is created with the company: every booking starts somewhere,
      // and a company with no address cannot make its first one.
      db.prepare(
        `INSERT INTO organization_locations
           (id, organization_id, name, kind, governorate, area, address, contact_name, contact_phone,
            is_preferred, created_at, updated_at)
         VALUES (?, ?, ?, 'branch', ?, ?, ?, ?, ?, 1, ?, ?)`,
      ).run(
        newId('oloc'),
        id,
        body.branchName ?? 'الفرع الرئيسي',
        body.governorate ?? null,
        body.area ?? null,
        body.address ?? '—',
        body.contactName ?? null,
        body.contactPhone ? normalizePhone(body.contactPhone) ?? body.contactPhone : null,
        at,
        at,
      );
      if (body.email) {
        db.prepare('UPDATE users SET email = COALESCE(email, ?) WHERE id = ?').run(body.email, userId);
      }
      audit(db, {
        organizationId: id,
        actorUserId: userId,
        actorRole: 'owner',
        action: 'organization.created',
        targetType: 'organization',
        targetId: id,
        detail: { name: body.name, category: body.category },
      });
    });
    create();
    return { organization: orgJson(db, id, 'owner'), created: true };
  });

  app.get('/business/organizations/:orgId', async (req) => {
    const m = member(req);
    return { organization: orgJson(db, m.organization_id, m.role) };
  });

  app.patch('/business/organizations/:orgId', async (req) => {
    const m = member(req, 'org.settings.write');
    const body = parse(PatchOrgBody, req.body);
    const sets: string[] = [];
    const values: unknown[] = [];
    const map: Record<string, unknown> = {
      name: body.name,
      category: body.category,
      governorate: body.governorate,
      area: body.area,
      logo_photo_id: body.logoPhotoId,
      monthly_volume: body.monthlyVolume,
      cargo_categories: body.cargoCategories ? JSON.stringify(body.cargoCategories) : undefined,
      branches_declared: body.branchesDeclared,
    };
    for (const [column, value] of Object.entries(map)) {
      if (value !== undefined) {
        sets.push(`${column} = ?`);
        values.push(value);
      }
    }
    if (!sets.length) throw badRequest('Nothing to change');
    sets.push('updated_at = ?');
    values.push(nowIso(), m.organization_id);
    db.prepare(`UPDATE organizations SET ${sets.join(', ')} WHERE id = ?`).run(...(values as any[]));
    audit(db, {
      organizationId: m.organization_id,
      actorUserId: req.user!.id,
      actorRole: m.role,
      action: 'organization.updated',
      targetType: 'organization',
      targetId: m.organization_id,
      detail: body,
    });
    return { organization: orgJson(db, m.organization_id, m.role) };
  });

  app.get('/business/organizations/:orgId/audit', async (req) => {
    const m = member(req, 'audit.view');
    const rows = db
      .prepare(
        `SELECT e.*, u.name AS actor_name FROM organization_audit_events e
         LEFT JOIN users u ON u.id = e.actor_user_id
         WHERE e.organization_id = ? ORDER BY e.created_at DESC LIMIT 100`,
      )
      .all(m.organization_id) as Record<string, any>[];
    return {
      events: rows.map((r) => ({
        id: r.id,
        action: r.action,
        actor: r.actor_name ?? null,
        actorRole: r.actor_role,
        targetType: r.target_type,
        targetId: r.target_id,
        detail: r.detail ? JSON.parse(r.detail) : null,
        at: r.created_at,
      })),
    };
  });
}

export function registerBusinessLocationRoutes(
  app: FastifyInstance,
  db: DB,
  auth: ReturnType<typeof makeAuth>,
) {
  const member = (
    req: { params: unknown; user?: { id: string } },
    capability: Parameters<typeof can>[1] = 'org.view',
  ) => requireCapability(db, req.user!.id, (req.params as { orgId: string }).orgId, capability);

  // -------------------------------------------------------------------------
  // Branches and warehouses (section 11)
  // -------------------------------------------------------------------------

  app.get('/business/organizations/:orgId/branches', async (req) => {
    const m = member(req, 'branches.view');
    const q = req.query as Record<string, unknown>;
    const includeArchived = q.includeArchived === 'true';
    const rows = db
      .prepare(
        `SELECT * FROM organization_locations
         WHERE organization_id = ? ${includeArchived ? '' : 'AND archived_at IS NULL'}
         ORDER BY is_preferred DESC, created_at ASC`,
      )
      .all(m.organization_id) as Record<string, any>[];
    return { branches: rows.map(locationJson) };
  });

  app.post('/business/organizations/:orgId/branches', async (req) => {
    const m = member(req, 'branches.write');
    const body = parse(LocationBody, req.body);
    const at = nowIso();
    const id = newId('oloc');
    db.transaction(() => {
      db.prepare(
        `INSERT INTO organization_locations
           (id, organization_id, name, kind, governorate, area, address, lat, lng, contact_name,
            contact_phone, loading_instructions, floor, access_notes, is_preferred, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?)`,
      ).run(
        id,
        m.organization_id,
        body.name,
        body.kind,
        body.governorate ?? null,
        body.area ?? null,
        body.address,
        body.lat ?? null,
        body.lng ?? null,
        body.contactName ?? null,
        body.contactPhone ? normalizePhone(body.contactPhone) ?? body.contactPhone : null,
        body.loadingInstructions ?? null,
        body.floor ?? null,
        body.accessNotes ?? null,
        at,
        at,
      );
      audit(db, {
        organizationId: m.organization_id,
        actorUserId: req.user!.id,
        actorRole: m.role,
        action: 'branch.created',
        targetType: 'branch',
        targetId: id,
        detail: { name: body.name, kind: body.kind },
      });
    })();
    const row = db.prepare('SELECT * FROM organization_locations WHERE id = ?').get(id) as Record<string, any>;
    return { branch: locationJson(row) };
  });

  app.patch('/business/organizations/:orgId/branches/:branchId', async (req) => {
    const m = member(req, 'branches.write');
    const { branchId } = req.params as { branchId: string };
    const row = db
      .prepare('SELECT * FROM organization_locations WHERE id = ? AND organization_id = ?')
      .get(branchId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Branch not found');
    if (row.archived_at) throw conflict('This branch is archived. Restore it before editing it.');
    const body = parse(LocationBody.partial(), req.body);
    const map: Record<string, unknown> = {
      name: body.name,
      kind: body.kind,
      governorate: body.governorate,
      area: body.area,
      address: body.address,
      lat: body.lat,
      lng: body.lng,
      contact_name: body.contactName,
      contact_phone: body.contactPhone ? normalizePhone(body.contactPhone) ?? body.contactPhone : undefined,
      loading_instructions: body.loadingInstructions,
      floor: body.floor,
      access_notes: body.accessNotes,
    };
    const sets: string[] = [];
    const values: unknown[] = [];
    for (const [column, value] of Object.entries(map)) {
      if (value !== undefined) {
        sets.push(`${column} = ?`);
        values.push(value);
      }
    }
    // The company has one main branch. Setting this one clears the last one in
    // the same transaction, so there is never a moment with two or none.
    const wantsPreferred = req.body && (req.body as any).isPreferred === true;
    if (wantsPreferred) {
      sets.push('is_preferred = ?');
      values.push(1);
    }
    if (!sets.length) throw badRequest('Nothing to change');
    sets.push('updated_at = ?');
    values.push(nowIso(), branchId);
    // Editing a branch never rewrites a shipment: the job holds its own address
    // snapshot, which is the whole reason the snapshot exists.
    db.transaction(() => {
      if (wantsPreferred) {
        db.prepare(
          `UPDATE organization_locations SET is_preferred = 0, updated_at = ?
           WHERE organization_id = ? AND id <> ? AND is_preferred = 1`,
        ).run(nowIso(), m.organization_id, branchId);
      }
      db.prepare(`UPDATE organization_locations SET ${sets.join(', ')} WHERE id = ?`).run(
        ...(values as any[]),
      );
    })();
    audit(db, {
      organizationId: m.organization_id,
      actorUserId: req.user!.id,
      actorRole: m.role,
      action: 'branch.updated',
      targetType: 'branch',
      targetId: branchId,
      detail: body,
    });
    return {
      branch: locationJson(
        db.prepare('SELECT * FROM organization_locations WHERE id = ?').get(branchId) as Record<string, any>,
      ),
    };
  });

  app.post('/business/organizations/:orgId/branches/:branchId/archive', async (req) => {
    const m = member(req, 'branches.write');
    const { branchId } = req.params as { branchId: string };
    const row = db
      .prepare('SELECT * FROM organization_locations WHERE id = ? AND organization_id = ?')
      .get(branchId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Branch not found');
    if (row.archived_at) return { branch: locationJson(row) };
    const replacement = db.prepare(`SELECT id FROM organization_locations
      WHERE organization_id=? AND id<>? AND archived_at IS NULL
      ORDER BY is_preferred DESC, created_at ASC, id ASC LIMIT 1`).get(m.organization_id, branchId) as {id:string}|undefined;
    if (!replacement) throw conflict('Add another branch before archiving your last active branch.');
    const at = nowIso();
    db.transaction(() => {
      db.prepare(
        'UPDATE organization_locations SET archived_at = ?, is_preferred = 0, updated_at = ? WHERE id = ?',
      ).run(at, at, branchId);
      db.prepare("UPDATE organization_locations SET is_preferred=1, updated_at=? WHERE id=? AND is_preferred=0")
        .run(at, replacement.id);
      audit(db, {
        organizationId: m.organization_id,
        actorUserId: req.user!.id,
        actorRole: m.role,
        action: 'branch.archived',
        targetType: 'branch',
        targetId: branchId,
        detail: { name: row.name },
      });
    })();
    return {
      branch: locationJson(
        db.prepare('SELECT * FROM organization_locations WHERE id = ?').get(branchId) as Record<string, any>,
      ),
    };
  });

  app.post('/business/organizations/:orgId/branches/:branchId/restore', async (req) => {
    const m = member(req, 'branches.write');
    const { branchId } = req.params as { branchId: string };
    const row = db
      .prepare('SELECT * FROM organization_locations WHERE id = ? AND organization_id = ?')
      .get(branchId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Branch not found');
    db.prepare('UPDATE organization_locations SET archived_at = NULL, updated_at = ? WHERE id = ?').run(
      nowIso(),
      branchId,
    );
    audit(db, {
      organizationId: m.organization_id,
      actorUserId: req.user!.id,
      actorRole: m.role,
      action: 'branch.restored',
      targetType: 'branch',
      targetId: branchId,
      detail: {},
    });
    return {
      branch: locationJson(
        db.prepare('SELECT * FROM organization_locations WHERE id = ?').get(branchId) as Record<string, any>,
      ),
    };
  });

  app.post('/business/organizations/:orgId/branches/:branchId/prefer', async (req) => {
    const m = member(req, 'branches.write');
    const { branchId } = req.params as { branchId: string };
    const row = db
      .prepare('SELECT * FROM organization_locations WHERE id = ? AND organization_id = ?')
      .get(branchId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Branch not found');
    if (row.archived_at) throw conflict('An archived branch cannot be the preferred one.');
    db.transaction(() => {
      db.prepare('UPDATE organization_locations SET is_preferred = 0 WHERE organization_id = ?').run(
        m.organization_id,
      );
      db.prepare('UPDATE organization_locations SET is_preferred = 1, updated_at = ? WHERE id = ?').run(
        nowIso(),
        branchId,
      );
    })();
    return {
      branch: locationJson(
        db.prepare('SELECT * FROM organization_locations WHERE id = ?').get(branchId) as Record<string, any>,
      ),
    };
  });

  // -------------------------------------------------------------------------
  // Customer directory (section 12)
  // -------------------------------------------------------------------------

  app.get('/business/organizations/:orgId/customers', async (req) => {
    const m = member(req, 'customers.view');
    const q = req.query as Record<string, unknown>;
    const search = typeof q.q === 'string' ? q.q.trim() : '';
    const includeArchived = q.includeArchived === 'true';
    const clauses = ['organization_id = ?'];
    const params: unknown[] = [m.organization_id];
    if (!includeArchived) clauses.push('archived_at IS NULL');
    if (search) {
      clauses.push('(name LIKE ? OR phone LIKE ?)');
      params.push(`%${search}%`, `%${search}%`);
    }
    const rows = db
      .prepare(`SELECT * FROM business_customers WHERE ${clauses.join(' AND ')} ORDER BY updated_at DESC LIMIT 200`)
      .all(...(params as any[])) as Record<string, any>[];
    return { customers: rows.map((r) => customerJson(db, r)) };
  });

  app.post('/business/organizations/:orgId/customers', async (req) => {
    const m = member(req, 'customers.write');
    const body = parse(CustomerBody, req.body);
    const phone = normalizePhone(body.phone);
    if (!phone) throw badRequest('phone: not an Egyptian mobile number');
    const existing = db
      .prepare('SELECT * FROM business_customers WHERE organization_id = ? AND phone = ?')
      .get(m.organization_id, phone) as Record<string, any> | undefined;
    if (existing && !existing.archived_at) {
      throw conflict('This number is already in your customer directory.', 'already_member');
    }
    const at = nowIso();
    const id = existing ? existing.id : newId('bcust');
    db.transaction(() => {
      if (existing) {
        db.prepare('UPDATE business_customers SET name = ?, notes = ?, archived_at = NULL, updated_at = ? WHERE id = ?').run(
          body.name,
          body.notes ?? existing.notes,
          at,
          id,
        );
      } else {
        db.prepare(
          `INSERT INTO business_customers (id, organization_id, name, phone, notes, created_at, updated_at)
           VALUES (?, ?, ?, ?, ?, ?, ?)`,
        ).run(id, m.organization_id, body.name, phone, body.notes ?? null, at, at);
      }
      if (body.address) {
        db.prepare(
          `INSERT INTO business_customer_addresses
             (id, customer_id, label, governorate, area, address, floor, has_elevator, instructions,
              lat, lng, is_default, created_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        ).run(
          newId('baddr'),
          id,
          body.address.label ?? null,
          body.address.governorate ?? null,
          body.address.area,
          body.address.address,
          body.address.floor ?? null,
          body.address.hasElevator === undefined ? null : body.address.hasElevator ? 1 : 0,
          body.address.instructions ?? null,
          body.address.lat ?? null,
          body.address.lng ?? null,
          body.address.isDefault === false ? 0 : 1,
          at,
        );
      }
      audit(db, {
        organizationId: m.organization_id,
        actorUserId: req.user!.id,
        actorRole: m.role,
        action: existing ? 'customer.restored' : 'customer.created',
        targetType: 'customer',
        targetId: id,
        detail: { name: body.name },
      });
    })();
    const row = db.prepare('SELECT * FROM business_customers WHERE id = ?').get(id) as Record<string, any>;
    return { customer: customerJson(db, row) };
  });

  app.patch('/business/organizations/:orgId/customers/:customerId', async (req) => {
    const m = member(req, 'customers.write');
    const { customerId } = req.params as { customerId: string };
    const row = db
      .prepare('SELECT * FROM business_customers WHERE id = ? AND organization_id = ?')
      .get(customerId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Customer not found');
    const body = parse(CustomerBody.partial(), req.body);
    const sets: string[] = [];
    const values: unknown[] = [];
    if (body.name !== undefined) {
      sets.push('name = ?');
      values.push(body.name);
    }
    if (body.phone !== undefined) {
      const phone = normalizePhone(body.phone);
      if (!phone) throw badRequest('phone: not an Egyptian mobile number');
      const clash = db
        .prepare('SELECT id FROM business_customers WHERE organization_id = ? AND phone = ? AND id != ?')
        .get(m.organization_id, phone, customerId) as { id: string } | undefined;
      if (clash) throw conflict('Another customer in this company already has that number.');
      sets.push('phone = ?');
      values.push(phone);
    }
    if (body.notes !== undefined) {
      sets.push('notes = ?');
      values.push(body.notes);
    }
    if (sets.length) {
      sets.push('updated_at = ?');
      values.push(nowIso(), customerId);
      db.prepare(`UPDATE business_customers SET ${sets.join(', ')} WHERE id = ?`).run(...(values as any[]));
    }
    if (body.address) {
      db.prepare(
        `INSERT INTO business_customer_addresses
           (id, customer_id, label, governorate, area, address, floor, has_elevator, instructions,
            lat, lng, is_default, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      ).run(
        newId('baddr'),
        customerId,
        body.address.label ?? null,
        body.address.governorate ?? null,
        body.address.area,
        body.address.address,
        body.address.floor ?? null,
        body.address.hasElevator === undefined ? null : body.address.hasElevator ? 1 : 0,
        body.address.instructions ?? null,
        body.address.lat ?? null,
        body.address.lng ?? null,
        body.address.isDefault ? 1 : 0,
        nowIso(),
      );
    }
    return {
      customer: customerJson(
        db,
        db.prepare('SELECT * FROM business_customers WHERE id = ?').get(customerId) as Record<string, any>,
      ),
    };
  });

  app.post('/business/organizations/:orgId/customers/:customerId/archive', async (req) => {
    const m = member(req, 'customers.write');
    const { customerId } = req.params as { customerId: string };
    const row = db
      .prepare('SELECT * FROM business_customers WHERE id = ? AND organization_id = ?')
      .get(customerId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Customer not found');
    db.prepare('UPDATE business_customers SET archived_at = ?, updated_at = ? WHERE id = ?').run(
      row.archived_at ?? nowIso(),
      nowIso(),
      customerId,
    );
    audit(db, {
      organizationId: m.organization_id,
      actorUserId: req.user!.id,
      actorRole: m.role,
      action: 'customer.archived',
      targetType: 'customer',
      targetId: customerId,
      detail: { name: row.name },
    });
    return {
      customer: customerJson(
        db,
        db.prepare('SELECT * FROM business_customers WHERE id = ?').get(customerId) as Record<string, any>,
      ),
    };
  });

  app.post('/business/organizations/:orgId/customers/:customerId/addresses', async (req) => {
    const m = member(req, 'customers.write');
    const { customerId } = req.params as { customerId: string };
    const row = db
      .prepare('SELECT * FROM business_customers WHERE id = ? AND organization_id = ?')
      .get(customerId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Customer not found');
    const body = parse(AddressBody, req.body);
    const id = newId('baddr');
    db.transaction(() => {
      if (body.isDefault) {
        db.prepare('UPDATE business_customer_addresses SET is_default = 0 WHERE customer_id = ?').run(customerId);
      }
      db.prepare(
        `INSERT INTO business_customer_addresses
           (id, customer_id, label, governorate, area, address, floor, has_elevator, instructions,
            lat, lng, is_default, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      ).run(
        id,
        customerId,
        body.label ?? null,
        body.governorate ?? null,
        body.area,
        body.address,
        body.floor ?? null,
        body.hasElevator === undefined ? null : body.hasElevator ? 1 : 0,
        body.instructions ?? null,
        body.lat ?? null,
        body.lng ?? null,
        body.isDefault ? 1 : 0,
        nowIso(),
      );
    })();
    return {
      customer: customerJson(
        db,
        db.prepare('SELECT * FROM business_customers WHERE id = ?').get(customerId) as Record<string, any>,
      ),
    };
  });

  /** A customer's shipments: only this company's, which is the isolation the spec asks for. */
  app.get('/business/organizations/:orgId/customers/:customerId/shipments', async (req) => {
    const m = member(req, 'shipments.view');
    const { customerId } = req.params as { customerId: string };
    const row = db
      .prepare('SELECT * FROM business_customers WHERE id = ? AND organization_id = ?')
      .get(customerId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Customer not found');
    const jobs = db
      .prepare(
        `SELECT id FROM jobs WHERE organization_id = ? AND receiver_phone = ? ORDER BY created_at DESC LIMIT 50`,
      )
      .all(m.organization_id, row.phone) as { id: string }[];
    const costs = can(m.role, 'shipments.costs');
    return { shipments: jobs.map((j) => businessShipmentJson(db, j.id, { canSeeCosts: costs })) };
  });
}

export function registerBusinessShipmentRoutes(
  app: FastifyInstance,
  db: DB,
  auth: ReturnType<typeof makeAuth>,
) {
  const member = (
    req: { params: unknown; user?: { id: string } },
    capability: Parameters<typeof can>[1] = 'org.view',
  ) => requireCapability(db, req.user!.id, (req.params as { orgId: string }).orgId, capability);

  // -------------------------------------------------------------------------
  // Saved templates (section 13)
  // -------------------------------------------------------------------------

  app.get('/business/organizations/:orgId/templates', async (req) => {
    const m = member(req, 'templates.view');
    const includeArchived = (req.query as Record<string, unknown>).includeArchived === 'true';
    const rows = db
      .prepare(
        `SELECT * FROM shipment_templates WHERE organization_id = ?
         ${includeArchived ? '' : 'AND archived_at IS NULL'} ORDER BY updated_at DESC`,
      )
      .all(m.organization_id) as Record<string, any>[];
    return { templates: rows.map(templateJson) };
  });

  app.post('/business/organizations/:orgId/templates', async (req) => {
    const m = member(req, 'templates.write');
    const body = parse(TemplateBody, req.body);
    const id = newId('tmpl');
    const at = nowIso();
    db.transaction(() => {
      db.prepare(
        `INSERT INTO shipment_templates
           (id, organization_id, name, items, loading_help, vehicle_code, handling_notes,
            preferred_location_id, created_by, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      ).run(
        id,
        m.organization_id,
        body.name,
        JSON.stringify(body.items),
        body.loadingHelp ? 1 : 0,
        body.vehicleCode ?? null,
        body.handlingNotes ?? null,
        body.preferredLocationId ?? null,
        req.user!.id,
        at,
        at,
      );
      body.items.forEach((item, index) => {
        db.prepare(
          `INSERT INTO shipment_template_items
             (id, template_id, position, category, label, quantity, length_cm, width_cm, height_cm, weight_kg)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        ).run(
          newId('titem'),
          id,
          index,
          item.category,
          item.label ?? null,
          item.quantity,
          item.lengthCm ?? null,
          item.widthCm ?? null,
          item.heightCm ?? null,
          item.weightKg ?? null,
        );
      });
      audit(db, {
        organizationId: m.organization_id,
        actorUserId: req.user!.id,
        actorRole: m.role,
        action: 'template.created',
        targetType: 'template',
        targetId: id,
        detail: { name: body.name, items: body.items.length },
      });
    })();
    return {
      template: templateJson(
        db.prepare('SELECT * FROM shipment_templates WHERE id = ?').get(id) as Record<string, any>,
      ),
    };
  });

  app.patch('/business/organizations/:orgId/templates/:templateId', async (req) => {
    const m = member(req, 'templates.write');
    const { templateId } = req.params as { templateId: string };
    const row = db
      .prepare('SELECT * FROM shipment_templates WHERE id = ? AND organization_id = ?')
      .get(templateId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Template not found');
    const body = parse(TemplateBody.partial(), req.body);
    const at = nowIso();
    db.transaction(() => {
      const sets: string[] = [];
      const values: unknown[] = [];
      if (body.name !== undefined) {
        sets.push('name = ?');
        values.push(body.name);
      }
      if (body.items !== undefined) {
        sets.push('items = ?');
        values.push(JSON.stringify(body.items));
      }
      if (body.loadingHelp !== undefined) {
        sets.push('loading_help = ?');
        values.push(body.loadingHelp ? 1 : 0);
      }
      if (body.vehicleCode !== undefined) {
        sets.push('vehicle_code = ?');
        values.push(body.vehicleCode);
      }
      if (body.handlingNotes !== undefined) {
        sets.push('handling_notes = ?');
        values.push(body.handlingNotes);
      }
      if (body.preferredLocationId !== undefined) {
        sets.push('preferred_location_id = ?');
        values.push(body.preferredLocationId);
      }
      if (sets.length) {
        sets.push('updated_at = ?');
        values.push(at, templateId);
        db.prepare(`UPDATE shipment_templates SET ${sets.join(', ')} WHERE id = ?`).run(...(values as any[]));
      }
      if (body.items !== undefined) {
        db.prepare('DELETE FROM shipment_template_items WHERE template_id = ?').run(templateId);
        body.items.forEach((item, index) => {
          db.prepare(
            `INSERT INTO shipment_template_items
               (id, template_id, position, category, label, quantity, length_cm, width_cm, height_cm, weight_kg)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
          ).run(
            newId('titem'),
            templateId,
            index,
            item.category,
            item.label ?? null,
            item.quantity,
            item.lengthCm ?? null,
            item.widthCm ?? null,
            item.heightCm ?? null,
            item.weightKg ?? null,
          );
        });
      }
      audit(db, {
        organizationId: m.organization_id,
        actorUserId: req.user!.id,
        actorRole: m.role,
        action: 'template.updated',
        targetType: 'template',
        targetId: templateId,
        detail: { name: body.name ?? row.name },
      });
    })();
    return {
      template: templateJson(
        db.prepare('SELECT * FROM shipment_templates WHERE id = ?').get(templateId) as Record<string, any>,
      ),
    };
  });

  app.post('/business/organizations/:orgId/templates/:templateId/duplicate', async (req) => {
    const m = member(req, 'templates.write');
    const { templateId } = req.params as { templateId: string };
    const row = db
      .prepare('SELECT * FROM shipment_templates WHERE id = ? AND organization_id = ?')
      .get(templateId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Template not found');
    const id = newId('tmpl');
    const at = nowIso();
    db.prepare(
      `INSERT INTO shipment_templates
         (id, organization_id, name, items, loading_help, vehicle_code, handling_notes,
          preferred_location_id, created_by, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    ).run(
      id,
      m.organization_id,
      `${row.name} (نسخة)`,
      row.items,
      row.loading_help,
      row.vehicle_code,
      row.handling_notes,
      row.preferred_location_id,
      req.user!.id,
      at,
      at,
    );
    const items = db.prepare('SELECT * FROM shipment_template_items WHERE template_id = ?').all(templateId) as Record<string, any>[];
    for (const item of items) {
      db.prepare(
        `INSERT INTO shipment_template_items
           (id, template_id, position, category, label, quantity, length_cm, width_cm, height_cm, weight_kg)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      ).run(
        newId('titem'),
        id,
        item.position,
        item.category,
        item.label,
        item.quantity,
        item.length_cm,
        item.width_cm,
        item.height_cm,
        item.weight_kg,
      );
    }
    return {
      template: templateJson(
        db.prepare('SELECT * FROM shipment_templates WHERE id = ?').get(id) as Record<string, any>,
      ),
    };
  });

  app.post('/business/organizations/:orgId/templates/:templateId/archive', async (req) => {
    const m = member(req, 'templates.write');
    const { templateId } = req.params as { templateId: string };
    const row = db
      .prepare('SELECT * FROM shipment_templates WHERE id = ? AND organization_id = ?')
      .get(templateId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Template not found');
    db.prepare('UPDATE shipment_templates SET archived_at = ?, updated_at = ? WHERE id = ?').run(
      row.archived_at ?? nowIso(),
      nowIso(),
      templateId,
    );
    audit(db, {
      organizationId: m.organization_id,
      actorUserId: req.user!.id,
      actorRole: m.role,
      action: 'template.archived',
      targetType: 'template',
      targetId: templateId,
      detail: { name: row.name },
    });
    return {
      template: templateJson(
        db.prepare('SELECT * FROM shipment_templates WHERE id = ?').get(templateId) as Record<string, any>,
      ),
    };
  });

  /** Save a shipment that already ran as a template, so the next one is two taps. */
  app.post('/business/organizations/:orgId/templates/from-shipment/:jobId', async (req) => {
    const m = member(req, 'templates.write');
    const { jobId } = req.params as { jobId: string };
    const job = db
      .prepare('SELECT * FROM jobs WHERE id = ? AND organization_id = ?')
      .get(jobId, m.organization_id) as Record<string, any> | undefined;
    if (!job) throw notFound('Shipment not found');
    const body = parse(z.object({ name: z.string().min(1).max(80) }), req.body);
    const items = JSON.parse(job.items) as Record<string, any>[];
    const id = newId('tmpl');
    const at = nowIso();
    db.transaction(() => {
      db.prepare(
        `INSERT INTO shipment_templates
           (id, organization_id, name, items, loading_help, vehicle_code, handling_notes,
            preferred_location_id, created_by, created_at, updated_at)
         VALUES (?, ?, ?, ?, 0, ?, NULL, ?, ?, ?, ?)`,
      ).run(
        id,
        m.organization_id,
        body.name,
        JSON.stringify(items),
        job.vehicle_code,
        job.pickup_location_id,
        req.user!.id,
        at,
        at,
      );
      items.forEach((item, index) => {
        db.prepare(
          `INSERT INTO shipment_template_items
             (id, template_id, position, category, label, quantity, length_cm, width_cm, height_cm, weight_kg)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        ).run(
          newId('titem'),
          id,
          index,
          String(item.category ?? 'other'),
          item.label ?? null,
          Number(item.quantity ?? 1),
          item.lengthCm ?? null,
          item.widthCm ?? null,
          item.heightCm ?? null,
          item.weightKg ?? null,
        );
      });
    })();
    return {
      template: templateJson(
        db.prepare('SELECT * FROM shipment_templates WHERE id = ?').get(id) as Record<string, any>,
      ),
    };
  });

  // -------------------------------------------------------------------------
  // Business shipment history and booking (sections 9, 10, 15)
  // -------------------------------------------------------------------------

  app.get('/business/organizations/:orgId/shipments', async (req) => {
    const m = member(req, 'shipments.view');
    const q = req.query as Record<string, unknown>;
    const limit = Math.min(100, Math.max(1, Number(q.limit ?? 20) || 20));
    const clauses = ['j.organization_id = ?'];
    const params: unknown[] = [m.organization_id];
    const status = typeof q.status === 'string' ? q.status : '';
    if (status === 'active') {
      clauses.push(`j.status IN (${ACTIVE_STATES.map(() => '?').join(',')})`);
      params.push(...ACTIVE_STATES);
    } else if (status === 'done') {
      clauses.push(`j.status IN (${DONE_STATES.map(() => '?').join(',')})`);
      params.push(...DONE_STATES);
    } else if (status && status !== 'all') {
      clauses.push('j.status = ?');
      params.push(status);
    }
    if (typeof q.from === 'string' && q.from) {
      clauses.push('j.created_at >= ?');
      params.push(q.from);
    }
    if (typeof q.to === 'string' && q.to) {
      clauses.push('j.created_at <= ?');
      params.push(q.to);
    }
    if (typeof q.branchId === 'string' && q.branchId) {
      clauses.push('j.pickup_location_id = ?');
      params.push(q.branchId);
    }
    if (typeof q.createdBy === 'string' && q.createdBy) {
      clauses.push('j.created_by_user_id = ?');
      params.push(q.createdBy);
    }
    if (typeof q.q === 'string' && q.q.trim()) {
      const like = `%${q.q.trim()}%`;
      clauses.push('(j.order_ref LIKE ? OR j.receiver_name LIKE ? OR j.receiver_phone LIKE ? OR j.pickup_address LIKE ? OR j.dropoff_address LIKE ?)');
      params.push(like, like, like, like, like);
    }
    if (typeof q.cursor === 'string' && q.cursor) {
      const raw = Buffer.from(q.cursor, 'base64url').toString('utf8');
      const [createdAt, id] = raw.split('|');
      if (createdAt && id) {
        clauses.push('(j.created_at < ? OR (j.created_at = ? AND j.id < ?))');
        params.push(createdAt, createdAt, id);
      }
    }
    const rows = db
      .prepare(
        `SELECT j.id, j.created_at FROM jobs j WHERE ${clauses.join(' AND ')}
         ORDER BY j.created_at DESC, j.id DESC LIMIT ?`,
      )
      .all(...(params as any[]), limit + 1) as { id: string; created_at: string }[];
    const page = rows.slice(0, limit);
    const costs = can(m.role, 'shipments.costs');
    const last = page[page.length - 1];
    return {
      shipments: page.map((r) => businessShipmentJson(db, r.id, { canSeeCosts: costs })),
      nextCursor:
        rows.length > limit && last
          ? Buffer.from(`${last.created_at}|${last.id}`, 'utf8').toString('base64url')
          : null,
    };
  });

  app.get('/business/organizations/:orgId/shipments/:jobId', async (req) => {
    const m = member(req, 'shipments.view');
    const { jobId } = req.params as { jobId: string };
    const row = db
      .prepare('SELECT id FROM jobs WHERE id = ? AND organization_id = ?')
      .get(jobId, m.organization_id) as { id: string } | undefined;
    if (!row) throw notFound('Shipment not found');
    return { shipment: businessShipmentJson(db, jobId, { canSeeCosts: can(m.role, 'shipments.costs') }) };
  });

  /**
   * Book a shipment for the company.
   *
   * The quote comes from the same estimator the personal app uses (section 9: reuse
   * the real pricing rules, do not build a second engine). The job is written by the
   * same booking function. What is new is the company facts on the row: which branch
   * it left, the company's own order number, who pays the transportation, what the
   * driver may read, and what stays inside the company.
   */
  app.post('/business/organizations/:orgId/shipments', async (req) => {
    const m = member(req, 'shipments.create');
    const body = parse(BookBody, req.body);
    const quote = loadQuote(db, body.quoteId);
    if (quote.shipper_id !== req.user!.id) {
      throw forbidden('This quote was priced for another account. Start the booking again.');
    }
    // Section 10: a load no vehicle class can carry is refused, not quoted. The
    // personal product still prices it at the largest class with a note; a company
    // booking a pallet run must not be handed a price for a vehicle that cannot
    // take it, because the next step is a driver at the door with the wrong van.
    const load = db
      .prepare('SELECT estimator_overflow, volume_m3, weight_kg FROM quotes WHERE id = ?')
      .get(quote.id) as
      | { estimator_overflow: number; volume_m3: number; weight_kg: number }
      | undefined;
    if (load && load.estimator_overflow) {
      throw conflict(
        'الحمولة أكبر من العربيات المتاحة حاليًا.',
        'cargo_over_capacity',
        { volumeM3: load.volume_m3, weightKg: load.weight_kg },
      );
    }
    const location = db
      .prepare('SELECT * FROM organization_locations WHERE id = ? AND organization_id = ?')
      .get(body.locationId, m.organization_id) as Record<string, any> | undefined;
    if (!location) throw notFound('Branch not found');
    if (location.archived_at) throw conflict('That branch is archived. Pick an active one.');
    const receiverPhone = normalizePhone(body.receiverPhone) ?? body.receiverPhone;
    if (body.customerId) {
      const customer = db
        .prepare('SELECT id FROM business_customers WHERE id = ? AND organization_id = ?')
        .get(body.customerId, m.organization_id) as { id: string } | undefined;
      if (!customer) throw notFound('Customer not found');
    }

    const job = bookFromQuote(db, {
      quote,
      actor: req.user!,
      receiverName: body.receiverName,
      receiverPhone,
      notes: body.driverInstructions ?? null,
      paymentMethod: body.paymentMethod,
      organization: {
        id: m.organization_id,
        locationId: location.id,
        orderRef: body.orderRef ?? null,
        paymentResponsibility: body.paymentResponsibility,
        driverInstructions: body.driverInstructions ?? null,
        internalNotes: body.internalNotes ?? null,
        createdByUserId: req.user!.id,
      },
    });

    db.transaction(() => {
      // The branch address is copied onto the job as its pickup address: a shipment
      // keeps the address it left from even after the branch is edited (section 11).
      if (location.address && location.address !== '—') {
        const address = [location.address, location.area, location.governorate]
          .filter((part) => part && part !== '—')
          .join(', ');
        db.prepare('UPDATE jobs SET pickup_address = ? WHERE id = ?').run(address, job.id);
      }
      if (body.customerId || body.saveCustomer) {
        let customerId = body.customerId ?? null;
        if (!customerId) {
          const existing = db
            .prepare('SELECT id FROM business_customers WHERE organization_id = ? AND phone = ?')
            .get(m.organization_id, receiverPhone) as { id: string } | undefined;
          if (existing) {
            customerId = existing.id;
          } else {
            customerId = newId('bcust');
            const at = nowIso();
            db.prepare(
              `INSERT INTO business_customers (id, organization_id, name, phone, created_at, updated_at)
               VALUES (?, ?, ?, ?, ?, ?)`,
            ).run(customerId, m.organization_id, body.receiverName, receiverPhone, at, at);
          }
        }
        db.prepare(
          `INSERT INTO business_customer_addresses
             (id, customer_id, label, area, address, instructions, is_default, created_at)
           VALUES (?, ?, NULL, ?, ?, NULL, 0, ?)`,
        ).run(
          newId('baddr'),
          customerId,
          String((quote as Record<string, any>).dropoff_zone_id ?? ''),
          quote.dropoff_address,
          nowIso(),
        );
      }
      if (body.saveAsTemplate) {
        const id = newId('tmpl');
        const at = nowIso();
        const items = JSON.parse(quote.items) as Record<string, any>[];
        db.prepare(
          `INSERT INTO shipment_templates
             (id, organization_id, name, items, loading_help, vehicle_code, handling_notes,
              preferred_location_id, created_by, created_at, updated_at)
           VALUES (?, ?, ?, ?, 0, ?, NULL, ?, ?, ?, ?)`,
        ).run(
          id,
          m.organization_id,
          body.saveAsTemplate.name,
          JSON.stringify(items),
          quote.vehicle_code,
          location.id,
          req.user!.id,
          at,
          at,
        );
      }
      audit(db, {
        organizationId: m.organization_id,
        actorUserId: req.user!.id,
        actorRole: m.role,
        action: 'shipment.created',
        targetType: 'job',
        targetId: job.id,
        detail: { orderRef: body.orderRef ?? null, branch: location.name, total: quote.total },
      });
    })();

    return {
      shipment: businessShipmentJson(db, job.id, {
        canSeeCosts: can(m.role, 'shipments.costs'),
        canSeeQuote: can(m.role, 'shipments.quote'),
      }),
    };
  });

  /**
   * The delivery code, for a company employee acting as the operational fallback.
   *
   * The recipient at the door is the primary holder of this code. An employee may
   * read it only at the delivery stage, only if their role qualifies, and only for
   * the shipment they are responsible for when they are a dispatcher. Every read is
   * recorded, and the record never contains the code.
   */
  app.get('/business/organizations/:orgId/shipments/:jobId/delivery-code', async (req) => {
    const m = member(req, 'shipments.view');
    const { jobId } = req.params as { orgId: string; jobId: string };
    const row = db
      .prepare('SELECT id FROM jobs WHERE id = ? AND organization_id = ?')
      .get(jobId, m.organization_id) as { id: string } | undefined;
    if (!row) throw notFound('Shipment not found');
    const responsibility = shipmentResponsibility(db, jobId);
    const actor = { userId: req.user!.id, role: m.role, organizationId: m.organization_id };
    const verdict = mayReadDeliveryCode(m.role, responsibility, req.user!.id);
    if (!verdict.allowed) {
      recordCodeAccess(db, { organizationId: m.organization_id, jobId, actor, outcome: `denied:${verdict.reason}` });
      throw forbiddenForRole(verdict.reason!);
    }
    const job = db.prepare('SELECT pod_otp, pod_otp_verified_at FROM jobs WHERE id = ?').get(jobId) as {
      pod_otp: string;
      pod_otp_verified_at: string | null;
    };
    // The code is consumed by the verification it exists for. Once the recipient has
    // verified, the digits stop leaving the server: what is left to report is that
    // the delivery was verified, and when. Sending them again would let anyone who
    // can read this endpoint replay a code the delivery has already used.
    if (job.pod_otp_verified_at) {
      recordCodeAccess(db, { organizationId: m.organization_id, jobId, actor, outcome: 'verified' });
      return {
        code: null,
        recipientVerifiedAt: job.pod_otp_verified_at,
        state: 'verified',
      };
    }
    recordCodeAccess(db, { organizationId: m.organization_id, jobId, actor, outcome: 'allowed' });
    return {
      code: job.pod_otp,
      // Said out loud in the payload: the recipient's own verification is what closes
      // the delivery, and this code is the fallback that makes it possible.
      recipientVerifiedAt: null,
      state: 'available',
    };
  });

  /**
   * Move responsibility for a shipment to another active employee. Owner and
   * manager only, and the previous holder stays in the history.
   */
  app.post('/business/organizations/:orgId/shipments/:jobId/assignee', async (req) => {
    const m = member(req, 'shipments.reassign');
    const { jobId } = req.params as { orgId: string; jobId: string };
    const body = parse(AssigneeBody, req.body);
    const row = db
      .prepare('SELECT id FROM jobs WHERE id = ? AND organization_id = ?')
      .get(jobId, m.organization_id) as { id: string } | undefined;
    if (!row) throw notFound('Shipment not found');
    assertActiveEmployee(db, m.organization_id, body.employeeId);
    reassignShipment(db, {
      organizationId: m.organization_id,
      jobId,
      employeeId: body.employeeId,
      actor: { userId: req.user!.id, role: m.role, organizationId: m.organization_id },
    });
    return {
      shipment: businessShipmentJson(db, jobId, {
        canSeeCosts: can(m.role, 'shipments.costs'),
      }),
    };
  });

  /**
   * The company confirming that the goods arrived, on its own behalf.
   *
   * This is not the recipient verifying the code and it does not pretend to be: the
   * delivery evidence and the recipient's verification must already be in place, the
   * move must be delivered, and a cash job must have its collection recorded. A
   * second confirmation changes nothing and creates no second event.
   */
  app.post('/business/organizations/:orgId/shipments/:jobId/confirm-receipt', async (req) => {
    const m = member(req, 'shipments.view');
    const { jobId } = req.params as { orgId: string; jobId: string };
    const row = db
      .prepare('SELECT * FROM jobs WHERE id = ? AND organization_id = ?')
      .get(jobId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Shipment not found');
    const responsibility = shipmentResponsibility(db, jobId);
    const verdict = mayConfirmReceipt(m.role, responsibility, req.user!.id);
    if (!verdict.allowed) throw forbiddenForRole(verdict.reason!);

    if (!['delivered', 'completed'].includes(row.status)) {
      throw conflict('There is no delivery to confirm yet.', 'receipt_not_confirmable');
    }
    // The three things a confirmation must never stand in for.
    const proof = db.prepare('SELECT id FROM proofs WHERE job_id = ?').get(jobId);
    if (!proof) {
      throw conflict('The driver has not recorded the delivery yet.', 'receipt_needs_evidence');
    }
    if (!row.pod_otp_verified_at) {
      throw conflict(
        'The recipient has not verified the delivery code yet.',
        'receipt_needs_verification',
      );
    }
    if (row.payment_method === 'cod') {
      const collected = db
        .prepare(
          "SELECT status FROM cash_collections WHERE job_id = ? AND status IN ('collected','partial')",
        )
        .get(jobId);
      if (!collected) {
        throw conflict(
          'The cash collection has not been recorded yet.',
          'receipt_needs_payment',
        );
      }
    }
    if (row.dispute_flagged && !row.resolved_at) {
      throw conflict(
        'This shipment has a complaint under review. The decision closes it, not a confirmation.',
        'already_disputed',
      );
    }

    const at = nowIso();
    const already = db
      .prepare("SELECT at FROM job_events WHERE job_id = ? AND type = 'org_receipt_confirmed' LIMIT 1")
      .get(jobId) as { at: string } | undefined;
    const updated = db.transaction(() => {
      if (!already) {
        db.prepare(
          'UPDATE jobs SET confirmation_actor_user_id = ?, confirmation_at = ?, updated_at = ? WHERE id = ?',
        ).run(req.user!.id, at, at, jobId);
        db.prepare(
          `INSERT INTO job_events (id, job_id, type, actor_id, actor_role, payload, at)
           VALUES (?, ?, 'org_receipt_confirmed', ?, ?, ?, ?)`,
        ).run(
          newId('jevt'),
          jobId,
          req.user!.id,
          m.role,
          JSON.stringify({ onBehalfOf: 'organization' }),
          at,
        );
        audit(db, {
          organizationId: m.organization_id,
          actorUserId: req.user!.id,
          actorRole: m.role,
          action: 'shipment.receipt_confirmed',
          targetType: 'job',
          targetId: jobId,
          detail: { onBehalfOf: 'organization' },
        });
      }
      if (row.status === 'delivered') {
        applyTransition(db, loadJob(db, jobId)!, 'completed', 'shipper', {
          actorId: req.user!.id,
          type: 'receipt_confirmed',
          payload: { by: 'organization', organizationRole: m.role },
          at,
        });
      }
      return db.prepare('SELECT id FROM jobs WHERE id = ?').get(jobId) as { id: string };
    })();
    return {
      shipment: businessShipmentJson(db, updated.id, {
        canSeeCosts: can(m.role, 'shipments.costs'),
      }),
    };
  });

  app.post('/business/organizations/:orgId/shipments/:jobId/appeal', async (req) => {
    const m = member(req, 'complaints.create');
    const { jobId } = req.params as { jobId: string };
    const { reason } = parse(z.object({ reason: z.string().trim().min(10).max(1000) }), req.body);
    const job = db.prepare('SELECT * FROM jobs WHERE id=? AND organization_id=?').get(jobId, m.organization_id);
    if (!job) throw notFound('Shipment not found');
    const appeal = raiseAppeal(db, { job: job as any, userId: req.user!.id, reason });
    return { id: appeal.id, status: appeal.status };
  });

  app.get('/business/organizations/:orgId/shipments/:jobId/cancel-preview', async (req) => {
    const m = member(req, 'shipments.cancel');
    const { jobId } = req.params as { jobId: string };
    const row = db
      .prepare('SELECT * FROM jobs WHERE id = ? AND organization_id = ?')
      .get(jobId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Shipment not found');
    if (['completed', 'cancelled', 'expired', 'disputed'].includes(row.status)) {
      throw conflict(`This shipment is already ${row.status}.`);
    }
    return cancellationPreview(db, row as any);
  });

  app.post('/business/organizations/:orgId/shipments/:jobId/cancel', async (req) => {
    const m = member(req, 'shipments.cancel');
    const { jobId } = req.params as { jobId: string };
    const body = parse(ReasonBody, req.body);
    const row = db
      .prepare('SELECT * FROM jobs WHERE id = ? AND organization_id = ?')
      .get(jobId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Shipment not found');
    if (['completed', 'cancelled', 'expired', 'disputed'].includes(row.status)) {
      throw conflict(`This shipment is already ${row.status}.`);
    }
    // The company cancels as the customer: the terms are the same three tiers the
    // personal product charges, computed by the same function.
    const updated = cancelJob(db, row as any, {
      revision: body.revision,
      actorId: req.user!.id,
      actorRole: 'shipper',
      reason: body.reason,
    });
    audit(db, {
      organizationId: m.organization_id,
      actorUserId: req.user!.id,
      actorRole: m.role,
      action: 'shipment.cancelled',
      targetType: 'job',
      targetId: jobId,
      detail: { reason: body.reason },
    });
    return {
      shipment: businessShipmentJson(db, updated.id, { canSeeCosts: can(m.role, 'shipments.costs') }),
    };
  });
}

export function registerBusinessOverviewRoutes(
  app: FastifyInstance,
  db: DB,
  auth: ReturnType<typeof makeAuth>,
) {
  const member = (
    req: { params: unknown; user?: { id: string } },
    capability: Parameters<typeof can>[1] = 'org.view',
  ) => requireCapability(db, req.user!.id, (req.params as { orgId: string }).orgId, capability);

  // -------------------------------------------------------------------------
  // Dashboard (section 7)
  // -------------------------------------------------------------------------

  /**
   * The business home. Every number is counted from the company's own rows at the
   * moment of the request: nothing here is stored, seeded or hardcoded, which is
   * what makes the demo data honest - the dashboard recomputes from the same
   * shipments the list shows.
   */
  app.get('/business/organizations/:orgId/dashboard', async (req) => {
    const m = member(req, 'org.view');
    const q = req.query as Record<string, unknown>;
    const branchId = typeof q.branchId === 'string' && q.branchId ? q.branchId : null;
    const day = cairoDayRange();
    const scope = branchId ? ' AND j.pickup_location_id = ?' : '';
    const scopeParams = branchId ? [branchId] : [];
    const orgId = m.organization_id;

    // Bookings and deliveries belong to different days on scheduled moves.
    const todayRow = db
      .prepare(
        `SELECT
           count(CASE WHEN j.created_at BETWEEN ? AND ? THEN 1 END) AS created,
           count(CASE WHEN j.status IN ('delivered','completed') AND j.delivered_at BETWEEN ? AND ? THEN 1 END) AS delivered,
           sum(CASE WHEN j.status IN ('delivered','completed') AND j.delivered_at BETWEEN ? AND ? THEN j.price_total ELSE 0 END) AS spent
         FROM jobs j WHERE j.organization_id = ?${scope}`,
      )
      .get(day.from, day.to, day.from, day.to, day.from, day.to, orgId, ...scopeParams) as {
      created: number;
      delivered: number | null;
      spent: number | null;
    };

    const activeRow = db
      .prepare(
        `SELECT count(*) AS n, sum(j.price_total) AS estimated
         FROM jobs j WHERE j.organization_id = ? AND j.status IN (${ACTIVE_STATES.map(() => '?').join(',')})${scope}`,
      )
      .get(orgId, ...ACTIVE_STATES, ...scopeParams) as { n: number; estimated: number | null };

    const totalRow = db
      .prepare('SELECT count(*) AS n FROM jobs j WHERE j.organization_id = ?')
      .get(orgId) as { n: number };

    const active = db
      .prepare(
        `SELECT j.id FROM jobs j WHERE j.organization_id = ?
           AND j.status IN (${ACTIVE_STATES.map(() => '?').join(',')})${scope}
         ORDER BY j.scheduled_at ASC LIMIT 5`,
      )
      .all(orgId, ...ACTIVE_STATES, ...scopeParams) as { id: string }[];

    const now = nowIso();
    const soon = isoFromNow(hours(24));
    const delayed = db
      .prepare(
        `SELECT j.id, j.scheduled_at, j.status FROM jobs j
         WHERE j.organization_id = ? AND j.scheduled_at < ? AND j.status IN (${ACTIVE_STATES.map(() => '?').join(',')})${scope}
         ORDER BY j.scheduled_at ASC LIMIT 10`,
      )
      .all(orgId, now, ...ACTIVE_STATES, ...scopeParams) as { id: string; scheduled_at: string; status: string }[];
    const upcoming = db
      .prepare(
        `SELECT j.id, j.scheduled_at FROM jobs j
         WHERE j.organization_id = ? AND j.scheduled_at >= ? AND j.scheduled_at <= ?
           AND j.status IN ('requested','assigned')${scope}
         ORDER BY j.scheduled_at ASC LIMIT 10`,
      )
      .all(orgId, now, soon, ...scopeParams) as { id: string; scheduled_at: string }[];
    const disputed = db
      .prepare(
        `SELECT j.id FROM jobs j WHERE j.organization_id = ? AND j.dispute_flagged = 1
           AND j.resolved_at IS NULL${scope} LIMIT 10`,
      )
      .all(orgId, ...scopeParams) as { id: string }[];
    const waiting = db
      .prepare(
        `SELECT j.id, r.body FROM complaint_info_requests r JOIN jobs j ON j.id = r.job_id
         WHERE j.organization_id = ? AND r.status = 'open'${scope} LIMIT 10`,
      )
      .all(orgId, ...scopeParams) as { id: string; body: string }[];

    const reassignmentRows = db
      .prepare(
        `SELECT id FROM jobs
          WHERE organization_id = ? AND reassignment_required = 1
            AND status NOT IN ('completed','cancelled','expired')
          ORDER BY created_at DESC LIMIT 20`,
      )
      .all(m.organization_id) as { id: string }[];

    const costs = can(m.role, 'shipments.costs');
    const attention = [
      ...delayed.map((d) => ({
        kind: 'delayed' as const,
        shipmentId: d.id,
        reference: ensureReference(db, 'job', d.id),
        detail: d.status,
      })),
      ...upcoming.map((u) => ({
        kind: 'scheduled' as const,
        shipmentId: u.id,
        reference: ensureReference(db, 'job', u.id),
        detail: u.scheduled_at,
      })),
      ...disputed.map((d) => ({
        kind: 'complaint' as const,
        shipmentId: d.id,
        reference: ensureReference(db, 'job', d.id),
        detail: null,
      })),
      ...reassignmentRows.map((r) => ({
        kind: 'reassignment' as const,
        shipmentId: r.id,
        reference: ensureReference(db, 'job', r.id),
        detail: null,
      })),
      ...waiting.map((w) => ({
        kind: 'info_request' as const,
        shipmentId: w.id,
        reference: ensureReference(db, 'job', w.id),
        detail: w.body,
      })),
    ];

    return {
      branchId,
      today: {
        // The day these counts belong to, as the server computed it in Cairo. The
        // home prints it, so the period is stated rather than implied by the
        // phone's clock, which may be in another city.
        day: day.from,
        shipments: todayRow.created,
        inProgress: activeRow.n,
        delivered: todayRow.delivered ?? 0,
        // Completed transportation cost, today, at prices actually charged. The
        // estimated figure for live moves is a separate number and never mixed in.
        // A role without shipments.costs gets neither key: the dashboard is the
        // screen a dispatcher opens first, and a null there still says "there is a
        // number here you are not allowed to see".
        ...(costs
          ? { spent: todayRow.spent ?? 0, estimatedActiveCost: activeRow.estimated ?? 0 }
          : {}),
      },
      isEmpty: totalRow.n === 0,
      activeShipments: active.map((a) =>
        businessShipmentJson(db, a.id, { canSeeCosts: costs }),
      ),
      // Section 6 of the responsibility decision: a shipment whose responsible
      // employee lost access says so, in its own words, with the action that fixes it.
      reassignment: {
        count: reassignmentRows.length,
        shipments: reassignmentRows.map((r) => ({
          shipmentId: r.id,
          reference: ensureReference(db, 'job', r.id),
        })),
      },
      attention,
    };
  });

  // -------------------------------------------------------------------------
  // Reports (section 16)
  // -------------------------------------------------------------------------

  app.get('/business/organizations/:orgId/reports', async (req) => {
    const m = member(req, 'reports.view');
    const q = req.query as Record<string, unknown>;
    const costs = can(m.role, 'reports.financial');
    const range = reportRange(q);
    const branchId = typeof q.branchId === 'string' && q.branchId ? q.branchId : null;
    const status = typeof q.status === 'string' && q.status && q.status !== 'all' ? q.status : null;

    const clauses = ['j.organization_id = ?', 'j.created_at >= ?', 'j.created_at <= ?'];
    const params: unknown[] = [m.organization_id, range.from, range.to];
    if (branchId) {
      clauses.push('j.pickup_location_id = ?');
      params.push(branchId);
    }
    if (status) {
      clauses.push('j.status = ?');
      params.push(status);
    }
    const where = clauses.join(' AND ');

    const totals = db
      .prepare(
        `SELECT
           count(*) AS total,
           sum(CASE WHEN j.status IN (${DONE_STATES.map(() => '?').join(',')}) THEN 1 ELSE 0 END) AS completed,
           sum(CASE WHEN j.status IN (${ACTIVE_STATES.map(() => '?').join(',')}) THEN 1 ELSE 0 END) AS active,
           sum(CASE WHEN j.status = 'cancelled' THEN 1 ELSE 0 END) AS cancelled,
           sum(CASE WHEN j.status IN (${DONE_STATES.map(() => '?').join(',')}) THEN j.price_total ELSE 0 END) AS completedCost
         FROM jobs j WHERE ${where}`,
      )
      .get(...DONE_STATES, ...ACTIVE_STATES, ...DONE_STATES, ...params) as {
      total: number;
      completed: number | null;
      active: number | null;
      cancelled: number | null;
      completedCost: number | null;
    };

    const byBranch = db
      .prepare(
        `SELECT j.pickup_location_id AS branchId, l.name AS branchName,
                count(*) AS count,
                sum(CASE WHEN j.status IN (${DONE_STATES.map(() => '?').join(',')}) THEN j.price_total ELSE 0 END) AS cost
         FROM jobs j LEFT JOIN organization_locations l ON l.id = j.pickup_location_id
         WHERE ${where} GROUP BY j.pickup_location_id ORDER BY count DESC`,
      )
      .all(...DONE_STATES, ...params) as { branchId: string | null; branchName: string | null; count: number; cost: number }[];

    // A daily series, keyed by the Cairo day the shipment was booked. SQLite's
    // date() is UTC, so the offset is applied here rather than trusting a
    // midnight that would put a 00:30 booking on the day before.
    const series = db
      .prepare(
        `SELECT date(j.created_at, '+2 hours') AS day,
                count(*) AS count,
                sum(CASE WHEN j.status IN (${DONE_STATES.map(() => '?').join(',')}) THEN 1 ELSE 0 END) AS completed,
                sum(CASE WHEN j.status IN (${DONE_STATES.map(() => '?').join(',')}) THEN j.price_total ELSE 0 END) AS cost
         FROM jobs j WHERE ${where} GROUP BY day ORDER BY day ASC`,
      )
      .all(...DONE_STATES, ...DONE_STATES, ...params) as {
      day: string;
      count: number;
      completed: number | null;
      cost: number | null;
    }[];

    const completed = totals.completed ?? 0;
    const cancelled = totals.cancelled ?? 0;
    const active = totals.active ?? 0;
    const settled = completed + cancelled;
    // Every shipment in the range is in exactly one bucket. The screen used to show
    // "total" beside three buckets that did not add up to it, which reads as a bug
    // even when the arithmetic is right: the missing ones are the states the three
    // named buckets do not cover. So the leftover is counted, named, and broken out.
    const byStatus = db
      .prepare(`SELECT j.status AS status, count(*) AS n FROM jobs j WHERE ${where} GROUP BY j.status`)
      .all(...params) as { status: string; n: number }[];
    const statusCounts: Record<string, number> = {};
    for (const r of byStatus) statusCounts[r.status] = r.n;
    const otherStates = Object.fromEntries(
      Object.entries(statusCounts).filter(
        ([st]) => !DONE_STATES.includes(st) && !ACTIVE_STATES.includes(st) && st !== 'cancelled',
      ),
    );
    const other = Object.values(otherStates).reduce((a, b) => a + b, 0);
    return {
      range,
      branchId,
      status,
      canSeeFinancials: costs,
      totals: {
        shipments: totals.total,
        completed,
        active,
        cancelled,
        other,
        byStatus: statusCounts,
        // The cost of transportation the company actually paid: completed moves only.
        // Absent for a role without reports.financial, so the number never leaves the
        // server for someone the matrix does not cover.
        ...(costs
          ? {
              completedCost: totals.completedCost ?? 0,
              averageCompletedCost:
                completed > 0 ? Math.round((totals.completedCost ?? 0) / completed) : null,
            }
          : {}),
        // The denominator is stated, because a rate without one is a number nobody
        // can argue with: completed out of every move that reached an end state.
        completionRate: settled > 0 ? Number(((completed / settled) * 100).toFixed(1)) : null,
        completionDenominator: settled,
        // completed + active + cancelled + other === shipments, always.
        accounted: completed + active + cancelled + other,
      },
      byBranch: byBranch.map((b) => ({
        branchId: b.branchId,
        branchName: b.branchName ?? '—',
        count: b.count,
        ...(costs ? { cost: b.cost } : {}),
      })),
      series: series.map((s) => ({
        day: s.day,
        count: s.count,
        completed: s.completed ?? 0,
        ...(costs ? { cost: s.cost } : {}),
      })),
      // Deliberately absent: any delay metric. The product has no promised delivery
      // timestamp to measure against, and a made-up one would be worse than none.
      delayMetrics: null,
    };
  });

  app.get('/business/organizations/:orgId/reports.csv', async (req, reply) => {
    const m = member(req, 'reports.export');
    if (!can(m.role, 'reports.financial')) {
      throw forbidden('This role cannot export financial information.');
    }
    const q = req.query as Record<string, unknown>;
    const range = reportRange(q);
    const rows = db
      .prepare(
        `SELECT j.id, j.order_ref, j.status, j.created_at, j.receiver_name, j.receiver_phone,
                j.pickup_address, j.dropoff_address, j.price_total, j.vehicle_code,
                l.name AS branch
         FROM jobs j LEFT JOIN organization_locations l ON l.id = j.pickup_location_id
         WHERE j.organization_id = ? AND j.created_at >= ? AND j.created_at <= ?
         ORDER BY j.created_at ASC`,
      )
      .all(m.organization_id, range.from, range.to) as Record<string, any>[];
    const header = [
      'reference',
      'order_ref',
      'status',
      'booked_at',
      'recipient',
      'phone',
      'branch',
      'pickup',
      'dropoff',
      'vehicle',
      'cost_egp',
    ];
    const lines = [header.join(',')];
    for (const r of rows) {
      lines.push(
        [
          ensureReference(db, 'job', r.id),
          r.order_ref ?? '',
          r.status,
          r.created_at,
          r.receiver_name,
          r.receiver_phone,
          r.branch ?? '',
          r.pickup_address,
          r.dropoff_address,
          r.vehicle_code,
          String(r.price_total),
        ]
          .map(csvCell)
          .join(','),
      );
    }
    reply.type('text/csv; charset=utf-8');
    reply.header('content-disposition', `attachment; filename="movzi-${range.from.slice(0, 10)}.csv"`);
    // A BOM so Excel reads the Arabic in the addresses instead of mojibake.
    return '\ufeff' + lines.join('\r\n');
  });

  // -------------------------------------------------------------------------
  // Team and invitations (section 14)
  // -------------------------------------------------------------------------

  app.get('/business/organizations/:orgId/team', async (req) => {
    const m = member(req, 'org.view');
    const members = membersOf(db, m.organization_id).map((row) => ({
      id: row.id,
      userId: row.user_id,
      name: row.name,
      phone: row.phone,
      role: row.role,
      status: row.status,
      joinedAt: row.joined_at,
      isYou: row.user_id === req.user!.id,
    }));
    const invitations = db
      .prepare(
        `SELECT i.*, u.name AS inviter FROM organization_invitations i
         LEFT JOIN users u ON u.id = i.invited_by
         WHERE i.organization_id = ? AND i.status = 'pending' AND i.expires_at > strftime('%Y-%m-%dT%H:%M:%fZ','now') ORDER BY i.created_at DESC`,
      )
      .all(m.organization_id) as Record<string, any>[];
    return {
      members,
      invitations: invitations.map((i) => ({
        id: i.id,
        phone: i.phone,
        role: i.role,
        status: i.status,
        invitedBy: i.inviter ?? null,
        expiresAt: i.expires_at,
        createdAt: i.created_at,
      })),
      canManage: can(m.role, 'team.manage'),
    };
  });

  app.post('/business/organizations/:orgId/team/invitations', async (req) => {
    const m = member(req, 'team.manage');
    const body = parse(InviteBody, req.body);
    const phone = normalizePhone(body.phone);
    if (!phone) throw badRequest('phone: not an Egyptian mobile number');
    const existingMember = db
      .prepare(
        `SELECT 1 AS ok FROM organization_memberships WHERE organization_id = ? AND user_id IN
           (SELECT id FROM users WHERE phone = ?) AND status = 'active'`,
      )
      .get(m.organization_id, phone) as { ok: number } | undefined;
    if (existingMember) throw conflict('That number is already in this company.', 'already_member');
    const checkAt = nowIso();
    db.prepare("UPDATE organization_invitations SET status='expired', responded_at=? WHERE organization_id=? AND phone=? AND status='pending' AND expires_at<=?")
      .run(checkAt, m.organization_id, phone, checkAt);
    const pending = db
      .prepare(
        `SELECT id FROM organization_invitations WHERE organization_id = ? AND phone = ? AND status = 'pending'`,
      )
      .get(m.organization_id, phone) as { id: string } | undefined;
    if (pending) throw conflict('There is already a pending invitation for that number.');
    const id = newId('oinv');
    const at = nowIso();
    // Seven days, then it expires. An invitation is a door left ajar, not an open one.
    const expires = new Date(Date.now() + 7 * 24 * 3600_000).toISOString();
    db.prepare(
      `INSERT INTO organization_invitations
         (id, organization_id, phone, role, status, invited_by, created_at, expires_at)
       VALUES (?, ?, ?, ?, 'pending', ?, ?, ?)`,
    ).run(id, m.organization_id, phone, body.role, req.user!.id, at, expires);
    audit(db, {
      organizationId: m.organization_id,
      actorUserId: req.user!.id,
      actorRole: m.role,
      action: 'invitation.sent',
      targetType: 'invitation',
      targetId: id,
      detail: { phone, role: body.role },
    });
    return { invitation: { id, phone, role: body.role, status: 'pending', expiresAt: expires } };
  });

  app.post('/business/organizations/:orgId/team/invitations/:invitationId/revoke', async (req) => {
    const m = member(req, 'team.manage');
    const { invitationId } = req.params as { invitationId: string };
    const row = db
      .prepare('SELECT * FROM organization_invitations WHERE id = ? AND organization_id = ?')
      .get(invitationId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Invitation not found');
    if (row.status !== 'pending') throw conflict('This invitation is no longer pending.');
    db.prepare("UPDATE organization_invitations SET status = 'revoked', responded_at = ? WHERE id = ?").run(
      nowIso(),
      invitationId,
    );
    audit(db, {
      organizationId: m.organization_id,
      actorUserId: req.user!.id,
      actorRole: m.role,
      action: 'invitation.revoked',
      targetType: 'invitation',
      targetId: invitationId,
      detail: { phone: row.phone },
    });
    return { ok: true };
  });

  /** Invitations addressed to the signed-in person's own verified number. */
  app.get('/business/invitations', async (req) => {
    const me = db.prepare('SELECT phone FROM users WHERE id = ?').get(req.user!.id) as
      | { phone: string }
      | undefined;
    if (!me) throw notFound('Account not found');
    const rows = db
      .prepare(
        `SELECT i.*, o.name AS org_name, u.name AS inviter FROM organization_invitations i
         JOIN organizations o ON o.id = i.organization_id
         LEFT JOIN users u ON u.id = i.invited_by
         WHERE i.phone = ? AND i.status = 'pending' AND i.expires_at > strftime('%Y-%m-%dT%H:%M:%fZ','now') ORDER BY i.created_at DESC`,
      )
      .all(me.phone) as Record<string, any>[];
    return {
      invitations: rows.map((r) => ({
        id: r.id,
        organizationId: r.organization_id,
        organizationName: r.org_name,
        role: r.role,
        invitedBy: r.inviter ?? null,
        expiresAt: r.expires_at,
        expired: isPast(r.expires_at),
      })),
    };
  });

  app.post('/business/invitations/:invitationId/accept', async (req) => {
    if (req.user!.role !== 'shipper') throw forbidden('A customer account is required.');
    const { invitationId } = req.params as { invitationId: string };
    const me = db.prepare('SELECT phone FROM users WHERE id = ?').get(req.user!.id) as
      | { phone: string }
      | undefined;
    const row = db.prepare('SELECT * FROM organization_invitations WHERE id = ?').get(invitationId) as
      | Record<string, any>
      | undefined;
    if (!row) throw notFound('Invitation not found');
    // The invitation is to a number, and the person accepting must be that number.
    if (!me || me.phone !== row.phone) {
      throw forbidden('This invitation was sent to another number.', );
    }
    if (row.status !== 'pending') throw conflict('This invitation is no longer open.', 'invitation_not_pending');
    if (isPast(row.expires_at)) {
      db.prepare("UPDATE organization_invitations SET status = 'expired', responded_at = ? WHERE id = ?").run(
        nowIso(),
        invitationId,
      );
      throw conflict('This invitation has expired. Ask for a new one.', 'invitation_expired');
    }
    const at = nowIso();
    db.transaction(() => {
      const existing = db
        .prepare('SELECT * FROM organization_memberships WHERE organization_id = ? AND user_id = ?')
        .get(row.organization_id, req.user!.id) as Record<string, any> | undefined;
      if (existing) {
        db.prepare("UPDATE organization_memberships SET status = 'active', role = ?, updated_at = ? WHERE id = ?").run(
          row.role,
          at,
          existing.id,
        );
      } else {
        db.prepare(
          `INSERT INTO organization_memberships
             (id, organization_id, user_id, role, status, invited_by, joined_at, created_at, updated_at)
           VALUES (?, ?, ?, ?, 'active', ?, ?, ?, ?)`,
        ).run(newId('omem'), row.organization_id, req.user!.id, row.role, row.invited_by, at, at, at);
      }
      db.prepare(
        "UPDATE organization_invitations SET status = 'accepted', accepted_by = ?, responded_at = ? WHERE id = ?",
      ).run(req.user!.id, at, invitationId);
      audit(db, {
        organizationId: row.organization_id,
        actorUserId: req.user!.id,
        actorRole: row.role,
        action: 'invitation.accepted',
        targetType: 'invitation',
        targetId: invitationId,
        detail: { role: row.role },
      });
    })();
    return { organization: orgJson(db, row.organization_id, row.role as OrgRole) };
  });

  app.post('/business/invitations/:invitationId/reject', async (req) => {
    const { invitationId } = req.params as { invitationId: string };
    const me = db.prepare('SELECT phone FROM users WHERE id = ?').get(req.user!.id) as
      | { phone: string }
      | undefined;
    const row = db.prepare('SELECT * FROM organization_invitations WHERE id = ?').get(invitationId) as
      | Record<string, any>
      | undefined;
    if (!row) throw notFound('Invitation not found');
    if (!me || me.phone !== row.phone) throw forbidden('This invitation was sent to another number.');
    if (row.status !== 'pending') throw conflict('This invitation is no longer open.', 'invitation_not_pending');
    db.prepare("UPDATE organization_invitations SET status = 'rejected', responded_at = ? WHERE id = ?").run(
      nowIso(),
      invitationId,
    );
    return { ok: true };
  });

  app.patch('/business/organizations/:orgId/team/:memberId', async (req) => {
    const m = member(req, 'team.manage');
    const { memberId } = req.params as { memberId: string };
    const body = parse(RoleBody, req.body);
    const row = db
      .prepare('SELECT * FROM organization_memberships WHERE id = ? AND organization_id = ?')
      .get(memberId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Member not found');
    if (row.status === 'removed') throw conflict('That person is no longer in this company.');
    // A company always has an owner who can act. Demoting the last one would leave
    // nobody able to manage the team, the branches or the settings.
    if (row.role === 'owner' && body.role !== 'owner' && activeOwnerCount(db, m.organization_id) <= 1) {
      throw conflict('This is the only owner. Make someone else an owner first.', 'last_owner');
    }
    db.transaction(() => {
    db.prepare('UPDATE organization_memberships SET role = ?, updated_at = ? WHERE id = ?').run(
      body.role,
      nowIso(),
      memberId,
    );
    audit(db, {
      organizationId: m.organization_id,
      actorUserId: req.user!.id,
      actorRole: m.role,
      action: 'member.role_changed',
      targetType: 'membership',
      targetId: memberId,
      detail: { from: row.role, to: body.role },
    });
    if (body.role === 'accountant' && row.role !== body.role && row.status === 'active') {
      const count = markReassignmentNeeded(db, {organizationId:m.organization_id, userId:row.user_id, reason:'role_changed'});
      if (count) notifyReassigners(db, m.organization_id, count);
    }
    })();
    return { member: { id: memberId, role: body.role, status: row.status } };
  });

  app.delete('/business/organizations/:orgId/team/:memberId', async (req) => {
    const m = member(req, 'team.manage');
    const { memberId } = req.params as { memberId: string };
    const row = db
      .prepare('SELECT * FROM organization_memberships WHERE id = ? AND organization_id = ?')
      .get(memberId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Member not found');
    if (row.user_id === req.user!.id) {
      throw conflict('You cannot remove yourself. Ask another owner to do it.');
    }
    if (row.role === 'owner' && activeOwnerCount(db, m.organization_id) <= 1) {
      throw conflict('This is the only owner.', 'last_owner');
    }
    db.transaction(() => {
    const count = markReassignmentNeeded(db, {
      organizationId: m.organization_id,
      userId: row.user_id,
      reason: 'removed',
    });
    db.prepare("UPDATE organization_memberships SET status = 'removed', updated_at = ? WHERE id = ?").run(
      nowIso(),
      memberId,
    );
    audit(db, {
      organizationId: m.organization_id,
      actorUserId: req.user!.id,
      actorRole: m.role,
      action: 'member.removed',
      targetType: 'membership',
      targetId: memberId,
      detail: { userId: row.user_id },
    });
    if (count) notifyReassigners(db, m.organization_id, count);
    })();
    return { ok: true };
  });

  app.post('/business/organizations/:orgId/team/:memberId/suspend', async (req) => {
    const m = member(req, 'team.manage');
    const { memberId } = req.params as { memberId: string };
    const row = db
      .prepare('SELECT * FROM organization_memberships WHERE id = ? AND organization_id = ?')
      .get(memberId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Member not found');
    if (row.user_id === req.user!.id) throw conflict('You cannot suspend your own access.');
    if (row.role === 'owner' && activeOwnerCount(db, m.organization_id) <= 1) {
      throw conflict('This is the only owner.', 'last_owner');
    }
    db.prepare("UPDATE organization_memberships SET status = 'suspended', updated_at = ? WHERE id = ?").run(
      nowIso(),
      memberId,
    );
    // Their access goes now; their shipments do not move, cancel or vanish. Each
    // active one is flagged for a new owner and the people who can assign one are told.
    const flagged = markReassignmentNeeded(db, {
      organizationId: m.organization_id,
      userId: row.user_id,
      reason: 'suspended',
    });
    if (flagged > 0) notifyReassigners(db, m.organization_id, flagged);
    audit(db, {
      organizationId: m.organization_id,
      actorUserId: req.user!.id,
      actorRole: m.role,
      action: 'member.suspended',
      targetType: 'membership',
      targetId: memberId,
      detail: {},
    });
    return { member: { id: memberId, role: row.role, status: 'suspended' } };
  });

  app.post('/business/organizations/:orgId/team/:memberId/restore', async (req) => {
    const m = member(req, 'team.manage');
    const { memberId } = req.params as { memberId: string };
    const row = db
      .prepare('SELECT * FROM organization_memberships WHERE id = ? AND organization_id = ?')
      .get(memberId, m.organization_id) as Record<string, any> | undefined;
    if (!row) throw notFound('Member not found');
    if (row.status !== 'suspended') throw conflict('Only suspended members may be restored. Invite removed members again.');
    db.prepare("UPDATE organization_memberships SET status = 'active', updated_at = ? WHERE id = ?").run(
      nowIso(),
      memberId,
    );
    audit(db, {
      organizationId: m.organization_id,
      actorUserId: req.user!.id,
      actorRole: m.role,
      action: 'member.restored',
      targetType: 'membership',
      targetId: memberId,
      detail: {},
    });
    return { member: { id: memberId, role: row.role, status: 'active' } };
  });
}

/** A report range from two ISO dates, defaulting to the last seven days. */
export function reportRange(q: Record<string, unknown>): { from: string; to: string } {
  const to = typeof q.to === 'string' && q.to ? new Date(q.to).toISOString() : new Date().toISOString();
  const from =
    typeof q.from === 'string' && q.from
      ? new Date(q.from).toISOString()
      : new Date(Date.parse(to) - 6 * 24 * 3600_000).toISOString();
  if (Date.parse(from) > Date.parse(to)) throw badRequest('from: the start is after the end');
  return { from, to };
}

/** One CSV cell, quoted when it has to be. */
function csvCell(value: string): string {
  const raw = String(value ?? '');
  const text = /^[\s\uFEFF]*[=+@-]/.test(raw) ? "'" + raw : raw;
  return /[",\r\n]/.test(text) ? `"${text.replace(/"/g, '""')}"` : text;
}
