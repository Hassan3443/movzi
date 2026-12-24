import { api, store } from './api.js';
import { t, lang, tc } from './i18n.js';
import * as ui from './ui.js';
import { icon } from './icons.js';

const ACTIVE = 'assigned,en_route_pickup,at_pickup,loaded,in_transit,at_dropoff';
const NEXT = {
  assigned: 'en_route_pickup',
  en_route_pickup: 'at_pickup',
  at_pickup: 'loaded',
  loaded: 'in_transit',
  in_transit: 'at_dropoff',
};
let skipped = new Set();

function feedCard(job) {
  return `
    <div class="item">
      <div class="top">
        <div class="route">${ui.esc(ui.zoneName(job.pickup))} <span class="arrow">${ui.arrow()}</span> ${ui.esc(ui.zoneName(job.dropoff))}</div>
        <span class="money lime">${ui.money(job.pricing.driverPayout)}</span>
      </div>
      <div class="meta">
        <span>${ui.num(job.distanceKm)} ${lang() === 'ar' ? 'كم' : 'km'}</span>
        <span>${ui.esc(ui.dt(job.scheduledAt))}</span>
        <span>${ui.esc(ui.vehicleNameForCode(job.vehicle.code))}</span>
        <span>${job.items.map((i) => `${ui.num(i.quantity)} ${ui.esc(tc(i.category))}`).join(' · ')}</span>
      </div>
      <div class="row" style="margin-top:8px">
        ${job.needsLoadingHelp ? `<span>${lang()==='ar'?'مطلوب مساعد تحميل':'Loading helper needed'}</span>` : ''}
        ${job.stairsFloors ? `<span>${lang()==='ar'?'أدوار السلم':'Stair floors'} · ${ui.num(job.stairsFloors)}</span>` : ''}
        <button class="btn lime grow" data-accept="${job.id}">${ui.esc(t('accept'))}</button>
        <button class="btn outline" data-skip="${job.id}">${ui.esc(t('skip'))}</button>
      </div>
      <div class="tiny muted">${ui.esc(job.paymentMethod === 'cod' ? t('payCod') : t('payOnline'))} · ${ui.money(job.pricing.total)}</div>
    </div>`;
}

function activeCard(job) {
  const next = NEXT[job.status];
  const pod = job.status === 'at_dropoff';
  return `
    <div class="card" style="margin-bottom:14px">
      <div class="between">
        <div><div class="route">${ui.esc(ui.zoneName(job.pickup))} <span class="arrow">${ui.arrow()}</span> ${ui.esc(ui.zoneName(job.dropoff))}</div>
        <div class="small muted" style="margin-top:4px"><span dir="auto">${ui.esc(job.pickup.address || '')}</span> <span class="arrow">${ui.arrow()}</span> <span dir="auto">${ui.esc(job.dropoff.address || '')}</span></div></div>
        ${ui.badge(job.status)}
      </div>
      <div class="meta" style="margin-top:10px">
        <span>${ui.esc(t('receiver'))}: ${ui.esc(job.receiver.name)} · ${ui.esc(job.receiver.phone)}</span>
        <span>${ui.esc(t('payout'))}: <strong>${ui.money(job.pricing.driverPayout)}</strong></span>
      </div>
      <div class="row wrap" style="margin-top:12px">
        ${next ? `<button class="btn lime" data-advance="${job.id}" data-to="${next}">${ui.esc(ui.statusText(next))} ${ui.arrow()}</button>` : ''}
        <button class="btn outline" data-ping="${job.id}" data-demo-lat="${job.dropoff.lat}" data-demo-lng="${job.dropoff.lng}">${ui.esc(t('track'))}</button>
      </div>
      <div class="tiny muted" data-loc="ping-${job.id}"></div>
      ${job.actions.canCaptureCondition ? conditionPanel(job) : ''}
      ${pod ? podPanel(job) : ''}
    </div>`;
}

const GPS_TIMEOUT_MS = 10000;
/** True when the server runs with MOVZI_DEMO=1: a capture may then simulate the position. */
let demoMode = false;

/** The device's own position, or null when it is unavailable or refused. */
function gpsFix() {
  return new Promise((resolve) => {
    if (!navigator.geolocation) {
      resolve(null);
      return;
    }
    navigator.geolocation.getCurrentPosition(
      (pos) => resolve({ lat: pos.coords.latitude, lng: pos.coords.longitude, accuracyM: pos.coords.accuracy }),
      () => resolve(null),
      { enableHighAccuracy: true, timeout: GPS_TIMEOUT_MS, maximumAge: 30000 },
    );
  });
}

/**
 * The position to attach to a capture: the device's own GPS. In the demo only, where a
 * reviewer has no reason to stand at the pickup, the zone centre is used instead and the
 * screen says so in as many words. What it never does is pass the dropoff coordinates off
 * as the driver's own position.
 */
async function capturePosition(demo, noteEl) {
  const fix = await gpsFix();
  if (fix) {
    if (noteEl) {
      noteEl.textContent = `${t('gpsLocation')} · ±${Math.round(fix.accuracyM || 0)} m`;
      noteEl.className = 'tiny muted';
    }
    return fix;
  }
  const cfg = await api('/config').catch(() => null);
  if (cfg && cfg.demo) {
    if (noteEl) {
      noteEl.textContent = t('simulatedLocation');
      noteEl.className = 'tiny badge amber';
    }
    return { lat: demo.lat, lng: demo.lng, simulated: true };
  }
  if (noteEl) {
    noteEl.textContent = t('locationUnavailable');
    noteEl.className = 'tiny badge red';
  }
  throw new Error(t('locationUnavailable'));
}

function conditionPanel(job) {
  const done = job.condition;
  return `
    <div class="card tight" style="margin-top:14px;background:#F6F7F4">
      <div class="between"><h3>${ui.esc(t('conditionPhotos'))}</h3>
        ${done ? `<span class="badge lime">${ui.esc(t('conditionDone'))}</span>` : ''}</div>
      <p class="small muted" style="margin-top:6px">${ui.esc(t('conditionHelp'))}</p>
      ${demoMode ? `<div class="tiny" style="margin-top:6px"><span class="badge amber">${ui.esc(t('simulatedLocation'))}</span></div>` : ''}
      <div class="field" style="margin-top:10px"><label>${done ? ui.esc(t('conditionRetake')) : ui.esc(t('captureCondition'))}</label>
        <div>${ui.fileInput(`cond-${job.id}`, t('choosePhotos'))}</div></div>
      <div class="tiny muted" data-loc="cond-${job.id}"></div>
      <button class="btn lime block" style="margin-top:10px" data-condition="${job.id}" data-demo-lat="${job.pickup.lat}" data-demo-lng="${job.pickup.lng}">${ui.esc(done ? t('conditionRetake') : t('captureCondition'))}</button>
    </div>`;
}

function podPanel(job) {
  return `
    <div class="card tight" style="margin-top:14px;background:#F6F7F4">
      <h3>${ui.esc(t('proof'))}</h3>
      <div class="two" style="margin-top:12px">
        <div class="field"><label>${ui.esc(t('otp'))}</label>
          <div class="row"><input class="input" id="otp-${job.id}" inputmode="numeric" maxlength="4" placeholder="••••" />
          <button class="btn" data-otp="${job.id}">${icon('check')}</button></div>
        </div>
        <div class="field"><label>${ui.esc(t('photosProof'))}</label><div>${ui.fileInput(`photos-${job.id}`, t('choosePhotos'))}</div></div>
      </div>
      <div class="tiny muted" style="margin-top:8px">${ui.esc(t('conditionAtPickup'))}${job.condition ? icon('check', 'ico sm') : ''}</div>
      ${demoMode ? `<div class="tiny" style="margin-top:6px"><span class="badge amber">${ui.esc(t('simulatedLocation'))}</span></div>` : ''}
      <div class="tiny muted" data-loc="pod-${job.id}"></div>
      <div class="field" style="margin-top:10px"><label>${ui.esc(t('signature'))}</label>
        <canvas class="sig" id="sig-${job.id}"></canvas>
      </div>
      <button class="btn lime block" style="margin-top:12px" data-pod="${job.id}" data-demo-lat="${job.dropoff.lat}" data-demo-lng="${job.dropoff.lng}">${ui.esc(t('submitProof'))}</button>
    </div>`;
}

function bindCanvas(canvas) {
  if (!canvas) return;
  const ctx = canvas.getContext('2d');
  canvas.width = canvas.offsetWidth || 600;
  canvas.height = 140;
  ctx.fillStyle = '#fff';
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  ctx.lineWidth = 2.4;
  ctx.strokeStyle = '#16211D';
  ctx.lineCap = 'round';
  let drawing = false;
  const pos = (e) => {
    const r = canvas.getBoundingClientRect();
    return { x: (e.clientX - r.left) * (canvas.width / r.width), y: (e.clientY - r.top) * (canvas.height / r.height) };
  };
  canvas.addEventListener('pointerdown', (e) => { drawing = true; const p = pos(e); ctx.beginPath(); ctx.moveTo(p.x, p.y); canvas.setPointerCapture(e.pointerId); });
  canvas.addEventListener('pointermove', (e) => { if (!drawing) return; const p = pos(e); ctx.lineTo(p.x, p.y); ctx.stroke(); });
  canvas.addEventListener('pointerup', () => { drawing = false; });
  canvas.dataset.dirty = '';
  canvas.addEventListener('pointerup', () => { canvas.dataset.dirty = '1'; });
}

/** The three channels a driver can settle commission through. */
const REMIT_METHODS = [
  { id: 'fawry', method: 'cash', prefix: 'FWR', label: 'remitFawry', hint: 'remitFawryHint' },
  { id: 'instapay', method: 'bank', prefix: 'IPY', label: 'remitInstapay', hint: 'remitInstapayHint' },
  { id: 'cash', method: 'cash', prefix: 'CSH', label: 'remitCash', hint: 'remitCashHint' },
];

function newReference(prefix) {
  const stamp = Date.now().toString(36).toUpperCase().slice(-5);
  const rand = Math.floor(Math.random() * 46656).toString(36).toUpperCase().padStart(3, '0');
  return `${prefix}-${stamp}${rand}`;
}

/**
 * Remittance: pick a channel, get a reference, and send the claim. MOVZI confirms the
 * money arrived before anything is deducted, so the modal ends on "recorded", not on
 * "settled": the driver's balance does not move until ops confirms.
 */
function openRemittance(host, owed) {
  let chosen = REMIT_METHODS[0];
  let reference = newReference(chosen.prefix);

  const body = () => `
    <h2>${ui.esc(t('remitTitle'))}</h2>
    <div class="between" style="margin-top:8px">
      <span class="muted small">${ui.esc(t('remitOwed'))}</span>
      <strong class="tnum">${ui.money(owed)}</strong>
    </div>
    <div class="stack" style="margin-top:14px">
      ${REMIT_METHODS.map(
        (m) => `<button type="button" class="remit-opt ${m.id === chosen.id ? 'on' : ''}" data-method="${m.id}">
          <div class="between"><strong>${ui.esc(t(m.label))}</strong>${m.id === chosen.id ? `<span class="badge lime">${icon('check', 'ico sm')}</span>` : ''}</div>
          <div class="tiny muted" style="margin-top:4px;text-align:start">${ui.esc(t(m.hint))}</div>
        </button>`,
      ).join('')}
    </div>
    <div class="card tight" style="margin-top:14px;background:#F6F7F4;border-color:transparent">
      <div class="between"><span class="small muted">${ui.esc(t('remitReference'))}</span><strong class="tnum" id="remit-ref">${ui.esc(reference)}</strong></div>
    </div>
    <div class="row" style="margin-top:14px">
      <button class="btn lime grow" data-action="pay">${ui.esc(t('remitConfirm'))}</button>
      <button class="btn outline" data-action="close">${ui.esc(t('closeLabel'))}</button>
    </div>`;

  const m = ui.modal(body());
  const bind = () => {
    m.querySelectorAll('[data-method]').forEach((btn) =>
      btn.addEventListener('click', () => {
        chosen = REMIT_METHODS.find((x) => x.id === btn.dataset.method) || chosen;
        reference = newReference(chosen.prefix);
        m.innerHTML = body();
        bind();
      }),
    );
    m.querySelector('[data-action="close"]').addEventListener('click', ui.closeModal);
    m.querySelector('[data-action="pay"]').addEventListener('click', async (e) => {
      const btn = e.currentTarget;
      btn.disabled = true;
      try {
        const res = await api('/driver/remittance', {
          method: 'POST',
          body: { amount: owed, method: chosen.method, reference },
        });
        m.innerHTML = `
          <h2>${ui.esc(t('remitPendingTitle'))}</h2>
          <p class="small muted" style="margin-top:8px">${ui.esc(t('remitPendingBody'))}</p>
          <div class="card tight" style="margin-top:12px;background:#F6F7F4;border-color:transparent">
            <div class="between"><span class="small muted">${ui.esc(t('remitReference'))}</span><strong class="tnum">${ui.esc(res.claim.reference)}</strong></div>
            <div class="between" style="margin-top:6px"><span class="small muted">${ui.esc(t('remitOwed'))}</span><strong>${ui.money(res.claim.amount)}</strong></div>
          </div>
          <button class="btn outline block" style="margin-top:14px" data-action="close">${ui.esc(t('closeLabel'))}</button>`;
        m.querySelector('[data-action="close"]').addEventListener('click', () => {
          ui.closeModal();
          load(host);
        });
        ui.toast(t('remitPendingTitle'), 'ok');
      } catch (err) {
        ui.toast(err.message, 'err');
        btn.disabled = false;
      }
    });
  };
  bind();
}

/** The driver's own view of a move: six steps, one of which is next. */
const TRIP_STEPS = ['assigned', 'en_route_pickup', 'at_pickup', 'loaded', 'in_transit', 'at_dropoff'];

let tab = 'feed';

const TABS = [
  { key: 'feed', label: 'jobFeed', icon: 'list' },
  { key: 'trip', label: 'activeJob', icon: 'map' },
  { key: 'wallet', label: 'wallet', icon: 'wallet' },
];

/** The account lives behind the avatar: language, who you are, and the way out. */
function openAccountSheet(profile) {
  const u = store.user || {};
  const m = ui.modal(`
    <h2>${ui.esc(t('myAccount'))}</h2>
    <div class="small muted" style="margin-top:6px">${ui.esc(u.name || '')}${u.phone ? ` · <span dir="ltr">${ui.esc(u.phone)}</span>` : ''}</div>
    <div class="stack" style="margin-top:8px">
      <div class="between small"><span class="muted">${ui.esc(t('vehicle'))}</span><span>${ui.esc(ui.vehicleNameForCode(profile.vehicleCode))}</span></div>
      <div class="between small"><span class="muted">${ui.esc(t('kycQueue'))}</span><span>${ui.esc(ui.kycText(profile.kycStatus))}</span></div>
    </div>
    <div class="stack" style="margin-top:16px">
      <button class="btn outline block" data-sheet-action="lang">${ui.esc(t('language'))}</button>
      <button class="btn danger block" data-sheet-action="signout">${ui.esc(t('signOut'))}</button>
      <button class="btn ghostbtn block" data-sheet-action="close">${ui.esc(t('closeLabel'))}</button>
    </div>`);
  m.querySelector('[data-sheet-action="close"]').addEventListener('click', ui.closeModal);
  m.querySelector('[data-sheet-action="lang"]').addEventListener('click', () => {
    store.lang = lang() === 'ar' ? 'en' : 'ar';
    location.reload();
  });
  m.querySelector('[data-sheet-action="signout"]').addEventListener('click', async () => {
    store.token = '';
    location.hash = '#/';
    location.reload();
  });
}

function tripSteps(job) {
  const idx = TRIP_STEPS.indexOf(job.status);
  return `<ol class="trip-steps">
    ${TRIP_STEPS.map((s, i) => `<li class="${i < idx ? 'done' : ''}${i === idx ? ' now' : ''}">
      <span class="pip">${i < idx ? icon('check', 'ico sm') : ui.num(i + 1)}</span>
      <span class="lbl">${ui.esc(ui.statusText(s))}</span></li>`).join('')}
  </ol>`;
}

/** One move, one primary action, and the two people the driver may need to ring. */
function tripPane(job) {
  const next = NEXT[job.status];
  const pod = job.status === 'at_dropoff';
  return `
    <div class="card trip-card" style="margin-bottom:14px">
      <div class="between">
        <div>
          <div class="trip-route">${ui.esc(ui.zoneName(job.pickup))} <span class="arrow">${ui.arrow()}</span> ${ui.esc(ui.zoneName(job.dropoff))}</div>
          <div class="small muted" style="margin-top:4px"><span dir="ltr">${ui.esc(ui.dt(job.scheduledAt))}</span> · ${ui.num(job.distanceKm)} ${lang() === 'ar' ? 'كم' : 'km'}</div>
        </div>
        ${ui.badge(job.status)}
      </div>
      ${tripSteps(job)}
      ${next ? `<button class="btn lime big block" data-advance="${job.id}" data-to="${next}">${ui.esc(ui.statusText(next))} ${ui.arrow()}</button>` : ''}
      <div class="row wrap" style="margin-top:10px">
        ${job.shipper?.phone ? `<a class="btn outline" href="tel:${ui.esc(job.shipper.phone)}">${icon('phone', 'ico sm')} ${ui.esc(t('callCustomer'))}</a>` : ''}
        <a class="btn outline" href="tel:${ui.esc(job.receiver.phone)}">${icon('phone', 'ico sm')} ${ui.esc(t('callReceiver'))}</a>
        <button class="btn outline" data-ping="${job.id}" data-demo-lat="${job.dropoff.lat}" data-demo-lng="${job.dropoff.lng}">${icon('pin', 'ico sm')} ${ui.esc(t('sendLocation'))}</button>
      </div>
      <div class="tiny muted" data-loc="ping-${job.id}"></div>
      <div class="two" style="margin-top:14px">
        <div class="point"><div class="tag">${ui.esc(t('pickupPoint'))}</div>
          <div class="small" dir="auto">${ui.esc(job.pickup.address || '—')}</div></div>
        <div class="point"><div class="tag">${ui.esc(t('dropoffPoint'))}</div>
          <div class="small" dir="auto">${ui.esc(job.dropoff.address || '—')}</div>
          <div class="tiny muted">${ui.esc(job.receiver.name)} · ${ui.esc(job.receiver.phone)}</div></div>
      </div>
      ${job.notes ? `<div class="note-line">${icon('doc', 'ico sm')} <span dir="auto">${ui.esc(job.notes)}</span></div>` : ''}
      <div class="between small" style="margin-top:12px">
        <span class="muted">${ui.esc(t('loadDetails'))}</span>
        <span>${job.items.map((i) => `${ui.num(i.quantity)} ${ui.esc(tc(i.category))}`).join(' · ')}</span>
      </div>
      <div class="between small" style="margin-top:6px">
        <span class="muted">${ui.esc(t('payout'))}</span><strong class="tnum">${ui.money(job.pricing.driverPayout)}</strong>
      </div>
      ${job.actions.canCaptureCondition ? conditionPanel(job) : ''}
      ${pod ? podPanel(job) : ''}
    </div>`;
}

function feedPane(jobs) {
  if (!jobs.length) return `<div class="empty">${ui.esc(t('driverEmptyFeed'))}</div>`;
  return `<div class="list">${jobs.map((job) => `
    <div class="card tight">
      <div class="between">
        <div class="route">${ui.esc(ui.zoneName(job.pickup))} <span class="arrow">${ui.arrow()}</span> ${ui.esc(ui.zoneName(job.dropoff))}</div>
        <div class="right"><div class="tag">${ui.esc(t('payout'))}</div><strong class="money">${ui.money(job.pricing.driverPayout)}</strong></div>
      </div>
      <div class="meta" style="margin-top:8px">
        <span>${ui.num(job.distanceKm)} ${lang() === 'ar' ? 'كم' : 'km'}</span>
        <span dir="ltr">${ui.esc(ui.dt(job.scheduledAt))}</span>
        <span>${ui.esc(ui.vehicleNameForCode(job.vehicle.code))}</span>
        <span>${job.items.map((i) => `${ui.num(i.quantity)} ${ui.esc(tc(i.category))}`).join(' · ')}</span>
      </div>
      <div class="row" style="margin-top:12px">
        ${job.needsLoadingHelp ? `<span>${lang()==='ar'?'مطلوب مساعد تحميل':'Loading helper needed'}</span>` : ''}
        ${job.stairsFloors ? `<span>${lang()==='ar'?'أدوار السلم':'Stair floors'} · ${ui.num(job.stairsFloors)}</span>` : ''}
        <button class="btn lime grow" data-accept="${job.id}">${ui.esc(t('accept'))}</button>
        <button class="btn outline" data-skip="${job.id}">${ui.esc(t('skip'))}</button>
      </div>
      <div class="tiny muted" style="margin-top:8px">${ui.esc(job.paymentMethod === 'cod' ? t('payCod') : t('payOnline'))} · ${ui.money(job.pricing.total)}</div>
    </div>`).join('')}</div>`;
}

function walletPane(wallet) {
  return `
    <div class="card wallet-card">
      <div class="tag">${ui.esc(t('balance'))}</div>
      <div class="wallet-num">${ui.money(wallet.balance)}</div>
      <div class="between small" style="margin-top:10px"><span class="muted">${ui.esc(t('pending'))}</span><span class="tnum">${ui.money(wallet.pendingPayout)}</span></div>
      <div class="between small" style="margin-top:6px"><span class="muted">${ui.esc(t('owed'))}</span><span class="tnum">${ui.money(wallet.commissionOwed)}</span></div>
      <div class="between tiny muted" style="margin-top:2px"><span>${ui.esc(t('capLabel'))}</span><span class="tnum">${ui.money(wallet.commissionCap)}</span></div>
      ${wallet.pendingRemittances?.length
        ? `<div class="between small" style="margin-top:10px"><span class="muted">${ui.esc(t('remitAwaiting'))}</span><span class="tnum">${ui.money(wallet.pendingRemittances.reduce((s, c) => s + c.amount, 0))}</span></div>
           <div class="tiny muted" style="margin-top:6px">${ui.esc(t('remitWaiting'))}</div>`
        : wallet.commissionOwed > 0
          ? `<button class="btn lime block" style="margin-top:14px" data-remit="${wallet.commissionOwed}">${ui.esc(t('settle'))}</button>`
          : ''}
    </div>
    <div class="card" style="margin-top:14px">
      <div class="tag">${ui.esc(t('walletMovements'))}</div>
      <div class="list" style="margin-top:10px">
        ${wallet.entries.slice(0, 12).map((e) => `
          <div class="between small" style="padding:8px 0;border-bottom:1px solid var(--line)">
            <div><div>${ui.esc(ui.ledgerKindText(e.kind))}</div>
              <div class="tiny muted"><span dir="ltr">${ui.esc(ui.dt(e.createdAt))}</span> · ${ui.esc(ui.ledgerStateText(e.status))}</div></div>
            <strong class="tnum">${e.amount === 0 || e.kind === 'payout_settled' ? '' : e.amount < 0 || ['commission','cash_commission_owed','deduction','remittance','payout_withdrawal'].includes(e.kind) ? '−' : '+'}${ui.money(Math.abs(e.amount))}</strong>
          </div>`).join('')}
      </div>
    </div>`;
}

async function load(host) {
  const [profile, feed, active, wallet, runtime] = await Promise.all([
    api('/driver/profile'),
    api('/jobs?status=requested'),
    api(`/jobs?status=${ACTIVE}`),
    api('/driver/wallet'),
    api('/config').catch(() => ({ demo: false })),
  ]);
  demoMode = Boolean(runtime && runtime.demo);
  const p = profile.driverProfile;
  const available = feed.jobs.filter((j) => !skipped.has(j.id));

  const panes = {
    feed: `${p.kycStatus !== 'approved' ? `<div class="card kyc-banner"><strong>${ui.esc(t('kycBlocked'))}</strong>
      <div class="small muted" style="margin-top:4px">${ui.esc(ui.kycText(p.kycStatus))}</div></div>` : ''}${feedPane(available)}`,
    trip: active.jobs.length ? active.jobs.map(tripPane).join('') : ui.empty(t('noActiveMove')),
    wallet: walletPane(wallet),
  };
  host.innerHTML = `
    <div class="page-head between wrap">
      <div><h1>${ui.esc(t('driver'))}</h1>
        <div class="row wrap small muted" style="margin-top:6px">
          <span>${ui.esc(ui.vehicleNameForCode(p.vehicleCode))}</span><span>· ${ui.esc(p.plate || '')}</span>
          <span>· ${ui.esc(ui.kycText(p.kycStatus))}</span>
          ${p.fleetName ? `<span>· ${ui.esc(p.fleetName)}</span>` : ''}
          ${p.rating ? `<span>· ${icon('star', 'ico sm')} ${ui.num(p.rating)}</span>` : ''}
        </div>
      </div>
      <div class="row">
        <button class="btn sm ${p.available ? 'outline' : 'lime'}" data-avail="${p.available ? 'false' : 'true'}">
          <i class="dotline"></i> ${ui.esc(p.available ? t('online') : t('offline'))}
        </button>
        <button class="avatar-btn" data-sheet aria-label="${ui.esc(t('myAccount'))}">${ui.esc((store.user?.name || 'M').slice(0, 1))}</button>
      </div>
    </div>
    <div class="tabbar">
      ${TABS.map((x) => `<button class="${tab === x.key ? 'on' : ''}" data-tab="${x.key}">${icon(x.icon, 'ico sm')} ${ui.esc(t(x.label))}${x.key === 'trip' && active.jobs.length ? ` <span class="count">${ui.num(active.jobs.length)}</span>` : ''}</button>`).join('')}
    </div>
    <div class="tab-pane">${panes[tab]}</div>`;

  host.querySelectorAll('[data-tab]').forEach((b) =>
    b.addEventListener('click', () => { tab = b.dataset.tab; load(host); }),
  );
  host.querySelector('[data-sheet]')?.addEventListener('click', () => openAccountSheet(p));
  host.querySelectorAll('[data-accept]').forEach((btn) =>
    btn.addEventListener('click', async () => {
      btn.disabled = true;
      try {
        await api(`/jobs/${btn.dataset.accept}/accept`, { method: 'POST', body: {} });
        ui.toast(t('saved'), 'ok');
        load(host);
      } catch (err) { ui.toast(err.message, 'err'); btn.disabled = false; }
    }),
  );
  host.querySelectorAll('[data-skip]').forEach((btn) =>
    btn.addEventListener('click', () => { skipped.add(btn.dataset.skip); load(host); }),
  );
  host.querySelectorAll('[data-advance]').forEach((btn) =>
    btn.addEventListener('click', async () => {
      btn.disabled = true;
      try {
        await api(`/jobs/${btn.dataset.advance}/advance`, { method: 'POST', body: { to: btn.dataset.to } });
        load(host);
      } catch (err) { ui.toast(err.message, 'err'); btn.disabled = false; }
    }),
  );
  host.querySelectorAll('[data-ping]').forEach((btn) =>
    btn.addEventListener('click', async () => {
      const note = host.querySelector(`[data-loc="ping-${btn.dataset.ping}"]`);
      try {
        const fix = await capturePosition(
          { lat: Number(btn.dataset.demoLat), lng: Number(btn.dataset.demoLng) },
          note,
        );
        await api(`/jobs/${btn.dataset.ping}/location`, {
          method: 'POST',
          body: { lat: fix.lat, lng: fix.lng },
        });
        ui.toast(t('saved'), 'ok');
      } catch (err) { ui.toast(err.message, 'err'); }
    }),
  );
  host.querySelectorAll('[data-condition]').forEach((btn) =>
    btn.addEventListener('click', async () => {
      const id = btn.dataset.condition;
      const input = host.querySelector(`#cond-${id}`);
      const files = input && input.files;
      if (!files || !files.length) { ui.toast(t('conditionRequired'), 'err'); return; }
      const note = host.querySelector(`[data-loc="cond-${id}"]`);
      btn.disabled = true;
      try {
        const fix = await capturePosition(
          { lat: Number(btn.dataset.demoLat), lng: Number(btn.dataset.demoLng) },
          note,
        );
        const form = new FormData();
        Array.from(files).slice(0, 4).forEach((f) => form.append('photos', f));
        form.append('lat', String(fix.lat));
        form.append('lng', String(fix.lng));
        await api(`/jobs/${id}/condition`, { method: 'POST', form });
        ui.toast(t('conditionDone'), 'ok');
        load(host);
      } catch (err) {
        ui.toast(err.message, 'err');
        btn.disabled = false;
      }
    }),
  );
  host.querySelectorAll('[data-otp]').forEach((btn) =>
    btn.addEventListener('click', async () => {
      const code = host.querySelector(`#otp-${btn.dataset.otp}`).value.trim();
      try {
        await api(`/jobs/${btn.dataset.otp}/pod/otp`, { method: 'POST', body: { code } });
        ui.toast(t('otp'), 'ok');
      } catch (err) { ui.toast(err.message, 'err'); }
    }),
  );
  host.querySelectorAll('canvas.sig').forEach(bindCanvas);
  ui.bindFileInputs(host);
  host.querySelectorAll('[data-pod]').forEach((btn) =>
    btn.addEventListener('click', async () => {
      const id = btn.dataset.pod;
      const canvas = host.querySelector(`#sig-${id}`);
      const files = host.querySelector(`#photos-${id}`).files;
      if (!files || !files.length) { ui.toast(t('photosProof'), 'err'); return; }
      if (!canvas.dataset.dirty) { ui.toast(t('signature'), 'err'); return; }
      const note = host.querySelector(`[data-loc="pod-${id}"]`);
      btn.disabled = true;
      try {
        const fix = await capturePosition(
          { lat: Number(btn.dataset.demoLat), lng: Number(btn.dataset.demoLng) },
          note,
        );
        const form = new FormData();
        Array.from(files).slice(0, 4).forEach((f) => form.append('photos', f));
        form.append('signature', canvas.toDataURL('image/png'));
        form.append('lat', String(fix.lat));
        form.append('lng', String(fix.lng));
        const job = await api(`/jobs/${id}`);
        if (job.paymentMethod === 'cod' && !job.cash) {
          if (!window.confirm((lang() === 'ar' ? 'حصّلت المبلغ بالكامل؟ ' : 'Collected in full? ') + ui.money(job.pricing.total))) { btn.disabled = false; return; }
          await api(`/driver/jobs/${job.id}/cash-collection`, {
            method: 'POST', body: { status: 'collected', key: 'web-cash-' + job.id }
          });
        }
        await api(`/jobs/${id}/pod`, { method: 'POST', form });
        ui.toast(lang() === 'ar' ? 'تم تسجيل التسليم' : 'Delivery recorded', 'ok');
        load(host);
      } catch (err) { ui.toast(err.message, 'err'); btn.disabled = false; }
    }),
  );
  host.querySelector('[data-remit]')?.addEventListener('click', (e) => openRemittance(host, Number(e.currentTarget.dataset.remit)));
  host.querySelector('[data-avail]')?.addEventListener('click', async (e) => {
    try {
      await api('/driver/availability', { method: 'POST', body: { available: e.currentTarget.dataset.avail === 'true' } });
      load(host);
    } catch (err) { ui.toast(err.message, 'err'); }
  });
}

export async function renderDriver(host) {
  host.innerHTML = ui.loading();
  try {
    await load(host);
  } catch (err) {
    host.innerHTML = `<div class="empty">${ui.esc(err.message)}</div>`;
  }
}
