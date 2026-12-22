import fs from 'node:fs';
import path from 'node:path';
import type { DB } from '../db/index.js';
import { config } from '../config.js';
import { newId, newTrackingToken, newPodOtp } from '../lib/ids.js';
import { findZone } from '../domain/zones.js';
import { distanceBetween } from '../domain/distance.js';
import { estimate } from '../domain/estimator.js';
import { priceJob } from '../domain/pricing.js';
import { writeJobLedger } from '../domain/ledger.js';
import { scenePhoto, signaturePng } from './images.js';

/**
 * The MOVZI Business demo workspace (section 24).
 *
 * One fictional furniture company with four people, three branches, five
 * customers, four templates and eleven shipments across every state the product
 * has. It is written into the demo database by the same seed that resets it, so
 * it can never touch a production row, and every dashboard number on the
 * business home is computed from these shipments at request time - there is no
 * second set of numbers to drift out of agreement.
 */

const MIN = 60_000;
const HOUR = 60 * MIN;
const DAY = 24 * HOUR;
const iso = (ms: number) => new Date(ms).toISOString();

const OWNER = 'usr_biz_owner';
const MANAGER = 'usr_biz_manager';
const DISPATCHER = 'usr_biz_dispatcher';
const ACCOUNTANT = 'usr_biz_accountant';
export const DEMO_ORG_ID = 'org_saadawy';

const BRANCH_SHOWROOM = 'oloc_saadawy_obour';
const BRANCH_WAREHOUSE = 'oloc_saadawy_nasr';
const BRANCH_MAADI = 'oloc_saadawy_maadi';

function writeUpload(name: string, buf: Buffer): string {
  fs.mkdirSync(config.uploadsDir, { recursive: true });
  fs.writeFileSync(path.join(config.uploadsDir, name), buf);
  return `/uploads/${name}`;
}

interface JobPlan {
  /** Days before the demo's "now" that the shipment was booked. */
  bookedDaysAgo: number;
  status: string;
  driver: string | null;
  branch: string;
  branchArea: string;
  branchAddress: string;
  customer: number;
  dropoffZone: string;
  dropoffAddress: string;
  items: { category: string; quantity: number; weightKg?: number; lengthCm?: number; widthCm?: number; heightCm?: number }[];
  orderRef: string;
  bookedBy: string;
  payment: 'cod' | 'online';
  payer: 'company' | 'recipient';
  driverInstructions?: string;
  internalNotes?: string;
  /** Hours after booking that the move was scheduled for. */
  scheduledHours: number;
  completedHours?: number;
  cancelReason?: string;
  dispute?: { reason: string; raisedHours: number };
  loadingHelp?: boolean;
  stairs?: number;
}

const CUSTOMERS = [
  {
    name: 'شركة النور للتجارة',
    phone: '+201112223334',
    notes: 'عميل جملة، بيستلم دايمًا بعد الضهر',
    address: { label: 'المخزن', area: 'مدينة نصر', address: '٧ ش مصطفى النحاس، الدور الأرضي', floor: '0', hasElevator: true },
  },
  {
    name: 'هدى مصطفى',
    phone: '+201223344556',
    notes: null,
    address: { label: 'البيت', area: 'المعادي', address: '١٢ ش ٧٧، الدور التالت', floor: '3', hasElevator: false },
  },
  {
    name: 'أحمد الجندي',
    phone: '+201001234567',
    notes: 'بيطلب أكتر من مرة في الشهر',
    address: { label: 'الشقة الجديدة', area: 'التجمع الخامس', address: 'فيلا ٢٤، الحي الأول', floor: '1', hasElevator: true },
  },
  {
    name: 'مطاعم البركة',
    phone: '+201556677889',
    notes: 'استلام قبل ١٠ الصبح',
    address: { label: 'الفرع', area: 'مصر الجديدة', address: '٣١ ش بغداد', floor: '0', hasElevator: true },
  },
  {
    name: 'كريم شوقي',
    phone: '+201998877665',
    notes: null,
    address: { label: 'المكتب', area: 'المهندسين', address: '٨ ش شهاب، الدور الخامس', floor: '5', hasElevator: true },
  },
];

const TEMPLATES = [
  {
    name: 'غرفة نوم كاملة',
    items: [
      { category: 'wardrobe', label: 'دولاب ٣ ضلفة', quantity: 1, lengthCm: 180, widthCm: 60, heightCm: 220, weightKg: 90 },
      { category: 'bed', label: 'سرير + مرتبة', quantity: 1, lengthCm: 200, widthCm: 160, heightCm: 60, weightKg: 80 },
      { category: 'table', label: 'تسريحة', quantity: 1, lengthCm: 120, widthCm: 45, heightCm: 80, weightKg: 30 },
    ],
    loadingHelp: true,
    vehicle: 'V2',
    notes: 'بتتفك وتتركب، محتاجين مفكاتين',
  },
  {
    name: 'ركنة كبيرة',
    items: [{ category: 'sofa', label: 'ركنة ٧ مقاعد', quantity: 1, lengthCm: 320, widthCm: 220, heightCm: 90, weightKg: 120 }],
    loadingHelp: true,
    vehicle: 'V2',
    notes: 'بتخرج من الباب بالعرض',
  },
  {
    name: 'سفرة و٦ كراسي',
    items: [
      { category: 'table', label: 'سفرة ٦ كراسي', quantity: 1, lengthCm: 180, widthCm: 100, heightCm: 75, weightKg: 70 },
      { category: 'chair', label: 'كرسي', quantity: 6, lengthCm: 45, widthCm: 45, heightCm: 100, weightKg: 8 },
    ],
    loadingHelp: false,
    vehicle: 'V1',
    notes: null,
  },
  {
    name: '٢٠ كرتونة بضائع',
    items: [{ category: 'boxes', label: 'كرتونة', quantity: 20, lengthCm: 60, widthCm: 40, heightCm: 40, weightKg: 12 }],
    loadingHelp: true,
    vehicle: 'V2',
    notes: 'الكراتين مرقّمة، متتقدّمش',
  },
];

const JOB_PLANS: JobPlan[] = [
  // Completed: the company's last two weeks of real spending.
  {
    bookedDaysAgo: 12, status: 'completed', driver: 'usr_drv_tarek', branch: BRANCH_WAREHOUSE,
    branchArea: 'مدينة نصر', branchAddress: '٧ ش مصطفى النحاس، المخزن',
    customer: 0, dropoffZone: 'zn_heliopolis', dropoffAddress: '٣١ ش بغداد، مصر الجديدة',
    items: [{ category: 'boxes', quantity: 20, weightKg: 12 }], orderRef: 'ORD-1041', bookedBy: DISPATCHER,
    payment: 'online', payer: 'company', scheduledHours: 4, completedHours: 6,
    internalNotes: 'فاتورة رقم ٤١ متسجلة على الحساب',
  },
  {
    bookedDaysAgo: 9, status: 'completed', driver: 'usr_drv_mahmoud', branch: BRANCH_SHOWROOM,
    branchArea: 'العبور', branchAddress: 'المنطقة الصناعية، معرض السعداوي',
    customer: 1, dropoffZone: 'zn_maadi', dropoffAddress: '١٢ ش ٧٧، المعادي',
    items: [
      { category: 'wardrobe', quantity: 1, lengthCm: 180, widthCm: 60, heightCm: 220, weightKg: 90 },
      { category: 'bed', quantity: 1, lengthCm: 200, widthCm: 160, heightCm: 60, weightKg: 80 },
    ],
    orderRef: 'ORD-1043', bookedBy: MANAGER, payment: 'online', payer: 'company',
    scheduledHours: 26, completedHours: 29, loadingHelp: true,
    driverInstructions: 'العنوان في الدور التالت ومفيش أسانسير',
  },
  {
    bookedDaysAgo: 6, status: 'completed', driver: 'usr_drv_tarek_sobhy', branch: BRANCH_MAADI,
    branchArea: 'المعادي', branchAddress: '٥ ش ٢٥٠، فرع المعادي',
    customer: 2, dropoffZone: 'zn_new_cairo', dropoffAddress: 'فيلا ٢٤، الحي الأول، التجمع الخامس',
    items: [{ category: 'sofa', quantity: 1, lengthCm: 320, widthCm: 220, heightCm: 90, weightKg: 120 }],
    orderRef: 'ORD-1046', bookedBy: DISPATCHER, payment: 'cod', payer: 'recipient',
    scheduledHours: 5, completedHours: 8, loadingHelp: true,
  },
  {
    bookedDaysAgo: 3, status: 'completed', driver: 'usr_drv_amr_gamal', branch: BRANCH_WAREHOUSE,
    branchArea: 'مدينة نصر', branchAddress: '٧ ش مصطفى النحاس، المخزن',
    customer: 3, dropoffZone: 'zn_heliopolis', dropoffAddress: '٣١ ش بغداد، مصر الجديدة',
    items: [{ category: 'table', quantity: 1, weightKg: 70 }, { category: 'chair', quantity: 6, weightKg: 8 }],
    orderRef: 'ORD-1049', bookedBy: DISPATCHER, payment: 'online', payer: 'company',
    scheduledHours: 3, completedHours: 5,
  },
  // A complaint the company is waiting on.
  {
    bookedDaysAgo: 5, status: 'completed', driver: 'usr_drv_mahmoud', branch: BRANCH_SHOWROOM,
    branchArea: 'العبور', branchAddress: 'المنطقة الصناعية، معرض السعداوي',
    customer: 4, dropoffZone: 'zn_mohandessin', dropoffAddress: '٨ ش شهاب، المهندسين',
    items: [{ category: 'table', quantity: 1, weightKg: 60 }], orderRef: 'ORD-1047', bookedBy: MANAGER,
    payment: 'online', payer: 'company', scheduledHours: 4, completedHours: 7,
    dispute: { reason: 'الترابيزة وصلت وفيها خدش في الوش', raisedHours: 7 },
  },
  // Live now.
  {
    bookedDaysAgo: 0, status: 'in_transit', driver: 'usr_drv_tarek_sobhy', branch: BRANCH_WAREHOUSE,
    branchArea: 'مدينة نصر', branchAddress: '٧ ش مصطفى النحاس، المخزن',
    customer: 0, dropoffZone: 'zn_heliopolis', dropoffAddress: '٣١ ش بغداد، مصر الجديدة',
    items: [{ category: 'boxes', quantity: 12, weightKg: 12 }], orderRef: 'ORD-1052', bookedBy: DISPATCHER,
    payment: 'online', payer: 'company', scheduledHours: -1,
    driverInstructions: 'الاتصال بالعميل قبل الوصول بعشر دقايق',
  },
  {
    bookedDaysAgo: 0, status: 'assigned', driver: 'usr_drv_amr_gamal', branch: BRANCH_MAADI,
    branchArea: 'المعادي', branchAddress: '٥ ش ٢٥٠، فرع المعادي',
    customer: 2, dropoffZone: 'zn_new_cairo', dropoffAddress: 'فيلا ٢٤، الحي الأول، التجمع الخامس',
    items: [{ category: 'chair', quantity: 8, weightKg: 8 }], orderRef: 'ORD-1053', bookedBy: DISPATCHER,
    payment: 'cod', payer: 'recipient', scheduledHours: 3,
  },
  {
    bookedDaysAgo: 0, status: 'requested', driver: null, branch: BRANCH_SHOWROOM,
    branchArea: 'العبور', branchAddress: 'المنطقة الصناعية، معرض السعداوي',
    customer: 3, dropoffZone: 'zn_mohandessin', dropoffAddress: '٨ ش شهاب، المهندسين',
    items: [{ category: 'table', quantity: 1, weightKg: 45 }], orderRef: 'ORD-1054', bookedBy: MANAGER,
    payment: 'online', payer: 'company', scheduledHours: 5,
  },
  // Scheduled for tomorrow: the "upcoming" attention row.
  {
    bookedDaysAgo: 0, status: 'requested', driver: null, branch: BRANCH_WAREHOUSE,
    branchArea: 'مدينة نصر', branchAddress: '٧ ش مصطفى النحاس، المخزن',
    customer: 1, dropoffZone: 'zn_maadi', dropoffAddress: '١٢ ش ٧٧، المعادي',
    items: [{ category: 'bed', quantity: 1, weightKg: 80 }], orderRef: 'ORD-1055', bookedBy: DISPATCHER,
    payment: 'online', payer: 'company', scheduledHours: 22,
  },
  // Cancelled before pickup: no charge, which is the policy working.
  {
    bookedDaysAgo: 4, status: 'cancelled', driver: null, branch: BRANCH_MAADI,
    branchArea: 'المعادي', branchAddress: '٥ ش ٢٥٠، فرع المعادي',
    customer: 4, dropoffZone: 'zn_zamalek', dropoffAddress: '٩ ش البرازيل، الزمالك',
    items: [{ category: 'boxes', quantity: 5, weightKg: 10 }], orderRef: 'ORD-1048', bookedBy: DISPATCHER,
    payment: 'cod', payer: 'recipient', scheduledHours: 6, cancelReason: 'العميل أجّل الاستلام',
  },
];

/**
 * What the Business demo adds to the seed, so the seed's own consistency check can
 * state its totals instead of counting to a number nobody can explain later.
 */
export const BUSINESS_SEED = {
  /** The four people: owner, manager, dispatcher, accountant. */
  shippers: 4,
  /** One per JOB_PLANS entry. */
  jobs: JOB_PLANS.length,
  /** The plans that end in completed or disputed, which carry proof, a rating and a ledger. */
  completed: JOB_PLANS.filter((p) => p.status === 'completed').length,
  /** Plans sitting on the board with no driver yet. */
  waiting: JOB_PLANS.filter((p) => p.status === 'requested' && !p.driver).length,
};

export function seedBusiness(db: DB): void {
  const existing = db.prepare('SELECT id FROM organizations WHERE id = ?').get(DEMO_ORG_ID);
  if (existing) return;
  const now = Date.now();
  const at = (ms: number) => iso(now - ms);

  const people = [
    { id: OWNER, phone: '+201000000051', name: 'حسن أشرف', role: 'shipper' },
    { id: MANAGER, phone: '+201000000052', name: 'منى عبد الرحمن', role: 'shipper' },
    { id: DISPATCHER, phone: '+201000000053', name: 'أحمد شعبان', role: 'shipper' },
    { id: ACCOUNTANT, phone: '+201000000054', name: 'سارة فؤاد', role: 'shipper' },
  ];

  const insertUser = db.prepare(
    'INSERT OR IGNORE INTO users (id, phone, name, role, company_name, is_b2b, created_at) VALUES (?, ?, ?, ?, ?, ?, ?)',
  );
  for (const p of people) {
    insertUser.run(p.id, p.phone, p.name, p.role, 'السعداوي للأثاث', 1, at(70 * DAY));
  }

  db.transaction(() => {
    db.prepare(
      `INSERT INTO organizations
         (id, name, category, governorate, area, verification_status, status, monthly_volume,
          cargo_categories, branches_declared, created_by, created_at, updated_at)
       VALUES (?, ?, 'furniture', 'القاهرة', 'العبور', 'basic', 'active', '21-50', ?, 3, ?, ?, ?)`,
    ).run(
      DEMO_ORG_ID,
      'السعداوي للأثاث',
      JSON.stringify(['furniture', 'appliances', 'boxes']),
      OWNER,
      at(60 * DAY),
      at(2 * DAY),
    );

    const member = db.prepare(
      `INSERT INTO organization_memberships
         (id, organization_id, user_id, role, status, invited_by, joined_at, created_at, updated_at)
       VALUES (?, ?, ?, ?, 'active', ?, ?, ?, ?)`,
    );
    member.run(newId('omem'), DEMO_ORG_ID, OWNER, 'owner', null, at(60 * DAY), at(60 * DAY), at(60 * DAY));
    member.run(newId('omem'), DEMO_ORG_ID, MANAGER, 'manager', OWNER, at(58 * DAY), at(58 * DAY), at(58 * DAY));
    member.run(newId('omem'), DEMO_ORG_ID, DISPATCHER, 'dispatcher', OWNER, at(55 * DAY), at(55 * DAY), at(55 * DAY));
    member.run(newId('omem'), DEMO_ORG_ID, ACCOUNTANT, 'accountant', OWNER, at(50 * DAY), at(50 * DAY), at(50 * DAY));

    const location = db.prepare(
      `INSERT INTO organization_locations
         (id, organization_id, name, kind, governorate, area, address, lat, lng, contact_name,
          contact_phone, loading_instructions, floor, access_notes, is_preferred, created_at, updated_at)
       VALUES (?, ?, ?, ?, 'القاهرة', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    );
    const showroomZone = findZone('zn_obour') ?? findZone('zn_nasr_city')!;
    location.run(
      BRANCH_SHOWROOM, DEMO_ORG_ID, 'معرض العبور', 'showroom', 'العبور',
      'المنطقة الصناعية، معرض السعداوي', showroomZone.lat, showroomZone.lng,
      'أ. محمود السعداوي', '+201000000051', 'التحميل من الباب الخلفي للمعرض', '0',
      'المعرض على الشارع الرئيسي، الركن الشمالي', 1, at(60 * DAY), at(10 * DAY),
    );
    const nasrZone = findZone('zn_nasr_city')!;
    location.run(
      BRANCH_WAREHOUSE, DEMO_ORG_ID, 'مخزن مدينة نصر', 'warehouse', 'مدينة نصر',
      '٧ ش مصطفى النحاس، المخزن', nasrZone.lat, nasrZone.lng,
      'أ. سيد النجار', '+201000000053', 'المخزن في البدروم، فيه رامب للعربيات', '-1',
      'الدخول من الجراج', 0, at(60 * DAY), at(12 * DAY),
    );
    const maadiZone = findZone('zn_maadi')!;
    location.run(
      BRANCH_MAADI, DEMO_ORG_ID, 'فرع المعادي', 'branch', 'المعادي',
      '٥ ش ٢٥٠، فرع المعادي', maadiZone.lat, maadiZone.lng,
      'أ. هدى سامي', '+201000000052', null, '0', null, 0, at(45 * DAY), at(45 * DAY),
    );

    const customerStmt = db.prepare(
      `INSERT INTO business_customers (id, organization_id, name, phone, notes, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, ?)`,
    );
    const addressStmt = db.prepare(
      `INSERT INTO business_customer_addresses
         (id, customer_id, label, governorate, area, address, floor, has_elevator, instructions,
          is_default, created_at)
       VALUES (?, ?, ?, 'القاهرة', ?, ?, ?, ?, ?, 1, ?)`,
    );
    CUSTOMERS.forEach((c, i) => {
      const id = `bcust_saadawy_${i + 1}`;
      customerStmt.run(id, DEMO_ORG_ID, c.name, c.phone, c.notes, at((40 - i * 3) * DAY), at((10 - i) * DAY));
      addressStmt.run(
        `baddr_saadawy_${i + 1}`,
        id,
        c.address.label,
        c.address.area,
        c.address.address,
        c.address.floor,
        c.address.hasElevator ? 1 : 0,
        null,
        at((40 - i * 3) * DAY),
      );
    });

    const templateStmt = db.prepare(
      `INSERT INTO shipment_templates
         (id, organization_id, name, items, loading_help, vehicle_code, handling_notes,
          preferred_location_id, created_by, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    );
    const templateItemStmt = db.prepare(
      `INSERT INTO shipment_template_items
         (id, template_id, position, category, label, quantity, length_cm, width_cm, height_cm, weight_kg)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    );
    TEMPLATES.forEach((t, i) => {
      const id = `tmpl_saadawy_${i + 1}`;
      templateStmt.run(
        id,
        DEMO_ORG_ID,
        t.name,
        JSON.stringify(t.items),
        t.loadingHelp ? 1 : 0,
        t.vehicle,
        t.notes,
        BRANCH_SHOWROOM,
        OWNER,
        at((30 - i * 2) * DAY),
        at((6 - i) * DAY),
      );
      t.items.forEach((item, position) => {
        templateItemStmt.run(
          newId('titem'),
          id,
          position,
          item.category,
          item.label ?? null,
          item.quantity,
          item.lengthCm ?? null,
          item.widthCm ?? null,
          item.heightCm ?? null,
          item.weightKg ?? null,
        );
      });
    });

    // ---- shipments ---------------------------------------------------------
    const jobStmt = db.prepare(
      `INSERT INTO jobs (id, quote_id, shipper_id, driver_id, status, payment_method, receiver_name, receiver_phone,
        notes, pickup_zone_id, dropoff_zone_id, pickup_address, dropoff_address, scheduled_at, distance_km,
        vehicle_code, items, line_items, price_subtotal, price_total, commission, driver_payout, return_leg,
        pod_otp, tracking_token, receipt_token, biddable, created_at, updated_at,
        organization_id, created_by_user_id, pickup_location_id, order_ref, payment_responsibility,
        booking_source, driver_instructions, internal_notes,
        assigned_at, picked_up_at, delivered_at, completed_at, cancelled_at, cancel_reason,
        dispute_flagged, dispute_reason, dispute_raised_by, dispute_raised_at, on_time)
       VALUES (@id, NULL, @shipper_id, @driver_id, @status, @payment_method, @receiver_name, @receiver_phone,
        @notes, @pickup_zone_id, @dropoff_zone_id, @pickup_address, @dropoff_address, @scheduled_at, @distance_km,
        @vehicle_code, @items, @line_items, @price_subtotal, @price_total, @commission, @driver_payout, '{}',
        @pod_otp, @tracking_token, @receipt_token, 0, @created_at, @updated_at,
        @organization_id, @created_by_user_id, @pickup_location_id, @order_ref, @payment_responsibility,
        'business', @driver_instructions, @internal_notes,
        @assigned_at, @picked_up_at, @delivered_at, @completed_at, @cancelled_at, @cancel_reason,
        @dispute_flagged, @dispute_reason, @dispute_raised_by, @dispute_raised_at, @on_time)`,
    );
    const proofStmt = db.prepare(
      `INSERT INTO proofs (id, job_id, photos, condition_photos, signature_path, lat, lng, distance_m,
         otp_verified, created_at, accepted_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, 12, 1, ?, ?)`,
    );

    const proofPhoto = writeUpload('business-proof-1.png', scenePhoto(320, 240, [90, 110, 70], 21));
    const conditionPhoto = writeUpload('business-condition-1.png', scenePhoto(320, 240, [70, 90, 110], 7));
    const signature = writeUpload('business-signature.png', signaturePng(240, 90, 5));

    JOB_PLANS.forEach((plan, index) => {
      const customer = CUSTOMERS[plan.customer]!;
      const dropoff = findZone(plan.dropoffZone) ?? findZone('zn_heliopolis')!;
      const pickupZone = findZone(
        plan.branch === BRANCH_WAREHOUSE ? 'zn_nasr_city' : plan.branch === BRANCH_MAADI ? 'zn_maadi' : 'zn_obour',
      ) ?? findZone('zn_nasr_city')!;
      const distance = distanceBetween(pickupZone.id, dropoff.id, db);
      const est = estimate({ items: plan.items } as any);
      const price = priceJob({
        vehicleCode: est.vehicleCode,
        distanceKm: distance.km,
        needsLoadingHelp: plan.loadingHelp ?? false,
        stairsFloors: plan.stairs ?? 0,
      });
      const bookedAt = now - plan.bookedDaysAgo * DAY - (index % 5) * HOUR;
      const scheduledAt = bookedAt + plan.scheduledHours * HOUR;
      const completedAt = plan.completedHours ? bookedAt + plan.completedHours * HOUR : null;
      const id = newId('job');
      const status = plan.status;
      const assignedAt = plan.driver ? iso(bookedAt + 20 * MIN) : null;
      const deliveredAt =
        completedAt && ['completed', 'delivered'].includes(status) ? iso(completedAt - 20 * MIN) : null;
      jobStmt.run({
        id,
        shipper_id: OWNER,
        driver_id: plan.driver,
        status,
        payment_method: plan.payment,
        receiver_name: customer.name,
        receiver_phone: customer.phone,
        notes: plan.driverInstructions ?? null,
        pickup_zone_id: pickupZone.id,
        dropoff_zone_id: dropoff.id,
        pickup_address: `${plan.branchAddress}، ${plan.branchArea}`,
        dropoff_address: `${customer.address.address}، ${customer.address.area}`,
        scheduled_at: iso(scheduledAt),
        distance_km: distance.km,
        vehicle_code: est.vehicleCode,
        items: JSON.stringify(plan.items),
        line_items: JSON.stringify(price.lineItems),
        price_subtotal: price.subtotal,
        price_total: price.total,
        commission: price.commission,
        driver_payout: price.driverPayout,
        pod_otp: newPodOtp(),
        tracking_token: newTrackingToken(),
        receipt_token: newTrackingToken(),
        created_at: iso(bookedAt),
        updated_at: iso(completedAt ?? bookedAt + HOUR),
        organization_id: DEMO_ORG_ID,
        created_by_user_id: plan.bookedBy,
        pickup_location_id: plan.branch,
        order_ref: plan.orderRef,
        payment_responsibility: plan.payer,
        driver_instructions: plan.driverInstructions ?? null,
        internal_notes: plan.internalNotes ?? null,
        assigned_at: assignedAt,
        picked_up_at: completedAt && status === 'completed' ? iso(bookedAt + 2 * HOUR) : null,
        delivered_at: deliveredAt,
        completed_at: completedAt ? iso(completedAt) : null,
        cancelled_at: status === 'cancelled' ? iso(bookedAt + 2 * HOUR) : null,
        cancel_reason: plan.cancelReason ?? null,
        dispute_flagged: plan.dispute ? 1 : 0,
        dispute_reason: plan.dispute?.reason ?? null,
        dispute_raised_by: plan.dispute ? OWNER : null,
        dispute_raised_at: plan.dispute ? iso(bookedAt + plan.dispute.raisedHours * HOUR) : null,
        on_time: completedAt ? 1 : null,
      });

      // The event history every job has: booked, then every state it passed through.
      // The seed's own check reads the last event as the job's state, so the business
      // rows carry a real chain like every personal row does.
      const ORDER = [
        'requested',
        'assigned',
        'en_route_pickup',
        'at_pickup',
        'loaded',
        'in_transit',
        'at_dropoff',
        'delivered',
        'completed',
      ];
      const reached = status === 'cancelled' ? ['requested'] : ORDER.slice(0, ORDER.indexOf(status) + 1);
      if (reached.length === 0) reached.push('requested');
      let previousState: string | null = null;
      let cursor = bookedAt;
      const event = (type: string, to: string, atMs: number, role: string, actor: string) => {
        db.prepare(
          `INSERT INTO job_events (id, job_id, type, actor_id, actor_role, from_state, to_state, payload, at)
           VALUES (?, ?, ?, ?, ?, ?, ?, '{}', ?)`,
        ).run(newId('evt'), id, type, actor, role, previousState, to, iso(atMs));
        previousState = to;
      };
      event('created', 'quoted', cursor, 'shipper', plan.bookedBy);
      for (const step of reached) {
        cursor += 15 * MIN;
        const role = step === 'requested' || step === 'completed' ? 'shipper' : 'driver';
        const actor = role === 'shipper' ? (step === 'completed' ? OWNER : plan.bookedBy) : plan.driver!;
        event(step === 'requested' ? 'booked' : step, step, cursor, role, actor);
      }
      if (status === 'cancelled') {
        event('cancelled', 'cancelled', bookedAt + 2 * HOUR, 'shipper', plan.bookedBy);
      }

      if (plan.dispute) {
        db.prepare(
          `INSERT INTO app_notifications (id, user_id, kind, body, case_type, case_id, reference, created_at)
           VALUES (?, ?, 'dispute_raised', ?, 'dispute', ?, NULL, ?)`,
        ).run(
          newId('ntf'),
          OWNER,
          'الشكوى اتسجلت وهيراجعها فريق العمليات',
          id,
          iso(bookedAt + plan.dispute.raisedHours * HOUR),
        );
      }

      // A finished move carries its evidence and its money, so the demo's wallet and
      // the company's costs are the same numbers the rest of the product computes.
      if (completedAt && ['completed', 'delivered'].includes(status)) {
        proofStmt.run(
          newId('prf'),
          id,
          JSON.stringify([proofPhoto]),
          JSON.stringify([conditionPhoto]),
          signature,
          dropoff.lat,
          dropoff.lng,
          iso(completedAt - 25 * MIN),
          iso(completedAt - 25 * MIN),
        );
        // The customer rated the move: every finished job in this seed carries one,
        // which is what the seed's own consistency check insists on.
        if (plan.driver) {
          const stars = index % 3 === 0 ? 5 : index % 3 === 1 ? 4 : 5;
          db.prepare(
            `INSERT INTO ratings (id, job_id, shipper_id, driver_id, stars, tags, comment, created_at)
             VALUES (?, ?, ?, ?, ?, '[]', NULL, ?)`,
          ).run(newId('rat'), id, OWNER, plan.driver, stars, iso((completedAt ?? bookedAt) + 30 * MIN));
          db.prepare(
            'UPDATE drivers SET rating_sum = rating_sum + ?, rating_count = rating_count + 1 WHERE user_id = ?',
          ).run(stars, plan.driver);
        }
        if (status === 'completed' && plan.driver) {
          writeJobLedger(db, {
            id,
            driver_id: plan.driver,
            price_total: price.total,
            commission: price.commission,
            driver_payout: price.driverPayout,
            payment_method: plan.payment,
            completed_at: iso(completedAt),
          } as any);
        }
      }
    });

    db.prepare(
      `INSERT INTO organization_audit_events
         (id, organization_id, actor_user_id, actor_role, action, target_type, target_id, detail, created_at)
       VALUES (?, ?, ?, 'owner', 'organization.created', 'organization', ?, ?, ?)`,
    ).run(
      newId('oaud'),
      DEMO_ORG_ID,
      OWNER,
      DEMO_ORG_ID,
      JSON.stringify({ name: 'السعداوي للأثاث', category: 'furniture' }),
      at(60 * DAY),
    );
  })();

  void BRANCH_MAADI;
}
