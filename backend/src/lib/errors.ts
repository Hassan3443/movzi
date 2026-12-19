export type ErrorCode =
  | 'validation_error'
  | 'unauthorized'
  | 'forbidden'
  | 'not_found'
  | 'conflict'
  | 'illegal_transition'
  | 'quote_expired'
  | 'quote_already_used'
  | 'quote_immutable'
  | 'proof_rejected'
  | 'pod_otp'
  | 'pod_photos'
  | 'pod_condition'
  | 'condition_required'
  | 'pod_stale'
  | 'pod_signature'
  | 'pod_geofence'
  | 'otp_invalid'
  | 'otp_expired'
  | 'otp_locked'
  | 'rate_limited'
  | 'invalid_phone'
  | 'pod_otp_locked'
  | 'idempotency_conflict'
  | 'return_leg_unavailable'
  | 'return_leg_exists'
  | 'return_leg_chain'
  | 'return_leg_corridor'
  | 'return_leg_in_flight'
  | 'return_not_allowed'
  | 'return_not_required'
  | 'return_already_recorded'
  | 'already_collected'
  | 'nothing_to_collect'
  | 'kyc_required'
  | 'paper_not_reviewed'
  | 'account_closed'
  | 'open_move'
  | 'money_owed'
  | 'dispute_not_allowed'
  | 'already_disputed'
  | 'dispute_already_resolved'
  | 'commission_cap_reached'
  | 'payout_below_minimum'
  | 'payout_already_open'
  | 'payout_unavailable'
  | 'payout_already_paid'
  | 'payout_released'
  | 'payload_too_large'
  | 'internal_error';

export class ApiError extends Error {
  status: number;
  code: ErrorCode;
  details?: unknown;
  constructor(status: number, code: ErrorCode, message: string, details?: unknown) {
    super(message);
    this.status = status;
    this.code = code;
    this.details = details;
  }
  toBody() {
    // `details` is what a caller needs to act on a refusal it did not cause - the
    // decision another reviewer already saved, for instance. Omitted when absent, so
    // every existing error body stays exactly as it was.
    return {
      error: {
        code: this.code,
        message: this.message,
        ...(this.details === undefined ? {} : { details: this.details }),
      },
    };
  }
}

export const badRequest = (m: string, d?: unknown) => new ApiError(400, 'validation_error', m, d);
export const unauthorized = (m = 'Missing or invalid bearer token') =>
  new ApiError(401, 'unauthorized', m);
export const forbidden = (m = 'You do not have access to this resource') =>
  new ApiError(403, 'forbidden', m);
export const notFound = (m = 'Not found') => new ApiError(404, 'not_found', m);
export const conflict = (m: string, code: ErrorCode = 'conflict', details?: unknown) =>
  new ApiError(409, code, m, details);
export const unprocessable = (m: string, code: ErrorCode = 'validation_error') =>
  new ApiError(422, code, m);
