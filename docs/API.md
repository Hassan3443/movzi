# MOVZI API v1 — the contract

Base path `/api/v1`. JSON in, JSON out. Bearer token in `Authorization: Bearer <token>`.
All money in EGP as integers (piastres are not used; round to whole pounds).
All timestamps ISO-8601 UTC. Errors: `{ "error": { "code": "...", "message": "..." } }`
with HTTP 400/401/403/404/409/422.

Mutations accept `Idempotency-Key` header; replaying the same key returns the first result.

## Auth

`POST /auth/otp/request` — `{ phone }` → `{ requestId, expiresAt, devCode }`
`devCode` is returned only when `MOVZI_DEV=1`, which the demo sets.

`POST /auth/otp/verify` — `{ requestId, code, role, name? }` →
`{ token, user: { id, phone, name, role } }`
Roles: `shipper` (default), `driver` (creates a driver profile in `pending_kyc`), `ops`, `admin`.
Seed users exist for `ops` and `admin`.

`GET /me` → the current user, plus `driverProfile` when the role is driver.

## Zones and quoting

`GET /zones` → `[{ id, name, city, lat, lng }]` — 14 seeded zones.

`POST /quotes` — body:
```
{
  pickupZoneId, dropoffZoneId,
  pickupAddress, dropoffAddress,       // free text, shown to the driver only after assignment
  scheduledAt,                          // ISO
  items: [{ category, quantity, lengthCm?, widthCm?, heightCm?, weightKg? }],
  needsLoadingHelp: bool,
  stairsFloors: int,
  photoIds: [string]
}
```
→
```
{
  quoteId, expiresAt,
  distanceKm,
  vehicle: { code, name, reason },      // the class the estimator chose
  lineItems: [{ label, amount }],
  subtotal, total,                      // customer pays
  commission, driverPayout,             // 15% / 85%
  alternatives: [{ vehicleCode, total }],// the next class up, for choice
  returnLeg: { available: bool, priceFrom?: number, note?: string }
}
```
`POST /quotes/:id/photos` — multipart, returns `{ photoId, url, width, height }`.
Photos are stored under `/data/uploads/<photoId>.jpg` and served read-only at
`GET /uploads/:photoId`.

## Jobs

`POST /jobs` — `{ quoteId, paymentMethod: "cod"|"online", receiverName, receiverPhone,
notes? }` → the job. Moves `quoted` → `requested`, and offers it to eligible drivers.

`GET /jobs` — role-scoped list. Shipper: their jobs. Driver: offered + assigned.
Ops: all. Query: `status`, `cursor`, `limit`.

`GET /jobs/:id` — the job with its events, proof and rating.

`POST /jobs/:id/accept` — driver only, `assigned`.
`POST /jobs/:id/bid` — driver only, `{ amount }`, for jobs flagged `biddable`.
`POST /jobs/:id/advance` — driver only, `{ to: "en_route_pickup"|"at_pickup"|"loaded"|
"in_transit"|"at_dropoff" }`. Illegal transitions are 409.
`POST /jobs/:id/cancel` — shipper before `loaded`, ops any time before `delivered`,
body `{ reason }`.
`POST /jobs/:id/location` — driver only, `{ lat, lng, at }` — appended to the track.
`GET  /jobs/:id/track` — the ordered points, for the shipper's live view.

## Proof of delivery

`POST /jobs/:id/pod/otp` — driver only, `{ code }` → `{ ok: true }` or 422.
The receiver's code is generated at assignment, exposed to the shipper and to ops, and to the
receiver by SMS in production.
`POST /jobs/:id/pod` — driver only, multipart: `photos[]` (1 to 4), `signature` (PNG data),
`lat`, `lng` → the proof record. Valid only when the OTP has passed and the point is within
500 m of the dropoff zone.
Delivering sets `delivered`, writes the ledger entries and moves to `completed`.

`POST /jobs/:id/rating` — shipper, `{ stars: 1..5, tags: [string], comment? }` after
`completed`. A rating below 3 flags the job for ops.

## Driver

`GET /driver/profile` · `PATCH /driver/profile` — vehicle class, plate, photo.
`POST /driver/kyc` — multipart: `idFront`, `idBack`, `licence`, `vehicleRegistration`,
`vehiclePhoto`, plus `{ vehicleCode, plate }` → status `submitted`.
`GET /driver/wallet` — `{ balance, pendingPayout, commissionOwed, entries: [...] }`.
`GET /driver/earnings?from=&to=` — totals and the per-job rows.
`POST /driver/availability` — `{ available: bool, zoneId }`.

## Ops

`GET /ops/kyc?status=submitted` → the queue.
`POST /ops/kyc/:driverId/approve` · `POST /ops/kyc/:driverId/reject` `{ reason }`.
`GET /ops/jobs?status=` — everything, with filters.
`POST /ops/jobs/:id/assign` — `{ driverId }`, manual dispatch override.
`GET /ops/ledger` — commission and payout rows, with totals.
`GET /ops/disputes` — jobs flagged by a low rating or a failed proof.
`POST /ops/jobs/:id/resolve` — `{ outcome, note }`.
`GET /ops/stats` — the dashboard numbers: jobs today, GMV, take rate, fill rate,
on-time percentage, active drivers.

## Seed data

The seed creates: 14 zones, 6 drivers across the three vehicle classes in three KYC states,
3 shippers including one B2B account, 12 historical jobs spread over the last 30 days with
ratings and ledger rows, 2 open KYC submissions, and 1 job waiting for a driver. The demo
opens on a populated dashboard, not an empty one.
