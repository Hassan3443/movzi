import { api, hydrateFiles } from './api.js';
import { t, tc, lang } from './i18n.js';
import { stageTracker } from './track.js';

/** The same five tags the Flutter app offers, with the same wire values. */
const RATING_TAGS = ['on_time', 'careful', 'polite', 'good_value', 'helped'];
const TAG_LABELS = {
  on_time: 'tagOnTime',
  careful: 'tagCareful',
  polite: 'tagPolite',
  good_value: 'tagGoodValue',
  helped: 'tagHelped',
};
import * as ui from './ui.js';
import { icon, starIcon } from './icons.js';
import { drawMap, destroyMap } from './map.js';
import { voiceBar, mountVoice } from './voice.js';

/** The three things people move most, as tiles with a counter. The rest stay chips. */
const TILES = ['fridge', 'washer', 'sofa'];
const TILE_KEY = { fridge: 'itemFridge', washer: 'itemWasher', sofa: 'itemSofa' };
const CHIP_CATS = ['furniture', 'cartons', 'stock', 'electronics', 'mattress', 'building_materials', 'other'];
const TIME_SLOTS = ['08:00', '10:00', '12:00', '14:00', '16:00', '18:00'];
const STEPS = ['wStepWhat', 'wStepWhere', 'wStepWhen', 'wStepPrice'];

const state = {
  step: 1,
  items: [],
  zones: [],
  pickupZoneId: 'zn_nasr_city',
  dropoffZoneId: 'zn_heliopolis',
  pickupAddress: '12 Abbas El Akkad, Nasr City',
  dropoffAddress: '5 Baghdad St, Heliopolis',
  day: 'tomorrow',
  dayDate: '',
  slot: '10:00',
  needsLoadingHelp: false,
  stairsFloors: 0,
  notes: '',
  photos: [],
  estimate: null,
  quote: null,
  dirty: true,
  payment: 'cod',
};

async function loadZones() {
  if (!state.zones.length) state.zones = await api('/zones');
  return state.zones;
}

function zoneOptions(selected) {
  return state.zones
    .map((z) => `<option value="${z.id}" ${selected === z.id ? 'selected' : ''}>${ui.esc(lang() === 'ar' ? z.nameAr : z.name)} · ${ui.esc(ui.cityText(z.city))}</option>`)
    .join('');
}

function itemsTotal() {
  return state.items.reduce((n, i) => n + i.quantity, 0);
}

function qtyOf(category) {
  const found = state.items.find((i) => i.category === category);
  return found ? found.quantity : 0;
}

function addItem(category) {
  const found = state.items.find((i) => i.category === category);
  if (found) found.quantity += 1;
  else state.items.push({ category, quantity: 1 });
}

function changeQty(category, delta) {
  const i = state.items.findIndex((x) => x.category === category);
  if (i < 0) return;
  state.items[i].quantity += delta;
  if (state.items[i].quantity < 1) state.items.splice(i, 1);
}

function pad(n) { return String(n).padStart(2, '0'); }

function todayIso() {
  const d = new Date();
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

/** The loading time the shipper picked, as the API wants it. */
function scheduledAt() {
  if (state.day === 'date' && state.dayDate) return new Date(`${state.dayDate}T${state.slot}:00`).toISOString();
  const d = new Date();
  if (state.day === 'tomorrow') d.setDate(d.getDate() + 1);
  const [h, m] = state.slot.split(':').map(Number);
  d.setHours(h, m, 0, 0);
  return d.toISOString();
}

/** Today only offers the windows that are still ahead of the customer. */
function slotsForDay(day) {
  if (day !== 'today') return TIME_SLOTS;
  const limit = new Date().getHours() + 1;
  return TIME_SLOTS.filter((s) => Number(s.split(':')[0]) >= limit);
}

/** Scheduled plus two to four hours, which is what the delivery window promises. */
function deliveryWindow() {
  const start = new Date(scheduledAt());
  const from = new Date(start.getTime() + 2 * 3_600_000);
  const to = new Date(start.getTime() + 4 * 3_600_000);
  const fmt = (d) => `${pad(d.getHours())}:${pad(d.getMinutes())}`;
  return [fmt(from), fmt(to)];
}

function stepper() {
  return `<ol class="stepper">${STEPS.map((key, i) => {
    const n = i + 1;
    const cls = state.step === n ? 'on' : state.step > n ? 'done' : '';
    return `<li class="${cls}"><span class="n">${state.step > n ? icon('check', 'ico sm') : ui.num(n)}</span><span class="lbl">${ui.esc(t(key))}</span></li>`;
  }).join('')}</ol>`;
}

function estimateLine() {
  if (!itemsTotal()) return `<p class="small muted" style="margin-top:16px">${ui.esc(t('wNeedOneItem'))}</p>`;
  const e = state.estimate;
  if (!e) return `<div class="est-line">${ui.loading()}</div>`;
  const pct = e.vehicle?.volumeM3 ? Math.min(100, Math.round((e.volumeM3 / e.vehicle.volumeM3) * 100)) : 0;
  return `<div class="est-line">
      <div class="between">
        <span class="tag">${ui.esc(t('wEstimate'))}</span>
        <span class="badge lime">${ui.esc(ui.vehicleName(e.vehicle || { code: e.vehicleCode }))}</span>
      </div>
      <div class="est-bar"><span style="width:${Math.max(3, pct)}%"></span></div>
      <div class="between small muted" style="margin-top:6px">
        <span>${ui.num(e.volumeM3)} m³ · ${ui.num(e.weightKg)} ${ui.esc(t('unitKg'))}</span>
        <span>${ui.num(pct)}%</span>
      </div>
    </div>`;
}

function stepWhat() {
  return `
    ${voiceBar()}
    <div class="tiles" style="margin-top:14px">
      ${TILES.map((key) => {
        const n = qtyOf(key);
        return `<div class="tile${n ? ' on' : ''}">
          <span class="tile-ico">${icon(key, 'ico lg')}</span>
          <span class="tile-name">${ui.esc(t(TILE_KEY[key]))}</span>
          <div class="tile-count">
            <button type="button" class="btn sm outline" data-tile="${key}" data-delta="-1"${n ? '' : ' disabled'}>${icon('minus', 'ico sm')}</button>
            <strong class="tnum">${ui.num(n)}</strong>
            <button type="button" class="btn sm outline" data-tile="${key}" data-delta="1">${icon('plus', 'ico sm')}</button>
          </div>
        </div>`;
      }).join('')}
    </div>
    <div class="tag" style="margin-top:18px">${ui.esc(t('wOtherItems'))}</div>
    <div class="chips" style="margin-top:8px">
      ${CHIP_CATS.map((c) => `<button type="button" class="chip${qtyOf(c) ? ' on' : ''}" data-add="${c}">${ui.esc(tc(c))}${qtyOf(c) ? ` <span class="q">×${ui.num(qtyOf(c))}</span>` : ''}</button>`).join('')}
    </div>
    ${estimateLine()}
    <div class="row wrap" style="margin-top:16px;align-items:center;gap:10px">
      <span class="tag">${ui.esc(t('photos'))}</span>
      <div>${ui.fileInput('quote-photos', t('choosePhotos'))}</div>
    </div>`;
}

function zonePoint(id) {
  const zone = state.zones.find((z) => z.id === id);
  if (!zone || typeof zone.lat !== 'number' || typeof zone.lng !== 'number') return null;
  return { lat: zone.lat, lng: zone.lng };
}

/** The two ends of the move on a real basemap, with the distance the engine charged for. */
function routeCard() {
  const from = zoneLabelById(state.pickupZoneId);
  const to = zoneLabelById(state.dropoffZoneId);
  const dist = state.estimate?.distanceKm;
  const same = state.pickupZoneId === state.dropoffZoneId;
  const a = zonePoint(state.pickupZoneId);
  const b = zonePoint(state.dropoffZoneId);
  const unmapped = !a || !b;
  return `
    <div class="route-card">
      <div class="route-map" id="route-map"${unmapped ? ' hidden' : ''}></div>
      ${unmapped ? `<div class="empty small">${ui.esc(t('mapNoCoords'))}</div>` : ''}
      <div class="between" style="margin-top:8px;gap:8px">
        <span class="small"><strong>${ui.esc(from)}</strong></span>
        <span class="badge ${same ? 'red' : 'grey'}">${same ? ui.esc(t('wSameZone')) : dist != null ? `${ui.num(dist)} ${lang() === 'ar' ? 'كم' : 'km'}` : '—'}</span>
        <span class="small"><strong>${ui.esc(to)}</strong></span>
      </div>
    </div>`;
}

/** Paint the route map once the step is in the DOM, and keep it across re-renders. */
let routeMapKey = '';
function mountRouteMap(host) {
  const el = host.querySelector('#route-map');
  if (!el) return;
  const a = zonePoint(state.pickupZoneId);
  const b = zonePoint(state.dropoffZoneId);
  if (!a || !b) return;
  routeMapKey = `${state.pickupZoneId}|${state.dropoffZoneId}`;
  // Draw on the next frame, after the card has its final size: a map built into a box that
  // is still being laid out draws its markers for the wrong box.
  requestAnimationFrame(() => drawMap(el, {
    points: [
      { ...a, label: zoneLabelById(state.pickupZoneId), pin: 'from' },
      { ...b, label: zoneLabelById(state.dropoffZoneId), pin: 'to' },
    ],
    // No dashed line between the pins: it would be a straight line between two zone
    // centres, not a route, and it is the one layer a re-rendered pane kept mis-sizing.
    // The pins, the zone names and the distance the engine charged say the same thing.
    zoom: 12,
  }));
}

function stepWhere() {
  return `
    <div class="two">
      <div class="field"><label>${ui.esc(t('pickupZone'))}</label>
        <select class="input" data-field="pickupZoneId">${zoneOptions(state.pickupZoneId)}</select></div>
      <div class="field"><label>${ui.esc(t('dropoffZone'))}</label>
        <select class="input" data-field="dropoffZoneId">${zoneOptions(state.dropoffZoneId)}</select></div>
    </div>
    <div class="two" style="margin-top:12px">
      <div class="field"><label>${ui.esc(t('address'))} — ${ui.esc(t('from'))}</label>
        <input class="input" data-field="pickupAddress" value="${ui.esc(state.pickupAddress)}" /></div>
      <div class="field"><label>${ui.esc(t('address'))} — ${ui.esc(t('to'))}</label>
        <input class="input" data-field="dropoffAddress" value="${ui.esc(state.dropoffAddress)}" /></div>
    </div>
    ${routeCard()}
    <div class="field" style="margin-top:12px"><label>${ui.esc(t('wNoteDriver'))}</label>
      <input class="input" data-field="notes" value="${ui.esc(state.notes)}" placeholder="${ui.esc(t('wNotePlaceholder'))}" /></div>`;
}

function dayChip(day, label) {
  return `<button type="button" class="chip${state.day === day ? ' on' : ''}" data-day="${day}">${ui.esc(label)}</button>`;
}

function stepWhen() {
  const slots = slotsForDay(state.day);
  const [from, to] = deliveryWindow();
  return `
    <div class="chips">
      ${dayChip('today', t('wDayToday'))}
      ${dayChip('tomorrow', t('wDayTomorrow'))}
      ${dayChip('date', t('wDayOther'))}
    </div>
    ${state.day === 'date' ? `<div class="field" style="margin-top:10px"><label>${ui.esc(t('wDayOther'))}</label>
      <input class="input" type="date" data-field="dayDate" value="${ui.esc(state.dayDate)}" min="${todayIso()}" /></div>` : ''}
    <div class="tag" style="margin-top:16px">${ui.esc(t('wTimeSlot'))}</div>
    <div class="slots">
      ${slots.length
        ? slots.map((sl) => `<button type="button" class="slot${state.slot === sl ? ' on' : ''}" data-slot="${sl}">${ui.esc(sl)}</button>`).join('')
        : `<p class="small muted">${ui.esc(t('wNoSlotsToday'))}</p>`}
    </div>
    <div class="two" style="margin-top:16px;align-items:center">
      <label class="row" style="gap:8px"><input type="checkbox" data-field="needsLoadingHelp"${state.needsLoadingHelp ? ' checked' : ''} /> ${ui.esc(t('loadingHelp'))}</label>
      <div class="field"><label>${ui.esc(t('stairs'))}</label>
        <input class="input" type="number" min="0" max="20" data-field="stairsFloors" value="${ui.num(state.stairsFloors)}" /></div>
    </div>
    <div class="est-line" style="margin-top:14px">
      <div class="between"><span class="tag">${ui.esc(t('wDeliveryWindow'))}</span><strong class="tnum" dir="ltr">${ui.esc(from)} — ${ui.esc(to)}</strong></div>
    </div>`;
}

function stepBody() {
  if (state.step === 1) return stepWhat();
  if (state.step === 2) return stepWhere();
  if (state.step === 3) return stepWhen();
  return `<div id="quote-result">${ui.loading()}</div>`;
}

function canNext() {
  if (state.step === 1) return itemsTotal() > 0;
  if (state.step === 2) {
    return Boolean(
      state.pickupZoneId && state.dropoffZoneId &&
      state.pickupZoneId !== state.dropoffZoneId &&
      state.pickupAddress.trim().length >= 3 && state.dropoffAddress.trim().length >= 3,
    );
  }
  if (state.step === 3) return Boolean(state.slot) && (state.day !== 'date' || Boolean(state.dayDate));
  return true;
}

let estimateSeq = 0;
async function refreshEstimate(host) {
  if (!itemsTotal()) { state.estimate = null; return; }
  const seq = ++estimateSeq;
  const zones = state.pickupZoneId && state.dropoffZoneId && state.pickupZoneId !== state.dropoffZoneId
    ? { pickupZoneId: state.pickupZoneId, dropoffZoneId: state.dropoffZoneId }
    : {};
  try {
    const res = await api('/pricing/estimate', {
      method: 'POST',
      idempotencyKey: null,
      body: { items: state.items, ...zones, needsLoadingHelp: state.needsLoadingHelp, stairsFloors: state.stairsFloors },
    });
    if (seq !== estimateSeq) return;
    state.estimate = res;
    renderWizard(host);
  } catch {
    // The price screen reports the real error; the estimate line just stays empty.
  }
}

export function renderWizard(host) {
  const w = host.querySelector('#wizard');
  if (!w) return;
  w.innerHTML = `
    <div class="card wizard">
      <div class="between"><h2>${ui.esc(t('wTitle'))}</h2><span class="badge grey tnum" dir="ltr">${ui.num(state.step)} / 4</span></div>
      ${stepper()}
      <div class="wiz-body">${stepBody()}</div>
      <div class="wiz-foot">
        ${state.step > 1 ? `<button class="btn outline" data-wiz="back">${ui.esc(t('wBack'))}</button>` : ''}
        ${state.step < 4 ? `<button class="btn lime grow" data-wiz="next"${canNext() ? '' : ' disabled'}>${ui.esc(state.step === 3 ? t('getQuote') : t('wNext'))} ${ui.arrow()}</button>` : ''}
      </div>
    </div>
    ${state.step === 4 ? '' : '<div id="quote-result"></div>'}`;
  bindWizard(host);
  if (state.step === 2) mountRouteMap(host);
  if (state.step === 4) ensureQuote(host);
}

function bindWizard(host) {
  const w = host.querySelector('#wizard');
  const rerender = () => renderWizard(host);
  w.querySelectorAll('[data-add]').forEach((b) =>
    b.addEventListener('click', () => { addItem(b.dataset.add); state.dirty = true; rerender(); refreshEstimate(host); }),
  );
  w.querySelectorAll('[data-tile]').forEach((b) =>
    b.addEventListener('click', () => {
      const delta = Number(b.dataset.delta);
      if (delta > 0) addItem(b.dataset.tile);
      else changeQty(b.dataset.tile, delta);
      state.dirty = true;
      rerender();
      refreshEstimate(host);
    }),
  );
  w.querySelectorAll('[data-day]').forEach((b) =>
    b.addEventListener('click', () => {
      state.day = b.dataset.day;
      const slots = slotsForDay(state.day);
      if (!slots.includes(state.slot)) state.slot = slots[0] || '';
      state.dirty = true;
      rerender();
    }),
  );
  w.querySelectorAll('[data-slot]').forEach((b) =>
    b.addEventListener('click', () => { state.slot = b.dataset.slot; state.dirty = true; rerender(); }),
  );
  w.querySelectorAll('[data-field]').forEach((el) => {
    const key = el.dataset.field;
    const read = () => {
      state[key] = el.type === 'checkbox' ? el.checked : el.type === 'number' ? Number(el.value || 0) : el.value;
      state.dirty = true;
    };
    if (el.tagName === 'SELECT' || el.type === 'checkbox' || el.type === 'date') {
      el.addEventListener('change', () => { read(); rerender(); refreshEstimate(host); });
    } else {
      // Typing must not repaint the step under the cursor.
      el.addEventListener('input', read);
      el.addEventListener('blur', () => { if (state.step === 2) rerender(); });
    }
  });
  const photos = w.querySelector('input[type=file]');
  photos?.addEventListener('change', () => { state.photos = photos.files ? Array.from(photos.files) : []; state.dirty = true; });
  ui.bindFileInputs(w);
  mountVoice(w, { zones: state.zones, onResult: (parsed) => applyVoice(host, parsed) });
  w.querySelector('[data-wiz="next"]')?.addEventListener('click', () => {
    if (!canNext()) return;
    state.step = Math.min(4, state.step + 1);
    renderWizard(host);
  });
  w.querySelector('[data-wiz="back"]')?.addEventListener('click', () => {
    state.step = Math.max(1, state.step - 1);
    renderWizard(host);
  });
}

/** Step four is the quote itself: the only place a quote row is created. */
async function ensureQuote(host) {
  const out = host.querySelector('#quote-result');
  if (!out) return;
  if (state.quote && !state.dirty) {
    out.innerHTML = priceScreen(state.quote);
    bindQuote(host, state.quote);
    return;
  }
  out.innerHTML = ui.loading();
  try {
    const quote = await api('/quotes', {
      method: 'POST',
      body: {
        pickupZoneId: state.pickupZoneId,
        dropoffZoneId: state.dropoffZoneId,
        pickupAddress: state.pickupAddress,
        dropoffAddress: state.dropoffAddress,
        scheduledAt: scheduledAt(),
        items: state.items,
        needsLoadingHelp: state.needsLoadingHelp,
        stairsFloors: state.stairsFloors,
        photoIds: [],
      },
    });
    for (const file of state.photos.slice(0, 4)) {
      const form = new FormData();
      form.append('photo', file);
      await api(`/quotes/${quote.quoteId}/photos`, { method: 'POST', form });
    }
    state.quote = quote;
    state.dirty = false;
    out.innerHTML = priceScreen(quote);
    bindQuote(host, quote);
  } catch (err) {
    out.innerHTML = `<div class="card"><p class="small">${ui.esc(err.message)}</p>
      <button class="btn outline" style="margin-top:12px" data-wiz="retry">${ui.esc(t('recalc'))}</button></div>`;
    out.querySelector('[data-wiz="retry"]')?.addEventListener('click', () => ensureQuote(host));
  }
}

/** The truck drawing is the load bar: the cargo box fills from the rear door, which sits on
 *  the right in Arabic so the fill runs the way the page reads. */
function truckLoad(q) {
  const volumePct = q.vehicle.volumeM3 ? (q.estimate.volumeM3 / q.vehicle.volumeM3) * 100 : 0;
  const weightPct = q.vehicle.payloadKg ? (q.estimate.weightKg / q.vehicle.payloadKg) * 100 : 0;
  const over = Boolean(q.estimate.overflow);
  const box = { x: 108, y: 18, w: 202, h: 104 };
  const inner = box.w - 6;
  const fillW = Math.max(3, (inner * Math.min(100, volumePct)) / 100);
  const fillX = box.x + box.w - 3 - fillW;
  return `
    <div class="truck-load${over ? ' over' : ''}">
      <div class="between"><span class="tag">${ui.esc(t('loadLabel'))}</span><strong class="tnum">${ui.num(Math.round(volumePct))}%</strong></div>
      <svg viewBox="0 0 320 152" aria-hidden="true">
        <rect class="truck-box" x="${box.x}" y="${box.y}" width="${box.w}" height="${box.h}" rx="5" />
        <rect class="truck-fill" x="${fillX.toFixed(1)}" y="${box.y + 3}" width="${fillW.toFixed(1)}" height="${box.h - 6}" rx="3" />
        <path class="truck-cab" d="M26 56h50l22 26v40H26z" />
        <path class="truck-window" d="M38 64h28v18H38z" />
        <circle class="truck-wheel" cx="56" cy="132" r="13" />
        <circle class="truck-wheel" cx="150" cy="132" r="13" />
        <circle class="truck-wheel" cx="250" cy="132" r="13" />
        <line class="truck-ground" x1="14" y1="146" x2="312" y2="146" />
        <text class="truck-num" x="${box.x + box.w / 2}" y="${box.y + box.h / 2 + 9}" text-anchor="middle" style="direction:ltr">${ui.num(q.estimate.volumeM3)} m³</text>
      </svg>
      <div class="weight-bar"><span style="width:${Math.min(100, Math.max(2, Math.round(weightPct)))}%"></span></div>
      <div class="between small muted" style="margin-top:6px">
        <span>${ui.esc(t('sizeDecidesClass'))}</span>
        <span>${ui.esc(t('weightLabel'))} ${ui.num(q.estimate.weightKg)} / ${ui.num(q.vehicle.payloadKg)} ${ui.esc(t('unitKg'))}</span>
      </div>
      ${over ? `<div class="over-note">${icon('bolt', 'ico sm')} <span><strong>${ui.esc(t('loadOverMax'))}</strong> — ${ui.esc(t('needsTwoTrucks'))}</span></div>` : ''}
    </div>`;
}

/**
 * The price screen, the star of the app: one number, the truck with the load in it, the
 * items as chips, the breakdown folded away, a bigger class if the load is close to the
 * ceiling, the payment method, and one accent button. No commission and no payout rows:
 * those belong to the driver's wallet, not to the customer.
 */
function priceScreen(q) {
  if (q.estimate?.overflow) {
    return `<div class="card" role="alert">${lang() === 'ar' ? 'الحمولة أكبر من سعة العربيات. راجع الكميات أو قسّمها على أكتر من نقلة.' : 'Load exceeds vehicle capacity. Review quantities or split the load.'}</div>`;
  }
  const expired = q.expiresAt ? new Date(q.expiresAt).getTime() <= Date.now() : false;
  const items = (q.estimate.items || [])
    // The estimator keeps the word the shipper used ("تلاجة", not the "أجهزة" bucket).
    .map((it) => `<span class="chip static">${ui.esc(lang() === 'ar' ? it.labelAr || tc(it.category) : it.label || it.category)}${Number(it.quantity) > 1 ? ` × ${ui.num(it.quantity)}` : ''}</span>`)
    .join('');
  const lines = q.lineItems
    .map((li) => `<div class="between small"><span class="muted">${ui.esc(ui.lineLabel(li))}</span><span class="tnum">${ui.money(li.amount)}</span></div>`)
    .join('');
  const minimum = q.minimumApplied
    ? `<div class="between small" style="margin-top:10px;padding-top:10px;border-top:1px solid var(--line);color:var(--warn)">
         <span>${ui.esc(t('minimumLine'))} ${ui.money(q.minimumFare)}</span><span class="tnum">${ui.money(q.total)}</span></div>`
    : '';
  const bigger = (q.alternatives || [])
    .map((a) => `<div class="alt-row"><span>${ui.esc(lang() === 'ar' ? a.name : a.nameEn)} <span class="tiny muted">${ui.esc(a.vehicleCode)}</span></span><span class="tnum">${ui.money(a.total)}</span></div>`)
    .join('');
  const returnLeg = q.returnLeg?.available
    ? `<div class="return-line">${icon('arrow', 'ico sm')} <span class="grow">${ui.esc(t('returnLegAvail'))} — ${ui.esc(q.returnLeg.note || t('returnLegNote'))}</span><strong class="tnum">${ui.money(q.returnLeg.priceFrom)}</strong></div>`
    : '';

  const head = expired
    ? `<div class="price-head"><div><div class="price-stale">${ui.esc(t('priceChanged'))}</div>
         <div class="small muted" style="margin-top:4px">${ui.esc(t('quoteNote'))}</div></div>
         <button class="btn outline" data-action="requote">${ui.esc(t('recalc'))}</button></div>`
    : `<div class="price-head">
         <div class="price-num">${ui.num(q.total)}<span class="cur">${lang() === 'ar' ? 'ج.م' : 'EGP'}</span></div>
         <div class="price-meta">
           <span class="badge lime">${ui.esc(ui.vehicleName(q.vehicle))}</span>
           <span class="small muted">${ui.num(q.distanceKm)} ${lang() === 'ar' ? 'كم' : 'km'}</span>
           <span class="small muted">${ui.esc(t('loadingAt'))} <span dir="ltr">${ui.esc(ui.dt(q.scheduledAt))}</span></span>
         </div>
       </div>`;

  return `
    <div class="card price-screen" id="price-screen">
      ${head}
      ${expired ? '' : truckLoad(q)}
      <div class="row wrap" style="margin-top:16px;align-items:center">
        <span class="tag">${ui.esc(t('chosenItems'))}</span>
        <div class="chips">${items}</div>
        <button class="btn ghostbtn" data-action="edit-items">${icon('chevron', 'ico sm')} ${ui.esc(t('editItems'))}</button>
      </div>
      <details class="price-details">
        <summary><span>${ui.esc(t('priceDetails'))}</span>${icon('chevron', 'ico sm')}</summary>
        <div class="stack" style="padding:12px 0">${lines}</div>
        ${minimum}
      </details>
      ${bigger ? `<div class="bigger-class"><div class="tag">${ui.esc(t('biggerClass'))}</div>${bigger}</div>` : ''}
      ${returnLeg}
      ${expired ? '' : `
      <div class="pay-row">
        <button type="button" class="chip on" data-pay="cod">${ui.esc(t('payCod'))}</button>
        <button type="button" class="chip" data-pay="online">${ui.esc(t('payOnline'))}</button>
      </div>
      <button class="btn lime big block" style="margin-top:14px" data-action="book">${ui.esc(t('bookMove'))} ${ui.arrow()}</button>
      <p class="price-fixed">${ui.esc(t('priceFixed'))}</p>`}
    </div>`;
}

function jobCard(job) {
  return `
    <div class="item clickable" data-job="${job.id}">
      <div class="top">
        <div class="route">${ui.esc(ui.zoneName(job.pickup))} <span class="arrow">${ui.arrow()}</span> ${ui.esc(ui.zoneName(job.dropoff))}</div>
        ${ui.badge(job.status)}
      </div>
      <div class="meta">
        <span>${ui.esc(ui.vehicleNameForCode(job.vehicle.code))}</span>
        <span>${ui.num(job.distanceKm)} ${lang() === 'ar' ? 'كم' : 'km'}</span>
        <span dir="ltr">${ui.esc(ui.dt(job.scheduledAt))}</span>
        ${job.driver ? `<span>${ui.esc(job.driver.name)}</span>` : ''}
      </div>
      <div class="between" style="margin-top:4px">
        <span class="money">${ui.money(job.pricing.total)}</span>
        <span class="small muted">${job.isReturnLeg ? ui.esc(t('returnLeg')) : ''}</span>
      </div>
    </div>`;
}

const ACTIVE_STATUSES = ['requested', 'assigned', 'en_route_pickup', 'at_pickup', 'loaded', 'in_transit', 'at_dropoff'];

/** The move the customer came to look at: where it is, who is driving, what to do next. */
function tripCard(job) {
  const driver = job.driver
    ? `<div class="trip-driver">
         <span class="avatar">${ui.esc(job.driver.name.slice(0, 1))}</span>
         <div class="grow"><strong>${ui.esc(job.driver.name)}</strong>
           <div class="tiny muted">${ui.esc(job.driver.plate || '')} · ${ui.esc(ui.vehicleNameForCode(job.driver.vehicleCode))}</div></div>
         <span class="badge lime">${icon('star', 'ico sm')} ${job.driver.rating ?? '—'}</span>
       </div>`
    : `<div class="small muted" style="margin-top:10px">${ui.esc(t('noDriverForClass'))}</div>`;
  return `
    <div class="card trip-card">
      <div class="between"><span class="tag">${ui.esc(t('homeTitle'))}</span>${ui.badge(job.status)}</div>
      <div class="trip-route">${ui.esc(ui.zoneName(job.pickup))} <span class="arrow">${ui.arrow()}</span> ${ui.esc(ui.zoneName(job.dropoff))}</div>
      <div class="meta"><span>${ui.esc(ui.vehicleNameForCode(job.vehicle.code))}</span><span>${ui.num(job.distanceKm)} ${lang() === 'ar' ? 'كم' : 'km'}</span><span dir="ltr">${ui.esc(ui.dt(job.scheduledAt))}</span><span class="money">${ui.money(job.pricing.total)}</span></div>
      ${job.driver ? driver : ''}
      <div class="row" style="margin-top:14px">
        <a class="btn lime grow" href="#/job/${ui.esc(job.id)}">${ui.esc(t('trackMove'))} ${ui.arrow()}</a>
        ${job.driver?.phone ? `<a class="btn outline" href="tel:${ui.esc(job.driver.phone)}">${icon('phone', 'ico sm')} ${ui.esc(t('callDriver'))}</a>` : ''}
      </div>
    </div>`;
}

function emptyTrip() {
  return `
    <div class="card empty-trip">
      ${icon('pin', 'ico lg')}
      <h3>${ui.esc(t('noActiveTrip'))}</h3>
      <p class="small muted">${ui.esc(t('noActiveBody'))}</p>
      <a class="btn lime" style="margin-top:14px" href="#/new">${ui.esc(t('startMove'))} ${ui.arrow()}</a>
    </div>`;
}

function newMoveCard() {
  return `
    <div class="card new-move">
      <div class="between"><h3>${ui.esc(t('wStart'))}</h3><span class="tag">${ui.esc(t('newMoveSub'))}</span></div>
      <div class="mini-icons">
        ${['fridge', 'washer', 'sofa', 'carton'].map((k) => `<span class="mini">${icon(k, 'ico lg')}</span>`).join('')}
      </div>
      <a class="btn lime big block" style="margin-top:14px" href="#/new">${ui.esc(t('startMove'))} ${ui.arrow()}</a>
    </div>`;
}

export async function renderShipper(host) {
  host.innerHTML = `<div class="page-head"><h1>${ui.esc(t('homeTitle'))}</h1></div>${ui.skeleton(2)}`;
  let jobs = [];
  try {
    const res = await api('/jobs');
    jobs = res.jobs;
  } catch (err) {
    host.innerHTML = `<div class="page-head"><h1>${ui.esc(err.message)}</h1></div>`;
    return;
  }
  const active = jobs.filter((j) => ACTIVE_STATUSES.includes(j.status));
  const recent = jobs.filter((j) => !ACTIVE_STATUSES.includes(j.status)).slice(0, 3);
  host.innerHTML = `
    <div class="home">
      <div class="page-head"><h1>${ui.esc(t('homeTitle'))}</h1></div>
      ${active.length ? tripCard(active[0]) : emptyTrip()}
      ${newMoveCard()}
      ${recent.length
        ? `<section class="section">
             <div class="section-head"><h2>${ui.esc(t('recentMoves'))}</h2>
               <a class="small" href="#/orders">${ui.esc(t('allMoves'))} ${ui.arrow()}</a></div>
             <div class="list">${recent.map(jobCard).join('')}</div>
           </section>`
        : ''}
    </div>`;
  host.querySelectorAll('[data-job]').forEach((el) =>
    el.addEventListener('click', () => { location.hash = `#/job/${el.dataset.job}`; }),
  );
}

/** Every move, with the filters people actually use. */
export async function renderOrders(host) {
  host.innerHTML = `<div class="page-head"><h1>${ui.esc(t('myJobs'))}</h1></div>${ui.skeleton(4)}`;
  let jobs = [];
  try {
    const res = await api('/jobs');
    jobs = res.jobs;
  } catch (err) {
    host.innerHTML = `<div class="page-head"><h1>${ui.esc(err.message)}</h1></div>`;
    return;
  }
  const filters = [
    { key: 'all', label: t('filterAll'), test: () => true },
    { key: 'active', label: t('filterActive'), test: (j) => ACTIVE_STATUSES.includes(j.status) },
    { key: 'done', label: t('filterDone'), test: (j) => ['delivered', 'completed'].includes(j.status) },
    { key: 'cancelled', label: t('filterCancelled'), test: (j) => ['cancelled', 'expired'].includes(j.status) },
  ];
  host.innerHTML = `
    <div class="page-head"><h1>${ui.esc(t('myJobs'))}</h1></div>
    <div class="chips" id="order-filters">
      ${filters.map((f, i) => `<button class="chip${i === 0 ? ' on' : ''}" data-filter="${f.key}">${ui.esc(f.label)}</button>`).join('')}
    </div>
    <div id="orders-list" style="margin-top:14px"></div>`;

  const paint = (key) => {
    const f = filters.find((x) => x.key === key) || filters[0];
    const list = jobs.filter(f.test);
    const box = host.querySelector('#orders-list');
    box.innerHTML = list.length
      ? `<div class="list">${list.map(jobCard).join('')}</div>`
      : ui.empty(t('ordersEmpty'));
    box.querySelectorAll('[data-job]').forEach((el) =>
      el.addEventListener('click', () => { location.hash = `#/job/${el.dataset.job}`; }),
    );
  };
  host.querySelectorAll('[data-filter]').forEach((b) =>
    b.addEventListener('click', () => {
      host.querySelectorAll('[data-filter]').forEach((x) => x.classList.toggle('on', x === b));
      paint(b.dataset.filter);
    }),
  );
  paint('all');
}

/** The wizard, on its own page: a move has a beginning and an end, so it is not a tab. */
export async function renderNewMove(host) {
  await loadZones();
  destroyMap();
  routeMapKey = '';
  host.innerHTML = `
    <div class="page-head"><a class="small muted" href="#/shipper">${ui.arrow()} ${ui.esc(t('homeTitle'))}</a></div>
    <div class="narrow" id="wizard"></div>`;
  state.step = 1;
  state.quote = null;
  state.dirty = true;
  renderWizard(host);
  refreshEstimate(host);
}

function zoneLabelById(id) {
  const zone = state.zones.find((z) => z.id === id);
  if (!zone) return id;
  return lang() === 'ar' ? zone.nameAr : zone.name;
}

/** Put what the sentence said into the wizard: items, zones and floors. */
function applyVoice(host, parsed) {
  const understood = parsed.items.length || parsed.pickupZoneId || parsed.dropoffZoneId || parsed.stairsFloors !== null;
  if (!understood) {
    ui.toast(t('voiceNoMatch'), 'err');
    return;
  }
  if (parsed.items.length) state.items = parsed.items;
  if (parsed.pickupZoneId) state.pickupZoneId = parsed.pickupZoneId;
  if (parsed.dropoffZoneId) state.dropoffZoneId = parsed.dropoffZoneId;
  if (parsed.stairsFloors !== null) state.stairsFloors = parsed.stairsFloors;
  state.dirty = true;
  renderWizard(host);
  refreshEstimate(host);

  const bits = [];
  if (parsed.items.length) bits.push(parsed.items.map((i) => `${ui.num(i.quantity)} ${tc(i.category)}`).join(' + '));
  if (parsed.pickupZoneId) bits.push(zoneLabelById(parsed.pickupZoneId));
  if (parsed.dropoffZoneId) bits.push(`→ ${zoneLabelById(parsed.dropoffZoneId)}`);
  if (parsed.stairsFloors !== null) bits.push(`${ui.num(parsed.stairsFloors)} ${t('stairs')}`);
  ui.toast(`${t('voiceUnderstood')}: ${bits.join(' · ')}`, 'ok');
}

function bindQuote(host, quote) {
  host.querySelector('[data-action="requote"]')?.addEventListener('click', () => {
    state.dirty = true;
    ensureQuote(host);
  });
  host.querySelector('[data-action="edit-items"]')?.addEventListener('click', () => {
    state.step = 1;
    state.dirty = true;
    renderWizard(host);
  });
  const payRow = host.querySelector('.pay-row');
  payRow?.querySelectorAll('[data-pay]').forEach((btn) =>
    btn.addEventListener('click', () => {
      payRow.querySelectorAll('[data-pay]').forEach((b) => b.classList.toggle('on', b === btn));
      state.payment = btn.dataset.pay;
    }),
  );
  host.querySelector('[data-action="book"]')?.addEventListener('click', () => openBookModal(quote));
}

function openBookModal(quote) {
  const modal = ui.modal(`
    <h2>${ui.esc(t('bookNow'))}</h2>
    <p class="muted small" style="margin-top:6px">${ui.esc(quote.vehicle.name)} · ${ui.money(quote.total)}</p>
    <form id="book-form" class="stack" style="margin-top:16px">
      <div class="two">
        <div class="field"><label>${ui.esc(t('receiver'))}</label><input class="input" name="receiverName" value="Mona Hassan" required /></div>
        <div class="field"><label>${ui.esc(t('receiverPhone'))}</label><input class="input" name="receiverPhone" value="+201000000010" required /></div>
      </div>
      <div class="between small muted"><span>${ui.esc(t('payment'))}</span><span>${ui.esc(state.payment === 'online' ? t('payOnline') : t('payCod'))}</span></div>
      <div class="field"><label>${ui.esc(t('notes') || 'Notes')}</label><input class="input" name="notes" placeholder="..." /></div>
      <div class="row">
        <button class="btn lime grow" type="submit">${ui.esc(t('confirm'))}</button>
        <button class="btn outline" type="button" data-action="close">${ui.esc(t('cancel'))}</button>
      </div>
    </form>`);
  modal.querySelector('[data-action="close"]').addEventListener('click', ui.closeModal);
  modal.querySelector('#book-form').addEventListener('submit', async (e) => {
    e.preventDefault();
    const v = ui.formValues(e.target);
    const btn = e.target.querySelector('button[type=submit]');
    btn.disabled = true;
    try {
      const job = await api('/jobs', {
        method: 'POST',
        body: {
          quoteId: quote.quoteId,
          paymentMethod: state.payment,
          receiverName: v.receiverName,
          receiverPhone: v.receiverPhone,
          notes: v.notes || undefined,
        },
      });
      ui.closeModal();
      ui.toast(t('saved'), 'ok');
      location.hash = `#/job/${job.id}`;
      renderJobDetail(document.getElementById('view'), job.id);
    } catch (err) {
      ui.toast(err.message, 'err');
      btn.disabled = false;
    }
  });
}

function adjustmentsBlock(job) {
  if (!job.adjustments || !job.adjustments.length) return '';
  return `
    <div class="card tight" style="margin-top:12px">
      <div class="tag">${ui.esc(t('adjustments'))}</div>
      <div class="stack" style="margin-top:8px">
        ${job.adjustments
          .map(
            (a) => `<div class="between small">
              <div><div>${ui.esc(a.kind)} · ${ui.money(a.amount)}</div><div class="tiny muted">${ui.esc(a.note)}</div></div>
              ${
                a.status === 'pending'
                  ? `<div class="row"><button class="btn sm lime" data-adj-ok="${ui.esc(a.id)}">${ui.esc(t('approveAdj'))}</button>
                     <button class="btn sm outline" data-adj-no="${ui.esc(a.id)}">${ui.esc(t('declineAdj'))}</button></div>`
                  : `<span class="badge ${a.status === 'approved' ? 'lime' : 'grey'}">${ui.esc(a.status)}</span>`
              }
            </div>`,
          )
          .join('')}
      </div>
    </div>`;
}

/** Four stages, plus the exact state underneath: the same tracker the receiver's link shows. */
function timeline(job) {
  return `<div class="stage-wrap">${stageTracker(job.status)}</div>`;
}

export async function renderJobDetail(host, id) {
  host.innerHTML = ui.loading();
  let job;
  try {
    job = await api(`/jobs/${id}`);
  } catch (err) {
    host.innerHTML = `<div class="page-head"><h1>${ui.esc(err.message)}</h1></div>`;
    return;
  }
  const driver = job.driver
    ? `<div class="card tight" style="margin-top:12px"><div class="between"><div><div class="tag">${ui.esc(t('driver'))}</div>
        <strong>${ui.esc(job.driver.name)}</strong><div class="small muted">${ui.esc(job.driver.plate || '')} · ${ui.esc(ui.vehicleNameForCode(job.driver.vehicleCode))}</div></div>
        <div class="right">
          <div class="badge lime">${icon('star', 'ico sm')} ${job.driver.rating ?? '—'}</div>
          ${job.driver.phone ? `<a class="btn sm outline" style="margin-top:8px" href="tel:${ui.esc(job.driver.phone)}">${icon('phone', 'ico sm')} ${ui.esc(t('callDriver'))}</a>` : ''}
        </div></div></div></div>`
    : '';

  // Once the move is over the code is spent: showing it invites a second handover.
  const otpOpen = job.podOtp && !['delivered', 'completed', 'cancelled', 'expired'].includes(job.status);
  const otp = otpOpen
    ? `<div class="card lime" style="margin-top:12px">
         <div class="between"><strong>${ui.esc(t('otp'))}</strong><span class="small">${ui.esc(t('otpHelp'))}</span></div>
         <div class="otp big">${String(job.podOtp).split('').map((d) => `<span>${ui.esc(d)}</span>`).join('')}</div>
       </div>`
    : '';

  const ratingBlock =
    job.status === 'completed'
      ? job.rating
        ? `<div class="card tight" style="margin-top:12px"><div class="between"><strong>${ui.esc(t('stars'))}</strong><span class="stars">${[1, 2, 3, 4, 5].map((n) => starIcon(n <= job.rating.stars)).join('')}</span></div>
             ${job.rating.comment ? `<p class="small muted" style="margin-top:6px">${ui.esc(job.rating.comment)}</p>` : ''}</div>`
        : `<div class="card" style="margin-top:12px"><h3>${ui.esc(t('rate'))}</h3>
             <div class="stars" id="stars" style="margin-top:10px">${[1, 2, 3, 4, 5].map((n) => `<button class="star" data-star="${n}">${starIcon(n <= 5)}</button>`).join('')}</div>
             <div class="tag" style="margin-top:12px">${ui.esc(t('ratingTagsTitle'))}</div>
             <div class="row wrap" id="rating-tags" style="margin-top:8px">
               ${RATING_TAGS.map((tag) => `<button type="button" class="btn sm outline" data-tag="${tag}" aria-pressed="false">${ui.esc(t(TAG_LABELS[tag]))}</button>`).join('')}
             </div>
             <div class="field" style="margin-top:10px"><label>${ui.esc(t('notes'))}</label><input class="input" id="rating-comment" /></div>
             <button class="btn lime" style="margin-top:10px" data-action="rate">${ui.esc(t('rate'))}</button>
           </div>`
      : '';

  const proofBlock = job.proof
    ? `<div class="card tight" style="margin-top:12px"><div class="tag">${ui.esc(t('proof'))}</div>
        <div class="photos" style="margin-top:8px">${job.proof.photos.map((p) => ui.fileImg(p, 'proof')).join('')}${ui.fileImg(job.proof.signatureUrl, 'signature')}</div>
        <div class="small muted" style="margin-top:8px">${ui.num(Math.round(job.proof.distanceM))} m · ${ui.esc(ui.dt(job.proof.createdAt))}</div></div>`
    : '';

  host.innerHTML = `
    <div class="page-head">
      <div class="between wrap">
        <div><a href="#/shipper" class="small muted">← ${ui.esc(t('myJobs'))}</a>
          <h1 style="margin-top:6px">${ui.esc(ui.zoneName(job.pickup))} <span class="arrow">${ui.arrow()}</span> ${ui.esc(ui.zoneName(job.dropoff))}</h1>
          <div class="row wrap small muted" style="margin-top:6px"><span>#${ui.esc(job.id)}</span><span>· ${ui.esc(ui.dt(job.scheduledAt))}</span><span>· ${ui.esc(job.paymentMethod === 'cod' ? t('payCod') : t('payOnline'))}</span></div>
        </div>
        <div class="right">${ui.badge(job.status)}<div class="money" style="margin-top:8px;font-size:24px">${ui.money(job.pricing.total)}</div>
          <button class="btn sm outline" style="margin-top:10px" data-action="share">${ui.esc(t('trackShare'))}</button></div>
      </div>
    </div>
    <div class="split">
      <div>
        <div class="card">
          <div class="between"><h3>${ui.esc(t('timeline'))}</h3>
            <div class="row">${job.actions.canCancel ? `<button class="btn sm danger" data-action="cancel">${ui.esc(t('cancel'))}</button>` : ''}
            ${job.returnLeg?.available && !job.returnLegJobId && !['completed', 'cancelled'].includes(job.status) ? `<button class="btn sm outline" data-action="return-leg">${ui.esc(t('addReturnLeg'))}</button>` : ''}</div>
          </div>
          ${timeline(job)}
        </div>
        ${otp}
    ${job.status === 'delivered' ? `<button class="btn" data-confirm-receipt>${lang() === 'ar' ? 'أكّد الاستلام' : 'Confirm receipt'}</button>` : ''}
        ${driver}
        ${proofBlock}
        ${adjustmentsBlock(job)}
        ${ratingBlock}
        ${job.returnLegJobId ? `<div class="card tight" style="margin-top:12px"><div class="between"><strong>${ui.esc(t('returnLeg'))}</strong><a class="btn sm outline" href="#/job/${job.returnLegJobId}">${ui.esc(job.returnLegJobId)}</a></div></div>` : ''}
      </div>
      <div>
        <div class="card">
          <div class="tag">${ui.esc(t('priceDetails'))}</div>
          <div class="stack" style="margin-top:10px">
            ${job.pricing.lineItems.map((li) => `<div class="between small"><span class="muted">${ui.esc(ui.lineLabel(li))}</span><span>${ui.money(li.amount)}</span></div>`).join('')}
          </div>
          <div class="between" style="margin-top:10px;padding-top:10px;border-top:1px solid var(--line)"><strong>${ui.esc(t('total'))}</strong><strong>${ui.money(job.pricing.total)}</strong></div>
          <div class="between small muted" style="margin-top:8px"><span>${ui.esc(t('commission'))}</span><span>${ui.money(job.pricing.commission)}</span></div>
          <div class="between small muted"><span>${ui.esc(t('payout'))}</span><span>${ui.money(job.pricing.driverPayout)}</span></div>
        </div>
        <div class="card" style="margin-top:14px">
          <div class="tag">${ui.esc(t('items'))}</div>
          <div class="stack" style="margin-top:8px">${job.items.map((i) => `<div class="between small"><span>${ui.esc(tc(i.category))}</span><span class="muted">${ui.num(i.quantity)} · ${ui.num(i.volumeM3)} m³</span></div>`).join('')}</div>
          <div class="tag" style="margin-top:14px">${ui.esc(t('receiver'))}</div>
          <div class="small" style="margin-top:4px">${ui.esc(job.receiver.name)} · ${ui.esc(job.receiver.phone)}</div>
          <div class="tag" style="margin-top:14px">${ui.esc(t('address'))}</div>
          <div class="small" style="margin-top:4px"><span dir="auto">${ui.esc(job.pickup.address || '—')}</span><br/><span dir="auto">${ui.esc(job.dropoff.address || '—')}</span></div>
        </div>
      </div>
    </div>`;

  // Proof photos live behind auth, so they are fetched with the token, not by <img src>.
  void hydrateFiles(host);

  if (job.status === 'completed' && !job.rating) {
    let stars = 5;
    host.querySelectorAll('[data-star]').forEach((btn) => {
      btn.classList.toggle('on', Number(btn.dataset.star) <= stars);
      btn.addEventListener('click', () => {
        stars = Number(btn.dataset.star);
        host.querySelectorAll('[data-star]').forEach((b) => b.classList.toggle('on', Number(b.dataset.star) <= stars));
      });
    });
    // The shipper picks the tags; nothing is filled in on their behalf.
    const chosen = new Set();
    host.querySelectorAll('[data-tag]').forEach((btn) =>
      btn.addEventListener('click', () => {
        const tag = btn.dataset.tag;
        if (chosen.has(tag)) chosen.delete(tag);
        else chosen.add(tag);
        btn.classList.toggle('on', chosen.has(tag));
        btn.setAttribute('aria-pressed', chosen.has(tag) ? 'true' : 'false');
      }),
    );
    host.querySelector('[data-action="rate"]').addEventListener('click', async () => {
      try {
        await api(`/jobs/${job.id}/rating`, {
          method: 'POST',
          body: { stars, tags: [...chosen], comment: host.querySelector('#rating-comment').value || undefined },
        });
        ui.toast(t('saved'), 'ok');
        renderJobDetail(host, job.id);
      } catch (err) { ui.toast(err.message, 'err'); }
    });
  }

  host.querySelectorAll('[data-adj-ok],[data-adj-no]').forEach((btn) =>
    btn.addEventListener('click', async () => {
      const id = btn.dataset.adjOk || btn.dataset.adjNo;
      try {
        await api(`/jobs/${job.id}/adjustment/${id}/decide`, {
          method: 'POST',
          body: { approve: Boolean(btn.dataset.adjOk) },
        });
        ui.toast(t('saved'), 'ok');
        renderJobDetail(host, job.id);
      } catch (err) { ui.toast(err.message, 'err'); }
    }),
  );

  host.querySelector('[data-action="share"]')?.addEventListener('click', () => {
    // The link's credential is the job's tracking token, never the job id: the id is what
    // every driver the job was offered to already knows.
    const url = `${location.origin}/#/track/${job.trackingToken ?? ''}`;
    const m = ui.modal(`<h2>${ui.esc(t('trackShare'))}</h2>
      <p class="small muted" style="margin-top:6px">${ui.esc(t('trackShareBody'))}</p>
      <input class="input" id="track-url" readonly value="${ui.esc(url)}" style="margin-top:12px" />
      <div class="row wrap" style="margin-top:14px">
        <button class="btn lime grow" data-action="copy">${ui.esc(t('copyLink'))}</button>
        <a class="btn outline" href="${ui.esc(url)}" target="_blank" rel="noopener">${ui.esc(t('openLink'))}</a>
      </div>
      <button class="btn ghostbtn block" style="margin-top:8px" data-action="close">${ui.esc(t('closeLabel'))}</button>`);
    m.querySelector('[data-action="close"]').addEventListener('click', ui.closeModal);
    m.querySelector('[data-action="copy"]').addEventListener('click', async () => {
      try {
        await navigator.clipboard.writeText(url);
        ui.toast(t('linkCopied'), 'ok');
      } catch {
        m.querySelector('#track-url').select();
        ui.toast(t('linkCopied'), 'ok');
      }
    });
  });

  host.querySelector('[data-confirm-receipt]')?.addEventListener('click', async (event) => {
    const button = event.currentTarget;
    if (!window.confirm(lang() === 'ar' ? 'استلمت حاجتك كاملة وسليمة؟' : 'Received everything in good condition?')) return;
    button.disabled = true;
    try {
      await api(`/jobs/${id}/confirm-receipt`, { method: 'POST', body: {} });
      await renderJobDetail(host, id);
    } catch (err) { button.disabled = false; ui.toast(err.message, 'err'); }
  });
  host.querySelector('[data-action="cancel"]')?.addEventListener('click', async () => {
    let preview;
    try { preview = await api(`/jobs/${job.id}/cancel-preview`); }
    catch (err) { ui.toast(err.message, 'err'); return; }
    const ar = lang() === 'ar';
    const m = ui.modal(`<h2>${ui.esc(t('cancel'))}</h2>
      <p>${ar ? 'إجمالي رسوم الإلغاء' : 'Cancellation total'} ${ui.money(preview.charge)}</p>
      ${preview.includesFreeReturn ? (ar ? 'رحلة الرجوع هتتلغي بدون رسوم إضافية.' : 'Return leg also cancelled at no extra cost.') : ''}
      ${preview.returnRequired ? (ar ? 'البضاعة هترجع لمكان التحميل.' : 'Goods must return to pickup.') : ''}
      <div class="field" style="margin-top:12px"><label>${ui.esc(t('cancelReason'))}</label><input class="input" id="cancel-reason" value="${ui.esc(t('cancelReasonDefault'))}" /></div>
      <div class="row" style="margin-top:14px"><button class="btn danger grow" data-action="do-cancel">${ui.esc(t('confirm'))}</button>
      <button class="btn outline" data-action="close">${ui.esc(t('cancel'))}</button></div>`);
    m.querySelector('[data-action="close"]').addEventListener('click', ui.closeModal);
    m.querySelector('[data-action="do-cancel"]').addEventListener('click', async () => {
      try {
        await api(`/jobs/${job.id}/cancel`, { method: 'POST', body: { revision: preview.revision, reason: m.querySelector('#cancel-reason').value } });
        ui.closeModal();
        ui.toast(t('saved'), 'ok');
        renderJobDetail(host, job.id);
      } catch (err) { ui.toast(err.message, 'err'); }
    });
  });

  host.querySelector('[data-action="return-leg"]')?.addEventListener('click', () => {
    const when = new Date(Date.now() + 2 * 86_400_000).toISOString().slice(0, 16);
    const m = ui.modal(`<h2>${ui.esc(t('addReturnLeg'))}</h2>
      <p class="small muted" style="margin-top:6px">${ui.esc(job.returnLeg.note || '')}</p>
      <div class="field" style="margin-top:12px"><label>${ui.esc(t('when'))}</label><input class="input" type="datetime-local" id="leg-when" value="${when}" /></div>
      <div class="row" style="margin-top:14px"><button class="btn lime grow" data-action="do-leg">${ui.esc(t('confirm'))}</button>
      <button class="btn outline" data-action="close">${ui.esc(t('cancel'))}</button></div>`);
    m.querySelector('[data-action="close"]').addEventListener('click', ui.closeModal);
    m.querySelector('[data-action="do-leg"]').addEventListener('click', async () => {
      try {
        const leg = await api(`/jobs/${job.id}/return-leg`, {
          method: 'POST',
          body: {
            pickupZoneId: job.dropoff.zoneId,
            dropoffZoneId: job.pickup.zoneId,
            scheduledAt: new Date(m.querySelector('#leg-when').value).toISOString(),
          },
        });
        ui.closeModal();
        ui.toast(t('saved'), 'ok');
        location.hash = `#/job/${leg.id}`;
        renderJobDetail(host, leg.id);
      } catch (err) { ui.toast(err.message, 'err'); }
    });
  });
}
