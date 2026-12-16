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
  vehicle: 'V1' | 'V2' | 'V3';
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
  outcome: 'completed' | 'cancelled' | 'disputed';
  stars?: number;
  comment?: string;
  tags?: string[];
  late?: boolean;
  disputeReason?: string;
}

export const JOB_SPECS: JobSpec[] = [
  {
    shipper: 'usr_shp_mona', driver: 'usr_drv_mahmoud', pickup: 'zn_nasr_city', dropoff: 'zn_heliopolis',
    items: [{ category: 'appliance', quantity: 1 }, { category: 'cartons', quantity: 6 }],
    hoursAgo: 3, payment: 'online', loadingHelp: true, stairs: 2,
    receiver: { name: 'Mona Hassan', phone: '+201000000010' },
    notes: 'Fifth floor, the lift is small — the fridge goes up the stairs.',
    outcome: 'completed', stars: 5, tags: ['careful', 'on_time'], comment: 'Fast and careful with the fridge.',
  },
  {
    shipper: 'usr_shp_ahmed', driver: 'usr_drv_mahmoud', pickup: 'zn_nasr_city', dropoff: 'zn_maadi',
    items: [{ category: 'sofa', quantity: 1 }, { category: 'table', quantity: 1 }],
    hoursAgo: 22, payment: 'cod', loadingHelp: true, stairs: 0,
    receiver: { name: 'Ahmed Sherif', phone: '+201000000011' },
    outcome: 'completed', stars: 4, tags: ['on_time'],
  },
  {
    shipper: 'usr_shp_cairokitchen', driver: 'usr_drv_tarek', pickup: 'zn_mohandessin', dropoff: 'zn_new_cairo',
    items: [{ category: 'stock', quantity: 40 }],
    hoursAgo: 48, payment: 'online', loadingHelp: true, stairs: 1,
    receiver: { name: 'Cairo Kitchen warehouse', phone: '+201000000012' },
    notes: 'Shop stock for the new branch, stacked and shrink-wrapped.',
    outcome: 'completed', stars: 5, tags: ['careful', 'good_communication'], comment: 'Handled the stock well, nothing damaged.',
  },
  {
    shipper: 'usr_shp_mona', driver: 'usr_drv_tarek', pickup: 'zn_giza', dropoff: 'zn_6october',
    items: [{ category: 'washing_machine', quantity: 1 }, { category: 'boxes', quantity: 4 }],
    hoursAgo: 76, payment: 'cod', loadingHelp: false, stairs: 3,
    receiver: { name: 'Mona Hassan', phone: '+201000000010' },
    outcome: 'completed', stars: 5, tags: ['careful'],
  },
  {
    shipper: 'usr_shp_cairokitchen', driver: 'usr_drv_youssef', pickup: 'zn_cairo_center', dropoff: 'zn_alexandria',
    items: [{ category: 'stock', quantity: 120 }],
    hoursAgo: 104, payment: 'online', loadingHelp: true, stairs: 0,
    receiver: { name: 'Alexandria depot', phone: '+201000000012' },
    notes: 'Inter-city run; backhaul available on the return.',
    outcome: 'completed', stars: 4, tags: ['on_time'],
  },
  {
    shipper: 'usr_shp_ahmed', driver: 'usr_drv_mahmoud', pickup: 'zn_heliopolis', dropoff: 'zn_zamalek',
    items: [{ category: 'wardrobe', quantity: 1 }, { category: 'mattress', quantity: 1 }],
    hoursAgo: 140, payment: 'cod', loadingHelp: true, stairs: 1,
    receiver: { name: 'Ahmed Sherif', phone: '+201000000011' },
    outcome: 'completed', stars: 3, tags: ['late'], comment: 'Arrived later than the window.', late: true,
  },
  {
    shipper: 'usr_shp_cairokitchen', driver: 'usr_drv_tarek', pickup: 'zn_nasr_city', dropoff: 'zn_new_cairo',
    items: [{ category: 'cartons', quantity: 30 }, { category: 'pallet', quantity: 1 }],
    hoursAgo: 175, payment: 'online', loadingHelp: true, stairs: 0,
    receiver: { name: 'Cairo Kitchen warehouse', phone: '+201000000012' },
    outcome: 'completed', stars: 5, tags: ['careful', 'on_time'],
  },
  {
    shipper: 'usr_shp_mona', driver: 'usr_drv_youssef', pickup: 'zn_cairo_center', dropoff: 'zn_borg_el_arab',
    items: [{ category: 'cement', quantity: 40 }],
    hoursAgo: 215, payment: 'cod', loadingHelp: true, stairs: 0,
    receiver: { name: 'Borg El Arab site office', phone: '+201000000010' },
    outcome: 'completed', stars: 4, tags: ['on_time'], late: true,
  },
  {
    shipper: 'usr_shp_ahmed', driver: 'usr_drv_mahmoud', pickup: 'zn_dokki', dropoff: 'zn_maadi',
    items: [{ category: 'tv', quantity: 1 }, { category: 'boxes', quantity: 3 }],
    hoursAgo: 260, payment: 'cod', loadingHelp: false, stairs: 0,
    receiver: { name: 'Ahmed Sherif', phone: '+201000000011' },
    outcome: 'completed', stars: 5, tags: ['careful'],
  },
  {
    shipper: 'usr_shp_mona', driver: 'usr_drv_tarek', pickup: 'zn_sheikh_zayed', dropoff: 'zn_mohandessin',
    items: [{ category: 'mattress', quantity: 2 }, { category: 'cartons', quantity: 8 }],
    hoursAgo: 320, payment: 'online', loadingHelp: false, stairs: 2,
    receiver: { name: 'Mona Hassan', phone: '+201000000010' },
    outcome: 'completed', stars: 2, tags: ['late', 'damaged'],
    comment: 'Mattress arrived with a torn corner and an hour late.',
    disputeReason: 'Rated 2/5 by the shipper: mattress damaged in transit.',
  },
  {
    shipper: 'usr_shp_cairokitchen', driver: 'usr_drv_youssef', pickup: 'zn_new_cairo', dropoff: 'zn_alexandria',
    items: [{ category: 'stock', quantity: 200 }],
    hoursAgo: 410, payment: 'online', loadingHelp: true, stairs: 0,
    receiver: { name: 'Alexandria depot', phone: '+201000000012' },
    outcome: 'disputed', stars: 1, tags: ['damaged', 'late'],
    comment: 'Two crates arrived crushed. We are claiming for the stock.',
    disputeReason: 'Cargo damaged on arrival; the B2B shipper opened a dispute.',
  },
  {
    shipper: 'usr_shp_ahmed', driver: 'usr_drv_mahmoud', pickup: 'zn_shubra', dropoff: 'zn_cairo_center',
    items: [{ category: 'furniture', quantity: 2 }],
    hoursAgo: 640, payment: 'cod', loadingHelp: false, stairs: 1,
    receiver: { name: 'Ahmed Sherif', phone: '+201000000011' },
    outcome: 'cancelled',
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
  receiver: { name: 'Mona Hassan', phone: '+201000000010' },
  notes: 'Waiting for a driver. Third floor, no lift.',
};
