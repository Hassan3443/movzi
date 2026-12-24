/**
 * Line icons, drawn inline on a 24 by 24 grid: stroke only, currentColor, so an icon
 * takes the colour of whatever it sits in and costs no request. They replace the
 * emoji and the ★ ✓ ● ▶ glyphs that used to stand in for icons in the middle of text.
 */
const PATHS = {
  fridge: '<rect x="6" y="2.5" width="12" height="19" rx="2"/><path d="M6 10h12M9 5.5v2M9 13v2"/>',
  washer: '<rect x="4" y="2.5" width="16" height="19" rx="2"/><path d="M4 7.5h16"/><circle cx="12" cy="13.5" r="4.5"/><path d="M8 5h.01"/>',
  sofa: '<path d="M4 11.5V9a2 2 0 0 1 4 0v2.5M20 11.5V9a2 2 0 0 0-4 0v2.5"/><rect x="4" y="11.5" width="16" height="5" rx="1.5"/><path d="M7 16.5v2M17 16.5v2"/>',
  carton: '<path d="M3 8l9-4 9 4-9 4-9-4z"/><path d="M3 8v8l9 4 9-4V8"/><path d="M12 12v8"/>',
  mattress: '<rect x="3" y="9" width="18" height="8" rx="2"/><path d="M3 13h18M7 9V6.5M17 9V6.5"/>',
  stairs: '<path d="M4 20h4v-4h4v-4h4V8h4"/>',
  phone: '<path d="M6.5 3h3l1.5 4-2 1.5a12 12 0 0 0 6.5 6.5L17 13l4 1.5v3a2 2 0 0 1-2 2A16 16 0 0 1 4 5a2 2 0 0 1 2-2z"/>',
  map: '<path d="M9 4 3 6v14l6-2 6 2 6-2V4l-6 2-6-2z"/><path d="M9 4v14M15 6v14"/>',
  wallet: '<rect x="3" y="6" width="18" height="13" rx="2"/><path d="M3 10h18"/><circle cx="17" cy="14" r="1"/>',
  list: '<path d="M8 6h13M8 12h13M8 18h13"/><path d="M3.5 6h.01M3.5 12h.01M3.5 18h.01"/>',
  user: '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
  camera: '<path d="M3 8h4l2-2h6l2 2h4v11H3z"/><circle cx="12" cy="13" r="3.5"/>',
  shield: '<path d="M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z"/><path d="M9 12l2 2 4-4"/>',
  bolt: '<path d="M13 2 4 14h6l-1 8 9-12h-6z"/>',
  pin: '<path d="M12 21s7-6.2 7-11a7 7 0 1 0-14 0c0 4.8 7 11 7 11z"/><circle cx="12" cy="10" r="2.5"/>',
  check: '<path d="M4 12.5l5 5L20 6.5"/>',
  star: '<path d="M12 3l2.8 5.9 6.4.9-4.6 4.5 1.1 6.4L12 17.7 6.3 20.7l1.1-6.4L2.8 9.8l6.4-.9z"/>',
  clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3.5 2"/>',
  doc: '<path d="M6 3h8l4 4v14H6z"/><path d="M14 3v4h4"/>',
  search: '<circle cx="11" cy="11" r="7"/><path d="M20 20l-3.5-3.5"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  minus: '<path d="M5 12h14"/>',
  chevron: '<path d="M15 6l-6 6 6 6"/>',
  play: '<path d="M8 5l11 7-11 7z"/>',
  mic: '<rect x="9" y="2.5" width="6" height="11" rx="3"/><path d="M5 11a7 7 0 0 0 14 0M12 18v3.5"/>',
  arrow: '<path d="M4 12h16M13 5l7 7-7 7"/>',
};

export function icon(name, cls = 'ico') {
  const body = PATHS[name] || PATHS.carton;
  return `<svg class="${cls}" viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" focusable="false">${body}</svg>`;
}

/** The one icon that reads as a filled shape on purpose: a rating star that is on. */
export function starIcon(on, cls = 'ico') {
  return `<svg class="${cls}${on ? ' on' : ''}" viewBox="0 0 24 24" width="22" height="22" fill="${on ? 'currentColor' : 'none'}" stroke="currentColor" stroke-width="1.6" stroke-linejoin="round" aria-hidden="true" focusable="false">${PATHS.star}</svg>`;
}

/**
 * The three vehicle classes as inline SVG, drawn on the same 32 by 24 grid the
 * Flutter app uses: one cab, one ground line, and only the cargo box grows
 * between them. Inline so there is no extra request and the icon takes the
 * colour of whatever it sits in.
 */
const FLOOR = 18;
const CAB_TOP = 10.5;
const GAP = 1.5;
const WHEEL_Y = 19.6;
const WHEEL_R = 2.5;

const SPECS = {
  V0: { boxTop: 10, boxLeft: 2, boxRight: 15, cabRight: 25, wheels: [8, 26] },
  V4: { boxTop: 12, boxLeft: 1, boxRight: 16, cabRight: 31, wheels: [6, 25] },
  V1: { boxTop: 9, boxLeft: 5, boxRight: 15, cabRight: 26, wheels: [9, 21.5] },
  V2: { boxTop: 6, boxLeft: 2.5, boxRight: 17.5, cabRight: 29, wheels: [7, 24] },
  V3: { boxTop: 2.8, boxLeft: 0.6, boxRight: 20, cabRight: 31.4, wheels: [5, 19.5, 26.5] },
};

export function vehicleSvg(code, cls = 'veh-ico') {
  const s = SPECS[code] || SPECS.V1;
  const cabLeft = s.boxRight + GAP;
  const cab = `M${cabLeft} ${CAB_TOP}L${s.cabRight - 6.4} ${CAB_TOP}L${s.cabRight} ${CAB_TOP + 5.2}L${s.cabRight} ${FLOOR}L${cabLeft} ${FLOOR}Z`;
  const wheels = s.wheels
    .map((x) => `<circle cx="${x}" cy="${WHEEL_Y}" r="${WHEEL_R}" fill="none" stroke="currentColor" stroke-width="1.7"/>`)
    .join('');
  return `<svg class="${cls}" viewBox="0 0 32 24" width="32" height="24" aria-hidden="true" focusable="false">
      <rect x="${s.boxLeft}" y="15.8" width="${s.cabRight - s.boxLeft}" height="2.6" rx="0.9" fill="currentColor"/>
      <rect x="${s.boxLeft}" y="${s.boxTop}" width="${s.boxRight - s.boxLeft}" height="${FLOOR - s.boxTop}" rx="1.1" fill="currentColor"/>
      ${code === 'V0'
        ? '<path d="M18 7H21L26 19M16 13H20M18 13V17" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>'
        : '<path d="' + cab + '" fill="currentColor"/>'}
      ${wheels}
    </svg>`;
}
