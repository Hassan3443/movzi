import { api, hydrateFiles } from './api.js';
import { t, tc, lang } from './i18n.js';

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
import { voiceBar, mountVoice } from './voice.js';

const CATS = ['furniture', 'appliance', 'cartons', 'stock', 'electronics', 'mattress', 'building_materials', 'other'];
const state = { items: [{ category: 'appliance', quantity: 1 }], quote: null, photos: [], zones: [], payment: 'cod' };

async function loadZones() {
  if (!state.zones.length) state.zones = await api('/zones');
  return state.zones;
}

function zoneOptions(selected) {
  return state.zones
    .map((z) => `<option value="${z.id}" ${selected === z.id ? 'selected' : ''}>${ui.esc(lang() === 'ar' ? z.nameAr : z.name)} · ${ui.esc(ui.cityText(z.city))}</option>`)
    .join('');
}

function repaintItems(host) {
  const field = host.querySelector('#items-editor');
  if (field) field.innerHTML = `<label>${ui.esc(t('whatMoving'))}</label>${itemsEditor()}`;
}

function itemsEditor() {
  return `
    <div class="stack">
      <div class="chips" id="cat-chips">
        ${CATS.map((c) => `<button type="button" class="chip" data-cat="${c}">+ ${ui.esc(tc(c))}</button>`).join('')}
      </div>
      <div class="list" id="item-list">
        ${state.items
          .map(
            (it, i) => `
          <div class="item tight row between">
            <strong>${ui.esc(tc(it.category))}</strong>
            <div class="row">
              <button type="button" class="btn sm outline" data-qty="${i}" data-delta="-1">−</button>
              <span style="min-width:28px;text-align:center;font-weight:700">${ui.num(it.quantity)}</span>
              <button type="button" class="btn sm outline" data-qty="${i}" data-delta="1">+</button>
            </div>
          </div>`,
          )
          .join('')}
      </div>
    </div>`;
}

function newRequestCard() {
  const tomorrow = new Date(Date.now() + 86_400_000);
  tomorrow.setMinutes(0, 0, 0);
  const local = new Date(tomorrow.getTime() - tomorrow.getTimezoneOffset() * 60000).toISOString().slice(0, 16);
  return `
    <div class="card">
      <div class="between"><h2>${ui.esc(t('newRequest'))}</h2><span class="badge lime">${ui.esc(t('heroBadge'))}</span></div>
      <form id="request-form" class="stack" style="margin-top:16px">
        ${voiceBar()}
        <div class="field" id="items-editor"><label>${ui.esc(t('whatMoving'))}</label>${itemsEditor()}</div>
        <div class="two">
          <div class="field"><label>${ui.esc(t('pickupZone'))}</label><select class="input" name="pickupZoneId">${zoneOptions('zn_nasr_city')}</select></div>
          <div class="field"><label>${ui.esc(t('dropoffZone'))}</label><select class="input" name="dropoffZoneId">${zoneOptions('zn_heliopolis')}</select></div>
        </div>
        <div class="two">
          <div class="field"><label>${ui.esc(t('address'))} — ${ui.esc(t('from'))}</label><input class="input" name="pickupAddress" value="12 Abbas El Akkad, Nasr City" /></div>
          <div class="field"><label>${ui.esc(t('address'))} — ${ui.esc(t('to'))}</label><input class="input" name="dropoffAddress" value="5 Baghdad St, Heliopolis" /></div>
        </div>
        <div class="two">
          <div class="field"><label>${ui.esc(t('when'))}</label><input class="input" type="datetime-local" name="scheduledAt" value="${local}" /></div>
          <div class="field"><label>${ui.esc(t('stairs'))}</label><input class="input" type="number" min="0" max="20" name="stairsFloors" value="0" /></div>
        </div>
        <div class="two">
          <label class="row" style="gap:8px"><input type="checkbox" name="needsLoadingHelp" /> ${ui.esc(t('loadingHelp'))}</label>
          <div class="field"><label>${ui.esc(t('photos'))}</label><div>${ui.fileInput('quote-photos', t('choosePhotos'))}</div></div>
        </div>
        <button class="btn lime big block" type="submit">${ui.esc(t('getQuote'))} ${ui.arrow()}</button>
      </form>
    </div>`;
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
  const expired = q.expiresAt ? new Date(q.expiresAt).getTime() <= Date.now() : false;
  const items = (q.estimate.items || [])
    .map((it) => `<span class="chip static">${ui.esc(tc(it.category))}${Number(it.quantity) > 1 ? ` × ${ui.num(it.quantity)}` : ''}</span>`)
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
        <div class="route">${ui.esc(ui.zoneName(job.pickup))} <span class="arrow">→</span> ${ui.esc(ui.zoneName(job.dropoff))}</div>
        ${ui.badge(job.status)}
      </div>
      <div class="meta">
        <span>${ui.esc(job.vehicle.code)}</span>
        <span>${ui.num(job.distanceKm)} ${lang() === 'ar' ? 'كم' : 'km'}</span>
        <span>${ui.esc(ui.dt(job.scheduledAt))}</span>
        ${job.driver ? `<span>${ui.esc(job.driver.name)}</span>` : ''}
      </div>
      <div class="between" style="margin-top:4px">
        <span class="money">${ui.money(job.pricing.total)}</span>
        <span class="small muted">${job.isReturnLeg ? ui.esc(t('returnLeg')) : ''}</span>
      </div>
    </div>`;
}

async function renderList(host) {
  const res = await api('/jobs');
  const wrap = host.querySelector('#my-jobs');
  if (!wrap) return;
  wrap.innerHTML = res.jobs.length ? `<div class="list">${res.jobs.map(jobCard).join('')}</div>` : ui.empty();
  wrap.querySelectorAll('[data-job]').forEach((el) =>
    el.addEventListener('click', () => { location.hash = `#/job/${el.dataset.job}`; }),
  );
}

export async function renderShipper(host, params = {}) {
  if (params.jobId) return renderJobDetail(host, params.jobId);
  await loadZones();
  host.innerHTML = `
    <div class="page-head"><h1>${ui.esc(t('shipper'))}</h1><p class="muted">${ui.esc(t('heroSub'))}</p></div>
    <div class="split">
      <div id="quote-area">${newRequestCard()}<div id="quote-result"></div></div>
      <div class="card">
        <div class="between"><h3>${ui.esc(t('myJobs'))}</h3></div>
        <div id="my-jobs" style="margin-top:12px">${ui.loading()}</div>
      </div>
    </div>`;

  mountVoice(host, {
    zones: state.zones,
    onResult: (parsed) => applyVoice(host, parsed),
  });

  ui.bindFileInputs(host);
  host.querySelector('#request-form').addEventListener('submit', async (e) => {
    e.preventDefault();
    const form = e.target;
    const values = ui.formValues(form);
    const fileInput = form.querySelector('input[type=file]');
    state.photos = fileInput?.files ? Array.from(fileInput.files) : [];
    const btn = form.querySelector('button[type=submit]');
    btn.disabled = true;
    btn.textContent = t('loading');
    try {
      const quote = await api('/quotes', {
        method: 'POST',
        body: {
          pickupZoneId: values.pickupZoneId,
          dropoffZoneId: values.dropoffZoneId,
          pickupAddress: values.pickupAddress,
          dropoffAddress: values.dropoffAddress,
          scheduledAt: new Date(values.scheduledAt).toISOString(),
          items: state.items,
          needsLoadingHelp: Boolean(values.needsLoadingHelp),
          stairsFloors: Number(values.stairsFloors || 0),
          photoIds: [],
        },
      });
      for (const file of state.photos.slice(0, 4)) {
        const form = new FormData();
        form.append('photo', file);
        await api(`/quotes/${quote.quoteId}/photos`, { method: 'POST', form });
      }
      state.quote = quote;
      const result = host.querySelector('#quote-result');
      result.innerHTML = priceScreen(quote);
      bindQuote(host, quote);
      result.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
    } catch (err) {
      ui.toast(err.message, 'err');
    } finally {
      btn.disabled = false;
      btn.textContent = `${t('getQuote')} ${ui.arrow()}`;
    }
  });

  host.querySelector('#request-form').addEventListener('click', (e) => {
    const add = e.target.closest('[data-cat]');
    if (add) {
      const category = add.dataset.cat;
      const existing = state.items.find((i) => i.category === category);
      if (existing) existing.quantity += 1;
      else state.items.push({ category, quantity: 1 });
      repaintItems(host);
      return;
    }
    const qty = e.target.closest('[data-qty]');
    if (qty) {
      const i = Number(qty.dataset.qty);
      state.items[i].quantity += Number(qty.dataset.delta);
      if (state.items[i].quantity < 1) state.items[i].quantity = 1;
      repaintItems(host);
    }
  });

  renderList(host);
}

function zoneLabelById(id) {
  const zone = state.zones.find((z) => z.id === id);
  if (!zone) return id;
  return lang() === 'ar' ? zone.nameAr : zone.name;
}

/** Put what the sentence said into the form the shipper already has on screen. */
function applyVoice(host, parsed) {
  const understood = parsed.items.length || parsed.pickupZoneId || parsed.dropoffZoneId || parsed.stairsFloors !== null;
  if (!understood) {
    ui.toast(t('voiceNoMatch'), 'err');
    return;
  }
  const form = host.querySelector('#request-form');
  if (parsed.items.length) state.items = parsed.items;
  if (parsed.pickupZoneId) form.querySelector('[name=pickupZoneId]').value = parsed.pickupZoneId;
  if (parsed.dropoffZoneId) form.querySelector('[name=dropoffZoneId]').value = parsed.dropoffZoneId;
  if (parsed.stairsFloors !== null) form.querySelector('[name=stairsFloors]').value = String(parsed.stairsFloors);
  repaintItems(host);

  const bits = [];
  if (parsed.items.length) bits.push(parsed.items.map((i) => `${ui.num(i.quantity)} ${tc(i.category)}`).join(' + '));
  if (parsed.pickupZoneId) bits.push(zoneLabelById(parsed.pickupZoneId));
  if (parsed.dropoffZoneId) bits.push(`→ ${zoneLabelById(parsed.dropoffZoneId)}`);
  if (parsed.stairsFloors !== null) bits.push(`${ui.num(parsed.stairsFloors)} ${t('stairs')}`);
  ui.toast(`${t('voiceUnderstood')}: ${bits.join(' · ')}`, 'ok');
}

function bindQuote(host, quote) {
  const backToForm = () => host.querySelector('#request-form')?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  host.querySelector('[data-action="requote"]')?.addEventListener('click', () => {
    host.querySelector('#quote-result').innerHTML = '';
    state.quote = null;
    backToForm();
  });
  host.querySelector('[data-action="edit-items"]')?.addEventListener('click', backToForm);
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

const FLOW = ['requested', 'assigned', 'en_route_pickup', 'at_pickup', 'loaded', 'in_transit', 'at_dropoff', 'delivered', 'completed'];

function timeline(job) {
  const currentIdx = FLOW.indexOf(job.status);
  const at = {
    requested: job.createdAt,
    assigned: job.assignedAt,
    loaded: job.pickedUpAt,
    delivered: job.deliveredAt,
    completed: job.completedAt,
  };
  return `
    <div class="timeline">
      ${FLOW.map((s, i) => {
        // Only the steps behind the current one are done; the current one is a ring.
        const done = currentIdx > i;
        return `<div class="step ${done ? 'done' : ''} ${currentIdx === i ? 'now' : ''}">
          <div class="marker">${done ? icon('check', 'ico sm') : currentIdx === i ? '<i class="dotline"></i>' : i + 1}</div>
          <div><div class="label">${ui.esc(ui.statusText ? ui.statusText(s) : s)}</div>
          <div class="when">${at[s] ? ui.esc(ui.dt(at[s])) : ''}</div></div>
        </div>`;
      }).join('')}
    </div>`;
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
        <strong>${ui.esc(job.driver.name)}</strong><div class="small muted">${ui.esc(job.driver.plate || '')} · ${ui.esc(job.driver.vehicleCode || '')}</div></div>
        <div class="right"><div class="badge lime">${icon('star', 'ico sm')} ${job.driver.rating ?? '—'}</div></div></div></div>`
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
    const url = `${location.origin}/#/track/${job.id}`;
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

  host.querySelector('[data-action="cancel"]')?.addEventListener('click', () => {
    const m = ui.modal(`<h2>${ui.esc(t('cancel'))}</h2>
      <div class="field" style="margin-top:12px"><label>${ui.esc(t('cancelReason'))}</label><input class="input" id="cancel-reason" value="${ui.esc(t('cancelReasonDefault'))}" /></div>
      <div class="row" style="margin-top:14px"><button class="btn danger grow" data-action="do-cancel">${ui.esc(t('confirm'))}</button>
      <button class="btn outline" data-action="close">${ui.esc(t('cancel'))}</button></div>`);
    m.querySelector('[data-action="close"]').addEventListener('click', ui.closeModal);
    m.querySelector('[data-action="do-cancel"]').addEventListener('click', async () => {
      try {
        await api(`/jobs/${job.id}/cancel`, { method: 'POST', body: { reason: m.querySelector('#cancel-reason').value } });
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
