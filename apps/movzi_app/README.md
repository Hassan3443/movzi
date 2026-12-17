# MOVZI — Flutter client

MOVZI is a light-freight marketplace for Egypt: a customer moves one bulky item, an
appliance, cartons or a small commercial load, and an independent driver with a
pickup, a half-truck or a jumbo takes it. This project is the mobile client for both
sides of that marketplace, from one codebase.

The contract is `SPEC.md` (product, states, pricing) and `API.md` (endpoints). Where
this README and those disagree, they win.

---

## Run it

The Flutter SDK is not installed in the environment this tree was written in, so
nothing here has been compiled. These are the commands a developer with Flutter
3.22 or newer runs:

```bash
cd apps/movzi_app
flutter pub get

# the customer app
flutter run -t lib/main_shipper.dart

# the driver app
flutter run -t lib/main_driver.dart
```

Against a local backend:

```bash
cp .env.example .env          # edit MOVZI_API_BASE_URL and set MOVZI_DEV=1
flutter run -t lib/main_driver.dart --dart-define-from-file=.env
```

`MOVZI_DEV=1` makes the sign-in screen show and pre-fill the `devCode` the API
returns when the server runs with `MOVZI_DEV=1`, so no SMS gateway is needed.

Two entry points, one project:

| entry point | role sent to `POST /auth/otp/verify` | theme |
|---|---|---|
| `lib/main_shipper.dart` | `shipper` | standard density |
| `lib/main_driver.dart` | `driver` | larger type, 56/64 px touch targets, higher-contrast secondary text |

Both build the same `MovziApp` (`lib/app.dart`), which owns localisation, locale
resolution and the auth gate. Only the theme and the post-login shell differ.

Android note: `image_picker` and `geolocator` need manifest entries that the Flutter
tool generates on `pub get` for a fresh `flutter create` project. This tree ships
`lib/` and `pubspec.yaml`, not a `android/` folder, so run `flutter create .` once in
`apps/movzi_app` to generate the platform folders, then re-add nothing else: the Dart
side needs no platform-specific code.

---

## Packages, and why

| package | range | why this one |
|---|---|---|
| `flutter_riverpod` | `^2.5.1` | State as providers, no `BuildContext` lookups in the data layer, and every controller is overridable in a widget test. `provider` would work too; Riverpod's `AsyncValue` is what makes the loading/error/empty/populated requirement cheap to satisfy on every screen. |
| `http` | `^1.2.0` | The API is JSON plus four multipart endpoints. `http` covers both with no interceptor stack to keep current. `dio` would add retry and interceptors this client does not need yet. |
| `http_parser` | `^4.0.2` | `MultipartFile.contentType` is a `MediaType` from this package. `http` depends on it but does not re-export it, so it has to be a direct dependency to set `image/png` on the signature part. |
| `intl` | `any` | Number grouping for EGP. `any` because `flutter_localizations` pins the version it needs; forcing a caret range here is how you get a version-solve failure on the next SDK upgrade. |
| `shared_preferences` | `^2.2.3` | The token, the chosen language, and the offline queue. All small string maps; no database is warranted for a queue that holds a few dozen pings and one proof. |
| `image_picker` | `^1.1.2` | Camera and gallery for load photos, KYC papers and delivery evidence. |
| `geolocator` | `^12.0.0` | Tracking pings and the 500 m proof-of-delivery check. |
| `flutter_map` + `latlong2` | `^7.0.2`, `^0.9.1` | Chosen over `google_maps_flutter` deliberately: v1 has no real map credentials, and a map that needs a key shows a blank grey box on a reviewer's machine. OpenStreetMap tiles need none, work on both platforms with no manifest edits, and the attribution is rendered on the map. |
| `url_launcher` | `^6.2.6` | `tel:` for calling the other side and an external maps link for navigation. |

No versions are pinned exactly. Everything is a caret range, which is what a team
that cannot run `pub get` here should hand over: the ranges are wide enough to
resolve against current SDKs and specific enough to name the major line the code was
written against.

---

## The tree

```
lib/
  app.dart                     MovziApp + AuthGate (splash → sign-in → role shell)
  main_shipper.dart            entry point: shipper
  main_driver.dart             entry point: driver
  core/
    config/env.dart            build-time config from --dart-define
    config/vehicle_classes.dart the three classes, market names, payloads, tariffs
    theme/app_colors.dart      deep green #0B3D2E, lime #A1FC32, off-white #F6F7F4
    theme/app_spacing.dart     4-pt scale, touch targets
    theme/app_typography.dart  two type scales: shipper and driver
    theme/app_theme.dart       one theme builder, two variants
    formatting/money_format.dart  EGP, grouped Latin digits
    formatting/cairo_date.dart    UTC → Africa/Cairo, incl. Egyptian summer time
  data/
    api/api_client.dart        transport, bearer token, Idempotency-Key, errors
    api/api_exception.dart     failure categories the UI reacts to
    models/                    request and response models, fromJson + toJson
    repositories/              one per API area
    local/session_store.dart   token, user, language
    local/offline_queue.dart   durable queue of pings and proofs
    local/location_service.dart geolocator, in one place
    state/                     Riverpod providers and controllers
  l10n/
    app_ar.arb                 Arabic strings (default locale)
    app_en.arb                 English strings
    app_localizations.dart     generated class + delegate (checked in)
  ui/
    shared/                    components and the sign-in screen
    shipper/                   customer screens
    driver/                    driver screens
```

### Localisation

Arabic is the default, not the fallback: `supportedLocales` lists `ar` first, and
`localeResolutionCallback` returns Arabic unless the device is explicitly English.
The strings live in `lib/l10n/app_ar.arb` and `app_en.arb`, with matching keys and
matching placeholders, and the delegate is `AppLocalizations`.

`lib/l10n/app_localizations.dart` is generated from the ARB files and checked in so
the tree compiles without a codegen step. The generator is the repo's own
`tool/gen_l10n.py`, run from `lib/l10n`:

    cd apps/movzi_app/lib/l10n && python3 ../../tool/gen_l10n.py

There is deliberately no `l10n.yaml`: Flutter's own `gen-l10n` emits a different
class, without the `isArabic` getter that 41 call sites use, and with `l10n.yaml`
present a plain `flutter pub get` regenerates that file and breaks the build. So
`pub get` no longer touches l10n; if it ever leaves `app_localizations_ar.dart`
or `app_localizations_en.dart` behind, delete them and run the generator above.

RTL is not hand-flipped anywhere. The app sets a locale, Flutter's `Directionality`
follows it, and every layout uses `EdgeInsetsDirectional`, `Row` with
`CrossAxisAlignment.start`, or `AlignmentDirectional`. Two things are pinned to LTR
on purpose: phone numbers, OTP codes, plate numbers and prices, because a Latin digit
string reversed by bidi reads as a different number.

---

## The screens, and the file each lives in

### Customer (shipper)

| screen | file |
|---|---|
| Sign in: phone, then 6-digit code | `lib/ui/shared/login_screen.dart` |
| Home: active move, new move, recent moves | `lib/ui/shipper/home_screen.dart` |
| Request flow, the 5-step frame with progress and the bottom action bar | `lib/ui/shipper/request/request_flow_screen.dart` |
| Step 1 — what are you moving, photos, loading help, stairs | `lib/ui/shipper/request/step_what.dart` |
| Step 2 — from where, to where: area pickers and addresses | `lib/ui/shipper/request/step_where.dart` |
| Step 3 — when: now, or a date and time | `lib/ui/shipper/request/step_when.dart` |
| Step 4 — the recommended vehicle, its reason, the price, alternatives | `lib/ui/shipper/request/step_price.dart` |
| Step 5 — confirm: receiver, payment method, notes, booking | `lib/ui/shipper/request/step_confirm.dart` |
| Live tracking: status, map, timeline, receiver's code, cancel | `lib/ui/shipper/tracking_screen.dart` |
| Delivery confirmation: the driver's proof photos, "it arrived" / "something went wrong" | `lib/ui/shipper/delivery_confirmation_screen.dart` |
| Rating: stars, tags, comment | `lib/ui/shipper/rating_screen.dart` |
| History: all moves, filtered | `lib/ui/shipper/history_screen.dart` |
| Account: identity, language, sign out | `lib/ui/shared/account_screen.dart` |
| Shell: three destinations | `lib/ui/shipper/shipper_shell.dart` |

### Driver

| screen | file |
|---|---|
| Onboarding and KYC: five papers, vehicle class, plate, and the review states | `lib/ui/driver/onboarding/kyc_screen.dart` |
| Job feed: availability switch, offered loads, accept and bid | `lib/ui/driver/job_feed_screen.dart` |
| Active loads list | `lib/ui/driver/active_jobs_tab.dart` |
| Active job: one big next-step button, addresses, customer call, timeline | `lib/ui/driver/active_job_screen.dart` |
| Proof of delivery: code, photos, signature, geofence, offline queue | `lib/ui/driver/pod_screen.dart` |
| Wallet: balance, commission owed, per-load earnings, movements | `lib/ui/driver/wallet_screen.dart` |
| Account (shared with the customer app) | `lib/ui/shared/account_screen.dart` |
| Shell: four destinations, gated on KYC approval | `lib/ui/driver/driver_shell.dart` |

### Shared components

| component | file |
|---|---|
| Job status timeline (seven steps, side states as a banner) | `lib/ui/shared/status_timeline.dart` |
| Price breakdown card, and the price pill | `lib/ui/shared/price_breakdown_card.dart` |
| Vehicle class picker (recommended class, alternatives, disabled classes) | `lib/ui/shared/vehicle_class_picker.dart` |
| Job card for every list | `lib/ui/shared/job_card.dart` |
| Loading / error / empty / populated wrapper | `lib/ui/shared/async_state_view.dart` |
| Large action button | `lib/ui/shared/primary_action_button.dart` |
| Signature pad and PNG export | `lib/ui/shared/signature_pad.dart` |
| Camera capture, photo tiles | `lib/ui/shared/photo_picker.dart` |
| Offline banner with "send now" | `lib/ui/shared/offline_banner.dart` |
| Map with route line and pins | `lib/ui/shared/tracking_map.dart` |

---

## How the rules are implemented

**The state machine.** `JobStatus` in `lib/data/models/job.dart` is the single
source of truth: wire names for all eleven states plus the three side states, an
`isActive` / `isTerminal` / `isCancellableByShipper` predicate set, and
`nextDriverState`, which returns the one transport state the assigned driver may
advance to. The driver's active-job screen renders exactly that button and nothing
else; `POST /jobs/:id/advance` is only ever called with the five `to` values API.md
allows. The server still enforces the rule: a 409 surfaces as "someone else moved
this first".

**Offline tolerance.** Two things survive a dead zone. Location pings: while the
active-job screen is open, the position is sent every 30 seconds; if the request
fails for a network reason it is written to `OfflineQueue` with a stable id that is
reused as the idempotency key, so a replay cannot duplicate a point. The proof of
delivery: if the upload fails at the door, the photo paths and the signature PNG go
into the same queue and the driver can drive away. `SyncService` drains the queue in
order, drops pings older than ten minutes (a stale pin is worse than a gap), and stops
at the first network failure rather than burning through the battery. There is no
connectivity plugin: the app learns it is back online when a request succeeds, and
`SyncController` retries every 20 seconds while something is waiting.

**Idempotency.** Every mutation sends a client-generated `Idempotency-Key`
(`ApiClient.newIdempotencyKey`), and queued operations reuse the key stored with
them. This is what makes retrying a booking safe on a bad network.

**Pricing and the vehicle.** The customer never chooses a class up front. They say
what they are moving, where, and when; `POST /quotes` returns one recommended class
with its reason, the itemised price, and the classes above it at their own totals.
The recommendation is the default, and changing it is a deliberate tap on the class
picker. The three classes carry the market names: **ربع نقل / Light**, **نص نقل /
Medium**, **جامبو / Jumbo** (`lib/core/config/vehicle_classes.dart`).

**Money.** Whole pounds, integers, from the API. Every price goes through
`MoneyFormat` and every price widget through `MoneyText`; nothing calls
`toString()` on an amount. Digits stay Latin in both locales, which is what Egyptian
price boards and bank apps do.

**Dates.** Stored and sent as UTC. Rendered in Africa/Cairo by `CairoDate`, which
computes the Egyptian offset from the published rule (UTC+2, UTC+3 from the last
Friday in April to the last Friday in October) because Dart has no timezone
database. That one function is where a `timezone` package goes if the rule changes.

**Driver legibility.** `AppTheme.driver()` is not the shipper theme with a colour
change: it raises the type scale by 12%, raises the minimum touch target from 48 to
56 px, makes primary actions 64 px (76 on the active job), and swaps the secondary
text colour from `inkMuted` to `greenMid` for contrast in sunlight.

---

## What is not implemented

Deliberately out of scope, and visible as such:

- **Card payment.** The API accepts `paymentMethod: "online"`, but no gateway is
  live in v1. The confirm screen shows the option disabled with "opens in the next
  release" rather than pretending.
- **Return-leg booking.** The quote carries `returnLeg` and the price screen shows it
  when available. There is no endpoint to book the return leg itself, so the card is
  informational and says so.
- **B2B monthly statement and ETA invoice.** No client endpoint in API.md. The
  invoice is a generated document in v1 and has no screen here.
- **Disputes.** The customer can report a problem, which opens a case; there is no
  customer-facing dispute thread because `POST /ops/jobs/:id/resolve` is an ops
  route.
- **Phase-gated services** (cold transport, heavy freight, full home moving) are left
  out entirely: API.md exposes no phase field, and a disabled menu item with no
  backing data would be worse than not showing it.
- **Ops console.** Web, not this project.
- **Push notifications.** No endpoint, no token registration.
- **Wallet top-ups and withdrawals.** The wallet shows balance and movements; moving
  money out is a settlement run, not a client action.
- **Server-side filtering in history.** The history screen fetches the role-scoped
  list and filters by group locally, because a customer's "active" spans seven
  exact statuses and `GET /jobs` filters one.
- **Signature as a drawn stroke path.** The signature is rasterised to a PNG on the
  device and sent as bytes, which is what `POST /jobs/:id/pod` accepts.
- **Tests.** No `test/` directory: nothing could be executed here, and a test file
  that was never run is worse than none.

Also worth knowing:

- **Two quote calls when photos exist.** `POST /quotes/:id/photos` needs a quote id,
  so the flow creates a quote, uploads the photos to it, then re-prices with the
  returned `photoIds` so the number the customer sees accounts for the evidence. If
  every upload fails, the first quote stands and the customer still gets a van.
- **`flutter create .` once** to generate `android/` and `ios/`. Nothing in `lib/`
  needs platform code.
- **Signature bytes in preferences.** The offline proof stores the signature PNG as
  base64 in `SharedPreferences`, and the photos stay as paths in the app cache. A
  multi-megabyte signature would be a problem; a finger signature is a few KB.
