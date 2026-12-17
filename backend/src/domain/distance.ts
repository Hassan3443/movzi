import type { DB } from '../db/index.js';
import { ZONES, ZONE_DISTANCES, type Zone } from './zones.js';

const EARTH_RADIUS_KM = 6371;

/** Straight-line distance in km between two coordinates. */
export function haversineKm(a: { lat: number; lng: number }, b: { lat: number; lng: number }): number {
  const toRad = (d: number) => (d * Math.PI) / 180;
  const dLat = toRad(b.lat - a.lat);
  const dLng = toRad(b.lng - a.lng);
  const lat1 = toRad(a.lat);
  const lat2 = toRad(b.lat);
  const h =
    Math.sin(dLat / 2) ** 2 + Math.cos(lat1) * Math.cos(lat2) * Math.sin(dLng / 2) ** 2;
  return 2 * EARTH_RADIUS_KM * Math.asin(Math.sqrt(h));
}

/**
 * Road-distance factor applied to the straight line when a zone pair is not in the
 * table. Cairo's street grid runs about 28% longer than the crow flies.
 */
export const ROAD_FACTOR = 1.28;

export const round1 = (n: number): number => Math.round(n * 10) / 10;

export interface DistanceResult {
  km: number;
  source: 'table' | 'haversine';
}

function tableLookup(db: DB | null, from: string, to: string): number | null {
  if (db) {
    const row = db
      .prepare('SELECT km FROM zone_distances WHERE from_zone = ? AND to_zone = ?')
      .get(from, to) as { km: number } | undefined;
    if (row) return row.km;
  }
  const found = ZONE_DISTANCES.find(
    ([a, b]) => (a === from && b === to) || (a === to && b === from),
  );
  return found ? found[2] : null;
}

function zoneOf(id: string): Zone {
  const z = ZONES.find((x) => x.id === id);
  if (!z) throw new Error(`Unknown zone: ${id}`);
  return z;
}

/**
 * The single distance interface (SPEC §4: real routing is a later integration and
 * the interface is one function). Table first, haversine fallback second.
 */
export function distanceBetween(
  fromZoneId: string,
  toZoneId: string,
  db: DB | null = null,
): DistanceResult {
  if (fromZoneId === toZoneId) return { km: 0, source: 'table' };
  const tabled = tableLookup(db, fromZoneId, toZoneId);
  if (tabled !== null) return { km: round1(tabled), source: 'table' };
  const a = zoneOf(fromZoneId);
  const b = zoneOf(toZoneId);
  return { km: round1(haversineKm(a, b) * ROAD_FACTOR), source: 'haversine' };
}

/** Metres between a point and a zone centre. Used by the proof geofence. */
export function metresFromZone(point: { lat: number; lng: number }, zone: Zone): number {
  return haversineKm(point, zone) * 1000;
}
