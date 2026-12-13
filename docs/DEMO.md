# Showing MOVZI

A three-minute walkthrough for a reviewer, a grant panel, or a co-founder. Open
`http://localhost:4000` after `npm install && npm run seed && npm run dev` in `backend/`, and
pick a role from the landing screen.

## The one sentence

MOVZI lets anyone move anything — a fridge, a shop's stock, a small commercial load — and get a
price in seconds instead of a phone call, while the driver gets the job, the route back, and
paid on delivery.

## Minute one — the customer

Start as the shipper. Say what you are moving: a fridge and two boxes. Pickup in Nasr City,
dropoff in New Cairo, now.

The point to make out loud: **the customer never chooses a vehicle.** They describe the load and
MOVZI answers with the class that fits and the reason it fits — "1.8 m³ and 90 kg, a ربع نقل
carries it". A competitor asks the customer to pick from a list they do not understand, or puts
a person on the phone.

Then show the price breakdown: base, distance, loading help, and the return leg offer at the
bottom. Book it.

## Minute two — the driver

Switch to the driver view. The job card shows the net payout, not the gross price — what the
driver actually takes home — with the distance, the zones, the cargo and the timing. Accept it.

Walk the job through: en route, at pickup, loaded, in transit, at dropoff. Then the proof of
delivery: the receiver's four-digit code, two photos, a signature. Say what this is for: it is
the record that settles a damage argument three weeks later, and it is the reason a retailer
will put a monthly volume through the platform.

Then the wallet. Balance, what is owed in cash commission, the payout history. The line to use:
**the driver is paid on delivery, not in thirty days, and the cash he collected is tracked
against the same ledger.** That is why he keeps the app.

## Minute three — the operator

Switch to ops. The dashboard: jobs today, GMV, take rate, fill rate, on-time percentage.

The KYC queue: a driver's national ID, licence, vehicle registration and the LTRA card side by
side, with approve and reject. Say that the badge on the driver's card is a person whose papers
an operator actually looked at, and that documents expire and a lapsed driver stops receiving
jobs automatically.

The ledger: every commission and every payout, append-only, and it adds up to the jobs. If it
ever does not, that is the alarm.

## The four questions a panel will ask, and the answers

**"How is this different from Trella or Naqla?"** They do heavy freight and large shippers.
MOVZI does the load a person or a small business has, prices it instantly without a human, and
wins on the two things a big platform cannot copy quickly: the return leg and paying the driver
on completion.

**"Why will drivers join?"** Because they earn more per day, not because the commission is
lower. The return leg fills the empty trip home and the payout arrives the same day.

**"Why will customers come back?"** Because the price is instant and the delivery is evidenced.
The second booking is the metric, not the first.

**"What is not built?"** Say it plainly: no route optimisation, no machine-learned pricing, no
wallet holding customer money, no live tax-authority e-invoicing, no insurance until a provider
is signed. Each one is in `docs/ARCHITECTURE.md` with the reason.

## If someone asks to see it on a phone

The Flutter source in `apps/` is the real client. It has not been compiled in the build
environment, so say that rather than implying it was tested on a device, and show the web demo
as the working proof of the product logic.
