import { store, me, signIn, signOut, demoAccounts } from './api.js';
import { t, lang, statusText } from './i18n.js';
import * as ui from './ui.js';
import { renderShipper, renderJobDetail } from './shipper.js';
import { renderDriver } from './driver.js';
import { renderOps } from './ops.js';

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
            <span class="badge">ربع نقل · Light</span>
            <span class="badge">نص نقل · Medium</span>
            <span class="badge">جامبو · Jumbo</span>
            <span class="badge lime">${ui.esc(t('returnLegNote'))}</span>
          </div>
        </div>
        <div class="hero-art">
          <div class="tag">LIVE QUOTE</div>
          <div style="font-size:22px;font-weight:800;margin-top:6px">مدينة نصر → مصر الجديدة</div>
          <div class="plate">
            <div class="between"><span class="muted">${ui.esc(t('vehicle'))}</span><strong>ربع نقل</strong></div>
            <div class="bar lime"></div>
            <div class="bar" style="width:88%"></div>
            <div class="bar" style="width:46%"></div>
            <div class="between" style="margin-top:14px"><span class="muted">${ui.esc(t('total'))}</span><strong style="font-size:22px">327 ج.م</strong></div>
          </div>
        </div>
      </section>
      <section class="section">
        <div class="section-head"><h2>${ui.esc(t('pickRole'))}</h2><span class="small muted">${ui.esc(t('demoNote'))}</span></div>
        <div class="accounts" id="accounts">${ui.loading()}</div>
      </section>
      <section class="section">
        <div class="grid" style="grid-template-columns:repeat(3,1fr)">
          <div class="card"><h3>${ui.esc(t('recommended'))}</h3><p class="muted small" style="margin-top:6px">${ui.esc(t('why'))}: الحجم والوزن يحددوا الفئة — ربع نقل، نص نقل، أو جامبو.</p></div>
          <div class="card"><h3>${ui.esc(t('proof'))}</h3><p class="muted small" style="margin-top:6px">OTP + جيوفنس 500 م + صور + توقيع.</p></div>
          <div class="card"><h3>${ui.esc(t('wallet'))}</h3><p class="muted small" style="margin-top:6px">85% للسواق فور التسليم، 15% عمولة MOVZI.</p></div>
        </div>
      </section>
    </div>`;

  root.querySelector('[data-action="lang"]').addEventListener('click', toggleLang);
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
          <div class="go">${ui.esc(t('signInAs'))} ${ui.esc(a.label)} ←</div>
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
        <h3>${ui.esc(lang() === 'ar' ? 'الحسابات التجريبية مش مفعّلة' : 'Demo accounts are off')}</h3>
        <p class="muted small" style="margin-top:6px">${ui.esc(
          lang() === 'ar'
            ? 'السيرفر شغال من غير .env. اعمل cp .env.example .env في فولدر backend وأعد تشغيله، وهتلاقي حسابات العميل والسواق والتشغيل هنا.'
            : 'This server is running without .env. Copy .env.example to .env in backend/ and restart, and the shipper, driver and ops accounts appear here.',
        )}</p>
      </div>`;
    });
}

function shell(view) {
  const role = store.user.role;
  const surfaces = role === 'driver' ? ['driver'] : role === 'shipper' ? ['shipper'] : ['ops'];
  const current = view.split('/')[1] || surfaces[0];
  root.innerHTML = `
    <header class="topbar"><div class="shell">
      <a class="brand" href="#/${surfaces[0]}"><span class="dot">M</span> MOVZI</a>
      <div class="nav">
        ${surfaces
          .map(
            (s) =>
              `<button data-nav="${s}" class="${current === s ? 'active' : ''}">${ui.esc(t(s))}</button>`,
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
  if (current === 'shipper') return renderShipper(host, { jobId: view.split('/')[2] });
  if (current === 'driver') return renderDriver(host, {});
  return renderOps(host, {});
}

async function route() {
  applyDirection();
  const hash = location.hash.replace(/^#/, '') || '/';
  if (!store.user) return landing();
  if (hash === '/' || hash === '') {
    const home = store.user.role === 'driver' ? 'driver' : store.user.role === 'shipper' ? 'shipper' : 'ops';
    location.hash = `#/${home}`;
    return;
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
