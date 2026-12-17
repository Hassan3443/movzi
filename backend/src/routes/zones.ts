import type { FastifyInstance } from 'fastify';
import type { DB } from '../db/index.js';
import { ZONES } from '../domain/zones.js';
import { VEHICLES } from '../domain/vehicles.js';

export function registerZoneRoutes(app: FastifyInstance, db: DB) {
  app.get('/zones', async () => {
    const rows = db.prepare('SELECT id, name, name_ar, city, lat, lng FROM zones ORDER BY city, name').all() as {
      id: string;
      name: string;
      name_ar: string;
      city: string;
      lat: number;
      lng: number;
    }[];
    const source = rows.length
      ? rows.map((r) => ({ id: r.id, name: r.name, nameAr: r.name_ar, city: r.city, lat: r.lat, lng: r.lng }))
      : ZONES.map((z) => ({ id: z.id, name: z.name, nameAr: z.nameAr, city: z.city, lat: z.lat, lng: z.lng }));
    return source;
  });

  // Extra endpoint (not in API.md, documented in the README): the vehicle classes and
  // their prices, so the client does not hard-code the tariff.
  app.get('/vehicles', async () =>
    VEHICLES.map((v) => ({
      code: v.code,
      name: v.name,
      nameEn: v.nameEn,
      payloadKg: v.payloadKg,
      volumeM3: v.volumeM3,
      baseFare: v.baseFare,
      perKm: v.perKm,
      minimum: v.minimum,
      phase: v.phase,
      tagline: v.tagline,
      taglineAr: v.taglineAr,
    })),
  );
}
