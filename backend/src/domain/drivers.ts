import type { DB } from '../db/index.js';

export function driverProfileJson(db: DB, userId: string) {
  const row = db
    .prepare(
      `SELECT d.*, f.name AS fleet_name, f.owner_user_id AS fleet_owner
       FROM drivers d LEFT JOIN fleets f ON f.id = d.fleet_id WHERE d.user_id = ?`,
    )
    .get(userId) as
    | {
        user_id: string;
        vehicle_code: string | null;
        plate: string | null;
        kyc_status: string;
        kyc_reason: string | null;
        available: number;
        zone_id: string | null;
        fleet_id: string | null;
        fleet_name: string | null;
        fleet_owner: string | null;
        rating_sum: number;
        rating_count: number;
        created_at: string;
      }
    | undefined;
  if (!row) return null;

  const submission = db
    .prepare(
      `SELECT id, status, reason, documents, id_front, id_back, licence, vehicle_registration,
              vehicle_photo, submitted_at, reviewed_at FROM kyc_submissions
       WHERE driver_id = ? ORDER BY submitted_at DESC LIMIT 1`,
    )
    .get(userId) as
    | {
        id: string;
        status: string;
        reason: string | null;
        documents: string | null;
        id_front: string | null;
        id_back: string | null;
        licence: string | null;
        vehicle_registration: string | null;
        vehicle_photo: string | null;
        submitted_at: string;
        reviewed_at: string | null;
      }
    | undefined;

  return {
    userId: row.user_id,
    vehicleCode: row.vehicle_code,
    plate: row.plate,
    kycStatus: row.kyc_status,
    kycReason: row.kyc_reason,
    available: Boolean(row.available),
    zoneId: row.zone_id,
    fleetId: row.fleet_id,
    fleetName: row.fleet_name,
    fleetOwnerUserId: row.fleet_owner,
    rating: row.rating_count ? Math.round((row.rating_sum / row.rating_count) * 10) / 10 : null,
    ratingCount: row.rating_count,
    createdAt: row.created_at,
    kycSubmission: submission
      ? {
          id: submission.id,
          status: submission.status,
          reason: submission.reason,
          documents: submission.documents
            ? (JSON.parse(submission.documents) as Record<
                string,
                { status: string; reason?: string }
              >)
            : null,
          paperUrls: {
            id_front: submission.id_front,
            id_back: submission.id_back,
            licence: submission.licence,
            vehicle_registration: submission.vehicle_registration,
            vehicle_photo: submission.vehicle_photo,
          },
          submittedAt: submission.submitted_at,
          reviewedAt: submission.reviewed_at,
        }
      : null,
  };
}
