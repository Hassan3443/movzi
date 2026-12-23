import { api, hydrateFiles } from './api.js';
import { t, lang } from './i18n.js';
import * as ui from './ui.js';
import { icon } from './icons.js';
import { drawMap } from './map.js';

let dispatchCache = null;

const methodText = (m) =>
  m === 'bank' ? t('remitInstapay') : m === 'cash' ? t('remitCash') : ui.channelText(m);

function kpi(label, value, foot) {
  return `<div class="kpi"><div class="label">${ui.esc(label)}</div><div class="value">${value}</div><div class="foot">${ui.esc(foot || '')}</div></div>`;
}

let section = 'overview';
let mapTimer = null;

const SECTIONS = [
  { key: 'overview', label: 'dashboard', icon: 'list' },
  { key: 'kyc', label: 'kycQueue', icon: 'shield' },
  { key: 'jobs', label: 'jobs', icon: 'carton' },
  { key: 'map', label: 'liveMap', icon: 'map' },
  { key: 'ledger', label: 'ledger', icon: 'wallet' },
  { key: 'disputes', label: 'disputes', icon: 'bolt' },
];

function stopMapPolling() {
  if (mapTimer) clearInterval(mapTimer);
  mapTimer = null;
}

/**
 * The live map. No basemap: the points are the last positions the drivers reported, laid on
 * a plain grid over their own bounding box, which is enough to see who is where and who has
 * gone quiet. It polls the positions route every 15 seconds while it is on screen.
 */
/** Where every running move was last seen, on a real basemap. */
function mountOpsMap(jobs) {
  const el = document.getElementById('ops-map');
  if (!el) return;
  const withPing = jobs.filter((j) => j.last);
  if (!withPing.length) return;
  drawMap(el, {
    points: withPing.map((j) => ({
      lat: j.last.lat,
      lng: j.last.lng,
      label: `${j.jobId.slice(-5)} · ${j.driver?.name || ''}`,
      fill: '#A1FC32',
      color: '#0B3D2E',
      driver: true,
    })),
  });
}

function mapPane(positions) {
  const anyPing = positions.jobs.some((j) => j.last);
  return `
    <div class="card" style="padding:12px">
      <div class="ops-map-live" id="ops-map"${anyPing ? '' : ' hidden'}></div>
      ${anyPing ? '' : `<div class="empty">${ui.esc(t('mapEmpty'))}</div>`}
      <div class="tiny muted" style="margin-top:8px">${ui.esc(t('mapNote'))} · <span dir="ltr">${ui.esc(ui.dt(positions.generatedAt))}</span></div>
    </div>
    <div class="card tight table-wrap" style="padding:0;margin-top:14px">
      <table class="tbl">
        <thead><tr><th>#</th><th>${ui.esc(t('status'))}</th><th>${ui.esc(t('driver'))}</th><th>${ui.esc(t('track'))}</th></tr></thead>
        <tbody>
          ${positions.jobs.map((j) => `<tr>
            <td class="tiny muted">${ui.esc(j.jobId.slice(-6))}</td>
            <td>${ui.badge(j.status)}</td>
            <td>${ui.esc(j.driver?.name || '—')}<div class="tiny muted">${ui.esc(j.driver?.plate || '')}</div></td>
            <td class="tiny">${j.last ? `<span dir="ltr">${ui.esc(ui.dt(j.last.at))}</span>` : `<span class="badge grey">${ui.esc(t('mapNoPing'))}</span>`}</td>
          </tr>`).join('')}
        </tbody>
      </table>
    </div>`;
}

async function load(host) {
  const [stats, kyc, jobs, ledger, disputes, dispatch, remittances, review] = await Promise.all([
    api('/ops/stats'),
    api('/ops/kyc?status=submitted'),
    api('/ops/jobs?limit=12'),
    api('/ops/ledger?limit=12'),
    api('/ops/disputes'),
    api('/ops/dispatch'),
    api('/ops/remittances'),
    api('/ops/service-review'),
  ]);
  dispatchCache = dispatch;
  const open = disputes.disputes.filter((d) => d.open);

  const panes = {
    overview: `
      <div class="kpis">
        ${kpi(t('jobsToday'), ui.num(stats.jobsToday), ui.esc(t('jobs')))}
        ${kpi(t('gmv'), ui.money(stats.gmv), t('last30d'))}
        ${kpi(t('takeRate'), `${ui.pct(stats.takeRatePct)}%`, ui.money(stats.commission))}
        ${kpi(t('fillRate'), `${ui.pct(stats.fillRatePct)}%`, `${ui.num(stats.completedJobs)} ${ui.esc(t('completed'))}`)}
      </div>
      <div class="kpis" style="margin-top:14px">
        ${kpi(t('onTime'), `${ui.pct(stats.onTimePct)}%`, t('deliveryWindow'))}
        ${kpi(t('activeDrivers'), ui.num(stats.activeDrivers), `${ui.num(stats.totalDrivers)} ${ui.esc(t('driver'))}`)}
        ${kpi(t('kycQueue'), ui.num(stats.pendingKyc), t('waitingReview'))}
        ${kpi(t('disputes'), ui.num(open.length), t('stateOpen'))}
      </div>`,
    kyc: `
      <div class="list">
        ${kyc.queue.length ? kyc.queue.map((k) => `
          <div class="card">
            <div class="between"><div><strong>${ui.esc(k.name)}</strong>
              <div class="tiny muted">${ui.esc(k.vehicleCode)} · ${ui.esc(k.plate)}</div></div>
              <span class="badge amber">${ui.esc(t('waitingReview'))}</span></div>
            <div class="kyc-docs">
              ${Object.entries(k.documents).filter(([, u]) => u).map(([paper, u]) => `<button class="kyc-doc" data-doc="${ui.esc(u)}" data-paper="${ui.esc(paper)}" data-driver="${ui.esc(k.driverId)}">${ui.fileImg(u, 'doc')}</button>`).join('')}
            </div>
            <div class="row" style="margin-top:12px">
              <button class="btn lime grow" data-approve="${k.driverId}" data-case="${ui.esc(k.submissionId)}" data-papers="${ui.esc(JSON.stringify(k.documents))}" disabled>${ui.esc(t('approve'))}</button>
              <button class="btn danger" data-reject="${k.driverId}" data-case="${ui.esc(k.submissionId)}">${ui.esc(t('reject'))}</button>
            </div>
          </div>`).join('') : ui.empty(t('kycNone'))}
      </div>`,
    jobs: `
      ${review.locked.length ? `<div class="card"><h3>${lang()==='ar'?'أكواد تسليم موقوفة':'Locked deliveries'}</h3>
        ${review.locked.map(j => `<button class="btn outline" data-rotate="${ui.esc(j.id)}">${ui.esc(j.reference)} · ${lang()==='ar'?'إصدار كود جديد':'Replace code'}</button>`).join('')}</div>` : ''}
      ${review.feedback.length ? `<details class="card"><summary>${lang()==='ar'?'آخر التقييمات المنخفضة':'Recent low ratings'}</summary>
        ${review.feedback.map(f => `<p>${ui.esc(f.reference)} · ${ui.num(f.stars)}/5</p>`).join('')}</details>` : ''}
      <div class="card tight table-wrap" style="padding:0">
        <table class="tbl">
          <thead><tr><th>#</th><th>${ui.esc(t('from'))} <span class="arrow">${ui.arrow()}</span> ${ui.esc(t('to'))}</th><th>${ui.esc(t('vehicle'))}</th><th>${ui.esc(t('total'))}</th><th>${ui.esc(t('status'))}</th><th></th></tr></thead>
          <tbody>
            ${jobs.jobs.map((j) => `
              <tr>
                <td class="tiny muted">${ui.esc(j.id.slice(-6))}</td>
                <td>${ui.esc(ui.zoneName(j.pickup))} <span class="arrow">${ui.arrow()}</span> ${ui.esc(ui.zoneName(j.dropoff))}<div class="tiny muted">${ui.esc(j.driver?.name || '—')}</div></td>
                <td>${ui.esc(ui.vehicleNameForCode(j.vehicle.code))}</td>
                <td>${ui.money(j.pricing.total)}</td>
                <td>${ui.badge(j.status)}</td>
                <td>${['requested', 'assigned'].includes(j.status) ? `<button class="btn sm outline" data-dispatch="${j.id}" data-class="${j.vehicle.code}">${ui.esc(t('dispatch'))}</button>` : ''}
                ${j.driverId && ['assigned','en_route_pickup','at_pickup'].includes(j.status) ? `<button class="btn sm outline" data-release="${ui.esc(j.id)}" data-driver="${ui.esc(j.driverId)}">${lang() === 'ar' ? 'إعادة طرح' : 'Re-offer'}</button>` : ''}
                ${j.podOtpVerifiedAt ? `<small>${lang() === 'ar' ? 'تم التحقق' : 'Verified'} ${ui.esc(new Date(j.podOtpVerifiedAt).toLocaleString())}</small>` : ''}</td>
              </tr>`).join('')}
          </tbody>
        </table>
      </div>`,
    map: `<div id="map-pane">${ui.loading()}</div>`,
    ledger: `
      <div class="card tight table-wrap" style="padding:0">
        <table class="tbl">
          <thead><tr><th>${ui.esc(t('driver'))}</th><th>${ui.esc(t('colType'))}</th><th>${ui.esc(t('total'))}</th><th>${ui.esc(t('colChannel'))}</th><th>${ui.esc(t('status'))}</th></tr></thead>
          <tbody>
            ${ledger.entries.map((e) => `
              <tr>
                <td>${ui.esc(e.driverName)}<div class="tiny muted">${ui.esc(e.jobId ? e.jobId.slice(-6) : '—')}</div></td>
                <td>${ui.esc(ui.ledgerKindText(e.kind))}</td>
                <td>${ui.money(e.amount)}</td>
                <td>${ui.esc(ui.channelText(e.channel))}</td>
                <td><span class="badge ${e.status === 'settled' ? 'lime' : 'amber'}">${ui.esc(ui.ledgerStateText(e.status))}</span></td>
              </tr>`).join('')}
          </tbody>
        </table>
      </div>
      <div class="section-head" style="margin-top:24px"><h2>${ui.esc(t('remittances'))}</h2><span class="small muted">${ui.money(remittances.pendingTotal)}</span></div>
      <div class="list">
        ${remittances.claims.length ? remittances.claims.map((c) => `
          <div class="item">
            <div class="between"><strong>${ui.esc(c.driverName)}</strong><span class="badge amber">${ui.esc(t('remitPendingBadge'))}</span></div>
            <div class="small">${ui.money(c.amount)} · ${ui.esc(methodText(c.method))} · <span class="tnum">${ui.esc(c.reference)}</span></div>
            <div class="tiny muted">${ui.esc(t('remitDriverOwed'))} ${ui.money(c.commissionOwed)} · ${ui.esc(ui.dt(c.createdAt))}</div>
            <div class="row" style="margin-top:8px">
              <button class="btn sm lime grow" data-remit-confirm="${c.id}">${ui.esc(t('remitConfirmAction'))}</button>
              <button class="btn sm danger" data-remit-reject="${c.id}">${ui.esc(t('remitRejectAction'))}</button>
            </div>
          </div>`).join('') : ui.empty(t('remitNone'))}
      </div>`,
    disputes: `
      <div class="list">
        ${disputes.disputes.length ? disputes.disputes.map((d) => `
          <div class="item">
            <div class="between"><strong>${ui.esc(d.jobId.slice(-8))}</strong>${d.open ? `<span class="badge red">${ui.esc(t('stateOpen'))}</span>` : `<span class="badge grey">${ui.esc(t('stateClosed'))}</span>`}</div>
            <div class="small muted">${ui.esc(d.reason || '')}</div>
            <div class="tiny muted">${ui.esc(d.shipper || '')} · ${ui.esc(d.driver || '')} · ${ui.money(d.amount)}${d.stars ? ` · ${icon('star', 'ico sm')}${ui.num(d.stars)}` : ''}</div>
            ${d.open ? `<button class="btn sm outline" style="margin-top:8px" data-resolve="${d.jobId}">${ui.esc(t('confirm'))}</button>` : ''}
          </div>`).join('') : ui.empty()}
      </div>`,
  };

  host.innerHTML = `
    <div class="ops-shell">
      <nav class="ops-side">
        ${SECTIONS.map((x) => `<button class="${section === x.key ? 'on' : ''}" data-section="${x.key}">${icon(x.icon, 'ico sm')} ${ui.esc(t(x.label))}</button>`).join('')}
      </nav>
      <div class="ops-main">
        <div class="page-head between wrap">
          <div><h1>${ui.esc(t(SECTIONS.find((x) => x.key === section).label))}</h1>
            <p class="muted small">${ui.esc(t('heroBadge'))} · ${ui.num(stats.jobsTotal)} ${ui.esc(t('jobs'))}</p></div>
          <span class="badge lime">${ui.esc(t('liveBadge'))}</span>
        </div>
        <div class="ops-pane">${panes[section]}</div>
      </div>
    </div>`;

  host.querySelectorAll('[data-section]').forEach((b) =>
    b.addEventListener('click', () => {
      stopMapPolling();
      section = b.dataset.section;
      load(host);
    }),
  );

  if (section === 'map') {
    const paint = async () => {
      const box = host.querySelector('#map-pane');
      if (!box) { stopMapPolling(); return; }
      try {
        const positions = await api('/ops/positions');
        box.innerHTML = mapPane(positions);
        mountOpsMap(positions.jobs);
      } catch (err) {
        box.innerHTML = `<div class="empty">${ui.esc(err.message)}</div>`;
      }
    };
    await paint();
    mapTimer = setInterval(paint, 15000);
  }

  // KYC documents open big enough to read: the queue is a review job, not a glance.
  host.querySelectorAll('[data-doc]').forEach((b) =>
    b.addEventListener('click', () => {
      const m = ui.modal(`<div class="doc-view">${ui.fileImg(b.dataset.doc, 'document')}</div>
        <button class="btn outline block" style="margin-top:12px" data-close>${ui.esc(t('closeLabel'))}</button>`);
      m.querySelector('[data-close]').addEventListener('click', ui.closeModal);
      void hydrateFiles(m);
    }),
  );

  // KYC images are behind auth now: fetch them with the token instead of <img src>.
  void hydrateFiles(host);

  // Approving is a statement that someone opened every paper. Each tile counts as
  // seen when its full-size view is opened, and the approve button stays disabled
  // until they all have been: the server refuses the rest (audit page 11).
  const seen = new Map();
  host.querySelectorAll('[data-paper]').forEach((b) => {
    if (!seen.has(b.dataset.driver)) seen.set(b.dataset.driver, new Set());
    b.addEventListener('click', () => seen.get(b.dataset.driver).add(b.dataset.paper));
  });
  const refreshApprove = (driverId) => {
    const button = host.querySelector(`[data-approve="${driverId}"]`);
    if (!button) return;
    const papers = JSON.parse(button.dataset.papers || '{}');
    const required = Object.keys(papers).filter((k) => papers[k]);
    const got = seen.get(driverId) || new Set();
    const missing = required.filter((k) => !got.has(k));
    button.disabled = missing.length > 0;
    button.textContent = missing.length
      ? `${t('approve')} · ${missing.length} ${t('unreadPapers')}`
      : t('approve');
  };
  host.querySelectorAll('[data-paper]').forEach((b) =>
    b.addEventListener('click', () => refreshApprove(b.dataset.driver)),
  );

  host.querySelectorAll('[data-approve]').forEach((b) =>
    b.addEventListener('click', async () => {
      const papers = JSON.parse(b.dataset.papers || '{}');
      const reviewedPapers = Object.keys(papers).filter((k) => papers[k]);
      try {
        await api(`/ops/kyc/${b.dataset.approve}/approve`, { method: 'POST', body: { submissionId: b.dataset.case, reviewedPapers } });
        ui.toast(t('saved'), 'ok');
        load(host);
      } catch (err) { ui.toast(err.message, 'err'); }
    }),
  );
  host.querySelectorAll('[data-reject]').forEach((b) =>
    b.addEventListener('click', async () => {
      const reason = prompt(t('cancelReason')) || 'Documents unclear';
      try { await api(`/ops/kyc/${b.dataset.reject}/reject`, { method: 'POST', body: { submissionId: b.dataset.case, reason } }); ui.toast(t('saved'), 'ok'); load(host); }
      catch (err) { ui.toast(err.message, 'err'); }
    }),
  );
  host.querySelectorAll('[data-remit-confirm]').forEach((b) =>
    b.addEventListener('click', async () => {
      try {
        const res = await api(`/ops/remittances/${b.dataset.remitConfirm}/confirm`, { method: 'POST', body: {} });
        ui.toast(`${t('remitConfirmed')} · ${ui.money(res.allocated)}`, 'ok');
        load(host);
      } catch (err) { ui.toast(err.message, 'err'); }
    }),
  );
  host.querySelectorAll('[data-remit-reject]').forEach((b) =>
    b.addEventListener('click', async () => {
      const reason = prompt(t('remitRejectReason'));
      if (!reason) return;
      try {
        await api(`/ops/remittances/${b.dataset.remitReject}/reject`, { method: 'POST', body: { reason } });
        ui.toast(t('saved'), 'ok');
        load(host);
      } catch (err) { ui.toast(err.message, 'err'); }
    }),
  );
  host.querySelectorAll('[data-resolve]').forEach((b) =>
    b.addEventListener('click', () => {
      const m = ui.modal(`<h2>${ui.esc(t('disputes'))}</h2>
        <div class="field" style="margin-top:12px"><label>${ui.esc(t('colOutcome'))}</label>
          <select class="input" id="outcome"><option value="upheld_shipper">${ui.esc(t('outcomeShipper'))}</option><option value="upheld_driver">${ui.esc(t('outcomeDriver'))}</option><option value="split">${ui.esc(t('outcomeSplit'))}</option><option value="no_action">${ui.esc(t('outcomeNoAction'))}</option></select>
        </div>
        <div class="field" style="margin-top:10px"><label>${ui.esc(t('colNote'))}</label><input class="input" id="note" value="${ui.esc(t('opsNote'))}" /></div>
        <div class="row" style="margin-top:14px"><button class="btn lime grow" data-do>${ui.esc(t('confirm'))}</button><button class="btn outline" data-close>${ui.esc(t('cancel'))}</button></div>`);
      m.querySelector('[data-close]').addEventListener('click', ui.closeModal);
      m.querySelector('[data-do]').addEventListener('click', async () => {
        try {
          await api(`/ops/jobs/${b.dataset.resolve}/resolve`, {
            method: 'POST',
            body: { outcome: m.querySelector('#outcome').value, note: m.querySelector('#note').value },
          });
          ui.closeModal(); ui.toast(t('saved'), 'ok'); load(host);
        } catch (err) { ui.toast(err.message, 'err'); }
      });
    }),
  );
  host.querySelectorAll('[data-rotate]').forEach(button => {
    button.addEventListener('click', async () => {
      const ar = lang() === 'ar';
      const reason = window.prompt(ar ? 'بعد التحقق من المستلم، اكتب سبب تغيير الكود بدون أرقام التسليم' : 'Verify the recipient first. Enter a reason without any delivery codes.');
      if (!reason || reason.trim().length < 3) return;
      try {
        await api('/ops/jobs/' + button.dataset.rotate + '/rotate-code', { method:'POST', body:{reason} });
        ui.toast(ar ? 'اطلب من العميل تحديث النقلة لعرض الكود الجديد' : 'Ask the customer to refresh the move', 'ok');
        load(host);
      } catch (err) { ui.toast(err.message,'err'); }
    });
  });
  host.querySelectorAll('[data-release]').forEach((button) => {
    button.addEventListener('click', async () => {
      const reason = window.prompt(lang() === 'ar' ? 'سبب فك الإسناد وإعادة طرح النقلة قبل التحميل (٣ حروف على الأقل)' : 'Reason to release and re-offer before loading (min 3 characters)');
      if (!reason || reason.trim().length < 3) return;
      try {
        await api(`/ops/jobs/${button.dataset.release}/release`, { method: 'POST', body: { driverId: button.dataset.driver, reason } });
        load(host);
      } catch (err) { ui.toast(err.message, 'err'); }
    });
  });
  host.querySelectorAll('[data-dispatch]').forEach((b) =>
    b.addEventListener('click', () => {
      const klass = b.dataset.class;
      const drivers = (dispatchCache?.drivers || []).filter((d) => d.vehicle_code === klass);
      const m = ui.modal(`<h2>${ui.esc(t('dispatch'))}</h2>
        <p class="small muted" style="margin-top:6px">${ui.esc(klass)}</p>
        <div class="list" style="margin-top:12px">
          ${drivers.length ? drivers.map((d) => `<button class="item clickable" data-pick="${d.id}" style="width:100%;text-align:start"><div class="between"><strong>${ui.esc(d.name)}</strong><span class="badge ${d.available ? 'lime' : 'grey'}">${d.available ? ui.esc(t('stateAvailable')) : ui.esc(t('stateOffline'))}</span></div></button>`).join('') : ui.empty(t('noDriverForClass'))}
        </div>
        <button class="btn outline block" style="margin-top:12px" data-close>${ui.esc(t('cancel'))}</button>`);
      m.querySelector('[data-close]').addEventListener('click', ui.closeModal);
      m.querySelectorAll('[data-pick]').forEach((p) =>
        p.addEventListener('click', async () => {
          try {
            await api(`/ops/jobs/${b.dataset.dispatch}/assign`, { method: 'POST', body: { driverId: p.dataset.pick } });
            ui.closeModal(); ui.toast(t('saved'), 'ok'); load(host);
          } catch (err) { ui.toast(err.message, 'err'); }
        }),
      );
    }),
  );
}

export async function renderOps(host) {
  host.innerHTML = ui.skeleton(4);
  try { await load(host); }
  catch (err) { host.innerHTML = `<div class="empty">${ui.esc(err.message)}</div>`; }
}
