import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { DB } from '../db/index.js';
import { config } from '../config.js';
import { badRequest, conflict, forbidden, notFound } from '../lib/errors.js';
import { nowIso, startOfCairoDay } from '../lib/time.js';
import { parse, zNum } from '../lib/validate.js';
import { newId } from '../lib/ids.js';
import { signedFilePath } from '../lib/signed.js';
import { encodeCursor, decodeCursor, keyset, parsePaging } from '../lib/http.js';
import { makeAuth } from '../lib/auth.js';
import { collectCompensation, recordReturn } from '../domain/cancellation.js';
import {
  applyTransition,
  driverIneligibility,
  loadJob,
  recordEvent,
  serializeJob,
  type JobRow,
} from '../domain/jobs.js';
import { isJobState, type JobState } from '../domain/stateMachine.js';
import {
  confirmRemittance,
  ledgerTotals,
  walletFor,
  rejectRemittance,
  remittanceClaim,
  remittanceClaims,
} from '../domain/ledger.js';

const PAPERS = ['idFront', 'idBack', 'licence', 'vehicleRegistration', 'vehiclePhoto'] as const;
const RejectBody = z.object({
  reason: z.string().min(3).max(300),
  // Which paper the reason is about. Without it the driver is told his papers are
  // wrong but not which one to retake, and he resends the same unclear photo.
  paper: z.enum(PAPERS).optional(),
});
const RemittanceRejectBody = z.object({ reason: z.string().min(3).max(300) });
/**
 * Which papers the reviewer actually looked at. The screen sends the ones whose image
 * loaded; the server refuses an approval that leaves a paper out, so "approve anyway"
 * is not a path a client can take - not the Flutter app, not the demo console.
 */
const ApproveBody = z.object({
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
    const { limit, cursor } = parsePaging(q);
    const page = keyset(cursor);
    const filter = status === 'all' ? '' : ' AND k.status = ?';
    const params: unknown[] = status === 'all' ? [] : [status];
    const rows = db
      .prepare(
        `SELECT k.*, u.name, u.phone, d.kyc_status, d.rating_sum, d.rating_count, d.fleet_id, f.name AS fleet_name
         FROM kyc_submissions k
         JOIN users u ON u.id = k.driver_id
         LEFT JOIN drivers d ON d.user_id = k.driver_id
         LEFT JOIN fleets f ON f.id = d.fleet_id
         WHERE 1 = 1${filter}${page.sql}
         ORDER BY k.submitted_at DESC, k.id DESC LIMIT ?`,
      )
      .all(...params, ...page.params, limit + 1) as any[];
    const pageRows = rows.slice(0, limit);

    return {
      queue: pageRows.map((r) => ({
        submissionId: r.id,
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
      nextCursor:
        rows.length > limit
          ? encodeCursor(pageRows[pageRows.length - 1].submitted_at, pageRows[pageRows.length - 1].id)
          : null,
    };
  });

  app.post('/ops/kyc/:driverId/approve', { preHandler: [auth.requireRole('ops', 'admin')] }, async (req) => {
    const { driverId } = req.params as { driverId: string };
    const body = parse(ApproveBody, req.body ?? {});
    const submission = db
      .prepare('SELECT * FROM kyc_submissions WHERE driver_id = ? ORDER BY submitted_at DESC LIMIT 1')
      .get(driverId) as
      | {
          id: string;
          status: string;
          id_front: string | null;
          id_back: string | null;
          licence: string | null;
          vehicle_registration: string | null;
          vehicle_photo: string | null;
        }
      | undefined;
    if (!submission) throw notFound('No KYC submission for this driver');
    if (submission.status === 'approved') throw conflict('This submission is already approved');
    // Every paper the submission carries has to be declared as seen. A paper that never
    // opened is not a paper anyone can approve: the reviewer retries the fetch, and ops
    // rejects it with a reason if it is genuinely unreadable.
    const present = PAPERS.filter((paper) => {
      const column = {
        idFront: submission.id_front,
        idBack: submission.id_back,
        licence: submission.licence,
        vehicleRegistration: submission.vehicle_registration,
        vehiclePhoto: submission.vehicle_photo,
      }[paper];
      return Boolean(column);
    });
    const missing = present.filter((paper) => !body.reviewedPapers.includes(paper));
    if (missing.length) {
      throw conflict(
        `These papers were not opened, so they cannot be approved: ${missing.join(', ')}. ` +
          'Open them again, or reject the submission with the reason.',
        'paper_not_reviewed',
        { papers: missing },
      );
    }
    const at = nowIso();
    const tx = db.transaction(() => {
      db.prepare(
        `UPDATE kyc_submissions SET status = 'approved', reviewed_at = ?, reviewed_by = ?, reason = NULL,
                reviewed_papers = ? WHERE id = ?`,
      ).run(at, req.user!.id, JSON.stringify(body.reviewedPapers), submission.id);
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
      .prepare("SELECT * FROM kyc_submissions WHERE driver_id = ? ORDER BY submitted_at DESC LIMIT 1")
      .get(driverId) as { id: string; status: string } | undefined;
    if (!submission) throw notFound('No KYC submission for this driver');
    const at = nowIso();
    const tx = db.transaction(() => {
      // Every paper is marked, because the driver's screen shows one row per
      // paper: the one he has to retake says so, the rest stay accepted. Saying
      // 'submitted' for the rest would send him back to shoot all five again.
      const documents: Record<string, { status: string; reason?: string }> = {};
      for (const paper of PAPERS) {
        documents[paper] =
          body.paper && body.paper === paper
            ? { status: 'rejected', reason: body.reason }
            : { status: 'approved' };
      }
      db.prepare(
        "UPDATE kyc_submissions SET status = 'rejected', reason = ?, documents = ?, reviewed_at = ?, reviewed_by = ? WHERE id = ?",
      ).run(body.reason, JSON.stringify(documents), at, req.user!.id, submission.id);
      db.prepare("UPDATE drivers SET kyc_status = 'rejected', kyc_reason = ?, available = 0 WHERE user_id = ?").run(
        body.reason,
        driverId,
      );
    });
    tx();
    return { driverId, kycStatus: 'rejected', reason: body.reason, submissionId: submission.id, reviewedAt: at };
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
    const { limit, cursor } = parsePaging(q);
    // Oldest first: a return that has been open longest is the one that needs a person.
    const page = ascKeyset(cursor);
    const openFilter =
      status === 'open' ? ' AND c.returned_at IS NULL' : status === 'closed' ? ' AND c.returned_at IS NOT NULL' : '';
    const rows = db
      .prepare(
        `SELECT j.*, c.returned_at AS c_returned_at, c.returned_by, c.return_receiver, c.return_proof,
                c.charge, c.compensation, c.platform_fee, c.channel AS c_channel,
                c.compensation_status, c.collected_at, c.pickup_recorded_at, c.job_id AS c_job_id
           FROM jobs j
           JOIN job_cancellations c ON c.job_id = j.id
          WHERE j.status = 'cancelled' AND c.return_required = 1${openFilter}${page.sql}
          ORDER BY j.created_at ASC, j.id ASC
          LIMIT ?`,
      )
      .all(...page.params, limit + 1) as (JobRow & {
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
    const pageRows = rows.slice(0, limit);
    const nameOf = db.prepare('SELECT name FROM users WHERE id = ?');
    return {
      returns: pageRows.map((r) => ({
        id: r.id,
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
      nextCursor:
        rows.length > limit
          ? encodeCursor(pageRows[pageRows.length - 1].created_at, pageRows[pageRows.length - 1].id)
          : null,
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
    const { limit, cursor } = parsePaging(q);
    const page = keyset(cursor, 'j');
    const rows = db
      .prepare(
        `SELECT j.*, r.stars, r.comment, su.name AS shipper_name, du.name AS driver_name,
                pz.name AS pickup_name, pz.name_ar AS pickup_name_ar,
                dz.name AS dropoff_name, dz.name_ar AS dropoff_name_ar,
                (SELECT e.payload FROM job_events e
                  WHERE e.job_id = j.id AND e.type = 'dispute_settlement'
                  ORDER BY e.at DESC LIMIT 1) AS settlement
         FROM jobs j
         LEFT JOIN ratings r ON r.job_id = j.id
         LEFT JOIN users su ON su.id = j.shipper_id
         LEFT JOIN users du ON du.id = j.driver_id
         LEFT JOIN zones pz ON pz.id = j.pickup_zone_id
         LEFT JOIN zones dz ON dz.id = j.dropoff_zone_id
         WHERE (j.dispute_flagged = 1 OR j.status = 'disputed')${page.sql}
         ORDER BY (j.resolved_at IS NULL) DESC, j.created_at DESC, j.id DESC LIMIT ?`,
      )
      .all(...page.params, limit + 1) as any[];
    const pageRows = rows.slice(0, limit);
    return {
      disputes: pageRows.map((r) => ({
        jobId: r.id,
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
        createdAt: r.created_at,
      })),
      nextCursor:
        rows.length > limit
          ? encodeCursor(pageRows[pageRows.length - 1].created_at, pageRows[pageRows.length - 1].id)
          : null,
    };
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
    const filter =
      status === 'open'
        ? " AND p.status IN ('requested','processing')"
        : status === 'all'
          ? ''
          : ' AND p.status = ?';
    const params = status === 'open' || status === 'all' ? [] : [status];
    const rows = db
      .prepare(
        `SELECT p.*, u.name AS driver_name, u.phone AS driver_phone
           FROM payout_requests p JOIN users u ON u.id = p.driver_id
          WHERE 1 = 1${filter}
          ORDER BY p.requested_at ASC
          LIMIT 200`,
      )
      .all(...params) as any[];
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
      openTotal: (
        db
          .prepare(
            "SELECT COALESCE(SUM(amount),0) AS n FROM payout_requests WHERE status IN ('requested','processing')",
          )
          .get() as { n: number }
      ).n,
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
      .prepare("SELECT count(*) AS n FROM kyc_submissions WHERE status = 'submitted'")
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
    const claims = remittanceClaims(db, status as 'pending' | 'confirmed' | 'rejected' | 'all');
    return {
      claims,
      pendingTotal: claims.filter((c) => c.status === 'pending').reduce((s, c) => s + c.amount, 0),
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
