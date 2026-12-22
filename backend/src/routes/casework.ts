import fs from 'node:fs';
import path from 'node:path';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { DB } from '../db/index.js';
import { config } from '../config.js';
import { badRequest, conflict, forbidden, notFound } from '../lib/errors.js';
import { parse } from '../lib/validate.js';
import { newId } from '../lib/ids.js';
import { nowIso } from '../lib/time.js';
import { makeAuth } from '../lib/auth.js';
import { filesFor, readMultipart } from '../lib/multipart.js';
import { loadJob, recordEvent } from '../domain/jobs.js';
import {
  addNote,
  answerInfoRequest,
  assignCase,
  assignmentHistory,
  assignmentOf,
  infoRequestHistory,
  notesFor,
  notificationsFor,
  notify,
  openInfoRequest,
  referenceOf,
  releaseCase,
  requestInfo,
  type CaseType,
} from '../domain/casework.js';
import { ensureReference } from '../domain/references.js';

/**
 * Case work (decisions 7 and 9): who holds a case, what ops asked the customer, and what
 * the customer answered.
 *
 * The rules that matter here are the ones a demo would paper over:
 * - a case has at most one holder, and every change is on the record;
 * - a request for information is answered once, and the answer lands on the same
 *   complaint instead of opening a second one;
 * - internal notes never travel to the customer's screen.
 */

const CASE_TYPES = ['complaint', 'kyc', 'return', 'appeal'] as const;
const AssignBody = z.object({
  // Omit to take the case yourself: the common case is a reviewer picking up their own
  // work, and asking them to send their own id back is a way to get it wrong.
  reviewerId: z.string().min(1).optional(),
  note: z.string().max(300).optional(),
});
const ReleaseBody = z.object({ note: z.string().max(300).optional() });
const RequestInfoBody = z.object({ body: z.string().min(5).max(800) });
const NoteBody = z.object({
  body: z.string().min(2).max(1000),
  visibleToCustomer: z.boolean().default(false),
});

function caseParam(raw: string): CaseType {
  if (!CASE_TYPES.includes(raw as CaseType)) throw badRequest(`caseType: one of ${CASE_TYPES.join(', ')}`);
  return raw as CaseType;
}

/** The ops users a case can be handed to. Names only: a customer never sees this. */
export function reviewers(db: DB) {
  return (
    db.prepare("SELECT id, name FROM users WHERE role IN ('ops','admin') AND closed_at IS NULL ORDER BY name").all() as Array<{
      id: string;
      name: string;
    }>
  ).map((r) => ({ id: r.id, name: r.name }));
}

export function registerCaseworkRoutes(app: FastifyInstance, db: DB, auth: ReturnType<typeof makeAuth>) {
  // ---- assignment ---------------------------------------------------------

  app.get('/ops/reviewers', { preHandler: [auth.requireRole('ops', 'admin')] }, async () => ({
    reviewers: reviewers(db),
  }));

  app.post(
    '/ops/cases/:caseType/:caseId/assign',
    { preHandler: [auth.requireRole('ops', 'admin')] },
    async (req) => {
      const { caseType, caseId } = req.params as { caseType: string; caseId: string };
      const type = caseParam(caseType);
      const body = parse(AssignBody, req.body ?? {});
      const reviewerId = body.reviewerId ?? req.user!.id;
      const reviewer = db.prepare("SELECT id, name, role FROM users WHERE id = ?").get(reviewerId) as
        | { id: string; name: string; role: string }
        | undefined;
      if (!reviewer) throw notFound('No such reviewer');
      if (!['ops', 'admin'].includes(reviewer.role)) {
        throw badRequest('A case can only be assigned to an operations reviewer');
      }
      const assignment = assignCase(db, { caseType: type, caseId, reviewerId, actorId: req.user!.id, note: body.note });
      return { assignment, history: assignmentHistory(db, type, caseId) };
    },
  );

  app.post(
    '/ops/cases/:caseType/:caseId/release',
    { preHandler: [auth.requireRole('ops', 'admin')] },
    async (req) => {
      const { caseType, caseId } = req.params as { caseType: string; caseId: string };
      const type = caseParam(caseType);
      const body = parse(ReleaseBody, req.body ?? {});
      const current = assignmentOf(db, type, caseId);
      // Releasing someone else's case is a reassignment, not a release: the person
      // holding it is the one who decides to put it down, unless ops hands it to
      // somebody else explicitly.
      if (current && current.reviewerId !== req.user!.id && req.user!.role !== 'admin') {
        throw forbidden('Only the reviewer holding this case, or an admin, can release it');
      }
      releaseCase(db, { caseType: type, caseId, actorId: req.user!.id, note: body.note });
      return { released: true, history: assignmentHistory(db, type, caseId) };
    },
  );

  app.get(
    '/ops/cases/:caseType/:caseId',
    { preHandler: [auth.requireRole('ops', 'admin')] },
    async (req) => {
      const { caseType, caseId } = req.params as { caseType: string; caseId: string };
      const type = caseParam(caseType);
      return {
        caseType: type,
        caseId,
        reference: referenceOf(db, type, caseId),
        assignment: assignmentOf(db, type, caseId),
        history: assignmentHistory(db, type, caseId),
        infoRequests: type === 'complaint' ? infoRequestHistory(db, caseId) : [],
        notes: notesFor(db, caseId, { includeInternal: true }),
      };
    },
  );

  // ---- asking the customer for more information ---------------------------

  app.post(
    '/ops/disputes/:id/request-info',
    { preHandler: [auth.requireRole('ops', 'admin')] },
    async (req) => {
      const { id } = req.params as { id: string };
      const body = parse(RequestInfoBody, req.body);
      const job = loadJob(db, id);
      if (!job) throw notFound('Complaint not found');
      if (!job.dispute_flagged && job.status !== 'disputed') {
        throw conflict('This move has no complaint to ask about');
      }
      if (job.resolved_at) throw conflict('This complaint is already decided');
      const existing = openInfoRequest(db, id);
      if (existing) {
        throw conflict('There is already an open request on this complaint', 'info_request_open');
      }
      const reference = ensureReference(db, 'complaint', id);
      const request = requestInfo(db, { jobId: id, body: body.body, actorId: req.user!.id });
      recordEvent(db, {
        jobId: id,
        type: 'dispute_info_requested',
        actorId: req.user!.id,
        actorRole: req.user!.role,
        payload: { requestId: request.id, body: body.body },
      });
      // The customer hears about it in the app: there is no push channel in this build,
      // so the notice is a row his complaints screen reads.
      notify(db, {
        userId: job.shipper_id,
        kind: 'complaint_info_requested',
        body: body.body,
        caseType: 'complaint',
        caseId: id,
        reference,
      });
      return { request, reference, assignment: assignmentOf(db, 'complaint', id) };
    },
  );

  app.post(
    '/ops/disputes/:id/notes',
    { preHandler: [auth.requireRole('ops', 'admin')] },
    async (req) => {
      const { id } = req.params as { id: string };
      const body = parse(NoteBody, req.body);
      const job = loadJob(db, id);
      if (!job) throw notFound('Complaint not found');
      const note = addNote(db, {
        jobId: id,
        authorId: req.user!.id,
        body: body.body,
        visibleToCustomer: body.visibleToCustomer,
      });
      if (body.visibleToCustomer) {
        notify(db, {
          userId: job.shipper_id,
          kind: 'complaint_note',
          body: body.body,
          caseType: 'complaint',
          caseId: id,
          reference: ensureReference(db, 'complaint', id),
        });
      }
      return { note };
    },
  );

  // ---- the customer's answer ----------------------------------------------

  app.post('/complaints/:id/info', { preHandler: [auth.requireRole('shipper')] }, async (req) => {
    const { id } = req.params as { id: string };
    const job = loadJob(db, id);
    // A move that is not this caller's complaint answers exactly like one that does not
    // exist: the route must not become a way to ask which ids are real.
    if (!job || job.shipper_id !== req.user!.id || (!job.dispute_flagged && job.status !== 'disputed')) {
      throw notFound('Complaint not found');
    }
    const request = openInfoRequest(db, id);
    if (!request) {
      throw conflict('Nothing is being asked on this complaint right now', 'no_info_request');
    }

    const body = await readMultipart(req);
    const text = (body.fields.body ?? '').trim();
    if (text.length < 2) throw badRequest('Say what ops asked for (at least 2 characters)');
    if (text.length > 1500) throw badRequest('Keep the answer under 1500 characters');
    const photos = filesFor(body, 'photos');
    if (photos.length > 4) throw badRequest(`Too many photos (${photos.length}). Attach up to 4.`);

    const urls: string[] = [];
    if (photos.length) {
      fs.mkdirSync(config.uploadsDir, { recursive: true });
      for (const photo of photos) {
        const photoId = newId('cinf');
        const ext = photo.mime.includes('png') ? 'png' : 'jpg';
        fs.writeFileSync(path.join(config.uploadsDir, `${photoId}.${ext}`), photo.buffer);
        urls.push(`/uploads/${photoId}.${ext}`);
      }
    }

    let answered;
    try {
      answered = answerInfoRequest(db, {
        requestId: request.id,
        jobId: id,
        authorId: req.user!.id,
        body: text,
        photos: urls,
      });
    } catch (err) {
      // Two taps on the same button: the first one answered it, the second is told so
      // rather than writing a second reply onto the same question.
      if ((err as Error).message === 'request_already_answered') {
        throw conflict('This request was already answered', 'info_already_answered');
      }
      throw err;
    }

    recordEvent(db, {
      jobId: id,
      type: 'dispute_info_replied',
      actorId: req.user!.id,
      actorRole: 'shipper',
      payload: { requestId: request.id, photos: urls.length },
    });
    // The case goes back into the queue it came from: the holder if there is one, and
    // the desk generally, which is what the queue reads.
    const holder = assignmentOf(db, 'complaint', id);
    if (holder) {
      notify(db, {
        userId: holder.reviewerId,
        kind: 'complaint_info_answered',
        body: text.slice(0, 200),
        caseType: 'complaint',
        caseId: id,
        reference: ensureReference(db, 'complaint', id),
      });
    }
    return {
      request: answered,
      reference: ensureReference(db, 'complaint', id),
      message: 'info_answered',
      at: nowIso(),
    };
  });

  // ---- notices ------------------------------------------------------------

  app.get('/notifications', async (req) => notificationsFor(db, req.user!.id));

  app.post('/notifications/:id/read', async (req) => {
    const { id } = req.params as { id: string };
    const row = db.prepare('SELECT user_id FROM app_notifications WHERE id = ?').get(id) as
      | { user_id: string }
      | undefined;
    if (!row || row.user_id !== req.user!.id) throw notFound('Notification not found');
    db.prepare('UPDATE app_notifications SET read_at = COALESCE(read_at, ?) WHERE id = ?').run(nowIso(), id);
    return notificationsFor(db, req.user!.id);
  });
}
