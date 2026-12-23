export type ErrorCode =
  | 'validation_error'
  | 'unauthorized'
  | 'forbidden'
  | 'not_found'
  | 'conflict'
  | 'dispute_resolved'
  | 'adjustment_not_allowed'
  | 'driver_busy'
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
  | 'kyc_no_documents'
  | 'kyc_missing_documents'
  | 'kyc_unresolved_documents'
  | 'already_decided'
  | 'info_request_open'
  | 'no_info_request'
  | 'info_already_answered'
  | 'assigned_to_other'
  | 'account_closed'
  | 'open_move'
  | 'money_owed'
  | 'dispute_not_allowed'
  | 'receipt_not_confirmable'
  | 'receipt_needs_evidence'
  | 'receipt_needs_verification'
  | 'receipt_needs_payment'
  | 'already_disputed'
  | 'dispute_already_resolved'
  | 'commission_cap_reached'
  | 'payout_below_minimum'
  | 'payout_already_open'
  | 'payout_unavailable'
  | 'payout_already_paid'
  | 'payout_released'
  | 'payload_too_large'
  // The four decisions: areas, cash at the door, appeals, and the paged queues.
  | 'areas_empty'
  | 'note_required'
  | 'reason_required'
  | 'cash_not_applicable'
  | 'cash_already_confirmed'
  | 'cash_too_early'
  | 'cash_collection_required'
  | 'appeal_no_complaint'
  | 'appeal_not_resolved'
  | 'appeal_already_appealed'
  | 'appeal_window_closed'
  | 'appeal_unavailable'
  | 'appeal_already_decided'
  | 'appeal_needs_another_operator'
  | 'settlement_exists'
  // MOVZI Business (Dec 21 2026): the refusals a company workflow can produce.
  | 'org_suspended'
  | 'role_forbidden'
  | 'member_inactive'
  | 'member_not_operational'
  | 'code_not_due'
  | 'not_assigned'
  | 'receipt_not_confirmable'
  | 'owner_required'
  | 'last_owner'
  | 'already_member'
  | 'invitation_not_pending'
  | 'invitation_expired'
  | 'invitation_wrong_user'
  | 'cargo_over_capacity'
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
