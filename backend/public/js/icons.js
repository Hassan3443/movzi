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
      <path d="${cab}" fill="currentColor"/>
      ${wheels}
    </svg>`;
}
