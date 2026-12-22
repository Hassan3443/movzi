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

-- Which pickup areas a driver takes work in (decision 1A). One row per area. A driver
-- whose `areas_all` flag is 1 ignores the list and sees every supported area, which is
-- what every driver had before the preference existed.
CREATE TABLE IF NOT EXISTS driver_areas (
  driver_id TEXT NOT NULL REFERENCES users(id),
  zone_id TEXT NOT NULL REFERENCES zones(id),
  created_at TEXT NOT NULL,
  PRIMARY KEY (driver_id, zone_id)
);

-- The driver's own confirmation that the cash was collected at the door (decision 2).
-- Its own row because delivering the goods says nothing about the money: one record can
-- exist without the other, and a cash job cannot be financially completed until this one
-- exists in a state ops can read.
CREATE TABLE IF NOT EXISTS cash_collections (
  job_id TEXT PRIMARY KEY REFERENCES jobs(id),
  driver_id TEXT NOT NULL REFERENCES users(id),
  amount INTEGER NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('collected','partial','refused','wrong_amount')),
  collected_amount INTEGER,
  note TEXT,
  idempotency_key TEXT,
  confirmed_at TEXT NOT NULL,
  created_at TEXT NOT NULL
);
CREATE UNIQUE INDEX IF NOT EXISTS cash_collections_key
  ON cash_collections (driver_id, idempotency_key) WHERE idempotency_key IS NOT NULL;

-- A customer's appeal against a resolved complaint (decision 3). The complaint and its
-- decision stay on the job untouched; this table records only the second look.
CREATE TABLE IF NOT EXISTS dispute_appeals (
  id TEXT PRIMARY KEY,
  job_id TEXT NOT NULL REFERENCES jobs(id),
  raised_by TEXT NOT NULL REFERENCES users(id),
  reason TEXT NOT NULL,
  evidence TEXT,
  status TEXT NOT NULL CHECK (status IN ('open','upheld','overturned')),
  created_at TEXT NOT NULL,
  decided_at TEXT,
  decided_by TEXT,
  decision_note TEXT,
  original_decision_by TEXT,
  original_decision_at TEXT
);
CREATE INDEX IF NOT EXISTS dispute_appeals_status_idx ON dispute_appeals (status, created_at);
CREATE INDEX IF NOT EXISTS dispute_appeals_job_idx ON dispute_appeals (job_id);

-- Business rules that move (decision 3): the appeal window and how many appeals one
-- complaint gets. Kept in the database so the value is not scattered through the code.
CREATE TABLE IF NOT EXISTS app_settings (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

-- The queues are read one page at a time, oldest pending first (decision 4). These are
-- the indexes those reads need.
CREATE INDEX IF NOT EXISTS kyc_queue_idx ON kyc_submissions (status, submitted_at, id);
CREATE INDEX IF NOT EXISTS jobs_dispute_queue_idx ON jobs (dispute_flagged, resolved_at, dispute_raised_at);
CREATE INDEX IF NOT EXISTS payout_queue_idx ON payout_requests (status, requested_at);

-- Human-readable references (decision 6). A job id is a random string and a driver id
-- is a phone number's account; neither is something a person reads down a phone line.
-- Every operational entity gets a short reference of its own, generated by the server,
-- and the database id stays what the code joins on.
CREATE TABLE IF NOT EXISTS reference_counters (
  entity_type TEXT PRIMARY KEY,
  -- The next number to hand out. Read and bumped inside one transaction, so two
  -- requests arriving together cannot take the same one.
  next INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS entity_references (
  entity_type TEXT NOT NULL,
  entity_id TEXT NOT NULL,
  reference TEXT NOT NULL UNIQUE,
  created_at TEXT NOT NULL,
  PRIMARY KEY (entity_type, entity_id)
);
CREATE INDEX IF NOT EXISTS entity_references_lookup_idx ON entity_references (entity_type, entity_id);

-- Who owns a case (decision 7). A complaint, a verification application, a return and an
-- appeal can each be held by one reviewer at a time, so two people do not work the same
-- case and one of them loses their decision. The row is the current holder; every change
-- is also written to case_assignment_events, because "who decided this" has to survive a
-- reassignment.
CREATE TABLE IF NOT EXISTS case_assignments (
  case_type TEXT NOT NULL CHECK (case_type IN ('complaint','kyc','return','appeal')),
  case_id TEXT NOT NULL,
  reviewer_id TEXT NOT NULL REFERENCES users(id),
  assigned_by TEXT NOT NULL REFERENCES users(id),
  assigned_at TEXT NOT NULL,
  released_at TEXT,
  release_reason TEXT,
  PRIMARY KEY (case_type, case_id)
);
CREATE INDEX IF NOT EXISTS case_assignments_reviewer_idx ON case_assignments (reviewer_id, case_type);

CREATE TABLE IF NOT EXISTS case_assignment_events (
  id TEXT PRIMARY KEY,
  case_type TEXT NOT NULL,
  case_id TEXT NOT NULL,
  action TEXT NOT NULL CHECK (action IN ('assigned','reassigned','released')),
  reviewer_id TEXT,
  actor_id TEXT NOT NULL,
  note TEXT,
  at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS case_assignment_events_case_idx ON case_assignment_events (case_type, case_id, at);

-- Ops asking the customer for more information (decision 9). Its own table rather than a
-- column on the job: a case can be asked twice, and the history of what was asked and
-- what came back is the record a reviewer reads before deciding.
CREATE TABLE IF NOT EXISTS complaint_info_requests (
  id TEXT PRIMARY KEY,
  job_id TEXT NOT NULL REFERENCES jobs(id),
  requested_by TEXT NOT NULL REFERENCES users(id),
  body TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('open','answered','cancelled')),
  created_at TEXT NOT NULL,
  answered_at TEXT,
  cancelled_at TEXT,
  cancelled_by TEXT
);
CREATE INDEX IF NOT EXISTS complaint_info_requests_job_idx ON complaint_info_requests (job_id, status, created_at);

CREATE TABLE IF NOT EXISTS complaint_info_replies (
  id TEXT PRIMARY KEY,
  request_id TEXT NOT NULL REFERENCES complaint_info_requests(id),
  job_id TEXT NOT NULL REFERENCES jobs(id),
  author_id TEXT NOT NULL REFERENCES users(id),
  body TEXT NOT NULL,
  photos TEXT NOT NULL DEFAULT '[]',
  created_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS complaint_info_replies_request_idx ON complaint_info_replies (request_id, created_at);

-- What staff write about a case. Customer-visible notes are the ones that travel to the
-- complaint screen; everything else stays on the desk.
CREATE TABLE IF NOT EXISTS complaint_notes (
  id TEXT PRIMARY KEY,
  job_id TEXT NOT NULL REFERENCES jobs(id),
  author_id TEXT NOT NULL REFERENCES users(id),
  body TEXT NOT NULL,
  visible_to_customer INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS complaint_notes_job_idx ON complaint_notes (job_id, created_at);

-- In-app notices. There is no push channel in this build, so a notice is a row the app
-- reads: the one place a customer is told that ops is waiting on him.
CREATE TABLE IF NOT EXISTS app_notifications (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id),
  kind TEXT NOT NULL,
  body TEXT NOT NULL,
  case_type TEXT,
  case_id TEXT,
  reference TEXT,
  created_at TEXT NOT NULL,
  read_at TEXT
);
CREATE INDEX IF NOT EXISTS app_notifications_user_idx ON app_notifications (user_id, read_at, created_at);

-- ============================================================================
-- MOVZI Business (Dec 21 2026). Identity stays in `users`: a business is an
-- organization a user belongs to, never a second account with a second phone.
-- Every business table hangs off organizations(id), and every business route
-- resolves the caller's membership before it reads a row.
-- ============================================================================

-- The company itself. `verification_status` is the model the spec asks for
-- (section 6): basic is what registration grants, and nothing about credit,
-- contract pricing or deferred payment is implied by any value here.
CREATE TABLE IF NOT EXISTS organizations (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  category TEXT NOT NULL,
  governorate TEXT,
  area TEXT,
  logo_photo_id TEXT,
  verification_status TEXT NOT NULL DEFAULT 'basic'
    CHECK (verification_status IN ('basic','pending','verified','rejected')),
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active','suspended')),
  status_reason TEXT,
  status_changed_at TEXT,
  status_changed_by TEXT,
  monthly_volume TEXT,
  cargo_categories TEXT,
  branches_declared INTEGER,
  created_by TEXT NOT NULL REFERENCES users(id),
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS organizations_status_idx ON organizations (status, created_at DESC);

-- One row per (person, company). A person may be an owner of one company and a
-- manager of another; the role lives here, not on the user.
CREATE TABLE IF NOT EXISTS organization_memberships (
  id TEXT PRIMARY KEY,
  organization_id TEXT NOT NULL REFERENCES organizations(id),
  user_id TEXT NOT NULL REFERENCES users(id),
  role TEXT NOT NULL CHECK (role IN ('owner','manager','dispatcher','accountant')),
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active','suspended','removed')),
  invited_by TEXT REFERENCES users(id),
  joined_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  UNIQUE (organization_id, user_id)
);
CREATE INDEX IF NOT EXISTS org_memberships_user_idx ON organization_memberships (user_id, status);
CREATE INDEX IF NOT EXISTS org_memberships_org_idx ON organization_memberships (organization_id, status);

-- An invitation is addressed to a verified phone and only the person who signs in
-- with that number can accept it (section 14). It expires.
CREATE TABLE IF NOT EXISTS organization_invitations (
  id TEXT PRIMARY KEY,
  organization_id TEXT NOT NULL REFERENCES organizations(id),
  phone TEXT NOT NULL,
  role TEXT NOT NULL CHECK (role IN ('owner','manager','dispatcher','accountant')),
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending','accepted','rejected','revoked','expired')),
  invited_by TEXT NOT NULL REFERENCES users(id),
  accepted_by TEXT REFERENCES users(id),
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  responded_at TEXT
);
CREATE INDEX IF NOT EXISTS org_invitations_phone_idx ON organization_invitations (phone, status);
CREATE INDEX IF NOT EXISTS org_invitations_org_idx ON organization_invitations (organization_id, status);

-- Branches, showrooms, warehouses. Archived, never deleted: a shipment points at
-- the branch it started from and its address snapshot has to keep working.
CREATE TABLE IF NOT EXISTS organization_locations (
  id TEXT PRIMARY KEY,
  organization_id TEXT NOT NULL REFERENCES organizations(id),
  name TEXT NOT NULL,
  kind TEXT NOT NULL CHECK (kind IN ('showroom','branch','warehouse','factory','office','other')),
  governorate TEXT,
  area TEXT,
  address TEXT NOT NULL,
  lat REAL,
  lng REAL,
  contact_name TEXT,
  contact_phone TEXT,
  loading_instructions TEXT,
  floor TEXT,
  access_notes TEXT,
  is_preferred INTEGER NOT NULL DEFAULT 0,
  archived_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS org_locations_idx ON organization_locations (organization_id, archived_at);

-- A company's own address book. A row here is a recipient contact, not a MOVZI
-- account (section 12): nothing links it to a user id, and nothing about the
-- recipient's own personal shipments is reachable from it.
CREATE TABLE IF NOT EXISTS business_customers (
  id TEXT PRIMARY KEY,
  organization_id TEXT NOT NULL REFERENCES organizations(id),
  name TEXT NOT NULL,
  phone TEXT NOT NULL,
  notes TEXT,
  archived_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  UNIQUE (organization_id, phone)
);
CREATE INDEX IF NOT EXISTS business_customers_org_idx ON business_customers (organization_id, archived_at);

CREATE TABLE IF NOT EXISTS business_customer_addresses (
  id TEXT PRIMARY KEY,
  customer_id TEXT NOT NULL REFERENCES business_customers(id),
  label TEXT,
  governorate TEXT,
  area TEXT NOT NULL,
  address TEXT NOT NULL,
  floor TEXT,
  has_elevator INTEGER,
  instructions TEXT,
  lat REAL,
  lng REAL,
  is_default INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS business_customer_addresses_idx ON business_customer_addresses (customer_id);

-- Reusable bookings (section 13). Items are copied into a quote at booking time
-- and priced fresh; a template never stores a price.
CREATE TABLE IF NOT EXISTS shipment_templates (
  id TEXT PRIMARY KEY,
  organization_id TEXT NOT NULL REFERENCES organizations(id),
  name TEXT NOT NULL,
  items TEXT NOT NULL,
  loading_help INTEGER NOT NULL DEFAULT 0,
  vehicle_code TEXT,
  handling_notes TEXT,
  preferred_location_id TEXT REFERENCES organization_locations(id),
  created_by TEXT REFERENCES users(id),
  archived_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS shipment_templates_org_idx ON shipment_templates (organization_id, archived_at);

CREATE TABLE IF NOT EXISTS shipment_template_items (
  id TEXT PRIMARY KEY,
  template_id TEXT NOT NULL REFERENCES shipment_templates(id),
  position INTEGER NOT NULL,
  category TEXT NOT NULL,
  label TEXT,
  quantity INTEGER NOT NULL,
  length_cm REAL,
  width_cm REAL,
  height_cm REAL,
  weight_kg REAL
);
CREATE INDEX IF NOT EXISTS shipment_template_items_idx ON shipment_template_items (template_id, position);

-- Who did what inside a company. Membership changes, branch edits, cancellations
-- and suspensions land here (section 14 and 19).
CREATE TABLE IF NOT EXISTS organization_audit_events (
  id TEXT PRIMARY KEY,
  organization_id TEXT REFERENCES organizations(id),
  actor_user_id TEXT,
  actor_role TEXT,
  action TEXT NOT NULL,
  target_type TEXT,
  target_id TEXT,
  detail TEXT,
  created_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS org_audit_idx ON organization_audit_events (organization_id, created_at DESC);
