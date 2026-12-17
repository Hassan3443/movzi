# MOVZI — the features that make it different

The research is blunt about the starting position: matching a truck to a load is no longer a
feature, Trella and Naqla already do electronic booking and GPS tracking, and a new entrant
cannot win by doing the same thing with a nicer screen. So this document does not list
features. It lists the four places where MOVZI can be genuinely hard to copy, what each one
costs, and what evidence would tell you it is working.

Each is marked with what v1 ships.

---

## 1. Photo to quote — the price is the product

**What it is.** The customer photographs the load. MOVZI reads the item list and the photo,
estimates volume and weight, picks the vehicle class that actually fits, and returns a price in
seconds with the reasoning shown: "a fridge and two boxes, 1.8 m³, 90 kg — a van fits, and here
is why it is not a pickup."

**Why it matters here.** The business plan's own problem statement is that customers cannot
compare quotes or judge vehicle suitability. That is not a pricing problem, it is a
translation problem: the customer knows what a fridge is, not what a 9 m³ van is. Every
competitor answers it with a phone call, a broker, or a form with a dropdown of vehicle types
the customer does not understand. Answering it instantly, in the customer's own vocabulary, is
the single clearest reason to open MOVZI instead of calling the guy you used last time.

It also changes the unit economics: a job that needs no human to quote costs almost nothing to
acquire, while every competitor's first touch is a person.

**What v1 ships.** The rules engine: categories, quantities and declared dimensions in,
vehicle class and an explained price out, behind one function so a vision model can replace
the body of it. The photo is captured and stored from day one, which is also the training data.

**What it costs.** v1 is a day of work. The vision model is a week plus an evaluation set of a
few hundred labelled photos, which the pilot produces for free.

**How you would know it works.** Quote-to-booking rate above the manual baseline, and a
measured reduction in the "wrong vehicle, job renegotiated on arrival" rate. If neither moves,
it is a nice screen and not a differentiator.

---

## 2. The return leg — paying the driver for the trip they were going to make anyway

**What it is.** A driver who finishes a job in Alexandria is going back to Cairo empty. MOVZI
offers them a load for the return at a lower price, because the alternative is no revenue at
all. The customer going the same way at the right time pays less than a one-way job would cost.

**Why it matters here.** Empty return legs are the structural waste in Egyptian freight, and
light freight has the same shape: the driver who delivers a fridge to a fifth-floor flat in
Nasr City is driving back to his zone regardless. The driver's income rises without the
customer's price rising, which is the rare change that improves both sides of the marketplace
at once. It also gives MOVZI something to sell the driver that is not a commission discount,
which is the only lever a new platform usually has.

**What v1 ships.** Return-leg pricing as a multiplier on the same pricing function, surfaced in
the quote as "return leg available from X", and matched at dispatch time.

**What it costs.** Low for the pricing, medium for the matching: it needs a real notion of
where a driver is based and where they will be. v1 approximates with zones; production needs
the corridor table.

**How you would know it works.** The share of inter-city jobs that carry a return leg, and the
driver's daily earnings against a non-return baseline. If drivers earn more per day and the
platform's take per job falls slightly, that is the trade working.

---

## 3. Proof that settles an argument

**What it is.** Delivery confirmation is a four-digit code given to the receiver, a geofence
check that the handover happened where it was supposed to, geotagged photographs of the goods
after unloading, and a signature on the screen. One record, created in one moment, impossible
to reconstruct afterwards.

**Why it matters here.** Damage and non-delivery are the two ways a freight marketplace loses
money and reputation, and both come down to evidence that does not exist. The paper waybill is
lost, the photos are on a driver's phone that got wiped, and the argument is one person's word
against another's. This is also what unlocks the B2B repeat account: a retailer with a monthly
statement cannot use a platform where a delivery is a phone call.

**What v1 ships.** The whole flow: OTP, geofence at 500 m, photos, signature, and a job that
cannot reach `completed` without them.

**What it costs.** Two days. The geofence is a distance calculation until PostGIS arrives.

**How you would know it works.** Disputes per hundred jobs, and the average time to resolve
one. Both should fall sharply; if disputes stay flat, the proof is not being used as evidence
in the actual conversation with the customer, which is an operations problem, not a
technology one.

---

## 4. The driver's money — payout speed as the lock-in

**What it is.** The driver is paid on completion, not in thirty days. The app shows a wallet:
what has been earned, what has been paid, what is owed in cash commission. Cash jobs are
tracked against the same ledger, and the balance is deducted from the next digital payout.

**Why it matters here.** Independent drivers finance fuel, tyres and tolls out of pocket, and
the traditional market pays them a month late. Being paid fast is not a feature a driver
compares; it is the reason they keep the app installed. The commission ledger is the other
half: cash still dominates, and a platform that cannot track what it is owed in cash is
lending money it cannot see.

**What v1 ships.** The append-only ledger, the wallet view, the commission owed balance with
the cap that stops job offers when it is passed. The payout itself is a recorded obligation,
not yet a bank transfer.

**What it costs.** The ledger is two days and it must be right the first time. Real payouts are
a week plus the corporate account and the InstaPay integration.

**How you would know it works.** Driver retention at 90 days, and the average days between
completion and payout. If drivers churn at the same rate as a marketplace that pays monthly,
the money was not the reason they stayed.

---

## The supporting features, which are table stakes rather than differentiators

- **Verified driver badge.** National ID, professional licence, vehicle registration, and the
  LTRA operating card, reviewed by an operator, with expiry tracking. Not a differentiator, but
  the thing that makes the badge mean something.
- **B2B account with a monthly statement and an ETA-shaped invoice.** Every completed job as a
  line item with VAT, so the accountant can file it. The integration is later; the document
  shape is not.
- **WhatsApp as an entry point.** A booking can start as a WhatsApp message with a photo, and
  ops converts it into a job. In Egypt the first message is almost never in an app.
- **Cargo cover as an option at checkout**, only once a provider is signed. Until then it is a
  field and a note, and the product must not imply cover it does not have.

---

## What was deliberately left out, and why

- **An in-app wallet holding customer money.** A stored-value wallet needs a Central Bank of
  Egypt licence. The money goes to a licensed provider or stays cash; the platform records what
  is owed.
- **A bidding auction on every job.** Bidding is offered only on long inter-city routes, where
  it makes sense. On a local fridge move, bidding turns a two-minute booking into a
  negotiation, and the customer wanted a price, not an auction.
- **ML pricing.** There is no data yet. The rules engine is explainable, which is worth more
  than an unexplainable 4% better price at zero jobs.
- **Route optimisation.** One city and one corridor do not need it, and it is the easiest way
  to spend a month on something the customer will not notice.

---

## The order to build them in, if the pilot forces a choice

1. Photo to quote. It is the reason the customer chooses MOVZI, and it is cheap.
2. Proof of delivery. It is the reason the B2B account renews.
3. The driver's ledger and fast payout. It is the reason the driver stays.
4. The return leg. It is the reason the economics work at scale, and it needs volume to matter.

Everything else can wait for the second city.
