# MOVZI

**You Book. We Move.**

## Live demo

**https://movzi.onrender.com** — the seeded demo, nothing to install. Pick a role on the
landing screen (shipper or driver) and it signs you in with one tap. The seeded ops
account is deliberately not in that switcher: the demo sign-in refuses it, so the ops
dashboard is reachable only with a real ops token.

It runs with `MOVZI_DEMO=1`, which lets the landing screen mint a short session for one of
the seeded phones (never the ops account) instead of sending an SMS. That also means anyone
with the link can sign in to the demo accounts and create jobs in the demo database; the
data is the seed and there are no real SMS, maps or payments behind it. It does not run
with `MOVZI_DEV=1`, which would return OTP codes in the response for any phone. The host's
free tier stops the instance when it is idle, so the first load after a quiet spell can take
up to a minute.

MOVZI is a light-freight marketplace for Egypt. A person or a business needs something moved —
a fridge, an appliance, cartons of stock, a small commercial load — and an independent driver
with a ربع نقل, a نص نقل or a جامبو takes the job. MOVZI arranges the job, prices it, tracks
it and settles it. It does not own vehicles.

This repository is the v1 build: the product design, the architecture, a working backend, a
clickable web demo of all three surfaces, and the Flutter client source.

---

## What is in here

```
docs/          product spec, architecture, the features that differentiate it, the API contract
backend/       the API and the web demo, Node + TypeScript + SQLite, one command to run
apps/          the Flutter client: shipper and driver from one codebase
```

Start with `docs/ARCHITECTURE.md` if you want to understand the system, and
`docs/FEATURES.md` if you want to understand why anyone would use it.

## Run the demo

```bash
cd backend
npm install
cp .env.example .env      # MOVZI_DEMO=1 is what turns on the one-tap demo sign-in
npm run seed
npm run dev
```

Skipping the `cp` is the one way to get a broken first screen: without it the server runs in
production mode, the demo account switcher is disabled, and the role cards on the landing page
come up empty.

Then open http://localhost:4000 and pick a role from the landing screen: shipper, driver, or
ops. The seed is a populated product — a month of jobs, drivers in different verification
states, a wallet with history — not an empty shell.

### Deploying: the proof-photo key is required

Proof-of-delivery photos are served from signed URLs (`/public/proof/<file>?exp=&sig=`),
because an image tag cannot carry a bearer token and a customer has to be able to look at
what arrived. Those URLs are signed with **`MOVZI_FILE_SECRET`**.

- **Set it.** The blueprint in `render.yaml` has Render generate one
  (`generateValue: true`); any other host sets it to a long random string.
- **Without it, the server refuses to start on a host** - by design, and loudly, at boot with
  the reason in the log. A host is a run with `NODE_ENV=production` or `RENDER` set; Render
  sets `RENDER` on every service, so the live service fails closed. A key that lives in the
  repo is not a key: anyone who can read the source could forge a link to a stranger's
  delivery photos. A laptop (neither variable set) keeps a fixed dev key, so
  `cp .env.example .env` still runs.
- **`MOVZI_DEV=1` does not unlock it on a host.** Hosted-ness decides, not dev mode, so the
  dev key cannot be switched on in production - and it should not be: that key is the
  forgeable one.
- **Rotating it** invalidates every outstanding proof link; the app fetches a fresh signed
  URL with the job, so nothing breaks beyond images already on screen.

The Flutter web build is served from its own origin, so a browser needs CORS to call the API:
put that origin in `MOVZI_CORS_ORIGINS` (comma-separated). Nothing is allowed by default. With
`MOVZI_DEV=1` any `http://localhost:<port>` and `http://127.0.0.1:<port>` is allowed too, which
is what `flutter run -d chrome` needs because it picks a random port.

## The three surfaces

**Shipper.** Say what you are moving, from where to where and when. Attach a photo. MOVZI picks
the vehicle that actually fits and prices the job immediately, with the reasoning shown. Book,
track, confirm delivery, rate.

**Driver.** A job feed with the real payout, the distance, the zones and the timing. Accept or
skip. Advance the job through pickup and transit. Capture proof of delivery: the receiver's
code, geotagged photos, a signature. See the wallet, what is owed in cash commission, and the
payout history.

**Ops.** The dashboard numbers, the KYC queue with the documents, every live job with manual
dispatch, and the ledger.

## The four things that make it different

1. **Photo to quote** — the price in seconds, in the customer's own vocabulary, without a
   phone call.
2. **The return leg** — a driver going back empty gets a load; the customer pays less than a
   one-way job.
3. **Proof that settles an argument** — code, geofence, photos, signature, one record.
4. **The driver's money** — paid on completion, with the cash commission tracked against the
   same ledger.

`docs/FEATURES.md` explains each one, what it costs, and how you would know it works.

## Status

v1. The backend and the web demo run. The Flutter source is complete and has not been compiled
in this environment — see `apps/README.md` for what to expect when you build it.

Not in v1, on purpose: heavy freight, cold chain, a wallet holding customer funds, live ETA
e-invoicing, route optimisation. `docs/ARCHITECTURE.md` says why for each.
