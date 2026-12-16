/**
 * The price screen shows the class minimum as a visible line ("الحد الأدنى للفئة 250 ج.م")
 * instead of an invisible adjustment, so the quote has to say both the minimum and whether
 * it bit. Two quotes: one floored, one above the floor.
 */
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { SHIPPER_PHONE, login, makeApp, makeQuote, type Harness } from './helpers.js';

let h: Harness;
let shipper: string;

beforeAll(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
});

afterAll(async () => {
  await h.app.close();
});

describe('a quote explains its floor', () => {
  it('names the class minimum and says when it applied', async () => {
    // One appliance from Nasr City to Heliopolis is a short hop: V1's subtotal falls under 250.
    const short = await makeQuote(h.app, shipper, { items: [{ category: 'fridge', quantity: 1 }] });
    expect(short.vehicle.code).toBe('V1');
    expect(short.minimumFare).toBe(250);
    expect(short.minimumApplied).toBe(true);
    expect(short.total).toBe(250);
    expect(short.subtotal).toBeLessThan(short.total);

    // A long haul clears the floor, and the screen then shows no minimum line.
    const long = await makeQuote(h.app, shipper, {
      pickupZoneId: 'zn_cairo_center',
      dropoffZoneId: 'zn_alexandria',
      items: [{ category: 'fridge', quantity: 1 }],
    });
    expect(long.minimumApplied).toBe(false);
    expect(long.total).toBe(long.subtotal);
    expect(long.total).toBeGreaterThan(long.minimumFare);
  });

  it("keeps the customer's price free of the driver's cut", async () => {
    const q = await makeQuote(h.app, shipper, {});
    // The commission and payout still exist in the payload for the driver and ops, but the
    // customer's own line items must not include them.
    expect(q.lineItems.some((li: { labelAr: string }) => /عمولة|مستحقات/.test(li.labelAr))).toBe(false);
    expect(q.commission).toBeGreaterThan(0);
    expect(q.driverPayout).toBeLessThan(q.total);
  });
});
