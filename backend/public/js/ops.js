import { api, hydrateFiles } from './api.js';
import { t, lang } from './i18n.js';
import * as ui from './ui.js';
import { icon } from './icons.js';

let dispatchCache = null;

const methodText = (m) =>
  m === 'bank' ? t('remitInstapay') : m === 'cash' ? t('remitCash') : ui.channelText(m);

function kpi(label, value, foot) {
  return `<div class="kpi"><div class="label">${ui.esc(label)}</div><div class="value">${value}</div><div class="foot">${ui.esc(foot || '')}</div></div>`;
}

async function load(host) {
  const [stats, kyc, jobs, ledger, disputes, dispatch, remittances] = await Promise.all([
    api('/ops/stats'),
    api('/ops/kyc?status=submitted'),
    api('/ops/jobs?limit=12'),
    api('/ops/ledger?limit=12'),
    api('/ops/disputes'),
    api('/ops/dispatch'),
    api('/ops/remittances'),
  ]);
  dispatchCache = dispatch;
  const open = disputes.disputes.filter((d) => d.open);

  host.innerHTML = `
    <div class="page-head between wrap">
      <div><h1>${ui.esc(t('dashboard'))}</h1><p class="muted small">${ui.esc(t('heroBadge'))} · ${ui.num(stats.jobsTotal)} ${ui.esc(t('jobs'))}</p></div>
      <span class="badge lime">${ui.esc(t('liveBadge'))}</span>
    </div>
    <div class="kpis">
      ${kpi(t('jobsToday'), ui.num(stats.jobsToday), ui.esc(t('jobs')))}
      ${kpi(t('gmv'), ui.money(stats.gmv), t('last30d'))}
      ${kpi(t('takeRate'), `${ui.pct(stats.takeRatePct)}%`, ui.money(stats.commission))}
      ${kpi(t('fillRate'), `${ui.pct(stats.fillRatePct)}%`, `${ui.num(stats.completedJobs)} ${ui.esc(t('completed'))}`)}
      ${kpi(t('onTime'), `${ui.pct(stats.onTimePct)}%`, t('deliveryWindow'))}
      ${kpi(t('activeDrivers'), ui.num(stats.activeDrivers), `${ui.num(stats.totalDrivers)} ${ui.esc(t('driver'))}`)}
      ${kpi(t('kycQueue'), ui.num(stats.pendingKyc), t('waitingReview'))}
      ${kpi(t('disputes'), ui.num(open.length), t('stateOpen'))}
    </div>

    <div class="split" style="margin-top:22px">
      <div>
        <div class="section-head"><h2>${ui.esc(t('jobs'))}</h2><span class="small muted">${ui.num(jobs.jobs.length)}</span></div>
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
                  <td>${['requested', 'assigned'].includes(j.status) ? `<button class="btn sm outline" data-dispatch="${j.id}" data-class="${j.vehicle.code}">${ui.esc(t('dispatch'))}</button>` : ''}</td>
                </tr>`).join('')}
            </tbody>
          </table>
        </div>

        <div class="section-head" style="margin-top:26px"><h2>${ui.esc(t('ledger'))}</h2><span class="small muted">${ui.money(ledger.totals.commission)} ${ui.esc(t('commission'))}</span></div>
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
      </div>

      <div>
        <div class="section-head"><h2>${ui.esc(t('kycQueue'))}</h2><span class="small muted">${ui.num(kyc.queue.length)}</span></div>
        <div class="list">
          ${kyc.queue.length ? kyc.queue.map((k) => `
            <div class="item">
              <div class="between"><strong>${ui.esc(k.name)}</strong><span class="badge amber">${ui.esc(k.vehicleCode)} · ${ui.esc(k.plate)}</span></div>
              <div class="photos" style="margin-top:6px">
                ${Object.values(k.documents).filter(Boolean).slice(0, 4).map((u) => ui.fileImg(u, 'doc')).join('')}
              </div>
              <div class="row" style="margin-top:8px">
                <button class="btn sm lime grow" data-approve="${k.driverId}">${ui.esc(t('approve'))}</button>
                <button class="btn sm danger" data-reject="${k.driverId}">${ui.esc(t('reject'))}</button>
              </div>
            </div>`).join('') : ui.empty()}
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
        </div>

        <div class="section-head" style="margin-top:24px"><h2>${ui.esc(t('disputes'))}</h2><span class="small muted">${ui.num(open.length)}</span></div>
        <div class="list">
          ${disputes.disputes.length ? disputes.disputes.map((d) => `
            <div class="item">
              <div class="between"><strong>${ui.esc(d.jobId.slice(-8))}</strong>${d.open ? `<span class="badge red">${ui.esc(t('stateOpen'))}</span>` : `<span class="badge grey">${ui.esc(t('stateClosed'))}</span>`}</div>
              <div class="small muted">${ui.esc(d.reason || '')}</div>
              <div class="tiny muted">${ui.esc(d.shipper || '')} · ${ui.esc(d.driver || '')} · ${ui.money(d.amount)}${d.stars ? ` · ${icon('star', 'ico sm')}${ui.num(d.stars)}` : ''}</div>
              ${d.open ? `<button class="btn sm outline" style="margin-top:8px" data-resolve="${d.jobId}">${ui.esc(t('confirm'))}</button>` : ''}
            </div>`).join('') : ui.empty()}
        </div>
      </div>
    </div>`;

  // KYC images are behind auth now: fetch them with the token instead of <img src>.
  void hydrateFiles(host);

  host.querySelectorAll('[data-approve]').forEach((b) =>
    b.addEventListener('click', async () => {
      try { await api(`/ops/kyc/${b.dataset.approve}/approve`, { method: 'POST', body: {} }); ui.toast(t('saved'), 'ok'); load(host); }
      catch (err) { ui.toast(err.message, 'err'); }
    }),
  );
  host.querySelectorAll('[data-reject]').forEach((b) =>
    b.addEventListener('click', async () => {
      const reason = prompt(t('cancelReason')) || 'Documents unclear';
      try { await api(`/ops/kyc/${b.dataset.reject}/reject`, { method: 'POST', body: { reason } }); ui.toast(t('saved'), 'ok'); load(host); }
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
  host.innerHTML = ui.loading();
  try { await load(host); }
  catch (err) { host.innerHTML = `<div class="empty">${ui.esc(err.message)}</div>`; }
}
