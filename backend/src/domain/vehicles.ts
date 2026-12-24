/**
 * Vehicle classes. Ordered by capacity, never numeric code. V0 and V4 use provisional demo tariffs.
 * Names are the Egyptian market names (Arabic-first product), with the English
 * short label used in the English UI.
 */
export const VEHICLE_CODES = ['V0', 'V1', 'V4', 'V2', 'V3'] as const;
export type VehicleCode = (typeof VEHICLE_CODES)[number];
export type VehiclePhase = 'launch' | 'later';

export interface VehicleClass {
  code: VehicleCode;
  /** Egyptian market name, shown in the Arabic UI. */
  name: string;
  /** English label for the English UI. */
  nameEn: string;
  payloadKg: number;
  volumeM3: number;
  baseFare: number;
  perKm: number;
  minimum: number;
  /**
   * launch = bookable now; later = roadmap only (the client renders these disabled).
   * Every catalogue entry is live in the demo. Cold transport, heavy transport and full home moving are later phases
   * and are deliberately not vehicle classes.
   */
  phase: VehiclePhase;
  tagline: string;
  taglineAr: string;
}

export const VEHICLES: VehicleClass[] = [
  {
    code: 'V0',
    name: 'تروسيكل',
    nameEn: 'Cargo tricycle',
    payloadKg: 200,
    volumeM3: 0.75,
    baseFare: 65,
    perKm: 6,
    minimum: 130,
    phase: 'launch',
    tagline: 'Small boxes and parcels',
    taglineAr: 'كراتين وطلبات صغيرة',
  },
  {
    code: 'V1',
    name: 'ربع نقل',
    nameEn: 'Light',
    payloadKg: 750,
    volumeM3: 3,
    baseFare: 120,
    perKm: 9.5,
    minimum: 250,
    phase: 'launch',
    tagline: 'Fridge, sofa, one room of furniture',
    taglineAr: 'تلاجة، كنبة، أوضة عفش',
  },
  {
    code: 'V4',
    name: 'دبابة',
    nameEn: 'Dabbaba pickup',
    payloadKg: 1000,
    volumeM3: 4,
    baseFare: 150,
    perKm: 11,
    minimum: 300,
    phase: 'launch',
    tagline: 'Shop supplies and mid-size loads',
    taglineAr: 'بضاعة محلات وحمولات متوسطة',
  },
  {
    code: 'V2',
    name: 'نص نقل',
    nameEn: 'Medium',
    payloadKg: 1200,
    volumeM3: 9,
    baseFare: 180,
    perKm: 12,
    minimum: 350,
    phase: 'launch',
    tagline: 'Shop stock and small commercial loads',
    taglineAr: 'بضاعة محل وحمولات تجارية صغيرة',
  },
  {
    code: 'V3',
    name: 'جامبو',
    nameEn: 'Jumbo',
    payloadKg: 2500,
    volumeM3: 18,
    baseFare: 280,
    perKm: 16,
    minimum: 550,
    phase: 'launch',
    tagline: 'The biggest light-freight load',
    taglineAr: 'أكبر حمولة في النقل الخفيف',
  },
];

export function getVehicle(code: string): VehicleClass {
  const v = VEHICLES.find((x) => x.code === code);
  if (!v) throw new Error(`Unknown vehicle class: ${code}`);
  return v;
}

/** Classes larger than the given one, smallest first. */
export function largerClasses(code: VehicleCode): VehicleClass[] {
  const idx = VEHICLES.findIndex((v) => v.code === code);
  return VEHICLES.slice(idx + 1);
}
