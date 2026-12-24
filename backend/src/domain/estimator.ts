/**
 * Photo-to-quote estimator (SPEC §3, P0).
 *
 * Deterministic rules over item categories, quantities and declared dimensions. It
 * is deliberately behind one function (`estimate`) so a vision model can replace it:
 * implement the `Estimator` type, hand it to `setEstimator`, and the quote route keeps
 * working unchanged. The photo is evidence, not an input to the rules yet.
 */
import { VEHICLES, getVehicle, type VehicleCode } from './vehicles.js';

export interface EstimatorItem {
  category: string;
  quantity: number;
  lengthCm?: number;
  widthCm?: number;
  heightCm?: number;
  weightKg?: number;
}

export interface EstimatorInput {
  items: EstimatorItem[];
  photoIds?: string[];
  /**
   * What the person said the load weighs and measures. The rules below are a
   * starting point, not a verdict: a company that knows its own cargo overrides
   * them, and the vehicle and the price follow the declared figures.
   */
  declaredVolumeM3?: number;
  declaredWeightKg?: number;
}

export interface ItemEstimate {
  category: string;
  label: string;
  labelAr: string;
  quantity: number;
  volumeM3: number;
  weightKg: number;
  dimensionsDeclared: boolean;
}

export interface Estimate {
  vehicleCode: VehicleCode;
  vehicleName: string;
  vehicleNameEn: string;
  volumeM3: number;
  weightKg: number;
  overflow: boolean;
  reason: string;
  reasonAr: string;
  notes: string[];
  items: ItemEstimate[];
}

export type Estimator = (input: EstimatorInput) => Estimate;

interface CategoryRule {
  label: string;
  labelAr: string;
  volumeM3: number;
  weightKg: number;
}

const RULES: Record<string, CategoryRule> = {
  furniture: { label: 'furniture item', labelAr: 'قطعة عفش', volumeM3: 0.9, weightKg: 60 },
  appliance: { label: 'appliance', labelAr: 'جهاز', volumeM3: 0.8, weightKg: 85 },
  cartons: { label: 'carton', labelAr: 'كرتونة', volumeM3: 0.09, weightKg: 12 },
  stock: { label: 'stock unit', labelAr: 'وحدة بضاعة', volumeM3: 0.12, weightKg: 15 },
  electronics: { label: 'electronics item', labelAr: 'جهاز إلكتروني', volumeM3: 0.05, weightKg: 8 },
  mattress: { label: 'mattress', labelAr: 'مرتبة', volumeM3: 0.4, weightKg: 30 },
  building_materials: { label: 'building material unit', labelAr: 'وحدة مواد بناء', volumeM3: 0.15, weightKg: 50 },
  other: { label: 'item', labelAr: 'قطعة', volumeM3: 0.2, weightKg: 20 },
};

/** Everyday words a shipper types, mapped to the pricing rules. */
const ALIASES: Record<string, { category: string; label: string; labelAr: string }> = {
  sofa: { category: 'furniture', label: 'sofa', labelAr: 'كنبة' },
  couch: { category: 'furniture', label: 'sofa', labelAr: 'كنبة' },
  wardrobe: { category: 'furniture', label: 'wardrobe', labelAr: 'دولاب' },
  bed: { category: 'furniture', label: 'bed', labelAr: 'سرير' },
  table: { category: 'furniture', label: 'table', labelAr: 'ترابيزة' },
  chair: { category: 'furniture', label: 'chair', labelAr: 'كرسي' },
  desk: { category: 'furniture', label: 'desk', labelAr: 'مكتب' },
  fridge: { category: 'appliance', label: 'fridge', labelAr: 'تلاجة' },
  refrigerator: { category: 'appliance', label: 'fridge', labelAr: 'تلاجة' },
  washer: { category: 'appliance', label: 'washing machine', labelAr: 'غسالة' },
  washing_machine: { category: 'appliance', label: 'washing machine', labelAr: 'غسالة' },
  oven: { category: 'appliance', label: 'oven', labelAr: 'بوتاجاز' },
  ac: { category: 'appliance', label: 'air conditioner', labelAr: 'تكييف' },
  box: { category: 'cartons', label: 'carton', labelAr: 'كرتونة' },
  carton: { category: 'cartons', label: 'carton', labelAr: 'كرتونة' },
  boxes: { category: 'cartons', label: 'carton', labelAr: 'كرتونة' },
  pallet: { category: 'stock', label: 'pallet', labelAr: 'طبليّة' },
  inventory: { category: 'stock', label: 'stock unit', labelAr: 'وحدة بضاعة' },
  goods: { category: 'stock', label: 'stock unit', labelAr: 'وحدة بضاعة' },
  tv: { category: 'electronics', label: 'TV', labelAr: 'تليفزيون' },
  cement: { category: 'building_materials', label: 'cement bag', labelAr: 'شيكارة أسمنت' },
  tiles: { category: 'building_materials', label: 'tile box', labelAr: 'كرتونة سيراميك' },
};

function resolve(category: string): { rule: CategoryRule; label: string; labelAr: string; known: boolean } {
  const key = category.trim().toLowerCase().replace(/\s+/g, '_');
  const alias = ALIASES[key];
  if (alias) {
    return { rule: RULES[alias.category], label: alias.label, labelAr: alias.labelAr, known: true };
  }
  const direct = RULES[key];
  if (direct) return { rule: direct, label: direct.label, labelAr: direct.labelAr, known: true };
  return { rule: RULES.other, label: category.trim() || 'item', labelAr: 'قطعة', known: false };
}

const round2 = (n: number) => Math.round(n * 100) / 100;

function plural(label: string, qty: number): string {
  if (qty === 1) return label;
  return label.endsWith('s') ? label : `${label}s`;
}

export function estimateWithRules(input: EstimatorInput): Estimate {
  const notes: string[] = [];
  const items: ItemEstimate[] = [];
  let unknownSize = false;
  let volumeM3 = 0;
  let weightKg = 0;

  for (const item of input.items) {
    const quantity = Math.max(1, Math.floor(item.quantity || 1));
    const { rule, label, labelAr, known } = resolve(item.category);
    const dimsDeclared = Boolean(item.lengthCm && item.widthCm && item.heightCm);
    const unitVolume = dimsDeclared
      ? (item.lengthCm! * item.widthCm! * item.heightCm!) / 1_000_000
      : rule.volumeM3;
    const unitWeight = item.weightKg && item.weightKg > 0 ? item.weightKg : rule.weightKg;
    const itemVolume = unitVolume * quantity;
    const itemWeight = unitWeight * quantity;

    volumeM3 += itemVolume;
    weightKg += itemWeight;
    items.push({
      category: item.category,
      label: quantity > 1 ? plural(label, quantity) : label,
      labelAr,
      quantity,
      volumeM3: round2(itemVolume),
      weightKg: round2(itemWeight),
      dimensionsDeclared: dimsDeclared,
    });

    if (!known) {
      if (!dimsDeclared && !input.declaredVolumeM3) unknownSize = true;
      notes.push(
        `Category "${item.category}" is not in the catalogue; estimated as general cargo (${rule.volumeM3} m³, ${rule.weightKg} kg per unit).`,
      );
    } else if (!dimsDeclared) {
      notes.push(
        `${plural(label, quantity)}: dimensions not declared, using the ${labelAr} default of ${rule.volumeM3} m³ and ${rule.weightKg} kg per unit.`,
      );
    }
  }

  volumeM3 = round2(volumeM3);
  weightKg = round2(weightKg);

  if (input.declaredVolumeM3 && input.declaredVolumeM3 > 0) {
    notes.push(
      `Volume declared as ${round2(input.declaredVolumeM3)} m³ instead of the estimated ${volumeM3} m³.`,
    );
    volumeM3 = round2(input.declaredVolumeM3);
  }
  if (input.declaredWeightKg && input.declaredWeightKg > 0) {
    notes.push(
      `Weight declared as ${round2(input.declaredWeightKg)} kg instead of the estimated ${weightKg} kg.`,
    );
    weightKg = round2(input.declaredWeightKg);
  }

  // An unknown item (for example a piano) has a small placeholder volume.
  // Keep the old light-truck floor until the customer supplies its size.
  const fitting = VEHICLES.find((v) =>
    !(unknownSize && v.code === 'V0') && volumeM3 <= v.volumeM3 && weightKg <= v.payloadKg,
  );
  const largest = VEHICLES[VEHICLES.length - 1];
  const chosen = fitting ?? largest;
  const overflow = !fitting;

  const parts = items.map((i) => `${i.quantity} × ${i.label}`);
  const partsAr = items.map((i) => `${i.quantity} × ${i.labelAr}`);
  const load = parts.length ? parts.join(', ') : 'the described load';
  const loadAr = partsAr.length ? partsAr.join('، ') : 'الحمولة الموصوفة';
  const v = getVehicle(chosen.code);

  let reason: string;
  let reasonAr: string;
  if (overflow) {
    reason =
      `${load} comes to about ${volumeM3} m³ and ${weightKg} kg — above ${v.name} (${v.nameEn}), ` +
      `the largest class at ${v.volumeM3} m³ and ${v.payloadKg} kg. Quoted at the largest class with a note: ` +
      `this load needs more than one vehicle or a split shipment.`;
    reasonAr =
      `${loadAr} بحجم حوالي ${volumeM3} م³ ووزن ${weightKg} كجم — أكبر من ${v.name} ` +
      `(${v.volumeM3} م³ / ${v.payloadKg} كجم)، أكبر فئة متاحة. تم التسعير على أكبر فئة: الحمولة تحتاج أكتر من عربية أو تقسيم.`;
    notes.push('Load exceeds the largest vehicle class; the quote is for one Jumbo and the job needs a split.');
  } else {
    reason =
      `${load} comes to about ${volumeM3} m³ and ${weightKg} kg. That fits ${v.name} (${v.nameEn}) — ` +
      `${v.volumeM3} m³ and ${v.payloadKg} kg payload.`;
    reasonAr =
      `${loadAr} بحجم حوالي ${volumeM3} م³ ووزن ${weightKg} كجم. يناسب ${v.name} — ${v.volumeM3} م³ وحمولة ${v.payloadKg} كجم.`;
  }

  return {
    vehicleCode: chosen.code,
    vehicleName: v.name,
    vehicleNameEn: v.nameEn,
    volumeM3,
    weightKg,
    overflow,
    reason,
    reasonAr,
    notes,
    items,
  };
}

let activeEstimator: Estimator = estimateWithRules;

/** Swap in a vision model later without touching the quote route. */
export function setEstimator(next: Estimator): void {
  activeEstimator = next;
}

export function resetEstimator(): void {
  activeEstimator = estimateWithRules;
}

export const estimate: Estimator = (input) => activeEstimator(input);
