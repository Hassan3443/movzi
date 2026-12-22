import type { FastifyInstance } from 'fastify';
import type { DB } from '../db/index.js';
import { notFound } from '../lib/errors.js';
import { pageMeta, parsePage } from '../lib/http.js';
import { signedFilePath } from '../lib/signed.js';
import { appealEligibility } from '../domain/appeals.js';
import { loadJob } from '../domain/jobs.js';
import { ensureReference } from '../domain/references.js';
import { infoRequestHistory, notesFor, openInfoRequest } from '../domain/casework.js';
import { makeAuth } from '../lib/auth.js';

/**
 * The customer's side of a complaint (coverage spec §9-10).
 *
 * A complaint in MOVZI is not its own row: it is the dispute columns on the job plus
 * the rows in `dispute_appeals`. Until now the only way to read one was
 * `GET /ops/disputes`, which is the desk's work list and is scoped to ops. A shipper
 * could raise a complaint and then had nowhere to see what happened to it.
 *
 * These two routes are read-only and add no storage. The scoping rule is the whole
 * point of them, so it is in the SQL and not in the app: every query below carries
 * `j.shipper_id = ?`, so a route cannot return another customer's complaint even if
 * the app asks for it. A complaint id that belongs to someone else answers exactly
 * like an id that does not exist.
 */

const sign = (path: string | null): string | null =>
  path && path.startsWith('/uploads/') ? signedFilePath(path.slice('/uploads/'.length)) : path;

/** A complaint is a job someone disputed, or a job carrying an appeal on it. */
const IS_COMPLAINT = "(j.dispute_flagged = 1 OR j.status = 'disputed' OR EXISTS (SELECT 1 FROM dispute_appeals a WHERE a.job_id = j.id))";

type ComplaintRow = {
  id: string;
  status: string;
  pickup_address: string;
  dropoff_address: string;
  pickup_zone_id: string;
  dropoff_zone_id: string;
  scheduled_at: string;
  price_total: number;
  vehicle_code: string;
  receiver_name: string;
  items: string;
  dispute_reason: string | null;
  dispute_photos: string | null;
  dispute_raised_at: string | null;
  dispute_outcome: string | null;
  dispute_note: string | null;
  resolved_at: string | null;
  created_at: string;
  pickup_name: string | null;
  pickup_name_ar: string | null;
  dropoff_name: string | null;
  dropoff_name_ar: string | null;
  settlement: string | null;
  appeal_status: string | null;
  appeal_raised_at: string | null;
  appeal_decided_at: string | null;
  appeal_reason: string | null;
  appeal_note: string | null;
  last_event_at: string | null;
  raised_payload: string | null;
  info_open: number | null;
};

const SELECT_ROW = `
  SELECT j.*,
         pz.name AS pickup_name, pz.name_ar AS pickup_name_ar,
         dz.name AS dropoff_name, dz.name_ar AS dropoff_name_ar,
         (SELECT e.payload FROM job_events e
           WHERE e.job_id = j.id AND e.type = 'dispute_settlement'
           ORDER BY e.at DESC LIMIT 1) AS settlement,
         (SELECT a.status FROM dispute_appeals a WHERE a.job_id = j.id
           ORDER BY a.created_at DESC LIMIT 1) AS appeal_status,
         (SELECT a.created_at FROM dispute_appeals a WHERE a.job_id = j.id
           ORDER BY a.created_at DESC LIMIT 1) AS appeal_raised_at,
         (SELECT a.decided_at FROM dispute_appeals a WHERE a.job_id = j.id
           ORDER BY a.created_at DESC LIMIT 1) AS appeal_decided_at,
         (SELECT a.reason FROM dispute_appeals a WHERE a.job_id = j.id
           ORDER BY a.created_at DESC LIMIT 1) AS appeal_reason,
         (SELECT a.decision_note FROM dispute_appeals a WHERE a.job_id = j.id
           ORDER BY a.created_at DESC LIMIT 1) AS appeal_note,
         (SELECT max(e.at) FROM job_events e WHERE e.job_id = j.id) AS last_event_at,
         (SELECT count(*) FROM complaint_info_requests r
           WHERE r.job_id = j.id AND r.status = 'open') AS info_open,
         -- The problem type the customer picked when they reported it. Null on a
         -- complaint raised without one, which the screen says plainly rather than
         -- guessing a category from the free text.
         (SELECT e.payload FROM job_events e
           WHERE e.job_id = j.id AND e.type = 'dispute_raised'
           ORDER BY e.at DESC LIMIT 1) AS raised_payload
    FROM jobs j
    LEFT JOIN zones pz ON pz.id = j.pickup_zone_id
    LEFT JOIN zones dz ON dz.id = j.dropoff_zone_id
`;

/**
 * What state a complaint is in, derived from what the system records. There is no
 * "under review" state in the data - nobody marks a case as being looked at - so the
 * screen does not offer one. `open` means raised and not decided; `resolved` means a
 * decision exists; `appealed` means the customer asked for a second look, whatever its
 * result, and is shown separately because it changes what the customer is waiting for.
 */
function complaintState(row: ComplaintRow): 'open' | 'resolved' | 'appealed' | 'awaiting_info' {
  if (row.appeal_status) return 'appealed';
  if (row.resolved_at) return 'resolved';
  // Ops asked the customer something and is waiting for the answer: the customer is the
  // one who has to act, and the screen says so instead of "under review".
  if (row.info_open) return 'awaiting_info';
  return 'open';
}

function serialize(db: DB, row: ComplaintRow) {
  const job = loadJob(db, row.id);
  const appeal = job ? appealEligibility(db, job) : null;
  const appealId = row.appeal_status
    ? ((db.prepare('SELECT id FROM dispute_appeals WHERE job_id = ? ORDER BY created_at DESC LIMIT 1').get(row.id) as
        | { id: string }
        | undefined)?.id ?? null)
    : null;
  return {
    jobId: row.id,
    // Two references, because a customer names one or the other: CMP-1024 is the case
    // he opened, MVZ-2481 is the move it is about. Support reads both.
    reference: ensureReference(db, 'complaint', row.id),
    shipmentReference: ensureReference(db, 'job', row.id),
    pickup: row.pickup_name_ar ?? row.pickup_name,
    dropoff: row.dropoff_name_ar ?? row.dropoff_name,
    pickupAddress: row.pickup_address,
    dropoffAddress: row.dropoff_address,
    state: complaintState(row),
    jobStatus: row.status,
    reason: row.dispute_reason,
    category: (() => {
      if (!row.raised_payload) return null;
      try {
        const parsed = JSON.parse(row.raised_payload) as { category?: unknown };
        return typeof parsed.category === 'string' && parsed.category.length ? parsed.category : null;
      } catch {
        return null;
      }
    })(),
    photos: row.dispute_photos ? (JSON.parse(row.dispute_photos) as string[]).map(sign) : [],
    raisedAt: row.dispute_raised_at,
    updatedAt: row.last_event_at ?? row.dispute_raised_at ?? row.created_at,
    outcome: row.dispute_outcome,
    note: row.dispute_note,
    resolvedAt: row.resolved_at,
    // What the decision promised and whether it has been paid: two different facts.
    compensation: row.settlement
      ? (JSON.parse(row.settlement) as { amount: number; paidTo: string; status: string })
      : null,
    appeal: row.appeal_status
      ? {
          reference: appealId ? ensureReference(db, 'appeal', appealId) : null,
          status: row.appeal_status,
          raisedAt: row.appeal_raised_at,
          decidedAt: row.appeal_decided_at,
          reason: row.appeal_reason,
          note: row.appeal_note,
        }
      : null,
    // What ops asked, when it is waiting on the customer. The customer sees the
    // question, and one action to answer it.
    infoRequest: (() => {
      const open = openInfoRequest(db, row.id);
      return open ? { id: open.id, body: open.body, requestedAt: open.requestedAt } : null;
    })(),
    // The one thing a customer may have to act on: an appeal they can still raise.
    canAppeal: appeal?.eligible ?? false,
    appealDeadline: appeal?.deadline ?? null,
    scheduledAt: row.scheduled_at,
    priceTotal: row.price_total,
    vehicleCode: row.vehicle_code,
  };
}

export function registerComplaintRoutes(app: FastifyInstance, db: DB, auth: ReturnType<typeof makeAuth>) {
  /**
   * The customer's own complaints, newest first. The filters are the states that
   * exist, and the counts come from the same scoped set, so a chip never promises a
   * case the list will not show.
   */
  app.get('/complaints', { preHandler: [auth.requireRole('shipper')] }, async (req) => {
    const q = req.query as Record<string, unknown>;
    const pq = parsePage(q);
    const state = typeof q.state === 'string' ? q.state : 'all';

    const where: string[] = ['j.shipper_id = ?', IS_COMPLAINT];
    const params: unknown[] = [req.user!.id];

    if (state === 'open') {
      where.push('j.resolved_at IS NULL');
    } else if (state === 'resolved') {
      where.push('j.resolved_at IS NOT NULL');
    } else if (state === 'appealed') {
      where.push('EXISTS (SELECT 1 FROM dispute_appeals a WHERE a.job_id = j.id)');
    }
    if (pq.search) {
      // A customer searches with the reference he was given, not with a database id.
      where.push(
        `(j.id LIKE ? OR j.dispute_reason LIKE ? OR EXISTS (
            SELECT 1 FROM entity_references r
             WHERE r.entity_id = j.id AND r.entity_type IN ('complaint','job') AND r.reference LIKE ?))`,
      );
      const like = `%${pq.search}%`;
      params.push(like, like, like);
    }
    const whereSql = `WHERE ${where.join(' AND ')}`;

    const total = (
      db.prepare(`SELECT count(*) AS n FROM jobs j ${whereSql}`).get(...params) as { n: number }
    ).n;

    const rows = db
      .prepare(
        `${SELECT_ROW} ${whereSql}
         ORDER BY COALESCE(j.dispute_raised_at, j.created_at) DESC, j.id DESC
         LIMIT ? OFFSET ?`,
      )
      .all(...params, pq.pageSize, (pq.page - 1) * pq.pageSize) as ComplaintRow[];

    const counts = db
      .prepare(
        `SELECT count(*) AS total,
                SUM(CASE WHEN j.resolved_at IS NULL THEN 1 ELSE 0 END) AS open,
                SUM(CASE WHEN j.resolved_at IS NOT NULL THEN 1 ELSE 0 END) AS resolved,
                SUM(CASE WHEN EXISTS (SELECT 1 FROM dispute_appeals a WHERE a.job_id = j.id)
                         THEN 1 ELSE 0 END) AS appealed
           FROM jobs j
          WHERE j.shipper_id = ? AND ${IS_COMPLAINT}`,
      )
      .get(req.user!.id) as { total: number; open: number; resolved: number; appealed: number };

    return {
      complaints: rows.map((row) => serialize(db, row)),
      counts: {
        all: counts.total ?? 0,
        open: counts.open ?? 0,
        resolved: counts.resolved ?? 0,
        appealed: counts.appealed ?? 0,
      },
      ...pageMeta(total, pq),
    };
  });

  /**
   * One complaint, for the tracking screen. A job id that is not this caller's
   * complaint is answered with the same 404 an unknown id gets: a distinct refusal
   * would turn this route into a way to ask which move ids exist.
   */
  app.get('/complaints/:id', { preHandler: [auth.requireRole('shipper')] }, async (req) => {
    const { id } = req.params as { id: string };
    const row = db
      .prepare(`${SELECT_ROW} WHERE j.id = ? AND j.shipper_id = ? AND ${IS_COMPLAINT}`)
      .get(id, req.user!.id) as ComplaintRow | undefined;
    if (!row) throw notFound('Complaint not found');

    const job = loadJob(db, id)!;
    const check = appealEligibility(db, job);

    // Only what the system recorded, oldest first, and only about the complaint
    // itself. The ops desk sees the whole move; a customer sees their case.
    const complaintEvents = new Set([
      'dispute_raised',
      'dispute_opened',
      'dispute_resolved',
      'dispute_settlement',
      'appeal_raised',
      'appeal_decided',
    ]);
    const events = (
      db
        .prepare('SELECT type, at FROM job_events WHERE job_id = ? ORDER BY at ASC')
        .all(id) as Array<{ type: string; at: string }>
    ).filter((event) => complaintEvents.has(event.type));

    const timeline: Array<{ type: string; at: string; state: 'done' | 'current' | 'pending' }> = [];
    for (const event of events) {
      timeline.push({ type: event.type, at: event.at, state: 'done' });
    }
    // An appeal decision has no job_event of its own; the row on dispute_appeals is
    // the record, so the timeline reads it from there rather than leaving a step out.
    for (const appeal of db
      .prepare('SELECT status, created_at, decided_at FROM dispute_appeals WHERE job_id = ? ORDER BY created_at ASC')
      .all(id) as Array<{ status: string; created_at: string; decided_at: string | null }>) {
      if (appeal.decided_at && !timeline.some((step) => step.type === 'appeal_decided')) {
        timeline.push({ type: 'appeal_decided', at: appeal.decided_at, state: 'done' });
      }
    }
    timeline.sort((a, b) => (a.at < b.at ? -1 : a.at > b.at ? 1 : 0));
    if (row.resolved_at === null) {
      // The step that has not happened yet: drawn as open, never as done.
      timeline.push({ type: 'dispute_decision', at: '', state: 'pending' });
    }

    return {
      complaint: serialize(db, row),
      // Everything asked and answered on this case, and the notes meant for him.
      infoRequests: infoRequestHistory(db, id),
      notes: notesFor(db, id, { includeInternal: false }),
      shipment: {
        jobId: row.id,
        reference: ensureReference(db, 'job', row.id),
        pickup: row.pickup_name_ar ?? row.pickup_name,
        dropoff: row.dropoff_name_ar ?? row.dropoff_name,
        pickupAddress: row.pickup_address,
        dropoffAddress: row.dropoff_address,
        scheduledAt: row.scheduled_at,
        receiverName: row.receiver_name,
        items: (() => {
          try {
            return JSON.parse(row.items) as unknown[];
          } catch {
            return [];
          }
        })(),
        priceTotal: row.price_total,
      },
      timeline,
      appeal: {
        eligible: check.eligible,
        reason: check.reason,
        windowHours: check.windowHours,
        perComplaint: check.perComplaint,
        appealsUsed: check.appealsUsed,
        deadline: check.deadline,
        appeal: check.appeal ?? null,
      },
    };
  });
}
