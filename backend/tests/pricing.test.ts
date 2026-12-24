import { describe, expect, it } from 'vitest';
import {
  LOADING_HELP_FEE,
  RETURN_LEG_MULTIPLIER,
  STAIRS_FEE_PER_FLOOR,
  alternativesFor,
  priceJob,
  returnLegFor,
  returnLegPrice,
  stairsFee,
  waitingFee,
} from '../src/domain/pricing.js';
import { getVehicle, VEHICLES } from '../src/domain/vehicles.js';

describe('pricing engine', () => {
  it('prices the original three classes from the SPEC tariff', () => {
    // V1: 120 + 9.5*20 = 310, above the 250 minimum.
    const v1 = priceJob({ vehicleCode: 'V1', distanceKm: 20 });
    expect(v1.subtotal).toBe(310);
    expect(v1.total).toBe(310);

    // V2: 180 + 12*20 = 420, above the 350 minimum.
    const v2 = priceJob({ vehicleCode: 'V2', distanceKm: 20 });
    expect(v2.subtotal).toBe(420);
    expect(v2.total).toBe(420);

    // V3: 280 + 16*20 = 600, above the 550 minimum.
    const v3 = priceJob({ vehicleCode: 'V3', distanceKm: 20 });
    expect(v3.subtotal).toBe(600);
    expect(v3.total).toBe(600);
  });

  it('floors every class at its minimum and says so in a line item', () => {
    for (const vehicle of VEHICLES) {
      const p = priceJob({ vehicleCode: vehicle.code, distanceKm: 1 });
      expect(p.total).toBe(vehicle.minimum);
      expect(p.minimumApplied).toBe(true);
      // The row is identified by its code, not by its sentence: the copy is reviewed
      // and rewritten separately (audit page 14), so a test that keys on the English
      // label fails every time the wording is improved.
      const last = p.lineItems[p.lineItems.length - 1];
      expect(last.code).toBe('minimum');
      expect(last.label.length).toBeGreaterThan(0);
      expect(last.amount).toBe(vehicle.minimum - p.subtotal);
      expect(p.lineItems.reduce((s, li) => s + li.amount, 0)).toBe(p.total);
    }
  });

  it('adds loading help, stairs after the first floor, and waiting after 30 minutes', () => {
    const p = priceJob({
      vehicleCode: 'V1',
      distanceKm: 20,
      needsLoadingHelp: true,
      stairsFloors: 3,
      waitingMinutes: 45,
    });
    const byCode = (code: string) => p.lineItems.find((li) => li.code === code)?.amount;
    expect(byCode('base')).toBe(120);
    expect(byCode('distance')).toBe(190);
    expect(byCode('loading')).toBe(LOADING_HELP_FEE);
    expect(byCode('stairs')).toBe(2 * STAIRS_FEE_PER_FLOOR);
    expect(byCode('waiting')).toBe(25);
    expect(p.total).toBe(120 + 190 + 100 + 80 + 25);
    expect(p.minimumApplied).toBe(false);
  });

  it('does not charge stairs for the ground floor or the first flight', () => {
    expect(stairsFee(0)).toBe(0);
    expect(stairsFee(1)).toBe(0);
    expect(stairsFee(2)).toBe(40);
    expect(stairsFee(5)).toBe(160);
  });

  it('charges waiting per started 15 minutes after the first 30', () => {
    expect(waitingFee(0)).toBe(0);
    expect(waitingFee(30)).toBe(0);
    expect(waitingFee(31)).toBe(25);
    expect(waitingFee(45)).toBe(25);
    expect(waitingFee(46)).toBe(50);
    expect(waitingFee(90)).toBe(100);
  });

  it('takes 15% commission and leaves 85% to the driver, in whole pounds', () => {
    for (const vehicle of VEHICLES) {
      for (const km of [3, 17.4, 63, 218]) {
        const p = priceJob({ vehicleCode: vehicle.code, distanceKm: km, needsLoadingHelp: true });
        expect(p.commission).toBe(Math.round(p.total * 0.15));
        expect(p.driverPayout).toBe(p.total - p.commission);
        expect(p.commission + p.driverPayout).toBe(p.total);
        expect(Number.isInteger(p.commission)).toBe(true);
        expect(Number.isInteger(p.driverPayout)).toBe(true);
      }
    }
  });

  it('prices the return leg at 0.6x the per-km rate with no base fare', () => {
    const km = 220;
    expect(returnLegPrice('V3', km)).toBe(Math.round(getVehicle('V3').perKm * km * RETURN_LEG_MULTIPLIER));
    const interCity = returnLegFor('V3', km, 'Cairo', 'Alexandria');
    expect(interCity.available).toBe(true);
    expect(interCity.priceFrom).toBe(2112);
    const sameCity = returnLegFor('V1', 7, 'Cairo', 'Cairo');
    expect(sameCity.available).toBe(false);
    expect(sameCity.priceFrom).toBeUndefined();
  });

  it('prices new classes for local and long trips including return legs', () => {
    for (const code of ['V0', 'V4'] as const) {
      const v = getVehicle(code);
      expect(priceJob({vehicleCode: code, distanceKm: 1}).total).toBe(v.minimum);
      const long = priceJob({vehicleCode: code, distanceKm: 500});
      expect(long.total).toBe(v.baseFare + 500 * v.perKm);
      expect(long.commission + long.driverPayout).toBe(long.total);
      expect(returnLegFor(code, 500, 'Cairo', 'Alexandria').available).toBe(true);
    }
  });

  it('offers the next classes up, each priced above the chosen one', () => {
    const base = priceJob({ vehicleCode: 'V1', distanceKm: 25, needsLoadingHelp: true });
    const alternatives = alternativesFor({ vehicleCode: 'V1', distanceKm: 25, needsLoadingHelp: true });
    expect(alternatives.map((a) => a.vehicleCode)).toEqual(['V4', 'V2', 'V3']);
    for (const alt of alternatives) {
      const priced = priceJob({ vehicleCode: alt.vehicleCode, distanceKm: 25, needsLoadingHelp: true });
      expect(alt.total).toBe(priced.total);
      expect(alt.total).toBeGreaterThan(base.total);
      expect(alt.driverPayout).toBe(priced.driverPayout);
    }
  });

  it('rounds the distance to one decimal place', () => {
    const p = priceJob({ vehicleCode: 'V2', distanceKm: 12.34 });
    expect(p.lineItems[1].label).toContain('12.3 km');
    expect(p.lineItems[1].amount).toBe(Math.round(12 * 12.3));
  });
});
