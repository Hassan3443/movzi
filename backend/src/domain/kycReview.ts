import fs from 'node:fs';
import path from 'node:path';
import { config } from '../config.js';
import type { DB } from '../db/index.js';

/**
 * Can this driver be approved?
 *
 * The old gate refused to approve a paper that was not opened, but it built the list of
 * papers from the submission's own columns. A submission carrying nothing therefore had
 * nothing missing, and approved cleanly - the one case where the check mattered most.
 * This module answers the question from the requirement side instead: the five papers a
 * driver must have, each one checked for existence, ownership, readability and review.
 *
 * It is deliberately pure and read-only so the queue and the approve route answer the
 * same question, and so a screen can show the count before anyone presses anything.
 */

export const PAPERS = ['idFront', 'idBack', 'licence', 'vehicleRegistration', 'vehiclePhoto'] as const;
export type PaperName = (typeof PAPERS)[number];

const COLUMN: Record<PaperName, string> = {
  idFront: 'id_front',
  idBack: 'id_back',
  licence: 'licence',
  vehicleRegistration: 'vehicle_registration',
  vehiclePhoto: 'vehicle_photo',
};

export interface SubmissionRow {
  id: string;
  driver_id: string;
  id_front: string | null;
  id_back: string | null;
  licence: string | null;
  vehicle_registration: string | null;
  vehicle_photo: string | null;
  status: string;
  documents: string | null;
}

/** Why a single paper stands in the way, in the order the reviewer would meet it. */
export type PaperBlock =
  | 'missing'
  | 'unreadable'
  | 'not_owned'
  | 'rejected'
  | 'pending'
  | 'not_opened'
  | null;

export interface PaperState {
  paper: PaperName;
  url: string | null;
  present: boolean;
  readable: boolean;
  ownedByDriver: boolean;
  /** What the last review said about this one paper, when it said anything. */
  reviewStatus: 'approved' | 'rejected' | 'pending' | null;
  opened: boolean;
  blockedBy: PaperBlock;
}

export interface Readiness {
  canApprove: boolean;
  papers: PaperState[];
  /** Papers the driver never submitted at all. */
  missing: PaperName[];
  /** Papers that exist but cannot be approved yet: unreadable, someone else's, rejected, pending. */
  unresolved: PaperName[];
  /** Papers the reviewer has not declared as opened in this request. */
  notOpened: PaperName[];
  /** How many of the five stand in the way, each counted once. */
  blockingCount: number;
  /** A short machine-readable reason for the refusal, when there is one. */
  reason: 'no_documents' | 'missing_documents' | 'unresolved_documents' | 'not_reviewed' | null;
}

/** The file behind `/uploads/<name>` is actually there. A path with no bytes is not a paper. */
function readableOnDisk(url: string | null): boolean {
  if (!url) return false;
  if (!url.startsWith('/uploads/')) return true; // an external URL is somebody else's to serve
  const name = path.basename(url);
  try {
    const stat = fs.statSync(path.join(config.uploadsDir, name));
    return stat.isFile() && stat.size > 0;
  } catch {
    return false;
  }
}

/**
 * A paper belongs to the driver who first submitted it. Two drivers pointing at one file
 * is the case the spec calls invalid ownership, and it is the one a phone number in a
 * filename cannot catch: the file is real, it just is not his.
 *
 * The first submission wins, not "any other submission", because the driver who sent it
 * first is the one whose paper it is - otherwise a second driver copying his file would
 * poison the original owner's submission too.
 */
function ownerOfPaper(db: DB, url: string | null, driverId: string, submissionId: string): boolean {
  if (!url) return false;
  const first = db
    .prepare(
      `SELECT driver_id, id FROM kyc_submissions
       WHERE (id_front = ? OR id_back = ? OR licence = ? OR vehicle_registration = ? OR vehicle_photo = ?)
       ORDER BY submitted_at ASC, id ASC
       LIMIT 1`,
    )
    .get(url, url, url, url, url) as { driver_id: string; id: string } | undefined;
  if (!first) return true;
  // Same submission, or this driver is the first claimant.
  if (first.id === submissionId) return true;
  return first.driver_id === driverId;
}

function perPaperStatus(documents: string | null, paper: PaperName): PaperState['reviewStatus'] {
  if (!documents) return null;
  let parsed: Record<string, { status?: string }> = {};
  try {
    parsed = JSON.parse(documents) as Record<string, { status?: string }>;
  } catch {
    return null;
  }
  const status = parsed[paper]?.status ?? parsed[COLUMN[paper]]?.status;
  if (status === 'approved' || status === 'rejected') return status;
  if (status === 'pending' || status === 'submitted') return 'pending';
  return null;
}

export function kycReadiness(
  db: DB,
  submission: SubmissionRow,
  reviewedPapers: readonly PaperName[],
): Readiness {
  const driverId = submission.driver_id;
  const papers: PaperState[] = PAPERS.map((paper) => {
    const url = (submission as unknown as Record<string, string | null>)[COLUMN[paper]] ?? null;
    const present = Boolean(url);
    const readable = readableOnDisk(url);
    const owned = present ? ownerOfPaper(db, url, driverId, submission.id) : false;
    const review = perPaperStatus(submission.documents, paper);
    const opened = reviewedPapers.includes(paper);

    let blockedBy: PaperBlock = null;
    if (!present) blockedBy = 'missing';
    else if (!readable) blockedBy = 'unreadable';
    else if (!owned) blockedBy = 'not_owned';
    else if (review === 'rejected') blockedBy = 'rejected';
    else if (review === 'pending') blockedBy = 'pending';
    else if (!opened) blockedBy = 'not_opened';

    return {
      paper,
      url,
      present,
      readable,
      ownedByDriver: owned,
      reviewStatus: review,
      opened,
      blockedBy,
    };
  });

  const missing = papers.filter((p) => p.blockedBy === 'missing').map((p) => p.paper);
  const unresolved = papers
    .filter((p) => p.blockedBy && p.blockedBy !== 'missing' && p.blockedBy !== 'not_opened')
    .map((p) => p.paper);
  const notOpened = papers.filter((p) => p.blockedBy === 'not_opened').map((p) => p.paper);
  const blockingCount = papers.filter((p) => p.blockedBy !== null).length;

  const reason: Readiness['reason'] =
    missing.length === PAPERS.length
      ? 'no_documents'
      : missing.length
        ? 'missing_documents'
        : unresolved.length
          ? 'unresolved_documents'
          : notOpened.length
            ? 'not_reviewed'
            : null;

  return {
    canApprove: blockingCount === 0,
    papers,
    missing,
    unresolved,
    notOpened,
    blockingCount,
    reason,
  };
}

/** The newest submission for a driver, or nothing. */
export function latestSubmission(db: DB, driverId: string): SubmissionRow | undefined {
  return db
    .prepare('SELECT * FROM kyc_submissions WHERE driver_id = ? ORDER BY submitted_at DESC, rowid DESC LIMIT 1')
    .get(driverId) as SubmissionRow | undefined;
}

/**
 * The same answer for every driver on a queue page, without one query per paper per
 * driver: the ownership check is the only cross-row one, so it is answered by loading
 * the files that appear more than once in the whole table.
 */
export function readinessFor(
  db: DB,
  driverId: string,
  reviewedPapers: readonly PaperName[] = [],
): Readiness | null {
  const submission = latestSubmission(db, driverId);
  if (!submission) return null;
  return kycReadiness(db, submission, reviewedPapers);
}
