# MOVZI Business — what was built

The expansion in Hassan's 28-section brief (Dec 21 2026): one backend, three
products, identity-based accounts with companies and roles, a business workspace
that books real shipments on the existing engine, and a driver application that is
its own install.

Everything below says which of the four honest categories it is in:

- **Implemented and tested** — code plus an automated test that runs.
- **Implemented, unverified** — code written, but nothing here exercised it.
- **Blocked** — could not be done in this environment, with the reason.
- **Deferred** — deliberately not built (spec section 25).

---

## 1. Architecture summary

The platform was not rebuilt. What was there stays there:

```
customer app ─┐                    ┌─ auth   (users, OTP, sessions, roles)
business app ─┼── HTTPS/JSON ──▶  API  quotes (zones, vehicles, estimator, pricing)
driver app   ─┤   (Fastify)        │  jobs   (state machine, events, assignment)
ops (web)    ─┘                    │  pod · ledger · driver · ops · casework
                                   └─ NEW: business (organizations, memberships,
                                            branches, customers, templates, reports)
                                              │
                                       SQLite (additive migrations)
```

- One identity: `users` is unchanged. A company is an **organization** the person
  belongs to, never a second account with a second phone (spec section 3).
- One booking engine: `POST /jobs` was lifted into `domain/booking.ts` and both the
  personal route and the business route call it, so a company shipment takes the
  same quote, the same claim, the same state machine and the same events. The
  business route only adds columns to the row it writes.
- One pricing engine: business booking calls `POST /quotes`, which is the same
  estimator and price function the customer app uses. No second price list exists.
- One authorization authority: the server. Every business route resolves the
  caller's membership and asks the permission matrix before it reads a row
  (`domain/organizations.ts`). A non-member gets **404**, not 403, so a company id
  cannot be probed.

## 2. New application structure

One Flutter project, three products (spec section 2, "smallest safe migration"):

| Product | Entry point | Build | Application id | Name |
|---|---|---|---|---|
| MOVZI (customer + business) | `lib/main_customer.dart` | `--flavor customer` | `com.example.movzi_app` | MOVZI |
| MOVZI Driver | `lib/main_driver.dart` | `--flavor driver` | `com.example.movzi_app.driver` | MOVZI Driver |
| MOVZI Operations | `lib/main_ops.dart` | web build | (web) | MOVZI Operations |

- `lib/core/product.dart` holds the product constant (`MOVZI_PRODUCT`), the name and
  the application id, so the Dart side states the separation as well as Gradle.
- Android flavors in `android/app/build.gradle.kts`: separate `applicationId`,
  `app_name` resource and launcher icon (`android/app/src/driver/res/...`), so both
  apps install **side by side** on one phone.
- `tool/build_flavors.sh customer|driver` builds either one with the right entry
  point and `--dart-define=MOVZI_PRODUCT=…`.
- The app-level guard is `WrongAppScreen`: a customer account signed into the driver
  install (or the reverse) is told which app to open. Screens are not hidden by
  navigation, and the server refuses the calls regardless of the build.

Shared code: the whole `lib/` tree is shared, so there is no duplicated business
logic to drift. A `packages/` split was rejected as the larger migration the spec
said to avoid.

**Implemented and tested**: the flavor config, the product constant, the guard.
**Blocked**: building an actual APK in this environment — there is no Android SDK
here. The Gradle change is a normal flavor block, but it has not been compiled, so
treat the APK path as unverified until Hassan runs `tool/build_flavors.sh`.

## 3. Database schema changes

New tables (all `CREATE TABLE IF NOT EXISTS`, `backend/src/db/schema.sql`):

| Table | What it holds |
|---|---|
| `organizations` | the company: name, category, governorate/area, logo, verification status, account status + reason |
| `organization_memberships` | (person, company, role, status) — the role lives here, not on the user |
| `organization_invitations` | a phone, a role, an expiry, and who accepted |
| `organization_locations` | branches/showrooms/warehouses, archived not deleted, `is_preferred` |
| `business_customers` | the company's private address book (a contact, not an account) |
| `business_customer_addresses` | a customer's saved addresses |
| `shipment_templates` + `shipment_template_items` | reusable cargo lists; **no prices stored** |
| `organization_audit_events` | who did what inside the company |

Columns added to existing tables (`migrate()`, guarded by `PRAGMA table_info`):

- `jobs`: `organization_id`, `created_by_user_id`, `pickup_location_id`, `order_ref`,
  `payment_responsibility` (default `recipient`), `booking_source` (default
  `personal`), `driver_instructions`, `internal_notes`.
- `quotes`: `organization_id`, `created_by_user_id`.
- Indexes: `jobs(organization_id, created_at DESC)`, `jobs(pickup_location_id)`.

Nothing was dropped, renamed or reset. Every existing row keeps `booking_source =
'personal'` and no organization, which is exactly what it was.

## 4. Migration instructions

The migration is the one that already runs at boot.

1. Deploy the code. `migrate(db)` runs on start: `schema.sql` creates the new tables
   (`IF NOT EXISTS`), then the column adds run behind `PRAGMA table_info` checks.
2. Existing users need no backfill: a personal account is already its own workspace,
   and `GET /business/workspaces` answers with the personal row plus any companies.
3. Verify with `npm run seed` on a scratch database (it runs the seed's own
   consistency check and refuses to finish if the ledger, ratings or event chains
   disagree), or `GET /api/v1/health`.
4. There is no destructive step and no down-migration that drops a column: rolling
   back the code leaves the new tables in place, unused.

**Implemented and tested** by `tests/migration.test.ts` (existing) and by the seed
check running in `tests/seed.test.ts`.

## 5. Backend endpoints

All under `/api/v1`, all authenticated. `:orgId` is always the company the caller is
a member of; anything else is a 404.

Workspaces and the company
- `GET /business/workspaces` — personal row + every company with the caller's role and capabilities
- `POST /business/organizations` — create (transactional; idempotent by key **and** by owner+name)
- `GET /business/organizations/:orgId` · `PATCH …/:orgId` · `GET …/:orgId/audit`

Branches
- `GET/POST /business/organizations/:orgId/branches`
- `PATCH …/branches/:branchId` · `POST …/archive` · `POST …/restore` · `POST …/prefer`

Customers
- `GET/POST /business/organizations/:orgId/customers`
- `PATCH …/customers/:customerId` · `POST …/archive` · `POST …/addresses`
- `GET …/customers/:customerId/shipments`

Templates
- `GET/POST /business/organizations/:orgId/templates`
- `PATCH …/:templateId` · `POST …/duplicate` · `POST …/archive`
- `POST …/templates/from-shipment/:jobId`

Shipments
- `GET /business/organizations/:orgId/shipments` — filters (status, from, to, branchId, createdBy, q) + keyset cursor
- `POST …/shipments` — book from a quote (refuses `cargo_over_capacity`)
- `GET …/shipments/:jobId` · `POST …/shipments/:jobId/cancel`

Numbers
- `GET /business/organizations/:orgId/dashboard?branchId=`
- `GET /business/organizations/:orgId/reports?from=&to=&branchId=&status=`
- `GET /business/organizations/:orgId/reports.csv`

Team
- `GET /business/organizations/:orgId/team`
- `POST …/team/invitations` · `POST …/team/invitations/:id/revoke`
- `PATCH …/team/:memberId` · `DELETE …/team/:memberId` · `POST …/suspend` · `POST …/restore`
- `GET /business/invitations` · `POST /business/invitations/:id/accept` · `…/reject`

Operations
- `GET /ops/businesses` · `GET /ops/businesses/:id` · `POST /ops/businesses/:id/suspend` · `POST …/restore`

Driver-visible
- every job serialization now carries `business: {organizationName, branchName, orderRef,
  paymentResponsibility, driverInstructions, badge}` — and never the company's internal notes.

## 6. Organization permission matrix

| Capability | owner | manager | dispatcher | accountant |
|---|:--:|:--:|:--:|:--:|
| view the company | ✓ | ✓ | ✓ | ✓ |
| change company settings | ✓ | – | – | – |
| view branches | ✓ | ✓ | ✓ | ✓ |
| add/edit/archive branches | ✓ | ✓ | – | – |
| view customers | ✓ | ✓ | ✓ | ✓ |
| add/edit customers | ✓ | ✓ | ✓ | – |
| view templates | ✓ | ✓ | ✓ | ✓ |
| add/edit templates | ✓ | ✓ | ✓ | – |
| create shipments | ✓ | ✓ | ✓ | – |
| cancel shipments | ✓ | ✓ | – | – |
| view shipments | ✓ | ✓ | ✓ | ✓ |
| **see shipment costs** | ✓ | ✓ | **–** | ✓ |
| **see the quote of the booking being made** | ✓ | ✓ | **✓** | ✓ |
| view reports | ✓ | ✓ | ✓ | ✓ |
| financial reports | ✓ | ✓ | – | ✓ |
| export CSV | ✓ | ✓ | – | ✓ |
| **reassign a shipment's responsible employee** | ✓ | ✓ | **–** | – |
| **read the delivery code** (delivery stage only) | ✓ | ✓ | **own shipments only** | – |
| **confirm receipt on the company's behalf** | ✓ | ✓ | **own shipments only** | – |
| manage the team | ✓ | – | – | – |
| read the audit trail | ✓ | ✓ | – | – |

This is an **engineering reading of spec section 14**, not Hassan's own words: a
dispatcher books and tracks but does not see what the company pays; an accountant
sees every cost and can export, but cannot book or cancel. The server enforces it;
the app only reflects it.

**Quote visibility is its own capability** (`shipments.quote`), separate from
`shipments.costs`. A dispatcher holds the first and not the second: they see the
price of the booking on the screen in front of them, and no historical spending,
no dashboard cost tile, no financial report, no CSV. The two are separate so a
later change to one cannot widen the other. A dispatcher also now reads reports
(counts, states, the branch breakdown) without a single money field, which is the
narrower reading of "authorized operational data".

**Restricted fields are absent, not null.** For a role without the capability the
API does not send `cost`, `pricing`, `cash`, `internalNotes`, the cancellation
charge or the compensation at all. A `null` still tells a client that a price
exists and where it would live; a missing key is the version a client cannot
undo, and it is what the tests assert (`'cost' in shipment === false`).

## 6b. Who the shipment belongs to

Hassan's decision of 21 Dec, after the delivery-code question: **the shipment
belongs to the organization, and one employee is responsible for it at a time.**

- `created_by_user_id` is the creator, kept forever for the audit trail. It is never
  rewritten, and it is not what answers "who is on this now".
- `assigned_employee_id` is the person responsible right now. It is set to the creator
  when the booking is made, and it moves independently of the creator from then on.
- Removing or suspending an employee does **not** move, cancel or hide their shipments.
  It sets `reassignment_required = 1`, records a `business_reassigned` job event with the
  reason, and notifies the people who hold `shipments.reassign`.
- The dashboard answers `reassignment: {count, shipments[]}` and shows one attention
  line to a role that can act on it, linking to the shipment itself.

**The delivery code belongs to the receiver.** It exists only in the delivery stage
(`at_dropoff`, `delivered`); outside it the server answers `code_not_due` and the app
does not offer the button. Owner and manager may read it on any company shipment, a
dispatcher only on a shipment they are currently responsible for (`not_assigned`
otherwise), an accountant never (`role_forbidden`). Every read is recorded.

**Confirming receipt is the company's own act**, not the recipient's verification: it is
refused until the proof of delivery is in place, the code is verified
(`pod_otp_verified_at`), and any cash the recipient owed has been collected. It stores
`confirmation_actor_user_id` and `confirmation_at`, and the shipment then reads
«اتأكد الاستلام بواسطة …» with the person's name.

`tests/businessResponsibility.test.ts` walks the nine rules in Hassan's order:
the creator is not the assignee, responsibility moves and is audited, an inactive
employee cannot be made responsible, the code is refused outside its window, a
dispatcher reads only their own, an accountant never does, receipt is refused without
the evidence, and suspending the responsible employee flags the shipment and tells the
assigners.

## 7. Modified and created files

Created (backend)
- `src/domain/organizations.ts` — roles, matrix, membership resolution, audit, the driver-facing business block
- `src/domain/booking.ts` — the one quote→job path both products use
- `src/routes/business.ts` — every business endpoint
- `src/seed/business.ts` — the السعداوي للأثاث demo workspace
- `tests/businessHelpers.ts`, `tests/businessFoundation.test.ts`, `tests/businessBooking.test.ts`, `tests/businessCrossRole.test.ts`

Modified (backend)
- `src/db/schema.sql` (8 tables), `src/db/index.ts` (columns + indexes)
- `src/app.ts` (register four business modules + ops business routes)
- `src/routes/jobs.ts` (`POST /jobs` and `POST /jobs/:id/cancel` now call the shared functions)
- `src/domain/cancellation.ts` (`cancelJob`, lifted from the route)
- `src/domain/jobs.ts` (`business` block in the serialized job)
- `src/routes/ops.ts` (`registerOpsBusinessRoutes`)
- `src/lib/errors.ts` (business refusal codes)
- `src/seed/data.ts` (four demo logins), `src/seed/seed.ts` (calls the business seed), `src/seed/verify.ts` (totals stated as personal + business)
- `tests/seed.test.ts` (personal-only counts; the seeded dispute count is 3)

Created (Flutter)
- `lib/core/product.dart`, `lib/main_customer.dart`
- `lib/data/models/business.dart`, `lib/data/repositories/business_repository.dart`, `lib/data/state/workspace_controller.dart`
- `lib/ui/business/`: `business_common`, `business_shell`, `business_choice_gate`, `business_onboarding_screen`, `business_dashboard_screen`, `business_shipments_screen`, `business_new_shipment_screen`, `business_management_screens` (branches, customers, templates, team), `business_reports_screen`, `business_company_screen`, `business_switcher`
- `lib/ui/ops/ops_business_tab.dart`
- `test/business_shots_test.dart` (16 renders), `tool/build_flavors.sh`
- `android/app/src/{customer,driver}/` (name resources; the driver's own launcher icons)

Modified (Flutter)
- `lib/app.dart` (product guards, business workspace routing), `lib/ui/shared/account_screen.dart` (workspace switcher row)
- `lib/ui/shared/destination_bar.dart` (optional `highlightIndex`, so only the business shell changes)
- `lib/data/api/api_client.dart` (`delete`), `lib/data/state/providers.dart` (business repository), `lib/data/state/session_controller.dart` (a registration is what earns the personal/business question)
- `lib/l10n/app_ar.arb`, `app_en.arb`, `app_localizations.dart` (1663 → 1671 keys, ar == en)
- `lib/ui/ops/ops_shell.dart` (Business tab), `android/app/build.gradle.kts`, `AndroidManifest.xml`
- `docs/screen-coverage/build_business.py` (the PDF builder)

## 8. Separate customer and driver build instructions

```bash
cd apps/movzi_app
flutter pub get

# the customer app (personal + business workspaces)
./tool/build_flavors.sh customer
#   -> build/app/outputs/flutter-apk/app-customer-release.apk

# the driver app (its own id, name and icon; installs alongside)
./tool/build_flavors.sh driver
#   -> build/app/outputs/flutter-apk/app-driver-release.apk
```

Run them on a device:

```bash
flutter run --flavor customer -t lib/main_customer.dart --dart-define=MOVZI_PRODUCT=customer
flutter run --flavor driver   -t lib/main_driver.dart   --dart-define=MOVZI_PRODUCT=driver
```

The API base URL is `--dart-define=MOVZI_API_BASE_URL=…` as before. **Unverified
here**: no Android SDK in the build environment, so the two APKs were not compiled.

## 9. Operations access instructions

- Ops is the same Flutter project built for the web: `flutter build web -t lib/main_ops.dart`
  (`--dart-define=MOVZI_PRODUCT=operations` for the wrong-app guard).
- Sign in with a seeded ops account (`+201000000001`, demo only) or any account with
  role `ops`/`admin`. The Business tab appears beside KYC, disputes, returns and appeals.
- The desk can read companies, their people, branches, shipments, complaints and the
  company's audit trail; it can suspend an account with a reason and restore it. It
  cannot see a company's private customer directory, change a role, or touch money.
- Every suspension is written to `organization_audit_events` with the operator and reason.

## 10. Business demo walkthrough

Sign in on the demo build with any of the four company logins:

| Phone | Person | Role |
|---|---|---|
| +201000000051 | حسن أشرف | owner |
| +201000000052 | منى عبد الرحمن | manager |
| +201000000053 | أحمد شعبان | dispatcher (no costs, no reports) |
| +201000000054 | سارة فؤاد | accountant (costs, reports, no booking) |

The company is **السعداوي للأثاث** with three branches (معرض العبور، مخزن مدينة نصر،
فرع المعادي), five customers, four templates, and ten shipments: four completed, one
completed-with-a-complaint, one in transit, one assigned, two waiting (one scheduled
for tomorrow), and one cancelled before pickup. Every dashboard number is computed
from those rows, so the home screen and the shipment list always agree.

A five-minute walk: home (metrics + attention) → النقلات (filter by status) → طلب
جديد (pick the مخزن branch, a saved customer, a template, get the price, confirm) →
الرئيسية (the new shipment is in the live list) → التقارير (today's numbers moved) →
الشركة → فريق العمل (change a role) → switch workspace to the personal account and
back.

## 11. Automated test results

Backend, `cd backend && npx vitest run`:

```
Test Files  51 passed (51)
     Tests  305 passed (305)
  Duration  ~78s
```

265 of those existed before this work; 32 are new:

| File | Tests | What it covers |
|---|--:|---|
| `tests/businessFoundation.test.ts` | 10 | personal account creates a company and keeps its history; retry does not create a second company; workspaces list; one person in two companies; 404 for an outsider; two companies cannot read each other; a revoked membership loses access immediately; an invitation only works on its own number; role change; the last owner cannot be demoted; a manager cannot manage the team |
| `tests/businessBooking.test.ts` | 11 | book from a template at the estimator's price; a changed load is repriced; an over-capacity load is refused; address snapshots survive a branch edit; archiving keeps the shipment and blocks new bookings; customer + booking to their address; cancel under the personal policy; a finished shipment becomes a template without a price; dispatcher sees no cost while the accountant does; reports count only the company's rows with a stated denominator; the dashboard is computed from the shipments |
| `tests/businessPermissions.test.ts` | 7 | the matrix on four independent sessions: a dispatcher books with a quote and receives no cost key anywhere (list, detail, dashboard, reports); an accountant reads every cost and CSV and cannot book or cancel; a manager cancels and cannot manage the team or the company; the owner holds every granted capability; the workspaces endpoint reports each role with its real capabilities and Arabic label; one company cannot read another on any route or through a crossed shipment id; suspension and removal take effect on the member's next request with the same token |
| `tests/businessE2E.test.ts` | 1 | section 18's twenty steps in order with seven real sessions (owner, manager, dispatcher, accountant, driver, operations, and the owner refused on the booker's own action): company, branch, two invitations, saved customer and template read by the employee, quote, booking by the employee, driver offer, acceptance, owner dashboard, pickup with condition photos, tracking by the manager, POD with the delivery code, cash collection, receipt confirmation, report reconciliation, accountant export, dispatcher refusals, ops investigation |
| `tests/businessResponsibility.test.ts` | 8 | Hassan's ownership model of 21 Dec: the creator and the responsible employee are two facts; responsibility moves and the move is audited; an inactive employee cannot be made responsible; the delivery code is refused outside the delivery stage; a dispatcher reads the code only on their own shipment and an accountant never; confirmation is refused without the proof, the code and the cash; suspending the responsible employee flags their shipments and notifies the assigners |
| `tests/businessCrossRole.test.ts` | 3 | one shipment business → driver (badge, branch, no internal note) → accept → dashboard → pickup evidence → tracking → POD → owner confirmation → dashboard/report totals → driver wallet → ops investigation; ops suspend/restore with the reason in the audit trail; a driver gets no business workspaces |

Flutter, `cd apps/movzi_app`:

- `flutter analyze lib/` — **no errors**.
- Non-golden suite: **134 passing, 3 failing**. The 3 failures are
  `rating_test`, `pod_signature_test`, `ops_approve_unseen_test`, and they fail
  **identically at the hand-over commit `24edf0d`** (verified in a clean worktree),
  so they are pre-existing and not caused by this work.
- `flutter test test/business_shots_test.dart` — **25 tests, all passing**, writing 26
  renders. Two of them tap the sheet's writes and assert the request that left the
  phone; the reassignment one caught a real defect before it shipped (the sheet was
  sending the membership row id where the server expects the person's user id).
- One pre-existing failure was fixed: `glyph_coverage_test` failed at `24edf0d`
  because the Arabic and English camera-permission sentence used `←`/`→`, which the
  bundled fonts cannot draw. Both now use `/`.

## 12. Cross-application verification results

**Verified by test** (`tests/businessCrossRole.test.ts`): a company employee books;
the driver sees the offer with the `طلب بيزنس` badge, the company name, the branch and
his instructions, and not the company's internal note; accepts; advances through
pickup, condition photo, loaded, in transit, at dropoff; submits the code, photos and
signature; the owner confirms receipt; the dashboard's delivered count and spend move;
the report counts the move as completed at the right cost; the driver's wallet carries
the job; ops can open the shipment and the company.

**Verified by render**: the business screens, the separated driver app's entry screen
and the wrong-app guard are in the PDF (deliverable 15).

**Not verified**: the two APKs (no Android SDK here), and a real phone-to-phone run of
the customer app against the driver app.

## 13. Remaining limitations

- **No driver location tracking.** The tracking map draws a straight line because the
  tracking table is still empty; business shipments inherit that. Not a regression.
- **No push notifications.** `POST_NOTIFICATIONS` is absent and no push channel
  exists; the dashboard's "needs attention" list is the only signal.
- **Cash only.** Card payment is unavailable, so `payment_responsibility` records who
  owes the cash; there is no online settlement for a company.
- **Reports have no delay metric**, deliberately: the product has no promised delivery
  time to measure against.
- **Business verification is a status field only** (`basic` → `verified`), with no
  document workflow. Credit, contract pricing and postpaid accounts do not exist.
- **Invitations are in-app only** — there is no SMS, so the invitee sees the invitation
  when they open the app with that number.
- **The demo company's four logins are seeded demo accounts**; the hosted demo re-seeds
  on a cold start, so anything created there is gone after it sleeps.
- **Two golden trees are absent from this checkout**: `test/goldens/screens/` and
  `test/goldens/auth/`. `screens_shots_test` and `auth_shots_test` therefore fail on
  "non-existent file" for every case before rendering anything. This is a gap in the
  tree that was handed over, not a regression: the business renders are generated from
  `business_shots_test.dart`, which ships with its goldens.
- **The customer/driver APKs are uncompiled here** (no Android SDK in this environment).
- **No searchable governorate/area picker and no logo upload in onboarding**: the
  fields are present and stored, but the picker is a text field and the logo is a photo
  id with no crop step.
- **No receipt destination**: «الإيصالات» is not built, because there is nowhere real
  for a receipt to go yet. It is listed here rather than shown as a dead button.

## 14. Deferred features (spec section 25 — not built, no buttons for them)

Multi-stop delivery · multi-vehicle shipments · bulk Excel order import · route
optimisation · recurring scheduled shipments · business subscriptions · enterprise
APIs · contract-based pricing · postpaid company accounts · credit limits ·
merchandise cash-on-delivery collection · advanced tax invoicing · automated business
document verification.

None of these has a screen, a button, a route or a column. The one place the
architecture leaves room is `organizations.verification_status`, which exists because
section 6 asked for the model, not the workflow.

## 14b. The refinement round (21 Dec, Hassan's second brief)

Four things were wrong in the first hand-over. Each one, its cause, and what
changed.

### a. Two screens in the first PDF were Flutter error pages

Page 10 (the company screen) and page 15 (operations, business tab) were red
error screens. Cause, found by making the render harness fail instead of
photograph:

- **Company screen, app bug.** The settings sections used `ListTile` without a
  `Material` ancestor. `ListTile` asserts one is present and throws "No Material
  widget found" during layout, so the whole body became an `ErrorWidget`. It never
  showed in the app because the real shell supplies a `Scaffold`; the harness
  rendered the screen bare. The screen now mounts inside the same ancestry the
  app gives it, and the harness renders the shell.
- **Operations tab, harness bug.** `OpsBusinessTab` is a pane, not a screen: it
  was rendered with no `Scaffold` and no bounded height, so it laid out unbounded.
  Fixed in the harness by wrapping it the way the operations shell does.
- **Both were published because the pipeline had no error check.** `_shot()` now
  calls `_expectClean()` first: it drains every `tester.takeException()`, looks for
  an `ErrorWidget` in the tree, and fails the test with the exception text. A
  golden is only written for a render that threw nothing. This is the guard that
  would have caught both, and it caught the company-screen bug on its first run.

A second, quieter defect came out of the same pass: `BusinessAvatar` drew its
initials with a bare `const TextStyle(...)` that named no font family, so Arabic
initials fell back to a face without Arabic and printed as boxes. It now uses the
theme's text style.

### b. The dispatcher page contradicted the permission matrix

Page 8 was labelled "dispatcher", showed **مالك الحساب**, three costs
(1,150 / 780 / 640 EGP) and the cancellation actions, with one row saying the cost
was hidden. Causes, in the order they mattered:

1. **The render had no role at all.** The harness seeded a workspace with the
   owner role and no session, then labelled the page from its own caption. The
   screenshot was never signed in as anybody, so it could not disagree with the
   picture and agree with the matrix at the same time.
2. **The role label had a lying default.** `businessRoleLabel` fell through to
   "منظّم نقلات" for any unknown role, and the workspace model defaulted a missing
   role to `dispatcher`. Both now say an explicit "دور غير معروف" and treat an
   unknown role as holding no capability.
3. **`orgJson` returned `roleLabel: role`** — the raw English word in a field the
   app renders as the Arabic label. The server now sends the Arabic label from the
   one function that maps roles to words.
4. **A dispatcher could reach a report with money in it**, and the dashboard sent
   `spent: null` rather than nothing. Both are fixed: see the capability split
   above.

What the PDF now shows is four renders of the same dashboard, each signed in as a
different role against a mock that answers the way the server answers for that
role, plus the dispatcher shipment list with the cost absent. The tests that hold
this down use four independent tokens and assert on the response bodies.

### c. Cached role data

The business shell is keyed by `organizationId:role`. Changing company, or having
your role changed inside one, remounts the shell and every screen reloads; there
is no path where one role's numbers stay on screen under another role's name. On
the server side the next request is refused if the membership is gone, and the
workspace list drops a company the person is no longer in.

### d. The report that did not add up

Page 9 read "10 total" beside 5 completed, 2 active and 1 cancelled: two
shipments unaccounted for. They were not missing, they were unnamed — a move
still `requested` with no driver yet, and one `expired`. The server now counts
every state (`byStatus`), sends the leftover as `other`, and reports `accounted`
alongside; the screen prints the arithmetic under the tiles, so the four numbers
always equal the total. The completion rate keeps its denominator on the card.

### e. What the twenty-step run found that is still open

Two limits are real and are **not** silently changed, because both would widen who
may act on someone else's move:

1. **The delivery code and the receipt confirmation belong to the booking
   employee.** A company shipment is booked on the employee's own account, so
   `/jobs/:id` and `confirm-receipt` are theirs. If that dispatcher is off shift
   or has left, no one else at the company can read the code or close the move.
   The E2E test asserts the owner is refused today, so the limit is documented in
   the suite rather than discovered later.
2. **`shipments.view` has no delivery-code surface at all.** The business
   shipment payload carries the status and the proof, not the code the receiver
   needs.

Both need Hassan's decision: whether the company (which role) may hold the code
and confirm receipt on a move its employee booked.

## 14c. The visual pass (in progress)

Hassan's third brief is the design one, in his order. What is done, and what is
not, so nobody mistakes a partial pass for a finished one.

### Shared pieces (section 3)

- One card surface (`BusinessListCard`), one row (`BusinessRow`), one tag
  (`BusinessTag`), one metric tile with a semantic icon, one lime primary button
  with no black outline. The management screens all use them now.
- A count carries its noun: `businessCountLabel` picks the Arabic form the
  language actually uses (singular, dual, 3-10 plural, 11+ singular-accusative),
  so a page says «3 فروع», never a bare «3».
- Dates read as a person says them: `businessDate` gives «15 ديسمبر», and
  `businessDateTime` adds «3:10 م». The reports trend used to print `12-15`.
- Phones are LTR inside Arabic text: `businessPhone` groups the digits and wraps
  them in isolate markers, so «+20 100 000 0051» keeps its order in an RTL line.
- The shot harness now decodes the brand asset before the frame, so the logo in a
  render is the logo a person sees rather than an empty box.

### Screens reworked

| Section | Screen | What changed |
|---|---|---|
| 4 | Account type | The brand mark, the question, the supporting line, two distinct cards, one primary action. |
| 6 | Home | Labelled branch selector and workspace switch instead of bare icons; four metric tiles with their own icons; actual spend and the estimate for live moves are two separate facts; the duplicate "new shipment" quick action is gone; active cards carry the MOVZI reference, the company order number, the route, the driver, the time, the cost and «تابع النقلة»; attention items are coloured by urgency (a scheduled booking is information, a complaint is a fault) and open the shipment. |
| 8 | Shipments | MOVZI reference *and* company order number, scheduled date and time, driver, cost, cancel where the role allows it. |
| 9 | Reports | Branch rows are a card with «4 نقلات» and the money; the trend prints «15 ديسمبر»; the reconciliation line states the arithmetic. |
| 10 | Company | One title; the team count says «4 أعضاء»; **the buttons that went nowhere are gone** — "transport expenses" and "receipts" pointed at the team screen, and notifications/help/complaints were empty callbacks. Reports and the language switch now go where they say. |
| 11 | Branches | One title; «3 فروع»; a card with the kind, the area, the full address (no ellipsis), a «الفرع الأساسي» tag instead of an unexplained star; the black-ringed FAB became a full-width lime button; a line explains what the main branch is for. |
| 12 | Customers | «N عميلًا» with the noun, a card, the phone LTR, the saved address on two lines. |
| 13 | Templates | «N قوالب», a card, the piece count as a fact. |
| 14 | Team | «N أعضاء», a card, role in words, phone LTR, «أنت» on your own row, a separate invitations card, and the invite action as a full-width button. |

| 5 | Onboarding | Step name and number under the progress bar, and the primary action moved into a keyboard-safe footer so the button is never under the keyboard. Every field keeps its value when the person goes back. |
| 7 | Quick booking | One title and a step indicator with the step's name; the branch is a compact summary with a change action opening a searchable sheet instead of a permanent radio list; the customer strip of chips became a searchable picker by name or normalised phone, with a new-recipient option; one action per heading. |
| 15 | Operations | A heading that counts the queue («2 شركة»), an intro line, a searchable card, counts with their nouns, the status as a tag, suspend/restore where the desk can act, and a real empty/error state instead of a retry button with an exception in its label. |
| 16 | Driver | Reviewed. The driver install already carries its own brand, illustration, +20 phone field and terms; nothing needed. |
| — | States | The error state is now a render of its own (503 from the server), and it says what the person can do rather than printing the exception. The permission-denied state is rendered as an accountant opening the booking screen. Empty states were already rendered. |

Two fixes fell out of rendering the error state: the dashboard's future was
unhandled between the request and the frame, so a failed load also escaped as an
uncaught exception; and the error body printed `ApiException(server, 503, …)` at
the person. Both are fixed.

### Still owed in this pass

- Searchable governorate and area selectors, and an optional business logo, in
  onboarding (section 5). The fields exist and are consistent; they are text
  inputs, not the dependent selectors the brief asks for.
- No receipt destination exists, so «الإيصالات» stays off the company screen and
  belongs in the limitations list.
- Loading states are not rendered as their own screenshots (the spinner is the
  only thing to see), and the offline state is the same screen as the 503 error.
- `test/goldens/screens/` is missing from this tree, so `screens_shots_test`
  fails on "non-existent file" for all 97 of its cases before rendering anything.
  That is a pre-existing gap in the checkout, not a regression from this work.

## 15. The PDF

`docs/screen-coverage/build_business.py` builds it from the renders in
`apps/movzi_app/test/goldens/business/`:

```bash
cd apps/movzi_app && flutter test test/business_shots_test.dart --update-goldens
cd ../.. && python3 docs/screen-coverage/build_business.py
google-chrome --headless --disable-gpu --no-sandbox --no-pdf-header-footer \
  --print-to-pdf=/downloads/pdf/movzi-business.pdf \
  file:///downloads/pdf/movzi-business.html
```

17 pages: the first question, onboarding, the home (filled and empty), quick booking,
shipments (owner and dispatcher), reports, company/branches/customers/templates/team,
operations, and the separated driver app with the wrong-app guard.
