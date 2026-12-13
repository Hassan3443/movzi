/**
 * Vehicle classes. Codes, payloads, volumes and prices come from SPEC.md §4.
 * Names are the Egyptian market names (Arabic-first product), with the English
 * short label used in the English UI.
 */
export type VehicleCode = 'V1' | 'V2' | 'V3';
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
   * Every v1 class is launch: Light and Medium carry the product, Jumbo covers the
   * big load. Cold transport, heavy transport and full home moving are later phases
   * and are deliberately not vehicle classes.
   */
  phase: VehiclePhase;
  tagline: string;
  taglineAr: string;
}

export const VEHICLES: VehicleClass[] = [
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
