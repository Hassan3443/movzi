# MOVZI backend + demo

Light-freight marketplace for Egypt. Customers move a bulky item or a small commercial
load; independent drivers with a van, a pickup or a small box truck take the job.
"MOVZI arranges, it does not own vehicles."

This repository is the v1 backend **and** the clickable web demo of all three surfaces,
served by the same process.

## Quick start

```bash
npm install
cp .env.example .env          # MOVZI_DEMO=1 is what turns on the one-tap demo sign-in
npm run seed                  # builds data/movzi.db and checks every number in it
npm run dev                   # http://localhost:4000
npm test                      # vitest
```

Then open <http://localhost:4000/> and tap one of the three demo accounts.

| command | what it does |
|---|---|
| `npm run seed` | Drops and rebuilds the database, generates evidence images, then runs `verifySeed()` which fails loudly if the ledger, ratings or state history disagree with the jobs |
| `npm run dev` | Starts Fastify on port 4000 (API + demo app) |
| `npm run dev:watch` | Same, with reload |
| `npm test` | Vitest suite |
| `npm run typecheck` | `tsc --noEmit` |
| `npm run build` / `npm start` | Compile to `dist/` and run it |

Node 22. TypeScript, Fastify, better-sqlite3, zod, vitest. No ORM: plain SQL in
`src/db/schema.sql`.

## Demo accounts (seeded)

| role | phone | name |
|---|---|---|
| shipper | +201000000010 | Mona Hassan |
| driver (ربع نقل / V1, approved) | +201000000020 | Mahmoud Abdel-Rahman |
| ops | +201000000001 | Nour El-Sayed (seeded, not offered by the demo switcher) |

The landing screen signs you in with one tap through `POST /demo/session`, which is
enabled by `MOVZI_DEMO=1`. Any other Egyptian mobile number signs up with the OTP flow.
`MOVZI_DEV=1` is a different switch and it is local only: it makes
`POST /auth/otp/request` return `devCode` so you can sign in with no SMS gateway. Never
set it on a deployed instance.

The two flags are not interchangeable:

| flag | what it opens | where it may be on |
|---|---|---|
| `MOVZI_DEMO=1` | `/demo/accounts` and `/demo/session`: a short session for a seeded phone, never the ops account | the demo deployment |
| `MOVZI_DEV=1` | `devCode` in the OTP response, for any phone | a developer machine, never a deployment |

## Three curl examples

All of these work against a freshly seeded server.

**1. Sign in (shipper) and read the token**

```bash
REQ=$(curl -s -X POST localhost:4000/api/v1/auth/otp/request \
  -H 'content-type: application/json' -d '{"phone":"+201000000010"}')
echo "$REQ"
TOKEN=$(curl -s -X POST localhost:4000/api/v1/auth/otp/verify \
  -H 'content-type: application/json' \
  -d "{\"requestId\":\"$(echo $REQ | jq -r .requestId)\",\"code\":\"$(echo $REQ | jq -r .devCode)\"}" \
  | jq -r .token)
```

**2. Price a move (fridge + 6 cartons, Nasr City → Heliopolis, loading help, 2nd floor)**

```bash
curl -s -X POST localhost:4000/api/v1/quotes \
  -H "authorization: Bearer $TOKEN" -H 'content-type: application/json' \
  -d '{"pickupZoneId":"zn_nasr_city","dropoffZoneId":"zn_heliopolis",
       "pickupAddress":"12 Abbas El Akkad","dropoffAddress":"5 Baghdad St",
       "scheduledAt":"2026-12-14T09:00:00Z",
       "items":[{"category":"fridge","quantity":1},{"category":"cartons","quantity":6}],
       "needsLoadingHelp":true,"stairsFloors":2,"photoIds":[]}' | jq
```

The response carries `vehicle.reason`, the `lineItems` that add up to `total`, the 15%
`commission` / 85% `driverPayout`, the next classes up in `alternatives`, and the
`returnLeg` offer when the trip is inter-city.

**3. Book it, then read the job back**

```bash
QUOTE=$(curl -s -X POST localhost:4000/api/v1/quotes -H "authorization: Bearer $TOKEN" \
  -H 'content-type: application/json' -H 'Idempotency-Key: demo-quote-1' \
  -d '{"pickupZoneId":"zn_nasr_city","dropoffZoneId":"zn_maadi","pickupAddress":"12 Abbas El Akkad",
       "dropoffAddress":"9 Road 200","scheduledAt":"2026-12-14T09:00:00Z",
       "items":[{"category":"fridge","quantity":1}],"needsLoadingHelp":false,"stairsFloors":0,"photoIds":[]}' \
  | jq -r .quoteId)

JOB=$(curl -s -X POST localhost:4000/api/v1/jobs -H "authorization: Bearer $TOKEN" \
  -H 'content-type: application/json' -H 'Idempotency-Key: demo-book-1' \
  -d "{\"quoteId\":\"$QUOTE\",\"paymentMethod\":\"cod\",\"receiverName\":\"Mona\",\"receiverPhone\":\"+201000000010\"}")

curl -s localhost:4000/api/v1/jobs/$(echo $JOB | jq -r .id) -H "authorization: Bearer $TOKEN" | jq
```

Repeat either `POST` with the same `Idempotency-Key` and you get the first response back
(header `Idempotency-Replayed: true`), not a second job.

## What is in here

```
src/
  app.ts              Fastify wiring, global auth, error shape, static demo
  server.ts           listen on PORT (4000)
  db/schema.sql       the whole schema, one migration file
  domain/
    stateMachine.ts   the job state machine: one explicit transition table
    pricing.ts        tariff, extras, minimum, return leg, commission
    estimator.ts      photo-to-quote rules engine behind one swappable function
    distance.ts       zone table with a haversine fallback
    pod.ts            proof-of-delivery checks (OTP, geofence, photos, signature)
    ledger.ts         commission/payout rows and the driver wallet
    jobs.ts           the only writer of jobs.status
  routes/             auth, zones, quotes, jobs, pod, driver, ops, uploads
  seed/               seed data, generated evidence images, self-check
public/               the demo: plain HTML/CSS/JS modules, no build step
tests/                vitest: state machine, pricing, estimator, auth isolation, POD, idempotency, seed
docs/API.md           the API as built
```

## Decisions where the two documents were silent

* **Money** is whole EGP, rounded per line item, then `commission = round(total × 0.15)` and
  `driverPayout = total − commission`, so the split always adds back to the total.
* **Stairs** are charged per floor after the first: `max(0, floors − 1) × 40`. Ground floor
  and the first flight are free, matching "40 EGP after the first".
* **Waiting** (25 EGP per started 15 min after 30) is implemented in the pricing engine but
  no v1 endpoint sets it: waiting is not known at quote time and there is no post-trip
  adjustment endpoint in API.md.
* **Return leg** on a quote is an offer, not part of the quoted total. `POST /jobs/:id/return-leg`
  turns it into a real second job at `perKm × km × 0.6`, no base fare, no minimum, same 15% split.
* **Bids** open automatically for inter-city jobs (different city) or ≥ 120 km; `biddable` is
  on the job.
* **Driver eligibility**: approved KYC, matching vehicle class, and cash commission below the
  cap (`MOVZI_COMMISSION_CAP_EGP`, default 2000). The cap returns `commission_cap_reached`.
* **Payout settlement**: earnings land in the wallet `MOVZI_PAYOUT_SETTLE_MINUTES` after
  completion (default 60, the "fast payout" window); until then they show as `pendingPayout`.
* **Commission ledger**: online jobs write a settled `commission` row; cash jobs write a pending
  `cash_commission_owed` row, because the driver holds the cash and owes MOVZI its 15%. The debt
  is cleared with `POST /driver/remittance` (oldest debt first), which is allowed while over the
  cap — settling is how a driver comes back. `payout` rows are `cash` when the driver already has
  the money and `wallet` when it lands after the payout window. Per job, the rows allocate the
  charge exactly: `commission + cash_commission_owed == price_total − driver_payout`.
* **Adjustments**: nothing is re-priced silently. The driver or ops raises a pending
  `stairs`/`loading`/`waiting`/`other` adjustment, the shipper approves or declines, and only an
  approval moves the job total and writes a ledger row (passed through to the driver in full).
  A booked quote is immutable.
* **Offline proof**: a proof captured with no signal may drain before the `at_dropoff` ping. It is
  accepted up to two hours after capture and the `at_dropoff` edge is replayed as `system`.
  The device shows delivered locally; the server agrees when the queue empties.
* **Photos** need a quote id, because `POST /quotes/:id/photos` is keyed by quote; the demo
  creates the quote first and attaches the photos to it as evidence.
* **OTP visibility**: the receiver code is returned to the owning shipper and to ops, never to
  the driver (the driver gets it from the receiver).
* **Address visibility**: a driver sees zones on an offer and the street addresses only after
  the job is assigned to them.
* **Vehicle names** follow the Egyptian market names (ربع نقل / نص نقل / جامبو) with the English
  labels Light / Medium / Jumbo. `GET /vehicles` exposes a `phase` field (`launch` | `later`);
  every v1 class is `launch`, the field exists so later classes (cold, heavy, full home moving)
  can be flagged instead of hidden.
* **Fleets** are data only: `fleets` table plus `drivers.fleet_id`, one seeded fleet with two
  drivers. No fleet management endpoints, as asked.
* **Uploads** are served read-only at `/uploads/:file` without a bearer token, because an
  `<img>` tag cannot send one; the ids are 80-bit random.

## Known limits (v1)

* No real SMS, maps or payment gateway: the OTP is returned in dev mode, distance comes from
  the zone table, and `online` payment is recorded, not charged.
* `POST /ops/jobs/:id/resolve` closes a dispute; it does not move money.
* The demo has no server-side rendering and no build step; it is plain ES modules.
