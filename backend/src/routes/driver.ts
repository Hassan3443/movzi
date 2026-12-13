import fs from 'node:fs';
import path from 'node:path';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { DB } from '../db/index.js';
import { config } from '../config.js';
import { badRequest, conflict, forbidden, notFound } from '../lib/errors.js';
import { newId } from '../lib/ids.js';
import { nowIso } from '../lib/time.js';
import { IsoDate, parse, zBool, zNum } from '../lib/validate.js';
import { filesFor, readMultipart } from '../lib/multipart.js';
import { makeAuth } from '../lib/auth.js';
import { driverProfileJson } from '../domain/drivers.js';
import { commissionOwedFor, recordRemittance, walletFor } from '../domain/ledger.js';
import { getVehicle, type VehicleCode } from '../domain/vehicles.js';

const ProfilePatch = z.object({
  vehicleCode: z.enum(['V1', 'V2', 'V3']).optional(),
  plate: z.string().min(3).max(20).optional(),
  photoId: z.string().optional(),
});

const RemittanceBody = z.object({
  amount: zNum(z.number().int().positive().max(1_000_000)),
  method: z.enum(['cash', 'wallet', 'bank']).optional(),
  reference: z.string().max(80).optional(),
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
    if (sets.length) {
      params.push(req.user!.id);
      db.prepare(`UPDATE drivers SET ${sets.join(', ')} WHERE user_id = ?`).run(...params);
    }
    return { driverProfile: driverProfileJson(db, req.user!.id) };
  });

  app.post('/driver/kyc', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const body = await readMultipart(req);
    const vehicleCode = body.fields.vehicleCode;
    const plate = body.fields.plate;
    if (!vehicleCode || !['V1', 'V2', 'V3'].includes(vehicleCode)) {
      throw badRequest('vehicleCode: required, one of V1, V2, V3');
    }
    if (!plate || plate.trim().length < 3) throw badRequest('plate: required');

    const pick = (name: string) => filesFor(body, name)[0];
    const idFront = pick('idFront');
    const idBack = pick('idBack');
    const licence = pick('licence');
    const vehicleRegistration = pick('vehicleRegistration');
    const vehiclePhoto = pick('vehiclePhoto');
    const missing = [
      ['idFront', idFront],
      ['idBack', idBack],
      ['licence', licence],
      ['vehicleRegistration', vehicleRegistration],
      ['vehiclePhoto', vehiclePhoto],
    ]
      .filter(([, f]) => !f)
      .map(([n]) => n);
    if (missing.length) throw badRequest(`Missing KYC documents: ${missing.join(', ')}`);

    const urls = {
      idFront: saveUpload(idFront!, 'kyc'),
      idBack: saveUpload(idBack!, 'kyc'),
      licence: saveUpload(licence!, 'kyc'),
      vehicleRegistration: saveUpload(vehicleRegistration!, 'kyc'),
      vehiclePhoto: saveUpload(vehiclePhoto!, 'kyc'),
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
        plate.toUpperCase(),
        urls.idFront,
        urls.idBack,
        urls.licence,
        urls.vehicleRegistration,
        urls.vehiclePhoto,
        at,
      );
      db.prepare(
        "UPDATE drivers SET kyc_status = 'submitted', kyc_reason = NULL, vehicle_code = ?, plate = ? WHERE user_id = ?",
      ).run(vehicleCode, plate.toUpperCase(), req.user!.id);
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
      entries: wallet.entries,
    };
  });

  /**
   * The driver pays back commission they owe. Allowed at any balance, including over
   * the cap: settling is the way out of the cap, not a privilege of being under it.
   */
  app.post('/driver/remittance', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const body = parse(RemittanceBody, req.body);
    const owed = commissionOwedFor(db, req.user!.id);
    if (owed <= 0) throw conflict('There is no commission owed on this account');
    const amount = Math.min(body.amount, owed);
    const result = recordRemittance(
      db,
      req.user!.id,
      amount,
      body.reference ? `${body.method ?? 'cash'} remittance ${body.reference}` : 'Commission remittance',
    );
    const wallet = walletFor(db, req.user!.id);
    return {
      remitted: result.allocated,
      remainingOwed: result.remainingOwed,
      settledRows: result.settledRows,
      canTakeJobs: result.remainingOwed <= wallet.commissionCap,
      wallet: {
        balance: wallet.balance,
        pendingPayout: wallet.pendingPayout,
        commissionOwed: wallet.commissionOwed,
        commissionCap: wallet.commissionCap,
      },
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

  app.post('/driver/availability', { preHandler: [auth.requireRole('driver')] }, async (req) => {
    const body = parse(AvailabilityBody, req.body);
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
