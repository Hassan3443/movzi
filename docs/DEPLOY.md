# Deploying MOVZI: demo data versus real data

The audit (page 13, P0) found one thing in the deploy config that could destroy data:

`render.yaml` starts the service with `npm run seed:prod && npm start`, and the seed
**drops every table**. On the demo that is a feature: the free tier wipes the disk
anyway, so a cold start has to rebuild the demo. On a deployment that holds real
moves it is a data-loss bug waiting for its first restart.

## What is now in place

- `seed:prod` refuses to run unless `MOVZI_DEMO=1` is set.
- It also refuses to run against a database that holds any account the seed does not
  create, so pointing it at a real database is an error, not a wipe.
- Seeding a brand-new, empty database is unchanged.

That closes the destructive path. It does not answer the real question below.

## The decision left open (Hassan's)

How the demo and real data are separated. Three workable shapes:

1. **Two services, two databases (recommended).** Keep `render.yaml` as the demo
   service exactly as it is now (it is safe under the new guards). Add a second
   service for real data with `startCommand: npm start` and a paid disk mounted at
   `MOVZI_DB` (Render's free tier has no persistent disk, so real data needs the
   starter plan either way). Demo and production share no storage at all.
2. **One service, demo disabled.** `MOVZI_DEMO` unset, `startCommand: npm start`,
   `MOVZI_DB` on a persistent disk. The demo switcher disappears; the seeded accounts
   that already exist stay but nothing resets. Cheaper, but the shareable demo goes
   away.
3. **One service, two databases.** Demo database at `MOVZI_DB`, production database
   at a second path, and the demo console pointed at the demo one. Not recommended:
   two writable databases in one process is two things to get wrong, and the uploads
   directory is shared anyway.

Whichever is chosen, the remaining items from the audit's page 13 stay open and are
not code:

- a real test environment where a move can be booked, a proof uploaded, and the
  service restarted to prove the row, the photo and the ledger entry survived;
- OTP delivery: `routes/auth.ts` generates and stores the code and returns it only in
  dev mode; there is no SMS call in this repo. "We sent you a code" must not be shown
  until a send has actually succeeded;
- which front end a public link serves: the backend serves the HTML demo from
  `backend/public`; a Flutter build has to be deployed separately and its API base URL
  set per environment.
