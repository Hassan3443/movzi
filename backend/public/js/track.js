import { api, store } from './api.js';
import { t, lang, statusText, stageOf, stageKeys } from './i18n.js';
import * as ui from './ui.js';
import { icon } from './icons.js';
import { drawMap } from './map.js';

/**
 * The receiver's page. No session, no shell, no navigation: one column that
 * fits a phone, the state of the move, who is bringing it, and the code the
 * driver will ask for. It refreshes itself while it is open.
 */
const POLL_MS = 15000;
let timer = null;
let active = '';

function stopPolling() {
  if (timer) clearInterval(timer);
  timer = null;
  active = '';
}

function zoneLabel(zone) {
  if (!zone) return '—';
  return lang() === 'ar' ? zone.nameAr || zone.name : zone.name;
}

/**
 * Four stages, not eight lines: the receiver wants to know whether the van is coming,
 * loading, moving or done. The exact state stays visible underneath as a status line.
 */
export function stageTracker(status) {
  const { index, cancelled, disputed } = stageOf(status);
  const banner = cancelled
    ? `<div class="stage-banner">${ui.esc(t('stageCancelled'))}</div>`
    : disputed
      ? `<div class="stage-banner">${ui.esc(t('stageDisputed'))}</div>`
      : '';
  return `${banner}
    <ol class="stages">
      ${stageKeys.map((key, i) => {
        // Delivered is the last stage, so it reads as done rather than as the one in flight.
        const done = index >= 0 && (i < index || (i === index && index === 3));
        const now = index >= 0 && i === index && index < 3;
        return `<li class="${done ? 'done' : ''}${now ? ' now' : ''}">
          <span class="pip">${done ? icon('check', 'ico sm') : ''}</span>
          <span class="lbl">${ui.esc(t(key))}</span>
        </li>`;
      }).join('')}
    </ol>
    <div class="stage-status">${ui.esc(t('statusNow'))}: <strong>${ui.esc(statusText(status))}</strong></div>`;
}

function shellHtml(data) {
  // No delivery-code block. The API never sends a code on this route and never should: the
  // link gets forwarded, and the code is what stops a driver finishing a move alone. The
  // branch that rendered it is gone rather than left waiting for a field someone might fill.
  const driver = data.driverName
    ? `<div class="between"><span class="muted small">${ui.esc(t('trackDriver'))}</span><strong>${ui.esc(data.driverName)}</strong></div>`
    : `<div class="between"><span class="muted small">${ui.esc(t('trackDriver'))}</span><span class="muted small">${ui.esc(t('trackNoDriver'))}</span></div>`;
  return `
    <div class="track-page">
      <header class="track-head">
        <div class="brand" style="color:var(--green)"><span class="dot">M</span> MOVZI</div>
        <button class="btn sm outline" data-action="lang">${ui.esc(t('language'))}</button>
      </header>
      <div class="card track-card">
        <div class="track-map" id="track-map"></div>
        <div class="between">
          <span class="tag">${ui.esc(t('trackTitle'))}</span>
          ${ui.badge(data.status)}
        </div>
        <h1 class="track-route">${ui.esc(zoneLabel(data.pickup))} <span class="arrow">→</span> ${ui.esc(zoneLabel(data.dropoff))}</h1>
        <div class="small muted">${ui.esc(ui.dt(data.scheduledAt))} · ${ui.esc(data.vehicleCode)}</div>
        ${stageTracker(data.status)}
        ${driver}
      </div>
      <p class="tiny muted center" style="margin-top:14px">${ui.esc(t('trackSubtitle'))}</p>
    </div>`;
}

export async function renderTrack(root, token) {
  stopPolling();
  document.documentElement.dir = lang() === 'ar' ? 'rtl' : 'ltr';
  root.innerHTML = `<div class="track-page">${ui.loading()}</div>`;

  const draw = async () => {
    let data;
    try {
      data = await api(`/track/${encodeURIComponent(token)}`);
    } catch (err) {
      // A bad token is a dead end: the next tick would ask the same question and get the
      // same answer, so polling stops. Anything else (a blip, a restart, a 500) is
      // temporary, and the page that is already open stays up while the next tick retries.
      if (err && err.status === 404) {
        stopPolling();
        root.innerHTML = `<div class="track-page"><div class="card track-card">
          <div class="tag">${ui.esc(t('trackTitle'))}</div>
          <p style="margin-top:10px">${ui.esc(t('trackInvalid'))}</p>
          <a class="btn outline block" style="margin-top:16px" href="#/">MOVZI</a>
        </div></div>`;
        return false;
      }
      if (!root.querySelector('.track-card')) root.innerHTML = `<div class="track-page">${ui.loading()}</div>`;
      return true;
    }
    root.innerHTML = shellHtml(data);
    mountTrackMap(data);
    root.querySelector('[data-action="lang"]').addEventListener('click', () => {
      store.lang = lang() === 'ar' ? 'en' : 'ar';
      document.documentElement.lang = store.lang;
      document.documentElement.dir = store.lang === 'ar' ? 'rtl' : 'ltr';
      draw();
    });
    return true;
  };

  // Arm the timer only for a link that works. Arming it after a 404 is what kept a dead
  // token polling for as long as the tab stayed open.
  if (await draw()) {
    active = token;
    timer = setInterval(() => { if (active === token) draw(); }, POLL_MS);
  }
  window.addEventListener('hashchange', stopPolling, { once: true });
}

/** The route and, while the move runs, where the van was last seen. */
function mountTrackMap(data) {
  const el = document.getElementById('track-map');
  if (!el) return;
  const points = [];
  if (data.pickupPoint) points.push({ ...data.pickupPoint, label: zoneLabel(data.pickup), fill: '#A1FC32', color: '#0B3D2E' });
  if (data.dropoffPoint) points.push({ ...data.dropoffPoint, label: zoneLabel(data.dropoff), fill: '#0B3D2E', color: '#0B3D2E' });
  if (data.lastPosition) {
    points.push({
      lat: data.lastPosition.lat,
      lng: data.lastPosition.lng,
      label: t('trackVanHere'),
      driver: true,
      fill: '#0B3D2E',
      color: '#A1FC32',
    });
  }
  drawMap(el, {
    points,
    line: data.pickupPoint && data.dropoffPoint ? [data.pickupPoint, data.dropoffPoint] : null,
    interactive: false,
  });
}
