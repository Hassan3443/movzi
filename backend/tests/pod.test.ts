import { describe, expect, it } from 'vitest';
import { isPngBase64, validateProof } from '../src/domain/pod.js';
import { findZone } from '../src/domain/zones.js';

const heliopolis = findZone('zn_heliopolis')!;
const png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

const base = {
  otpVerified: true,
  photoCount: 2,
  conditionPhotoCount: 2,
  signature: png,
  point: { lat: heliopolis.lat + 0.0005, lng: heliopolis.lng },
  dropoffZone: heliopolis,
  geofenceMeters: 500,
};

describe('proof of delivery validation', () => {
  it('accepts a complete proof inside the geofence', () => {
    const result = validateProof(base);
    expect(result.ok).toBe(true);
    if (result.ok) expect(result.distanceM).toBeLessThan(500);
  });

  it('rejects an unverified OTP', () => {
    const result = validateProof({ ...base, otpVerified: false });
    expect(result.ok).toBe(false);
    if (!result.ok) {
      expect(result.code).toBe('pod_otp');
      expect(result.reason).toContain('OTP has not been verified');
    }
  });

  it('rejects zero photos and more than four', () => {
    const none = validateProof({ ...base, photoCount: 0 });
    expect(none.ok).toBe(false);
    if (!none.ok) expect(none.code).toBe('pod_photos');
    const many = validateProof({ ...base, photoCount: 5 });
    expect(many.ok).toBe(false);
    if (!many.ok) {
      expect(many.code).toBe('pod_photos');
      expect(many.reason).toContain('between 1 and 4');
    }
  });

  it('rejects a missing or non-PNG signature', () => {
    for (const signature of [undefined, null, '', 'not-a-png', 'data:image/png;base64,AAAA']) {
      const result = validateProof({ ...base, signature: signature as string | undefined });
      expect(result.ok).toBe(false);
      if (!result.ok) expect(result.code).toBe('pod_signature');
    }
    expect(isPngBase64(png)).toBe(true);
    expect(isPngBase64(`data:image/png;base64,${png}`)).toBe(true);
    expect(isPngBase64('aGVsbG8gd29ybGQ=')).toBe(false);
  });

  it('rejects a proof outside the 500 m geofence and reports the distance', () => {
    const result = validateProof({ ...base, point: { lat: 30.2, lng: 31.6 } });
    expect(result.ok).toBe(false);
    if (!result.ok) {
      expect(result.code).toBe('pod_geofence');
      expect(result.reason).toMatch(/\d+ m from the Heliopolis/);
      expect(result.reason).toContain('limit is 500 m');
      expect(result.distanceM).toBeGreaterThan(500);
    }
  });

  it('rejects a proof with no location at all', () => {
    const result = validateProof({ ...base, point: { lat: NaN, lng: NaN } });
    expect(result.ok).toBe(false);
    if (!result.ok) expect(result.code).toBe('pod_geofence');
  });

  it('accepts the boundary just inside 500 m and rejects just outside', () => {
    const inside = validateProof({ ...base, point: { lat: heliopolis.lat + 0.004, lng: heliopolis.lng } });
    expect(inside.ok).toBe(true);
    const outside = validateProof({ ...base, point: { lat: heliopolis.lat + 0.005, lng: heliopolis.lng } });
    expect(outside.ok).toBe(false);
  });
});
