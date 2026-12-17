# MOVZI API v1 — as built

Base path `/api/v1`. JSON in, JSON out. `Authorization: Bearer <token>`.
Money is EGP as whole integers. Timestamps are ISO-8601 UTC. Errors are
`{ "error": { "code": "...", "message": "..." } }` with 400/401/403/404/409/422.

This file is the contract in `API.md` plus the endpoints added while building it
(marked **added**), and the exact shapes the implementation returns.

## Auth

`POST /auth/otp/request` — `{ phone }` → `{ requestId, expiresAt, devCode? }`
`devCode` is present only when `MOVZI_DEV=1`. Egyptian mobile numbers only
(`+201xxxxxxxxx` or `01xxxxxxxxx`). The login code is **six digits**; the receiver code
on a delivery is a separate four-digit code (see proof of delivery) and is not accepted
here.

Both OTP routes are rate-limited per phone and per IP over `MOVZI_OTP_WINDOW_SECONDS`
(default 900 s). An exhausted budget returns `429 rate_limited` with a `retry-after`
header. Budgets: `MOVZI_OTP_REQUEST_PER_PHONE` (5), `MOVZI_OTP_REQUEST_PER_IP` (30),
`MOVZI_OTP_VERIFY_PER_PHONE` (10), `MOVZI_OTP_VERIFY_PER_IP` (40). The verify budgets are
keyed on the phone and the IP, not on the request id, so asking for a new code does not
reset them. The per-IP budgets trust the `X-Forwarded-For` header behind the proxy; the
per-phone budgets are the hard limit.

`POST /auth/otp/verify` — `{ requestId, code, role?, name? }` →
`{ token, user: { id, phone, name, role } }`. `role` defaults to `shipper`; a new
`driver` gets a driver profile in `pending_kyc`. `ops`/`admin` cannot self-register (403);
they are seeded or provisioned.

A single request allows `MOVZI_OTP_MAX_ATTEMPTS` (default 5) wrong codes. Each wrong code
returns `401 otp_invalid` and says how many attempts are left; past the cap the request
returns `429 otp_locked` and stays locked, even for the right code. Request a new code to
get a fresh request.

Only a wrong code spends the verify budgets, so signing in does not eat into them, and
requesting a new code does not reset them. The guessing budget is keyed on the phone **and
the client address** (`MOVZI_OTP_VERIFY_PER_PHONE`, default 10 per 15 minutes), so an
attacker who knows a number burns their own address's allowance and leaves the owner a full
one. A daily backstop per phone (`MOVZI_OTP_VERIFY_PER_PHONE_DAY`, default 200) bounds a
distributed attack; when it trips the number pauses for `MOVZI_OTP_COOLDOWN_SECONDS`
(default 900) rather than staying locked for the rest of the day, and the correct code works
again once the pause ends.

Ops and admin numbers are never hard-locked, because their numbers are the ones worth
locking and the ops number is published: each trip costs `MOVZI_OTP_OPS_DELAY_SECONDS`
(default 60), doubling with each repeat up to the cooldown above.

`req.ip` is the real client address, not whatever the caller put in `X-Forwarded-For`:
`MOVZI_TRUST_PROXY` is `cloudflare` on the deployed demo (trust Cloudflare's published
ranges plus the platform's private ranges, at any depth), `none` for local development, or
a hop count for a host that documents one.

`GET /me` → `{ user: { id, phone, name, role, companyName, isB2b, createdAt }, driverProfile? }`

**added** `GET /demo/accounts` → `[{ phone, name, role, label, labelAr, note, noteAr }]`.
Available only when `MOVZI_DEMO=1` (404 otherwise); powers the demo's one-tap sign-in. The
ops and admin accounts are left out: `/demo/session` refuses them, so the switcher must not
offer them.

**added** `POST /demo/session` — `{ phone }` → `{ token, user, expiresAt }`. Mints a short
session (`MOVZI_DEMO_TOKEN_TTL_MINUTES`, default 60) for a seeded phone, with no OTP. Only
the seeded phones, and never the ops or admin account (403). `MOVZI_DEMO=1` is the demo
switch; `MOVZI_DEV=1` is a different flag and must never be set on a deployment.

## Zones and vehicles

`GET /zones` → `[{ id, name, nameAr, city, lat, lng }]` — 14 seeded zones. Public.

**added** `GET /vehicles` → `[{ code, name, nameEn, payloadKg, volumeM3, baseFare, perKm, minimum, phase, tagline, taglineAr }]`. Public.

## Quotes

**added** `POST /pricing/estimate` — public, rate limited to 60 a minute, writes nothing.
Body `{ items[], pickupZoneId?, dropoffZoneId?, needsLoadingHelp?, stairsFloors? }` →
`{ vehicleCode, vehicleName, volumeM3, weightKg, overflow, reasonAr, notes,
items: [{ category, label, labelAr, quantity, volumeM3, weightKg }],
vehicle: { code, name, nameEn, payloadKg, volumeM3, minimum },
distanceKm, price: { lineItems, subtotal, total, minimumFare, minimumApplied } | null,
alternatives[], returnLeg }`.
`distanceKm`, `price`, `alternatives` and `returnLeg` are `null`/empty until both zones are
given. This is the number the landing page shows before sign-in and the one the wizard
shows as it goes; it never creates a quote, so the price a guest saw is recomputed after
they sign in and the booked quote is the only one that exists.

`POST /quotes` (shipper) — body
`{ pickupZoneId, dropoffZoneId, pickupAddress, dropoffAddress, scheduledAt, items[], needsLoadingHelp, stairsFloors, photoIds }`
where an item is `{ category, quantity, lengthCm?, widthCm?, heightCm?, weightKg? }` →
`{ quoteId, expiresAt, distanceKm, vehicle: { code, name, nameEn, reason, payloadKg, volumeM3 },
lineItems: [{ label, labelAr, amount }], subtotal, total, commission, driverPayout,
minimumFare, minimumApplied,
alternatives: [{ vehicleCode, name, nameEn, total, driverPayout, reason }],
returnLeg: { available, priceFrom?, note? },
estimate: { volumeM3, weightKg, overflow, items, notes, reasonAr, distanceSource },
pickup: { zoneId, zoneName, city, address }, dropoff: {...}, scheduledAt, needsLoadingHelp,
stairsFloors, photoIds, status, createdAt }`

`GET /quotes/:id` (shipper owner, ops) → the same shape.

`POST /quotes/:id/photos` (shipper owner, ops) — multipart, one file part →
`{ photoId, url, width, height }`. Files are stored under `data/uploads/` and served at
`GET /uploads/:file`.

`GET /uploads/:file` needs a bearer token and the caller must own the file: the uploader of
a photo, the driver whose KYC documents they are, or the shipper or driver on the job a
proof belongs to. `ops` and `admin` may read any file. Anything else is `403`, and a file
no table owns is `403` too. Responses are `cache-control: private, no-store`. An `<img src>`
cannot send a token, so the web app fetches the bytes with the token and hands the tag an
object URL.

## Jobs

`POST /jobs` (shipper) — `{ quoteId, paymentMethod: "cod"|"online", receiverName, receiverPhone, notes? }`
→ the job (with `events`), status `requested`. A quote can be booked once (`409 quote_already_used`)
and expires after `MOVZI_QUOTE_TTL_MINUTES`.

`GET /jobs?status=&cursor=&limit=` → `{ jobs: [...], nextCursor }`. Scoped: shipper sees their
jobs; a driver sees their jobs plus unassigned `requested` jobs in their vehicle class; ops sees
all. `status` accepts a comma-separated list.

`GET /jobs/:id` → the job with `events`, `proof`, `rating`, `actions`.
`403` for another shipper's job or another driver's job.

`shipper` is the customer's name and phone, and it is filled only for the driver the job is
assigned to, only while the job is running (`assigned` through `at_dropoff`): the driver's
call button has to reach whoever has the goods and the key. It is `null` for everyone else
and for the public tracking link.

Job shape:
```
{ id, status, quoteId, shipperId, shipper: { name, phone } | null, driverId,
  driver: { id, name, phone, vehicleCode, plate,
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

**added** `POST /jobs/:id/condition` (assigned driver) — multipart: `photos` 1–4, `lat`,
`lng`, optional `capturedAt` → `{ jobId, photos[], lat, lng, distanceM, capturedAt, createdAt }`.
The goods as they were at pickup, captured before loading: the baseline a damage claim is
judged against. Valid at `at_pickup` or `loaded`, and at `in_transit` when the capture is a
queued replay inside the two-hour grace window. `422 pod_condition` with no photos or outside
the pickup geofence; `409 illegal_transition` before the pickup. A second capture replaces the
first. The job view carries `condition: { photos, lat, lng, distanceM, capturedAt } | null`
and `actions.canCaptureCondition`.

`POST /jobs/:id/pod/otp` (assigned driver) — `{ code }` → `{ ok: true, verifiedAt }`, else
`422 pod_otp`.
`POST /jobs/:id/pod` (assigned driver) — multipart: `photos` 1–4 (delivery),
`signature` (PNG bytes or a `data:image/png;base64,...` field), `lat`, `lng`, optional
`capturedAt`. The pickup condition photos are **not** part of this request: the proof checks
that a baseline exists from `POST /jobs/:id/condition` and answers `422 pod_condition` if it
does not. Sending `conditionPhotos` here is a `422` too, because photos taken at the door
prove nothing about the goods before loading. Valid at `at_dropoff`, with the OTP verified and the point within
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
`GET /driver/wallet` → `{ balance, pendingPayout, commissionOwed, commissionCap, currency, jobsCompleted, lifetimeEarnings, pendingRemittances: [{ id, amount, method, reference, createdAt }], entries: [{ id, jobId, kind, amount, channel, status, note, createdAt, settledAt }] }`
`POST /driver/remittance` — `{ amount, method?: "cash"|"wallet"|"bank", reference?, note? }` →
`{ claim: { id, amount, method, reference, status, createdAt }, pending: true, remitted: 0, remainingOwed, settledRows: 0, canTakeJobs, message, wallet }`.
This records a **claim** that the driver paid commission back; it does not settle anything.
No ledger row is written and `commissionOwed` does not move until ops confirms, so a driver
cannot clear their own debt. `amount` is capped at what is owed, and a driver with a pending
claim gets `409` for a second one. Allowed at any balance, including over the cap.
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
**added** `GET /ops/remittances?status=pending|confirmed|rejected|all` →
`{ claims: [{ id, driverId, driverName, driverPhone, amount, method, reference, status, note, decisionNote, createdAt, decidedAt, decidedBy, ledgerEntryId, commissionOwed }], pendingTotal }`
**added** `POST /ops/remittances/:id/confirm` → `{ claim, allocated, settledRows, remainingOwed }`.
The only way a commission debt settles from a remittance: it writes the `remittance` ledger
row and settles the oldest debts first, up to what is still owed. `409` if the claim is not
pending or nothing is owed any more.
**added** `POST /ops/remittances/:id/reject` — `{ reason }` → `{ claim }`. Leaves the debt
exactly where it was and stores the reason on the claim.
`GET /ops/disputes` → `{ disputes: [{ jobId, status, reason, stars, comment, shipper, driver, amount, outcome, note, resolvedAt, open, createdAt }], nextCursor }`
`POST /ops/jobs/:id/resolve` — `{ outcome: "upheld_shipper"|"upheld_driver"|"split"|"no_action", note }` → the job
**added** `GET /ops/positions` (ops, admin) → `{ jobs: [{ jobId, status, driver: { id, name, plate } | null,
pickupZoneId, dropoffZoneId, last: { lat, lng, at } | null }], generatedAt }`.
One row per move in flight (`assigned` through `at_dropoff`), each with the newest position the
driver reported to `POST /jobs/:id/location`, or `last: null` if none yet. This is what the ops
live map polls every 15 seconds; finished moves are not on it.

`GET /ops/stats` → `{ currency, jobsToday, gmv, takeRate, takeRatePct, fillRate, fillRatePct,
onTimePct, activeDrivers, totalDrivers, pendingKyc, openDisputes, jobsInFlight, jobsTotal,
completedJobs, commission, driverPayout, avgRating, ratingsCount, ledger, window }`

## Receiver tracking (public)

**added** `GET /track/:token` →
`{ jobId, status, pickup: { name, nameAr, city }, dropoff: { name, nameAr, city }, driverName,
vehicleCode, lastPosition, pickupPoint, dropoffPoint, scheduledAt, updatedAt, deliveredAt,
isReturnLeg }`.

No session: the link is the credential. It exists so the person receiving the load, with no app and
no account, can see where it is. That is why it returns the driver's **first name only** and no
phone numbers, street addresses or prices. `driverName` is `null` until a driver is assigned.

The credential in the link is `trackingToken`, a random 16-character token minted with the job. It
is **not** the job id: a job id is on every offer handed to every driver in that vehicle class, so
the id would let a driver who lost the job keep watching whoever won it. The token is returned only
to the shipper who booked the job and to ops, and a job id in this path is a `404`.

The link never carries the delivery code (`pod_otp`). That code exists so the driver cannot finish
the move alone, and anyone holding the link is not necessarily the receiver: links get forwarded.
The receiver reads the code in their own app, which needs a session.

`lastPosition` is the newest position the driver reported (`{ lat, lng, at }`), and `null` when
the move has not started, has finished, or the driver has not reported yet: only `assigned`
through `at_dropoff` return it. A finished move has no van to watch. `pickupPoint` and
`dropoffPoint` are the zone centres (`{ lat, lng }`) the map on this page draws as its two ends,
and `null` if either zone has no coordinate. All of this is map geometry the link already
discloses by naming the zones; no street address, phone or price comes with it.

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
