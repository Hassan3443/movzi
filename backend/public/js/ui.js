import { lang, statusText, t, vehicleLabel } from './i18n.js';

export const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

const BLANK_PX =
  'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7';

/**
 * An image whose bytes are behind auth. It starts blank and api.hydrateFiles() fills it
 * in with a request that carries the token.
 */
export function fileImg(url, alt = '') {
  return `<img src="${BLANK_PX}" data-file="${esc(url)}" alt="${esc(alt)}" loading="lazy" />`;
}

/** A file picker whose button text is ours: the native one renders in the browser's
 * language, which put "Choose Files" in the middle of an Arabic screen. */
export function fileInput(id, label, options = {}) {
  const multiple = options.multiple !== false;
  const accept = options.accept || 'image/*';
  return `<label class="file-btn btn sm outline" for="${esc(id)}">${esc(label)}</label>
    <input class="sr-only" type="file" id="${esc(id)}" accept="${esc(accept)}"${multiple ? ' multiple' : ''} />
    <span class="file-count" data-count-for="${esc(id)}"></span>`;
}

/** Shows how many files each picker holds, next to its button. */
export function bindFileInputs(root) {
  root.querySelectorAll('input[type=file]').forEach((input) => {
    input.addEventListener('change', () => {
      const out = root.querySelector(`[data-count-for="${input.id}"]`);
      if (!out) return;
      const count = input.files ? input.files.length : 0;
      out.textContent = count ? String(count) : '';
    });
  });
}

/**
 * Latin digits on both surfaces, aligned in columns. The Flutter app prints Latin digits
 * on purpose (money_format.dart: price boards, banks and invoices in Egypt all do), so the
 * web stopped using Intl ar-EG's Arabic-Indic digits to match it. tabular-nums is on body.
 */
export function money(n) {
  const value = Number(n || 0);
  const formatted = new Intl.NumberFormat('en-EG', { maximumFractionDigits: 0 }).format(value);
  return lang() === 'ar' ? `${formatted} ج.م` : `EGP ${formatted}`;
}

/** At most one decimal, and none when it is a whole number: 15%, 86.7%. */
export function pct(n) {
  const r = Math.round(Number(n || 0) * 10) / 10;
  return num(Number.isInteger(r) ? r : r.toFixed(1));
}

export function num(n) {
  return new Intl.NumberFormat('en-EG').format(Number(n || 0));
}

export function dt(iso) {
  if (!iso) return '—';
  return new Intl.DateTimeFormat('en-GB', {
    timeZone: 'Africa/Cairo', day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit',
  }).format(new Date(iso));
}

export function day(iso) {
  return new Intl.DateTimeFormat('en-GB', {
    timeZone: 'Africa/Cairo', weekday: 'short', day: 'numeric', month: 'short',
  }).format(new Date(iso));
}

const TONE = {
  requested: 'amber', assigned: 'blue', en_route_pickup: 'blue', at_pickup: 'blue',
  loaded: 'blue', in_transit: 'blue', at_dropoff: 'amber', delivered: 'lime',
  completed: 'lime', cancelled: 'red', expired: 'grey', disputed: 'red', quoted: 'grey', draft: 'grey',
};

export function badge(status) {
  return `<span class="badge ${TONE[status] || 'grey'}"><i class="dotline"></i>${esc(statusText(status))}</span>`;
}

export function toast(message, kind = '') {
  const host = document.getElementById('toast');
  host.innerHTML = `<div class="t ${kind}">${esc(message)}</div>`;
  clearTimeout(toast._t);
  toast._t = setTimeout(() => { host.innerHTML = ''; }, 3600);
}

export function modal(html) {
  const host = document.getElementById('modal-root');
  host.innerHTML = `<div class="modal-bg"><div class="modal">${html}</div></div>`;
  host.querySelector('.modal-bg').addEventListener('click', (e) => {
    if (e.target.classList.contains('modal-bg')) closeModal();
  });
  return host.querySelector('.modal');
}

export function closeModal() {
  document.getElementById('modal-root').innerHTML = '';
}

export const loading = () => `<div class="loader"></div><p class="center muted small">${esc(t('loading'))}</p>`;

/** Placeholder rows shaped like the list that is coming, so the page does not jump. */
export function skeleton(rows = 3) {
  return `<div class="skeleton-list" aria-hidden="true">${Array.from({ length: rows })
    .map(() => '<div class="skeleton-row"><span class="sk sk-a"></span><span class="sk sk-b"></span><span class="sk sk-c"></span></div>')
    .join('')}</div>`;
}

export const empty = (msg) => `<div class="empty">${esc(msg || t('empty'))}</div>`;

export function money2(n) { return money(n); }

export function zoneName(zone) {
  if (!zone) return '—';
  return lang() === 'ar' ? zone.zoneNameAr || zone.zoneName : zone.zoneName;
}

export function itemLabel(item) {
  return lang() === 'ar' ? item.labelAr || item.label : item.label;
}

export function lineLabel(li) {
  return lang() === 'ar' ? li.labelAr || li.label : li.label;
}

export function vehicleName(v) {
  if (!v) return '—';
  return lang() === 'ar' ? v.name : v.nameEn || v.name;
}

/** The same label from a bare code (V1, V2, V3), for rows that carry no vehicle object. */
export function vehicleNameForCode(code) {
  return code ? vehicleLabel(code) : '—';
}

export function on(root, action, handler) {
  root.addEventListener('click', (e) => {
    const el = e.target.closest(`[data-action="${action}"]`);
    if (!el) return;
    e.preventDefault();
    handler(el, e);
  });
}

export function formValues(form) {
  return Object.fromEntries(new FormData(form).entries());
}

export { statusText, kycText, ledgerKindText, ledgerStateText, channelText, cityText, arrow } from './i18n.js';
