# MOVZI v2 roadmap

Six things v1 deliberately leaves out. Each one is here because it either raises the price a
customer will pay or lowers what it costs to serve them, and each one is written as: what it is,
the commercial case, what it does to the backend, what it does to the Flutter app, and the
smallest version that is worth shipping.

Nothing in this file is built. The v1 tree ships the light freight marketplace: quote, book,
assign, prove, settle, dispute.

---

## 1. AI before and after damage comparison

**What it is.** The driver already photographs the load at pickup (condition photos) and at
delivery (proof photos). Today both sets are stored and a human reads them only when a claim is
opened. v2 runs the two sets through a vision model at POD time, flags the pairs that differ in
a way that looks like damage, and attaches a confidence score and a crop of the change to the
job.

**Commercial value.** Damage disputes are the most expensive minute in the business: they cost
ops time, they delay driver payout, and they are the reason a merchant does not trust a platform
with a full shop move. An automatic before and after diff turns a he said she said into two
photos and a score, which lets ops settle in minutes and lets MOVZI pay drivers on time. It also
protects drivers from claims for damage that was already there, which is the reason good drivers
leave marketplaces.

**Backend impact.** `proofs` already stores both photo sets per job. The change is a queue, a
model call, and two new columns (`damage_score`, `damage_pairs`) plus a worker. `validateProof`
stays a pure function: the diff runs after the proof is accepted, never as a condition of
accepting it, so a model outage can never block a delivery. Dispute resolution reads the score
as evidence, it does not act on it.

**Flutter impact.** One block in the job detail for ops and for the shipper: side by side crops,
the score, and a button to open a dispute. The driver sees nothing new unless a claim is raised
against them, in which case they see the same pair and can answer it.

**Smallest useful version.** No model: image difference on a fixed grid, threshold, human
review. Ship it to collect labelled pairs, then train.

---

## 2. Shared LTL moves between governorates

**What it is.** Today a job is one shipper, one load, one truck. An LTL (less than truckload)
move lets several shippers share one inter city run: each books a part of the capacity, the
pricing engine prices the share, and the driver runs one route with several pickups and several
drop offs.

**Commercial value.** A full truck between Cairo and Alexandria is cheap per kilo and a single
small load is not, which is why long distance is where a small customer gets priced out today.
Filling the truck is the highest margin move available to MOVZI: the same fuel, the same driver
day, several commissions. It also makes the return leg product (already priced at 0.6) a real
route instead of a lucky match.

**Backend impact.** This is the largest change on this list. `jobs` grows a `run_id`, capacity
becomes a resource that is reserved and released rather than a property of a vehicle class, and
the pricing engine prices against remaining capacity instead of a whole truck. The state machine
stays per job; the run has its own, simpler state. `distanceKm` becomes the sum of the run's
legs, so the ledger has to split commission per job rather than per run.

**Flutter impact.** A new booking surface for a share, with the departure window instead of an
exact time, and a run view for the driver with an ordered list of stops and a per stop POD.

**Smallest useful version.** One fixed corridor (Cairo to Alexandria), one departure per day,
no dynamic pricing: the share price is a table. Prove the fill rate before touching the engine.

---

## 3. MOVZI Business Pass

**What it is.** A monthly plan for merchants: a fixed number of moves or a spend floor, one
invoice at the end of the month instead of cash on delivery, a named account contact, and
dispatch priority on the feed.

**Commercial value.** A shop that moves stock twice a week is worth an order of magnitude more
than a household that moves once. Today every one of those moves is a cash job with a commission
taken from the driver, which is friction for a merchant who needs a receipt and a monthly
statement for their accountant. A pass converts a stream of one off jobs into recurring revenue
with a predictable collection cost, and priority dispatch is something a merchant will pay for
because it protects their delivery promise to their own customers.

**Backend impact.** A `plans` table, an `invoices` table, and a new payment method that the
ledger already half supports (`payment_method` is an enum with `cod` and `online`). The
commission model changes: on a pass job the platform bills the merchant, so the driver payout is
the full price and the commission moves to the invoice. `ledger.writeJobLedger` needs a branch
for that, and the ops ledger view needs an invoice view next to it.

**Flutter impact.** A billing screen in the shipper app: this month, the invoice, the plan, and
a way to upgrade. Dispatch priority is invisible in the app by design.

**Smallest useful version.** One plan, manual invoicing, priority dispatch as a flag on the
account. No self serve billing until merchants ask for it.

---

## 4. Favourite driver

**What it is.** A merchant can mark a driver as a favourite. A job from that merchant is offered
to their favourites first, for a window, before it goes to the open feed.

**Commercial value.** The strongest thing a marketplace can sell a merchant is the same driver
who knows the building, the gate code and the receiver. It reduces failed deliveries, it is the
cheapest retention lever available, and it costs nothing to run: the offer logic already exists,
it just gets a first pass over a smaller list.

**Backend impact.** A `favourites` table (shipper, driver), and one extra step in the offer
pipeline: a first pass restricted to favourites with a timeout, then the open feed. The state
machine does not change. The dispatch endpoint gets a `favourite_only` window so ops can see a
job sitting in that first pass.

**Flutter impact.** A star on the driver card in the shipper app and a list in the account tab.
The driver sees the offer marked as a repeat customer.

**Smallest useful version.** The first pass window and the star. No limits, no paid tiers.

---

## 5. Two way rating

**What it is.** Drivers rate the shipper on two things that decide whether a job is worth taking:
is the load as described, and is the pickup ready when the driver arrives. Today only the
shipper rates the driver.

**Commercial value.** The hidden cost in light freight is the job that looks like a fridge and
turns out to be a flat's worth of furniture, or the pickup that is not ready when the driver
arrives. A driver who can see that a shipper's loads are accurate and ready will take their jobs
first, which is exactly the supply the good merchants need. It also gives MOVZI a fair reason to
restrict an account that keeps wasting driver time, which protects the drivers who make the
marketplace work.

**Backend impact.** The `ratings` table is already per job with a `stars` and tags. Add a `by`
column (`shipper` or `driver`) and a second row per job. Driver payouts must not depend on the
score, or the rating stops being honest: keep it informational, and let ops use it as evidence
in the same way the dispute flow does.

**Flutter impact.** A two question rating at POD for the driver (as described, ready on arrival)
and the shipper's score on the driver's offer card.

**Smallest useful version.** The two questions and the score shown on the offer. No
consequences wired to it in v2.

---

## 6. Mobile production readiness

Four infrastructure decisions that v1 does not make, because a demo does not need them and each
one costs a week.

**WebSockets instead of polling.** The tracking screen and the driver feed poll today. That is
fine for a demo and wrong for a phone on a metered connection in a warehouse: it burns battery
and it shows state that is up to a poll interval old. A socket per signed in app, with the job
state and the last track point pushed from the server, makes the tracking screen live and cuts
requests by an order of magnitude. Backend: one socket endpoint, a fan out keyed by job id and
by zone, and the existing state machine as the source of events. Flutter: one stream per job
instead of a timer, with the poll kept as a fallback for a dropped socket.

**SQLite for the offline queue.** The driver's offline queue is a JSON blob in
shared_preferences today. A full day of POD captures, photos and track points needs a real
store: a table per entity, a durable outbox, and a replay that survives an app kill. Backend:
nothing. Flutter: replace the queue with `sqflite`, keep the same interface so the rest of the
app does not change.

**Google Maps.** `flutter_map` with OpenStreetMap tiles needs no key, which is why v1 uses it.
For production: Google Maps gives Arabic labels, traffic aware ETAs, and a directions intent
that actually opens the local app. Backend: a key, a signed URL proxy if the key must stay
private, and ETA in the quote. Flutter: swap the tile layer and the marker layer, keep the
tracking model.

**FCM.** Push is what makes a driver open the app when a load appears. Backend: a device token
table, a send on job offer, and a delivery receipt log. Flutter: the FCM plugin, a token
refresh, and a deep link from the notification to the job.

**Smallest useful version.** FCM first, because it is the one that changes driver behaviour
directly. SQLite second, because it protects the proof of delivery, which is the money. Maps
third. WebSockets last: the poll is ugly, not broken.
