import { getVehicle, largerClasses, type VehicleClass, type VehicleCode } from './vehicles.js';

export const LOADING_HELP_FEE = 100;
export const STAIRS_FEE_PER_FLOOR = 40;
export const WAITING_FEE_PER_15_MIN = 25;
export const WAITING_GRACE_MINUTES = 30;
export const RETURN_LEG_MULTIPLIER = 0.6;
export const COMMISSION_RATE = 0.15;

export interface LineItem {
  label: string;
  labelAr: string;
  amount: number;
}

export interface PriceInput {
  vehicleCode: VehicleCode;
  distanceKm: number;
  needsLoadingHelp?: boolean;
  stairsFloors?: number;
  waitingMinutes?: number;
}

export interface PriceBreakdown {
  lineItems: LineItem[];
  subtotal: number;
  total: number;
  commission: number;
  driverPayout: number;
  minimumApplied: boolean;
  minimumAdjustment: number;
}

export function waitingFee(waitingMinutes: number): number {
  const chargeable = Math.max(0, waitingMinutes - WAITING_GRACE_MINUTES);
  return Math.ceil(chargeable / 15) * WAITING_FEE_PER_15_MIN;
}

export function stairsFee(floors: number): number {
  // "stairs per floor 40 EGP after the first": ground floor and the first flight are free.
  return Math.max(0, Math.floor(floors) - 1) * STAIRS_FEE_PER_FLOOR;
}

/** Return-leg price: the same distance at the discounted multiplier, no base fare. */
export function returnLegPrice(vehicleCode: VehicleCode, distanceKm: number): number {
  const v = getVehicle(vehicleCode);
  return Math.round(v.perKm * distanceKm * RETURN_LEG_MULTIPLIER);
}

/**
 * Price = base + per_km × distance + extras, floored at the class minimum (SPEC §4).
 * Every component is returned as a line item so the quote explains itself.
 */
export function priceJob(input: PriceInput): PriceBreakdown {
  const v: VehicleClass = getVehicle(input.vehicleCode);
  const distanceKm = Math.round(input.distanceKm * 10) / 10;
  const lineItems: LineItem[] = [];

  lineItems.push({
    label: `Base fare — ${v.nameEn} (${v.code})`,
    labelAr: `أجرة أساسية — ${v.name} (${v.code})`,
    amount: v.baseFare,
  });

  const distanceAmount = Math.round(v.perKm * distanceKm);
  lineItems.push({
    // The row already is the distance line: «مسافة» carried nothing and cost a
    // wrapped line at 320.
    label: `${distanceKm} km × ${v.perKm} EGP/km`,
    labelAr: `${distanceKm} كم × ${v.perKm} ج.م/كم`,
    amount: distanceAmount,
  });

  if (input.needsLoadingHelp) {
    lineItems.push({ label: 'Loading help', labelAr: 'مساعد تحميل', amount: LOADING_HELP_FEE });
  }

  const floors = Math.max(0, Math.floor(input.stairsFloors ?? 0));
  if (floors > 1) {
    lineItems.push({
      label: `Stairs — ${floors - 1} floor${floors - 1 > 1 ? 's' : ''} above the first`,
      labelAr: `سلالم — ${floors - 1} دور بعد الأول`,
      amount: stairsFee(floors),
    });
  }

  if (input.waitingMinutes && input.waitingMinutes > WAITING_GRACE_MINUTES) {
    const billable = Math.ceil((input.waitingMinutes - WAITING_GRACE_MINUTES) / 15);
    lineItems.push({
      label: `Waiting — ${billable} × 15 min after the first 30`,
      labelAr: `انتظار — ${billable} × ١٥ دقيقة بعد أول ٣٠`,
      amount: waitingFee(input.waitingMinutes),
    });
  }

  const subtotal = lineItems.reduce((sum, li) => sum + li.amount, 0);
  const minimumApplied = subtotal < v.minimum;
  const total = Math.max(subtotal, v.minimum);
  const minimumAdjustment = total - subtotal;

  if (minimumApplied) {
    lineItems.push({
      label: `Minimum fare adjustment (${v.minimum} EGP minimum)`,
      labelAr: `تعديل الحد الأدنى (${v.minimum} ج.م)`,
      amount: minimumAdjustment,
    });
  }

  const commission = Math.round(total * COMMISSION_RATE);
  return {
    lineItems,
    subtotal,
    total,
    commission,
    driverPayout: total - commission,
    minimumApplied,
    minimumAdjustment,
  };
}

/**
 * A return-leg job: the same corridor at the 0.6 multiplier, no base fare and no
 * minimum, because the vehicle is already going back empty. Extras still apply.
 */
export function priceReturnLeg(input: {
  vehicleCode: VehicleCode;
  distanceKm: number;
  needsLoadingHelp?: boolean;
  stairsFloors?: number;
}): PriceBreakdown {
  const v = getVehicle(input.vehicleCode);
  const distanceKm = Math.round(input.distanceKm * 10) / 10;
  const lineItems: LineItem[] = [
    {
      label: `Return leg ${distanceKm} km × ${v.perKm} EGP/km × ${RETURN_LEG_MULTIPLIER}`,
      labelAr: `رحلة العودة ${distanceKm} كم × ${v.perKm} ج.م/كم × ${RETURN_LEG_MULTIPLIER}`,
      amount: Math.round(v.perKm * distanceKm * RETURN_LEG_MULTIPLIER),
    },
  ];
  if (input.needsLoadingHelp) {
    lineItems.push({ label: 'Loading help', labelAr: 'مساعد تحميل', amount: LOADING_HELP_FEE });
  }
  const floors = Math.max(0, Math.floor(input.stairsFloors ?? 0));
  if (floors > 1) {
    lineItems.push({
      label: `Stairs — ${floors - 1} floor${floors - 1 > 1 ? 's' : ''} above the first`,
      labelAr: `سلالم — ${floors - 1} دور بعد الأول`,
      amount: stairsFee(floors),
    });
  }
  const total = lineItems.reduce((sum, li) => sum + li.amount, 0);
  const commission = Math.round(total * COMMISSION_RATE);
  return {
    lineItems,
    subtotal: total,
    total,
    commission,
    driverPayout: total - commission,
    minimumApplied: false,
    minimumAdjustment: 0,
  };
}

export interface Alternative {
  vehicleCode: VehicleCode;
  name: string;
  nameEn: string;
  total: number;
  driverPayout: number;
  reason: string;
}

/** The next classes up, priced for the same job, so the shipper can choose. */
export function alternativesFor(input: PriceInput): Alternative[] {
  return largerClasses(input.vehicleCode).map((v) => {
    const p = priceJob({ ...input, vehicleCode: v.code });
    return {
      vehicleCode: v.code,
      name: v.name,
      nameEn: v.nameEn,
      total: p.total,
      driverPayout: p.driverPayout,
      reason: `More room: ${v.volumeM3} m³ and ${v.payloadKg} kg payload`,
    };
  });
}

export interface ReturnLeg {
  available: boolean;
  priceFrom?: number;
  note?: string;
}

/** Inter-city jobs carry a discounted return leg on the same corridor (SPEC §3 P0). */
export function returnLegFor(
  vehicleCode: VehicleCode,
  distanceKm: number,
  pickupCity: string,
  dropoffCity: string,
): ReturnLeg {
  if (pickupCity === dropoffCity) {
    return {
      available: false,
      note: 'Return leg applies to inter-city jobs only.',
    };
  }
  return {
    available: true,
    priceFrom: returnLegPrice(vehicleCode, distanceKm),
    note: `Backhaul on the ${dropoffCity} → ${pickupCity} corridor at ${RETURN_LEG_MULTIPLIER}× the per-km rate.`,
  };
}
