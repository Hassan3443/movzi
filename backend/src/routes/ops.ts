import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { DB } from '../db/index.js';
import { config } from '../config.js';
import { badRequest, conflict, forbidden, notFound } from '../lib/errors.js';
import { nowIso, startOfCairoDay } from '../lib/time.js';
import { parse, zNum } from '../lib/validate.js';
import { deliveryFailures, OTP_MAX_ATTEMPTS, rotateLockedCode } from '../domain/deliveryCode.js';
import { newId } from '../lib/ids.js';
import { signedFilePath } from '../lib/signed.js';
import { encodeCursor, decodeCursor, keyset, pageMeta, parsePage, parsePaging } from '../lib/http.js';
import { makeAuth } from '../lib/auth.js';
import { collectCompensation, recordReturn } from '../domain/cancellation.js';
import {
  APPEALS_PER_COMPLAINT_KEY,
  APPEAL_WINDOW_KEY,
  appealJson,
  appealRules,
  decideAppeal,
  setSetting,
  type AppealRow,
} from '../domain/appeals.js';
import {
  applyTransition,
  driverIneligibility,
  loadJob,
  recordEvent,
  serializeJob,
  type JobRow,
} from '../domain/jobs.js';
import { isJobState, type JobState } from '../domain/stateMachine.js';
import { kycReadiness, latestSubmission, type Readiness } from '../domain/kycReview.js';
import { ensureReference } from '../domain/references.js';
import { audit } from '../domain/organizations.js';
import { assignmentHistory, assignmentOf, infoRequestHistory, openInfoRequest } from '../domain/casework.js';
import {
  confirmRemittance,
  ledgerTotals,
  walletFor,
  rejectRemittance,
  remittanceClaim,
  remittanceClaimsPage,
} from '../domain/ledger.js';

const PAPERS = ['idFront', 'idBack', 'licence', 'vehicleRegistration', 'vehiclePhoto'] as const;
const RejectBody = z.object({
  submissionId: z.string().min(1).optional(),
  reason: z.string().min(3).max(300),
  // Which paper the reason is about. Without it the driver is told his papers are
  // wrong but not which one to retake, and he resends the same unclear photo.
  paper: z.enum(PAPERS).optional(),
});
const AppealDecisionBody = z.object({
  outcome: z.enum(['upheld', 'overturned']),
  note: z.string().max(500).optional(),
  // A correction is an explicit record with an amount, not a silent re-decision. Ops
  // write it here and it stays beside the original decision.
  settlement: z
    .object({ amount: z.number().int().positive(), paidTo: z.enum(['shipper', 'driver']) })
    .optional(),
});

const SettingsBody = z.object({
  appealWindowHours: z.number().int().min(1).max(24 * 30).optional(),
  appealsPerComplaint: z.number().int().min(1).max(5).optional(),
});

const RemittanceRejectBody = z.object({ reason: z.string().min(3).max(300) });
/**
 * Which papers the reviewer actually looked at. The screen sends the ones whose image
 * loaded; the server refuses an approval that leaves a paper out, so "approve anyway"
 * is not a path a client can take - not the Flutter app, not the demo console.
 */
const ApproveBody = z.object({
  submissionId: z.string().min(1).optional(),
  reviewedPapers: z.array(z.enum(PAPERS)).max(PAPERS.length).default([]),
});
const ReturnBody = z.object({
  receiver: z.string().min(2).max(120).optional(),
  note: z.string().max(300).optional(),
  proof: z.string().max(300).optional(),
});
const CollectBody = z.object({ method: z.enum(['cash', 'instapay', 'wallet']).optional() });
/** The reference ops typed in when the transfer was actually made. Required: a payout
 *  with no reference is a payout nobody can trace on the bank side. */
const PayoutPayBody = z.object({ reference: z.string().min(3).max(120) });
const PayoutFailBody = z.object({ reason: z.string().min(3).max(300) });
const AssignBody = z.object({ driverId: z.string().min(1) });
const ResolveBody = z.object({
  outcome: z.enum(['upheld_shipper', 'upheld_driver', 'split', 'no_action']),
  note: z.string().min(3).max(600),
  // What the decision moves, in EGP, and to whom. A decision that only records an
  // outcome leaves the money it implies untracked, which is what the audit found.
  amount: zNum(z.number().int().min(0).max(100_000)).optional(),
  paidTo: z.enum(['shipper', 'driver']).optional(),
  // A key for this decision, so the same request twice is one decision. The generic
  // Idempotency-Key also works; this one is stored on the job and survives a lost reply.
  decisionKey: z.string().min(4).max(120).optional(),
});

/**
 * The refusal an incomplete submission gets, worded for the reviewer rather than for a
 * developer: what is missing, how many papers stand in the way, and what to do instead.
 * The count travels in `details.blockingCount` so a screen can say "3 papers" without
 * counting the array itself.
 */
function approvalRefusal(readiness: Readiness) {
  const n = readiness.blockingCount;
  const papers = readiness.papers
    .filter((p) => p.blockedBy !== null)
    .map((p) => ({ paper: p.paper, blockedBy: p.blockedBy }));
  const details = {
    blockingCount: n,
    missing: readiness.missing,
    unresolved: readiness.unresolved,
    notOpened: readiness.notOpened,
    papers,
    reason: readiness.reason,
  };
  switch (readiness.reason) {
    case 'no_documents':
      return conflict(
        'This driver has submitted no documents at all, so there is nothing to approve. ' +
          'Ask him to submit the five required papers, or reject the submission.',
        'kyc_no_documents',
        details,
      );
    case 'missing_documents':
      return conflict(
        `${readiness.missing.length} required paper${readiness.missing.length === 1 ? ' is' : 's are'} ` +
          `missing from this submission: ${readiness.missing.join(', ')}. It cannot be approved until they arrive.`,
        'kyc_missing_documents',
        details,
      );
    case 'unresolved_documents':
      return conflict(
        `${readiness.unresolved.length} paper${readiness.unresolved.length === 1 ? '' : 's'} cannot be approved: ` +
          `${readiness.unresolved.join(', ')}. A rejected, unreadable or foreign paper has to be redone first.`,
        'kyc_unresolved_documents',
        details,
      );
    default:
      // The wording the screen has always shown for this case, kept: it is the one the
      // driver-facing help text quotes.
      return conflict(
        `These papers were not opened, so they cannot be approved: ${readiness.notOpened.join(', ')}. ` +
          'Open them again, or reject the submission with the reason.',
        'paper_not_reviewed',
        { ...details, papers: readiness.notOpened },
      );
  }
}

const OPS_ACTIVE = [
  'requested',
  'assigned',
  'en_route_pickup',
  'at_pickup',
  'loaded',
  'in_transit',
  'at_dropoff',
];

const sign = (path: string | null): string | null =>
  path && path.startsWith('/uploads/') ? signedFilePath(path.slice('/uploads/'.length)) : path;

/** Oldest-first keyset paging, for a queue where the oldest open row matters most. */
function ascKeyset(cursor: string | null, prefix = ''): { sql: string; params: string[] } {
  const c = decodeCursor(cursor);
  if (!c) return { sql: '', params: [] };
  const p = prefix ? `${prefix}.` : '';
  return {
    sql: ` AND (${p}created_at > ? OR (${p}created_at = ? AND ${p}id > ?))`,
    params: [c.createdAt, c.createdAt, c.id],
  };
}

export function registerOpsRoutes(app: FastifyInstance, db: DB, auth: ReturnType<typeof makeAuth>) {
  app.get('/ops/kyc', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const q = req.query as Record<string, unknown>;
    const status = typeof q.status === 'string' && q.status ? q.status : 'submitted';
    if (!['submitted', 'approved', 'rejected', 'all'].includes(status)) {
      throw badRequest('status: one of submitted, approved, rejected, all');
    }
    const pq = parsePage(q);
    const where: string[] = [];
    const params: unknown[] = [];
    if (status === 'submitted') where.push('k.rowid = (SELECT x.rowid FROM kyc_submissions x WHERE x.driver_id=k.driver_id ORDER BY x.submitted_at DESC, x.rowid DESC LIMIT 1)');
    if (status !== 'all') {
      where.push('k.status = ?');
      params.push(status);
    }
    if (pq.search) {
      where.push('(u.name LIKE ? OR u.phone LIKE ? OR k.plate LIKE ?)');
      const like = `%${pq.search}%`;
      params.push(like, like, like);
    }
    const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';
    const total = (
      db
        .prepare(
          `SELECT count(*) AS n FROM kyc_submissions k JOIN users u ON u.id = k.driver_id ${whereSql}`,
        )
        .get(...params) as { n: number }
    ).n;
    // Oldest submission first: the driver who has waited longest is the next one to
    // open. The id breaks the tie, so two submissions from the same second never swap
    // places between pages.
    const rows = db
      .prepare(
        `SELECT k.*, u.name, u.phone, d.kyc_status, d.rating_sum, d.rating_count, d.fleet_id, f.name AS fleet_name
         FROM kyc_submissions k
         JOIN users u ON u.id = k.driver_id
         LEFT JOIN drivers d ON d.user_id = k.driver_id
         LEFT JOIN fleets f ON f.id = d.fleet_id
         ${whereSql}
         ORDER BY k.submitted_at ASC, k.id ASC LIMIT ? OFFSET ?`,
      )
      .all(...params, pq.pageSize, (pq.page - 1) * pq.pageSize) as any[];
    const pageRows = rows;

    return {
      queue: pageRows.map((r) => ({
        submissionId: r.id,
        reference: ensureReference(db, 'kyc', r.id),
        driverId: r.driver_id,
        name: r.name,
        phone: r.phone,
        vehicleCode: r.vehicle_code,
        plate: r.plate,
        status: r.status,
        reason: r.reason,
        documentsState: r.documents ? (JSON.parse(r.documents) as Record<string, { status: string; reason?: string }>) : null,
        submittedAt: r.submitted_at,
        reviewedAt: r.reviewed_at,
        fleetName: r.fleet_name,
        rating: r.rating_count ? Math.round((r.rating_sum / r.rating_count) * 10) / 10 : null,
        // Whether the approve button may be pressed, answered by the same check the
        // approve route runs. A disabled button and a refused request are then the
        // same rule twice, not two rules that can drift apart.
        approval:
          r.status === 'submitted'
            ? (() => {
                const readiness = kycReadiness(db, r as never, []);
                return {
                  canApprove: readiness.canApprove,
                  blockingCount: readiness.blockingCount,
                  reason: readiness.reason,
                  missing: readiness.missing,
                  unresolved: readiness.unresolved,
                  // Nothing has been declared as opened yet on a fresh page, so the
                  // count a reviewer sees here is "papers standing in the way", not
                  // "papers left to open".
                  papers: readiness.papers.map((p) => ({ paper: p.paper, blockedBy: p.blockedBy })),
                };
              })()
            : null,
        // Signed, because the reviewer has to look at five papers in an <img>
        // tag and an image tag cannot carry a bearer token. Same rule as the
        // proof photos: the URL proves itself and expires in an hour.
        documents: {
          idFront: sign(r.id_front),
          idBack: sign(r.id_back),
          licence: sign(r.licence),
          vehicleRegistration: sign(r.vehicle_registration),
          vehiclePhoto: sign(r.vehicle_photo),
        },
      })),
      ...pageMeta(total, pq),
      // The count beside the tab, independent of which page is open.
      counts: {
        pending: (
          db.prepare("SELECT count(*) AS n FROM kyc_submissions k WHERE k.status='submitted' AND k.rowid=(SELECT x.rowid FROM kyc_submissions x WHERE x.driver_id=k.driver_id ORDER BY x.submitted_at DESC,x.rowid DESC LIMIT 1)").get() as {
            n: number;
          }
        ).n,
      },
    };
  });

  app.post('/ops/kyc/:driverId/approve', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const { driverId } = req.params as { driverId: string };
    const body = parse(ApproveBody, req.body ?? {});
    const submission = latestSubmission(db, driverId);
    if (!submission) throw notFound('No KYC submission for this driver');
    if (body.submissionId && submission.id !== body.submissionId) throw conflict('This submission has changed. Reload the latest documents.');
    if (submission.status === 'approved') throw conflict('This submission is already approved');

    // The requirement comes first and the reviewer's declaration second. Asking only
    // "did you open every paper you were given" approves a driver who was given none,
    // which is the hole the audit found: an empty submission had nothing missing.
    const readiness = kycReadiness(db, submission, body.reviewedPapers);
    if (!readiness.canApprove) throw approvalRefusal(readiness);

    const at = nowIso();
    const tx = db.transaction(() => {
      // Only a submission still waiting for a decision can be decided. Two reviewers
      // opening the same case is normal; the second one is told, not silently applied
      // over the first.
      const changed = db
        .prepare(
          `UPDATE kyc_submissions SET status = 'approved', reviewed_at = ?, reviewed_by = ?, reason = NULL,
                  reviewed_papers = ? WHERE id = ? AND status = 'submitted'`,
        )
        .run(at, req.user!.id, JSON.stringify(body.reviewedPapers), submission.id).changes;
      if (changed === 0) {
        throw conflict(
          'Another reviewer decided this submission while it was open. Reload it before deciding.',
          'already_decided',
        );
      }
      db.prepare("UPDATE drivers SET kyc_status = 'approved', kyc_reason = NULL WHERE user_id = ?").run(driverId);
    });
    tx();
    return {
      driverId,
      kycStatus: 'approved',
      submissionId: submission.id,
      reviewedAt: at,
      reviewedBy: req.user!.id,
      reviewedPapers: body.reviewedPapers,
    };
  });

  app.post('/ops/kyc/:driverId/reject', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const { driverId } = req.params as { driverId: string };
    const body = parse(RejectBody, req.body);
    const submission = db
      .prepare("SELECT * FROM kyc_submissions WHERE driver_id = ? ORDER BY submitted_at DESC, rowid DESC LIMIT 1")
      .get(driverId) as { id: string; status: string } | undefined;
    if (!submission) throw notFound('No KYC submission for this driver');
    if (body.submissionId && submission.id !== body.submissionId) throw conflict('This submission has changed. Reload the latest documents.');
    if (submission.status !== 'submitted') throw conflict('Only a submitted review can be rejected');
    const at = nowIso();
    const tx = db.transaction(() => {
      // Every paper is marked, because the driver's screen shows one row per
      // paper: the one he has to retake says so, the rest stay accepted. Saying
      // 'submitted' for the rest would send him back to shoot all five again.
      const documents: Record<string, { status: string; reason?: string }> = {};
      for (const paper of PAPERS) {
        documents[paper] =
          !body.paper || body.paper === paper
            ? { status: 'rejected', reason: body.reason }
            : { status: 'approved' };
      }
      const changed = db.prepare(
        "UPDATE kyc_submissions SET status = 'rejected', reason = ?, documents = ?, reviewed_at = ?, reviewed_by = ? WHERE id = ? AND status='submitted'",
      ).run(body.reason, JSON.stringify(documents), at, req.user!.id, submission.id);
      if (changed.changes !== 1) throw conflict('The submission has already been decided.');
      db.prepare("UPDATE drivers SET kyc_status = 'rejected', kyc_reason = ?, available = 0 WHERE user_id = ?").run(
        body.reason,
        driverId,
      );
    });
    tx();
    return { driverId, kycStatus: 'rejected', reason: body.reason, submissionId: submission.id, reviewedAt: at };
  });

  app.get('/ops/service-review', { preHandler: [auth.requireRole('ops', 'admin')] }, async () => {
    const atDoor = db.prepare("SELECT id FROM jobs WHERE status='at_dropoff' AND pod_otp_verified_at IS NULL").all() as {id:string}[];
    const locked = atDoor.filter(j => deliveryFailures(db, j.id) >= OTP_MAX_ATTEMPTS)
      .map(j => ({id:j.id, reference:ensureReference(db, 'job', j.id)}));
    const feedback = (db.prepare('SELECT job_id, stars, created_at FROM ratings WHERE stars <= 2 ORDER BY created_at DESC LIMIT 10')
      .all() as {job_id:string; stars:number; created_at:string}[]).map(row => ({
        reference:ensureReference(db, 'job', row.job_id), stars:row.stars, at:row.created_at,
      }));
    return {locked, feedback};
  });

  app.post('/ops/jobs/:id/rotate-code', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const { id } = req.params as {id:string};
    const body = parse(z.object({reason:z.string().trim().min(3).max(250)}), req.body);
    return rotateLockedCode(db, id, {id:req.user!.id, role:req.user!.role as 'ops'|'admin'}, body.reason);
  });

  app.get('/ops/jobs', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const q = req.query as Record<string, unknown>;
    const { limit, cursor } = parsePaging(q);
    const where: string[] = [];
    const params: unknown[] = [];
    if (typeof q.status === 'string' && q.status) {
      const statuses = q.status.split(',').map((s) => s.trim()).filter(Boolean);
      for (const s of statuses) if (!isJobState(s)) throw badRequest(`status: unknown state "${s}"`);
      where.push(`status IN (${statuses.map(() => '?').join(',')})`);
      params.push(...statuses);
    }
    const page = keyset(cursor);
    const rows = db
      .prepare(
        `SELECT * FROM jobs WHERE ${where.length ? where.join(' AND ') : '1 = 1'}${page.sql}
         ORDER BY created_at DESC, id DESC LIMIT ?`,
      )
      .all(...params, ...page.params, limit + 1) as JobRow[];
    const pageRows = rows.slice(0, limit);
    return {
      jobs: pageRows.map((j) => serializeJob(db, j, req.user!)),
      nextCursor:
        rows.length > limit
          ? encodeCursor(pageRows[pageRows.length - 1].created_at, pageRows[pageRows.length - 1].id)
          : null,
    };
  });

  /**
   * The returns board: moves cancelled after a recorded pickup, where the driver is
   * holding goods that have to go back. A return is exactly what a dispute turns on
   * later, so ops needs to see, per move, whether the goods came back or the van is
   * still carrying someone's furniture.
   *
   * Two things the old board got wrong: it picked its rows by `driver_payout > 0`, a
   * number every job has from booking, so a cancellation before pickup appeared here
   * as a return; and it showed the newest 50 with no filter, so an open return quietly
   * fell off the list. Now the rows come from the cancellation record, an open return
   * never ages out, and the list pages with an explicit open/closed filter.
   */
  app.get('/ops/returns', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const q = req.query as Record<string, unknown>;
    const status = typeof q.status === 'string' && q.status ? q.status : 'open';
    if (!['open', 'closed', 'all'].includes(status)) {
      throw badRequest('status: one of open, closed, all');
    }
    const pq = parsePage(q);
    // Oldest first: a return that has been open longest is the one that needs a person.
    const where: string[] = ["j.status = 'cancelled'", 'c.return_required = 1'];
    const params: unknown[] = [];
    if (status === 'open') where.push('c.returned_at IS NULL');
    if (status === 'closed') where.push('c.returned_at IS NOT NULL');
    if (pq.search) {
      where.push('(j.id LIKE ? OR j.pickup_address LIKE ? OR j.dropoff_address LIKE ? OR u.name LIKE ?)');
      const like = `%${pq.search}%`;
      params.push(like, like, like, like);
    }
    const whereSql = `WHERE ${where.join(' AND ')}`;
    const total = (
      db
        .prepare(
          `SELECT count(*) AS n FROM jobs j
             JOIN job_cancellations c ON c.job_id = j.id
             LEFT JOIN users u ON u.id = j.driver_id
           ${whereSql}`,
        )
        .get(...params) as { n: number }
    ).n;
    const rows = db
      .prepare(
        `SELECT j.*, c.returned_at AS c_returned_at, c.returned_by, c.return_receiver, c.return_proof,
                c.charge, c.compensation, c.platform_fee, c.channel AS c_channel,
                c.compensation_status, c.collected_at, c.pickup_recorded_at, c.job_id AS c_job_id
           FROM jobs j
           JOIN job_cancellations c ON c.job_id = j.id
           LEFT JOIN users u ON u.id = j.driver_id
          ${whereSql}
          ORDER BY COALESCE(j.cancelled_at, j.created_at) ASC, j.id ASC
          LIMIT ? OFFSET ?`,
      )
      .all(...params, pq.pageSize, (pq.page - 1) * pq.pageSize) as (JobRow & {
      c_returned_at: string | null;
      returned_by: string | null;
      return_receiver: string | null;
      return_proof: string | null;
      charge: number;
      compensation: number;
      platform_fee: number;
      c_channel: 'wallet' | 'cash';
      compensation_status: string;
      collected_at: string | null;
      pickup_recorded_at: string | null;
      c_job_id: string | null;
    })[];
    const pageRows = rows;
    const nameOf = db.prepare('SELECT name FROM users WHERE id = ?');
    return {
      returns: pageRows.map((r) => ({
        id: r.id,
        // RET-1024 for the case, MVZ-2481 for the move it came from.
        reference: ensureReference(db, 'return', r.id),
        shipmentReference: ensureReference(db, 'job', r.id),
        status: r.status,
        driverId: r.driver_id,
        driverName: (nameOf.get(r.driver_id) as { name: string } | undefined)?.name ?? null,
        pickupAddress: r.pickup_address,
        dropoffAddress: r.dropoff_address,
        cancelledAt: r.cancelled_at ?? null,
        pickedUpAt: r.pickup_recorded_at ?? r.picked_up_at ?? null,
        charge: r.charge,
        compensation: r.compensation,
        compensationStatus: r.compensation_status,
        compensationCollectedAt: r.collected_at,
        platformFee: r.platform_fee,
        payout: r.driver_payout,
        returnedAt: r.c_returned_at,
        returnedBy: r.returned_by,
        receiver: r.return_receiver,
        proof: r.return_proof,
        open: r.c_returned_at === null,
      })),
      counts: {
        open: (
          db
            .prepare(
              "SELECT count(*) AS n FROM job_cancellations WHERE return_required = 1 AND returned_at IS NULL",
            )
            .get() as { n: number }
        ).n,
        closed: (
          db
            .prepare(
              "SELECT count(*) AS n FROM job_cancellations WHERE return_required = 1 AND returned_at IS NOT NULL",
            )
            .get() as { n: number }
        ).n,
      },
      ...pageMeta(total, pq),
    };
  });

  /** Ops recording the return for a driver who cannot (or did not) use the app. */
  app.post('/ops/jobs/:id/return', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(ReturnBody, req.body ?? {});
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    const row = db.transaction(() =>
      recordReturn(db, job, body, { id: req.user!.id, role: req.user!.role as 'ops' | 'admin' }),
    )();
    return {
      jobId: job.id,
      returnedAt: row.returned_at,
      returnedBy: row.returned_by,
      receiver: row.return_receiver,
      job: serializeJob(db, loadJob(db, job.id)!, req.user!, { events: true, otp: true }),
    };
  });

  /** Ops recording that the shipper paid the driver the cash compensation. */
  app.post(
    '/ops/jobs/:id/cancellation/collect',
    { preHandler: [auth.requireRole('ops', 'admin')] },
    async (req) => {
      const { id } = req.params as { id: string };
      const body = parse(CollectBody, req.body ?? {});
      const job = loadJob(db, id);
      if (!job) throw notFound('Job not found');
      const row = db.transaction(() =>
        collectCompensation(db, job, { method: body.method ?? null }, {
          id: req.user!.id,
          role: req.user!.role as 'ops' | 'admin',
        }),
      )();
      return {
        jobId: job.id,
        compensation: row.compensation,
        collectedAt: row.collected_at,
        method: row.collect_method,
      };
    },
  );

  app.post('/ops/jobs/:id/release', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(z.object({ driverId: z.string().min(1), reason: z.string().trim().min(3).max(300) }), req.body);
    return db.transaction(() => {
      const job = loadJob(db, id);
      if (!job) throw notFound('Job not found');
      if (job.driver_id !== body.driverId || !['assigned','en_route_pickup','at_pickup'].includes(job.status)
          || job.picked_up_at || db.prepare('SELECT 1 FROM job_conditions WHERE job_id=?').get(id)
          || db.prepare('SELECT 1 FROM cash_collections WHERE job_id=?').get(id)) {
        throw conflict('Assignment changed or pickup evidence exists. Review the job first.');
      }
      applyTransition(db, job, 'requested', req.user!.role as 'ops' | 'admin', {
        actorId: req.user!.id, type: 'driver_released', payload: { previousDriverId: job.driver_id, reason: body.reason },
      });
      db.prepare('UPDATE jobs SET driver_id=NULL, assigned_at=NULL, at_pickup_at=NULL WHERE id=?').run(id);
      db.prepare("UPDATE job_adjustments SET status='declined', decided_by=?, decided_at=? WHERE job_id=? AND status='pending'").run(req.user!.id, nowIso(), id);
      return { id, status: 'requested' };
    }).immediate();
  });

  app.post('/ops/jobs/:id/assign', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(AssignBody, req.body);
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    const driver = db
      .prepare(
        `SELECT u.id, u.name, d.kyc_status, d.vehicle_code, d.available FROM users u
         JOIN drivers d ON d.user_id = u.id WHERE u.id = ?`,
      )
      .get(body.driverId) as
      | { id: string; name: string; kyc_status: string; vehicle_code: string | null; available: number }
      | undefined;
    if (!driver) throw notFound('Driver not found');
    // The same rules a driver meets when they accept: approved KYC, the right class, and no
    // commission owed over the cap. Dispatching by hand skipped the last one, which handed
    // work to drivers the product had already stopped.
    const blocked = driverIneligibility(db, body.driverId, job.vehicle_code);
    if (blocked?.code === 'kyc_required') {
      throw conflict(
        `Driver ${driver.name} is ${(blocked.kycStatus ?? '').replace('_', ' ')} and cannot be dispatched`,
        'kyc_required',
      );
    }
    if (blocked?.code === 'vehicle_mismatch') {
      throw conflict(
        `Job needs ${job.vehicle_code}; driver ${driver.name} runs ${blocked.driverVehicle ?? 'no registered class'}`,
      );
    }
    if (blocked?.code === 'commission_cap_reached') {
      throw conflict(
        `Driver ${driver.name} owes ${blocked.owed} EGP of cash commission, over the ${blocked.cap} EGP cap. ` +
          'It has to be settled before they can be dispatched.',
        'commission_cap_reached',
      );
    }
    if (db.prepare("SELECT 1 FROM jobs WHERE driver_id=? AND id<>? AND status IN ('assigned','en_route_pickup','at_pickup','loaded','in_transit','at_dropoff') LIMIT 1").get(body.driverId, job.id)) {
      throw conflict('Driver already has an active move', 'driver_busy');
    }
    const updated = applyTransition(db, job, 'assigned', req.user!.role as 'ops' | 'admin', {
      actorId: req.user!.id,
      type: 'dispatched',
      payload: { driverId: body.driverId, previousDriverId: job.driver_id },
    });
    db.prepare('UPDATE jobs SET driver_id = ?, assigned_at = ? WHERE id = ?').run(
      body.driverId,
      nowIso(),
      job.id,
    );
    return serializeJob(db, loadJob(db, updated.id)!, req.user!, { events: true, otp: true });
  });

  app.get('/ops/ledger', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const q = req.query as Record<string, unknown>;
    const { limit, cursor } = parsePaging(q);
    const page = keyset(cursor);
    const rows = db
      .prepare(
        `SELECT l.*, u.name AS driver_name, j.payment_method
         FROM ledger_entries l JOIN users u ON u.id = l.driver_id
         LEFT JOIN jobs j ON j.id = l.job_id
         WHERE 1 = 1${page.sql} ORDER BY l.created_at DESC, l.id DESC LIMIT ?`,
      )
      .all(...page.params, limit + 1) as any[];
    const pageRows = rows.slice(0, limit);
    return {
      entries: pageRows.map((r) => ({
        id: r.id,
        jobId: r.job_id,
        driverId: r.driver_id,
        driverName: r.driver_name,
        kind: r.kind,
        amount: r.amount,
        channel: r.channel,
        status: r.status,
        note: r.note,
        createdAt: r.created_at,
        settledAt: r.settled_at,
      })),
      totals: ledgerTotals(db),
      nextCursor:
        rows.length > limit
          ? encodeCursor(pageRows[pageRows.length - 1].created_at, pageRows[pageRows.length - 1].id)
          : null,
    };
  });

  app.get('/ops/disputes', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const q = req.query as Record<string, unknown>;
    const pq = parsePage(q);
    const where: string[] = ["(j.dispute_flagged = 1 OR j.status = 'disputed')"];
    const params: unknown[] = [];
    // A desk filters on the server: filtering the page the browser happens to
    // hold and calling the result a total is how a reviewer misses case 21.
    const state = typeof q.state === 'string' ? q.state : 'all';
    if (state === 'open') where.push('j.resolved_at IS NULL');
    if (state === 'resolved') where.push('j.resolved_at IS NOT NULL');
    // Whose cases: all of them, the ones this reviewer holds, or the ones nobody has
    // picked up. Answered by the query, so the count beside each chip is the count of
    // what that chip shows.
    const mine = typeof q.mine === 'string' ? q.mine : 'all';
    if (mine === 'mine') {
      where.push(
        "EXISTS (SELECT 1 FROM case_assignments ca WHERE ca.case_type = 'complaint' AND ca.case_id = j.id AND ca.released_at IS NULL AND ca.reviewer_id = ?)",
      );
      params.push(req.user!.id);
    } else if (mine === 'unassigned') {
      where.push(
        "NOT EXISTS (SELECT 1 FROM case_assignments ca WHERE ca.case_type = 'complaint' AND ca.case_id = j.id AND ca.released_at IS NULL)",
      );
    }
    if (pq.search) {
      // A reviewer searching types the reference the customer read out, not a job id.
      where.push(
        `(j.id LIKE ? OR su.name LIKE ? OR du.name LIKE ? OR j.dispute_reason LIKE ? OR EXISTS (
            SELECT 1 FROM entity_references r
             WHERE r.entity_id = j.id AND r.entity_type IN ('complaint','job') AND r.reference LIKE ?))`,
      );
      const like = `%${pq.search}%`;
      params.push(like, like, like, like, like);
    }
    const whereSql = `WHERE ${where.join(' AND ')}`;
    const total = (
      db
        .prepare(
          `SELECT count(*) AS n FROM jobs j
             LEFT JOIN users su ON su.id = j.shipper_id
             LEFT JOIN users du ON du.id = j.driver_id
           ${whereSql}`,
        )
        .get(...params) as { n: number }
    ).n;
    // Unresolved first, and among those the complaint that has waited longest: the desk
    // is a work list, not a feed of the newest thing. The id keeps the order stable
    // across pages.
    const rows = db
      .prepare(
        `SELECT j.*, r.stars, r.comment, su.name AS shipper_name, du.name AS driver_name,
                pz.name AS pickup_name, pz.name_ar AS pickup_name_ar,
                dz.name AS dropoff_name, dz.name_ar AS dropoff_name_ar,
                (SELECT e.payload FROM job_events e
                  WHERE e.job_id = j.id AND e.type = 'dispute_settlement'
                  ORDER BY e.at DESC LIMIT 1) AS settlement,
                (SELECT count(*) FROM dispute_appeals a WHERE a.job_id = j.id) AS appeals,
                (SELECT a.status FROM dispute_appeals a WHERE a.job_id = j.id
                  ORDER BY a.created_at DESC LIMIT 1) AS appeal_status
         FROM jobs j
         LEFT JOIN ratings r ON r.job_id = j.id
         LEFT JOIN users su ON su.id = j.shipper_id
         LEFT JOIN users du ON du.id = j.driver_id
         LEFT JOIN zones pz ON pz.id = j.pickup_zone_id
         LEFT JOIN zones dz ON dz.id = j.dropoff_zone_id
         ${whereSql}
         ORDER BY (j.resolved_at IS NULL) DESC,
                  COALESCE(j.dispute_raised_at, j.created_at) ASC, j.id ASC
         LIMIT ? OFFSET ?`,
      )
      .all(...params, pq.pageSize, (pq.page - 1) * pq.pageSize) as any[];
    const pageRows = rows;
    return {
      disputes: pageRows.map((r) => ({
        jobId: r.id,
        // The case number the customer was given, and the move it is about. A reviewer
        // answering a phone call needs the first; the second is what the desk files by.
        reference: ensureReference(db, 'complaint', r.id),
        shipmentReference: ensureReference(db, 'job', r.id),
        // What a reviewer calls the move: the route, not the row id.
        pickup: r.pickup_name_ar ?? r.pickup_name,
        dropoff: r.dropoff_name_ar ?? r.dropoff_name,
        status: r.status,
        reason: r.dispute_reason,
        photos: r.dispute_photos ? (JSON.parse(r.dispute_photos) as string[]).map(sign) : [],
        raisedBy: r.dispute_raised_by,
        raisedAt: r.dispute_raised_at,
        stars: r.stars ?? null,
        comment: r.comment ?? null,
        shipper: r.shipper_name,
        driver: r.driver_name,
        amount: r.price_total,
        outcome: r.dispute_outcome,
        note: r.dispute_note,
        resolvedAt: r.resolved_at,
        resolvedBy: r.resolved_by,
        // What the decision moves, tracked until it is paid. A reviewer opening a
        // closed dispute sees the money it promised, not only the sentence.
        settlement: r.settlement
          ? (JSON.parse(r.settlement) as { amount: number; paidTo: string; status: string })
          : null,
        open: r.resolved_at === null,
        // Who holds this case, since when, and what was last done to it. Null when
        // nobody has picked it up, which is a different fact from "someone unknown".
        assignment: assignmentOf(db, 'complaint', r.id),
        assignmentHistory: assignmentHistory(db, 'complaint', r.id),
        // Ops asked something and is waiting: the case is not stalled, it is with the
        // customer, and the desk needs to see which.
        infoRequest: openInfoRequest(db, r.id),
        infoRequests: infoRequestHistory(db, r.id),
        createdAt: r.created_at,
        appeals: r.appeals ?? 0,
        appealStatus: r.appeal_status ?? null,
        // The evidence a reviewer compares, beside the complaint's own photos.
        // `captured` is the fact the screen must not guess: a job with no pickup
        // record is not a job where the driver refused to photograph the goods.
        evidence: (() => {
          const condition = db
            .prepare('SELECT photos, captured_at FROM job_conditions WHERE job_id = ?')
            .get(r.id) as { photos: string; captured_at: string } | undefined;
          const proof = db
            .prepare(
              'SELECT photos, signature_path, otp_verified, captured_at FROM proofs WHERE job_id = ?',
            )
            .get(r.id) as
            | { photos: string; signature_path: string; otp_verified: number; captured_at: string | null }
            | undefined;
          const cash = db
            .prepare('SELECT * FROM cash_collections WHERE job_id = ?')
            .get(r.id) as
            | { status: string; amount: number; collected_amount: number | null; confirmed_at: string }
            | undefined;
          return {
            beforeLoading: {
              captured: Boolean(condition),
              at: condition?.captured_at ?? null,
              photos: condition
                ? (JSON.parse(condition.photos) as string[]).map((photo) => sign(photo))
                : [],
            },
            afterDelivery: {
              captured: Boolean(proof),
              at: proof?.captured_at ?? null,
              photos: proof ? (JSON.parse(proof.photos) as string[]).map((photo) => sign(photo)) : [],
            },
            signature: proof ? sign(proof.signature_path) : null,
            // Null, not false, when there is no proof at all: "no delivery was
            // recorded" and "the code was not verified" are different facts.
            codeVerifiedAt: (db.prepare("SELECT pod_otp_verified_at AS at FROM jobs WHERE id=?").get(r.id) as { at: string | null }).at,
            codeVerified: proof ? Boolean(proof.otp_verified) : null,
            cash: cash
              ? {
                  status: cash.status,
                  amount: cash.amount,
                  collectedAmount: cash.collected_amount,
                  confirmedAt: cash.confirmed_at,
                }
              : null,
          };
        })(),
        // What the system recorded on this move, oldest first. Only recorded
        // events: nothing here is inferred from a balance or a status.
        timeline: (
          db
            .prepare('SELECT type, at, actor_role FROM job_events WHERE job_id = ? ORDER BY at ASC')
            .all(r.id) as Array<{ type: string; at: string; actor_role: string | null }>
        ).map((event) => ({ type: event.type, at: event.at, actorRole: event.actor_role })),
      })),
      ...pageMeta(total, pq),
      counts: {
        // The three assignment chips, each the size of what it shows.
        all: total,
        mine: (
          db
            .prepare(
              `SELECT count(*) AS n FROM jobs j
                WHERE (j.dispute_flagged = 1 OR j.status = 'disputed') AND EXISTS (
                  SELECT 1 FROM case_assignments ca
                   WHERE ca.case_type = 'complaint' AND ca.case_id = j.id
                     AND ca.released_at IS NULL AND ca.reviewer_id = ?)`,
            )
            .get(req.user!.id) as { n: number }
        ).n,
        unassigned: (
          db
            .prepare(
              `SELECT count(*) AS n FROM jobs j
                WHERE (j.dispute_flagged = 1 OR j.status = 'disputed') AND NOT EXISTS (
                  SELECT 1 FROM case_assignments ca
                   WHERE ca.case_type = 'complaint' AND ca.case_id = j.id AND ca.released_at IS NULL)`,
            )
            .get() as { n: number }
        ).n,
        open: (
          db
            .prepare(
              "SELECT count(*) AS n FROM jobs WHERE (dispute_flagged = 1 OR status = 'disputed') AND resolved_at IS NULL",
            )
            .get() as { n: number }
        ).n,
        appealsOpen: (
          db.prepare("SELECT count(*) AS n FROM dispute_appeals WHERE status = 'open'").get() as {
            n: number;
          }
        ).n,
      },
    };
  });

  /**
   * Closing a delivered move for a customer who never confirmed (decision 2).
   *
   * Delivered is not the end any more: the customer's confirmation is. A customer who
   * goes quiet would otherwise leave the move open for ever, so ops gets the authority
   * to close it - with a note saying why, because "nobody answered" is the reason a
   * later complaint will ask about.
   */
  app.post('/ops/jobs/:id/complete', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(z.object({ note: z.string().min(3).max(300) }), req.body);
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    if (job.status === 'completed') {
      return { job: serializeJob(db, job, req.user!, { events: true, otp: true }), alreadyCompleted: true };
    }
    if (job.status !== 'delivered') {
      throw conflict(
        `Only a delivered move can be closed this way; this one is ${job.status}`,
        'illegal_transition',
      );
    }
    if (job.dispute_flagged && !job.resolved_at) {
      throw conflict('This move has a complaint under review; decide it first', 'already_disputed');
    }
    const updated = db.transaction(() =>
      applyTransition(db, job, 'completed', req.user!.role as 'ops' | 'admin', {
        actorId: req.user!.id,
        type: 'receipt_confirmed',
        payload: { by: req.user!.role, note: body.note },
      }),
    )();
    return { job: serializeJob(db, updated, req.user!, { events: true, otp: true }), alreadyCompleted: false };
  });

  app.post('/ops/jobs/:id/resolve', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(ResolveBody, req.body);
    const at = nowIso();
    const paidTo =
      body.paidTo ??
      (body.outcome === 'upheld_shipper' ? 'shipper' : body.outcome === 'upheld_driver' ? 'driver' : null);
    // One decision, one state change, one event, one transaction. Bound to a dispute that
    // is still open: two reviewers on the same complaint produce one decision, and the
    // second is told what the first one decided instead of overwriting it.
    const decided = db.transaction(() => {
      const job = loadJob(db, id);
      if (!job) throw notFound('Job not found');
      if (!job.dispute_flagged && job.status !== 'disputed') {
        throw conflict('This job has no dispute to resolve');
      }
      // A case in someone else's hands is not this reviewer's to decide. Reading it is
      // open to the desk; deciding it is the holder's, and an admin's when the holder is
      // away. This is the "prevent conflicting simultaneous decisions" rule, not a lock:
      // the holder can hand it over in one click.
      const holder = assignmentOf(db, 'complaint', id);
      if (holder && holder.reviewerId !== req.user!.id && req.user!.role !== 'admin') {
        throw conflict(
          `This case is assigned to ${holder.reviewerName ?? 'another reviewer'}. Take it over, or ask them to release it.`,
          'assigned_to_other',
          { reviewerId: holder.reviewerId, reviewerName: holder.reviewerName, assignedAt: holder.assignedAt },
        );
      }
      // A retry of the same decision is not a second decision: the key it was sent with
      // is stored on the job, so the reviewer who lost the reply gets the saved result.
      if (body.decisionKey && job.resolved_at && job.dispute_decision_key === body.decisionKey) {
        return job;
      }
      if (job.resolved_at) {
        throw conflict(
          `This dispute is already closed: ${job.dispute_outcome ?? 'decided'} on ${job.resolved_at}. ` +
            'A closed decision is not rewritten; reopen it through a new dispute.',
          'dispute_already_resolved',
          {
            outcome: job.dispute_outcome,
            note: job.dispute_note,
            resolvedAt: job.resolved_at,
            resolvedBy: job.resolved_by,
          },
        );
      }
      // The claim is the conditional write: if another request closed it between the read
      // above and here, changes is 0 and nobody's decision is silently overwritten.
      const claim = db
        .prepare(
          `UPDATE jobs SET dispute_outcome = ?, dispute_note = ?, resolved_at = ?, resolved_by = ?,
                  dispute_decision_key = ?
            WHERE id = ? AND resolved_at IS NULL`,
        )
        .run(body.outcome, body.note, at, req.user!.id, body.decisionKey ?? null, id);
      if (claim.changes !== 1) {
        const current = loadJob(db, id)!;
        throw conflict(
          `This dispute was closed by someone else: ${current.dispute_outcome ?? 'decided'}.`,
          'dispute_already_resolved',
          {
            outcome: current.dispute_outcome,
            note: current.dispute_note,
            resolvedAt: current.resolved_at,
            resolvedBy: current.resolved_by,
          },
        );
      }
      if ((body.amount ?? 0) > 0 && !paidTo) {
        throw badRequest('paidTo: say whether the money goes to the shipper or the driver when an amount is set');
      }
      const settlement = (body.amount ?? 0) > 0 ? { amount: body.amount!, paidTo } : null;
      // The event is written by applyTransition when the move changes state, so it is not
      // written twice: `dispute_resolved` used to land twice for every decision.
      const current = loadJob(db, id)!;
      if (current.status === 'disputed') {
        applyTransition(db, current, 'completed', req.user!.role as 'ops' | 'admin', {
          actorId: req.user!.id,
          type: 'dispute_resolved',
          payload: { outcome: body.outcome, note: body.note, settlement },
          at,
        });
      } else {
        recordEvent(db, {
          jobId: id,
          type: 'dispute_resolved',
          actorId: req.user!.id,
          actorRole: req.user!.role,
          payload: { outcome: body.outcome, note: body.note, settlement },
          at,
        });
      }
      // The money the decision moves is its own tracked line, not a sentence in a note.
      if (settlement) {
        recordEvent(db, {
          jobId: id,
          type: 'dispute_settlement',
          actorId: req.user!.id,
          actorRole: req.user!.role,
          payload: { ...settlement, status: 'pending', outcome: body.outcome },
          at,
        });
      }
      return loadJob(db, id)!;
    })();
    return serializeJob(db, decided, req.user!, { events: true, otp: true });
  });

  /**
   * Where every running move was last seen, for the live map. One row per job in flight,
   * plus the driver on it: the ops console polls this every 15 seconds while the map is open,
   * which is the same cadence the receiver's tracking page already uses.
   */
  app.get('/ops/positions', { preHandler: [auth.requireRole('ops', 'admin')] }, async () => {
    const rows = db
      .prepare(
        `SELECT j.id AS jobId, j.status, j.driver_id AS driverId, u.name AS driverName,
                d.plate, j.pickup_zone_id AS pickupZoneId, j.dropoff_zone_id AS dropoffZoneId,
                t.lat, t.lng, t.at
         FROM jobs j
         LEFT JOIN users u ON u.id = j.driver_id
         LEFT JOIN drivers d ON d.user_id = j.driver_id
         LEFT JOIN (
           SELECT job_id, lat, lng, at,
                  ROW_NUMBER() OVER (PARTITION BY job_id ORDER BY seq DESC) AS rn
           FROM job_track
         ) t ON t.job_id = j.id AND t.rn = 1
         WHERE j.status IN ('assigned','en_route_pickup','at_pickup','loaded','in_transit','at_dropoff')
         ORDER BY j.scheduled_at ASC`,
      )
      .all() as {
      jobId: string;
      status: string;
      driverId: string | null;
      driverName: string | null;
      plate: string | null;
      pickupZoneId: string;
      dropoffZoneId: string;
      lat: number | null;
      lng: number | null;
      at: string | null;
    }[];
    return {
      jobs: rows.map((r) => ({
        jobId: r.jobId,
        status: r.status,
        driver: r.driverId ? { id: r.driverId, name: r.driverName, plate: r.plate } : null,
        pickupZoneId: r.pickupZoneId,
        dropoffZoneId: r.dropoffZoneId,
        last: r.lat != null && r.lng != null ? { lat: r.lat, lng: r.lng, at: r.at } : null,
      })),
      generatedAt: nowIso(),
    };
  });

  /**
   * The payout queue: what drivers have asked for, and what is still open. Ops pays by
   * hand on the driver's own channel and records the reference here, which is the one
   * event that closes the reservation and moves the money out of the wallet.
   */
  app.get('/ops/payouts', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const q = req.query as Record<string, unknown>;
    const status = typeof q.status === 'string' && q.status ? q.status : 'open';
    if (!['open', 'paid', 'failed', 'all'].includes(status)) {
      throw badRequest('status: one of open, paid, failed, all');
    }
    const pq = parsePage(q);
    const where: string[] = [];
    const params: unknown[] = [];
    if (status === 'open') where.push("p.status IN ('requested','processing')");
    else if (status !== 'all') {
      where.push('p.status = ?');
      params.push(status);
    }
    if (pq.search) {
      where.push('(u.name LIKE ? OR u.phone LIKE ? OR p.destination LIKE ?)');
      const like = `%${pq.search}%`;
      params.push(like, like, like);
    }
    const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';
    const total = (
      db
        .prepare(
          `SELECT count(*) AS n FROM payout_requests p JOIN users u ON u.id = p.driver_id ${whereSql}`,
        )
        .get(...params) as { n: number }
    ).n;
    // Oldest request first, and the id after it: a page boundary must not repeat or
    // skip a request that shares its timestamp with another.
    const rows = db
      .prepare(
        `SELECT p.*, u.name AS driver_name, u.phone AS driver_phone
           FROM payout_requests p JOIN users u ON u.id = p.driver_id
          ${whereSql}
          ORDER BY p.requested_at ASC, p.id ASC
          LIMIT ? OFFSET ?`,
      )
      .all(...params, pq.pageSize, (pq.page - 1) * pq.pageSize) as any[];
    return {
      payouts: rows.map((r) => ({
        id: r.id,
        driverId: r.driver_id,
        driverName: r.driver_name,
        driverPhone: r.driver_phone,
        amount: r.amount,
        channel: r.channel,
        destination: r.destination,
        status: r.status,
        reference: r.reference,
        failureReason: r.failure_reason,
        requestedAt: r.requested_at,
        paidAt: r.paid_at,
        decidedAt: r.decided_at,
        decidedBy: r.decided_by,
      })),
      ...pageMeta(total, pq),
      // What the whole open queue is worth, not just this page: the number ops budget
      // against.
      openTotal: (
        db
          .prepare(
            "SELECT COALESCE(SUM(amount),0) AS n FROM payout_requests WHERE status IN ('requested','processing')",
          )
          .get() as { n: number }
      ).n,
      counts: {
        open: (
          db
            .prepare(
              "SELECT count(*) AS n FROM payout_requests WHERE status IN ('requested','processing')",
            )
            .get() as { n: number }
        ).n,
      },
    };
  });

  /**
   * The transfer was made. One transaction: claim the request, write the single ledger
   * entry that takes the money out of the wallet, and link the two. A second attempt -
   * a double tap, a retried request - is refused with the reference already recorded, so
   * a driver is never paid twice for one request.
   */
  app.post('/ops/payouts/:id/pay', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(PayoutPayBody, req.body ?? {});
    const paid = db.transaction(() => {
      const request = db.prepare('SELECT * FROM payout_requests WHERE id = ?').get(id) as
        | {
            id: string;
            driver_id: string;
            amount: number;
            channel: string;
            destination: string;
            status: string;
            reference: string | null;
          }
        | undefined;
      if (!request) throw notFound(`No payout request ${id}`);
      if (request.status === 'paid') {
        throw conflict(
          `This payout was already paid (reference ${request.reference ?? 'recorded'}).`,
          'payout_already_paid',
          { reference: request.reference },
        );
      }
      if (request.status === 'failed') {
        throw conflict('This payout was failed and its money released; ask the driver for a new request.', 'payout_released');
      }
      const at = nowIso();
      const claim = db
        .prepare(
          `UPDATE payout_requests
              SET status = 'paid', reference = ?, paid_at = ?, decided_at = ?, decided_by = ?
            WHERE id = ? AND status IN ('requested','processing')`,
        )
        .run(body.reference.trim(), at, at, req.user!.id, id);
      if (claim.changes !== 1) {
        throw conflict('This payout was claimed by someone else while you were paying it.', 'payout_already_paid');
      }
      const entryId = newId('led');
      db.prepare(
        `INSERT INTO ledger_entries (id, job_id, driver_id, kind, amount, channel, status, note, created_at, settled_at)
         VALUES (?, NULL, ?, 'payout_withdrawal', ?, 'wallet', 'settled', ?, ?, ?)`,
      ).run(
        entryId,
        request.driver_id,
        request.amount,
        `Payout ${request.channel} to ${request.destination} (reference ${body.reference.trim()})`,
        at,
        at,
      );
      db.prepare('UPDATE payout_requests SET ledger_entry_id = ? WHERE id = ?').run(entryId, id);
      return { request: db.prepare('SELECT * FROM payout_requests WHERE id = ?').get(id) as any, entryId };
    })();
    const wallet = walletFor(db, paid.request.driver_id);
    return {
      payout: {
        id: paid.request.id,
        status: paid.request.status,
        amount: paid.request.amount,
        reference: paid.request.reference,
        paidAt: paid.request.paid_at,
        ledgerEntryId: paid.entryId,
      },
      wallet: { balance: wallet.balance, reserved: wallet.reserved, available: wallet.available },
    };
  });

  /**
   * The transfer failed or was rejected. The reservation is released by the status
   * change alone - `reserved` counts only requested/processing - so the money is back in
   * the driver's available balance with a reason he can read.
   */
  app.post('/ops/payouts/:id/fail', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(PayoutFailBody, req.body ?? {});
    const request = db.prepare('SELECT * FROM payout_requests WHERE id = ?').get(id) as
      | { id: string; driver_id: string; status: string; amount: number }
      | undefined;
    if (!request) throw notFound(`No payout request ${id}`);
    if (request.status === 'paid') {
      throw conflict('This payout was already paid; it cannot be failed.', 'payout_already_paid');
    }
    if (request.status === 'failed') {
      throw conflict('This payout was already failed and its money released.', 'payout_released');
    }
    const at = nowIso();
    const claim = db
      .prepare(
        `UPDATE payout_requests
            SET status = 'failed', failure_reason = ?, decided_at = ?, decided_by = ?
          WHERE id = ? AND status IN ('requested','processing')`,
      )
      .run(body.reason.trim(), at, req.user!.id, id);
    if (claim.changes !== 1) throw conflict('This payout moved while you were failing it.', 'payout_released');
    const wallet = walletFor(db, request.driver_id);
    return {
      payout: { id, status: 'failed', amount: request.amount, failureReason: body.reason.trim() },
      wallet: { balance: wallet.balance, reserved: wallet.reserved, available: wallet.available },
    };
  });

  /**
   * The appeal queue (decision 3). An appeal is a second look at a complaint that was
   * already decided: open ones first, oldest first, with the decision they appeal
   * beside them so a reviewer does not have to open the job to see what was decided.
   */
  app.get('/ops/appeals', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const q = req.query as Record<string, unknown>;
    const status = typeof q.status === 'string' && q.status ? q.status : 'open';
    if (!['open', 'upheld', 'overturned', 'decided', 'all'].includes(status)) {
      throw badRequest('status: one of open, upheld, overturned, decided, all');
    }
    const pq = parsePage(q);
    const where: string[] = [];
    const params: unknown[] = [];
    if (status === 'decided') {
      where.push("a.status IN ('upheld','overturned')");
    } else if (status !== 'all') {
      where.push('a.status = ?');
      params.push(status);
    }
    if (pq.search) {
      where.push('(a.job_id LIKE ? OR u.name LIKE ? OR a.reason LIKE ?)');
      const like = `%${pq.search}%`;
      params.push(like, like, like);
    }
    const whereSql = where.length ? `WHERE ${where.join(' AND ')}` : '';
    const total = (
      db
        .prepare(
          `SELECT count(*) AS n FROM dispute_appeals a JOIN users u ON u.id = a.raised_by ${whereSql}`,
        )
        .get(...params) as { n: number }
    ).n;
    const rows = db
      .prepare(
        `SELECT a.*, u.name AS shipper_name, u.phone AS shipper_phone,
                j.price_total, j.dispute_reason, j.dispute_outcome, j.dispute_note,
                j.resolved_at, j.resolved_by
           FROM dispute_appeals a
           JOIN users u ON u.id = a.raised_by
           JOIN jobs j ON j.id = a.job_id
          ${whereSql}
          ORDER BY (a.status = 'open') DESC, a.created_at ASC, a.id ASC
          LIMIT ? OFFSET ?`,
      )
      .all(...params, pq.pageSize, (pq.page - 1) * pq.pageSize) as (AppealRow & {
      shipper_name: string;
      shipper_phone: string;
      price_total: number;
      dispute_reason: string | null;
      dispute_outcome: string | null;
      dispute_note: string | null;
      resolved_at: string | null;
      resolved_by: string | null;
    })[];
    return {
      appeals: rows.map((r) => ({
        ...appealJson(r),
        reference: ensureReference(db, 'appeal', r.id),
        complaintReference: ensureReference(db, 'complaint', r.job_id),
        shipmentReference: ensureReference(db, 'job', r.job_id),
        jobId: r.job_id,
        shipper: r.shipper_name,
        shipperPhone: r.shipper_phone,
        amount: r.price_total,
        // The decision being appealed, so the reviewer reads both sides on one screen.
        original: {
          reason: r.dispute_reason,
          outcome: r.dispute_outcome,
          note: r.dispute_note,
          decidedAt: r.resolved_at,
          decidedBy: r.resolved_by,
        },
      })),
      ...pageMeta(total, pq),
      counts: {
        open: (
          db.prepare("SELECT count(*) AS n FROM dispute_appeals WHERE status = 'open'").get() as {
            n: number;
          }
        ).n,
      },
      rules: appealRules(db),
    };
  });

  app.post(
    '/ops/appeals/:id/decide',
    { preHandler: [auth.requireRole('ops', 'admin')] },
    async (req) => {
      const { id } = req.params as { id: string };
      const body = parse(AppealDecisionBody, req.body);
      const row = decideAppeal(db, {
        appealId: id,
        opsId: req.user!.id,
        opsRole: req.user!.role,
        outcome: body.outcome,
        note: body.note ?? null,
        settlement: body.settlement ?? null,
      });
      return { appeal: appealJson(row), rules: appealRules(db) };
    },
  );

  /** The appeal rules, and the one place that changes them. */
  app.get('/ops/settings', { preHandler: [auth.requireRole('ops', 'admin')] }, async () => ({
    appeals: appealRules(db),
  }));

  app.patch('/ops/settings', { preHandler: [auth.requireRole('admin')] }, async (req) => {
    const body = parse(SettingsBody, req.body);
    if (body.appealWindowHours !== undefined) {
      setSetting(db, APPEAL_WINDOW_KEY, String(body.appealWindowHours));
    }
    if (body.appealsPerComplaint !== undefined) {
      setSetting(db, APPEALS_PER_COMPLAINT_KEY, String(body.appealsPerComplaint));
    }
    return { appeals: appealRules(db) };
  });

  app.get('/ops/stats', { preHandler: [auth.requireRole('ops', 'admin')] }, async () => opsStats(db));

  /**
   * The simulator's ops bar. Same aggregates, demo-gated, and deliberately not a
   * token: the public demo never holds an ops session, only these numbers.
   */
  app.get('/demo/stats', async () => {
    if (!config.demo) throw notFound('Not found');
    return opsStats(db);
  });

  function opsStats(db: DB) {
    const dayStart = startOfCairoDay().toISOString();
    const windowStart = new Date(Date.now() - 30 * 86_400_000).toISOString();

    const today = db.prepare('SELECT count(*) AS n FROM jobs WHERE created_at >= ?').get(dayStart) as { n: number };
    const completed = db
      .prepare(
        `SELECT count(*) AS jobs, COALESCE(SUM(price_total), 0) AS gmv, COALESCE(SUM(commission), 0) AS commission,
                COALESCE(SUM(driver_payout), 0) AS payout,
                COALESCE(SUM(CASE WHEN on_time = 1 THEN 1 ELSE 0 END), 0) AS on_time
         FROM jobs WHERE status IN ('completed','disputed') AND completed_at >= ?`,
      )
      .get(windowStart) as { jobs: number; gmv: number; commission: number; payout: number; on_time: number };
    const requested = db
      .prepare(
        `SELECT count(*) AS jobs, COALESCE(SUM(CASE WHEN driver_id IS NOT NULL THEN 1 ELSE 0 END), 0) AS filled
         FROM jobs WHERE status NOT IN ('draft','quoted') AND created_at >= ?`,
      )
      .get(windowStart) as { jobs: number; filled: number };
    const inFlight = db
      .prepare(`SELECT count(*) AS n FROM jobs WHERE status IN (${OPS_ACTIVE.map(() => '?').join(',')})`)
      .get(...OPS_ACTIVE) as { n: number };
    const activeDrivers = db
      .prepare("SELECT count(*) AS n FROM drivers WHERE kyc_status = 'approved' AND available = 1")
      .get() as { n: number };
    const totalDrivers = db.prepare('SELECT count(*) AS n FROM drivers').get() as { n: number };
    const pendingKyc = db
      .prepare("SELECT count(*) AS n FROM kyc_submissions k WHERE k.status='submitted' AND k.rowid=(SELECT x.rowid FROM kyc_submissions x WHERE x.driver_id=k.driver_id ORDER BY x.submitted_at DESC,x.rowid DESC LIMIT 1)")
      .get() as { n: number };
    const openDisputes = db
      .prepare('SELECT count(*) AS n FROM jobs WHERE (dispute_flagged = 1 OR status = ?) AND resolved_at IS NULL')
      .get('disputed') as { n: number };
    const ratings = db.prepare('SELECT COALESCE(AVG(stars), 0) AS avg, count(*) AS n FROM ratings').get() as {
      avg: number;
      n: number;
    };
    const allJobs = db.prepare('SELECT count(*) AS n FROM jobs').get() as { n: number };
    const ledger = ledgerTotals(db);

    const round = (n: number) => Math.round(n * 1000) / 1000;
    return {
      currency: config.currency,
      jobsToday: today.n,
      gmv: completed.gmv,
      gmvAllTime: (
        db.prepare("SELECT COALESCE(SUM(price_total),0) AS n FROM jobs WHERE status IN ('completed','disputed')").get() as {
          n: number;
        }
      ).n,
      takeRate: completed.gmv ? round(completed.commission / completed.gmv) : 0,
      takeRatePct: completed.gmv ? round((completed.commission / completed.gmv) * 100) : 0,
      fillRate: requested.jobs ? round(requested.filled / requested.jobs) : 0,
      fillRatePct: requested.jobs ? round((requested.filled / requested.jobs) * 100) : 0,
      onTimePct: completed.jobs ? round((completed.on_time / completed.jobs) * 100) : 0,
      activeDrivers: activeDrivers.n,
      totalDrivers: totalDrivers.n,
      pendingKyc: pendingKyc.n,
      openDisputes: openDisputes.n,
      jobsInFlight: inFlight.n,
      jobsTotal: allJobs.n,
      // `completedJobs` is inside the 30-day window above (a live dashboard reads the
      // recent past); the all-time figure is its own field, so nobody has to guess which
      // one a number is.
      completedJobs: completed.jobs,
      completedJobsAllTime: (
        db.prepare("SELECT count(*) AS n FROM jobs WHERE status IN ('completed','disputed')").get() as {
          n: number;
        }
      ).n,
      commission: completed.commission,
      driverPayout: completed.payout,
      avgRating: round(ratings.avg),
      ratingsCount: ratings.n,
      ledger,
      window: { from: windowStart, to: nowIso(), timezone: config.timezone },
    };
  }
  /**
   * Commission a driver says they paid back. Ops is the only way it settles: the
   * driver's claim waits here until someone confirms the money actually arrived.
   */
  app.get('/ops/remittances', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const q = req.query as Record<string, unknown>;
    const status = typeof q.status === 'string' && q.status ? q.status : 'pending';
    if (!['pending', 'confirmed', 'rejected', 'all'].includes(status)) {
      throw badRequest('status: one of pending, confirmed, rejected, all');
    }
    const pq = parsePage(q);
    const page = remittanceClaimsPage(db, status as 'pending' | 'confirmed' | 'rejected' | 'all', {
      limit: pq.pageSize,
      offset: (pq.page - 1) * pq.pageSize,
      search: pq.search,
    });
    return {
      claims: page.claims,
      ...pageMeta(page.total, pq),
      counts: {
        pending: (
          db.prepare("SELECT count(*) AS n FROM remittance_claims WHERE status = 'pending'").get() as {
            n: number;
          }
        ).n,
      },
      pendingTotal: (
        db
          .prepare("SELECT COALESCE(SUM(amount),0) AS n FROM remittance_claims WHERE status = 'pending'")
          .get() as { n: number }
      ).n,
    };
  });

  app.post(
    '/ops/remittances/:id/confirm',
    { preHandler: [auth.requireRole('ops', 'admin')] },
    async (req) => {
      const { id } = req.params as { id: string };
      const claim = remittanceClaim(db, id);
      if (!claim) throw notFound(`No remittance claim ${id}`);
      if (claim.status !== 'pending') throw conflict(`This claim is already ${claim.status}`);
      if (claim.driverId === req.user!.id) throw forbidden('You cannot confirm your own remittance');
      const result = confirmRemittance(db, id, req.user!.id);
      return {
        claim: result.claim,
        allocated: result.allocated,
        settledRows: result.settledRows,
        remainingOwed: result.remainingOwed,
      };
    },
  );

  app.post(
    '/ops/remittances/:id/reject',
    { preHandler: [auth.requireRole('ops', 'admin')] },
    async (req) => {
      const { id } = req.params as { id: string };
      const body = parse(RemittanceRejectBody, req.body);
      const claim = remittanceClaim(db, id);
      if (!claim) throw notFound(`No remittance claim ${id}`);
      if (claim.status !== 'pending') throw conflict(`This claim is already ${claim.status}`);
      return { claim: rejectRemittance(db, id, req.user!.id, body.reason) };
    },
  );
}

/**
 * MOVZI Operations: the Business section (section 19).
 *
 * Read-mostly on purpose. Ops can see a company, its owner, its branches, its
 * shipments and its complaints, and can suspend or restore the account with a
 * reason that goes into the company's own audit trail. It cannot touch a
 * company's customers, its money or its team: none of that is an operations
 * decision, and a support desk that can read a private customer directory is a
 * support desk that will eventually leak one.
 */
export function registerOpsBusinessRoutes(
  app: FastifyInstance,
  db: DB,
  auth: ReturnType<typeof makeAuth>,
) {
  app.get('/ops/businesses', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const q = req.query as Record<string, unknown>;
    const search = typeof q.q === 'string' ? q.q.trim() : '';
    const clauses: string[] = [];
    const params: unknown[] = [];
    if (search) {
      clauses.push(
        `(o.name LIKE ? OR o.id IN (SELECT m.organization_id FROM organization_memberships m
           JOIN users u ON u.id = m.user_id WHERE u.phone LIKE ?))`,
      );
      params.push(`%${search}%`, `%${search}%`);
    }
    const status = typeof q.status === 'string' && q.status !== 'all' ? q.status : '';
    if (status) {
      clauses.push('o.status = ?');
      params.push(status);
    }
    const category = typeof q.category === 'string' && q.category !== 'all' ? q.category : '';
    if (category) {
      clauses.push('o.category = ?');
      params.push(category);
    }
    const where = clauses.length ? `WHERE ${clauses.join(' AND ')}` : '';
    // The desk's own numbers, over every company rather than the filtered page:
    // a total that changed when you typed in the search box would be a lie.
    const totals = db
      .prepare(
        `SELECT count(*) AS total,
                sum(CASE WHEN status = 'active' THEN 1 ELSE 0 END) AS active,
                sum(CASE WHEN status = 'suspended' THEN 1 ELSE 0 END) AS suspended,
                sum(CASE WHEN created_at >= ? THEN 1 ELSE 0 END) AS recent
         FROM organizations`,
      )
      .get(new Date(Date.now() - 30 * 24 * 3600_000).toISOString()) as {
      total: number;
      active: number | null;
      suspended: number | null;
      recent: number | null;
    };
    const rows = db
      .prepare(
        `SELECT o.*,
                (SELECT count(*) FROM organization_locations l
                  WHERE l.organization_id = o.id AND l.archived_at IS NULL) AS branches,
                (SELECT count(*) FROM organization_memberships m
                  WHERE m.organization_id = o.id AND m.status = 'active') AS members,
                (SELECT count(*) FROM jobs j WHERE j.organization_id = o.id) AS shipments,
                (SELECT u.name FROM organization_memberships m JOIN users u ON u.id = m.user_id
                  WHERE m.organization_id = o.id AND m.role = 'owner' AND m.status = 'active'
                  ORDER BY m.created_at ASC LIMIT 1) AS owner_name,
                (SELECT u.phone FROM organization_memberships m JOIN users u ON u.id = m.user_id
                  WHERE m.organization_id = o.id AND m.role = 'owner' AND m.status = 'active'
                  ORDER BY m.created_at ASC LIMIT 1) AS owner_phone
         FROM organizations o ${where} ORDER BY o.created_at DESC LIMIT 200`,
      )
      .all(...(params as any[])) as Record<string, any>[];
    return {
      businesses: rows.map((r) => ({
        id: r.id,
        name: r.name,
        category: r.category,
        governorate: r.governorate,
        area: r.area,
        status: r.status,
        statusReason: r.status_reason,
        verificationStatus: r.verification_status,
        owner: r.owner_name ? { name: r.owner_name, phone: r.owner_phone } : null,
        branches: r.branches,
        members: r.members,
        shipments: r.shipments,
        createdAt: r.created_at,
      })),
      metrics: {
        total: totals.total ?? 0,
        active: totals.active ?? 0,
        suspended: totals.suspended ?? 0,
        newInPeriod: totals.recent ?? 0,
      },
    };
  });

  app.get('/ops/businesses/:id', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const { id } = req.params as { id: string };
    const org = db.prepare('SELECT * FROM organizations WHERE id = ?').get(id) as
      | Record<string, any>
      | undefined;
    if (!org) throw notFound('Business not found');
    const members = db
      .prepare(
        `SELECT m.role, m.status, m.created_at, u.name, u.phone FROM organization_memberships m
         JOIN users u ON u.id = m.user_id WHERE m.organization_id = ?
         ORDER BY CASE m.role WHEN 'owner' THEN 0 WHEN 'manager' THEN 1 WHEN 'dispatcher' THEN 2 ELSE 3 END`,
      )
      .all(id) as Record<string, any>[];
    const branches = db
      .prepare(
        `SELECT id, name, kind, area, address, archived_at FROM organization_locations
         WHERE organization_id = ? ORDER BY is_preferred DESC, created_at ASC`,
      )
      .all(id) as Record<string, any>[];
    const shipments = db
      .prepare(
        `SELECT j.id, j.status, j.created_at, j.receiver_name, j.price_total, j.dispute_flagged,
                j.order_ref, l.name AS branch
         FROM jobs j LEFT JOIN organization_locations l ON l.id = j.pickup_location_id
         WHERE j.organization_id = ? ORDER BY j.created_at DESC LIMIT 50`,
      )
      .all(id) as Record<string, any>[];
    const complaints = db
      .prepare(
        `SELECT j.id, j.dispute_reason, j.dispute_raised_at, j.resolved_at, j.dispute_outcome
         FROM jobs j WHERE j.organization_id = ? AND j.dispute_flagged = 1
         ORDER BY j.dispute_raised_at DESC LIMIT 20`,
      )
      .all(id) as Record<string, any>[];
    const auditRows = db
      .prepare(
        `SELECT e.action, e.detail, e.created_at, u.name AS actor FROM organization_audit_events e
         LEFT JOIN users u ON u.id = e.actor_user_id
         WHERE e.organization_id = ? ORDER BY e.created_at DESC LIMIT 50`,
      )
      .all(id) as Record<string, any>[];
    return {
      business: {
        id: org.id,
        name: org.name,
        category: org.category,
        governorate: org.governorate,
        area: org.area,
        status: org.status,
        statusReason: org.status_reason,
        verificationStatus: org.verification_status,
        monthlyVolume: org.monthly_volume,
        branchesDeclared: org.branches_declared,
        createdAt: org.created_at,
      },
      members: members.map((m) => ({ name: m.name, phone: m.phone, role: m.role, status: m.status })),
      branches: branches.map((b) => ({
        id: b.id,
        name: b.name,
        kind: b.kind,
        area: b.area,
        address: b.address,
        archived: Boolean(b.archived_at),
      })),
      shipments: shipments.map((s) => ({
        id: s.id,
        reference: ensureReference(db, 'job', s.id),
        status: s.status,
        createdAt: s.created_at,
        recipient: s.receiver_name,
        cost: s.price_total,
        orderRef: s.order_ref,
        branch: s.branch,
        disputed: Boolean(s.dispute_flagged),
      })),
      complaints: complaints.map((c) => ({
        shipmentId: c.id,
        reason: c.dispute_reason,
        raisedAt: c.dispute_raised_at,
        resolvedAt: c.resolved_at,
        outcome: c.dispute_outcome,
      })),
      audit: auditRows.map((a) => ({
        action: a.action,
        actor: a.actor ?? null,
        detail: a.detail ? JSON.parse(a.detail) : null,
        at: a.created_at,
      })),
    };
  });

  app.post('/ops/businesses/:id/suspend', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(z.object({ reason: z.string().min(3).max(300) }), req.body);
    const org = db.prepare('SELECT * FROM organizations WHERE id = ?').get(id) as
      | Record<string, any>
      | undefined;
    if (!org) throw notFound('Business not found');
    const at = nowIso();
    db.transaction(() => {
      db.prepare(
        `UPDATE organizations SET status = 'suspended', status_reason = ?, status_changed_at = ?,
           status_changed_by = ?, updated_at = ? WHERE id = ?`,
      ).run(body.reason, at, req.user!.id, at, id);
      audit(db, {
        organizationId: id,
        actorUserId: req.user!.id,
        actorRole: req.user!.role,
        action: 'organization.suspended',
        targetType: 'organization',
        targetId: id,
        detail: { reason: body.reason },
      });
    })();
    return { business: { id, status: 'suspended', statusReason: body.reason } };
  });

  app.post('/ops/businesses/:id/restore', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const { id } = req.params as { id: string };
    const org = db.prepare('SELECT * FROM organizations WHERE id = ?').get(id) as
      | Record<string, any>
      | undefined;
    if (!org) throw notFound('Business not found');
    const at = nowIso();
    db.transaction(() => {
      db.prepare(
        `UPDATE organizations SET status = 'active', status_reason = NULL, status_changed_at = ?,
           status_changed_by = ?, updated_at = ? WHERE id = ?`,
      ).run(at, req.user!.id, at, id);
      audit(db, {
        organizationId: id,
        actorUserId: req.user!.id,
        actorRole: req.user!.role,
        action: 'organization.restored',
        targetType: 'organization',
        targetId: id,
        detail: {},
      });
    })();
    return { business: { id, status: 'active', statusReason: null } };
  });
}
