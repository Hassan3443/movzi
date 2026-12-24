import fs from 'node:fs';
import path from 'node:path';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { DB } from '../db/index.js';
import { config } from '../config.js';
import { ApiError, badRequest, conflict, forbidden, notFound } from '../lib/errors.js';
import { newId } from '../lib/ids.js';
import { nowIso } from '../lib/time.js';
import { IsoDate, parse, zBool, zNum } from '../lib/validate.js';
import { filesFor, readMultipart } from '../lib/multipart.js';
import { isValidPlate, normalisePlate } from '../domain/plates.js';
import { makeAuth } from '../lib/auth.js';
import { driverProfileJson } from '../domain/drivers.js';
import {
  commissionOwedFor,
  pendingRemittanceFor,
  pendingRemittancesFor,
  requestRemittance,
  walletFor,
} from '../domain/ledger.js';
import { getVehicle, VEHICLE_CODES, type VehicleCode } from '../domain/vehicles.js';
import { driverAreasJson, setDriverAreas } from '../domain/areas.js';
import { cashFor, cashJson, confirmCash, CASH_STATUSES, type CashStatus } from '../domain/cash.js';
import { loadJob, serializeJob } from '../domain/jobs.js';

const ProfilePatch = z.object({
  vehicleCode: z.enum(VEHICLE_CODES).optional(),
  plate: z.string().min(3).max(20).optional(),
  photoId: z.string().optional(),
});

const RemittanceBody = z.object({
  amount: zNum(z.number().int().positive().max(1_000_000)),
  method: z.enum(['cash', 'wallet', 'bank']).optional(),
  reference: z.string().max(80).optional(),
  note: z.string().max(200).optional(),
});

const PayoutBody = z.object({
  channel: z.enum(['instapay', 'wallet', 'bank']),
  // An InstaPay handle, a wallet number or a bank account: the shape is the driver's,
  // and ops checks it against the destination before typing a transfer.
  destination: z.string().min(4).max(120),
});

/// The payout terms, in one place. Hassan set these provisionally and they will
/// move; nothing below should need editing when they do.
export const PAYOUT_TERMS = {
  minAmount: 100,
  fee: 0,
  settlement: 'next_business_day',
  /**
   * The three destinations Hassan approved (19 Dec 2026). Ops executes the transfer by
   * hand and records its reference; that is what closes the reservation and moves the
   * money out of the wallet.
   */
  channels: ['instapay', 'wallet', 'bank'] as const,
  enabled: true,
};

const AreasBody = z.object({
  all: zBool().optional(),
  zoneIds: z.array(z.string().min(1)).max(40).optional(),
});

const CashBody = z.object({
  status: z.enum(CASH_STATUSES),
  collectedAmount: z.number().int().positive().optional(),
  note: z.string().max(300).optional(),
  // The key the phone sends with a queued confirmation, so a retry after a lost reply
  // is the same confirmation and not a second one.
  key: z.string().min(6).max(80).optional(),
});

const AvailabilityBody = z.object({
  available: zBool(),
  zoneId: z.string().min(1).optional(),
});

function saveUpload(file: { buffer: Buffer; mime: string }, prefix: string): string {
  fs.mkdirSync(config.uploadsDir, { recursive: true });
  const id = newId(prefix);
  const ext = file.mime.includes('png') ? 'png' : file.mime.includes('pdf') ? 'pdf' : 'jpg';
  fs.writeFileSync(path.join(config.uploadsDir, `${id}.${ext}`), file.buffer);
  return `/uploads/${id}.${ext}`;
}

export function registerDriverRoutes(app: FastifyInstance, db: DB, auth: ReturnType<typeof makeAuth>) {
  app.get('/driver/profile', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const profile = driverProfileJson(db, req.user!.id);
    if (!profile) throw notFound('No driver profile for this account');
    const wallet = walletFor(db, req.user!.id);
    const zone = profile.zoneId
      ? (db.prepare('SELECT id, name, name_ar, city FROM zones WHERE id = ?').get(profile.zoneId) as
          | { id: string; name: string; name_ar: string; city: string }
          | undefined)
      : undefined;
    return {
      user: req.user,
      driverProfile: profile,
      zone: zone ? { id: zone.id, name: zone.name, nameAr: zone.name_ar, city: zone.city } : null,
      wallet: { balance: wallet.balance, pendingPayout: wallet.pendingPayout, commissionOwed: wallet.commissionOwed },
    };
  });

  app.patch('/driver/profile', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const body = parse(ProfilePatch, req.body);
    const current = db
      .prepare('SELECT kyc_status, vehicle_code, plate FROM drivers WHERE user_id = ?')
      .get(req.user!.id) as
      | { kyc_status: string; vehicle_code: string | null; plate: string | null }
      | undefined;
    if (!current) throw notFound('No driver profile for this account');

    const nextVehicle = body.vehicleCode ?? current.vehicle_code;
    const nextPlate = body.plate ? body.plate.toUpperCase() : current.plate;
    const changesVehicle = nextVehicle !== current.vehicle_code || nextPlate !== current.plate;
    // The KYC decision was made on this vehicle, this registration document and this
    // plate. Swapping either on an approved account would carry the approval onto a
    // vehicle nobody has seen, so the account goes back to needing KYC and stops being
    // offered work until ops have looked at the new papers.
    if (changesVehicle && current.kyc_status === 'submitted') {
      throw conflict('Wait for the current vehicle review before changing it.');
    }
    const needsReverification = changesVehicle && current.kyc_status === 'approved';

    const sets: string[] = [];
    const params: unknown[] = [];
    if (body.vehicleCode) {
      sets.push('vehicle_code = ?');
      params.push(body.vehicleCode);
    }
    if (body.plate) {
      sets.push('plate = ?');
      params.push(body.plate.toUpperCase());
    }
    if (needsReverification) {
      sets.push("kyc_status = 'pending_kyc'", 'kyc_reason = ?', 'available = 0');
      params.push(
        'Vehicle class or plate changed after approval. Submit KYC documents for the new vehicle.',
      );
    }
    if (sets.length) {
      params.push(req.user!.id);
      db.prepare(`UPDATE drivers SET ${sets.join(', ')} WHERE user_id = ?`).run(...params);
    }
    return {
      driverProfile: driverProfileJson(db, req.user!.id),
      reverificationRequired: needsReverification,
      ...(needsReverification
        ? {
            message:
              'Your vehicle changed, so your approval no longer covers it. Submit KYC documents for the new class or plate before taking jobs.',
          }
        : {}),
    };
  });

  app.post('/driver/kyc', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const body = await readMultipart(req);
    const vehicleCode = body.fields.vehicleCode;
    const plate = body.fields.plate;
    if (!vehicleCode || !VEHICLE_CODES.some((code) => code === vehicleCode)) {
      throw badRequest('vehicleCode: required, one of ' + VEHICLE_CODES.join(', '));
    }
    if (!plate || plate.trim().length < 3) throw badRequest('plate: required');
    if (!isValidPlate(plate)) {
      throw badRequest('plate: letters and digits, for example «س ط ع 1234»');
    }

    const last = db.prepare('SELECT status, documents FROM kyc_submissions WHERE driver_id=? ORDER BY submitted_at DESC, rowid DESC LIMIT 1')
      .get(req.user!.id) as {status:string; documents:string|null}|undefined;
    if (last?.status === 'submitted') throw conflict('Your documents are already under review.');
    const pick = (name: string) => filesFor(body, name)[0];
    const idFront = pick('idFront');
    const idBack = pick('idBack');
    const licence = pick('licence');
    const vehicleRegistration = pick('vehicleRegistration');
    const vehiclePhoto = pick('vehiclePhoto');

    // A retake sends only the paper that has to be redone. The rest are carried
    // over from the last submission, so a driver never re-uploads a document we
    // already accepted. `keepExisting` is what makes a missing file legal.
    const keepExisting = body.fields.keepExisting === 'true';
    const previous = keepExisting
      ? (db
          .prepare(
            `SELECT id_front, id_back, licence, vehicle_registration, vehicle_photo
             FROM kyc_submissions WHERE driver_id = ? ORDER BY submitted_at DESC, rowid DESC LIMIT 1`,
          )
          .get(req.user!.id) as
          | {
              id_front: string | null;
              id_back: string | null;
              licence: string | null;
              vehicle_registration: string | null;
              vehicle_photo: string | null;
            }
          | undefined)
      : undefined;

    const carry = {
      idFront: previous?.id_front ?? null,
      idBack: previous?.id_back ?? null,
      licence: previous?.licence ?? null,
      vehicleRegistration: previous?.vehicle_registration ?? null,
      vehiclePhoto: previous?.vehicle_photo ?? null,
    };

    const reviewed = JSON.parse(last?.documents ?? '{}') ?? {};
    const missing = [
      ['idFront', idFront, carry.idFront],
      ['idBack', idBack, carry.idBack],
      ['licence', licence, carry.licence],
      ['vehicleRegistration', vehicleRegistration, carry.vehicleRegistration],
      ['vehiclePhoto', vehiclePhoto, carry.vehiclePhoto],
    ]
      .filter(([key, file, kept]) => !file && (!kept ||
        (last?.status === 'rejected' && reviewed[String(key)]?.status !== 'approved')))
      .map(([n]) => n);
    if (missing.length) throw badRequest(`Missing KYC documents: ${missing.join(', ')}`);

    const urls = {
      idFront: idFront ? saveUpload(idFront, 'kyc') : carry.idFront!,
      idBack: idBack ? saveUpload(idBack, 'kyc') : carry.idBack!,
      licence: licence ? saveUpload(licence, 'kyc') : carry.licence!,
      vehicleRegistration: vehicleRegistration
        ? saveUpload(vehicleRegistration, 'kyc')
        : carry.vehicleRegistration!,
      vehiclePhoto: vehiclePhoto ? saveUpload(vehiclePhoto, 'kyc') : carry.vehiclePhoto!,
    };

    const submissionId = newId('kyc');
    const at = nowIso();
    const tx = db.transaction(() => {
      db.prepare(
        `INSERT INTO kyc_submissions (id, driver_id, vehicle_code, plate, id_front, id_back, licence,
           vehicle_registration, vehicle_photo, status, reason, submitted_at, reviewed_at, reviewed_by)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'submitted', NULL, ?, NULL, NULL)`,
      ).run(
        submissionId,
        req.user!.id,
        vehicleCode,
        normalisePlate(plate),
        urls.idFront,
        urls.idBack,
        urls.licence,
        urls.vehicleRegistration,
        urls.vehiclePhoto,
        at,
      );
      db.prepare(
        "UPDATE drivers SET kyc_status = 'submitted', available = 0, kyc_reason = NULL, vehicle_code = ?, plate = ? WHERE user_id = ?",
      ).run(vehicleCode, normalisePlate(plate), req.user!.id);
    });
    tx();

    return {
      submission: {
        id: submissionId,
        driverId: req.user!.id,
        vehicleCode,
        plate: plate.toUpperCase(),
        status: 'submitted',
        documents: urls,
        submittedAt: at,
      },
      driverProfile: driverProfileJson(db, req.user!.id),
    };
  });

  app.get('/driver/wallet', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const wallet = walletFor(db, req.user!.id);
    return {
      balance: wallet.balance,
      pendingPayout: wallet.pendingPayout,
      commissionOwed: wallet.commissionOwed,
      commissionCap: wallet.commissionCap,
      currency: config.currency,
      jobsCompleted: wallet.jobsCompleted,
      lifetimeEarnings: wallet.lifetimeEarnings,
      pendingRemittances: pendingRemittancesFor(db, req.user!.id).map((c) => ({
        id: c.id,
        amount: c.amount,
        method: c.method,
        reference: c.reference,
        createdAt: c.createdAt,
      })),
      entries: wallet.entries,
    };
  });

  /**
   * The driver reports commission they paid back. This is a claim, not a settlement:
   * nothing in the ledger moves until ops confirms the money arrived, so a driver
   * cannot clear their own debt by typing a number. Allowed at any balance, including
   * over the cap: paying is the way out of the cap, not a privilege of being under it.
   */
  app.post('/driver/remittance', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const body = parse(RemittanceBody, req.body);
    const owed = commissionOwedFor(db, req.user!.id);
    if (owed <= 0) throw conflict('There is no commission owed on this account');
    const open = pendingRemittanceFor(db, req.user!.id);
    if (open) {
      throw conflict(
        `You already have a ${open.amount} EGP remittance waiting for MOVZI to confirm it (reference ${open.reference}).`,
      );
    }
    const amount = Math.min(body.amount, owed);
    const claim = requestRemittance(db, {
      driverId: req.user!.id,
      amount,
      method: body.method ?? 'cash',
      reference: body.reference ?? newId('rmt'),
      note: body.note,
    });
    const wallet = walletFor(db, req.user!.id);
    return {
      claim: {
        id: claim.id,
        amount: claim.amount,
        method: claim.method,
        reference: claim.reference,
        status: claim.status,
        createdAt: claim.createdAt,
      },
      pending: true,
      // Kept for older clients: nothing is remitted until ops confirms.
      remitted: 0,
      remainingOwed: wallet.commissionOwed,
      settledRows: 0,
      canTakeJobs: wallet.commissionOwed <= wallet.commissionCap,
      message:
        'Recorded. MOVZI confirms the payment before the debt clears, so the balance stays until then.',
      wallet: {
        balance: wallet.balance,
        pendingPayout: wallet.pendingPayout,
        commissionOwed: wallet.commissionOwed,
        commissionCap: wallet.commissionCap,
      },
    };
  });

  /**
   * The driver asks for their balance. The ask is its own record: a request that
   * only existed on the phone would leave the wallet claiming money was on its way
   * with nothing on the server saying so. Nothing moves in the ledger here; ops
   * pays, and the payout entry is what moves the money.
   */
  app.get('/driver/payouts', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const rows = db
      .prepare(
        `SELECT id, amount, channel, destination, status, reference, failure_reason,
                requested_at, paid_at
           FROM payout_requests WHERE driver_id = ? ORDER BY requested_at DESC LIMIT 20`,
      )
      .all(req.user!.id) as {
      id: string;
      amount: number;
      channel: string;
      destination: string;
      status: string;
      reference: string | null;
      failure_reason: string | null;
      requested_at: string;
      paid_at: string | null;
    }[];
    const wallet = walletFor(db, req.user!.id);
    const open = rows.some((r) => r.status === 'requested' || r.status === 'processing');
    return {
      terms: PAYOUT_TERMS,
      balance: wallet.balance,
      // What is held for a request that has not been paid or failed yet, and what is
      // left to ask for. `available` is the number the button and the sheet read.
      reserved: wallet.reserved,
      available: wallet.available,
      payoutAvailable: PAYOUT_TERMS.enabled,
      canRequest: PAYOUT_TERMS.enabled && wallet.available >= PAYOUT_TERMS.minAmount && !open,
      requests: rows.map((r) => ({
        id: r.id,
        amount: r.amount,
        channel: r.channel,
        destination: r.destination,
        status: r.status,
        reference: r.reference,
        failureReason: r.failure_reason,
        requestedAt: r.requested_at,
        paidAt: r.paid_at,
      })),
    };
  });

  app.post('/driver/payouts', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const body = parse(PayoutBody, req.body);
    if (!PAYOUT_TERMS.enabled) {
      throw new ApiError(503, 'payout_unavailable', 'Payouts are not open on this deployment.');
    }
    const created = db.transaction(() => {
      const wallet = walletFor(db, req.user!.id);
      // One open request at a time, and the amount is what is available - not the
      // balance: a second request must not spend money the first one is holding.
      const open = db
        .prepare(
          "SELECT id, status FROM payout_requests WHERE driver_id = ? AND status IN ('requested','processing') LIMIT 1",
        )
        .get(req.user!.id) as { id: string; status: string } | undefined;
      if (open) {
        throw conflict(
          `You already have a payout request (${open.status}). MOVZI pays it before a second one opens.`,
          'payout_already_open',
        );
      }
      if (wallet.available < PAYOUT_TERMS.minAmount) {
        throw badRequest(
          `A payout starts at ${PAYOUT_TERMS.minAmount} EGP. You can ask for ${wallet.available} EGP right now.`,
          'payout_below_minimum',
        );
      }
      const at = nowIso();
      const id = newId('por');
      db.prepare(
        `INSERT INTO payout_requests (id, driver_id, amount, channel, destination, status, requested_at)
         VALUES (?, ?, ?, ?, ?, 'requested', ?)`,
      ).run(id, req.user!.id, wallet.available, body.channel, body.destination.trim(), at);
      return {
        id,
        amount: wallet.available,
        channel: body.channel,
        destination: body.destination.trim(),
        requestedAt: at,
      };
    })();
    return {
      request: {
        ...created,
        status: 'requested',
        reference: null,
        failureReason: null,
        paidAt: null,
      },
      terms: PAYOUT_TERMS,
      message: 'Requested. MOVZI pays out the next business day, with no fee.',
    };
  });

  app.get('/driver/earnings', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const q = req.query as Record<string, string | undefined>;
    const from = q.from ? new Date(q.from) : new Date(Date.now() - 30 * 86_400_000);
    const to = q.to ? new Date(q.to) : new Date();
    if (Number.isNaN(from.getTime()) || Number.isNaN(to.getTime())) {
      throw badRequest('from and to must be ISO dates');
    }
    const rows = db
      .prepare(
        `SELECT id, created_at, completed_at, pickup_zone_id, dropoff_zone_id, vehicle_code,
                price_total, commission, driver_payout, payment_method
         FROM jobs WHERE driver_id = ? AND status IN ('completed','disputed')
           AND completed_at >= ? AND completed_at <= ?
         ORDER BY completed_at DESC`,
      )
      .all(req.user!.id, from.toISOString(), to.toISOString()) as {
      id: string;
      created_at: string;
      completed_at: string;
      pickup_zone_id: string;
      dropoff_zone_id: string;
      vehicle_code: string;
      price_total: number;
      commission: number;
      driver_payout: number;
      payment_method: string;
    }[];

    const totals = rows.reduce(
      (acc, r) => {
        acc.jobs += 1;
        acc.gross += r.price_total;
        acc.commission += r.commission;
        acc.payout += r.driver_payout;
        return acc;
      },
      { jobs: 0, gross: 0, commission: 0, payout: 0 },
    );

    return {
      from: from.toISOString(),
      to: to.toISOString(),
      currency: config.currency,
      totals,
      jobs: rows.map((r) => ({
        jobId: r.id,
        completedAt: r.completed_at,
        pickupZoneId: r.pickup_zone_id,
        dropoffZoneId: r.dropoff_zone_id,
        vehicleCode: r.vehicle_code,
        paymentMethod: r.payment_method,
        total: r.price_total,
        commission: r.commission,
        payout: r.driver_payout,
      })),
    };
  });

  /**
   * The areas this driver takes work in (decision 1A). `all` is the default, and the
   * zones list comes with it so the app never invents the list of supported areas.
   */
  app.get('/driver/areas', { preHandler: [auth.requireRole('driver')] }, async (req) =>
    driverAreasJson(db, req.user!.id),
  );

  app.put('/driver/areas', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const body = parse(AreasBody, req.body);
    return setDriverAreas(db, req.user!.id, { all: body.all, zoneIds: body.zoneIds });
  });

  /**
   * The cash to collect on this job, and what the driver has said about it so far
   * (decision 2). The amount is the job's own price: the driver reads it, they do not
   * type it.
   */
  app.get('/driver/jobs/:id/cash', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const { id } = req.params as { id: string };
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    if (job.driver_id !== req.user!.id) throw forbidden('This job is assigned to another driver');
    const cash = cashFor(db, job.id);
    return {
      jobId: job.id,
      paymentMethod: job.payment_method,
      // Zero on a prepaid job: there is nothing to collect and the screen says so.
      amountDue: job.payment_method === 'cod' ? job.price_total : 0,
      cash: cashJson(cash),
      // The door can not be closed without this: the same rule the backend enforces.
      required: job.payment_method === 'cod' && cash === null,
    };
  });

  app.post(
    '/driver/jobs/:id/cash-collection',
    { preHandler: [auth.requireRole('driver')] },
    async (req) => {
      const { id } = req.params as { id: string };
      const body = parse(CashBody, req.body);
      const job = loadJob(db, id);
      if (!job) throw notFound('Job not found');
      if (!['at_dropoff', 'delivered'].includes(job.status)) {
        throw conflict(
          `The collection is recorded at the door; this job is ${job.status}.`,
          'cash_too_early',
        );
      }
      const { cash, replayed } = confirmCash(db, {
        job,
        driverId: req.user!.id,
        status: body.status as CashStatus,
        collectedAmount: body.collectedAmount ?? null,
        note: body.note ?? null,
        key: body.key ?? null,
      });
      return {
        replayed,
        amountDue: job.price_total,
        cash: cashJson(cash),
        job: serializeJob(db, loadJob(db, job.id)!, req.user!, { events: false, otp: false }),
      };
    },
  );

  app.post('/driver/availability', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const body = parse(AvailabilityBody, req.body);
    if (body.available && !db.prepare("SELECT 1 FROM drivers WHERE user_id=? AND kyc_status='approved'").get(req.user!.id)) {
      throw conflict('Driver approval is required before going online.', 'kyc_required');
    }
    if (body.zoneId) {
      const zone = db.prepare('SELECT id FROM zones WHERE id = ?').get(body.zoneId);
      if (!zone) throw badRequest(`zoneId: unknown zone "${body.zoneId}"`);
    }
    db.prepare('UPDATE drivers SET available = ?, zone_id = COALESCE(?, zone_id) WHERE user_id = ?').run(
      body.available ? 1 : 0,
      body.zoneId ?? null,
      req.user!.id,
    );
    return { driverProfile: driverProfileJson(db, req.user!.id) };
  });
}
