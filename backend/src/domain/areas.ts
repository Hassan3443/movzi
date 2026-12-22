import type { DB } from '../db/index.js';
import { ApiError, badRequest } from '../lib/errors.js';
import { nowIso } from '../lib/time.js';

/**
 * The areas a driver takes work in (decision 1A).
 *
 * The list is a preference, not a permission: the vehicle class and the KYC approval
 * still decide what a driver may carry, and the area list only narrows which open
 * offers are shown. A job the driver has already accepted is never filtered out, so
 * changing the list can not take work away from someone who is on their way.
 */

interface ZoneRow {
  id: string;
  name: string;
  name_ar: string;
  city: string;
}

export interface AreaJson {
  id: string;
  name: string;
  nameAr: string;
  city: string;
}

export function supportedZones(db: DB): AreaJson[] {
  const rows = db
    .prepare('SELECT id, name, name_ar, city FROM zones ORDER BY name ASC')
    .all() as ZoneRow[];
  return rows.map((r) => ({ id: r.id, name: r.name, nameAr: r.name_ar, city: r.city }));
}

/** Every supported area: the behaviour a driver had before the preference existed. */
export function areasAll(db: DB, driverId: string): boolean {
  const row = db.prepare('SELECT areas_all FROM drivers WHERE user_id = ?').get(driverId) as
    | { areas_all: number }
    | undefined;
  return row ? row.areas_all !== 0 : true;
}

export function driverAreaIds(db: DB, driverId: string): string[] {
  const rows = db
    .prepare('SELECT zone_id FROM driver_areas WHERE driver_id = ? ORDER BY created_at ASC')
    .all(driverId) as { zone_id: string }[];
  return rows.map((r) => r.zone_id);
}

export function driverAreasJson(db: DB, driverId: string) {
  const all = areasAll(db, driverId);
  return {
    all,
    zoneIds: all ? [] : driverAreaIds(db, driverId),
    zones: supportedZones(db),
  };
}

export function setDriverAreas(
  db: DB,
  driverId: string,
  input: { all?: boolean; zoneIds?: string[] },
) {
  const wanted = input.zoneIds ? [...new Set(input.zoneIds)] : null;
  if (wanted) {
    const known = new Set(supportedZones(db).map((z) => z.id));
    for (const id of wanted) {
      if (!known.has(id)) throw badRequest(`zoneIds: unknown area "${id}"`);
    }
  }
  const all = input.all ?? (wanted ? wanted.length === 0 : areasAll(db, driverId));
  if (!all && (!wanted || wanted.length === 0)) {
    throw new ApiError(
      400,
      'areas_empty',
      'zoneIds: choose at least one area, or set all to true to take work everywhere',
    );
  }
  const at = nowIso();
  db.transaction(() => {
    if (wanted) {
      // The rows are rewritten, not appended: an area removed from the list must stop
      // offering work. The flag alone decides whether they are read.
      db.prepare('DELETE FROM driver_areas WHERE driver_id = ?').run(driverId);
      const insert = db.prepare(
        'INSERT INTO driver_areas (driver_id, zone_id, created_at) VALUES (?, ?, ?)',
      );
      for (const id of wanted) insert.run(driverId, id, at);
    }
    db.prepare('UPDATE drivers SET areas_all = ? WHERE user_id = ?').run(all ? 1 : 0, driverId);
  })();
  return driverAreasJson(db, driverId);
}

/**
 * The areas an open offer has to be picked up in. Empty means every area, and the
 * caller then adds no filter at all rather than a clause that matches nothing.
 */
export function openOfferAreas(db: DB, driverId: string): string[] {
  if (areasAll(db, driverId)) return [];
  return driverAreaIds(db, driverId);
}
