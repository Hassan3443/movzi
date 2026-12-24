import type { FastifyInstance } from 'fastify';
import type { DB } from '../db/index.js';
import { notFound } from '../lib/errors.js';
import { VEHICLES } from '../domain/vehicles.js';
import { findZone } from '../domain/zones.js';

/**
 * The receipt as a page, not a file.
 *
 * A shipper who has to send proof of a move to an accountant, a landlord or a
 * support agent needs something that opens anywhere: a link does, a PDF that
 * only exists inside one app does not. The page is print-styled, so "save as
 * PDF" from any browser gives a clean A4 with the Arabic shaped correctly - the
 * app itself cannot draw Arabic into a PDF, because the PDF library has no
 * shaping and every joined letter comes out as a box.
 *
 * The credential is the receipt's own token: 128 random bits, minted with the job
 * beside the tracking token, shown only to the shipper who booked the move and to
 * ops. Never the job id, and never the tracking token: that one goes to the
 * receiver and gets forwarded, and this page names both parties and both
 * addresses. No account, no session.
 */
export function registerReceiptRoutes(app: FastifyInstance, db: DB) {
  app.get(
    '/receipt/:token',
    { config: { rateLimit: { max: 120, timeWindow: '1 minute' } } },
    async (req, reply) => {
      reply.header('cache-control', 'no-store');
      reply.header('content-security-policy', "default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'");
      reply.header('referrer-policy', 'no-referrer');
      const escapeHtml = (value: string) => value.replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&#39;');
      const { token } = req.params as { token: string };

      const job = db.prepare('SELECT * FROM jobs WHERE receipt_token = ?').get(token) as
        | Record<string, unknown>
        | undefined;
      if (!job) throw notFound('This receipt link is not valid');

      const pickup = findZone(String(job.pickup_zone_id));
      const dropoff = findZone(String(job.dropoff_zone_id));
      const driver = job.driver_id
        ? (db.prepare('SELECT name FROM users WHERE id = ?').get(job.driver_id) as
            | { name: string }
            | undefined)
        : undefined;
      const shipper = db.prepare('SELECT name FROM users WHERE id = ?').get(job.shipper_id) as
        | { name: string }
        | undefined;

      // Amounts are stored in whole pounds, the way the app prints them.
      const egp = (pounds: number) => `${pounds.toLocaleString('en-US')} ج.م`;
      // The class codes are internal: V1 is ربع نقل to everyone who books one.
      const classes: Record<string, string> = Object.fromEntries(VEHICLES.map((v) => [v.code, v.name]));
      // One reference shape across the product, the same rule the app uses:
      // drop the namespace, drop the seed's zero padding, then keep the last
      // six characters. A receipt that named a move differently from the
      // tracking chip would send support looking for a second booking.
      const ref = (id: string) => {
        let rest = id;
        for (const prefix of ['job_seed_', 'job_']) {
          if (rest.startsWith(prefix)) {
            rest = rest.slice(prefix.length);
            break;
          }
        }
        if (/^[0-9]+$/.test(rest)) rest = rest.replace(/^0+(?=[0-9])/, '');
        const tail = rest.length <= 6 ? rest : rest.slice(-6);
        return `#${tail.toUpperCase()}`;
      };
      const when = (iso: string | null) => {
        if (!iso) return '—';
        const d = new Date(iso);
        if (!Number.isFinite(d.getTime())) return '—';
        return new Intl.DateTimeFormat('ar-EG-u-nu-latn', {
          timeZone: 'Africa/Cairo', dateStyle: 'long', timeStyle: 'short',
        }).format(d);
      };
      const statusAr: Record<string, string> = {
        requested: 'تم الطلب',
        assigned: 'اتعيّن سائق',
        en_route_pickup: 'السواق في طريقه للتحميل',
        at_pickup: 'السواق وصل للتحميل',
        loaded: 'تم التحميل',
        in_transit: 'في الطريق',
        at_dropoff: 'السواق وصل للتسليم',
        delivered: 'تم التسليم',
        completed: 'مكتملة',
        cancelled: 'ملغية',
        disputed: 'عليها شكوى',
      };
      const status = statusAr[String(job.status)] ?? String(job.status);
      const method = job.payment_method === 'cod' ? 'كاش عند التسليم' : 'الدفع الإلكتروني';
      const row = (label: string, value: string) =>
        `<div class="row"><span class="label">${escapeHtml(label)}</span><span class="value">${escapeHtml(value)}</span></div>`;

      // The lines the customer agreed to, printed from the same stored rows the
      // quote used. A receipt that showed only the total left the reader to
      // re-derive the fare, and a re-derivation is where a rounded distance line
      // and a receipt can disagree about the same move.
      let lineItems: { label?: string; labelAr?: string; amount?: number }[] = [];
      try {
        const parsed = JSON.parse(String(job.line_items));
        if (Array.isArray(parsed)) lineItems = parsed;
      } catch {
        lineItems = [];
      }
      const breakdown = lineItems
        .filter((li) => typeof li.amount === 'number')
        .map((li) => row(String(li.labelAr ?? li.label ?? ''), egp(Number(li.amount))))
        .join('');

      const html = `<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>إيصال نقل ${escapeHtml(ref(String(job.id)))}</title>
<style>
  @font-face { font-family: 'Tajawal'; src: url('/fonts/Tajawal-Regular.ttf') format('truetype'); font-weight: 400; }
  @font-face { font-family: 'Tajawal'; src: url('/fonts/Tajawal-Bold.ttf') format('truetype'); font-weight: 700; }
  * { box-sizing: border-box; }
  body { margin: 0; padding: 32px 20px; background: #f2f4f1; color: #10231c;
         font-family: 'Tajawal', system-ui, 'Segoe UI', Tahoma, sans-serif; font-size: 16px; line-height: 1.6; }
  .sheet { max-width: 720px; margin: 0 auto; background: #fff; border-radius: 16px; padding: 32px; }
  header { display: flex; justify-content: space-between; align-items: baseline; gap: 16px;
           border-bottom: 2px solid #0f3b2e; padding-bottom: 16px; margin-bottom: 8px; }
  .brand { font-size: 24px; font-weight: 700; color: #0f3b2e; letter-spacing: .5px; }
  .kind { color: #5a6b63; }
  h1 { font-size: 20px; font-weight: 700; margin: 24px 0 8px; }
  .amount { background: #0f3b2e; color: #fff; border-radius: 12px; padding: 20px 24px; margin: 16px 0 24px; }
  .amount .label { color: #cfe3d9; font-size: 14px; }
  .amount .value { display: block; font-size: 34px; font-weight: 700; margin-top: 4px; }
  .row { display: flex; justify-content: space-between; gap: 16px; padding: 10px 0; border-bottom: 1px solid #e6ebe7; }
  .row:last-child { border-bottom: 0; }
  .label { color: #5a6b63; }
  .value { font-weight: 500; text-align: left; }
  footer { margin-top: 24px; color: #5a6b63; font-size: 13px; }
  @media print {
    body { background: #fff; padding: 0; font-size: 13px; }
    .sheet { max-width: none; border-radius: 0; padding: 0; }
    .amount { background: #0f3b2e !important; -webkit-print-color-adjust: exact; print-color-adjust: exact; }
  }
</style>
</head>
<body>
  <div class="sheet">
    <header>
      <span class="brand">MOVZI</span>
      <span class="kind">إيصال نقل</span>
    </header>
    <h1><span dir="ltr">نقلة ${escapeHtml(ref(String(job.id)))}</span></h1>
    <div class="amount">
      <span class="label">إجمالي النقلة</span>
      <span class="value">${egp(Number(job.price_total))}</span>
    </div>
    ${breakdown ? `<h1>تفاصيل الحساب</h1>${breakdown}${row('الإجمالي', egp(Number(job.price_total)))}` : ''}
    ${row('الحالة', status)}
    ${row('طريقة الدفع', method)}
    ${row('تاريخ النقلة', when(String(job.scheduled_at)))}
    ${job.delivered_at ? row('وقت التسليم', when(String(job.delivered_at))) : ''}
    ${row('من', `${pickup?.nameAr ?? job.pickup_zone_id} — ${job.pickup_address}`)}
    ${row('إلى', `${dropoff?.nameAr ?? job.dropoff_zone_id} — ${job.dropoff_address}`)}
    ${row('المسافة', `${Number(job.distance_km)} كم`)}
    ${row('فئة السيارة', classes[String(job.vehicle_code)] ?? String(job.vehicle_code))}
    ${driver ? row('السائق', driver.name) : ''}
    ${row('المستلم', String(job.receiver_name))}
    ${shipper ? row('صاحب النقلة', shipper.name) : ''}
    <footer>
      ده سجل النقلة زي ما اتسجلت في موفزي. تقدر تحفظه PDF من أمر الطباعة في المتصفح،
      أو تبعت اللينك ده للي محتاج إثبات النقلة.
    </footer>
  </div>
</body>
</html>`;
      return reply.type('text/html; charset=utf-8').send(html);
    },
  );
}
