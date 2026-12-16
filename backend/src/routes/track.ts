import type { FastifyInstance } from 'fastify';
import type { DB } from '../db/index.js';
import { notFound } from '../lib/errors.js';
import { loadJob } from '../domain/jobs.js';
import { findZone } from '../domain/zones.js';

/** States where the receiver still needs the code and the driver's name. */
const LIVE = ['requested', 'assigned', 'en_route_pickup', 'at_pickup', 'loaded', 'in_transit', 'at_dropoff'];

/**
 * The receiver's link: no account, no token, no app.
 *
 * It is deliberately narrow. It answers the four questions the person at the
 * door has (where is it, what state is it in, who is bringing it, what is the
 * code) and nothing else: no phone numbers, no street addresses, no prices, no
 * other jobs on the account. The job id is an unguessable ULID, which is what
 * makes the link shareable at all.
 */
export function registerTrackRoutes(app: FastifyInstance, db: DB) {
  app.get('/track/:jobId', async (req) => {
    const { jobId } = req.params as { jobId: string };
    const job = loadJob(db, jobId);
    if (!job) throw notFound('This tracking link is not valid');

    const pickup = findZone(job.pickup_zone_id);
    const dropoff = findZone(job.dropoff_zone_id);
    const driver = job.driver_id
      ? (db.prepare('SELECT name FROM users WHERE id = ?').get(job.driver_id) as { name: string } | undefined)
      : undefined;
    const live = LIVE.includes(job.status);

    return {
      jobId: job.id,
      status: job.status,
      pickup: { name: pickup?.name ?? job.pickup_zone_id, nameAr: pickup?.nameAr ?? job.pickup_zone_id, city: pickup?.city ?? '' },
      dropoff: { name: dropoff?.name ?? job.dropoff_zone_id, nameAr: dropoff?.nameAr ?? job.dropoff_zone_id, city: dropoff?.city ?? '' },
      // The first name only: the receiver knows who is coming without the link
      // handing out a full name and phone to anyone who forwards it.
      driverName: driver ? driver.name.split(' ')[0] : null,
      otp: live ? job.pod_otp : null,
      vehicleCode: job.vehicle_code,
      scheduledAt: job.scheduled_at,
      updatedAt: job.updated_at,
      deliveredAt: job.delivered_at,
      isReturnLeg: Boolean(job.is_return_leg),
    };
  });
}
