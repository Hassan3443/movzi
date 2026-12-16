import { api } from './api.js';
import { t, lang, tc } from './i18n.js';
import * as ui from './ui.js';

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
        <div class="route">${ui.esc(ui.zoneName(job.pickup))} <span class="arrow">→</span> ${ui.esc(ui.zoneName(job.dropoff))}</div>
        <span class="money lime">${ui.money(job.pricing.driverPayout)}</span>
      </div>
      <div class="meta">
        <span>${ui.num(job.distanceKm)} ${lang() === 'ar' ? 'كم' : 'km'}</span>
        <span>${ui.esc(ui.dt(job.scheduledAt))}</span>
        <span>${ui.esc(job.vehicle.code)}</span>
        <span>${job.items.map((i) => `${ui.num(i.quantity)} ${ui.esc(tc(i.category))}`).join(' · ')}</span>
      </div>
      <div class="row" style="margin-top:8px">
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
        <div><div class="route">${ui.esc(ui.zoneName(job.pickup))} → ${ui.esc(ui.zoneName(job.dropoff))}</div>
        <div class="small muted" style="margin-top:4px">${ui.esc(job.pickup.address || '')} → ${ui.esc(job.dropoff.address || '')}</div></div>
        ${ui.badge(job.status)}
      </div>
      <div class="meta" style="margin-top:10px">
        <span>${ui.esc(t('receiver'))}: ${ui.esc(job.receiver.name)} · ${ui.esc(job.receiver.phone)}</span>
        <span>${ui.esc(t('payout'))}: <strong>${ui.money(job.pricing.driverPayout)}</strong></span>
      </div>
      <div class="row wrap" style="margin-top:12px">
        ${next ? `<button class="btn lime" data-advance="${job.id}" data-to="${next}">${ui.esc(ui.statusText(next))} ${ui.arrow()}</button>` : ''}
        <button class="btn outline" data-ping="${job.id}" data-lat="${job.dropoff.lat}" data-lng="${job.dropoff.lng}">${ui.esc(t('track'))}</button>
      </div>
      ${pod ? podPanel(job) : ''}
    </div>`;
}

function podPanel(job) {
  return `
    <div class="card tight" style="margin-top:14px;background:#F6F7F4">
      <h3>${ui.esc(t('proof'))}</h3>
      <div class="two" style="margin-top:12px">
        <div class="field"><label>${ui.esc(t('otp'))}</label>
          <div class="row"><input class="input" id="otp-${job.id}" inputmode="numeric" maxlength="4" placeholder="••••" />
          <button class="btn" data-otp="${job.id}">✓</button></div>
        </div>
        <div class="field"><label>${ui.esc(t('photosProof'))}</label><input class="input" type="file" id="photos-${job.id}" accept="image/*" multiple /></div>
        <div class="field"><label>${ui.esc(t('conditionPhotos'))}</label><input class="input" type="file" id="cond-${job.id}" accept="image/*" multiple /></div>
      </div>
      <div class="field" style="margin-top:10px"><label>${ui.esc(t('signature'))}</label>
        <canvas class="sig" id="sig-${job.id}"></canvas>
      </div>
      <button class="btn lime block" style="margin-top:12px" data-pod="${job.id}" data-lat="${job.dropoff.lat}" data-lng="${job.dropoff.lng}">${ui.esc(t('submitProof'))}</button>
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
          <div class="between"><strong>${ui.esc(t(m.label))}</strong>${m.id === chosen.id ? '<span class="badge lime">✓</span>' : ''}</div>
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
        ui.toast(`${t('remitPendingTitle')} ✓`, 'ok');
      } catch (err) {
        ui.toast(err.message, 'err');
        btn.disabled = false;
      }
    });
  };
  bind();
}

async function load(host) {
  const [profile, feed, active, wallet] = await Promise.all([
    api('/driver/profile'),
    api('/jobs?status=requested'),
    api(`/jobs?status=${ACTIVE}`),
    api('/driver/wallet'),
  ]);
  const p = profile.driverProfile;
  const available = feed.jobs.filter((j) => !skipped.has(j.id));

  host.innerHTML = `
    <div class="page-head between wrap">
      <div><h1>${ui.esc(t('driver'))}</h1>
        <div class="row wrap small muted" style="margin-top:6px">
          <span>${ui.esc(p.vehicleCode || '—')}</span><span>· ${ui.esc(p.plate || '')}</span>
          <span>· ${ui.esc(ui.kycText(p.kycStatus))}</span>
          ${p.fleetName ? `<span>· ${ui.esc(p.fleetName)}</span>` : ''}
          ${p.rating ? `<span>· ★ ${ui.num(p.rating)}</span>` : ''}
        </div>
      </div>
      <button class="btn ${p.available ? 'outline' : 'lime'}" data-avail="${p.available ? 'false' : 'true'}">
        ${p.available ? `● ${ui.esc(t('online'))}` : `○ ${ui.esc(t('offline'))}`}
      </button>
    </div>
    <div class="kpis" style="margin-bottom:18px">
      <div class="kpi"><div class="label">${ui.esc(t('balance'))}</div><div class="value">${ui.money(wallet.balance)}</div><div class="foot">${ui.esc(t('wallet'))}</div></div>
      <div class="kpi"><div class="label">${ui.esc(t('pending'))}</div><div class="value">${ui.money(wallet.pendingPayout)}</div><div class="foot">${ui.esc(t('settlement'))}</div></div>
      <div class="kpi"><div class="label">${ui.esc(t('owed'))}</div><div class="value">${ui.money(wallet.commissionOwed)}</div><div class="foot">${ui.esc(t('capLabel'))} ${ui.money(wallet.commissionCap)}</div></div>
      <div class="kpi"><div class="label">${ui.esc(t('jobs'))}</div><div class="value">${ui.num(wallet.jobsCompleted)}</div><div class="foot">${ui.esc(t('completed'))}</div></div>
    </div>
    <div class="split">
      <div>
        <div class="section-head"><h2>${ui.esc(t('activeJob'))}</h2><span class="small muted">${ui.num(active.jobs.length)}</span></div>
        ${active.jobs.length ? active.jobs.map(activeCard).join('') : ui.empty(t('empty'))}
        <div class="section-head" style="margin-top:24px"><h2>${ui.esc(t('jobFeed'))}</h2><span class="small muted">${ui.num(available.length)}</span></div>
        ${available.length ? `<div class="list">${available.map(feedCard).join('')}</div>` : ui.empty(t('empty'))}
      </div>
      <div class="card">
        <h3>${ui.esc(t('wallet'))}</h3>
        <div class="between" style="margin-top:10px"><span class="muted small">${ui.esc(t('balance'))}</span><strong>${ui.money(wallet.balance)}</strong></div>
        <div class="between"><span class="muted small">${ui.esc(t('pending'))}</span><span>${ui.money(wallet.pendingPayout)}</span></div>
        <div class="between"><span class="muted small">${ui.esc(t('owed'))}</span><span>${ui.money(wallet.commissionOwed)}</span></div>
        ${wallet.pendingRemittances?.length
          ? `<div class="between"><span class="muted small">${ui.esc(t('remitAwaiting'))}</span><span>${ui.money(wallet.pendingRemittances.reduce((s, c) => s + c.amount, 0))}</span></div>
             <div class="tiny muted" style="margin-top:8px">${ui.esc(t('remitWaiting'))}</div>`
          : wallet.commissionOwed > 0
            ? `<button class="btn sm outline block" style="margin-top:10px" data-remit="${wallet.commissionOwed}">${ui.esc(t('settle'))}</button>`
            : ''}
        <div class="tag" style="margin-top:14px">${ui.esc(t('ledger'))}</div>
        <div class="list" style="margin-top:8px;max-height:340px;overflow:auto">
          ${wallet.entries.slice(0, 12).map((e) => `
            <div class="between small" style="padding:6px 0;border-bottom:1px solid var(--line)">
              <div><div>${ui.esc(e.note)}</div><div class="tiny muted">${ui.esc(ui.dt(e.createdAt))} · ${ui.esc(ui.ledgerStateText(e.status))}</div></div>
              <strong>${e.kind === 'payout' ? '+' : '−'}${ui.money(e.amount)}</strong>
            </div>`).join('')}
        </div>
      </div>
    </div>`;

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
      try {
        await api(`/jobs/${btn.dataset.ping}/location`, {
          method: 'POST',
          body: { lat: Number(btn.dataset.lat), lng: Number(btn.dataset.lng) },
        });
        ui.toast(t('saved'), 'ok');
      } catch (err) { ui.toast(err.message, 'err'); }
    }),
  );
  host.querySelectorAll('[data-otp]').forEach((btn) =>
    btn.addEventListener('click', async () => {
      const code = host.querySelector(`#otp-${btn.dataset.otp}`).value.trim();
      try {
        await api(`/jobs/${btn.dataset.otp}/pod/otp`, { method: 'POST', body: { code } });
        ui.toast('✓ ' + t('otp'), 'ok');
      } catch (err) { ui.toast(err.message, 'err'); }
    }),
  );
  host.querySelectorAll('canvas.sig').forEach(bindCanvas);
  host.querySelectorAll('[data-pod]').forEach((btn) =>
    btn.addEventListener('click', async () => {
      const id = btn.dataset.pod;
      const canvas = host.querySelector(`#sig-${id}`);
      const files = host.querySelector(`#photos-${id}`).files;
      const cond = host.querySelector(`#cond-${id}`).files;
      if (!files || !files.length) { ui.toast(t('photosProof'), 'err'); return; }
      if (!cond || !cond.length) { ui.toast(t('conditionPhotos'), 'err'); return; }
      if (!canvas.dataset.dirty) { ui.toast(t('signature'), 'err'); return; }
      const form = new FormData();
      Array.from(files).slice(0, 4).forEach((f) => form.append('photos', f));
      Array.from(cond).slice(0, 4).forEach((f) => form.append('conditionPhotos', f));
      form.append('signature', canvas.toDataURL('image/png'));
      form.append('lat', btn.dataset.lat);
      form.append('lng', btn.dataset.lng);
      btn.disabled = true;
      try {
        await api(`/jobs/${id}/pod`, { method: 'POST', form });
        ui.toast(t('completed'), 'ok');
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
