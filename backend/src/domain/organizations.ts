import type { DB } from '../db/index.js';
import { ApiError, forbidden, notFound } from '../lib/errors.js';
import { newId } from '../lib/ids.js';
import { nowIso } from '../lib/time.js';

/**
 * MOVZI Business: the company, the people in it, and what each of them may do.
 *
 * The rule this file exists to keep: the server decides. Every business route
 * resolves a membership through [membershipFor] and then asks [can] before it
 * touches a row. A hidden button in the app is never the reason a dispatcher
 * cannot read the accounts; this is.
 */

export type OrgRole = 'owner' | 'manager' | 'dispatcher' | 'accountant';

export type Capability =
  | 'org.view'
  | 'org.settings.write'
  | 'branches.view'
  | 'branches.write'
  | 'customers.view'
  | 'customers.write'
  | 'templates.view'
  | 'templates.write'
  | 'shipments.create'
  | 'shipments.cancel'
  | 'shipments.view'
  | 'shipments.costs'
  // The price of the booking in front of you, at the moment you make it. This is
  // deliberately narrower than shipments.costs, which is what the company has
  // spent and what it pays: a dispatcher needs the first to book at all and has
  // no business with the second.
  | 'shipments.quote'
  // Moving responsibility for a shipment to another employee. Owner and manager:
  // responsibility is a management act, and a dispatcher does not hand work to
  // colleagues or take it away from them.
  | 'shipments.reassign'
  | 'reports.view'
  | 'reports.financial'
  | 'reports.export'
  | 'complaints.create'
  | 'team.manage'
  | 'audit.view';

/**
 * The permission matrix (deliverable 6). Read down a column to see a role.
 *
 * Two lines are deliberate and worth defending out loud:
 * - A dispatcher books and tracks moves but never sees what the company pays for
 *   them, because "access only permitted operational data" is the spec's own
 *   wording and a dispatcher's job does not need a price.
 * - An accountant reads every cost and exports it but cannot book or cancel,
 *   which is the same wording read the other way.
 * - A dispatcher does get 'shipments.quote': the price of the booking on screen
 *   while they create it. That is a quotation, not the company's spending
 *   history, and the two are separate capabilities on purpose so a later change
 *   to one cannot quietly widen the other.
 */
const MATRIX: Record<OrgRole, Capability[]> = {
  owner: [
    'org.view',
    'org.settings.write',
    'branches.view',
    'branches.write',
    'customers.view',
    'customers.write',
    'templates.view',
    'templates.write',
    'shipments.create',
    'shipments.cancel',
    'shipments.view',
    'shipments.costs',
    'shipments.quote',
    'shipments.reassign',
    'reports.view',
    'reports.financial',
    'reports.export',
    'complaints.create',
    'team.manage',
    'audit.view',
  ],
  manager: [
    'org.view',
    'branches.view',
    'branches.write',
    'customers.view',
    'customers.write',
    'templates.view',
    'templates.write',
    'shipments.create',
    'shipments.cancel',
    'shipments.view',
    'shipments.costs',
    'shipments.quote',
    'shipments.reassign',
    'reports.view',
    'reports.financial',
    'reports.export',
    'complaints.create',
    'audit.view',
  ],
  dispatcher: [
    'org.view',
    'branches.view',
    'customers.view',
    'customers.write',
    'templates.view',
    'templates.write',
    'shipments.create',
    'shipments.view',
    'shipments.quote',
    'reports.view',
    // A dispatcher files against the shipments they are responsible for, which
    // the route checks: the capability says they may complain, not about what.
    'complaints.create',
  ],
  accountant: [
    'org.view',
    'branches.view',
    'customers.view',
    'templates.view',
    'shipments.view',
    'shipments.costs',
    'shipments.quote',
    'reports.view',
    'reports.financial',
    'reports.export',
  ],
};

export const ORG_ROLES: OrgRole[] = ['owner', 'manager', 'dispatcher', 'accountant'];

export function capabilitiesFor(role: OrgRole): Capability[] {
  return MATRIX[role] ?? [];
}

export function can(role: OrgRole, capability: Capability): boolean {
  return capabilitiesFor(role).includes(capability);
}

/** The role that can do the most, for the workspace switcher's subtitle. */
export function roleLabel(role: OrgRole): string {
  switch (role) {
    case 'owner':
      return 'مالك الحساب';
    case 'manager':
      return 'مدير';
    case 'dispatcher':
      return 'منظّم نقلات';
    case 'accountant':
      return 'محاسب';
  }
}

export interface Membership {
  id: string;
  organization_id: string;
  user_id: string;
  role: OrgRole;
  status: 'active' | 'suspended' | 'removed';
  joined_at: string | null;
}

export interface OrganizationRow {
  id: string;
  name: string;
  category: string;
  governorate: string | null;
  area: string | null;
  logo_photo_id: string | null;
  verification_status: string;
  status: 'active' | 'suspended';
  status_reason: string | null;
  monthly_volume: string | null;
  cargo_categories: string | null;
  branches_declared: number | null;
  created_by: string;
  created_at: string;
  updated_at: string;
}

/** Every company this person can act for, newest membership first. */
export function membershipsFor(db: DB, userId: string): (Membership & { organization: OrganizationRow })[] {
  const rows = db
    .prepare(
      `SELECT m.*, o.id AS o_id, o.name AS o_name, o.category AS o_category,
              o.governorate AS o_governorate, o.area AS o_area, o.logo_photo_id AS o_logo,
              o.verification_status AS o_verification, o.status AS o_status,
              o.status_reason AS o_status_reason, o.monthly_volume AS o_volume,
              o.cargo_categories AS o_cargo, o.branches_declared AS o_branches,
              o.created_by AS o_created_by, o.created_at AS o_created_at,
              o.updated_at AS o_updated_at
       FROM organization_memberships m
       JOIN organizations o ON o.id = m.organization_id
       WHERE m.user_id = ? AND m.status = 'active'
       ORDER BY m.created_at ASC`,
    )
    .all(userId) as Record<string, any>[];
  return rows.map((r) => ({
    id: r.id,
    organization_id: r.organization_id,
    user_id: r.user_id,
    role: r.role as OrgRole,
    status: r.status,
    joined_at: r.joined_at,
    organization: {
      id: r.o_id,
      name: r.o_name,
      category: r.o_category,
      governorate: r.o_governorate,
      area: r.o_area,
      logo_photo_id: r.o_logo,
      verification_status: r.o_verification,
      status: r.o_status,
      status_reason: r.o_status_reason,
      monthly_volume: r.o_volume,
      cargo_categories: r.o_cargo,
      branches_declared: r.o_branches,
      created_by: r.o_created_by,
      created_at: r.o_created_at,
      updated_at: r.o_updated_at,
    },
  }));
}

/**
 * The caller's membership of one company, or the error that stops the request.
 *
 * A company the caller is not in answers 404, not 403: an outsider must not be
 * able to tell a real company id from an invented one (section 22, tenant
 * isolation).
 */
export function membershipFor(db: DB, userId: string, organizationId: string): Membership {
  const row = db
    .prepare(
      `SELECT * FROM organization_memberships WHERE organization_id = ? AND user_id = ?`,
    )
    .get(organizationId, userId) as Membership | undefined;
  if (!row) throw notFound('Organization not found');
  if (row.status === 'suspended') {
    throw forbidden('Your access to this company is suspended. Ask its owner to restore it.');
  }
  if (row.status !== 'active') throw notFound('Organization not found');
  const org = db.prepare('SELECT status FROM organizations WHERE id = ?').get(organizationId) as
    | { status: string }
    | undefined;
  if (!org) throw notFound('Organization not found');
  if (org.status === 'suspended') {
    throw new ApiError(403, 'org_suspended', 'This company account is suspended. Contact MOVZI operations.');
  }
  return row;
}

/** Resolve membership and require a capability in one call. */
export function requireCapability(
  db: DB,
  userId: string,
  organizationId: string,
  capability: Capability,
): Membership {
  const membership = membershipFor(db, userId, organizationId);
  if (!can(membership.role, capability)) {
    // A code, so the app can say what the role cannot do instead of a generic refusal.
    throw new ApiError(
      403,
      'role_forbidden',
      `Your role in this company (${membership.role}) cannot do this.`,
    );
  }
  return membership;
}

export interface AuditInput {
  organizationId: string | null;
  actorUserId: string | null;
  actorRole: string | null;
  action: string;
  targetType?: string | null;
  targetId?: string | null;
  detail?: unknown;
}

/** Append-only: who did what, in the company it happened in. */
export function audit(db: DB, input: AuditInput): void {
  db.prepare(
    `INSERT INTO organization_audit_events
       (id, organization_id, actor_user_id, actor_role, action, target_type, target_id, detail, created_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  ).run(
    newId('oaud'),
    input.organizationId,
    input.actorUserId,
    input.actorRole,
    input.action,
    input.targetType ?? null,
    input.targetId ?? null,
    input.detail === undefined ? null : JSON.stringify(input.detail),
    nowIso(),
  );
}

/** The people in a company, joined to the account that holds the phone. */
export function membersOf(db: DB, organizationId: string) {
  return db
    .prepare(
      `SELECT m.id, m.user_id, m.role, m.status, m.joined_at, m.created_at,
              u.name, u.phone
       FROM organization_memberships m JOIN users u ON u.id = m.user_id
       WHERE m.organization_id = ? AND m.status != 'removed'
       ORDER BY CASE m.role WHEN 'owner' THEN 0 WHEN 'manager' THEN 1
                             WHEN 'dispatcher' THEN 2 ELSE 3 END, m.created_at ASC`,
    )
    .all(organizationId) as {
    id: string;
    user_id: string;
    role: OrgRole;
    status: string;
    joined_at: string | null;
    created_at: string;
    name: string;
    phone: string;
  }[];
}

export function activeOwnerCount(db: DB, organizationId: string): number {
  const row = db
    .prepare(
      `SELECT count(*) AS n FROM organization_memberships
       WHERE organization_id = ? AND role = 'owner' AND status = 'active'`,
    )
    .get(organizationId) as { n: number };
  return row.n;
}

/** Is this person in the company at all, in any role? Used by shipment access. */
export function isMember(db: DB, userId: string, organizationId: string): boolean {
  const row = db
    .prepare(
      `SELECT 1 AS ok FROM organization_memberships
       WHERE organization_id = ? AND user_id = ? AND status = 'active'`,
    )
    .get(organizationId, userId) as { ok: number } | undefined;
  return Boolean(row);
}

/**
 * The company behind a job, as the driver and operations may see it: the name,
 * the branch, the company's own order number and who pays. Never the internal
 * notes, never a price breakdown of the company's margin (section 20).
 */
export function jobBusinessBlock(db: DB, jobId: string) {
  const row = db
    .prepare(
      `SELECT j.organization_id, j.pickup_location_id, j.order_ref, j.payment_responsibility,
              j.driver_instructions, j.booking_source, o.name AS org_name, o.status AS org_status,
              l.name AS location_name, l.contact_name AS location_contact,
              l.contact_phone AS location_phone
       FROM jobs j
       LEFT JOIN organizations o ON o.id = j.organization_id
       LEFT JOIN organization_locations l ON l.id = j.pickup_location_id
       WHERE j.id = ?`,
    )
    .get(jobId) as
    | {
        organization_id: string | null;
        pickup_location_id: string | null;
        order_ref: string | null;
        payment_responsibility: string;
        driver_instructions: string | null;
        booking_source: string;
        org_name: string | null;
        org_status: string | null;
        location_name: string | null;
        location_contact: string | null;
        location_phone: string | null;
      }
    | undefined;
  if (!row || !row.organization_id) return null;
  return {
    organizationId: row.organization_id,
    organizationName: row.org_name,
    organizationStatus: row.org_status,
    branchId: row.pickup_location_id,
    branchName: row.location_name,
    branchContact: row.location_contact,
    branchPhone: row.location_phone,
    orderRef: row.order_ref,
    paymentResponsibility: row.payment_responsibility,
    driverInstructions: row.driver_instructions,
    badge: 'طلب بيزنس',
  };
}
