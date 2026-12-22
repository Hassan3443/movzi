import fs from 'node:fs';
import path from 'node:path';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { DB } from '../db/index.js';
import { config } from '../config.js';
import { ApiError, conflict, forbidden, notFound } from '../lib/errors.js';
import { newId } from '../lib/ids.js';
import { nowIso } from '../lib/time.js';
import { parse, zNum } from '../lib/validate.js';
import { filesFor, readMultipart } from '../lib/multipart.js';
import { makeAuth } from '../lib/auth.js';
import { applyTransition, loadJob, recordEvent, serializeJob } from '../domain/jobs.js';
import { validateProof } from '../domain/pod.js';
import { findZone } from '../domain/zones.js';
import { metresFromZone } from '../domain/distance.js';
import { writeJobLedger } from '../domain/ledger.js';
import { cashFor } from '../domain/cash.js';

const OtpBody = z.object({ code: z.string().min(4).max(6) });
const RatingBody = z.object({
  stars: zNum(z.number().int().min(1).max(5)),
  tags: z.array(z.string().max(40)).max(8).default([]),
  comment: z.string().max(600).optional(),
});

const ON_TIME_GRACE_MINUTES = 60;
/**
 * Why the phone could not take the picture. A closed set the app observes, never
 * a menu the driver picks: if he can choose his reason it is a free skip, and the
 * value of the field is knowing which devices fail in the field.
 */
const WAIVER_REASONS = ['no_camera', 'permission_denied', 'capture_failed'] as const;
type WaiverReason = (typeof WAIVER_REASONS)[number];

/** Wrong receiver codes allowed per job before the code is locked. */
const OTP_MAX_ATTEMPTS = 5;
/** How long an offline-captured proof may sit in the device queue and still replay. */
const GRACE_MS = 2 * 60 * 60 * 1000;

export function registerPodRoutes(app: FastifyInstance, db: DB, auth: ReturnType<typeof makeAuth>) {
  app.post('/jobs/:id/pod/otp', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(OtpBody, req.body);
    let job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    if (job.driver_id !== req.user!.id) throw forbidden('Only the assigned driver can verify delivery');
    if (job.pod_otp_verified_at) return { ok: true, verifiedAt: job.pod_otp_verified_at };
    if (!['at_dropoff', 'in_transit'].includes(job.status)) {
      throw conflict(
        `The receiver OTP can only be verified at the dropoff; this job is ${job.status}`,
        'illegal_transition',
      );
    }
    // One point where verification starts (audit page 9): the arrival. A driver whose
    // status ping never landed - the app's advance is a network call - can still be at
    // the door with the code in his hand, so the server records the arrival itself
    // before it checks the code, and the job the customer reads is at_dropoff from
    // then on. The old code verified in transit and left the state behind, so the
    // state machine and the route disagreed about when the code exists at all.
    if (job.status === 'in_transit') {
      const arrived = applyTransition(db, job, 'at_dropoff', 'system', {
        type: 'at_dropoff_recorded',
        payload: { reason: 'the receiver code was verified at the door before the status ping arrived' },
      });
      job = arrived;
    }
    const failed = db
      .prepare("SELECT count(*) AS n FROM job_events WHERE job_id = ? AND type = 'pod_otp_failed'")
      .get(job.id) as { n: number };
    if (failed.n >= OTP_MAX_ATTEMPTS) {
      throw new ApiError(
        429,
        'pod_otp_locked',
        'Too many wrong codes for this delivery. Contact MOVZI support to unlock it.',
      );
    }
    if (body.code.trim() !== job.pod_otp) {
      recordEvent(db, {
        jobId: job.id,
        type: 'pod_otp_failed',
        actorId: req.user!.id,
        actorRole: 'driver',
        payload: { attempt: 'wrong code' },
      });
      throw new ApiError(
        422,
        'pod_otp',
        'Wrong receiver OTP. Ask the receiver for the 4-digit code shown in their app.',
      );
    }
    const at = nowIso();
    db.prepare('UPDATE jobs SET pod_otp_verified_at = ?, updated_at = ? WHERE id = ?').run(at, at, job.id);
    recordEvent(db, {
      jobId: job.id,
      type: 'pod_otp_verified',
      actorId: req.user!.id,
      actorRole: 'driver',
      at,
    });
    return { ok: true, verifiedAt: at };
  });

  /**
   * The goods as they were at pickup: the baseline a damage claim is judged against.
   * Captured before loading, so the proof of delivery does not have to ask for it at the
   * door, where it would prove nothing.
   */
  app.post('/jobs/:id/condition', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const { id } = req.params as { id: string };
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    if (job.driver_id !== req.user!.id) {
      throw forbidden('Only the assigned driver can capture the pickup condition');
    }
    const body = await readMultipart(req);
    const captureRaw = body.fields.capturedAt;
    const capturedAt = captureRaw ? new Date(captureRaw) : new Date();
    if (Number.isNaN(capturedAt.getTime())) {
      throw new ApiError(400, 'validation_error', 'capturedAt: must be an ISO-8601 timestamp');
    }
    const existing = db
      .prepare('SELECT photos FROM job_conditions WHERE job_id = ?')
      .get(job.id) as { photos: string } | undefined;
    const hasBaseline = Boolean(existing && (JSON.parse(existing.photos) as string[]).length);
    const atPickup = ['at_pickup', 'loaded'].includes(job.status);
    // A device with no signal queues the capture, so a replay gets the same grace as the
    // proof of delivery.
    const replayed = job.status === 'in_transit';
    // Recovery: a job that reached the dropoff with no baseline cannot be delivered, and
    // this endpoint used to refuse the capture there, which left it stranded. The driver
    // can still photograph the goods at the door; the event says the capture was late.
    const recovery = job.status === 'at_dropoff' && !hasBaseline;
    if (!atPickup && !replayed && !recovery) {
      throw conflict(
        `Condition photos are captured at pickup; this job is ${job.status}`,
        'illegal_transition',
      );
    }
    if ((replayed || recovery) && Math.abs(Date.now() - capturedAt.getTime()) > GRACE_MS) {
      throw conflict(
        `Condition photos arrived more than ${GRACE_MS / 3_600_000} hours after they were captured; they cannot be attached to this job.`,
        'pod_stale',
      );
    }
    const photos = filesFor(body, 'photos');
    const lat = Number(body.fields.lat ?? NaN);
    const lng = Number(body.fields.lng ?? NaN);
    const pickupZone = findZone(job.pickup_zone_id);
    if (!pickupZone) throw notFound('Pickup zone not found');
    const distanceM =
      Number.isFinite(lat) && Number.isFinite(lng)
        ? Math.round(metresFromZone({ lat, lng }, pickupZone))
        : null;

    const reject = (reason: string, detail: Record<string, unknown> = {}) => {
      recordEvent(db, {
        jobId: job.id,
        type: 'condition_rejected',
        actorId: req.user!.id,
        actorRole: 'driver',
        payload: { reason, ...detail },
      });
      throw new ApiError(422, 'pod_condition', reason);
    };
    if (!photos.length) {
      reject('At least one photo of the goods at pickup is required (1 to 4 photos).');
    }
    if (photos.length > 4) {
      reject(`Too many photos (${photos.length}). Upload between 1 and 4.`);
    }
    if (distanceM === null) {
      reject('Pickup location is missing: send lat and lng with the photos.');
    }
    // The geofence is a pickup check. A recovery capture happens at the dropoff, where the
    // driver cannot be inside the pickup zone; the distance is recorded so ops can see it.
    if (!recovery && distanceM! > config.podGeofenceMeters) {
      reject(
        `Pickup is ${distanceM} m from the ${pickupZone.name} pickup zone; the limit is ${config.podGeofenceMeters} m.`,
        { distanceM },
      );
    }

    fs.mkdirSync(config.uploadsDir, { recursive: true });
    const photoUrls: string[] = [];
    for (const photo of photos) {
      const photoId = newId('cnd');
      const ext = photo.mime.includes('png') ? 'png' : 'jpg';
      fs.writeFileSync(path.join(config.uploadsDir, `${photoId}.${ext}`), photo.buffer);
      photoUrls.push(`/uploads/${photoId}.${ext}`);
    }
    const at = nowIso();
    db.prepare(
      `INSERT INTO job_conditions (job_id, driver_id, photos, lat, lng, distance_m, captured_at, created_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)
       ON CONFLICT(job_id) DO UPDATE SET
         driver_id = excluded.driver_id, photos = excluded.photos, lat = excluded.lat,
         lng = excluded.lng, distance_m = excluded.distance_m,
         captured_at = excluded.captured_at, created_at = excluded.created_at`,
    ).run(job.id, req.user!.id, JSON.stringify(photoUrls), lat, lng, distanceM!, capturedAt.toISOString(), at);
    recordEvent(db, {
      jobId: job.id,
      type: recovery ? 'condition_captured_late' : 'condition_captured',
      actorId: req.user!.id,
      actorRole: 'driver',
      payload: {
        photos: photoUrls.length,
        distanceM,
        ...(recovery
          ? {
              late: true,
              reason: 'captured at the dropoff: the job had no pickup baseline and could not be delivered',
            }
          : {}),
      },
      at,
    });
    return {
      jobId: job.id,
      photos: photoUrls,
      lat,
      lng,
      distanceM,
      capturedAt: capturedAt.toISOString(),
      createdAt: at,
    };
  });

  app.post('/jobs/:id/pod', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const { id } = req.params as { id: string };
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    if (job.driver_id !== req.user!.id) throw forbidden('Only the assigned driver can submit proof');
    const body = await readMultipart(req);
    const captureRaw = body.fields.capturedAt;
    const capturedAt = captureRaw ? new Date(captureRaw) : new Date();
    if (Number.isNaN(capturedAt.getTime())) {
      throw new ApiError(400, 'validation_error', 'capturedAt: must be an ISO-8601 timestamp');
    }
    // The driver's device queues the proof when it has no signal, so the proof can arrive
    // before the last status ping. Accept it up to GRACE_MS after capture, and replay the
    // at_dropoff edge the ping never delivered.
    const replayed = job.status === 'in_transit';
    if (!['at_dropoff', 'in_transit'].includes(job.status)) {
      throw conflict(
        `Proof of delivery is captured at the dropoff; this job is ${job.status}`,
        'illegal_transition',
      );
    }
    // The grace window bounds how old a queued capture may be, whichever status the job
    // is in: once the arrival is recorded at the door (see the OTP route) a proof can
    // arrive "after arrival" and still be a three-hour-old queue entry.
    if (Math.abs(Date.now() - capturedAt.getTime()) > GRACE_MS) {
      throw conflict(
        `Proof arrived more than ${GRACE_MS / 3_600_000} hours after it was captured; it cannot be replayed onto this job.`,
        'pod_stale',
      );
    }
    const photos = filesFor(body, 'photos');
    // A delivery with no photo is a waiver the driver confirmed, and the job
    // records why the phone could not take one. The customer sees the same
    // waiver: a proof that can be skipped silently is worse than no proof.
    const photosWaived = body.fields.waivedPhotos === 'true';
    const rawWaiverReason = String(body.fields.waiverReason ?? '');
    if (photosWaived && !WAIVER_REASONS.includes(rawWaiverReason as WaiverReason)) {
      throw new ApiError(
        400,
        'validation_error',
        `waiverReason: must be one of ${WAIVER_REASONS.join(', ')} - the app records what it observed, the driver does not choose it.`,
      );
    }
    const waiverReason = photosWaived ? (rawWaiverReason as WaiverReason) : null;
    const lateConditionPhotos = filesFor(body, 'conditionPhotos');
    if (lateConditionPhotos.length) {
      throw new ApiError(
        422,
        'pod_condition',
        'Condition photos are captured at pickup, not at the door: send them to POST /jobs/{id}/condition before loading.',
      );
    }
    const baseline = db.prepare('SELECT photos FROM job_conditions WHERE job_id = ?').get(job.id) as
      | { photos: string }
      | undefined;
    const baselinePhotos: string[] = baseline ? (JSON.parse(baseline.photos) as string[]) : [];
    const signatureFile = filesFor(body, 'signature')[0];
    const signatureField = body.fields.signature ?? body.fields.signatureData;
    const query = req.query as Record<string, string | undefined>;
    const lat = Number(body.fields.lat ?? query.lat ?? NaN);
    const lng = Number(body.fields.lng ?? query.lng ?? NaN);
    const dropoffZone = findZone(job.dropoff_zone_id);
    if (!dropoffZone) throw notFound('Dropoff zone not found');

    const signatureValue = signatureFile
      ? signatureFile.buffer.toString('base64')
      : signatureField;

    const check = validateProof({
      otpVerified: Boolean(job.pod_otp_verified_at),
      photoCount: photos.length,
      // The baseline comes from the pickup capture, never from this request.
      conditionPhotoCount: baselinePhotos.length,
      photosWaived,
      signature: signatureValue,
      point: { lat, lng },
      dropoffZone,
      geofenceMeters: config.podGeofenceMeters,
    });

    if (!check.ok) {
      recordEvent(db, {
        jobId: job.id,
        type: 'pod_rejected',
        actorId: req.user!.id,
        actorRole: 'driver',
        payload: { check: check.code, reason: check.reason, distanceM: check.distanceM },
      });
      throw new ApiError(422, check.code, check.reason);
    }

    if (photosWaived) {
      recordEvent(db, {
        jobId: job.id,
        type: 'pod_photos_waived',
        actorId: req.user!.id,
        actorRole: 'driver',
        payload: { reason: waiverReason, distanceM: check.distanceM },
      });
    }

    fs.mkdirSync(config.uploadsDir, { recursive: true });
    const photoUrls: string[] = [];
    for (const photo of photos) {
      const photoId = newId('pod');
      const ext = photo.mime.includes('png') ? 'png' : 'jpg';
      fs.writeFileSync(path.join(config.uploadsDir, `${photoId}.${ext}`), photo.buffer);
      photoUrls.push(`/uploads/${photoId}.${ext}`);
    }
    const signatureId = newId('sig');
    const signatureBuf = signatureFile
      ? signatureFile.buffer
      : Buffer.from(String(signatureValue).replace(/^data:image\/png;base64,/, ''), 'base64');
    fs.writeFileSync(path.join(config.uploadsDir, `${signatureId}.png`), signatureBuf);

    const proofId = newId('prf');
    const at = nowIso();
    const scheduledMs = Date.parse(job.scheduled_at);
    const onTime = Date.parse(at) <= scheduledMs + ON_TIME_GRACE_MINUTES * 60_000;

    // Everything above this line was decided from a row read before the upload finished.
    // Multipart bodies take time, and in that time ops can cancel the job, reassign it, or
    // approve an adjustment. The completion reads the job again inside the transaction and
    // refuses if any of those changed: a cancelled job must not be delivered and paid, and
    // the payout must be the money as it stands now, not as it stood before the upload.
    const commit = db.transaction(() => {
      const fresh = loadJob(db, job.id);
      if (!fresh) throw notFound('Job not found');
      if (fresh.driver_id !== req.user!.id) {
        throw forbidden('This job is no longer assigned to you');
      }
      if (!fresh.pod_otp_verified_at) {
        throw new ApiError(
          422,
          'pod_otp',
          'The receiver code has not been verified for this job. Verify it before submitting proof.',
        );
      }
      if (!['at_dropoff', 'in_transit'].includes(fresh.status)) {
        throw conflict(
          `Proof of delivery is captured at the dropoff; this job is now ${fresh.status}`,
          'illegal_transition',
        );
      }

      db.prepare(
        `INSERT INTO proofs (id, job_id, photos, condition_photos, captured_at, signature_path, lat, lng, distance_m, otp_verified, created_at, accepted_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?)`,
      ).run(
        proofId,
        fresh.id,
        JSON.stringify(photoUrls),
        JSON.stringify(baselinePhotos),
        capturedAt.toISOString(),
        `/uploads/${signatureId}.png`,
        lat,
        lng,
        check.distanceM,
        at,
        at,
      );

      let current = fresh;
      if (fresh.status === 'in_transit') {
        current = applyTransition(db, fresh, 'at_dropoff', 'system', {
          type: 'at_dropoff_replayed',
          payload: { capturedAt: capturedAt.toISOString(), reason: 'proof queued offline arrived first' },
          at,
        });
      }
      let updated = applyTransition(db, current, 'delivered', 'driver', {
        actorId: req.user!.id,
        type: 'delivered',
        payload: { proofId, distanceM: check.distanceM },
        at,
      });
      db.prepare('UPDATE jobs SET on_time = ? WHERE id = ?').run(onTime ? 1 : 0, fresh.id);

      // Delivering the goods and taking the cash are two facts (decision 2). A cash job
      // is not finished on the delivery alone: the driver has either confirmed what they
      // collected, or recorded an exception ops can settle. Both are refused here rather
      // than assumed, so no completion silently claims money that was never taken.
      const collection = fresh.payment_method === 'cod' ? cashFor(db, fresh.id) : null;
      if (fresh.payment_method === 'cod' && !collection) {
        throw conflict(
          'This is a cash job and the collection has not been recorded. Confirm the amount collected or report what happened at the door before completing the delivery.',
          'cash_collection_required',
        );
      }
      if (collection && (collection.status !== 'collected' || collection.amount !== fresh.price_total)) {
        // Keep proof, but never treat an exception as a full cash payout.
        const reason = 'Cash collection requires review: ' + collection.status;
        db.prepare(`UPDATE jobs SET dispute_flagged=1, dispute_reason=?, dispute_photos='[]',
          dispute_raised_by=?, dispute_raised_at=? WHERE id=?`).run(reason, fresh.driver_id, at, fresh.id);
        return applyTransition(db, loadJob(db, fresh.id)!, 'disputed', 'system', {
          type: 'dispute_raised', at,
          payload: { category: 'cash_exception', reason, proofId, ledgerHeld: true },
        });
      }
      // The move stops at delivered. The customer's confirmation completes it, and ops
      // can close it for a customer who never answers; the money is settled here either
      // way, because the driver's earnings do not wait for a confirmation.
      writeJobLedger(db, {
        id: fresh.id,
        driver_id: fresh.driver_id!,
        price_total: fresh.price_total,
        commission: fresh.commission,
        driver_payout: fresh.driver_payout,
        payment_method: fresh.payment_method,
        completed_at: at,
      });
      return updated;
    });

    const updated = commit();

    const proof = db.prepare('SELECT * FROM proofs WHERE id = ?').get(proofId) as any;
    return {
      id: proof.id,
      jobId: job.id,
      photos: JSON.parse(proof.photos),
      conditionPhotos: JSON.parse(proof.condition_photos || '[]'),
      capturedAt: proof.captured_at,
      signatureUrl: proof.signature_path,
      lat: proof.lat,
      lng: proof.lng,
      distanceM: proof.distance_m,
      otpVerified: Boolean(proof.otp_verified),
      createdAt: proof.created_at,
      acceptedAt: proof.accepted_at,
      job: serializeJob(db, updated, req.user!, { events: true, otp: false }),
    };
  });

  app.post('/jobs/:id/rating', { preHandler: [auth.requireRole('shipper')] }, async (req) => {
    const { id } = req.params as { id: string };
    const body = parse(RatingBody, req.body);
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    if (job.organization_id || job.shipper_id !== req.user!.id) throw forbidden('This job belongs to another shipper');
    if (job.status !== 'completed') {
      throw conflict(`Only a completed job can be rated; this job is ${job.status}`, 'illegal_transition');
    }
    const existing = db.prepare('SELECT id FROM ratings WHERE job_id = ?').get(job.id);
    if (existing) throw conflict('This job has already been rated');

    const ratingId = newId('rat');
    const at = nowIso();
    const tx = db.transaction(() => {
      db.prepare(
        `INSERT INTO ratings (id, job_id, shipper_id, driver_id, stars, tags, comment, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
      ).run(
        ratingId,
        job.id,
        job.shipper_id,
        job.driver_id,
        body.stars,
        JSON.stringify(body.tags),
        body.comment ?? null,
        at,
      );
      db.prepare(
        'UPDATE drivers SET rating_sum = rating_sum + ?, rating_count = rating_count + 1 WHERE user_id = ?',
      ).run(body.stars, job.driver_id);
      if (body.stars < 3) {
        db.prepare(
          'UPDATE jobs SET dispute_flagged = 1, dispute_reason = ? WHERE id = ?',
        ).run(`Rated ${body.stars}/5 by the shipper${body.comment ? `: ${body.comment}` : ''}`, job.id);
        recordEvent(db, {
          jobId: job.id,
          type: 'flagged_low_rating',
          actorId: req.user!.id,
          actorRole: 'shipper',
          payload: { stars: body.stars },
          at,
        });
      }
    });
    tx();

    const driverRow = db
      .prepare('SELECT rating_sum, rating_count FROM drivers WHERE user_id = ?')
      .get(job.driver_id) as { rating_sum: number; rating_count: number };
    return {
      id: ratingId,
      jobId: job.id,
      stars: body.stars,
      tags: body.tags,
      comment: body.comment ?? null,
      createdAt: at,
      flaggedForOps: body.stars < 3,
      driverRating: Math.round((driverRow.rating_sum / driverRow.rating_count) * 10) / 10,
      driverRatingCount: driverRow.rating_count,
    };
  });
}
