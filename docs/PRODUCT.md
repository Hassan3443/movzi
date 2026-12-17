# MOVZI v1 — product and build specification

MOVZI is a light-freight marketplace for Egypt. Tagline: "You Book. We Move."
Customers move a single bulky item, an appliance, cartons, stock, or a small commercial load.
Independent drivers with vans, pickups and small box trucks take the jobs. MOVZI arranges,
it does not own vehicles.

This document is the contract for the v1 build. Everything else derives from it.

---

## 1. Scope of v1

Three surfaces:

1. **Shipper app** (Flutter, Android first, Arabic-first with English) — request, quote, book,
   track, confirm delivery, rate, history.
2. **Driver app** (Flutter, Android first, Arabic-first, large touch targets, offline tolerant) —
   onboarding and KYC, job feed, accept or bid, navigate, status updates, proof of delivery,
   earnings and payouts.
3. **Ops console** (web) — KYC review queue, live map, manual dispatch, dispute log, ledger.

A working web demo of all three surfaces ships in this repository, because it has to be
clickable before the Flutter build is compiled. The Flutter source is the real client.

Out of scope for v1, documented as later phases: heavy freight, cold chain, nationwide
zones, real payment gateways, real maps keys, real SMS, ML pricing.

---

## 2. The core loop

1. Shipper describes the move: pickup, dropoff, when, what, and photos.
2. MOVZI returns an instant price band plus the vehicle class that fits.
3. Shipper confirms and pays or chooses cash on delivery.
4. The job is offered to nearby eligible drivers (broadcast, first to accept wins); long
   inter-city routes can also be opened to bids.
5. Driver accepts, goes to pickup, loads, marks picked up.
6. Live tracking to the shipper.
7. At dropoff the driver captures proof: OTP from the receiver, geotagged photos, signature.
8. Job completes. Shipper rates the driver. The ledger records the commission and the
   driver payout.

---

## 3. The distinctive features (v1 ships these, marked by priority)

These are the differentiators this build puts in the product, on top of a competent
marketplace. Each has a reason and a place in the demo.

**P0 — Photo-to-quote.** The shipper photographs the load; the app estimates volume, weight
class and vehicle type from the item list and the photo, and prices the job immediately
instead of waiting for a callback. This is the answer to "customers cannot compare quotes and
vehicle suitability" in the business plan, and it is the feature a competitor cannot copy
with a bigger fleet. In v1 the estimator is a deterministic rules engine over item categories
and declared dimensions, with the photo stored as evidence; the model hook is isolated behind
one interface so a vision model drops in later.

**P0 — Return-leg matching.** Inter-city jobs carry a discounted return leg. When a driver
finishes a trip away from base, MOVZI offers loads going back on the same corridor at a
reduced price. It raises driver utilisation without raising the customer's price. This is the
backhaul idea from the research, scoped to light freight.

**P0 — Proof of delivery that stands up.** A four-digit OTP to the receiver, a geofence check
that the dropoff actually happened where it should, geotagged photos, and a signature on
screen. This is what makes damage and non-delivery disputes decidable, and it is what
unlocks the B2B repeat account.

**P1 — Fast payout.** The ledger pays a driver out on completion to a wallet, not in thirty
days. Shown in the driver app as a wallet balance and a payout record.

**P1 — B2B account with electronic invoice.** A business shipper gets a monthly statement and
an invoice line per completed job in the shape ETA expects (seller, buyer, line items, VAT),
so the accountant can file it. In v1 this is a generated document, not a live ETA submission.

**P1 — Cash on delivery with a commission ledger.** Cash still dominates. The platform tracks
what each driver owes in commission, deducts it from the next digital payout, and stops
accepting jobs when the balance passes a cap.

**P2 — WhatsApp entry point.** A booking can start as a WhatsApp message with the photo; ops
converts it into a job in the console. Represented in v1 by the console's assisted-intake
screen.

Explicitly rejected for v1: an in-app wallet holding customer money (needs a CBE licence), a
rating-driven dispatch auction, and anything that claims insurance cover before a signed
provider agreement exists.

---

## 4. Vehicle classes and pricing

Vehicle classes, with capacity and base price per km, EGP:

| code | name | payload | volume | base | per km | minimum |
|---|---|---|---|---|---|---|
| V1 | Pickup | 750 kg | 3 m3 | 120 | 9.5 | 250 |
| V2 | Van | 1200 kg | 9 m3 | 180 | 12.0 | 350 |
| V3 | Box truck | 2500 kg | 18 m3 | 280 | 16.0 | 550 |

Price = base + per_km × distance + extras, floored at minimum.
Extras: loading help 100 EGP, stairs per floor 40 EGP after the first, waiting 25 EGP per
15 minutes after the first 30, return leg multiplier 0.6 on the return leg distance.
Commission is 15% of the customer price; the driver keeps 85%.

Distance in v1 is computed from a small built-in distance table between named zones of
Greater Cairo and Alexandria, with a straight-line fallback. Real routing is a later
integration and the interface is a single function.

---

## 5. Roles and permissions

- `shipper` — owns their jobs, sees only their jobs.
- `driver` — sees offered jobs, their accepted jobs, their wallet.
- `ops` — sees everything, approves KYC, dispatches manually, resolves disputes.
- `admin` — everything ops has plus settings and driver suspension.

Every request is authenticated by a bearer token issued at OTP verification. Role is checked
per route. A driver cannot read another driver's job. A shipper cannot read another shipper's
address.

---

## 6. The states a job moves through

`draft` → `quoted` → `requested` → `assigned` → `en_route_pickup` → `at_pickup` → `loaded` →
`in_transit` → `at_dropoff` → `delivered` → `completed`. Terminal side states: `cancelled`,
`expired`, `disputed`.

Only the owning shipper may cancel before `loaded`. Only the assigned driver may advance the
transport states. `delivered` requires a valid proof of delivery record. `completed` is set
when proof is accepted and the ledger entries are written.

---

## 7. Non-functional requirements

- Arabic and English, RTL correct in Arabic, numbers and currency formatted per locale.
- Every list endpoint paginates with a cursor.
- Every mutation is idempotent under a client-supplied key, because drivers are on bad
  networks and will retry.
- The driver app queues location pings and delivery evidence locally and syncs when online.
- Timestamps stored UTC, rendered Africa/Cairo.
- No secrets in the repository. Configuration through environment variables with a checked-in
  `.env.example`.

---

## 8. What "done" means for v1

- The web demo runs from a clean checkout with one command, and a reviewer can complete the
  whole loop above in the browser: create a request with a photo, get a price, book it,
  accept it as a driver, advance it, submit proof, and see the ledger and the rating.
- The backend passes its own test suite, including the state machine, pricing, auth
  isolation, and proof validation.
- The Flutter source tree is complete and compiles in principle: models, API client, state,
  and screens for both apps, with the Arabic strings in an ARB file.
- The architecture document explains every box in the diagram and why it is there.
- Claude has reviewed the design and the code, and its blocking findings are closed.
