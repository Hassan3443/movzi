/**
 * Proof of delivery (SPEC §3 P0): receiver OTP, geofence, photos, signature.
 * Each check is independent and returns its own reason, so a rejected proof tells the
 * driver exactly what to fix.
 */
import type { Zone } from './zones.js';
import { metresFromZone } from './distance.js';

export type PodFailureCode = 'pod_otp' | 'pod_photos' | 'pod_condition' | 'pod_signature' | 'pod_geofence';

export interface PodInput {
  otpVerified: boolean;
  photoCount: number;
  /** Photos of the goods at pickup, captured before loading: the baseline for a dispute. */
  conditionPhotoCount: number;
  /**
   * The driver confirmed he cannot take a delivery photo - camera denied, held by
   * another app, broken lens. A device fault must not trap a delivery, so the
   * check passes and the job records that it was waived.
   */
  photosWaived?: boolean;
  signature: string | null | undefined;
  point: { lat: number; lng: number };
  dropoffZone: Zone;
  geofenceMeters: number;
}

export type PodCheck =
  | { ok: true; distanceM: number }
  | { ok: false; code: PodFailureCode; reason: string; distanceM: number | null };

const PNG_MAGIC = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);

export function isPngBase64(value: string): boolean {
  const raw = value.replace(/^data:image\/png;base64,/, '').replace(/\s+/g, '');
  if (!raw) return false;
  let buf: Buffer;
  try {
    buf = Buffer.from(raw, 'base64');
  } catch {
    return false;
  }
  return buf.length > 8 && buf.subarray(0, 8).equals(PNG_MAGIC);
}

export function validateProof(input: PodInput): PodCheck {
  const distanceM =
    Number.isFinite(input.point?.lat) && Number.isFinite(input.point?.lng)
      ? Math.round(metresFromZone(input.point, input.dropoffZone))
      : null;

  if (!input.otpVerified) {
    return {
      ok: false,
      code: 'pod_otp',
      reason:
        'The receiver OTP has not been verified for this job. Verify the 4-digit code from the receiver before capturing proof.',
      distanceM,
    };
  }

  if (!input.photosWaived && (!Number.isFinite(input.photoCount) || input.photoCount < 1)) {
    return {
      ok: false,
      code: 'pod_photos',
      reason: 'At least one geotagged photo is required (1 to 4 photos).',
      distanceM,
    };
  }

  if (input.photoCount > 4) {
    return {
      ok: false,
      code: 'pod_photos',
      reason: `Too many photos (${input.photoCount}). Upload between 1 and 4.`,
      distanceM,
    };
  }

  if (!Number.isFinite(input.conditionPhotoCount) || input.conditionPhotoCount < 1) {
    return {
      ok: false,
      code: 'pod_condition',
      reason:
        'No pickup condition photos on this job. Capture the goods at pickup (POST /jobs/{id}/condition) before loading, so a damage claim has a baseline.',
      distanceM,
    };
  }

  if (input.conditionPhotoCount > 4) {
    return {
      ok: false,
      code: 'pod_condition',
      reason: `Too many condition photos (${input.conditionPhotoCount}). Upload between 1 and 4.`,
      distanceM,
    };
  }

  if (!input.signature || !isPngBase64(input.signature)) {
    return {
      ok: false,
      code: 'pod_signature',
      reason: 'A receiver signature is required as PNG data (data:image/png;base64,... or raw base64).',
      distanceM,
    };
  }

  if (distanceM === null) {
    return {
      ok: false,
      code: 'pod_geofence',
      reason: 'Proof location is missing: send lat and lng with the proof.',
      distanceM: null,
    };
  }

  if (distanceM > input.geofenceMeters) {
    return {
      ok: false,
      code: 'pod_geofence',
      reason: `Proof location is ${distanceM} m from the ${input.dropoffZone.name} dropoff zone; the limit is ${input.geofenceMeters} m.`,
      distanceM,
    };
  }

  return { ok: true, distanceM };
}
