-- MOVZI v1 schema. SQLite. All timestamps are ISO-8601 UTC strings.

CREATE TABLE IF NOT EXISTS migrations (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  applied_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  phone TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  role TEXT NOT NULL CHECK (role IN ('shipper','driver','ops','admin')),
  company_name TEXT,
  is_b2b INTEGER NOT NULL DEFAULT 0,
  email TEXT,
  -- Set when the account is closed. The row stays: the other side of a move
  -- still needs the name and the history after this user has gone.
  closed_at TEXT,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS fleets (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  owner_user_id TEXT NOT NULL REFERENCES users(id),
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS zones (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  name_ar TEXT NOT NULL,
  city TEXT NOT NULL,
  lat REAL NOT NULL,
  lng REAL NOT NULL
);

-- Road distances between named zones, in km. Both directions are seeded.
CREATE TABLE IF NOT EXISTS zone_distances (
  from_zone TEXT NOT NULL REFERENCES zones(id),
  to_zone TEXT NOT NULL REFERENCES zones(id),
  km REAL NOT NULL,
  PRIMARY KEY (from_zone, to_zone)
);

CREATE TABLE IF NOT EXISTS drivers (
  user_id TEXT PRIMARY KEY REFERENCES users(id),
  vehicle_code TEXT,
  plate TEXT,
  kyc_status TEXT NOT NULL CHECK (kyc_status IN ('pending_kyc','submitted','approved','rejected')),
  kyc_reason TEXT,
  available INTEGER NOT NULL DEFAULT 0,
  zone_id TEXT REFERENCES zones(id),
  fleet_id TEXT REFERENCES fleets(id),
  rating_sum INTEGER NOT NULL DEFAULT 0,
  rating_count INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS kyc_submissions (
  id TEXT PRIMARY KEY,
  driver_id TEXT NOT NULL REFERENCES users(id),
  vehicle_code TEXT NOT NULL,
  plate TEXT NOT NULL,
  id_front TEXT,
  id_back TEXT,
  licence TEXT,
  vehicle_registration TEXT,
  vehicle_photo TEXT,
  status TEXT NOT NULL CHECK (status IN ('submitted','approved','rejected')),
  reason TEXT,
  -- Per-paper state, as JSON. The submission status is the roll-up; this is what
  -- the driver is told about each paper.
  documents TEXT,
  -- The papers the reviewer declared as opened, as JSON. An approval that leaves one
  -- out is refused, so a paper nobody could load is never approved unseen.
  reviewed_papers TEXT,
  submitted_at TEXT NOT NULL,
  reviewed_at TEXT,
  reviewed_by TEXT
);

CREATE TABLE IF NOT EXISTS otp_requests (
  id TEXT PRIMARY KEY,
  phone TEXT NOT NULL,
  code TEXT NOT NULL,
  role TEXT,
  name TEXT,
  expires_at TEXT NOT NULL,
  consumed_at TEXT,
  -- Wrong codes tried against this request. It locks at MOVZI_OTP_MAX_ATTEMPTS.
  attempts INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS tokens (
  token_hash TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id),
  created_at TEXT NOT NULL,
  last_used_at TEXT
);

CREATE TABLE IF NOT EXISTS demo_tokens (
  token_hash TEXT PRIMARY KEY,
  expires_at TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS photos (
  id TEXT PRIMARY KEY,
  owner_id TEXT,
  path TEXT NOT NULL,
  mime TEXT NOT NULL,
  width INTEGER,
  height INTEGER,
  byte_size INTEGER NOT NULL,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS quotes (
  id TEXT PRIMARY KEY,
  shipper_id TEXT NOT NULL REFERENCES users(id),
  pickup_zone_id TEXT NOT NULL REFERENCES zones(id),
  dropoff_zone_id TEXT NOT NULL REFERENCES zones(id),
  pickup_address TEXT NOT NULL,
  dropoff_address TEXT NOT NULL,
  scheduled_at TEXT NOT NULL,
  items TEXT NOT NULL,
  needs_loading_help INTEGER NOT NULL DEFAULT 0,
  stairs_floors INTEGER NOT NULL DEFAULT 0,
  photo_ids TEXT NOT NULL DEFAULT '[]',
  distance_km REAL NOT NULL,
  vehicle_code TEXT NOT NULL,
  vehicle_reason TEXT NOT NULL,
  volume_m3 REAL NOT NULL DEFAULT 0,
  weight_kg REAL NOT NULL DEFAULT 0,
  estimator_overflow INTEGER NOT NULL DEFAULT 0,
  line_items TEXT NOT NULL,
  subtotal INTEGER NOT NULL,
  total INTEGER NOT NULL,
  commission INTEGER NOT NULL,
  driver_payout INTEGER NOT NULL,
  alternatives TEXT NOT NULL DEFAULT '[]',
  return_leg TEXT NOT NULL DEFAULT '{}',
  status TEXT NOT NULL DEFAULT 'quoted',
  expires_at TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS jobs (
  id TEXT PRIMARY KEY,
  quote_id TEXT REFERENCES quotes(id),
  shipper_id TEXT NOT NULL REFERENCES users(id),
  driver_id TEXT REFERENCES users(id),
  status TEXT NOT NULL,
  payment_method TEXT NOT NULL CHECK (payment_method IN ('cod','online')),
  receiver_name TEXT NOT NULL,
  receiver_phone TEXT NOT NULL,
  notes TEXT,
  pickup_zone_id TEXT NOT NULL REFERENCES zones(id),
  dropoff_zone_id TEXT NOT NULL REFERENCES zones(id),
  pickup_address TEXT NOT NULL,
  dropoff_address TEXT NOT NULL,
  scheduled_at TEXT NOT NULL,
  distance_km REAL NOT NULL,
  vehicle_code TEXT NOT NULL,
  items TEXT NOT NULL,
  line_items TEXT NOT NULL,
  price_subtotal INTEGER NOT NULL,
  price_total INTEGER NOT NULL,
  commission INTEGER NOT NULL,
  driver_payout INTEGER NOT NULL,
  return_leg TEXT NOT NULL DEFAULT '{}',
  parent_job_id TEXT REFERENCES jobs(id),
  is_return_leg INTEGER NOT NULL DEFAULT 0,
  pod_otp TEXT NOT NULL,
  pod_otp_verified_at TEXT,
  tracking_token TEXT,
  biddable INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  assigned_at TEXT,
  -- When the driver recorded arriving at the pickup: the fact a cancellation fee
  -- before loading keys on (audit page 8, Hassan's three-tier policy).
  at_pickup_at TEXT,
  picked_up_at TEXT,
  delivered_at TEXT,
  completed_at TEXT,
  cancelled_at TEXT,
  cancel_reason TEXT,
  on_time INTEGER,
  dispute_flagged INTEGER NOT NULL DEFAULT 0,
  dispute_reason TEXT,
  dispute_photos TEXT,
  dispute_raised_by TEXT,
  dispute_raised_at TEXT,
  dispute_outcome TEXT,
  dispute_note TEXT,
  resolved_at TEXT,
  resolved_by TEXT
);

CREATE INDEX IF NOT EXISTS jobs_status_idx ON jobs(status);
-- One quote makes one job. A return leg carries its parent's quote id on purpose, so it is
-- excluded; everything else can be booked once and only once.
CREATE UNIQUE INDEX IF NOT EXISTS jobs_quote_once ON jobs(quote_id)
  WHERE is_return_leg = 0 AND quote_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS jobs_shipper_idx ON jobs(shipper_id, created_at DESC);
CREATE INDEX IF NOT EXISTS jobs_driver_idx ON jobs(driver_id, created_at DESC);

CREATE TABLE IF NOT EXISTS job_events (
  id TEXT PRIMARY KEY,
  job_id TEXT NOT NULL REFERENCES jobs(id),
  type TEXT NOT NULL,
  actor_id TEXT,
  actor_role TEXT,
  from_state TEXT,
  to_state TEXT,
  payload TEXT NOT NULL DEFAULT '{}',
  at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS job_events_job_idx ON job_events(job_id, at);

CREATE TABLE IF NOT EXISTS job_track (
  id TEXT PRIMARY KEY,
  job_id TEXT NOT NULL REFERENCES jobs(id),
  lat REAL NOT NULL,
  lng REAL NOT NULL,
  at TEXT NOT NULL,
  seq INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS job_track_job_idx ON job_track(job_id, seq);

CREATE TABLE IF NOT EXISTS proofs (
  id TEXT PRIMARY KEY,
  job_id TEXT NOT NULL UNIQUE REFERENCES jobs(id),
  photos TEXT NOT NULL,
  condition_photos TEXT NOT NULL DEFAULT '[]',
  captured_at TEXT,
  signature_path TEXT NOT NULL,
  lat REAL NOT NULL,
  lng REAL NOT NULL,
  distance_m REAL NOT NULL,
  otp_verified INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  accepted_at TEXT
);

CREATE TABLE IF NOT EXISTS ratings (
  id TEXT PRIMARY KEY,
  job_id TEXT NOT NULL UNIQUE REFERENCES jobs(id),
  shipper_id TEXT NOT NULL,
  driver_id TEXT NOT NULL,
  stars INTEGER NOT NULL CHECK (stars BETWEEN 1 AND 5),
  tags TEXT NOT NULL DEFAULT '[]',
  comment TEXT,
  created_at TEXT NOT NULL
);

-- Post-trip charges the shipper has to approve. Nothing is re-priced silently.
CREATE TABLE IF NOT EXISTS job_adjustments (
  id TEXT PRIMARY KEY,
  job_id TEXT NOT NULL REFERENCES jobs(id),
  kind TEXT NOT NULL CHECK (kind IN ('stairs','loading','waiting','other')),
  amount INTEGER NOT NULL,
  note TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('pending','approved','declined')),
  created_by TEXT NOT NULL,
  created_at TEXT NOT NULL,
  decided_by TEXT,
  decided_at TEXT
);
CREATE INDEX IF NOT EXISTS job_adjustments_job_idx ON job_adjustments(job_id, created_at);

CREATE TABLE IF NOT EXISTS ledger_entries (
  id TEXT PRIMARY KEY,
  job_id TEXT REFERENCES jobs(id),
  driver_id TEXT NOT NULL REFERENCES users(id),
  kind TEXT NOT NULL CHECK (kind IN (
    'commission','cash_commission_owed','payout','payout_settled',
    'deduction','remittance','reversal','adjustment','cancellation_fee',
    -- Money leaving the wallet because a payout request was paid: one row per payout,
    -- written by ops when the transfer is done.
    'payout_withdrawal'
  )),
  amount INTEGER NOT NULL,
  channel TEXT NOT NULL CHECK (channel IN ('wallet','cash')),
  status TEXT NOT NULL CHECK (status IN ('pending','settled')),
  note TEXT,
  created_at TEXT NOT NULL,
  settled_at TEXT
);
CREATE INDEX IF NOT EXISTS ledger_driver_idx ON ledger_entries(driver_id, created_at DESC);

-- A driver asking for their wallet balance. The ledger records the payout that
-- finally moves the money; this table records the ask, which is what a driver
-- reads as «مطلوب» or «قيد التنفيذ» until ops pays it.
CREATE TABLE IF NOT EXISTS payout_requests (
  id TEXT PRIMARY KEY,
  driver_id TEXT NOT NULL REFERENCES users(id),
  amount INTEGER NOT NULL,
  channel TEXT NOT NULL CHECK (channel IN ('instapay','wallet','bank')),
  destination TEXT NOT NULL,
  -- requested -> processing -> paid, or failed (which releases the reservation).
  status TEXT NOT NULL CHECK (status IN ('requested','processing','paid','failed')),
  -- The bank/InstaPay reference ops typed in when the transfer was made.
  reference TEXT,
  failure_reason TEXT,
  requested_at TEXT NOT NULL,
  decided_at TEXT,
  decided_by TEXT,
  paid_at TEXT,
  ledger_entry_id TEXT
);
CREATE INDEX IF NOT EXISTS payout_driver_idx ON payout_requests(driver_id, requested_at DESC);

CREATE TABLE IF NOT EXISTS bids (
  id TEXT PRIMARY KEY,
  job_id TEXT NOT NULL REFERENCES jobs(id),
  driver_id TEXT NOT NULL REFERENCES users(id),
  amount INTEGER NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('pending','accepted','rejected')),
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS idempotency (
  key TEXT NOT NULL,
  user_id TEXT NOT NULL,
  method TEXT NOT NULL,
  path TEXT NOT NULL,
  status_code INTEGER NOT NULL,
  request_hash TEXT NOT NULL DEFAULT '',
  response TEXT NOT NULL,
  created_at TEXT NOT NULL,
  PRIMARY KEY (key, user_id)
);


-- A driver's claim that they paid commission back. It is a request, not money: the
-- ledger is only touched when ops confirms the payment arrived. Rejected claims keep
-- their row, so the history of what a driver claimed stays readable.
CREATE TABLE IF NOT EXISTS remittance_claims (
  id TEXT PRIMARY KEY,
  driver_id TEXT NOT NULL REFERENCES users(id),
  amount INTEGER NOT NULL,
  method TEXT NOT NULL CHECK (method IN ('cash','wallet','bank')),
  reference TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('pending','confirmed','rejected')),
  note TEXT,
  decision_note TEXT,
  created_at TEXT NOT NULL,
  decided_at TEXT,
  decided_by TEXT,
  ledger_entry_id TEXT
);

CREATE INDEX IF NOT EXISTS remittance_claims_driver_idx ON remittance_claims (driver_id, created_at);
CREATE INDEX IF NOT EXISTS remittance_claims_status_idx ON remittance_claims (status, created_at);


-- The goods as they were at pickup: the baseline a damage claim is judged against.
-- Captured before loading, one row per job, and the proof of delivery only checks that
-- it exists rather than asking for it again at the door.
CREATE TABLE IF NOT EXISTS job_conditions (
  job_id TEXT PRIMARY KEY REFERENCES jobs(id),
  driver_id TEXT NOT NULL REFERENCES users(id),
  photos TEXT NOT NULL,
  lat REAL NOT NULL,
  lng REAL NOT NULL,
  distance_m REAL NOT NULL,
  captured_at TEXT NOT NULL,
  created_at TEXT NOT NULL
);

-- What a cancellation cost and who owes it (audit page 8). One row per cancelled
-- job. A charge and a return exist only when a pickup was recorded: the driver has
-- driven and is holding the goods. A cancellation before pickup writes a row of
-- zeros, so the edges never have to infer anything from an amount.
CREATE TABLE IF NOT EXISTS job_cancellations (
  job_id TEXT PRIMARY KEY REFERENCES jobs(id),
  -- jobs.picked_up_at at the moment of the cancellation: the fact that decides it.
  pickup_recorded_at TEXT,
  charge INTEGER NOT NULL,
  compensation INTEGER NOT NULL,
  platform_fee INTEGER NOT NULL,
  channel TEXT NOT NULL CHECK (channel IN ('wallet','cash')),
  -- free | trip_fee | after_loading: which of Hassan's three tiers this cancellation is.
  tier TEXT NOT NULL DEFAULT 'free' CHECK (tier IN ('free','trip_fee','after_loading')),
  compensation_status TEXT NOT NULL CHECK (compensation_status IN ('not_due','owed','collected')),
  collected_at TEXT,
  collected_by TEXT,
  collect_method TEXT,
  return_required INTEGER NOT NULL DEFAULT 0,
  returned_at TEXT,
  returned_by TEXT,
  return_receiver TEXT,
  return_proof TEXT,
  return_note TEXT,
  created_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS job_cancellations_return_idx
  ON job_cancellations (return_required, returned_at);
