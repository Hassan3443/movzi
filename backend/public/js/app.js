import { store, me, signIn, signOut, demoAccounts, api } from './api.js';
import { t, tc, lang, statusText, vehicleLabel } from './i18n.js';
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
    : [{ code: 'V0', payloadKg: 200, volumeM3: 0.75 }, { code: 'V1', payloadKg: 750, volumeM3: 3 }, { code: 'V4', payloadKg: 1000, volumeM3: 4 }, { code: 'V2', payloadKg: 1200, volumeM3: 9 }, { code: 'V3', payloadKg: 2500, volumeM3: 18 }];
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

const GUEST_CATS = ['appliance', 'furniture', 'cartons', 'stock'];

/** The landing page's one call to action: a real price, before anyone signs in. */
function guestCard() {
  return `
    <div class="guest-card">
      <div class="between"><span class="tag">${ui.esc(t('guestTitle'))}</span><span class="badge lime">MOVZI</span></div>
      <form id="guest-form" style="margin-top:12px">
        <div class="two">
          <select class="input" name="pickupZoneId" id="guest-from"></select>
          <select class="input" name="dropoffZoneId" id="guest-to"></select>
        </div>
        <div class="chips" id="guest-cats" style="margin-top:12px">
          ${GUEST_CATS.map((c, i) => `<button type="button" class="chip${i === 0 ? ' on' : ''}" data-guest-cat="${c}">${ui.esc(tc(c))}</button>`).join('')}
        </div>
        <button class="btn lime big block" type="submit" style="margin-top:14px">${ui.esc(t('guestCta'))} ${ui.arrow()}</button>
      </form>
      <div id="guest-result" style="margin-top:14px"></div>
    </div>`;
}

function guestResult(est) {
  const price = est.price;
  if (!price) return '';
  const alts = (est.alternatives || [])
    .map((a) => `<div class="alt-row"><span>${ui.esc(lang() === 'ar' ? a.name : a.nameEn)}</span><span class="tnum">${ui.money(a.total)}</span></div>`)
    .join('');
  return `
    <div class="guest-price">
      <div class="between">
        <div>
          <div class="price-num">${ui.num(price.total)}<span class="cur">${lang() === 'ar' ? 'ج.م' : 'EGP'}</span></div>
          <div class="small muted" style="margin-top:4px">${ui.esc(ui.vehicleName(est.vehicle))} · ${ui.num(est.distanceKm)} ${lang() === 'ar' ? 'كم' : 'km'}</div>
        </div>
        <span class="badge lime">${ui.num(est.volumeM3)} m³</span>
      </div>
      ${alts}
      <a class="btn outline block" style="margin-top:12px" href="#/demo">${ui.esc(t('guestContinue'))} ${ui.arrow()}</a>
      <p class="tiny muted" style="margin-top:8px">${ui.esc(t('guestNote'))}</p>
    </div>`;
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
        </div>
        <div>${guestCard()}</div>
      </section>
      <section class="section">
        <div class="grid cols-3">
          <div class="card"><h3>${ui.esc(t('recommended'))}</h3><p class="muted small" style="margin-top:6px">${ui.esc(t('why'))}: ${ui.esc(t('whyBody'))}</p></div>
          <div class="card"><h3>${ui.esc(t('proof'))}</h3><p class="muted small" style="margin-top:6px">${ui.esc(t('proofBody'))}</p></div>
          <div class="card"><h3>${ui.esc(t('wallet'))}</h3><p class="muted small" style="margin-top:6px">${ui.esc(t('walletBody'))}</p></div>
        </div>
      </section>
      <footer class="landing-foot">
        <a class="small muted" href="#/demo">${ui.esc(t('demoFooterLink'))} ${ui.arrow()}</a>
      </footer>
    </div>`;

  root.querySelector('[data-action="lang"]').addEventListener('click', toggleLang);

  let category = GUEST_CATS[0];
  root.querySelectorAll('[data-guest-cat]').forEach((b) =>
    b.addEventListener('click', () => {
      category = b.dataset.guestCat;
      root.querySelectorAll('[data-guest-cat]').forEach((x) => x.classList.toggle('on', x === b));
    }),
  );

  api('/zones')
    .then((zones) => {
      const options = zones
        .map((z) => `<option value="${ui.esc(z.id)}">${ui.esc(lang() === 'ar' ? z.nameAr : z.name)}</option>`)
        .join('');
      const from = document.getElementById('guest-from');
      const to = document.getElementById('guest-to');
      if (!from || !to) return;
      from.innerHTML = options;
      to.innerHTML = options;
      from.value = zones.some((z) => z.id === 'zn_nasr_city') ? 'zn_nasr_city' : zones[0]?.id;
      to.value = zones.some((z) => z.id === 'zn_heliopolis') ? 'zn_heliopolis' : zones[1]?.id;
    })
    .catch(() => {});

  const form = root.querySelector('#guest-form');
  form.addEventListener('submit', async (e) => {
    e.preventDefault();
    const btn = form.querySelector('button[type=submit]');
    const out = document.getElementById('guest-result');
    btn.disabled = true;
    out.innerHTML = ui.loading();
    try {
      const est = await api('/pricing/estimate', {
        method: 'POST',
        idempotencyKey: null,
        body: {
          items: [{ category, quantity: 1 }],
          pickupZoneId: form.pickupZoneId.value,
          dropoffZoneId: form.dropoffZoneId.value,
        },
      });
      out.innerHTML = guestResult(est);
    } catch (err) {
      out.innerHTML = `<div class="small" style="color:var(--danger)">${ui.esc(err.message)}</div>`;
    } finally {
      btn.disabled = false;
    }
  });
}

/** The reviewers' page: the demo accounts and the split-screen simulator, off the public landing. */
function demoPage() {
  root.innerHTML = `
    <header class="topbar"><div class="shell">
      <a class="brand" href="#/"><span class="dot">M</span> MOVZI</a>
      <div class="spacer"></div>
      <button class="ghost" data-action="lang">${ui.esc(t('language'))}</button>
    </div></header>
    <div class="shell">
      <div class="page-head">
        <h1>${ui.esc(t('demoTitle'))}</h1>
        <p class="muted">${ui.esc(t('demoBody'))}</p>
      </div>
      <section class="section">
        <div class="accounts" id="accounts">${ui.loading()}</div>
      </section>
      <section class="section">
        <a class="btn outline big" href="#/simulator">${icon('play')} ${ui.esc(t('openSimulator'))}</a>
      </section>
    </div>`;
  root.querySelector('[data-action="lang"]').addEventListener('click', toggleLang);

  demoAccounts()
    .then((accounts) => {
      const host = document.getElementById('accounts');
      if (!host) return;
      host.innerHTML = accounts
        .filter((account) => !/^\+20100000005[1-4]$/.test(account.phone))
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

function shell(view, opts = {}) {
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

  if (opts.chromeOnly) return;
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
  if (hash.startsWith('/demo')) {
    return demoPage();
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
    // Render the shell chrome only: shell('shipper') would also start renderShipper(),
    // whose async write lands after the detail and replaces it with the home screen.
    shell('shipper', { chromeOnly: true });
    const host = document.getElementById('view');
    if (host) return renderJobDetail(host, id);
    return;
  }
  return shell(hash);
}

window.addEventListener('hashchange', route);
boot();
