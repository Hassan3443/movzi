# Product gaps found while working through the Arabic UX review

Four things the review asks for that the product cannot do yet. Each is written down
here rather than built, because building it means deciding a product rule, not fixing a
screen. They are ordered by what they block.

## 1. Nothing can approve a driver

**The review asks for** a verified driver: papers submitted, reviewed, approved, then
jobs. Page 14's whole third stage is «ابعت للمراجعة», and the promise under it is that
someone looks.

**What exists.** The backend has the full ops surface - `GET /ops/kyc`,
`POST /ops/kyc/:driverId/approve`, `POST /ops/kyc/:driverId/reject`, plus jobs, ledger,
disputes, positions and stats - all gated to the `ops` and `admin` roles. The app has
two entry points, `main_driver.dart` and `main_shipper.dart`, and its UI folders are
`driver`, `shipper` and `shared`.

**What is missing.** Any screen that uses those routes. A driver submits five papers,
`drivers.kyc_status` stays `pending_kyc`, `canTakeJobs` stays false, and nothing in the
product can move it. Every seeded driver was approved by the seed, which is why the gap
has never shown up in a demo.

**Why it is not built here.** An approval surface is a product surface of its own -
queue, documents, decision, reason, audit - and it is not in this review's scope.

## 2. There is no way out of a job after pickup

**The review asks for** a cancel dialog that states the real fee and its effect on
payment, with «كمّل النقلة» and «تأكيد الإلغاء» (page 10).

**What exists.** `isCancellableByShipper` covers `requested`, `assigned`,
`en_route_pickup` and `at_pickup`. The dialog is honest about what is true: cancelling
before the goods are loaded is free, and the keep button reads «كمّل النقلة».

**What is missing.** Everything after pickup. Once the goods are in the van the cancel
button is gone entirely, so a driver who stops answering leaves the shipper with no
button at all. `POST /jobs/:id/cancel` has no fee logic either, so even if the action
were offered there would be no number to show.

**Why it is not built here.** It needs two decisions - when cancelling is allowed and
what it costs - and a fee calculation on the server. Both are Hassan's.

## 3. Refunds are not modelled

**The review asks for** «مدفوعاتي» to separate total paid, the value of moves still
running, and refunds (page 11).

**What exists.** Two of the three. The screen leads with what was actually paid, and
states the value of the moves still running beside it.

**What is missing.** Refunds: no table, no refund status on a job, no ledger entry kind
for money returned to a shipper. The split is left out rather than shown as an empty
third column.

## 4. «فيه مشكلة» has nowhere to go

**The review asks for** the receipt to offer «استلمت حاجتك كاملة وسليمة؟» and, when the
answer is no, a way to say what is missing or damaged (page 10).

**What exists.** The question and its confirmation. The receipt asks, and asks again
before it closes the move.

**What is missing.** The report itself. `jobs.dispute_flagged` exists and the ops
disputes queue reads it, but nothing on the shipper side sets it - there is no endpoint
a customer's answer could reach. The button opens a dialog with one button that closes
it, and that is what it will keep doing until the server side exists.

**Why it is not built here.** A screen that collects a complaint and drops it is worse
than a button that admits it has nowhere to send it.
