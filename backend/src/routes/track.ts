import type { FastifyInstance } from 'fastify';
import type { DB } from '../db/index.js';
import { notFound } from '../lib/errors.js';
import type { JobRow } from '../domain/jobs.js';
import { findZone } from '../domain/zones.js';

/**
 * The receiver's link: no account, no session, no app. The credential in the URL is a
 * random tracking token minted with the job, never the job id.
 *
 * It is deliberately narrow. It answers the three questions the person at the door has
 * (where is it, what state is it in, who is bringing it) and nothing else: no phone
 * numbers, no street addresses, no prices, no other jobs on the account.
 *
 * It never carries the delivery code. That code exists so the driver cannot finish the
 * move alone, and anyone holding this link is not necessarily the receiver: links get
 * forwarded. The receiver reads the code in their own app, which needs a session.
 *
 * The job id was the credential once. It is not any more: a job id is handed to every
 * driver the job is offered to, so a driver who lost it could keep watching whoever won.
 * The token is 128 random bits, it is shown only to the shipper who booked the job and to
 * ops, and it is resolved here and nowhere else. There is no account behind it, so the
 * route is rate limited per client and never cached.
 */
export function registerTrackRoutes(app: FastifyInstance, db: DB) {
  app.get(
    '/track/:token',
    { config: { rateLimit: { max: 120, timeWindow: '1 minute' } } },
    async (req, reply) => {
      reply.header('cache-control', 'no-store');

      const { token } = req.params as { token: string };
      const job = db
        .prepare('SELECT * FROM jobs WHERE tracking_token = ?')
        .get(token) as JobRow | undefined;
      if (!job) throw notFound('This tracking link is not valid');

      const pickup = findZone(job.pickup_zone_id);
      const dropoff = findZone(job.dropoff_zone_id);
      const driver = job.driver_id
        ? (db.prepare('SELECT name FROM users WHERE id = ?').get(job.driver_id) as { name: string } | undefined)
        : undefined;

      // Where the van was last seen, for the map on the receiver's page. Only while it is on
      // the road: at_pickup and loaded put a moving dot on the shipper's own doorstep in a
      // link that gets forwarded, and a delivered move has no van to watch.
      const ON_THE_ROAD = ['en_route_pickup', 'in_transit'];
      const lastPosition = ON_THE_ROAD.includes(job.status)
        ? ((db
            .prepare('SELECT lat, lng, at FROM job_track WHERE job_id = ? ORDER BY seq DESC LIMIT 1')
            .get(job.id) as { lat: number; lng: number; at: string } | undefined) ?? null)
        : null;

      return {
        // No job id: it is an identifier other routes treat as sensitive, and the page never
        // reads it. The token in the URL is the whole credential.
        status: job.status,
        pickup: {
          name: pickup?.name ?? job.pickup_zone_id,
          nameAr: pickup?.nameAr ?? job.pickup_zone_id,
          city: pickup?.city ?? '',
        },
        dropoff: {
          name: dropoff?.name ?? job.dropoff_zone_id,
          nameAr: dropoff?.nameAr ?? job.dropoff_zone_id,
          city: dropoff?.city ?? '',
        },
        // The first name only: the receiver knows who is coming without the link
        // handing out a full name and phone to anyone who forwards it.
        driverName: driver ? driver.name.split(' ')[0] : null,
        vehicleCode: job.vehicle_code,
        lastPosition,
        // The two ends of the route, as the map draws them. They are zone centres, which is
        // what the product has always used for a move, and the link already names the zones.
        pickupPoint: pickup ? { lat: pickup.lat, lng: pickup.lng } : null,
        dropoffPoint: dropoff ? { lat: dropoff.lat, lng: dropoff.lng } : null,
        scheduledAt: job.scheduled_at,
        updatedAt: job.updated_at,
        deliveredAt: job.delivered_at,
        isReturnLeg: Boolean(job.is_return_leg),
      };
    },
  );
}
