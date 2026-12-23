import type { DB } from '../db/index.js';
import { ApiError, badRequest, conflict, forbidden, notFound } from '../lib/errors.js';
import { newId } from '../lib/ids.js';
import { nowIso } from '../lib/time.js';
import type { JobRow } from './jobs.js';

/**
 * Appeals against a resolved complaint (decision 3).
 *
 * A complaint is decided once and its decision is never rewritten. An appeal is a
 * second look recorded beside it: who asked, why, what they attached, who reviewed it
 * and what they decided. The window and the number of appeals allowed are settings,
 * because Hassan expects both numbers to move.
 */

export const APPEAL_WINDOW_KEY = 'appeal_window_hours';
export const APPEALS_PER_COMPLAINT_KEY = 'appeals_per_complaint';
export const DEFAULT_APPEAL_WINDOW_HOURS = 72;
export const DEFAULT_APPEALS_PER_COMPLAINT = 1;

export type AppealStatus = 'open' | 'upheld' | 'overturned';

export interface AppealRow {
  id: string;
  job_id: string;
  raised_by: string;
  reason: string;
  evidence: string | null;
  status: AppealStatus;
  created_at: string;
  decided_at: string | null;
  decided_by: string | null;
  decision_note: string | null;
  original_decision_by: string | null;
  original_decision_at: string | null;
}

export function settingNumber(db: DB, key: string, fallback: number): number {
  const row = db.prepare('SELECT value FROM app_settings WHERE key = ?').get(key) as
    | { value: string }
    | undefined;
  const n = row ? Number(row.value) : NaN;
  return Number.isFinite(n) && n > 0 ? n : fallback;
}

export function setSetting(db: DB, key: string, value: string): void {
  db.prepare(
    'INSERT INTO app_settings (key, value, updated_at) VALUES (?, ?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at',
  ).run(key, value, nowIso());
}

export function appealRules(db: DB) {
  return {
    windowHours: settingNumber(db, APPEAL_WINDOW_KEY, DEFAULT_APPEAL_WINDOW_HOURS),
    perComplaint: settingNumber(db, APPEALS_PER_COMPLAINT_KEY, DEFAULT_APPEALS_PER_COMPLAINT),
  };
}

export function appealFor(db: DB, jobId: string): AppealRow | null {
  return (
    (db
      .prepare('SELECT * FROM dispute_appeals WHERE job_id = ? ORDER BY created_at DESC LIMIT 1')
      .get(jobId) as AppealRow | undefined) ?? null
  );
}

export function appealsForJob(db: DB, jobId: string): AppealRow[] {
  return db
    .prepare('SELECT * FROM dispute_appeals WHERE job_id = ? ORDER BY created_at ASC')
    .all(jobId) as AppealRow[];
}

export function appealJson(row: AppealRow | null) {
  if (!row) return null;
  return {
    id: row.id,
    status: row.status,
    reason: row.reason,
    evidence: row.evidence ? (JSON.parse(row.evidence) as string[]) : [],
    createdAt: row.created_at,
    decidedAt: row.decided_at,
    decidedBy: row.decided_by,
    decisionNote: row.decision_note,
    // Whether the reviewer was the operator who made the first decision. Ops prefer a
    // second pair of eyes, so the desk shows when that was not possible.
    reviewedByOriginalOperator:
      row.decided_by !== null && row.decided_by === row.original_decision_by,
  };
}

/**
 * Whether this customer can appeal right now, and if not, why not. The same function
 * answers the app (which shows the reason and the support link) and the route that
 * enforces it, so the two can not disagree.
 */
export function appealEligibility(db: DB, job: JobRow) {
  const rules = appealRules(db);
  const existing = appealsForJob(db, job.id);
  const resolvedAt = job.resolved_at;
  const deadline = resolvedAt
    ? new Date(new Date(resolvedAt).getTime() + rules.windowHours * 3600_000).toISOString()
    : null;
  const base = {
    windowHours: rules.windowHours,
    perComplaint: rules.perComplaint,
    resolvedAt,
    deadline,
    appealsUsed: existing.length,
    appeal: appealJson(existing[existing.length - 1] ?? null),
  };
  if (job.dispute_flagged !== 1 && job.status !== 'disputed' && !resolvedAt) {
    return { ...base, eligible: false, reason: 'no_complaint' as const };
  }
  if (!resolvedAt) {
    return { ...base, eligible: false, reason: 'not_resolved' as const };
  }
  if (existing.length >= rules.perComplaint) {
    return { ...base, eligible: false, reason: 'already_appealed' as const };
  }
  if (deadline && nowIso() > deadline) {
    return { ...base, eligible: false, reason: 'window_closed' as const };
  }
  return { ...base, eligible: true, reason: null };
}

export function raiseAppeal(
  db: DB,
  opts: { job: JobRow; userId: string; reason: string; evidence?: string[]; at?: string },
): AppealRow {
  const { job } = opts;
  if (job.organization_id) {
    const manager = db.prepare("SELECT 1 FROM organization_memberships WHERE organization_id=? AND user_id=? AND status='active' AND role IN ('owner','manager')").get(job.organization_id, opts.userId);
    if (!manager) throw forbidden('Only an active manager or owner may appeal for this company');
  } else if (job.shipper_id !== opts.userId) {
    throw forbidden('Only the customer on this move can appeal its complaint');
  }
  const check = appealEligibility(db, job);
  if (!check.eligible) {
    const messages: Record<string, string> = {
      no_complaint: 'This move has no complaint to appeal.',
      not_resolved: 'The complaint is still open: it has not been decided yet.',
      already_appealed: 'This complaint has already been appealed. One appeal is allowed.',
      window_closed: `The appeal window closed ${check.windowHours} hours after the decision. Contact support.`,
    };
    throw conflict(
      messages[check.reason ?? 'no_complaint'] ?? 'This complaint can not be appealed.',
      `appeal_${check.reason ?? 'unavailable'}`,
    );
  }
  const reason = opts.reason.trim();
  if (reason.length < 10) {
    throw new ApiError(400, 'reason_required', 'reason: write why the decision was wrong, in your own words');
  }
  const at = opts.at ?? nowIso();
  const row: AppealRow = {
    id: newId('apl'),
    job_id: job.id,
    raised_by: opts.userId,
    reason,
    evidence: JSON.stringify(opts.evidence ?? []),
    status: 'open',
    created_at: at,
    decided_at: null,
    decided_by: null,
    decision_note: null,
    original_decision_by: job.resolved_by ?? null,
    original_decision_at: job.resolved_at ?? null,
  };
  db.transaction(() => {
    db.prepare(
      `INSERT INTO dispute_appeals (id, job_id, raised_by, reason, evidence, status, created_at, decided_at, decided_by, decision_note, original_decision_by, original_decision_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, NULL, NULL, NULL, ?, ?)`,
    ).run(
      row.id,
      row.job_id,
      row.raised_by,
      row.reason,
      row.evidence,
      row.status,
      row.created_at,
      row.original_decision_by,
      row.original_decision_at,
    );
    db.prepare(
      'INSERT INTO job_events (id, job_id, type, actor_id, actor_role, payload, at) VALUES (?, ?, ?, ?, ?, ?, ?)',
    ).run(
      newId('evt'),
      job.id,
      'appeal_raised',
      opts.userId,
      'shipper',
      JSON.stringify({ appealId: row.id, windowHours: check.windowHours }),
      at,
    );
  })();
  return row;
}

export function decideAppeal(
  db: DB,
  opts: {
    appealId: string;
    opsId: string;
    opsRole: string;
    outcome: 'upheld' | 'overturned';
    note?: string | null;
    settlement?: { amount: number; paidTo: 'shipper' | 'driver' } | null;
    at?: string;
  },
): AppealRow {
  const appeal = db.prepare('SELECT * FROM dispute_appeals WHERE id = ?').get(opts.appealId) as
    | AppealRow
    | undefined;
  if (!appeal) throw notFound('Appeal not found');
  if (appeal.status !== 'open') {
    throw conflict('This appeal has already been decided.', 'appeal_already_decided');
  }
  // A second look is worth less from the person who took the first one. An admin may
  // still do it; ops are asked to hand it to a colleague.
  if (
    appeal.original_decision_by &&
    appeal.original_decision_by === opts.opsId &&
    opts.opsRole !== 'admin'
  ) {
    throw conflict(
      'You made the original decision on this complaint. Another operator or a supervisor should review the appeal.',
      'appeal_needs_another_operator',
    );
  }
  const at = opts.at ?? nowIso();
  const note = opts.note?.trim() || null;
  if (opts.outcome === 'overturned' && !note) {
    throw new ApiError(400, 'note_required', 'note: say what changes and why');
  }
  const settlement = opts.settlement ?? null;
  if (settlement && (!Number.isInteger(settlement.amount) || settlement.amount <= 0)) {
    throw badRequest('settlement.amount: a whole positive amount in EGP');
  }
  db.transaction(() => {
    db.prepare(
      'UPDATE dispute_appeals SET status = ?, decided_at = ?, decided_by = ?, decision_note = ? WHERE id = ?',
    ).run(opts.outcome, at, opts.opsId, note, appeal.id);
    db.prepare(
      'INSERT INTO job_events (id, job_id, type, actor_id, actor_role, payload, at) VALUES (?, ?, ?, ?, ?, ?, ?)',
    ).run(
      newId('evt'),
      appeal.job_id,
      'appeal_decision',
      opts.opsId,
      'ops',
      JSON.stringify({ appealId: appeal.id, outcome: opts.outcome, note }),
      at,
    );
    if (settlement) {
      // A correction is its own record with its own id: the original decision stays
      // where it is, and a second refund would be a second event on the same appeal,
      // which the open-status check above already makes impossible.
      const already = db
        .prepare("SELECT id FROM job_events WHERE job_id = ? AND type = 'appeal_settlement'")
        .get(appeal.job_id);
      if (already) throw conflict('A correction is already recorded for this appeal.', 'settlement_exists');
      db.prepare(
        'INSERT INTO job_events (id, job_id, type, actor_id, actor_role, payload, at) VALUES (?, ?, ?, ?, ?, ?, ?)',
      ).run(
        newId('evt'),
        appeal.job_id,
        'appeal_settlement',
        opts.opsId,
        'ops',
        JSON.stringify({ appealId: appeal.id, amount: settlement.amount, paidTo: settlement.paidTo, status: 'owed' }),
        at,
      );
    }
  })();
  return db.prepare('SELECT * FROM dispute_appeals WHERE id = ?').get(appeal.id) as AppealRow;
}
