/**
 * The public price: the landing page and the wizard both show a number before anyone signs
 * in. The route must not write a quote row (a guest quote left in the database is a quote
 * that goes stale), and it must price exactly like the real quote or the number the guest
 * saw would change at booking.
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

const estimate = (payload: unknown) =>
  h.app.inject({ method: 'POST', url: '/api/v1/pricing/estimate', payload });

describe('POST /pricing/estimate', () => {
  it('answers with no token and no zone: the load, no price yet', async () => {
    const res = await estimate({ items: [{ category: 'fridge', quantity: 1 }] });
    expect(res.statusCode).toBe(200);
    const body = res.json();
    expect(body.vehicleCode).toBe('V1');
    expect(body.volumeM3).toBeGreaterThan(0);
    expect(body.distanceKm).toBeNull();
    expect(body.price).toBeNull();
  });

  it('prices with both zones, and matches the real quote to the pound', async () => {
    const items = [
      { category: 'fridge', quantity: 1 },
      { category: 'washer', quantity: 1 },
    ];
    const res = await estimate({
      items,
      pickupZoneId: 'zn_nasr_city',
      dropoffZoneId: 'zn_heliopolis',
      stairsFloors: 3,
    });
    expect(res.statusCode).toBe(200);
    const preview = res.json();

    const quote = await makeQuote(h.app, shipper, { items, stairsFloors: 3 });
    expect(preview.distanceKm).toBe(quote.distanceKm);
    expect(preview.vehicleCode).toBe(quote.vehicle.code);
    expect(preview.price.total).toBe(quote.total);
    expect(preview.price.lineItems.map((l: { amount: number }) => l.amount)).toEqual(
      quote.lineItems.map((l: { amount: number }) => l.amount),
    );
  });

  it('stores nothing: the quote table stays empty', async () => {
    const before = h.db.prepare('SELECT count(*) AS n FROM quotes').get() as { n: number };
    await estimate({ items: [{ category: 'sofa', quantity: 2 }], pickupZoneId: 'zn_maadi', dropoffZoneId: 'zn_dokki' });
    const after = h.db.prepare('SELECT count(*) AS n FROM quotes').get() as { n: number };
    expect(after.n).toBe(before.n);
  });

  it('refuses a nonsense body and the same zone twice', async () => {
    expect((await estimate({ items: [] })).statusCode).toBe(400);
    expect((await estimate({ items: [{ category: 'x', quantity: 0 }] })).statusCode).toBe(400);
    const same = await estimate({
      items: [{ category: 'fridge', quantity: 1 }],
      pickupZoneId: 'zn_maadi',
      dropoffZoneId: 'zn_maadi',
    });
    expect(same.statusCode).toBe(400);
  });
});
