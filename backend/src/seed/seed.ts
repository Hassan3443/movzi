import fs from 'node:fs';
import path from 'node:path';
import type { DB } from '../db/index.js';
import { config } from '../config.js';
import { migrate, resetDb } from '../db/index.js';
import { newId, newTrackingToken } from '../lib/ids.js';
import { nowIso } from '../lib/time.js';
import { ZONES, ZONE_DISTANCES, findZone } from '../domain/zones.js';
import { distanceBetween, metresFromZone } from '../domain/distance.js';
import { estimate } from '../domain/estimator.js';
import { alternativesFor, priceJob, returnLegFor } from '../domain/pricing.js';
import { applyTransition, loadJob, recordEvent, type JobRow } from '../domain/jobs.js';
import { recordCancellation } from '../domain/cancellation.js';
import { writeJobLedger } from '../domain/ledger.js';
import type { JobState } from '../domain/stateMachine.js';
import { scenePhoto, signaturePng, documentPng } from './images.js';
import { ADMIN_ID, DRIVERS, JOB_SPECS, OPS_ID, SEED_ACCOUNTS, SHIPPERS, WAITING, type JobSpec } from './data.js';
import { seedBusiness } from './business.js';

const MIN = 60_000;
const HOUR = 60 * MIN;
const DAY = 24 * HOUR;
const iso = (ms: number) => new Date(ms).toISOString();

function writeUpload(name: string, buf: Buffer): string {
  fs.mkdirSync(config.uploadsDir, { recursive: true });
  fs.writeFileSync(path.join(config.uploadsDir, name), buf);
  return `/uploads/${name}`;
}

/// City names as they are written on an Egyptian address.
const AR_CITY: Record<string, string> = {
  Cairo: 'القاهرة',
  Giza: 'الجيزة',
  Alexandria: 'الإسكندرية',
};

export function seed(db: DB): void {
  resetDb(db);
  migrate(db);
  const now = Date.now();

  // ---- zones ----------------------------------------------------------------
  const zoneStmt = db.prepare('INSERT INTO zones (id, name, name_ar, city, lat, lng) VALUES (?, ?, ?, ?, ?, ?)');
  for (const z of ZONES) zoneStmt.run(z.id, z.name, z.nameAr, z.city, z.lat, z.lng);
  const distStmt = db.prepare('INSERT OR REPLACE INTO zone_distances (from_zone, to_zone, km) VALUES (?, ?, ?)');
  for (const [a, b, km] of ZONE_DISTANCES) {
    distStmt.run(a, b, km);
    distStmt.run(b, a, km);
  }

  // ---- users ----------------------------------------------------------------
  const userStmt = db.prepare(
    'INSERT INTO users (id, phone, name, role, company_name, is_b2b, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
  );
  userStmt.run(OPS_ID, '+201000000001', 'Nour El-Sayed', 'ops', 'MOVZI', 0, iso(now - 90 * 24 * HOUR));
  userStmt.run(ADMIN_ID, '+201000000002', 'Karim Fathy', 'admin', 'MOVZI', 0, iso(now - 90 * 24 * HOUR));
  for (const s of SHIPPERS) {
    userStmt.run(s.id, s.phone, s.name, 'shipper', s.company, s.b2b ? 1 : 0, iso(now - 60 * 24 * HOUR));
  }
  for (const d of DRIVERS) {
    userStmt.run(d.id, d.phone, d.name, 'driver', null, 0, iso(now - 45 * 24 * HOUR));
  }

  // ---- fleet (one company, two of the six drivers) --------------------------
  db.prepare('INSERT INTO fleets (id, name, owner_user_id, created_at) VALUES (?, ?, ?, ?)').run(
    'flt_nile',
    'Nile Transport',
    'usr_drv_mahmoud',
    iso(now - 40 * 24 * HOUR),
  );

  // ---- drivers --------------------------------------------------------------
  const driverStmt = db.prepare(
    `INSERT INTO drivers (user_id, vehicle_code, plate, kyc_status, kyc_reason, available, zone_id, fleet_id,
       rating_sum, rating_count, created_at)
     VALUES (?, ?, ?, ?, NULL, ?, ?, ?, 0, 0, ?)`,
  );
  for (const d of DRIVERS) {
    driverStmt.run(d.id, d.vehicle, d.plate, d.kyc, d.available ? 1 : 0, d.zone, d.fleet, iso(now - 44 * 24 * HOUR));
  }

  // ---- KYC submissions (2 open, 3 approved history) -------------------------
  const docStmt = db.prepare(
    `INSERT INTO kyc_submissions (id, driver_id, vehicle_code, plate, id_front, id_back, licence,
       vehicle_registration, vehicle_photo, status, reason, submitted_at, reviewed_at, reviewed_by,
       documents)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
  );
  // One open submission carries a rejected paper, so the demo can show what a
  // driver is told: four accepted, the licence back for a retake with the reason.
  // Written by the seed because there is no ops screen to write it.
  let rejectedPaperSeeded = false;
  const tints: [number, number, number][] = [
    [11, 61, 46],
    [200, 240, 75],
    [22, 33, 29],
    [120, 150, 140],
    [206, 214, 205],
  ];
  for (const d of DRIVERS) {
    if (d.kyc === 'pending_kyc') continue;
    const urls = tints.map((tint, i) =>
      writeUpload(`kyc-${d.id.replace('usr_drv_', '')}-${i + 1}.png`, documentPng(560, 360, tint)),
    );
    const submittedAt = iso(now - (d.kyc === 'approved' ? 30 : 2) * 24 * HOUR);
    docStmt.run(
      newId('kyc'),
      d.id,
      d.vehicle,
      d.plate,
      urls[0],
      urls[1],
      urls[2],
      urls[3],
      urls[4],
      d.kyc,
      null,
      submittedAt,
      d.kyc === 'approved' ? iso(now - 29 * 24 * HOUR) : null,
      d.kyc === 'approved' ? OPS_ID : null,
      d.kyc === 'approved'
        ? JSON.stringify({
            id_front: { status: 'approved' },
            id_back: { status: 'approved' },
            licence: { status: 'approved' },
            vehicle_registration: { status: 'approved' },
            vehicle_photo: { status: 'approved' },
          })
        : !rejectedPaperSeeded
            ? (() => {
                rejectedPaperSeeded = true;
                return JSON.stringify({
                  id_front: { status: 'approved' },
                  id_back: { status: 'approved' },
                  licence: {
                    status: 'rejected',
                    reason: 'رقم الرخصة مش واضح، صوّرها تاني في إضاءة أحسن',
                  },
                  vehicle_registration: { status: 'approved' },
                  vehicle_photo: { status: 'pending' },
                });
              })()
            : null,
    );
  }

  // ---- evidence pool: real PNGs on disk ------------------------------------
  const photoTints: [number, number, number][] = [
    [168, 176, 168],
    [196, 186, 164],
    [140, 150, 158],
    [176, 160, 148],
    [150, 168, 152],
    [188, 172, 150],
    [158, 148, 138],
    [170, 178, 186],
  ];
  const photoUrls = photoTints.map((tint, i) => writeUpload(`pod-photo-${i + 1}.png`, scenePhoto(480, 360, tint, i + 1)));
  const signatureUrls = [1, 2, 3, 4].map((n) => writeUpload(`pod-signature-${n}.png`, signaturePng(420, 140, n)));

  // ---- prepared statements for jobs ---------------------------------------
  const quoteStmt = db.prepare(
    `INSERT INTO quotes (id, shipper_id, pickup_zone_id, dropoff_zone_id, pickup_address, dropoff_address,
      scheduled_at, items, needs_loading_help, stairs_floors, photo_ids, distance_km, vehicle_code,
      vehicle_reason, volume_m3, weight_kg, estimator_overflow, line_items, subtotal, total, commission,
      driver_payout, alternatives, return_leg, status, expires_at, created_at)
     VALUES (@id, @shipper_id, @pickup_zone_id, @dropoff_zone_id, @pickup_address, @dropoff_address,
      @scheduled_at, @items, @needs_loading_help, @stairs_floors, @photo_ids, @distance_km, @vehicle_code,
      @vehicle_reason, @volume_m3, @weight_kg, @estimator_overflow, @line_items, @subtotal, @total, @commission,
      @driver_payout, @alternatives, @return_leg, 'booked', @expires_at, @created_at)`,
  );
  const jobStmt = db.prepare(
    `INSERT INTO jobs (id, quote_id, shipper_id, driver_id, status, payment_method, receiver_name, receiver_phone,
      notes, pickup_zone_id, dropoff_zone_id, pickup_address, dropoff_address, scheduled_at, distance_km,
      vehicle_code, items, line_items, price_subtotal, price_total, commission, driver_payout, return_leg,
      pod_otp, tracking_token, receipt_token, biddable, created_at, updated_at)
     VALUES (@id, @quote_id, @shipper_id, NULL, 'quoted', @payment_method, @receiver_name, @receiver_phone,
      @notes, @pickup_zone_id, @dropoff_zone_id, @pickup_address, @dropoff_address, @scheduled_at, @distance_km,
      @vehicle_code, @items, @line_items, @price_subtotal, @price_total, @commission, @driver_payout, @return_leg,
      @pod_otp, @tracking_token, @receipt_token, @biddable, @created_at, @updated_at)`,
  );
  const proofStmt = db.prepare(
    `INSERT INTO proofs (id, job_id, photos, condition_photos, signature_path, lat, lng, distance_m, otp_verified, created_at, accepted_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?)`,
  );
  // The goods at pickup, captured before loading: every completed job carries the
  // baseline a damage claim would be judged against.
  const conditionStmt = db.prepare(
    `INSERT INTO job_conditions (job_id, driver_id, photos, lat, lng, distance_m, captured_at, created_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
  );
  const ratingStmt = db.prepare(
    'INSERT INTO ratings (id, job_id, shipper_id, driver_id, stars, tags, comment, created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
  );

  let jobSeq = 0;

  const createJob = (opts: {
    shipper: string;
    driver: string | null;
    pickup: string;
    dropoff: string;
    items: { category: string; quantity: number }[];
    createdAt: number;
    payment: 'cod' | 'online';
    loadingHelp: boolean;
    stairs: number;
    receiver: { name: string; phone: string };
    notes: string | null;
  }): { job: JobRow; price: ReturnType<typeof priceJob> } => {
    jobSeq += 1;
    const pickupZone = findZone(opts.pickup)!;
    const dropoffZone = findZone(opts.dropoff)!;
    const distance = distanceBetween(opts.pickup, opts.dropoff, db);
    const est = estimate({ items: opts.items });
    const price = priceJob({
      vehicleCode: est.vehicleCode,
      distanceKm: distance.km,
      needsLoadingHelp: opts.loadingHelp,
      stairsFloors: opts.stairs,
    });
    const alternatives = alternativesFor({
      vehicleCode: est.vehicleCode,
      distanceKm: distance.km,
      needsLoadingHelp: opts.loadingHelp,
      stairsFloors: opts.stairs,
    });
    const returnLeg = returnLegFor(est.vehicleCode, distance.km, pickupZone.city, dropoffZone.city);
    const scheduledAt = opts.createdAt + 90 * MIN;
    const quoteId = newId('qte');
    const jobId = `job_seed_${String(jobSeq).padStart(2, '0')}`;
    // Seeded addresses are Arabic: the demo is an Egyptian product, and a driver reads
    // the street line, not the zone name. Zone names come from the same table the app
    // labels zones with, so the two cannot drift.
    const cityAr = AR_CITY[pickupZone.city] ?? pickupZone.city;
    const dropCityAr = AR_CITY[dropoffZone.city] ?? dropoffZone.city;
    const pickupAddress =
      `${8 + jobSeq} ${pickupZone.streetAr}، ${pickupZone.nameAr}، ${cityAr}`;
    const dropoffAddress =
      `${30 + jobSeq} ${dropoffZone.streetAr}، ${dropoffZone.nameAr}، ${dropCityAr}`;
    const biddable = pickupZone.city !== dropoffZone.city || distance.km >= 120;

    quoteStmt.run({
      id: quoteId,
      shipper_id: opts.shipper,
      pickup_zone_id: opts.pickup,
      dropoff_zone_id: opts.dropoff,
      pickup_address: pickupAddress,
      dropoff_address: dropoffAddress,
      scheduled_at: iso(scheduledAt),
      items: JSON.stringify(est.items),
      needs_loading_help: opts.loadingHelp ? 1 : 0,
      stairs_floors: opts.stairs,
      photo_ids: JSON.stringify(photoUrls.slice(0, 2)),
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
      expires_at: iso(opts.createdAt + 30 * MIN),
      created_at: iso(opts.createdAt),
    });

    jobStmt.run({
      id: jobId,
      quote_id: quoteId,
      tracking_token: newTrackingToken(),
      receipt_token: newTrackingToken(),
      shipper_id: opts.shipper,
      payment_method: opts.payment,
      receiver_name: opts.receiver.name,
      receiver_phone: opts.receiver.phone,
      notes: opts.notes,
      pickup_zone_id: opts.pickup,
      dropoff_zone_id: opts.dropoff,
      pickup_address: pickupAddress,
      dropoff_address: dropoffAddress,
      scheduled_at: iso(scheduledAt),
      distance_km: distance.km,
      vehicle_code: est.vehicleCode,
      items: JSON.stringify(est.items),
      line_items: JSON.stringify(price.lineItems),
      price_subtotal: price.subtotal,
      price_total: price.total,
      commission: price.commission,
      driver_payout: price.driverPayout,
      return_leg: JSON.stringify(returnLeg),
      pod_otp: String(4200 + ((jobSeq * 137) % 700)),
      biddable: biddable ? 1 : 0,
      created_at: iso(opts.createdAt),
      updated_at: iso(opts.createdAt),
    });

    recordEvent(db, {
      jobId,
      type: 'created',
      actorId: opts.shipper,
      actorRole: 'shipper',
      to: 'quoted',
      payload: { quoteId, total: price.total },
      at: iso(opts.createdAt),
    });

    return { job: loadJob(db, jobId)!, price };
  };

  // ---- historical jobs ------------------------------------------------------
  for (const spec of JOB_SPECS as JobSpec[]) {
    const createdAt = now - spec.hoursAgo * HOUR;
    const { job, price } = createJob({
      shipper: spec.shipper,
      driver: spec.driver,
      pickup: spec.pickup,
      dropoff: spec.dropoff,
      items: spec.items,
      createdAt,
      payment: spec.payment,
      loadingHelp: spec.loadingHelp,
      stairs: spec.stairs,
      receiver: spec.receiver,
      notes: spec.notes ?? null,
    });

    const travelMin = Math.max(8, Math.round(job.distance_km * 2.4));
    const t1 = createdAt + 1 * MIN;
    const t2 = createdAt + 6 * MIN;
    const t3 = t2 + 12 * MIN;
    const t4 = t3 + 14 * MIN;
    const t5 = t4 + 8 * MIN;
    const t6 = t5 + 4 * MIN;
    const t7 = t6 + travelMin * MIN + (spec.late ? 180 * MIN : 0);
    const t8 = t7 + 5 * MIN;
    const t9 = t8 + 1 * MIN;

    let current = applyTransition(db, job, 'requested', 'shipper', {
      actorId: spec.shipper,
      type: 'booked',
      payload: { paymentMethod: spec.payment, biddable: Boolean(job.biddable) },
      at: iso(t1),
    });

    const steps: { to: JobState; at: number; type?: string }[] = [
      { to: 'assigned', at: t2, type: 'accepted' },
      { to: 'en_route_pickup', at: t3 },
      { to: 'at_pickup', at: t4 },
      { to: 'loaded', at: t5 },
      { to: 'in_transit', at: t6 },
      { to: 'at_dropoff', at: t7 },
    ];

    if (spec.outcome === 'cancelled') {
      current = applyTransition(db, current, 'assigned', 'driver', {
        actorId: spec.driver!,
        type: 'accepted',
        at: iso(t2),
      });
      db.prepare('UPDATE jobs SET driver_id = ?, assigned_at = ? WHERE id = ?').run(spec.driver, iso(t2), job.id);
      // A cancellation after loading is a different case: the goods are on the van,
      // so the driver has to bring them back. The steps up to `loaded` are replayed
      // for that one, which is what makes its return real rather than declared.
      if (spec.cancelledAfterPickup) {
        for (const to of <JobState[]>['en_route_pickup', 'at_pickup', 'loaded']) {
          const at = to === 'en_route_pickup' ? t3 : to === 'at_pickup' ? t4 : t5;
          current = applyTransition(db, current, to, 'driver', { actorId: spec.driver!, at: iso(at) });
        }
      }
      applyTransition(db, loadJob(db, job.id)!, 'cancelled', 'shipper', {
        actorId: spec.shipper,
        type: 'cancelled',
        payload: {
          reason: spec.cancelledAfterPickup
            ? 'العميل لغى بعد ما الغسالة اتحملت، والعربية لسه في الشارع.'
            : 'Changed my mind, moving next week instead.',
        },
        at: iso(createdAt + (spec.cancelledAfterPickup ? 90 : 20) * MIN),
      });
      db.prepare('UPDATE jobs SET cancel_reason = ? WHERE id = ?').run(
        spec.cancelledAfterPickup
          ? 'العميل لغى بعد ما الغسالة اتحملت، والعربية لسه في الشارع.'
          : 'Changed my mind, moving next week instead.',
        job.id,
      );
      // The cancellation's own record: the tier, what it costs and whether the
      // goods have to come back. Without this row the returns board and the
      // compensation the customer was told about simply do not exist.
      recordCancellation(
        db,
        loadJob(db, job.id)!,
        iso(createdAt + (spec.cancelledAfterPickup ? 90 : 20) * MIN),
      );
      continue;
    }

    for (const step of steps) {
      current = applyTransition(db, current, step.to, 'driver', {
        actorId: spec.driver!,
        type: step.type ?? `status:${step.to}`,
        at: iso(step.at),
      });
      if (step.to === 'assigned') {
        db.prepare('UPDATE jobs SET driver_id = ?, assigned_at = ? WHERE id = ?').run(spec.driver, iso(step.at), job.id);
        current = loadJob(db, job.id)!;
      }
    }

    const dropZone = findZone(job.dropoff_zone_id)!;
    const point = { lat: dropZone.lat + 0.0004, lng: dropZone.lng - 0.0003 };
    const distanceM = Math.round(metresFromZone(point, dropZone));
    const proofPhotos = [photoUrls[jobSeq % photoUrls.length], photoUrls[(jobSeq + 3) % photoUrls.length]];

    const pickupZone = findZone(job.pickup_zone_id)!;
    const pickupPoint = { lat: pickupZone.lat + 0.0003, lng: pickupZone.lng + 0.0002 };
    const conditionPhotos = [photoUrls[(jobSeq + 1) % photoUrls.length]];
    conditionStmt.run(
      job.id,
      spec.driver,
      JSON.stringify(conditionPhotos),
      pickupPoint.lat,
      pickupPoint.lng,
      Math.round(metresFromZone(pickupPoint, pickupZone)),
      iso(t7 - 45 * MIN),
      iso(t7 - 45 * MIN),
    );

    proofStmt.run(
      newId('prf'),
      job.id,
      JSON.stringify(proofPhotos),
      JSON.stringify(conditionPhotos),
      signatureUrls[jobSeq % signatureUrls.length],
      point.lat,
      point.lng,
      distanceM,
      iso(t8),
      iso(t8),
    );

    const onTime = t8 <= Date.parse(job.scheduled_at) + 60 * MIN;
    db.prepare('UPDATE jobs SET on_time = ? WHERE id = ?').run(onTime ? 1 : 0, job.id);
    db.prepare('UPDATE jobs SET pod_otp_verified_at = ? WHERE id = ?').run(iso(t7 + 2 * MIN), job.id);
    recordEvent(db, {
      jobId: job.id,
      type: 'pod_otp_verified',
      actorId: spec.driver,
      actorRole: 'driver',
      at: iso(t7 + 2 * MIN),
    });

    current = applyTransition(db, loadJob(db, job.id)!, 'delivered', 'driver', {
      actorId: spec.driver!,
      type: 'delivered',
      payload: { distanceM },
      at: iso(t8),
    });
    // The seeded move completes the way a real one does now: the customer confirmed
    // receipt after the driver delivered (decision 2). A seeded job that completed
    // itself would be the demo showing a path the product no longer has. The one
    // move that stops at delivered is the demo's pending-confirmation case.
    if (spec.outcome !== 'awaiting_confirmation') {
      recordEvent(db, {
        jobId: job.id,
        type: 'shipper_confirmed',
        actorId: spec.shipper,
        actorRole: 'shipper',
        payload: { status: 'delivered' },
        at: iso(t9 - MIN),
      });
      current = applyTransition(db, current, 'completed', 'shipper', {
        actorId: spec.shipper,
        type: 'receipt_confirmed',
        payload: { by: 'shipper' },
        at: iso(t9),
      });
    }

    writeJobLedger(db, {
      id: job.id,
      driver_id: spec.driver!,
      price_total: price.total,
      commission: price.commission,
      driver_payout: price.driverPayout,
      payment_method: spec.payment,
      completed_at: iso(t9),
    });

    if (spec.stars && spec.outcome !== 'awaiting_confirmation') {
      ratingStmt.run(
        newId('rat'),
        job.id,
        spec.shipper,
        spec.driver,
        spec.stars,
        JSON.stringify(spec.tags ?? []),
        spec.comment ?? null,
        iso(t9 + 3 * MIN),
      );
    }

    if (spec.outcome === 'disputed') {
      db.prepare(
        'UPDATE jobs SET dispute_flagged = 1, dispute_reason = ? WHERE id = ?',
      ).run(spec.disputeReason ?? 'Dispute opened by the shipper', job.id);
      applyTransition(db, loadJob(db, job.id)!, 'disputed', 'ops', {
        actorId: OPS_ID,
        type: 'dispute_opened',
        payload: { reason: spec.disputeReason },
        at: iso(t9 + 60 * MIN),
      });
    } else if (spec.disputeReason) {
      db.prepare('UPDATE jobs SET dispute_flagged = 1, dispute_reason = ? WHERE id = ?').run(
        spec.disputeReason,
        job.id,
      );
      recordEvent(db, {
        jobId: job.id,
        type: 'flagged_low_rating',
        actorRole: 'shipper',
        payload: { stars: spec.stars },
        at: iso(t9 + 3 * MIN),
      });
    }
  }

  // ---- jobs waiting for a driver -------------------------------------------
  // The demo is shared: friends open the driver app at the same time and the first
  // one to accept a job takes it out of the feed for everyone after. Four waiting
  // jobs instead of one, all priced into ربع نقل so the seeded driver can accept
  // any of them, and varied by shipper, route and item mix so the feed reads like a
  // real queue rather than four copies of one order.
  const WAITING_JOBS: (typeof WAITING)[] = [
    WAITING,
    {
      shipper: 'usr_shp_ahmed',
      pickup: 'zn_heliopolis',
      dropoff: 'zn_6october',
      items: [{ category: 'appliance', quantity: 2 }, { category: 'cartons', quantity: 6 }],
      minutesAgo: 26,
      receiver: { name: 'Ahmed Sherif', phone: '+201000000011' },
      notes: 'Two appliances, both boxed. Call on arrival, the gate is locked.',
    },
    {
      shipper: 'usr_shp_cairokitchen',
      pickup: 'zn_mohandessin',
      dropoff: 'zn_new_cairo',
      items: [{ category: 'cartons', quantity: 12 }],
      minutesAgo: 14,
      receiver: { name: 'Cairo Kitchen Supplies', phone: '+201000000012' },
      notes: 'Stock for the branch. Loading dock at the back.',
    },
    {
      shipper: 'usr_shp_mona',
      pickup: 'zn_zamalek',
      dropoff: 'zn_shubra',
      items: [{ category: 'appliance', quantity: 1 }, { category: 'cartons', quantity: 2 }],
      minutesAgo: 6,
      // The receiver is deliberately not the owner: a demo where the two are
      // always the same person hides the whole receiver-code flow, and every
      // screen that shows "who is receiving this" looks right for the wrong
      // reason.
      receiver: { name: 'Nour Ibrahim', phone: '+201000000099' },
      notes: 'One washing machine and two cartons. Ground floor. Nour is taking delivery.',
    },
    // Every waiting job above prices into ربع نقل, and the driver who is approved
    // in the demo drives نص نقل - so his feed was empty and "he can take a job"
    // could not be shown at all. This one is a bigger load out of Giza, which is
    // where he is.
    {
      shipper: 'usr_shp_salma',
      pickup: 'zn_giza',
      dropoff: 'zn_dokki',
      items: [{ category: 'appliance', quantity: 2 }, { category: 'furniture', quantity: 3 }, { category: 'cartons', quantity: 6 }],
      minutesAgo: 19,
      receiver: { name: 'Salma Fathy', phone: '+201000000031' },
      notes: 'غسالة وتلاجة وكنبة واحدة. الدور التاني، الأسانسير شغال.',
    },
  ];

  for (const spec of WAITING_JOBS) {
    const waitingCreatedAt = now - spec.minutesAgo * MIN;
    const { job: waitingJob } = createJob({
      shipper: spec.shipper,
      driver: null,
      pickup: spec.pickup,
      dropoff: spec.dropoff,
      items: spec.items,
      createdAt: waitingCreatedAt,
      payment: 'cod',
      loadingHelp: false,
      stairs: 2,
      receiver: spec.receiver,
      notes: spec.notes,
    });
    applyTransition(db, waitingJob, 'requested', 'shipper', {
      actorId: spec.shipper,
      type: 'booked',
      payload: { paymentMethod: 'cod', biddable: Boolean(waitingJob.biddable) },
      at: iso(waitingCreatedAt + MIN),
    });
    const eligible = db
      .prepare(
        `SELECT count(*) AS n FROM drivers WHERE kyc_status = 'approved' AND vehicle_code = ? AND available = 1`,
      )
      .get(waitingJob.vehicle_code) as { n: number };
    recordEvent(db, {
      jobId: waitingJob.id,
      type: 'offered',
      actorRole: 'system',
      payload: {
        eligibleDrivers: eligible.n,
        vehicleCode: waitingJob.vehicle_code,
        biddable: Boolean(waitingJob.biddable),
      },
      at: iso(waitingCreatedAt + MIN),
    });
  }

  // ---- driver rating aggregates from the ratings that exist -----------------
  db.prepare(
    `UPDATE drivers SET
       rating_sum = (SELECT COALESCE(SUM(stars), 0) FROM ratings r WHERE r.driver_id = drivers.user_id),
       rating_count = (SELECT count(*) FROM ratings r WHERE r.driver_id = drivers.user_id)`,
  ).run();

  seedCasework(db, now);

  db.prepare('INSERT INTO migrations (id, name, applied_at) VALUES (2, ?, ?)').run('002_seed', nowIso());
}

/**
 * The complaint workflow, in the state a demo has to be able to show (Hassan's
 * demo cases 12-15): one complaint under review with a question waiting on the
 * customer, one complaint decided with the compensation recorded, and an appeal
 * against that decision.
 *
 * Data only: no transition runs here, because these states are reached over days
 * of a real case and replaying every step would mean seeding a whole week of
 * events for each one. The complaint that is open is the disputed job the seed
 * already builds; the decided one is a completed job whose complaint was upheld
 * after the fact, which is what actually happens.
 */
function seedCasework(db: DB, now: number): void {
  const open = db
    .prepare("SELECT id, shipper_id, dispute_raised_at FROM jobs WHERE dispute_flagged = 1 AND resolved_at IS NULL ORDER BY created_at DESC LIMIT 1")
    .get() as { id: string; shipper_id: string; dispute_raised_at: string | null } | undefined;

  if (open) {
    const at = open.dispute_raised_at ?? iso(now - 20 * HOUR);
    const requestId = newId('cir');
    const question = 'محتاجين صورة للكسر من قريب، وصورة الكرتونة زي ما وصلت.';
    db.prepare(
      `INSERT INTO complaint_info_requests (id, job_id, requested_by, body, status, created_at)
       VALUES (?, ?, ?, ?, 'open', ?)`,
    ).run(requestId, open.id, OPS_ID, question, at);
    recordEvent(db, {
      jobId: open.id,
      type: 'dispute_info_requested',
      actorId: OPS_ID,
      actorRole: 'ops',
      payload: { requestId, body: question },
      at,
    });
    db.prepare(
      `INSERT INTO app_notifications (id, user_id, kind, body, case_type, case_id, created_at)
       VALUES (?, ?, 'complaint_info_requested', ?, 'complaint', ?, ?)`,
    ).run(newId('ntf'), open.shipper_id, question, open.id, at);
  }

  // A decided complaint with its money recorded and an appeal against it. The job
  // stays 'disputed' - a decided complaint is still the move's dispute - so the
  // ledger and the proof checks are untouched.
  const decided = db
    .prepare(
      `SELECT j.id, j.shipper_id, j.dispute_raised_at, j.price_total FROM jobs j
        WHERE j.dispute_flagged = 0 AND j.status = 'completed'
        ORDER BY j.created_at ASC LIMIT 1`,
    )
    .get() as { id: string; shipper_id: string; dispute_raised_at: string | null; price_total: number } | undefined;
  if (!decided) return;

  const raisedAt = iso(now - 4 * DAY);
  const decidedAt = iso(now - 3 * DAY);
  const compensation = Math.min(150, Math.round(decided.price_total * 0.4));
  db.transaction(() => {
    db.prepare(
      `UPDATE jobs SET dispute_flagged = 1, dispute_reason = ?, dispute_raised_by = ?,
         dispute_raised_at = ?, dispute_outcome = 'upheld_shipper', dispute_note = ?,
         resolved_at = ?, resolved_by = ? WHERE id = ?`,
    ).run(
      'الترابيزة وصلت وفيها خدش كبير على السطح.',
      decided.shipper_id,
      raisedAt,
      'الخدش واضح في صور التسليم، والتعويض اتعتمد.',
      decidedAt,
      OPS_ID,
      decided.id,
    );
    recordEvent(db, {
      jobId: decided.id,
      type: 'dispute_raised',
      actorId: decided.shipper_id,
      actorRole: 'shipper',
      payload: { reason: 'الترابيزة وصلت وفيها خدش كبير على السطح.', category: 'damaged' },
      at: raisedAt,
    });
    recordEvent(db, {
      jobId: decided.id,
      type: 'dispute_resolved',
      actorId: OPS_ID,
      actorRole: 'ops',
      payload: { outcome: 'upheld_shipper', amount: compensation },
      at: decidedAt,
    });
    recordEvent(db, {
      jobId: decided.id,
      type: 'dispute_settlement',
      actorId: OPS_ID,
      actorRole: 'ops',
      payload: { amount: compensation, paidTo: 'shipper', status: 'pending' },
      at: decidedAt,
    });
    db.prepare(
      `INSERT INTO dispute_appeals (id, job_id, raised_by, reason, evidence, status, created_at,
         original_decision_by, original_decision_at)
       VALUES (?, ?, ?, ?, '[]', 'open', ?, ?, ?)`,
    ).run(
      newId('apl'),
      decided.id,
      decided.shipper_id,
      'التعويض مش كفاية، الخدش في وش الترابيزة مش في الجنب.',
      iso(now - 2 * DAY),
      OPS_ID,
      decidedAt,
    );
  })();

  // The Business demo workspace: one company, four people, every shipment state.
  // Written last so it can read the seeded drivers and zones, and inside the same
  // reset the demo database gets, so it can never land on production rows.
  seedBusiness(db);
}
