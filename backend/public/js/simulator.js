import { api, demoAccounts, tokenFor, store } from './api.js';
import { t, lang, statusText, tc, vehicleLabel } from './i18n.js';
import { vehicleSvg } from './icons.js';
import * as ui from './ui.js';

/**
 * The split-screen simulator: one page, three signed-in demo users.
 *
 * The shipper pane books a real job, the driver pane takes it and drives it to
 * proof of delivery, and the ops bar reads the same server numbers the ops
 * dashboard reads. Nothing here is mocked: every button is an API call, and the
 * panes re-read the job after each one, so the two sides cannot drift.
 */
const CATS = ['furniture', 'appliance', 'cartons', 'stock', 'electronics', 'mattress', 'building_materials', 'other'];
const NEXT = {
  assigned: 'en_route_pickup',
  en_route_pickup: 'at_pickup',
  at_pickup: 'loaded',
  loaded: 'in_transit',
  in_transit: 'at_dropoff',
};
/** The seeded approved driver for each class (seed/data.ts), one per class. */
const DRIVER_BY_CLASS = { V0: '+201000000044', V1: '+201000000020', V4: '+201000000045', V2: '+201000000021', V3: '+201000000022' };
const ACTIVE = ['assigned', 'en_route_pickup', 'at_pickup', 'loaded', 'in_transit', 'at_dropoff'];

const state = {
  booting: true,
  error: '',
  tokens: { shipper: '', driver: '' },
  driverPhone: '',
  driverUserId: '',
  driverName: '',
  zones: [],
  items: [{ category: 'appliance', quantity: 1 }],
  pickupZoneId: '',
  dropoffZoneId: '',
  stairs: 0,
  loadingHelp: false,
  quote: null,
  jobId: '',
  job: null,
  stats: null,
  tab: 'shipper',
};

const zoneName = (zone) => (lang() === 'ar' ? zone.nameAr : zone.name);

async function ensureDriver(vehicleCode) {
  const phone = DRIVER_BY_CLASS[vehicleCode];
  if (!phone) throw new Error(`No seeded driver for ${vehicleCode}`);
  if (state.driverPhone === phone && state.tokens.driver) return state.tokens.driver;
  const out = await tokenFor(phone);
  state.tokens.driver = out.token;
  state.driverPhone = phone;
  state.driverUserId = out.user.id;
  state.driverName = out.user.name;
  return state.tokens.driver;
}

function opsBar() {
  const s = state.stats;
  const job = state.job;
  const cell = (label, value, foot) => `
    <div class="sim-kpi"><div class="label">${ui.esc(label)}</div><div class="value">${value}</div><div class="foot">${ui.esc(foot || '')}</div></div>`;
  return `
    <div class="sim-ops-bar">
      ${cell(t('simGmv'), s ? ui.money(s.gmv) : '—', s ? `${ui.num(s.completedJobs)} ${t('completed')}` : '')}
      ${cell(t('simCommission'), s ? ui.money(s.commission) : '—', s ? `${ui.pct(s.takeRatePct)}%` : '')}
      ${cell(t('simState'), job ? ui.badge(job.status) : ui.esc(t('simNoJob')), job ? `#${ui.esc(job.id.slice(-6))}` : '')}
      <div class="sim-kpi"><div class="label">${ui.esc(t('inFlight'))}</div>
        <div class="value">${s ? ui.num(s.jobsInFlight) : '—'}</div>
        <div class="foot">${ui.esc(t('simOps'))}</div></div>
    </div>`;
}

function itemsEditor() {
  return `
    <div class="chips" id="sim-chips">
      ${CATS.map((c) => `<button type="button" class="chip" data-cat="${c}">+ ${ui.esc(tc(c))}</button>`).join('')}
    </div>
    <div class="list" style="margin-top:10px">
      ${state.items
        .map(
          (it, i) => `
        <div class="item tight between">
          <strong>${ui.esc(tc(it.category))}</strong>
          <div class="row">
            <button type="button" class="btn sm outline" data-qty="${i}" data-delta="-1">−</button>
            <span style="min-width:26px;text-align:center;font-weight:700" class="tnum">${ui.num(it.quantity)}</span>
            <button type="button" class="btn sm outline" data-qty="${i}" data-delta="1">+</button>
          </div>
        </div>`,
        )
        .join('')}
    </div>`;
}

function shipperForm() {
  const options = (selected) =>
    state.zones
      .map((z) => `<option value="${ui.esc(z.id)}" ${selected === z.id ? 'selected' : ''}>${ui.esc(zoneName(z))} · ${ui.esc(z.city)}</option>`)
      .join('');
  return `
    <div class="section-head"><h3>${ui.esc(t('simShipper'))}</h3><span class="tag">${ui.esc(t('simNewMove'))}</span></div>
    <div class="field"><label>${ui.esc(t('whatMoving'))}</label>${itemsEditor()}</div>
    <div class="two" style="margin-top:12px">
      <div class="field"><label>${ui.esc(t('pickupZone'))}</label><select class="input" id="sim-pickup">${options(state.pickupZoneId)}</select></div>
      <div class="field"><label>${ui.esc(t('dropoffZone'))}</label><select class="input" id="sim-dropoff">${options(state.dropoffZoneId)}</select></div>
    </div>
    <div class="two" style="margin-top:12px">
      <div class="field"><label>${ui.esc(t('stairs'))}</label><input class="input" type="number" min="0" max="20" id="sim-stairs" value="${state.stairs}" /></div>
      <label class="row" style="gap:8px;align-items:center"><input type="checkbox" id="sim-loading" ${state.loadingHelp ? 'checked' : ''} /> ${ui.esc(t('loadingHelp'))}</label>
    </div>
    <button class="btn lime block" style="margin-top:14px" data-action="quote">${ui.esc(t('getQuote'))} ${ui.arrow()}</button>
    <div id="sim-quote"></div>`;
}

function quoteBlock() {
  const q = state.quote;
  if (!q) return '';
  return `
    <div class="card dark" style="margin-top:14px">
      <div class="between">
        <div class="row" style="gap:10px">
          <span class="veh-ico-wrap">${vehicleSvg(q.vehicle.code)}</span>
          <div>
            <div class="tag">${ui.esc(t('recommended'))}</div>
            <strong>${ui.esc(vehicleLabel(q.vehicle.code))}</strong>
          </div>
        </div>
        <div class="right"><div class="tag">${ui.esc(t('total'))}</div>
          <div class="tnum" style="font-size:26px;font-weight:800;color:var(--lime)">${ui.money(q.total)}</div></div>
      </div>
      <div class="row wrap small" style="margin-top:10px;color:#9DBBAE">
        <span>${ui.esc(t('distance'))}: <span class="tnum">${ui.num(q.distanceKm)}</span> ${lang() === 'ar' ? 'كم' : 'km'}</span>
        <span>· <span class="tnum">${ui.num(q.estimate.volumeM3)}</span> m³</span>
        <span>· <span class="tnum">${ui.num(q.estimate.weightKg)}</span> kg</span>
      </div>
      <button class="btn lime block" style="margin-top:14px" data-action="book">${ui.esc(t('simBook'))} ${ui.arrow()}</button>
    </div>`;
}

function shipperJobView() {
  const job = state.job;
  if (!job) return ui.loading();
  const flow = ['requested', 'assigned', 'en_route_pickup', 'at_pickup', 'loaded', 'in_transit', 'at_dropoff', 'delivered', 'completed'];
  const at = flow.indexOf(job.status);
  const live = !['completed', 'cancelled', 'expired'].includes(job.status);
  const otp = job.podOtp && live
    ? `<div class="track-otp" style="margin-top:14px">
         <div class="tag">${ui.esc(t('otp'))}</div>
         <div class="otp big">${String(job.podOtp).split('').map((d) => `<span>${ui.esc(d)}</span>`).join('')}</div>
         <p class="tiny muted">${ui.esc(t('simOtpHint'))}</p>
       </div>`
    : '';
  return `
    <div class="section-head"><h3>${ui.esc(t('simShipper'))}</h3>${ui.badge(job.status)}</div>
    <div class="route">${ui.esc(ui.zoneName(job.pickup))} <span class="arrow">→</span> ${ui.esc(ui.zoneName(job.dropoff))}</div>
    <div class="row wrap small muted" style="margin-top:6px">
      <span>#${ui.esc(job.id.slice(-6))}</span>
      <span>· ${ui.esc(vehicleLabel(job.vehicle.code))}</span>
      <span>· <span class="tnum">${ui.money(job.pricing.total)}</span></span>
    </div>
    <ol class="track-steps" style="margin-top:14px">
      ${flow
        .map((s, i) => `<li class="${i < at ? 'done' : ''} ${i === at ? 'now' : ''}">${ui.esc(statusText(s))}</li>`)
        .join('')}
    </ol>
    ${otp}
    ${job.status === 'delivered' ? `<button class="btn" data-confirm-receipt>${lang() === 'ar' ? 'أكّد الاستلام' : 'Confirm receipt'}</button>` : ''}
    <div class="row wrap" style="margin-top:16px">
      <a class="btn outline" href="#/track/${ui.esc(job.trackingToken ?? '')}" target="_blank" rel="noopener">${ui.esc(t('trackShare'))}</a>
      <button class="btn lime sm" data-action="reset">${ui.esc(t('simReset'))}</button>
    </div>`;
}

function driverView() {
  const job = state.job;
  if (!job) return `<div class="section-head"><h3>${ui.esc(t('simDriver'))}</h3></div>${ui.empty(t('simWaiting'))}`;
  const mine = job.driverId && job.driverId === state.driverUserId;
  const head = `<div class="section-head"><h3>${ui.esc(t('simDriver'))}</h3>${ui.badge(job.status)}</div>`;

  if (job.status === 'requested') {
    if (!state.driverUserId) return `${head}${ui.empty(t('simWaiting'))}`;
    return `${head}
      <div class="item">
        <div class="between"><div class="route">${ui.esc(ui.zoneName(job.pickup))} <span class="arrow">${ui.arrow()}</span> ${ui.esc(ui.zoneName(job.dropoff))}</div>
          <span class="money lime tnum">${ui.money(job.pricing.driverPayout)}</span></div>
        <div class="meta">
          <span>${ui.esc(vehicleLabel(job.vehicle.code))}</span>
          <span class="tnum">${ui.num(job.distanceKm)} ${lang() === 'ar' ? 'كم' : 'km'}</span>
          <span>${ui.esc(ui.dt(job.scheduledAt))}</span>
        </div>
        <div class="row" style="margin-top:8px">
          <button class="btn lime grow" data-action="accept">${ui.esc(t('simAccept'))}</button>
        </div>
        <div class="tiny muted" style="margin-top:6px">${ui.esc(state.driverName)}</div>
      </div>`;
  }

  if (!mine) {
    return `${head}<p class="small muted">${ui.esc(t('trackNoDriver'))}</p>`;
  }

  if (job.status === 'cancelled') {
    return `${head}<p class="small muted">${ui.esc(job.cancelReason || '')}</p>`;
  }

  if (job.status === 'completed' || job.status === 'delivered') {
    return `${head}
      <div class="card tight" style="background:#F0FAD2;border-color:transparent">
        <div class="between"><strong>${ui.esc(job.status === 'delivered' ? (lang() === 'ar' ? 'في انتظار تأكيد العميل' : 'Awaiting customer confirmation') : t('completed'))}</strong><span class="tnum">${ui.money(job.pricing.driverPayout)}</span></div>
        <div class="tiny muted" style="margin-top:4px">${ui.esc(t('payout'))}</div>
      </div>`;
  }

  const next = NEXT[job.status];
  const pod = job.status === 'at_dropoff';
  return `${head}
    <div class="route">${ui.esc(ui.zoneName(job.pickup))} <span class="arrow">${ui.arrow()}</span> ${ui.esc(ui.zoneName(job.dropoff))}</div>
    <div class="meta" style="margin-top:8px">
      <span>${ui.esc(t('receiver'))}: ${ui.esc(job.receiver.name)}</span>
      <span>${ui.esc(t('payout'))}: <strong class="tnum">${ui.money(job.pricing.driverPayout)}</strong></span>
    </div>
    <div class="row wrap" style="margin-top:14px">
      ${next ? `<button class="btn lime" data-action="advance" data-to="${next}">${ui.esc(statusText(next))} <span class="arrow">${ui.arrow()}</span></button>` : ''}
      ${pod ? `<button class="btn" data-action="pod">${ui.esc(t('simPod'))}</button>` : ''}
    </div>
    ${pod ? `<p class="tiny muted" style="margin-top:10px">${ui.esc(t('proof'))}</p>` : ''}`;
}

function paint() {
  const ops = document.getElementById('sim-ops');
  if (ops) ops.innerHTML = opsBar();
  const shipper = document.getElementById('sim-shipper');
  if (shipper) {
    shipper.innerHTML = state.job ? shipperJobView() : shipperForm();
    if (!state.job) {
      bindForm();
      const q = document.getElementById('sim-quote');
      if (q) q.innerHTML = quoteBlock();
    }
    bindShipperActions();
  }
  const driver = document.getElementById('sim-driver');
  if (driver) {
    driver.innerHTML = driverView();
    bindDriverActions();
  }
}

/** Any edit to the request invalidates the price on screen: it was quoted for other goods. */
function invalidateQuote() {
  state.quote = null;
  const host = document.getElementById('sim-quote');
  if (host) host.innerHTML = '';
}

function bindForm() {
  const chips = document.getElementById('sim-chips');
  chips?.querySelectorAll('[data-cat]').forEach((btn) =>
    btn.addEventListener('click', () => {
      const category = btn.dataset.cat;
      invalidateQuote();
      const existing = state.items.find((i) => i.category === category);
      if (existing) existing.quantity += 1;
      else state.items.push({ category, quantity: 1 });
      paint();
    }),
  );
  document.querySelectorAll('#sim-shipper [data-qty]').forEach((btn) =>
    btn.addEventListener('click', () => {
      const i = Number(btn.dataset.qty);
      invalidateQuote();
      state.items[i].quantity = Math.max(1, state.items[i].quantity + Number(btn.dataset.delta));
      paint();
    }),
  );
  document.getElementById('sim-pickup')?.addEventListener('change', (e) => { invalidateQuote(); state.pickupZoneId = e.target.value; });
  document.getElementById('sim-dropoff')?.addEventListener('change', (e) => { invalidateQuote(); state.dropoffZoneId = e.target.value; });
  document.getElementById('sim-stairs')?.addEventListener('change', (e) => { invalidateQuote(); state.stairs = Number(e.target.value || 0); });
  document.getElementById('sim-loading')?.addEventListener('change', (e) => { invalidateQuote(); state.loadingHelp = e.target.checked; });
}

function bindShipperActions() {
  document.querySelector('[data-confirm-receipt]')?.addEventListener('click', async (event) => {
    const button = event.currentTarget;
    if (!window.confirm(lang() === 'ar' ? 'استلمت حاجتك كاملة وسليمة؟' : 'Received everything in good condition?')) return;
    button.disabled = true;
    try {
      await api(`/jobs/${state.jobId}/confirm-receipt`, { method: 'POST', body: {}, token: state.tokens.shipper });
      await refresh();
    } catch (err) { button.disabled = false; ui.toast(err.message, 'err'); }
  });
  document.querySelector('[data-action="quote"]')?.addEventListener('click', (e) => withBusy(e.currentTarget, requestQuote));
  document.querySelector('[data-action="book"]')?.addEventListener('click', (e) => withBusy(e.currentTarget, bookJob));
  document.querySelector('[data-action="reset"]')?.addEventListener('click', () => {
    state.quote = null;
    state.job = null;
    state.jobId = '';
    paint();
    refresh();
  });
}

function bindDriverActions() {
  document.querySelector('[data-action="accept"]')?.addEventListener('click', (e) => withBusy(e.currentTarget, acceptJob));
  document.querySelector('[data-action="advance"]')?.addEventListener('click', (e) => {
    const to = e.currentTarget.dataset.to;
    withBusy(e.currentTarget, () => advanceJob(to));
  });
  document.querySelector('[data-action="pod"]')?.addEventListener('click', (e) => withBusy(e.currentTarget, submitPod));
}

async function withBusy(btn, fn) {
  if (btn) btn.disabled = true;
  try {
    await fn();
  } catch (err) {
    ui.toast(err.message, 'err');
  } finally {
    if (btn) btn.disabled = false;
  }
}

async function requestQuote() {
  const zoneOf = (id) => state.zones.find((z) => z.id === id);
  const quote = await api('/quotes', {
    method: 'POST',
    token: state.tokens.shipper,
    body: {
      pickupZoneId: state.pickupZoneId,
      dropoffZoneId: state.dropoffZoneId,
      pickupAddress: `${zoneOf(state.pickupZoneId)?.name || 'Pickup'} main street`,
      dropoffAddress: `${zoneOf(state.dropoffZoneId)?.name || 'Dropoff'} main street`,
      scheduledAt: new Date(Date.now() + 3_600_000).toISOString(),
      items: state.items,
      needsLoadingHelp: state.loadingHelp,
      stairsFloors: state.stairs,
      photoIds: [],
    },
  });
  state.quote = quote;
  await ensureDriver(quote.vehicle.code);
  paint();
  ui.toast(`${t('recommended')}: ${vehicleLabel(quote.vehicle.code)} · ${ui.money(quote.total)}`, 'ok');
}

async function bookJob() {
  const job = await api('/jobs', {
    method: 'POST',
    token: state.tokens.shipper,
    body: {
      quoteId: state.quote.quoteId,
      paymentMethod: 'cod',
      receiverName: 'Mona Hassan',
      receiverPhone: '+201000000010',
    },
  });
  state.jobId = job.id;
  state.job = job;
  paint();
  await refresh();
  ui.toast(t('book'), 'ok');
}

/** A demo token outlives its TTL. Re-mint it instead of turning the demo into a 401. */
async function refreshDriverToken() {
  const phone = state.driverPhone || DRIVER_BY_CLASS[state.job?.vehicle?.code || ''];
  if (!phone) throw new Error('No seeded driver for this vehicle');
  const out = await tokenFor(phone);
  state.tokens.driver = out.token;
  state.driverPhone = phone;
  state.driverUserId = out.user.id;
  state.driverName = out.user.name;
  return state.tokens.driver;
}

/** Run a driver call with the current token, and once more with a fresh one after a 401. */
async function asDriver(call) {
  try {
    return await call(state.tokens.driver);
  } catch (err) {
    if (!err || err.status !== 401) throw err;
    const token = await refreshDriverToken();
    return await call(token);
  }
}

async function acceptJob() {
  await asDriver((token) => api(`/jobs/${state.jobId}/accept`, { method: 'POST', body: {}, token }));
  await refresh();
  ui.toast(t('accept'), 'ok');
}

async function advanceJob(to) {
  const job = state.job;
  // The baseline is the goods as they were handed over, so it is captured while the job is
  // still at the pickup and before it is loaded. Proof of delivery is judged against it, and
  // a job that reaches the dropoff without one cannot be delivered at all.
  if (to === 'loaded' && job) await captureCondition(job);
  await asDriver((token) => api(`/jobs/${state.jobId}/advance`, { method: 'POST', body: { to }, token }));
  await refresh();
}

/** Pickup condition: the baseline the delivery is checked against. */
async function captureCondition(job) {
  const form = new FormData();
  form.append('photos', await demoPhoto('MOVZI · pickup condition'));
  form.append('lat', job.pickup.lat);
  form.append('lng', job.pickup.lng);
  form.append('capturedAt', new Date().toISOString());
  await asDriver((token) => api(`/jobs/${job.id}/condition`, { method: 'POST', form, token }));
}

/** A photo the demo can hand to the POD endpoint: a drawn parcel, not a stock image. */
function demoPhoto(label) {
  const canvas = document.createElement('canvas');
  canvas.width = 480;
  canvas.height = 360;
  const ctx = canvas.getContext('2d');
  ctx.fillStyle = '#EDF1EC';
  ctx.fillRect(0, 0, 480, 360);
  ctx.fillStyle = '#0B3D2E';
  ctx.fillRect(70, 130, 200, 130);
  ctx.fillStyle = '#A1FC32';
  ctx.fillRect(70, 180, 200, 24);
  ctx.fillStyle = '#0B3D2E';
  ctx.beginPath();
  ctx.arc(140, 285, 24, 0, Math.PI * 2);
  ctx.arc(330, 285, 24, 0, Math.PI * 2);
  ctx.fill();
  ctx.fillStyle = '#16211D';
  ctx.font = 'bold 20px sans-serif';
  ctx.fillText(label, 40, 56);
  ctx.font = '15px sans-serif';
  ctx.fillText(new Date().toLocaleString('en-GB', { timeZone: 'Africa/Cairo' }), 40, 84);
  return new Promise((resolve) => canvas.toBlob((blob) => resolve(new File([blob], 'pod.png', { type: 'image/png' })), 'image/png'));
}

function demoSignature() {
  const canvas = document.createElement('canvas');
  canvas.width = 480;
  canvas.height = 160;
  const ctx = canvas.getContext('2d');
  ctx.fillStyle = '#fff';
  ctx.fillRect(0, 0, 480, 160);
  ctx.strokeStyle = '#16211D';
  ctx.lineWidth = 3;
  ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(40, 110);
  ctx.bezierCurveTo(120, 20, 180, 150, 260, 80);
  ctx.bezierCurveTo(320, 20, 380, 120, 440, 60);
  ctx.stroke();
  return canvas.toDataURL('image/png');
}

async function submitPod() {
  const job = state.job;
  if (job.paymentMethod === 'cod' && !job.cash) {
    if (!window.confirm((lang() === 'ar' ? 'حصّلت المبلغ بالكامل؟ ' : 'Collected in full? ') + ui.money(job.pricing.total))) { return; }
    await asDriver((token) => api(`/driver/jobs/${job.id}/cash-collection`, {
      method: 'POST', body: { status: 'collected', key: 'web-cash-' + job.id }, token
    }));
  }
  if (!job.podOtpVerified) await asDriver((token) =>
    api(`/jobs/${job.id}/pod/otp`, { method: 'POST', body: { code: job.podOtp }, token }));
  const form = new FormData();
  form.append('photos', await demoPhoto('MOVZI · proof of delivery'));
  // No conditionPhotos here: that baseline belongs to the pickup, and the endpoint refuses
  // it at the door. It was captured on the way to loaded.
  form.append('signature', demoSignature());
  form.append('lat', job.dropoff.lat);
  form.append('lng', job.dropoff.lng);
  await asDriver((t2) => api(`/jobs/${job.id}/pod`, { method: 'POST', form, token: t2 }));
  await refresh();
  ui.toast(t('simPod'), 'ok');
}

async function refresh() {
  if (state.booting || state.error) return paint();
  // A slower, older refresh must never paint over a newer one, or restore a job
  // the shipper just reset while this request was in flight.
  const seq = (state.refreshSeq = (state.refreshSeq || 0) + 1);
  const id = state.jobId;
  if (id) {
    let job = null;
    try {
      job = await api(`/jobs/${id}`, { token: state.tokens.shipper });
    } catch (err) {
      // "There is no job" and "I could not ask" are different answers. A 404 clears the pane;
      // a blip keeps the last state on screen instead of claiming the move disappeared.
      if (err && err.status === 404) job = null;
      else job = state.job;
    }
    if (seq !== state.refreshSeq || state.jobId !== id) return;
    state.job = job;
    if (job?.vehicle?.code) {
      try {
        await ensureDriver(job.vehicle.code);
      } catch {
        state.tokens.driver = '';
        state.driverUserId = '';
      }
      if (seq !== state.refreshSeq || state.jobId !== id) return;
    }
  }
  try {
    state.stats = await api('/demo/stats');
  } catch {
    state.stats = null;
  }
  if (seq !== state.refreshSeq) return;
  paint();
}

function frame() {
  if (state.booting) {
    return `<div class="shell">${ui.loading()}</div>`;
  }
  if (state.error) {
    return `<div class="shell"><div class="card" style="margin-top:24px">
      <h2>${ui.esc(t('simulator'))}</h2>
      <p class="muted small" style="margin-top:8px">${ui.esc(state.error)}</p>
      <a class="btn outline" style="margin-top:14px" href="#/">MOVZI</a>
    </div></div>`;
  }
  return `
    <header class="topbar"><div class="shell">
      <a class="brand" href="#/"><span class="dot">M</span> MOVZI</a>
      <div class="tag hide-sm">${ui.esc(t('simulator'))}</div>
      <div class="spacer"></div>
      <button class="ghost" data-action="lang">${ui.esc(t('language'))}</button>
    </div></header>
    <div class="shell">
      <div class="page-head"><h1>${ui.esc(t('simulator'))}</h1><p class="muted small">${ui.esc(t('simulatorSubtitle'))}</p></div>
      <div id="sim-ops"></div>
      <div class="sim-tabs">
        <button data-tab="shipper" class="${state.tab === 'shipper' ? 'on' : ''}">${ui.esc(t('simShipper'))}</button>
        <button data-tab="driver" class="${state.tab === 'driver' ? 'on' : ''}">${ui.esc(t('simDriver'))}</button>
      </div>
      <div class="sim-grid" data-tab="${state.tab}">
        <div class="card sim-pane ${state.tab === 'shipper' ? 'active' : ''}" id="sim-shipper"></div>
        <div class="card sim-pane ${state.tab === 'driver' ? 'active' : ''}" id="sim-driver"></div>
      </div>
    </div>`;
}

function bindFrame(root) {
  root.querySelector('[data-action="lang"]')?.addEventListener('click', () => {
    store.lang = lang() === 'ar' ? 'en' : 'ar';
    document.documentElement.lang = store.lang;
    document.documentElement.dir = store.lang === 'ar' ? 'rtl' : 'ltr';
    renderSimulator(root);
  });
  root.querySelectorAll('.sim-tabs [data-tab]').forEach((btn) =>
    btn.addEventListener('click', () => {
      state.tab = btn.dataset.tab;
      root.querySelector('.sim-grid').dataset.tab = state.tab;
      root.querySelectorAll('.sim-tabs [data-tab]').forEach((b) => b.classList.toggle('on', b.dataset.tab === state.tab));
      root.querySelectorAll('.sim-pane').forEach((p) => p.classList.toggle('active', p.id === `sim-${state.tab}`));
    }),
  );
}

export async function renderSimulator(root) {
  state.tab = state.tab || 'shipper';
  root.innerHTML = frame();
  document.documentElement.dir = lang() === 'ar' ? 'rtl' : 'ltr';
  bindFrame(root);

  if (state.booting) {
    try {
      const [accounts, zones] = await Promise.all([demoAccounts(), api('/zones')]);
      state.zones = zones;
      state.pickupZoneId = zones.some((z) => z.id === 'zn_nasr_city') ? 'zn_nasr_city' : zones[0]?.id || '';
      state.dropoffZoneId = zones.some((z) => z.id === 'zn_heliopolis') ? 'zn_heliopolis' : zones[1]?.id || state.pickupZoneId;
      const shipper = accounts.find((a) => a.role === 'shipper');
      if (!shipper) throw new Error('The demo accounts are not seeded on this server');
      state.tokens.shipper = (await tokenFor(shipper.phone)).token;
      state.booting = false;
    } catch (err) {
      state.booting = false;
      state.error = err.message;
    }
    root.innerHTML = frame();
    bindFrame(root);
    if (state.error) return;
  }

  await refresh();
}
