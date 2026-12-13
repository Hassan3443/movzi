# MOVZI — system architecture v1

This document describes the system that the v1 build implements, why each part exists, and
what it costs. It is written to be read by three people: the engineer who builds it, the
co-founder who has to defend it, and the reviewer who asks "what happens when this breaks".

---

## 1. What the system has to do

MOVZI matches a person or business that needs something moved with a driver who has the right
vehicle. Three things make that hard in Egypt specifically, and the architecture answers each:

1. **The customer does not know what vehicle they need or what it should cost.** Answer: a
   quote engine that reads the load and prices it immediately, with the reasoning shown.
2. **The driver is on a cheap Android phone on a network that drops.** Answer: an offline-first
   driver client and idempotent, resumable mutations on the server.
3. **The money and the evidence have to hold up.** Answer: an append-only ledger and a proof of
   delivery that is cryptographic enough to settle a dispute, both inside the same transaction
   that completes the job.

Everything else is ordinary marketplace plumbing.

---

## 2. The shape

```
        ┌──────────────────┐   ┌──────────────────┐   ┌──────────────────┐
        │  Shipper app     │   │  Driver app      │   │  Ops console     │
        │  Flutter         │   │  Flutter         │   │  Web             │
        │  AR/EN, RTL      │   │  AR/EN, offline  │   │  KYC, dispatch   │
        └────────┬─────────┘   └────────┬─────────┘   └────────┬─────────┘
                 │ HTTPS/JSON           │ HTTPS/JSON           │ HTTPS
                 └──────────┬───────────┴──────────┬───────────┘
                            ▼                      ▼
                 ┌──────────────────────────────────────────┐
                 │  API  (modular monolith)                 │
                 │  auth · quotes · jobs · pod · ledger     │
                 │  driver · ops · media                    │
                 └───────┬──────────────┬───────────────────┘
                         ▼              ▼
              ┌────────────────┐  ┌───────────────┐
              │  SQLite (v1)   │  │  File store   │
              │  Postgres (prod)│  │  S3 (prod)    │
              └────────────────┘  └───────────────┘
```

### Why a modular monolith

The research document recommends it and it is right for this team. Four co-founders, one
engineering pair, a pilot of a few hundred jobs a month. Microservices would add distributed
transactions exactly where correctness matters most — accepting a job, taking money, settling
a payout — and would cost more in cloud and in attention than the business can carry at this
stage.

The monolith is modular in the sense that matters: each module owns its tables, its rules and
its routes, and talks to the others through a narrow interface. The module boundaries are the
lines along which it will be split if it ever has to be: telemetry first, then media.

Modules:

| Module | Owns | Why it is its own module |
|---|---|---|
| `auth` | users, phones, OTP, sessions, roles | the only place that decides who someone is |
| `quotes` | zones, vehicle classes, pricing, the estimator | pure computation, no side effects, heavily tested |
| `jobs` | the job, its state machine, its events, assignment | the heart; must be the only writer of job state |
| `pod` | proof of delivery: OTP, geofence, photos, signature | evidence that has to be auditable later |
| `ledger` | commission, payout, wallet, B2B invoices | append-only, never updated in place |
| `driver` | driver profile, KYC documents, availability, earnings | documents and their expiry have their own rules |
| `ops` | the queue views, manual dispatch, disputes, stats | reads across modules, writes only through them |
| `media` | photo upload, storage, serving | the only module that touches blobs |

---

## 3. The job state machine

The single most important object. It is one table of allowed transitions and one function that
applies them, and nothing else in the codebase writes `jobs.status`.

```
draft ──quote──▶ quoted ──request──▶ requested ──accept──▶ assigned
                                                             │
   assigned ─▶ en_route_pickup ─▶ at_pickup ─▶ loaded ─▶ in_transit ─▶ at_dropoff
                                                                          │
                                                       at_dropoff ──pod──▶ delivered ─▶ completed

any of {requested, assigned, en_route_pickup, at_pickup} ──cancel──▶ cancelled
quoted ──expire──▶ expired
completed ──dispute──▶ disputed ──resolve──▶ completed | cancelled
```

Rules encoded in the machine, not in the routes:

- Only the owning shipper cancels, and only before `loaded`.
- Only the assigned driver advances a transport state.
- `delivered` is unreachable without a valid proof record; the state function refuses it.
- `completed` writes the ledger rows in the same transaction that flips the state, so a job can
  never be completed without its money being recorded, or the other way round.
- `delivered → completed` is owned by the system alone. No role can force it: it fires when the
  proof is accepted and the ledger is written, which is what makes it safe to pay on.
- A driver who vanishes is not a dead end. Ops and admin can return a job from `assigned` or
  `at_pickup` to `requested`, which puts it back on the board, or cancel it. Without those
  edges a single no-show strands a customer's load with no way to move it.

Why a table rather than guards scattered in handlers: because the second person to add a route
will forget a guard, and the bug will be a job that pays twice or a driver who skips the pickup.

---

## 4. Pricing and the estimator

`price(quote) -> {lineItems, total, commission, payout}` is a pure function. Given the same
input it returns the same output, with no clock and no database. That makes it testable to the
penny and makes the quote explainable, which is the whole point of showing `lineItems`.

The estimator is the differentiator. It reads the item list — categories, counts, declared
dimensions — computes total volume and weight, and selects the smallest vehicle class that
fits, with a stated reason. It is deterministic in v1 and lives behind one function:

```ts
estimateVehicle(items): { vehicleCode, reason, overflow }
```

A vision model replaces the body of that function later, reading the uploaded photo to correct
the customer's declared dimensions. The interface does not change, so the rest of the system
does not care when it does. This is why the photo is stored on the quote even in v1: it is the
training data and the evidence.

Return-leg pricing is a multiplier on the same function, not a second pricing system: a job
that ends away from the driver's base can be matched with a load going back, priced at 0.6 of
the distance component. It raises driver utilisation without raising the customer's price.

---

## 5. Data model

Entities and the columns that matter. Every table carries `id` (ULID), `created_at`, and where
it is mutable `updated_at`.

- `users(id, phone, name, role, created_at)` — one row per human. Phone is unique.
- `otp_requests(id, phone, code_hash, expires_at, consumed_at)` — codes are hashed, never stored.
- `sessions(id, user_id, token_hash, expires_at)`.
- `drivers(id, user_id, vehicle_code, plate, kyc_status, available, zone_id, rating_avg,
  jobs_done, commission_owed, wallet_balance)`.
- `kyc_documents(id, driver_id, kind, file_id, status, reviewed_by, reviewed_at, reason)`.
- `zones(id, name, city, lat, lng)`.
- `quotes(id, shipper_id, pickup_zone, dropoff_zone, pickup_address, dropoff_address,
  scheduled_at, distance_km, vehicle_code, line_items_json, subtotal, total, commission,
  driver_payout, expires_at, photo_ids_json)`.
- `jobs(id, quote_id, shipper_id, driver_id, status, payment_method, receiver_name,
  receiver_phone, otp_code_hash, accepted_at, completed_at, cancel_reason)`.
- `job_events(id, job_id, actor_id, type, payload_json, at)` — the audit trail. Append only.
- `job_track(id, job_id, lat, lng, at)` — location pings.
- `pods(id, job_id, otp_verified_at, lat, lng, distance_m, signature_file_id, created_at)`.
- `pod_photos(id, pod_id, file_id)`.
- `ledger(id, job_id, driver_id, kind, amount, currency, note, status, at)` — append only,
  never updated. Kinds: `commission`, `cash_commission_owed`, `payout`, `payout_settled`,
  `deduction`, `remittance`, `reversal`, `adjustment`, `cancellation_fee`.
- `ratings(id, job_id, by_user_id, stars, tags_json, comment)`.
- `files(id, owner_id, kind, path, mime, bytes, created_at)`.

The ledger is the money. It is append-only, it is summed rather than trusted, and the wallet
balance shown to a driver is a materialised sum of that driver's ledger rows, recomputed on
write. There is no balance column that can drift out of agreement with the entries.

Two invariants hold per job, and the seed verifier checks both for every job in the database:
the job's rows allocate the customer total exactly (commission plus cash owed equals the total
minus the payout), and the job's ledger sum equals that allocation with nothing left over. A
job whose money does not add up cannot exist in a seeded or migrated database.

**The cash loop has to close, and this is the part most marketplaces get wrong.** A driver who
takes a cash job collected the whole fare, so the platform's commission is a debt he owes, not
a deduction from a payout that will never arrive. Netting it against future payouts looks
tidy and quietly grows the debt of exactly the drivers who never receive a payout. So the
ledger carries `cash_commission_owed` as an explicit pending row, and the driver settles it
with `remittance`, allocated oldest debt first. Settling is allowed at any balance, including
over the cap: the cap stops new jobs being offered, and remittance is the way out of it, not a
privilege of being under it.

**Adjustments are approved, not applied.** Stairs, loading help and waiting are discovered at
the door, after the customer has agreed a price. Re-pricing silently is how a marketplace
loses a customer's trust in one booking. Instead the driver or ops raises an adjustment, the
shipper approves or declines it, and only approval writes a ledger row and moves the total.
The quote itself is immutable once booked.

---

## 6. Security

- **Identity.** Phone plus OTP. The code is hashed with a server secret before storage, has a
  five-minute life, is single-use, and is rate-limited per phone and per IP.
- **Sessions.** Bearer token, opaque, stored hashed, 30-day life, revoked on demand. No JWT in
  v1: revocation matters more than statelessness at this size.
- **Authorisation.** Every route declares its role. Beyond the role, every read of a job or a
  quote filters by the caller's identity in SQL, not in the handler, so a forgotten check
  returns nothing rather than someone else's address.
- **Personal data.** Addresses and phone numbers are the sensitive fields. They are returned to
  the assigned driver only after assignment, to the shipper always, to ops always. A driver
  browsing the job feed sees the zone and the approximate distance, not the street address.
- **Files.** Uploads are content-type checked, size capped, stored outside the web root, and
  served through an authenticated route with an unguessable name. KYC documents are readable by
  their owner and by ops, nobody else.
- **Secrets.** Environment only. `.env.example` is checked in, `.env` is not.

What is deliberately not here: an in-app wallet that holds customer money. That is a stored-value
licence question with the Central Bank of Egypt, and it is not worth it at this stage. Money
flows customer → licensed payment provider (or cash) → platform account → driver, and the
platform's own ledger only records what is owed.

---

## 7. Payments

Three rails, in the order they will be turned on:

1. **Cash on delivery.** Still dominant in Egyptian freight and it must work on day one. The
   platform records what the driver collected and what commission they owe, deducts it from the
   next digital payout, and stops offering jobs when the owed balance passes a cap.
2. **Card and wallet through a CBE-licensed aggregator** (Paymob or Kashier, both PCI DSS L1,
   both covering Visa, Mastercard, Meeza, Apple Pay and the mobile wallets). The platform never
   touches card data; the provider hosts the form and calls back on a signed server-to-server
   webhook. A client-side redirect is never trusted as proof of payment.
3. **InstaPay for business accounts and driver payouts**, once the account is corporate.

The ledger is written from the webhook, not from the client. That single rule prevents the most
common way a marketplace loses money.

---

## 8. KYC and the LTRA constraint

Decree 654/2023 regulates brokerage in goods transport over information technology, and it
expects a platform to know its carriers. The build treats verification as a workflow, not a
checkbox:

- Driver uploads national ID front and back, professional driving licence, vehicle
  registration, and the LTRA operating card for the vehicle.
- Documents are stored, an operator reviews them side by side in the console, and approves or
  rejects with a reason.
- Expiry dates are recorded and a job is not offered to a driver whose documents have lapsed.
  In v1 that check runs at offer time; in production it also runs nightly and notifies 30 days
  before expiry.
- A driver cannot accept a job until `kyc_status = approved`.

This is also the trust story sold to the customer: the badge on the driver's card is a person
whose papers an operator has actually looked at.

---

## 9. Offline and the network

The driver's phone loses signal on exactly the roads where the job matters. The client is built
for it:

- Location pings are written to a local queue and flushed in batches; the server accepts a
  batch and de-duplicates by `(job_id, at)`.
- Every mutation carries an `Idempotency-Key`, so a retry after a timeout returns the first
  result instead of advancing the state twice. This is why the accept endpoint cannot double
  assign a job.
- The proof of delivery is captured locally, photos and signature included, and submitted when
  the network returns. The job shows `delivered` on the driver's device immediately and on the
  server when it lands; the state machine tolerates the reordering by accepting the POD before
  the last status ping.
- What the driver must never lose is the evidence. Everything else can be re-fetched.

---

## 10. Deployment

**v1 (this repository).** A single Node process, SQLite on disk, files on disk, one command to
run. Enough for a pilot of a few hundred jobs, and honest about it.

**Production, in Egypt.** The Personal Data Protection Law 151/2020, with its executive
regulations in force since November 2025 and the compliance window closing in November 2026,
treats storing Egyptians' personal data abroad as a cross-border transfer requiring prior
licence from the PDPC. So production data lives in Egypt: Huawei Cloud's Cairo region, or a
Tier III local provider such as Telecom Egypt or Raya, running containers so the choice stays
reversible.

```
                    ┌──────────────────────────────┐
   clients ────────▶│  CDN + WAF (in-country edge) │
                    └──────────────┬───────────────┘
                                   ▼
                    ┌──────────────────────────────┐
                    │  Load balancer, TLS          │
                    └──────────────┬───────────────┘
                                   ▼
        ┌──────────────────────────────────────────────┐
        │  API containers (2+, stateless)              │
        └───────┬───────────────────────┬──────────────┘
                ▼                       ▼
     ┌────────────────────┐   ┌────────────────────┐
     │ PostgreSQL+PostGIS │   │ Object storage     │
     │ (managed, in EG)   │   │ (KYC, POD photos)  │
     └────────────────────┘   └────────────────────┘
                │
                ▼
     ┌────────────────────┐
     │ Redis (queues, geo)│
     └────────────────────┘
```

Postgres replaces SQLite by changing one repository module; the SQL is written to be portable.
PostGIS gives the geofence and the "drivers near this pickup" query that v1 approximates with
a distance calculation. Redis arrives with the first background job, which is the payout
sweep.

**Observability from day one, because the pilot is the product:** every job event is already an
audit row; add request logging with a correlation id, error tracking, and four dashboards —
jobs per hour, fill rate, on-time percentage, and ledger imbalance (which should always be
zero and is the alarm that matters).

---

## 11. What v1 deliberately does not do

- No route optimisation. Distance is a zone table and a fallback; OSRM comes with the second
  city.
- No ML pricing. The rules engine is explainable and the data to beat it does not exist yet.
- No wallet holding customer funds, no stored value.
- No live ETA e-invoice submission. The document is generated in the right shape; the
  integration needs an accountant and a taxpayer profile.
- No insurance claim flow. The product shows the cover as an option only once a provider is
  signed; until then it is a field in the quote and a note.
- No heavy freight, no cold chain, no nationwide zones. The pilot is one corridor.

---

## 12. The decisions, and what would change them

| Decision | Why | What would reverse it |
|---|---|---|
| Modular monolith | correctness and speed at this team size | sustained load on telemetry ingestion alone, or a second engineering team |
| SQLite in v1 | zero operational cost for a pilot | more than one app instance, or concurrent writes from a second process |
| Opaque tokens, not JWT | revocation matters more than statelessness | a second service that must validate tokens without the database |
| Rules-based pricing | explainable, and the data to beat it does not exist | 500+ completed jobs with observed willingness to pay |
| Cash first, cards second | it is how the market actually pays | the first B2B anchor account insisting on card-only |
| Hosting in Egypt | PDPL cross-border licensing | a licensed transfer arrangement with a hyperscaler |
