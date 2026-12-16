import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { SHIPPER_PHONE, auth, login, makeApp, makeQuote, type Harness } from './helpers.js';

let h: Harness;
let shipper: string;

beforeAll(async () => {
  h = await makeApp();
  shipper = await login(h.app, SHIPPER_PHONE);
});

afterAll(async () => {
  await h.app.close();
});

const book = (quoteId: string) =>
  h.app.inject({
    method: 'POST',
    url: '/api/v1/jobs',
    headers: auth(shipper),
    payload: {
      quoteId,
      paymentMethod: 'online',
      receiverName: 'Mona Hassan',
      receiverPhone: '+201000000010',
    },
  });

const quoteStatus = (id: string) =>
  (h.db.prepare('SELECT status FROM quotes WHERE id = ?').get(id) as { status: string }).status;

describe('booking a quote', () => {
  it('books it once: a second attempt is refused and makes no second job', async () => {
    const quote = await makeQuote(h.app, shipper);
    expect((await book(quote.quoteId)).statusCode).toBe(200);

    const again = await book(quote.quoteId);
    expect(again.statusCode).toBe(409);
    expect(again.json().error.code).toBe('quote_already_used');

    const jobs = h.db
      .prepare('SELECT count(*) AS n FROM jobs WHERE quote_id = ?')
      .get(quote.quoteId) as { n: number };
    expect(jobs.n).toBe(1);
  });

  it('leaves the quote bookable when the booking fails part-way', async () => {
    const quote = await makeQuote(h.app, shipper);
    // Something already holds this quote's job row, so the insert inside the booking fails
    // after the claim. Without a transaction the quote would stay 'booked' with no job and
    // the shipper could never book it again.
    h.db
      .prepare(
        `INSERT INTO jobs (id, quote_id, shipper_id, driver_id, status, payment_method, receiver_name,
           receiver_phone, notes, pickup_zone_id, dropoff_zone_id, pickup_address, dropoff_address,
           scheduled_at, distance_km, vehicle_code, items, line_items, price_subtotal, price_total,
           commission, driver_payout, return_leg, pod_otp, biddable, created_at, updated_at)
         VALUES ('job_blocker', ?, 'usr_shp_mona', NULL, 'requested', 'online', 'Blocker', '+201000000010',
           NULL, 'zn_nasr_city', 'zn_heliopolis', 'a', 'b', ?, 10, 'V1', '[]', '[]', 100, 100,
           15, 85, '{}', '1234', 0, ?, ?)`,
      )
      .run(quote.quoteId, new Date().toISOString(), new Date().toISOString(), new Date().toISOString());

    const failed = await book(quote.quoteId);
    expect(failed.statusCode).toBe(409);
    expect(failed.json().error.code).toBe('quote_already_used');
    expect(quoteStatus(quote.quoteId)).toBe('quoted');
    const orphans = h.db
      .prepare("SELECT count(*) AS n FROM jobs WHERE quote_id = ? AND id <> 'job_blocker'")
      .get(quote.quoteId) as { n: number };
    expect(orphans.n).toBe(0);

    // With the obstruction gone the same quote books normally.
    h.db.prepare("DELETE FROM jobs WHERE id = 'job_blocker'").run();
    expect((await book(quote.quoteId)).statusCode).toBe(200);
    expect(quoteStatus(quote.quoteId)).toBe('booked');
  });

  it('cannot be booked twice even if both attempts read the quote as open', async () => {
    const quote = await makeQuote(h.app, shipper);
    // Two requests in flight together: the second sees 'quoted' from its own read, and the
    // conditional claim is what stops it.
    const [a, b] = await Promise.all([book(quote.quoteId), book(quote.quoteId)]);
    const codes = [a.statusCode, b.statusCode].sort();
    expect(codes).toEqual([200, 409]);
    const jobs = h.db
      .prepare('SELECT count(*) AS n FROM jobs WHERE quote_id = ?')
      .get(quote.quoteId) as { n: number };
    expect(jobs.n).toBe(1);
  });
});
