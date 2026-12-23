import type { DB } from '../db/index.js';
import { conflict, notFound } from '../lib/errors.js';
import { newPodOtp } from '../lib/ids.js';
import { loadJob, recordEvent } from './jobs.js';

export const OTP_MAX_ATTEMPTS = 5;

// Keep the audit trail across rotations, including events within the same millisecond.
export function deliveryFailures(db: DB, id: string): number {
  return (db.prepare(`SELECT COUNT(*) AS n FROM job_events WHERE job_id=? AND type='pod_otp_failed'
    AND rowid > COALESCE((SELECT MAX(rowid) FROM job_events WHERE job_id=? AND type='pod_otp_rotated'),0)`)
    .get(id, id) as {n: number}).n;
}

export function rotateLockedCode(db: DB, id: string, actor: {id:string; role:'admin'|'ops'}, reason: string) {
  return db.transaction(() => {
    const job = loadJob(db, id);
    if (!job) throw notFound('Job not found');
    if (job.status !== 'at_dropoff' || job.pod_otp_verified_at || deliveryFailures(db,id) < OTP_MAX_ATTEMPTS) {
      throw conflict('Only locked, unverified delivery codes can be replaced.');
    }
    let code = newPodOtp();
    while (code === job.pod_otp) code = newPodOtp();
    db.prepare('UPDATE jobs SET pod_otp=?, updated_at=? WHERE id=?').run(code, new Date().toISOString(), id);
    recordEvent(db, {jobId:id, type:'pod_otp_rotated', actorId:actor.id, actorRole:actor.role, payload:{reason}});
    return { rotated: true };
  }).immediate();
}
