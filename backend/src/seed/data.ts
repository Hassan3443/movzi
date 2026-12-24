import type { VehicleCode } from '../domain/vehicles.js';
import type { EstimatorItem } from '../domain/estimator.js';

export interface SeedAccount {
  phone: string;
  name: string;
  role: 'shipper' | 'driver' | 'ops' | 'admin';
  label: string;
  labelAr: string;
  note: string;
  noteAr: string;
}

/** The demo switcher reads these; every phone exists after `npm run seed`. */
export const SEED_ACCOUNTS: SeedAccount[] = [
  {
    phone: '+201000000010',
    name: 'Mona Hassan',
    role: 'shipper',
    label: 'Shipper',
    labelAr: 'عميلة',
    note: 'Individual customer · Nasr City',
    noteAr: 'عميلة فردية · مدينة نصر',
  },
  {
    phone: '+201000000020',
    name: 'Mahmoud Abdel-Rahman',
    role: 'driver',
    label: 'Driver',
    labelAr: 'سائق',
    note: 'Light truck · approved KYC · Nile Transport',
    noteAr: 'ربع نقل · توثيق مقبول · نيل ترانسبورت',
  },
  {
    phone: '+201000000044', name: 'Ali Adel', role: 'driver',
    label: 'Driver', labelAr: 'سائق',
    note: 'Cargo tricycle · approved KYC', noteAr: 'تروسيكل · توثيق مقبول',
  },
  {
    phone: '+201000000045', name: 'Ziad Samir', role: 'driver',
    label: 'Driver', labelAr: 'سائق',
    note: 'Dabbaba pickup · approved KYC', noteAr: 'دبابة · توثيق مقبول',
  },
  // MOVZI Business: the four people of the demo company. One number each, because a
  // business is a membership, not a second account (section 3).
  {
    phone: '+201000000051',
    name: 'حسن أشرف',
    role: 'shipper',
    label: 'Business owner',
    labelAr: 'صاحب شركة',
    note: 'السعداوي للأثاث · مالك الحساب',
    noteAr: 'السعداوي للأثاث · مالك الحساب',
  },
  {
    phone: '+201000000052',
    name: 'منى عبد الرحمن',
    role: 'shipper',
    label: 'Manager',
    labelAr: 'مدير',
    note: 'السعداوي للأثاث · مدير',
    noteAr: 'السعداوي للأثاث · مدير',
  },
  {
    phone: '+201000000053',
    name: 'أحمد شعبان',
    role: 'shipper',
    label: 'Dispatcher',
    labelAr: 'منظّم نقلات',
    note: 'السعداوي للأثاث · منظّم نقلات',
    noteAr: 'السعداوي للأثاث · منظّم نقلات',
  },
  {
    phone: '+201000000054',
    name: 'سارة فؤاد',
    role: 'shipper',
    label: 'Accountant',
    labelAr: 'محاسب',
    note: 'السعداوي للأثاث · محاسب',
    noteAr: 'السعداوي للأثاث · محاسب',
  },
  // Hassan's own demo logins: three customers and three drivers he can hand to
  // anyone. They exist in the seed, not only through the API, because the hosted
  // demo re-seeds on a cold start and anything written over HTTP is gone with it.
  {
    phone: '+201000000031',
    name: 'Salma Fathy',
    role: 'shipper',
    label: 'Shipper',
    labelAr: 'عميلة',
    note: 'Individual customer · Maadi',
    noteAr: 'عميلة فردية · المعادي',
  },
  {
    phone: '+201000000032',
    name: 'Karim Adel',
    role: 'shipper',
    label: 'Shipper',
    labelAr: 'عميل',
    note: 'Individual customer · Heliopolis',
    noteAr: 'عميل فردي · مصر الجديدة',
  },
  {
    phone: '+201000000033',
    name: 'Yasmine Hosny',
    role: 'shipper',
    label: 'Shipper',
    labelAr: 'عميلة',
    note: 'Individual customer · New Cairo',
    noteAr: 'عميلة فردية · القاهرة الجديدة',
  },
  {
    phone: '+201000000041',
    name: 'Tarek Sobhy',
    role: 'driver',
    label: 'Driver',
    labelAr: 'سائق',
    note: 'Light truck · approved KYC',
    noteAr: 'ربع نقل · توثيق مقبول',
  },
  {
    phone: '+201000000042',
    name: 'Amr Gamal',
    role: 'driver',
    label: 'Driver',
    labelAr: 'سائق',
    note: 'Medium truck · approved KYC',
    noteAr: 'نص نقل · توثيق مقبول',
  },
  {
    phone: '+201000000043',
    name: 'Hossam Nabil',
    role: 'driver',
    label: 'Driver',
    labelAr: 'سائق',
    note: 'Jumbo · approved KYC',
    noteAr: 'جامبو · توثيق مقبول',
  },
  {
    phone: '+201000000001',
    name: 'Nour El-Sayed',
    role: 'ops',
    label: 'Ops',
    labelAr: 'التشغيل',
    note: 'Dispatch, KYC review, ledger',
    noteAr: 'التوزيع ومراجعة التوثيق والدفاتر',
  },
];

export const OPS_ID = 'usr_ops_nour';
export const ADMIN_ID = 'usr_admin_karim';

export interface DriverSeed {
  id: string;
  name: string;
  phone: string;
  vehicle: VehicleCode;
  plate: string;
  kyc: 'approved' | 'submitted' | 'pending_kyc';
  available: boolean;
  zone: string;
  fleet: string | null;
}

export const DRIVERS: DriverSeed[] = [
  { id: 'usr_drv_mahmoud', name: 'Mahmoud Abdel-Rahman', phone: '+201000000020', vehicle: 'V1', plate: 'QRS 4821', kyc: 'approved', available: true, zone: 'zn_nasr_city', fleet: 'flt_nile' },
  { id: 'usr_drv_tarek', name: 'Tarek Sami', phone: '+201000000021', vehicle: 'V2', plate: 'MNO 7734', kyc: 'approved', available: true, zone: 'zn_maadi', fleet: 'flt_nile' },
  { id: 'usr_drv_youssef', name: 'Youssef Kamal', phone: '+201000000022', vehicle: 'V3', plate: 'ALX 1102', kyc: 'approved', available: true, zone: 'zn_alexandria', fleet: null },
  { id: 'usr_drv_hany', name: 'Hany Fouad', phone: '+201000000023', vehicle: 'V1', plate: 'TWN 9087', kyc: 'submitted', available: false, zone: 'zn_new_cairo', fleet: null },
  { id: 'usr_drv_sayed', name: 'Sayed Ibrahim', phone: '+201000000024', vehicle: 'V2', plate: 'GIZ 5561', kyc: 'submitted', available: false, zone: 'zn_giza', fleet: null },
  { id: 'usr_drv_omar', name: 'Omar Nabil', phone: '+201000000025', vehicle: 'V3', plate: 'HLW 3319', kyc: 'pending_kyc', available: false, zone: 'zn_heliopolis', fleet: null },
  // Demo logins for Hassan: approved and available, so they can take a job the
  // moment he signs in. Plates are unique and do not collide with the six above.
  { id: 'usr_drv_tarek_sobhy', name: 'Tarek Sobhy', phone: '+201000000041', vehicle: 'V1', plate: 'SLM 6142', kyc: 'approved', available: true, zone: 'zn_nasr_city', fleet: 'flt_nile' },
  { id: 'usr_drv_amr_gamal', name: 'Amr Gamal', phone: '+201000000042', vehicle: 'V2', plate: 'DOK 2870', kyc: 'approved', available: true, zone: 'zn_maadi', fleet: 'flt_nile' },
  { id: 'usr_drv_ali', name: 'Ali Adel', phone: '+201000000044', vehicle: 'V0', plate: 'MVZ 7044', kyc: 'approved', available: true, zone: 'zn_nasr_city', fleet: null },
  { id: 'usr_drv_ziad', name: 'Ziad Samir', phone: '+201000000045', vehicle: 'V4', plate: 'MVZ 7045', kyc: 'approved', available: true, zone: 'zn_nasr_city', fleet: null },
  { id: 'usr_drv_hossam_nabil', name: 'Hossam Nabil', phone: '+201000000043', vehicle: 'V3', plate: 'ZAG 5507', kyc: 'approved', available: true, zone: 'zn_new_cairo', fleet: null },
];

export interface ShipperSeed {
  id: string;
  name: string;
  phone: string;
  company: string | null;
  b2b: boolean;
}

export const SHIPPERS: ShipperSeed[] = [
  { id: 'usr_shp_mona', name: 'Mona Hassan', phone: '+201000000010', company: null, b2b: false },
  { id: 'usr_shp_ahmed', name: 'Ahmed Sherif', phone: '+201000000011', company: null, b2b: false },
  { id: 'usr_shp_cairokitchen', name: 'Cairo Kitchen Supplies', phone: '+201000000012', company: 'Cairo Kitchen Supplies LLC', b2b: true },
  { id: 'usr_shp_salma', name: 'Salma Fathy', phone: '+201000000031', company: null, b2b: false },
  { id: 'usr_shp_karim', name: 'Karim Adel', phone: '+201000000032', company: null, b2b: false },
  { id: 'usr_shp_yasmine', name: 'Yasmine Hosny', phone: '+201000000033', company: null, b2b: false },
  // Booked nothing yet: the home a new customer sees, which the demo needs to be
  // able to show without emptying everyone else's history to get it.
  { id: 'usr_shp_new', name: 'Nour El Sayed', phone: '+201000000034', company: null, b2b: false },
];

export interface JobSpec {
  shipper: string;
  driver: string | null;
  pickup: string;
  dropoff: string;
  items: EstimatorItem[];
  hoursAgo: number;
  payment: 'cod' | 'online';
  loadingHelp: boolean;
  stairs: number;
  receiver: { name: string; phone: string };
  notes?: string;
  /// `awaiting_confirmation` is the state a delivered move sits in until the
  /// customer says he has the goods: the demo needs one, because it is the state
  /// the customer's confirmation exists to end.
  outcome: 'completed' | 'cancelled' | 'disputed' | 'awaiting_confirmation';
  stars?: number;
  comment?: string;
  tags?: string[];
  late?: boolean;
  disputeReason?: string;
  /// Cancelled after the goods were loaded: the goods are on the van, so the
  /// return is required and the case belongs on the returns board.
  cancelledAfterPickup?: boolean;
}

export const JOB_SPECS: JobSpec[] = [
  {
    // Delivered and waiting on the customer: the state the confirmation exists to
    // end, and the only one of Hassan's twenty demo cases the seed could not show.
    shipper: 'usr_shp_karim', driver: 'usr_drv_tarek', pickup: 'zn_dokki', dropoff: 'zn_mohandessin',
    items: [{ category: 'furniture', quantity: 2 }, { category: 'cartons', quantity: 3 }],
    hoursAgo: 5, payment: 'cod', loadingHelp: false, stairs: 0,
    receiver: { name: 'Omar Tarek', phone: '+201000000061' },
    notes: 'الراجل مستني في الشقة، الدور التاني.',
    outcome: 'awaiting_confirmation',
  },
  {
    // Cancelled with the load already on the van: the goods have to come back, so
    // this is the case the returns board is for.
    shipper: 'usr_shp_yasmine', driver: 'usr_drv_amr_gamal', pickup: 'zn_heliopolis', dropoff: 'zn_maadi',
    items: [{ category: 'appliance', quantity: 1 }],
    hoursAgo: 26, payment: 'online', loadingHelp: true, stairs: 1,
    receiver: { name: 'Rana Fouad', phone: '+201000000062' },
    notes: 'الغسالة اتشالت على العربية وبعدها العميل لغى.',
    outcome: 'cancelled', cancelledAfterPickup: true,
  },
  {
    shipper: 'usr_shp_mona', driver: 'usr_drv_mahmoud', pickup: 'zn_nasr_city', dropoff: 'zn_heliopolis',
    items: [{ category: 'appliance', quantity: 1 }, { category: 'cartons', quantity: 6 }],
    hoursAgo: 3, payment: 'online', loadingHelp: true, stairs: 2,
    receiver: { name: 'Hoda Kamel', phone: '+201000000051' },
    notes: 'الدور الخامس، الأسانسير صغير، التلاجة تطلع بالسلم.',
    outcome: 'completed', stars: 5, tags: ['careful', 'on_time'], comment: 'Fast and careful with the fridge.',
  },
  {
    shipper: 'usr_shp_ahmed', driver: 'usr_drv_mahmoud', pickup: 'zn_nasr_city', dropoff: 'zn_maadi',
    items: [{ category: 'sofa', quantity: 1 }, { category: 'table', quantity: 1 }],
    hoursAgo: 22, payment: 'cod', loadingHelp: true, stairs: 0,
    receiver: { name: 'Nabil Sherif', phone: '+201000000052' },
    outcome: 'completed', stars: 4, tags: ['on_time'],
  },
  {
    shipper: 'usr_shp_cairokitchen', driver: 'usr_drv_tarek', pickup: 'zn_mohandessin', dropoff: 'zn_new_cairo',
    items: [{ category: 'stock', quantity: 40 }],
    hoursAgo: 48, payment: 'online', loadingHelp: true, stairs: 1,
    receiver: { name: 'Cairo Kitchen warehouse', phone: '+201000000054' },
    notes: 'بضاعة المحل للفرع الجديد، متكوّمة ومتغلفة.',
    outcome: 'completed', stars: 5, tags: ['careful', 'good_communication'], comment: 'Handled the stock well, nothing damaged.',
  },
  {
    shipper: 'usr_shp_mona', driver: 'usr_drv_tarek', pickup: 'zn_giza', dropoff: 'zn_6october',
    items: [{ category: 'washing_machine', quantity: 1 }, { category: 'boxes', quantity: 4 }],
    hoursAgo: 76, payment: 'cod', loadingHelp: false, stairs: 3,
    receiver: { name: 'Hoda Kamel', phone: '+201000000051' },
    outcome: 'completed', stars: 5, tags: ['careful'],
  },
  {
    shipper: 'usr_shp_cairokitchen', driver: 'usr_drv_youssef', pickup: 'zn_cairo_center', dropoff: 'zn_alexandria',
    items: [{ category: 'stock', quantity: 120 }],
    hoursAgo: 104, payment: 'online', loadingHelp: true, stairs: 0,
    receiver: { name: 'Alexandria depot', phone: '+201000000055' },
    notes: 'نقلة بين المحافظات، وفي رجوع متاح.',
    outcome: 'completed', stars: 4, tags: ['on_time'],
  },
  {
    shipper: 'usr_shp_ahmed', driver: 'usr_drv_mahmoud', pickup: 'zn_heliopolis', dropoff: 'zn_zamalek',
    items: [{ category: 'wardrobe', quantity: 1 }, { category: 'mattress', quantity: 1 }],
    hoursAgo: 140, payment: 'cod', loadingHelp: true, stairs: 1,
    receiver: { name: 'Nabil Sherif', phone: '+201000000052' },
    outcome: 'completed', stars: 3, tags: ['late'], comment: 'Arrived later than the window.', late: true,
  },
  {
    shipper: 'usr_shp_cairokitchen', driver: 'usr_drv_tarek', pickup: 'zn_nasr_city', dropoff: 'zn_new_cairo',
    items: [{ category: 'cartons', quantity: 30 }, { category: 'pallet', quantity: 1 }],
    hoursAgo: 175, payment: 'online', loadingHelp: true, stairs: 0,
    receiver: { name: 'Cairo Kitchen warehouse', phone: '+201000000054' },
    outcome: 'completed', stars: 5, tags: ['careful', 'on_time'],
  },
  {
    shipper: 'usr_shp_mona', driver: 'usr_drv_youssef', pickup: 'zn_cairo_center', dropoff: 'zn_borg_el_arab',
    items: [{ category: 'cement', quantity: 40 }],
    hoursAgo: 215, payment: 'cod', loadingHelp: true, stairs: 0,
    receiver: { name: 'Borg El Arab site office', phone: '+201000000053' },
    outcome: 'completed', stars: 4, tags: ['on_time'], late: true,
  },
  {
    shipper: 'usr_shp_ahmed', driver: 'usr_drv_mahmoud', pickup: 'zn_dokki', dropoff: 'zn_maadi',
    items: [{ category: 'tv', quantity: 1 }, { category: 'boxes', quantity: 3 }],
    hoursAgo: 260, payment: 'cod', loadingHelp: false, stairs: 0,
    receiver: { name: 'Nabil Sherif', phone: '+201000000052' },
    outcome: 'completed', stars: 5, tags: ['careful'],
  },
  {
    shipper: 'usr_shp_mona', driver: 'usr_drv_tarek', pickup: 'zn_sheikh_zayed', dropoff: 'zn_mohandessin',
    items: [{ category: 'mattress', quantity: 2 }, { category: 'cartons', quantity: 8 }],
    hoursAgo: 320, payment: 'online', loadingHelp: false, stairs: 2,
    receiver: { name: 'Hoda Kamel', phone: '+201000000051' },
    outcome: 'completed', stars: 2, tags: ['late', 'damaged'],
    comment: 'Mattress arrived with a torn corner and an hour late.',
    disputeReason: 'قيّم العميل النقلة نجمتين من خمسة: المرتبة وصلت متضررة في الطريق.',
  },
  {
    shipper: 'usr_shp_cairokitchen', driver: 'usr_drv_youssef', pickup: 'zn_new_cairo', dropoff: 'zn_alexandria',
    items: [{ category: 'stock', quantity: 200 }],
    hoursAgo: 410, payment: 'online', loadingHelp: true, stairs: 0,
    receiver: { name: 'Alexandria depot', phone: '+201000000055' },
    outcome: 'disputed', stars: 1, tags: ['damaged', 'late'],
    comment: 'Two crates arrived crushed. We are claiming for the stock.',
    disputeReason: 'البضاعة وصلت متضررة، والعميل فتح شكوى عند الاستلام.',
  },
  {
    shipper: 'usr_shp_ahmed', driver: 'usr_drv_mahmoud', pickup: 'zn_shubra', dropoff: 'zn_cairo_center',
    items: [{ category: 'furniture', quantity: 2 }],
    hoursAgo: 640, payment: 'cod', loadingHelp: false, stairs: 1,
    receiver: { name: 'Nabil Sherif', phone: '+201000000052' },
    outcome: 'cancelled',
  },
  // A payment from a previous month: the payments page filters by month and a
  // demo where every move happened this week can never show that it works.
  {
    shipper: 'usr_shp_mona', driver: 'usr_drv_mahmoud', pickup: 'zn_mohandessin', dropoff: 'zn_maadi',
    items: [{ category: 'appliance', quantity: 1 }],
    hoursAgo: 40 * 24, payment: 'online', loadingHelp: false, stairs: 0,
    receiver: { name: 'Hoda Kamel', phone: '+201000000051' },
    outcome: 'completed', stars: 4, tags: ['on_time'],
  },
];

export interface WaitingSpec {
  shipper: string;
  pickup: string;
  dropoff: string;
  items: EstimatorItem[];
  minutesAgo: number;
  receiver: { name: string; phone: string };
  notes: string;
}

export const WAITING: WaitingSpec = {
  shipper: 'usr_shp_mona',
  pickup: 'zn_nasr_city',
  dropoff: 'zn_maadi',
  items: [{ category: 'appliance', quantity: 1 }, { category: 'cartons', quantity: 4 }],
  minutesAgo: 40,
  receiver: { name: 'Hoda Kamel', phone: '+201000000051' },
  notes: 'الدور الثالث، مفيش أسانسير. كلمني قبل ما توصل.',
};
