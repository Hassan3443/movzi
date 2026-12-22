import fs from 'node:fs';
import path from 'node:path';
import '@fastify/multipart';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { DB } from '../db/index.js';
import { config } from '../config.js';
import { badRequest, conflict, forbidden, notFound } from '../lib/errors.js';
import { newId } from '../lib/ids.js';
import { isoFromNow, nowIso } from '../lib/time.js';
import { IsoDate, parse, zBool, zNum } from '../lib/validate.js';
import { imageSize, extensionFor } from '../lib/images.js';
import { distanceBetween } from '../domain/distance.js';
import { findZone } from '../domain/zones.js';
import { estimate } from '../domain/estimator.js';
import { alternativesFor, priceJob, returnLegFor } from '../domain/pricing.js';
import { getVehicle, type VehicleCode } from '../domain/vehicles.js';
import { makeAuth } from '../lib/auth.js';

const ItemSchema = z.object({
  category: z.string().min(1).max(60),
  quantity: zNum(z.number().int().positive().max(500)),
  lengthCm: zNum(z.number().positive().max(2000)).optional(),
  widthCm: zNum(z.number().positive().max(2000)).optional(),
  heightCm: zNum(z.number().positive().max(2000)).optional(),
  weightKg: zNum(z.number().positive().max(20000)).optional(),
});

const EstimateBody = z.object({
  items: z.array(ItemSchema).min(1).max(40),
  pickupZoneId: z.string().min(1).optional(),
  dropoffZoneId: z.string().min(1).optional(),
  needsLoadingHelp: zBool(false),
  stairsFloors: zNum(z.number().int().min(0).max(40)).default(0),
});

const QuoteBody = z.object({
  pickupZoneId: z.string().min(1),
  dropoffZoneId: z.string().min(1),
  pickupAddress: z.string().min(3).max(300),
  dropoffAddress: z.string().min(3).max(300),
  scheduledAt: IsoDate,
  items: z.array(ItemSchema).min(1).max(40),
  needsLoadingHelp: zBool(false),
  stairsFloors: zNum(z.number().int().min(0).max(40)).default(0),
  photoIds: z.array(z.string()).max(8).default([]),
  // The person's own estimate of the load, when they have one. It replaces the
  // rule-of-thumb figures, and the vehicle and the price are chosen from it.
  weightKg: zNum(z.number().positive().max(20000)).optional(),
  volumeM3: zNum(z.number().positive().max(200)).optional(),
});

export interface QuoteRow {
  id: string;
  shipper_id: string;
  pickup_zone_id: string;
  dropoff_zone_id: string;
  pickup_address: string;
  dropoff_address: string;
  scheduled_at: string;
  items: string;
  needs_loading_help: number;
  stairs_floors: number;
  photo_ids: string;
  distance_km: number;
  vehicle_code: string;
  vehicle_reason: string;
  volume_m3: number;
  weight_kg: number;
  estimator_overflow: number;
  line_items: string;
  subtotal: number;
  total: number;
  commission: number;
  driver_payout: number;
  alternatives: string;
  return_leg: string;
  status: string;
  expires_at: string;
  created_at: string;
}

export function quoteJson(q: QuoteRow) {
  const v = getVehicle(q.vehicle_code);
  const pickup = findZone(q.pickup_zone_id);
  const dropoff = findZone(q.dropoff_zone_id);
  return {
    quoteId: q.id,
    expiresAt: q.expires_at,
    distanceKm: q.distance_km,
    vehicle: {
      code: v.code,
      name: v.name,
      nameEn: v.nameEn,
      reason: q.vehicle_reason,
      payloadKg: v.payloadKg,
      volumeM3: v.volumeM3,
    },
    lineItems: JSON.parse(q.line_items),
    subtotal: q.subtotal,
    total: q.total,
    minimumFare: v.minimum,
    minimumApplied: q.total > q.subtotal,
    commission: q.commission,
    driverPayout: q.driver_payout,
    alternatives: JSON.parse(q.alternatives),
    returnLeg: JSON.parse(q.return_leg),
    estimate: {
      volumeM3: q.volume_m3,
      weightKg: q.weight_kg,
      overflow: Boolean(q.estimator_overflow),
      items: JSON.parse(q.items),
    },
    pickup: { zoneId: q.pickup_zone_id, zoneName: pickup?.name, city: pickup?.city, address: q.pickup_address },
    dropoff: { zoneId: q.dropoff_zone_id, zoneName: dropoff?.name, city: dropoff?.city, address: q.dropoff_address },
    scheduledAt: q.scheduled_at,
    needsLoadingHelp: Boolean(q.needs_loading_help),
    stairsFloors: q.stairs_floors,
    photoIds: JSON.parse(q.photo_ids),
    status: q.status,
    createdAt: q.created_at,
  };
}

export function registerQuoteRoutes(
  app: FastifyInstance,
  db: DB,
  auth: ReturnType<typeof makeAuth>,
) {
  /**
   * The example the landing page shows. It is the same pricing code the real quote uses,
   * so the number on the hero card cannot drift away from what the app charges, and it
   * needs no account because it books nothing.
   */
  app.get('/pricing/example', async () => {
    const pickup = findZone('zn_nasr_city');
    const dropoff = findZone('zn_heliopolis');
    if (!pickup || !dropoff) throw notFound('Example zones are not seeded');
    const distance = distanceBetween(pickup.id, dropoff.id, db);
    const est = estimate({ items: [{ category: 'appliance', quantity: 1 }] });
    const price = priceJob({ vehicleCode: est.vehicleCode, distanceKm: distance.km });
    return {
      pickup: { zoneId: pickup.id, name: pickup.name, nameAr: pickup.nameAr },
      dropoff: { zoneId: dropoff.id, name: dropoff.name, nameAr: dropoff.nameAr },
      distanceKm: distance.km,
      vehicle: { code: est.vehicleCode },
      items: [{ category: 'appliance', quantity: 1 }],
      lineItems: price.lineItems,
      total: price.total,
      currency: config.currency,
    };
  });

  /**
   * The price, without an account and without a row: the wizard's first two steps, the
   * landing page's one call to action, and any other place that has to show a number
   * before the customer signs in. Nothing is stored, so a guest quote cannot go stale in
   * the database; the booked quote is always recomputed after sign-in.
   */
  app.post(
    '/pricing/estimate',
    { config: { rateLimit: { max: 60, timeWindow: '1 minute' } } },
    async (req) => {
      const body = parse(EstimateBody, req.body);
      const est = estimate({ items: body.items });
      const vehicle = getVehicle(est.vehicleCode);
      let distanceKm: number | null = null;
      let price = null;
      let alternatives: unknown[] = [];
      let returnLeg = null;
      if (body.pickupZoneId && body.dropoffZoneId) {
        const pickup = findZone(body.pickupZoneId);
        const dropoff = findZone(body.dropoffZoneId);
        if (!pickup) throw badRequest(`pickupZoneId: unknown zone "${body.pickupZoneId}"`);
        if (!dropoff) throw badRequest(`dropoffZoneId: unknown zone "${body.dropoffZoneId}"`);
        if (pickup.id === dropoff.id) throw badRequest('pickupZoneId and dropoffZoneId are the same zone');
        const distance = distanceBetween(pickup.id, dropoff.id, db);
        distanceKm = distance.km;
        const breakdown = priceJob({
          vehicleCode: est.vehicleCode,
          distanceKm: distance.km,
          needsLoadingHelp: body.needsLoadingHelp,
          stairsFloors: body.stairsFloors,
        });
        price = {
          lineItems: breakdown.lineItems,
          subtotal: breakdown.subtotal,
          total: breakdown.total,
          minimumFare: vehicle.minimum,
          minimumApplied: breakdown.minimumApplied,
        };
        alternatives = alternativesFor({
          vehicleCode: est.vehicleCode,
          distanceKm: distance.km,
          needsLoadingHelp: body.needsLoadingHelp,
          stairsFloors: body.stairsFloors,
        });
        returnLeg = returnLegFor(est.vehicleCode, distance.km, pickup.city, dropoff.city);
      }
      return {
        ...est,
        vehicle: {
          code: vehicle.code,
          name: vehicle.name,
          nameEn: vehicle.nameEn,
          payloadKg: vehicle.payloadKg,
          volumeM3: vehicle.volumeM3,
          minimum: vehicle.minimum,
        },
        distanceKm,
        price,
        alternatives,
        returnLeg,
      };
    },
  );

  app.post('/quotes', { preHandler: [auth.requireRole('shipper', 'ops', 'admin')] }, async (req) => {
    const body = parse(QuoteBody, req.body);
    const pickup = findZone(body.pickupZoneId);
    const dropoff = findZone(body.dropoffZoneId);
    if (!pickup) throw badRequest(`pickupZoneId: unknown zone "${body.pickupZoneId}"`);
    if (!dropoff) throw badRequest(`dropoffZoneId: unknown zone "${body.dropoffZoneId}"`);
    if (pickup.id === dropoff.id) {
      throw badRequest('pickupZoneId and dropoffZoneId are the same zone');
    }

    if (body.photoIds.length) {
      const found = db
        .prepare(
          `SELECT id FROM photos WHERE owner_id = ? AND id IN (${body.photoIds.map(() => '?').join(',')})`,
        )
        .all(req.user!.id, ...body.photoIds) as { id: string }[];
      if (found.length !== body.photoIds.length) {
        throw badRequest('photoIds: one or more photos do not exist or belong to another account');
      }
    }

    const distance = distanceBetween(pickup.id, dropoff.id, db);
    const est = estimate({
      items: body.items,
      photoIds: body.photoIds,
      declaredWeightKg: body.weightKg,
      declaredVolumeM3: body.volumeM3,
    });
    const price = priceJob({
      vehicleCode: est.vehicleCode,
      distanceKm: distance.km,
      needsLoadingHelp: body.needsLoadingHelp,
      stairsFloors: body.stairsFloors,
    });
    const alternatives = alternativesFor({
      vehicleCode: est.vehicleCode,
      distanceKm: distance.km,
      needsLoadingHelp: body.needsLoadingHelp,
      stairsFloors: body.stairsFloors,
    });
    const returnLeg = returnLegFor(est.vehicleCode, distance.km, pickup.city, dropoff.city);

    const id = newId('qte');
    const expiresAt = isoFromNow(config.quoteTtlMinutes * 60_000);
    db.prepare(
      `INSERT INTO quotes (id, shipper_id, pickup_zone_id, dropoff_zone_id, pickup_address, dropoff_address,
        scheduled_at, items, needs_loading_help, stairs_floors, photo_ids, distance_km, vehicle_code,
        vehicle_reason, volume_m3, weight_kg, estimator_overflow, line_items, subtotal, total, commission,
        driver_payout, alternatives, return_leg, status, expires_at, created_at)
       VALUES (@id, @shipper_id, @pickup_zone_id, @dropoff_zone_id, @pickup_address, @dropoff_address,
        @scheduled_at, @items, @needs_loading_help, @stairs_floors, @photo_ids, @distance_km, @vehicle_code,
        @vehicle_reason, @volume_m3, @weight_kg, @estimator_overflow, @line_items, @subtotal, @total, @commission,
        @driver_payout, @alternatives, @return_leg, 'quoted', @expires_at, @created_at)`,
    ).run({
      id,
      shipper_id: req.user!.id,
      pickup_zone_id: pickup.id,
      dropoff_zone_id: dropoff.id,
      pickup_address: body.pickupAddress,
      dropoff_address: body.dropoffAddress,
      scheduled_at: new Date(body.scheduledAt).toISOString(),
      items: JSON.stringify(est.items),
      needs_loading_help: body.needsLoadingHelp ? 1 : 0,
      stairs_floors: body.stairsFloors,
      photo_ids: JSON.stringify(body.photoIds),
      distance_km: distance.km,
      vehicle_code: est.vehicleCode,
      vehicle_reason: est.reason,
      volume_m3: est.volumeM3,
      weight_kg: est.weightKg,
      estimator_overflow: est.overflow ? 1 : 0,
      line_items: JSON.stringify(price.lineItems),
      subtotal: price.subtotal,
      total: price.total,
      commission: price.commission,
      driver_payout: price.driverPayout,
      alternatives: JSON.stringify(alternatives),
      return_leg: JSON.stringify(returnLeg),
      expires_at: expiresAt,
      created_at: nowIso(),
    });

    const row = db.prepare('SELECT * FROM quotes WHERE id = ?').get(id) as QuoteRow;
    return {
      ...quoteJson(row),
      estimate: {
        ...quoteJson(row).estimate,
        notes: est.notes,
        reasonAr: est.reasonAr,
        distanceSource: distance.source,
      },
    };
  });

  app.get('/quotes/:id', { preHandler: [auth.requireRole('shipper', 'ops', 'admin')] }, async (req) => {
    const { id } = req.params as { id: string };
    const row = db.prepare('SELECT * FROM quotes WHERE id = ?').get(id) as QuoteRow | undefined;
    if (!row) throw notFound('Quote not found');
    if (req.user!.role === 'shipper' && row.shipper_id !== req.user!.id) {
      throw forbidden('This quote belongs to another shipper');
    }
    return quoteJson(row);
  });

  app.post(
    '/quotes/:id/photos',
    { preHandler: [auth.requireRole('shipper', 'ops', 'admin')] },
    async (req) => {
      const { id } = req.params as { id: string };
      const quote = db.prepare('SELECT * FROM quotes WHERE id = ?').get(id) as QuoteRow | undefined;
      if (!quote) throw notFound('Quote not found');
      if (req.user!.role === 'shipper' && quote.shipper_id !== req.user!.id) {
        throw forbidden('This quote belongs to another shipper');
      }
      if (quote.status !== 'quoted') {
        throw conflict(
          `This quote is ${quote.status}: a booked quote is immutable. Raise a post-trip adjustment instead.`,
          'quote_immutable',
        );
      }

      fs.mkdirSync(config.uploadsDir, { recursive: true });
      let saved: { photoId: string; url: string; width: number | null; height: number | null } | null = null;

      for await (const part of req.parts()) {
        if (part.type !== 'file') continue;
        if (saved) {
          part.file.resume();
          continue;
        }
        const chunks: Buffer[] = [];
        for await (const chunk of part.file) chunks.push(chunk as Buffer);
        const buf = Buffer.concat(chunks);
        if (!buf.length) throw badRequest('Empty photo upload');
        const mime = part.mimetype || 'image/jpeg';
        const photoId = newId('pho');
        const ext = extensionFor(mime);
        const dest = path.join(config.uploadsDir, `${photoId}.${ext}`);
        fs.writeFileSync(dest, buf);
        const { width, height } = imageSize(buf);
        db.prepare(
          `INSERT INTO photos (id, owner_id, path, mime, width, height, byte_size, created_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
        ).run(photoId, req.user!.id, `/uploads/${photoId}.${ext}`, mime, width, height, buf.length, nowIso());
        saved = { photoId, url: `/uploads/${photoId}.${ext}`, width, height };
      }

      if (!saved) throw badRequest('No file part in the multipart body. Send the photo as a file field.');
      return saved;
    },
  );
}
