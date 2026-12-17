export interface Zone {
  id: string;
  name: string;
  nameAr: string;
  /** A real street in the zone, so seeded addresses read like addresses and not like
   *  the zone name twice. */
  streetAr: string;
  city: string;
  lat: number;
  lng: number;
}

/** 14 zones of Greater Cairo and Alexandria (SPEC §4: a small built-in table). */
export const ZONES: Zone[] = [
  { id: 'zn_cairo_center', name: 'Cairo Center', nameAr: 'وسط البلد', streetAr: 'شارع طلعت حرب', city: 'Cairo', lat: 30.0444, lng: 31.2357 },
  { id: 'zn_zamalek', name: 'Zamalek', nameAr: 'الزمالك', streetAr: 'شارع 26 يوليو', city: 'Cairo', lat: 30.06, lng: 31.22 },
  { id: 'zn_heliopolis', name: 'Heliopolis', nameAr: 'مصر الجديدة', streetAr: 'شارع الحجاز', city: 'Cairo', lat: 30.09, lng: 31.32 },
  { id: 'zn_nasr_city', name: 'Nasr City', nameAr: 'مدينة نصر', streetAr: 'شارع عباس العقاد', city: 'Cairo', lat: 30.06, lng: 31.34 },
  { id: 'zn_maadi', name: 'Maadi', nameAr: 'المعادي', streetAr: 'شارع 9', city: 'Cairo', lat: 29.96, lng: 31.26 },
  { id: 'zn_dokki', name: 'Dokki', nameAr: 'الدقي', streetAr: 'شارع التحرير', city: 'Giza', lat: 30.04, lng: 31.21 },
  { id: 'zn_mohandessin', name: 'Mohandessin', nameAr: 'المهندسين', streetAr: 'شارع جامعة الدول العربية', city: 'Giza', lat: 30.056, lng: 31.2 },
  { id: 'zn_shubra', name: 'Shubra', nameAr: 'شبرا', streetAr: 'شارع شبرا', city: 'Cairo', lat: 30.11, lng: 31.24 },
  { id: 'zn_new_cairo', name: 'New Cairo', nameAr: 'القاهرة الجديدة', streetAr: 'شارع التسعين الشمالي', city: 'Cairo', lat: 30.03, lng: 31.47 },
  { id: 'zn_6october', name: '6th of October', nameAr: '٦ أكتوبر', streetAr: 'شارع الجيش', city: 'Giza', lat: 29.93, lng: 30.92 },
  { id: 'zn_sheikh_zayed', name: 'Sheikh Zayed', nameAr: 'الشيخ زايد', streetAr: 'شارع النزهة', city: 'Giza', lat: 30.01, lng: 30.97 },
  { id: 'zn_giza', name: 'Giza', nameAr: 'الجيزة', streetAr: 'شارع مراد', city: 'Giza', lat: 30.013, lng: 31.208 },
  { id: 'zn_alexandria', name: 'Alexandria', nameAr: 'الإسكندرية', streetAr: 'شارع سعد زغلول', city: 'Alexandria', lat: 31.2, lng: 29.918 },
  { id: 'zn_borg_el_arab', name: 'Borg El Arab', nameAr: 'برج العرب', streetAr: 'شارع الإسكندرية المطار', city: 'Alexandria', lat: 30.92, lng: 29.55 },
];

/**
 * Road distance table in km for the pairs that matter commercially. Any pair not
 * listed here falls back to haversine × 1.28 (see distance.ts).
 */
export const ZONE_DISTANCES: [string, string, number][] = [
  ['zn_cairo_center', 'zn_zamalek', 4],
  ['zn_cairo_center', 'zn_heliopolis', 15],
  ['zn_cairo_center', 'zn_nasr_city', 16],
  ['zn_cairo_center', 'zn_maadi', 13],
  ['zn_cairo_center', 'zn_dokki', 6],
  ['zn_cairo_center', 'zn_mohandessin', 7],
  ['zn_cairo_center', 'zn_shubra', 8],
  ['zn_cairo_center', 'zn_new_cairo', 30],
  ['zn_cairo_center', 'zn_6october', 33],
  ['zn_cairo_center', 'zn_sheikh_zayed', 29],
  ['zn_cairo_center', 'zn_giza', 9],
  ['zn_cairo_center', 'zn_alexandria', 218],
  ['zn_cairo_center', 'zn_borg_el_arab', 240],
  ['zn_zamalek', 'zn_heliopolis', 14],
  ['zn_zamalek', 'zn_nasr_city', 16],
  ['zn_zamalek', 'zn_maadi', 14],
  ['zn_zamalek', 'zn_dokki', 3],
  ['zn_zamalek', 'zn_mohandessin', 4],
  ['zn_zamalek', 'zn_shubra', 9],
  ['zn_zamalek', 'zn_new_cairo', 31],
  ['zn_zamalek', 'zn_6october', 34],
  ['zn_zamalek', 'zn_sheikh_zayed', 30],
  ['zn_zamalek', 'zn_giza', 8],
  ['zn_zamalek', 'zn_alexandria', 220],
  ['zn_zamalek', 'zn_borg_el_arab', 242],
  ['zn_heliopolis', 'zn_nasr_city', 7],
  ['zn_heliopolis', 'zn_maadi', 22],
  ['zn_heliopolis', 'zn_dokki', 15],
  ['zn_heliopolis', 'zn_mohandessin', 16],
  ['zn_heliopolis', 'zn_shubra', 14],
  ['zn_heliopolis', 'zn_new_cairo', 22],
  ['zn_heliopolis', 'zn_6october', 42],
  ['zn_heliopolis', 'zn_sheikh_zayed', 38],
  ['zn_heliopolis', 'zn_giza', 19],
  ['zn_heliopolis', 'zn_alexandria', 212],
  ['zn_heliopolis', 'zn_borg_el_arab', 235],
  ['zn_nasr_city', 'zn_maadi', 24],
  ['zn_nasr_city', 'zn_dokki', 17],
  ['zn_nasr_city', 'zn_mohandessin', 18],
  ['zn_nasr_city', 'zn_shubra', 16],
  ['zn_nasr_city', 'zn_new_cairo', 24],
  ['zn_nasr_city', 'zn_6october', 44],
  ['zn_nasr_city', 'zn_sheikh_zayed', 40],
  ['zn_nasr_city', 'zn_giza', 21],
  ['zn_nasr_city', 'zn_alexandria', 210],
  ['zn_nasr_city', 'zn_borg_el_arab', 232],
  ['zn_maadi', 'zn_dokki', 13],
  ['zn_maadi', 'zn_mohandessin', 14],
  ['zn_maadi', 'zn_shubra', 21],
  ['zn_maadi', 'zn_new_cairo', 42],
  ['zn_maadi', 'zn_6october', 34],
  ['zn_maadi', 'zn_sheikh_zayed', 31],
  ['zn_maadi', 'zn_giza', 11],
  ['zn_maadi', 'zn_alexandria', 225],
  ['zn_maadi', 'zn_borg_el_arab', 245],
  ['zn_dokki', 'zn_mohandessin', 2],
  ['zn_dokki', 'zn_shubra', 11],
  ['zn_dokki', 'zn_new_cairo', 33],
  ['zn_dokki', 'zn_6october', 27],
  ['zn_dokki', 'zn_sheikh_zayed', 23],
  ['zn_dokki', 'zn_giza', 5],
  ['zn_dokki', 'zn_alexandria', 219],
  ['zn_dokki', 'zn_borg_el_arab', 241],
  ['zn_mohandessin', 'zn_shubra', 12],
  ['zn_mohandessin', 'zn_new_cairo', 34],
  ['zn_mohandessin', 'zn_6october', 26],
  ['zn_mohandessin', 'zn_sheikh_zayed', 22],
  ['zn_mohandessin', 'zn_giza', 6],
  ['zn_mohandessin', 'zn_alexandria', 220],
  ['zn_mohandessin', 'zn_borg_el_arab', 242],
  ['zn_shubra', 'zn_new_cairo', 36],
  ['zn_shubra', 'zn_6october', 34],
  ['zn_shubra', 'zn_sheikh_zayed', 30],
  ['zn_shubra', 'zn_giza', 14],
  ['zn_shubra', 'zn_alexandria', 205],
  ['zn_shubra', 'zn_borg_el_arab', 228],
  ['zn_new_cairo', 'zn_6october', 55],
  ['zn_new_cairo', 'zn_sheikh_zayed', 51],
  ['zn_new_cairo', 'zn_giza', 40],
  ['zn_new_cairo', 'zn_alexandria', 230],
  ['zn_new_cairo', 'zn_borg_el_arab', 250],
  ['zn_6october', 'zn_sheikh_zayed', 8],
  ['zn_6october', 'zn_giza', 24],
  ['zn_6october', 'zn_alexandria', 245],
  ['zn_6october', 'zn_borg_el_arab', 265],
  ['zn_sheikh_zayed', 'zn_giza', 20],
  ['zn_sheikh_zayed', 'zn_alexandria', 240],
  ['zn_sheikh_zayed', 'zn_borg_el_arab', 260],
  ['zn_giza', 'zn_alexandria', 221],
  ['zn_giza', 'zn_borg_el_arab', 243],
  ['zn_alexandria', 'zn_borg_el_arab', 48],
];

export function findZone(id: string): Zone | undefined {
  return ZONES.find((z) => z.id === id);
}

export function zoneLabel(z: Zone): string {
  return z.name;
}
