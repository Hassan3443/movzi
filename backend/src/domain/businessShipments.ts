import type { DB } from '../db/index.js';
import { ApiError, forbidden, notFound } from '../lib/errors.js';
import { newId } from '../lib/ids.js';
import { nowIso } from '../lib/time.js';
import { audit } from './organizations.js';
import type { OrgRole } from './organizations.js';

/**
 * Who a Business shipment belongs to, and who may act on it.
 *
 * Hassan's decision of 21 Dec: a shipment belongs to the ORGANIZATION. The
 * employee who booked it is its creator, recorded forever for the audit trail, and
 * the employee currently responsible for it is a separate reference that can move.
 * Nothing an employee's own account does can take the company's shipment away from
 * the company: removing the person who booked it must not make it unreachable.
 *
 * The three questions this file answers, in this order:
 *   1. may this role see the delivery code at all (and is this the stage for it),
 *   2. may this person confirm receipt on the company's behalf,
 *   3. who is responsible for the shipment right now.
 */

export type ReasonCode =
  | 'code_not_due'
  | 'not_assigned'
  | 'role_forbidden'
  | 'receipt_not_confirmable';

export interface ShipmentActor {
  userId: string;
  role: OrgRole;
  organizationId: string;
}

export interface ShipmentResponsibility {
  organizationId: string;
  creatorId: string | null;
  assignedEmployeeId: string | null;
  reassignmentRequired: boolean;
  status: string;
  otpVerifiedAt: string | null;
}

/** The delivery stage: the only window in which a code exists for a person to read. */
export const CODE_STAGES = ['at_dropoff', 'delivered'] as const;

export function shipmentResponsibility(db: DB, jobId: string): ShipmentResponsibility {
  const row = db
    .prepare(
      `SELECT organization_id, created_by_user_id, assigned_employee_id,
              reassignment_required, status, pod_otp_verified_at
         FROM jobs WHERE id = ?`,
    )
    .get(jobId) as
    | {
        organization_id: string | null;
        created_by_user_id: string | null;
        assigned_employee_id: string | null;
        reassignment_required: number | null;
        status: string;
        pod_otp_verified_at: string | null;
      }
    | undefined;
  if (!row) throw notFound('Shipment not found');
  return {
    organizationId: row.organization_id ?? '',
    creatorId: row.created_by_user_id,
    assignedEmployeeId: row.assigned_employee_id,
    reassignmentRequired: Boolean(row.reassignment_required),
    status: row.status,
    otpVerifiedAt: row.pod_otp_verified_at,
  };
}

/**
 * The code is the recipient's proof that the goods reached the right hands. The
 * recipient is the primary holder; a business employee is an operational fallback,
 * and only inside the delivery window.
 *
 * Owner and manager: any shipment of the company, at the delivery stage.
 * Dispatcher: only a shipment they are currently responsible for, at that stage.
 * Accountant: never. A driver is never answered by this function at all.
 */
export function mayReadDeliveryCode(
  role: OrgRole,
  responsibility: ShipmentResponsibility,
  userId: string,
): { allowed: boolean; reason?: ReasonCode } {
  if (!CODE_STAGES.includes(responsibility.status as (typeof CODE_STAGES)[number])) {
    return { allowed: false, reason: 'code_not_due' };
  }
  switch (role) {
    case 'owner':
    case 'manager':
      return { allowed: true };
    case 'dispatcher':
      return responsibility.assignedEmployeeId === userId
        ? { allowed: true }
        : { allowed: false, reason: 'not_assigned' };
    case 'accountant':
      return { allowed: false, reason: 'role_forbidden' };
  }
}

/**
 * Confirming receipt is the company saying the goods arrived. It is not the
 * recipient verifying the code, and it must never stand in for the evidence, the
 * verification or the payment: those are checked before this is reached.
 */
export function mayConfirmReceipt(
  role: OrgRole,
  responsibility: ShipmentResponsibility,
  userId: string,
): { allowed: boolean; reason?: ReasonCode } {
  if (!['delivered', 'completed'].includes(responsibility.status)) {
    return { allowed: false, reason: 'receipt_not_confirmable' };
  }
  switch (role) {
    case 'owner':
    case 'manager':
      return { allowed: true };
    case 'dispatcher':
      return responsibility.assignedEmployeeId === userId
        ? { allowed: true }
        : { allowed: false, reason: 'not_assigned' };
    case 'accountant':
      return { allowed: false, reason: 'role_forbidden' };
  }
}

/** A person can only be made responsible while they are an active member. */
/// The roles that can be answerable for a shipment's operations. An accountant
/// sees the company's money, not its moves: assigning him one put a financial
/// role in an operational queue and in the reassignment picker (Hassan, section
/// 22). Eligibility is enforced here, so a request cannot name him either.
const OPERATIONAL_ROLES: readonly OrgRole[] = ['owner', 'manager', 'dispatcher'];

export function assertActiveEmployee(db: DB, organizationId: string, userId: string): void {
  const row = db
    .prepare(
      `SELECT role, status FROM organization_memberships
        WHERE organization_id = ? AND user_id = ?`,
    )
    .get(organizationId, userId) as { role: OrgRole; status: string } | undefined;
  if (!row) throw notFound('That person is not in this company');
  if (row.status !== 'active') {
    throw new ApiError(409, 'member_inactive', 'That person no longer has access to the company.');
  }
  if (!OPERATIONAL_ROLES.includes(row.role)) {
    throw new ApiError(
      409,
      'member_not_operational',
      'That role cannot be responsible for a shipment.',
    );
  }
}

/**
 * Move responsibility for a shipment to another active employee.
 *
 * The creator is never rewritten: the audit trail has to keep saying who booked
 * it, separately from who is answerable for it now. Previous assignees stay in
 * the history rather than being overwritten.
 */
export function reassignShipment(
  db: DB,
  args: {
    organizationId: string;
    jobId: string;
    employeeId: string;
    actor: ShipmentActor;
  },
): ShipmentResponsibility {
  const responsibility = shipmentResponsibility(db, args.jobId);
  if (responsibility.organizationId !== args.organizationId) {
    throw notFound('Shipment not found');
  }
  if (['completed','cancelled','expired','disputed'].includes(responsibility.status)) {
    throw new ApiError(409, 'conflict', 'This shipment is closed or under review.');
  }
  assertActiveEmployee(db, args.organizationId, args.employeeId);
  const at = nowIso();
  const previous = responsibility.assignedEmployeeId;
  db.transaction(() => {
    db.prepare(
      `UPDATE jobs SET assigned_employee_id = ?, reassignment_required = 0, updated_at = ?
        WHERE id = ?`,
    ).run(args.employeeId, at, args.jobId);
    db.prepare(
      `INSERT INTO job_events (id, job_id, type, actor_id, actor_role, payload, at)
       VALUES (?, ?, 'business_reassigned', ?, ?, ?, ?)`,
    ).run(
      newId('jevt'),
      args.jobId,
      args.actor.userId,
      args.actor.role,
      JSON.stringify({ from: previous, to: args.employeeId }),
      at,
    );
    audit(db, {
      organizationId: args.organizationId,
      actorUserId: args.actor.userId,
      actorRole: args.actor.role,
      action: 'shipment.reassigned',
      targetType: 'job',
      targetId: args.jobId,
      detail: { from: previous, to: args.employeeId },
    });
  })();
  return shipmentResponsibility(db, args.jobId);
}

/**
 * An employee loses access. Their shipments do not move, do not cancel and do not
 * disappear: they are flagged for a new owner and the people who can assign one are
 * told. Called from suspend and remove.
 */
export function markReassignmentNeeded(
  db: DB,
  args: { organizationId: string; userId: string; reason: 'suspended' | 'removed' | 'role_changed' },
): number {
  const rows = db
    .prepare(
      `SELECT id, order_ref FROM jobs
        WHERE organization_id = ? AND assigned_employee_id = ? AND COALESCE(reassignment_required,0)=0
          AND status NOT IN ('completed','cancelled','expired','disputed')`,
    )
    .all(args.organizationId, args.userId) as { id: string; order_ref: string | null }[];
  if (rows.length === 0) return 0;
  const at = nowIso();
  db.transaction(() => {
    for (const row of rows) {
      db.prepare('UPDATE jobs SET assigned_employee_id = NULL, reassignment_required = 1, updated_at = ? WHERE id = ?').run(
        at,
        row.id,
      );
      db.prepare(
        `INSERT INTO job_events (id, job_id, type, actor_id, actor_role, payload, at)
         VALUES (?, ?, 'business_reassignment_required', NULL, 'system', ?, ?)`,
      ).run(newId('jevt'), row.id, JSON.stringify({ reason: args.reason }), at);
    }
    audit(db, {
      organizationId: args.organizationId,
      actorUserId: null,
      actorRole: 'system',
      action: 'shipment.reassignment_required',
      targetType: 'membership',
      targetId: args.userId,
      detail: { reason: args.reason, shipments: rows.map((r) => r.id) },
    });
  })();
  return rows.length;
}

/**
 * A code was read. The event says who, when and about which shipment. It never says
 * what the code was: an audit trail that records the secret is a second copy of the
 * secret.
 */
export function recordCodeAccess(
  db: DB,
  args: { organizationId: string; jobId: string; actor: ShipmentActor; outcome: string },
): void {
  db.transaction(() => {
    db.prepare(
      `INSERT INTO job_events (id, job_id, type, actor_id, actor_role, payload, at)
       VALUES (?, ?, 'business_code_access', ?, ?, ?, ?)`,
    ).run(
      newId('jevt'),
      args.jobId,
      args.actor.userId,
      args.actor.role,
      JSON.stringify({ outcome: args.outcome }),
      nowIso(),
    );
    audit(db, {
      organizationId: args.organizationId,
      actorUserId: args.actor.userId,
      actorRole: args.actor.role,
      action: 'shipment.code_access',
      targetType: 'job',
      targetId: args.jobId,
      detail: { outcome: args.outcome },
    });
  })();
}

export function forbiddenForRole(reason: ReasonCode): ApiError {
  const messages: Record<string, string> = {
    code_not_due: 'The delivery code is only readable when the van is at the door.',
    not_assigned: 'This shipment is not assigned to you.',
    role_forbidden: 'Your role cannot read delivery codes.',
    receipt_not_confirmable: 'This shipment has no delivery to confirm yet.',
  };
  return new ApiError(403, reason, messages[reason] ?? 'Not allowed.');
}

export { forbidden };
