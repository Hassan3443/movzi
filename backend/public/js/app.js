import { store, me, signIn, signOut, demoAccounts, api } from './api.js';
import { t, lang, statusText, vehicleLabel } from './i18n.js';
import { vehicleSvg, icon } from './icons.js';
import * as ui from './ui.js';
import { renderShipper, renderOrders, renderNewMove, renderJobDetail } from './shipper.js';
import { renderDriver } from './driver.js';
import { renderOps } from './ops.js';
import { renderSimulator } from './simulator.js';
import { renderTrack } from './track.js';

const root = document.getElementById('root');
let vehicles = [];

export function vehiclesList() { return vehicles; }

export function applyDirection() {
  document.documentElement.lang = lang();
  document.documentElement.dir = lang() === 'ar' ? 'rtl' : 'ltr';
}

function toggleLang() {
  store.lang = lang() === 'ar' ? 'en' : 'ar';
  applyDirection();
  route();
}

async function boot() {
  applyDirection();
  if (store.token) {
    try { await me(); } catch { store.token = ''; }
  }
  route();
}

function heroVehicles() {
  const list = vehicles.length
    ? vehicles
    : [{ code: 'V1', payloadKg: 750, volumeM3: 3 }, { code: 'V2', payloadKg: 1200, volumeM3: 9 }, { code: 'V3', payloadKg: 2500, volumeM3: 18 }];
  return list
    .map(
      (v, i) => `
      <div class="veh-row ${i === 0 ? 'on' : ''}">
        <span class="veh-ico-wrap">${vehicleSvg(v.code)}</span>
        <span class="veh-name">${ui.esc(vehicleLabel(v.code))}</span>
        <span class="veh-cap">${ui.num(v.payloadKg)} ${ui.esc(t('unitKg'))} · ${ui.num(v.volumeM3)} m³</span>
      </div>`,
    )
    .join('');
}

function landing() {
  root.innerHTML = `
    <header class="topbar"><div class="shell">
      <div class="brand"><span class="dot">M</span> MOVZI</div>
      <div class="tag hide-sm">${ui.esc(t('tagline'))}</div>
      <div class="spacer"></div>
      <button class="ghost" data-action="lang">${ui.esc(t('language'))}</button>
    </div></header>
    <div class="shell">
      <section class="hero">
        <div>
          <span class="pill"><i class="dotline" style="background:#0B3D2E"></i> ${ui.esc(t('heroBadge'))}</span>
          <h1 style="margin-top:16px">${ui.esc(t('heroTitle'))}</h1>
          <p class="sub">${ui.esc(t('heroSub'))}</p>
          <div class="row wrap" style="margin-top:22px">
            <a class="btn lime big" href="#/simulator">${icon('play')} ${ui.esc(t('openSimulator'))}</a>
            <span class="badge lime">${ui.esc(t('returnLegNote'))}</span>
          </div>
        </div>
        <div class="hero-art">
          <div class="between"><span class="tag">${ui.esc(t('liveQuote'))}</span><span class="badge lime">MOVZI</span></div>
          <div class="route-line" id="hero-route">${ui.esc(t('demoRoute'))}</div>
          <div class="veh-list" id="hero-vehicles">${heroVehicles()}</div>
          <div class="between hero-total">
            <span class="muted small">${ui.esc(t('total'))}</span>
            <strong id="hero-total">${ui.esc(t('demoTotal'))}</strong>
          </div>
        </div>
      </section>
      <section class="section">
        <div class="section-head"><h2>${ui.esc(t('pickRole'))}</h2><span class="small muted">${ui.esc(t('demoNote'))}</span></div>
        <div class="accounts" id="accounts">${ui.loading()}</div>
      </section>
      <section class="section">
        <div class="grid cols-3">
          <div class="card"><h3>${ui.esc(t('recommended'))}</h3><p class="muted small" style="margin-top:6px">${ui.esc(t('why'))}: ${ui.esc(t('whyBody'))}</p></div>
          <div class="card"><h3>${ui.esc(t('proof'))}</h3><p class="muted small" style="margin-top:6px">${ui.esc(t('proofBody'))}</p></div>
          <div class="card"><h3>${ui.esc(t('wallet'))}</h3><p class="muted small" style="margin-top:6px">${ui.esc(t('walletBody'))}</p></div>
        </div>
      </section>
    </div>`;

  root.querySelector('[data-action="lang"]').addEventListener('click', toggleLang);

  api('/vehicles')
    .then((list) => {
      vehicles = list;
      const host = document.getElementById('hero-vehicles');
      if (host) host.innerHTML = heroVehicles();
    })
    .catch(() => {});

  // The hero total is the pricing engine's answer for the example route, not a number
  // typed into the template: the card says "live quote", so it has to be one.
  api('/pricing/example')
    .then((example) => {
      const route = document.getElementById('hero-route');
      const total = document.getElementById('hero-total');
      if (route) {
        const name = (z) => (lang() === 'ar' ? z.nameAr || z.name : z.name);
        route.textContent = `${name(example.pickup)} ${ui.arrow()} ${name(example.dropoff)}`;
      }
      if (total) total.textContent = ui.money(example.total);
    })
    .catch(() => {});

  demoAccounts()
    .then((accounts) => {
      const host = document.getElementById('accounts');
      if (!host) return;
      host.innerHTML = accounts
        .map(
          (a) => `
        <button class="account" data-phone="${ui.esc(a.phone)}">
          <div class="role">${ui.esc(lang() === 'ar' ? a.labelAr : a.label)}</div>
          <div class="name">${ui.esc(a.name)}</div>
          <div class="small muted" style="margin-top:4px">${ui.esc(lang() === 'ar' ? a.noteAr : a.note)}</div>
          <div class="go">${ui.esc(t('signInAs'))} ${ui.esc(lang() === 'ar' ? a.labelAr : a.label)} ${ui.arrow()}</div>
        </button>`,
        )
        .join('');
      host.querySelectorAll('[data-phone]').forEach((btn) => {
        btn.addEventListener('click', async () => {
          btn.disabled = true;
          try {
            await signIn(btn.dataset.phone);
            location.hash = `#/${store.user.role === 'driver' ? 'driver' : store.user.role === 'shipper' ? 'shipper' : 'ops'}`;
            route();
          } catch (err) {
            ui.toast(err.message, 'err');
            btn.disabled = false;
          }
        });
      });
    })
    .catch(() => {
      const host = document.getElementById('accounts');
      if (!host) return;
      host.innerHTML = `<div class="card" style="grid-column:1/-1">
        <h3>${ui.esc(t('demoOff'))}</h3>
        <p class="muted small" style="margin-top:6px">${ui.esc(t('demoOffBody'))}</p>
      </div>`;
    });
}

/** What each role sees in the top bar. The customer's two tabs are home and orders. */
const NAV = {
  shipper: [{ route: 'shipper', key: 'homeTitle' }, { route: 'orders', key: 'myJobs' }],
  driver: [{ route: 'driver', key: 'driver' }],
  ops: [{ route: 'ops', key: 'ops' }],
};

function shell(view) {
  const role = store.user.role;
  const surfaces = (NAV[role] || NAV.shipper).map((n) => n.route);
  const current = view.split('/')[1] || surfaces[0];
  root.innerHTML = `
    <header class="topbar"><div class="shell">
      <a class="brand" href="#/${surfaces[0]}"><span class="dot">M</span> MOVZI</a>
      <div class="nav">
        ${(NAV[role] || NAV.shipper)
          .map(
            (n) =>
              `<button data-nav="${n.route}" class="${current === n.route ? 'active' : ''}">${ui.esc(t(n.key))}</button>`,
          )
          .join('')}
      </div>
      <div class="spacer"></div>
      <div class="userchip"><span class="avatar">${ui.esc(store.user.name.slice(0, 1))}</span><span class="hide-sm">${ui.esc(store.user.name)}</span></div>
      <button class="ghost" data-action="lang">${ui.esc(t('language'))}</button>
      <button class="ghost" data-action="signout">${ui.esc(t('signOut'))}</button>
    </div></header>
    <div class="shell"><main id="view"></main></div>`;

  root.querySelectorAll('[data-nav]').forEach((b) =>
    b.addEventListener('click', () => { location.hash = `#/${b.dataset.nav}`; }),
  );
  root.querySelector('[data-action="lang"]').addEventListener('click', toggleLang);
  root.querySelector('[data-action="signout"]').addEventListener('click', async () => {
    await signOut();
    location.hash = '#/';
    route();
  });

  const host = document.getElementById('view');
  if (current === 'shipper') return renderShipper(host);
  if (current === 'orders') return renderOrders(host);
  if (current === 'new') return renderNewMove(host);
  if (current === 'driver') return renderDriver(host, {});
  return renderOps(host, {});
}

async function route() {
  applyDirection();
  const hash = location.hash.replace(/^#/, '') || '/';
  // The receiver link and the simulator are public: neither needs a session.
  if (hash.startsWith('/track/')) {
    return renderTrack(root, hash.split('/')[2] || '');
  }
  if (hash.startsWith('/simulator')) {
    return renderSimulator(root);
  }
  if (!store.user) return landing();
  if (hash === '/' || hash === '') {
    const home = store.user.role === 'driver' ? 'driver' : store.user.role === 'shipper' ? 'shipper' : 'ops';
    location.hash = `#/${home}`;
    return;
  }
  if (hash.startsWith('/new') || hash.startsWith('/orders')) {
    if (!store.user) return landing();
    return shell(hash);
  }
  if (hash.startsWith('/job/')) {
    const id = hash.split('/')[2];
    shell('shipper');
    const host = document.getElementById('view');
    if (host) return renderJobDetail(host, id);
    return;
  }
  return shell(hash);
}

window.addEventListener('hashchange', route);
boot();
