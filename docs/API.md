# MOVZI API v1 — as built

Base path `/api/v1`. JSON in, JSON out. `Authorization: Bearer <token>`.
Money is EGP as whole integers. Timestamps are ISO-8601 UTC. Errors are
`{ "error": { "code": "...", "message": "..." } }` with 400/401/403/404/409/422.

This file is the contract in `API.md` plus the endpoints added while building it
(marked **added**), and the exact shapes the implementation returns.

## Auth

`POST /auth/otp/request` — `{ phone }` → `{ requestId, expiresAt, devCode? }`
`devCode` is present only when `MOVZI_DEV=1`. Egyptian mobile numbers only
(`+201xxxxxxxxx` or `01xxxxxxxxx`).

`POST /auth/otp/verify` — `{ requestId, code, role?, name? }` →
`{ token, user: { id, phone, name, role } }`. `role` defaults to `shipper`; a new
`driver` gets a driver profile in `pending_kyc`. `ops`/`admin` cannot self-register (403);
they are seeded or provisioned.

`GET /me` → `{ user: { id, phone, name, role, companyName, isB2b, createdAt }, driverProfile? }`

**added** `GET /demo/accounts` → `[{ phone, name, role, label, labelAr, note, noteAr }]`.
Dev only (404 otherwise); powers the demo's one-tap sign-in.

## Zones and vehicles

`GET /zones` → `[{ id, name, nameAr, city, lat, lng }]` — 14 seeded zones. Public.

**added** `GET /vehicles` → `[{ code, name, nameEn, payloadKg, volumeM3, baseFare, perKm, minimum, phase, tagline, taglineAr }]`. Public.

## Quotes

`POST /quotes` (shipper) — body
`{ pickupZoneId, dropoffZoneId, pickupAddress, dropoffAddress, scheduledAt, items[], needsLoadingHelp, stairsFloors, photoIds }`
where an item is `{ category, quantity, lengthCm?, widthCm?, heightCm?, weightKg? }` →
`{ quoteId, expiresAt, distanceKm, vehicle: { code, name, nameEn, reason, payloadKg, volumeM3 },
lineItems: [{ label, labelAr, amount }], subtotal, total, commission, driverPayout,
alternatives: [{ vehicleCode, name, nameEn, total, driverPayout, reason }],
returnLeg: { available, priceFrom?, note? },
estimate: { volumeM3, weightKg, overflow, items, notes, reasonAr, distanceSource },
pickup: { zoneId, zoneName, city, address }, dropoff: {...}, scheduledAt, needsLoadingHelp,
stairsFloors, photoIds, status, createdAt }`

`GET /quotes/:id` (shipper owner, ops) → the same shape.

`POST /quotes/:id/photos` (shipper owner, ops) — multipart, one file part →
`{ photoId, url, width, height }`. Files are stored under `data/uploads/` and served at
`GET /uploads/:file`.

## Jobs

`POST /jobs` (shipper) — `{ quoteId, paymentMethod: "cod"|"online", receiverName, receiverPhone, notes? }`
→ the job (with `events`), status `requested`. A quote can be booked once (`409 quote_already_used`)
and expires after `MOVZI_QUOTE_TTL_MINUTES`.

`GET /jobs?status=&cursor=&limit=` → `{ jobs: [...], nextCursor }`. Scoped: shipper sees their
jobs; a driver sees their jobs plus unassigned `requested` jobs in their vehicle class; ops sees
all. `status` accepts a comma-separated list.

`GET /jobs/:id` → the job with `events`, `proof`, `rating`, `actions`.
`403` for another shipper's job or another driver's job.

Job shape:
```
{ id, status, quoteId, shipperId, driverId, driver: { id, name, phone, vehicleCode, plate,
  kycStatus, rating, ratingCount, fleetId, fleetName } | null,
  paymentMethod, receiver: { name, phone }, notes,
  pickup: { zoneId, zoneName, zoneNameAr, city, lat, lng, address|null },
  dropoff: { ... }, scheduledAt, distanceKm, vehicle: { code },
  items: [...], pricing: { lineItems, subtotal, total, commission, driverPayout },
  returnLeg, parentJobId, isReturnLeg, returnLegJobId, biddable,
  podOtp (shipper + ops only), podOtpVerified, createdAt, updatedAt, assignedAt, pickedUpAt,
  deliveredAt, completedAt, cancelledAt, cancelReason, onTime,
  dispute: { flagged, reason, outcome, note, resolvedAt } | null,
  rating: { stars, tags, comment, createdAt } | null,
  proof: { id, photos[], signatureUrl, lat, lng, distanceM, otpVerified, createdAt, acceptedAt } | null,
  actions: { canAccept, canAdvance[], canCancel, canRate, canSubmitProof },
  events?: [{ id, type, actorId, actorRole, from, to, payload, at }] }
```

`POST /jobs/:id/accept` (driver) → job in `assigned`. Requires approved KYC, matching vehicle
class, commission below the cap.
`POST /jobs/:id/bid` (driver) — `{ amount }` → `{ bidId, jobId, driverId, amount, status }`.
Only on `biddable` jobs still `requested`.
`POST /jobs/:id/advance` (driver) — `{ to: "en_route_pickup"|"at_pickup"|"loaded"|"in_transit"|"at_dropoff" }`.
An illegal edge is `409 illegal_transition` with a message naming both states and the legal moves.
`POST /jobs/:id/cancel` (shipper before `loaded`, ops before `delivered`) — `{ reason }`.
`POST /jobs/:id/location` (driver) — `{ lat, lng, at? }` → `{ ok, point }`.
`GET /jobs/:id/track` → `{ jobId, status, points: [{ lat, lng, at, seq }], last }`.

**added** `POST /jobs/:id/return-leg` (shipper owner, ops) —
`{ pickupZoneId, dropoffZoneId, scheduledAt, pickupAddress?, dropoffAddress? }` → a new job
with `parentJobId`, `isReturnLeg: true`, priced at `perKm × km × 0.6` (no base fare, no minimum),
same 15% split, status `requested`. `409 return_leg_unavailable` when the quote had no return leg,
`409 return_leg_exists` for a second leg, `409 illegal_transition` once the parent is
`completed`/`cancelled`/`expired`. The parent exposes `returnLegJobId`.

## Proof of delivery

`POST /jobs/:id/pod/otp` (assigned driver) — `{ code }` → `{ ok: true, verifiedAt }`, else
`422 pod_otp`.
`POST /jobs/:id/pod` (assigned driver) — multipart: `photos` 1–4 (delivery),
`conditionPhotos` 1–4 (**pickup condition**, required: the baseline for a damage claim),
`signature` (PNG bytes or a `data:image/png;base64,...` field), `lat`, `lng`, optional
`capturedAt`. Valid at `at_dropoff`, with the OTP verified and the point within
`MOVZI_POD_GEOFENCE_METERS` (500 m) of the dropoff zone. On failure: `422` with code
`pod_otp` | `pod_photos` | `pod_condition` | `pod_signature` | `pod_geofence` and a
human-readable reason. On success → `{ id, jobId, photos[], conditionPhotos[],
signatureUrl, lat, lng, distanceM, otpVerified, capturedAt, createdAt, acceptedAt, job }`;
the job becomes `delivered` then `completed` and the ledger rows are written.

**Offline queue.** The driver's device may capture the proof with no signal, so the proof can
arrive before the `at_dropoff` ping. A proof is accepted while the job is `at_dropoff`, and also
while it is still `in_transit` when `capturedAt` is within **2 hours** of arrival; the server
then replays the `in_transit → at_dropoff` edge as `system` (`at_dropoff_replayed` event) and
completes normally. Older than 2 hours is `409 pod_stale`. The device shows "delivered" locally
and the server agrees when the queue drains.

`POST /jobs/:id/adjustment` (assigned driver or ops) — `{ kind: "stairs"|"loading"|"waiting"|"other",
amount, note }` → the job with a **pending** adjustment. It does not change any price.
`POST /jobs/:id/adjustment/:adjustmentId/decide` (shipper owner or ops) — `{ approve, note? }`.
Declining changes nothing. Approving adds `amount` to `pricing.total` and `pricing.driverPayout`
(the charge passes through to the driver in full) and writes an `adjustment` ledger row.
A booked quote is immutable: `POST /quotes/:id/photos` after booking is `409 quote_immutable`.
`POST /jobs/:id/rating` (shipper) — `{ stars: 1..5, tags?, comment? }` after `completed` →
`{ id, jobId, stars, tags, comment, createdAt, flaggedForOps, driverRating, driverRatingCount }`.
Below 3 stars flags the job for ops.

## Driver

`GET /driver/profile` → `{ user, driverProfile, zone, wallet }`
`PATCH /driver/profile` — `{ vehicleCode?, plate?, photoId? }` → `{ driverProfile }`
`POST /driver/kyc` — multipart `idFront`, `idBack`, `licence`, `vehicleRegistration`,
`vehiclePhoto` plus fields `vehicleCode`, `plate` → `{ submission, driverProfile }` (status `submitted`)
`GET /driver/wallet` → `{ balance, pendingPayout, commissionOwed, commissionCap, currency, jobsCompleted, lifetimeEarnings, entries: [{ id, jobId, kind, amount, channel, status, note, createdAt, settledAt }] }`
`POST /driver/remittance` — `{ amount, method?: "cash"|"wallet"|"bank", reference? }` → `{ remitted, remainingOwed, settledRows, canTakeJobs, wallet }`.
The driver pays back commission they owe; the amount is allocated oldest debt first. Allowed at
any balance, including over the cap: settling is the way out of the cap.
`GET /driver/earnings?from=&to=` → `{ from, to, currency, totals: { jobs, gross, commission, payout }, jobs: [...] }`
`POST /driver/availability` — `{ available, zoneId? }` → `{ driverProfile }`

## Ops

`GET /ops/kyc?status=submitted|approved|rejected|all` → `{ queue: [{ submissionId, driverId, name,
phone, vehicleCode, plate, status, submittedAt, reviewedAt, fleetName, rating, documents }], nextCursor }`
`POST /ops/kyc/:driverId/approve` → `{ driverId, kycStatus, submissionId, reviewedAt }`
`POST /ops/kyc/:driverId/reject` — `{ reason }` → `{ driverId, kycStatus, reason, ... }`
`GET /ops/jobs?status=` → `{ jobs, nextCursor }`
`POST /ops/jobs/:id/assign` — `{ driverId }` → the job (manual dispatch, also reassigns)
**added** `GET /ops/dispatch` → `{ jobs, drivers, commissionCap }` (live dispatch board)
`GET /ops/ledger` → `{ entries, totals: { commission, payout, commissionOwed, jobs, takeRate }, nextCursor }`
`GET /ops/disputes` → `{ disputes: [{ jobId, status, reason, stars, comment, shipper, driver, amount, outcome, note, resolvedAt, open, createdAt }], nextCursor }`
`POST /ops/jobs/:id/resolve` — `{ outcome: "upheld_shipper"|"upheld_driver"|"split"|"no_action", note }` → the job
`GET /ops/stats` → `{ currency, jobsToday, gmv, takeRate, takeRatePct, fillRate, fillRatePct,
onTimePct, activeDrivers, totalDrivers, pendingKyc, openDisputes, jobsInFlight, jobsTotal,
completedJobs, commission, driverPayout, avgRating, ratingsCount, ledger, window }`

## Receiver tracking (public)

**added** `GET /track/:jobId` →
`{ jobId, status, pickup: { name, nameAr, city }, dropoff: { name, nameAr, city }, driverName, otp,
vehicleCode, scheduledAt, updatedAt, deliveredAt, isReturnLeg }`.

No token: the link is the credential. It exists so the person receiving the load, with no app and
no account, can see where it is and the code the driver will ask for. That is why it returns the
driver's **first name only** and no phone numbers, street addresses or prices, and why `otp` goes
`null` once the move is finished. `driverName` is `null` until a driver is assigned. The job id is
a ULID, so a link cannot be guessed from another.

## Cross-cutting

**Idempotency.** Any non-multipart mutation accepts `Idempotency-Key`. The first successful
response is stored per key and per user; a replay returns it with `Idempotency-Replayed: true`.
The same key with a different body or path is `409 idempotency_conflict`. Failures are not
stored, so a corrected retry with the same key goes through.

**Pagination.** Keyset on `(created_at, id)` descending. `limit` defaults to 20 (max 100).
`nextCursor` is an opaque string; pass it back as `cursor`.

**Auth.** A global hook authenticates every `/api/v1` route except the public list above.
Roles are checked per route; ownership is checked per resource.

**Job state machine.** `draft → quoted → requested → assigned → en_route_pickup → at_pickup →
loaded → in_transit → at_dropoff → delivered → completed`, plus `cancelled`, `expired`, `disputed`.
One table in `src/domain/stateMachine.ts`; every illegal move is a `409` naming the states.
Two edges matter for stuck jobs: ops/admin can move `assigned` or `at_pickup` back to `requested`
(the driver vanished, the job goes back on the board) and can cancel from either. `delivered →
completed` belongs to `system` only — it fires when the proof is accepted and the ledger is
written, never because a user asked for it.

**Ledger kinds.** `commission` (digital job, settled), `cash_commission_owed` (cash job, pending
until remitted), `payout` (the driver's 85%; `wallet` settles after the payout window, `cash` is
already in hand), `payout_settled` (audit marker when a wallet payout lands), `deduction`,
`remittance`, `reversal`, `adjustment`, `cancellation_fee`. Per job:
`commission + cash_commission_owed == price_total − driver_payout`, and the job's rows allocate
`price_total` exactly. `verifySeed` and a test check both across the whole seed.

**Driver feed privacy.** A driver sees the pickup and dropoff **zones**, the distance and the
cargo on an offer. Street addresses are `null` until the job is assigned to that driver.
