import type { DB } from '../db/index.js';
import { newId } from '../lib/ids.js';
import { nowIso } from '../lib/time.js';
import { ensureReference } from './references.js';

/**
 * Case work: who holds a case, and what was asked of the customer (decisions 7 and 9).
 *
 * Two small pieces of machinery that the ops desk and the customer's complaint screen
 * both read, kept here so neither side invents its own version of the truth.
 */

export type CaseType = 'complaint' | 'kyc' | 'return' | 'appeal';

export interface Assignment {
  caseType: CaseType;
  caseId: string;
  reviewerId: string;
  reviewerName: string | null;
  assignedAt: string;
  assignedBy: string;
  reference: string | null;
}

/** The current holder of a case, or null when nobody has it. */
export function assignmentOf(db: DB, caseType: CaseType, caseId: string): Assignment | null {
  const row = db
    .prepare(
      `SELECT a.*, u.name AS reviewer_name FROM case_assignments a
         LEFT JOIN users u ON u.id = a.reviewer_id
        WHERE a.case_type = ? AND a.case_id = ? AND a.released_at IS NULL`,
    )
    .get(caseType, caseId) as
    | {
        case_type: CaseType;
        case_id: string;
        reviewer_id: string;
        reviewer_name: string | null;
        assigned_at: string;
        assigned_by: string;
      }
    | undefined;
  if (!row) return null;
  return {
    caseType: row.case_type,
    caseId: row.case_id,
    reviewerId: row.reviewer_id,
    reviewerName: row.reviewer_name,
    assignedAt: row.assigned_at,
    assignedBy: row.assigned_by,
    reference: referenceOf(db, caseType, caseId),
  };
}

/** The reference a case is known by, whichever table it lives in. */
export function referenceOf(db: DB, caseType: CaseType, caseId: string): string | null {
  const type = caseType === 'kyc' ? 'kyc' : caseType === 'appeal' ? 'appeal' : caseType === 'return' ? 'return' : 'complaint';
  return ensureReference(db, type, caseId);
}

/**
 * Put a case in someone's hands. Reassigning is the same call: the previous holder is
 * recorded as replaced, and the audit trail keeps both, because the reviewer who decided
 * a case is not always the reviewer who holds it now.
 */
export function assignCase(
  db: DB,
  args: { caseType: CaseType; caseId: string; reviewerId: string; actorId: string; note?: string },
): Assignment {
  const at = nowIso();
  const previous = assignmentOf(db, args.caseType, args.caseId);
  db.transaction(() => {
    if (previous) {
      db.prepare(
        'UPDATE case_assignments SET released_at = ?, release_reason = ? WHERE case_type = ? AND case_id = ?',
      ).run(at, 'reassigned', args.caseType, args.caseId);
    }
    db.prepare(
      `INSERT INTO case_assignments (case_type, case_id, reviewer_id, assigned_by, assigned_at, released_at, release_reason)
       VALUES (?, ?, ?, ?, ?, NULL, NULL)
       ON CONFLICT(case_type, case_id) DO UPDATE SET
         reviewer_id = excluded.reviewer_id,
         assigned_by = excluded.assigned_by,
         assigned_at = excluded.assigned_at,
         released_at = NULL,
         release_reason = NULL`,
    ).run(args.caseType, args.caseId, args.reviewerId, args.actorId, at);
    db.prepare(
      `INSERT INTO case_assignment_events (id, case_type, case_id, action, reviewer_id, actor_id, note, at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
    ).run(
      newId('cae'),
      args.caseType,
      args.caseId,
      previous ? 'reassigned' : 'assigned',
      args.reviewerId,
      args.actorId,
      args.note ?? (previous ? `from ${previous.reviewerName ?? previous.reviewerId}` : null),
      at,
    );
  })();
  return assignmentOf(db, args.caseType, args.caseId)!;
}

export function releaseCase(
  db: DB,
  args: { caseType: CaseType; caseId: string; actorId: string; note?: string },
): void {
  const at = nowIso();
  const previous = assignmentOf(db, args.caseType, args.caseId);
  if (!previous) return;
  db.transaction(() => {
    db.prepare(
      'UPDATE case_assignments SET released_at = ?, release_reason = ? WHERE case_type = ? AND case_id = ?',
    ).run(at, args.note ?? 'released', args.caseType, args.caseId);
    db.prepare(
      `INSERT INTO case_assignment_events (id, case_type, case_id, action, reviewer_id, actor_id, note, at)
       VALUES (?, ?, ?, 'released', ?, ?, ?, ?)`,
    ).run(newId('cae'), args.caseType, args.caseId, previous.reviewerId, args.actorId, args.note ?? null, at);
  })();
}

/** Every assignment change on a case, oldest first: the audit trail a desk reads. */
export function assignmentHistory(db: DB, caseType: CaseType, caseId: string) {
  return (
    db
      .prepare(
        `SELECT e.action, e.reviewer_id, e.actor_id, e.note, e.at, u.name AS reviewer_name
           FROM case_assignment_events e LEFT JOIN users u ON u.id = e.reviewer_id
          WHERE e.case_type = ? AND e.case_id = ? ORDER BY e.at ASC, e.id ASC`,
      )
      .all(caseType, caseId) as Array<{
      action: string;
      reviewer_id: string | null;
      actor_id: string;
      note: string | null;
      at: string;
      reviewer_name: string | null;
    }>
  ).map((r) => ({
    action: r.action,
    reviewerId: r.reviewer_id,
    reviewerName: r.reviewer_name,
    actorId: r.actor_id,
    note: r.note,
    at: r.at,
  }));
}

// ---------------------------------------------------------------------------
// Asking the customer for more information (decision 9)
// ---------------------------------------------------------------------------

export interface InfoRequest {
  id: string;
  jobId: string;
  body: string;
  status: 'open' | 'answered' | 'cancelled';
  requestedBy: string;
  requestedAt: string;
  answeredAt: string | null;
  replies: Array<{ id: string; body: string; photos: string[]; createdAt: string; authorId: string }>;
}

function repliesFor(db: DB, requestId: string): InfoRequest['replies'] {
  return (
    db
      .prepare('SELECT id, body, photos, created_at, author_id FROM complaint_info_replies WHERE request_id = ? ORDER BY created_at ASC')
      .all(requestId) as Array<{ id: string; body: string; photos: string; created_at: string; author_id: string }>
  ).map((r) => ({
    id: r.id,
    body: r.body,
    photos: (() => {
      try {
        return JSON.parse(r.photos) as string[];
      } catch {
        return [];
      }
    })(),
    createdAt: r.created_at,
    authorId: r.author_id,
  }));
}

export function openInfoRequest(db: DB, jobId: string): InfoRequest | null {
  const row = db
    .prepare(
      `SELECT * FROM complaint_info_requests WHERE job_id = ? AND status = 'open' ORDER BY created_at DESC LIMIT 1`,
    )
    .get(jobId) as
    | { id: string; job_id: string; body: string; status: InfoRequest['status']; requested_by: string; created_at: string; answered_at: string | null }
    | undefined;
  if (!row) return null;
  return {
    id: row.id,
    jobId: row.job_id,
    body: row.body,
    status: row.status,
    requestedBy: row.requested_by,
    requestedAt: row.created_at,
    answeredAt: row.answered_at,
    replies: repliesFor(db, row.id),
  };
}

/** Every request ever made on a case, newest first, with what came back. */
export function infoRequestHistory(db: DB, jobId: string): InfoRequest[] {
  return (
    db
      .prepare('SELECT * FROM complaint_info_requests WHERE job_id = ? ORDER BY created_at DESC')
      .all(jobId) as Array<{
      id: string;
      job_id: string;
      body: string;
      status: InfoRequest['status'];
      requested_by: string;
      created_at: string;
      answered_at: string | null;
    }>
  ).map((row) => ({
    id: row.id,
    jobId: row.job_id,
    body: row.body,
    status: row.status,
    requestedBy: row.requested_by,
    requestedAt: row.created_at,
    answeredAt: row.answered_at,
    replies: repliesFor(db, row.id),
  }));
}

export function requestInfo(
  db: DB,
  args: { jobId: string; body: string; actorId: string },
): InfoRequest {
  const at = nowIso();
  const id = newId('cir');
  db.transaction(() => {
    db.prepare(
      `INSERT INTO complaint_info_requests (id, job_id, requested_by, body, status, created_at)
       VALUES (?, ?, ?, ?, 'open', ?)`,
    ).run(id, args.jobId, args.actorId, args.body, at);
  })();
  return infoRequestHistory(db, args.jobId)[0];
}

/**
 * The customer's answer. One answer per request: a second one is refused rather than
 * appended, so a reviewer reading the case sees one reply to one question and the
 * request cannot be answered twice by a retried tap.
 */
export function answerInfoRequest(
  db: DB,
  args: { requestId: string; jobId: string; authorId: string; body: string; photos: string[] },
): InfoRequest {
  const at = nowIso();
  const request = db
    .prepare('SELECT * FROM complaint_info_requests WHERE id = ? AND job_id = ?')
    .get(args.requestId, args.jobId) as { id: string; status: string } | undefined;
  if (!request) throw new Error('request_not_found');
  if (request.status !== 'open') throw new Error('request_already_answered');
  db.transaction(() => {
    db.prepare(
      `INSERT INTO complaint_info_replies (id, request_id, job_id, author_id, body, photos, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
    ).run(newId('cire'), args.requestId, args.jobId, args.authorId, args.body, JSON.stringify(args.photos), at);
    db.prepare("UPDATE complaint_info_requests SET status = 'answered', answered_at = ? WHERE id = ?").run(
      at,
      args.requestId,
    );
  })();
  return infoRequestHistory(db, args.jobId).find((r) => r.id === args.requestId)!;
}

// ---------------------------------------------------------------------------
// Notes, and the notice the customer gets
// ---------------------------------------------------------------------------

export function addNote(
  db: DB,
  args: { jobId: string; authorId: string; body: string; visibleToCustomer: boolean },
) {
  const at = nowIso();
  const id = newId('cnote');
  db.prepare(
    `INSERT INTO complaint_notes (id, job_id, author_id, body, visible_to_customer, created_at)
     VALUES (?, ?, ?, ?, ?, ?)`,
  ).run(id, args.jobId, args.authorId, args.body, args.visibleToCustomer ? 1 : 0, at);
  return { id, jobId: args.jobId, body: args.body, visibleToCustomer: args.visibleToCustomer, createdAt: at };
}

export function notesFor(db: DB, jobId: string, opts: { includeInternal: boolean }) {
  const rows = db
    .prepare(
      `SELECT n.*, u.name AS author_name FROM complaint_notes n LEFT JOIN users u ON u.id = n.author_id
        WHERE n.job_id = ? ${opts.includeInternal ? '' : 'AND n.visible_to_customer = 1'}
        ORDER BY n.created_at ASC`,
    )
    .all(jobId) as Array<{
    id: string;
    body: string;
    visible_to_customer: number;
    created_at: string;
    author_name: string | null;
  }>;
  return rows.map((r) => ({
    id: r.id,
    body: r.body,
    visibleToCustomer: Boolean(r.visible_to_customer),
    authorName: opts.includeInternal ? r.author_name : null,
    createdAt: r.created_at,
  }));
}

/** A notice in the app. There is no push channel in this build; this is the row it reads. */
export function notify(
  db: DB,
  args: {
    userId: string;
    kind: string;
    body: string;
    caseType?: CaseType;
    caseId?: string;
    reference?: string | null;
  },
): string {
  const id = newId('ntf');
  db.prepare(
    `INSERT INTO app_notifications (id, user_id, kind, body, case_type, case_id, reference, created_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
  ).run(
    id,
    args.userId,
    args.kind,
    args.body,
    args.caseType ?? null,
    args.caseId ?? null,
    args.reference ?? null,
    nowIso(),
  );
  return id;
}

export function notificationsFor(db: DB, userId: string, limit = 50) {
  const rows = db
    .prepare(
      `SELECT * FROM app_notifications WHERE user_id = ? ORDER BY created_at DESC LIMIT ?`,
    )
    .all(userId, limit) as Array<{
    id: string;
    kind: string;
    body: string;
    case_type: string | null;
    case_id: string | null;
    reference: string | null;
    created_at: string;
    read_at: string | null;
  }>;
  return {
    notifications: rows.map((r) => ({
      id: r.id,
      kind: r.kind,
      body: r.body,
      caseType: r.case_type,
      caseId: r.case_id,
      reference: r.reference,
      createdAt: r.created_at,
      read: r.read_at !== null,
    })),
    unread: rows.filter((r) => r.read_at === null).length,
  };
}
