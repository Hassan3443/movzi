import { describe, expect, it } from 'vitest';
import { estimateWithRules, estimate, setEstimator, resetEstimator } from '../src/domain/estimator.js';

describe('photo-to-quote estimator', () => {
  it('checks both capacity boundaries in catalogue order, not numeric code order', () => {
    const pick = (declaredVolumeM3: number, declaredWeightKg: number) =>
      estimateWithRules({ items: [{category: 'cartons', quantity: 1}], declaredVolumeM3, declaredWeightKg }).vehicleCode;
    expect(pick(0.75, 200)).toBe('V0');
    expect(pick(0.76, 200)).toBe('V1');
    expect(pick(0.75, 201)).toBe('V1');
    expect(pick(3, 750)).toBe('V1');
    expect(pick(3, 751)).toBe('V4');
    expect(pick(4, 1000)).toBe('V4');
    expect(pick(4.01, 1000)).toBe('V2');
    expect(pick(4, 1001)).toBe('V2');
  });

  it('picks ربع نقل / V1 for a fridge and a few cartons', () => {
    const e = estimateWithRules({ items: [{ category: 'fridge', quantity: 1 }, { category: 'cartons', quantity: 6 }] });
    expect(e.vehicleCode).toBe('V1');
    expect(e.overflow).toBe(false);
    expect(e.reason).toContain('ربع نقل');
    expect(e.reason).toContain('750 kg');
    expect(e.reasonAr).toContain('ربع نقل');
  });

  it('scales from Dabbaba to medium for shop stock', () => {
    const e = estimateWithRules({ items: [{ category: 'stock', quantity: 30 }] });
    expect(e.volumeM3).toBe(3.6);
    expect(e.weightKg).toBe(450);
    expect(e.vehicleCode).toBe('V4');
    const bigger = estimateWithRules({ items: [{ category: 'stock', quantity: 60 }] });
    expect(bigger.volumeM3).toBe(7.2);
    expect(bigger.vehicleCode).toBe('V2');
    expect(bigger.reason).toContain('نص نقل');
  });

  it('picks جامبو / V3 for the biggest light-freight load', () => {
    const e = estimateWithRules({ items: [{ category: 'cartons', quantity: 150 }] });
    expect(e.volumeM3).toBe(13.5);
    expect(e.weightKg).toBe(1800);
    expect(e.vehicleCode).toBe('V3');
    expect(e.overflow).toBe(false);
  });

  it('honours the exact capacity boundary', () => {
    // 100 cartons = 9 m3 and 1200 kg: exactly V2's limits.
    const e = estimateWithRules({ items: [{ category: 'cartons', quantity: 100 }] });
    expect(e.volumeM3).toBe(9);
    expect(e.weightKg).toBe(1200);
    expect(e.vehicleCode).toBe('V2');
  });

  it('quotes the largest class with a note when the load exceeds it', () => {
    const e = estimateWithRules({ items: [{ category: 'stock', quantity: 200 }] });
    expect(e.volumeM3).toBe(24);
    expect(e.weightKg).toBe(3000);
    expect(e.vehicleCode).toBe('V3');
    expect(e.overflow).toBe(true);
    expect(e.reason).toContain('above جامبو');
    expect(e.notes.join(' ')).toContain('needs a split');
  });

  it('uses declared dimensions and weight when they are given', () => {
    const e = estimateWithRules({
      items: [{ category: 'other', quantity: 1, lengthCm: 120, widthCm: 80, heightCm: 100, weightKg: 700 }],
    });
    expect(e.volumeM3).toBe(0.96);
    expect(e.weightKg).toBe(700);
    expect(e.vehicleCode).toBe('V1');
    expect(e.items[0].dimensionsDeclared).toBe(true);
  });

  it('falls back to the category default and says so when dimensions are missing', () => {
    const e = estimateWithRules({ items: [{ category: 'sofa', quantity: 2 }] });
    expect(e.volumeM3).toBe(1.8);
    expect(e.notes.join(' ')).toContain('dimensions not declared');
    expect(e.items[0].label).toBe('sofas');
  });

  it('treats an unknown category as general cargo and flags it', () => {
    const e = estimateWithRules({ items: [{ category: 'grand piano', quantity: 1 }] });
    expect(e.vehicleCode).toBe('V1');
    expect(e.notes.join(' ')).toContain('not in the catalogue');
  });

  it('sits behind one swappable interface', () => {
    const before = estimate({ items: [{ category: 'stock', quantity: 200 }] });
    expect(before.vehicleCode).toBe('V3');
    setEstimator((input) => ({
      ...before,
      vehicleCode: 'V2',
      reason: 'vision model says a Medium is enough',
    }));
    const after = estimate({ items: [{ category: 'stock', quantity: 200 }] });
    expect(after.vehicleCode).toBe('V2');
    expect(after.reason).toContain('vision model');
    resetEstimator();
    expect(estimate({ items: [{ category: 'stock', quantity: 200 }] }).vehicleCode).toBe('V3');
  });
});
