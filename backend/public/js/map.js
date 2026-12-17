/**
 * Real maps, one place.
 *
 * OpenStreetMap raster tiles through Leaflet, both vendored into the repo under
 * /vendor/leaflet: no CDN, no API key, no account. OSM's tile usage policy requires the
 * attribution to stay visible, so the tile layer always carries it and the pages never
 * hide the attribution control.
 */
const TILE_URL = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const ATTRIBUTION =
  '&copy; <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noopener">OpenStreetMap</a>';

let live = null;

export const mapReady = () => Boolean(window.L);

/**
 * Move the live map into a fresh slot instead of rebuilding it. A pane that re-renders
 * (the wizard repaints on every estimate) would otherwise hand Leaflet a new element and
 * leave the markers laid out for the old one.
 */
export function adoptMap(slotEl) {
  if (!live || !slotEl) return false;
  const container = live.getContainer();
  if (container.parentElement !== slotEl) slotEl.appendChild(container);
  setTimeout(() => { try { live.invalidateSize(); } catch { /* gone */ } }, 60);
  return true;
}

/** Tear the previous map down: every surface here repaints its whole pane. */
export function destroyMap() {
  if (live) {
    try { live.remove(); } catch { /* the node is already gone */ }
    live = null;
  }
}

/**
 * Draw a map into `el`. `points` are the things to pin, `line` is the route between them.
 * Returns the Leaflet map, or null when Leaflet did not load (a blocked script should not
 * take the page down with it).
 */
export function drawMap(el, { points = [], line = null, zoom = 12, center = null, interactive = true } = {}) {
  if (!el || !mapReady()) return null;
  destroyMap();
  const L = window.L;
  const map = L.map(el, {
    zoomControl: interactive,
    scrollWheelZoom: interactive,
    dragging: interactive,
    doubleClickZoom: interactive,
    attributionControl: true,
  });
  L.tileLayer(TILE_URL, { maxZoom: 19, attribution: ATTRIBUTION }).addTo(map);
  map.attributionControl.setPrefix(false);

  const latlngs = [];
  for (const p of points) {
    if (!p || typeof p.lat !== 'number' || typeof p.lng !== 'number') continue;
    latlngs.push([p.lat, p.lng]);
    if (p.pin) {
      // An HTML pin instead of an SVG circle: it does not depend on the overlay renderer,
      // which is what a pane that re-renders under the map keeps getting wrong.
      L.marker([p.lat, p.lng], {
        icon: L.divIcon({ className: '', html: `<span class="map-pin ${p.pin}"></span>`, iconSize: [18, 18], iconAnchor: [9, 9] }),
      }).addTo(map).bindTooltip(p.label || '', { direction: 'top', offset: [0, -10] });
      continue;
    }
    const marker = L.circleMarker([p.lat, p.lng], {
      radius: p.driver ? 9 : 7,
      color: p.color || '#0B3D2E',
      weight: 3,
      fillColor: p.fill || '#A1FC32',
      fillOpacity: 1,
    }).addTo(map);
    if (p.label) marker.bindTooltip(p.label, { direction: 'top', offset: [0, -8] });
  }
  if (line && line.length > 1) {
    L.polyline(line.map((p) => [p.lat, p.lng]), {
      color: '#0B3D2E',
      weight: 3,
      dashArray: '7 6',
      opacity: 0.85,
    }).addTo(map);
  }

  const fit = () => {
    if (latlngs.length > 1) {
      map.fitBounds(latlngs, { padding: [26, 26] });
    } else if (latlngs.length === 1) {
      map.setView(latlngs[0], zoom);
    } else if (center) {
      map.setView([center.lat, center.lng], zoom);
    } else {
      // Greater Cairo, the only place the product operates today.
      map.setView([30.0444, 31.2357], 11);
    }
  };
  fit();
  live = map;
  // The container can change size after the map is built: the wizard's card grows and
  // shrinks as the estimate line comes and goes, and a phone rotates. Leaflet caches the
  // size it measured, so without this the markers are drawn for a box that no longer
  // exists and end up outside the visible area.
  if (typeof ResizeObserver === 'function') {
    let queued = null;
    const observer = new ResizeObserver(() => {
      // Re-fit as well as re-measure: a fit computed against the wrong box keeps the wrong
      // zoom even after the box is right.
      if (queued) clearTimeout(queued);
      queued = setTimeout(() => {
        try {
          map.invalidateSize();
          fit();
        } catch { /* the pane was replaced */ }
      }, 80);
    });
    observer.observe(el);
    map.on('unload', () => observer.disconnect());
  }
  // These panes are painted into a container that has not been measured yet, and a map
  // created at zero size lays its markers out at zero size too. Measure, then fit again.
  setTimeout(() => {
    try {
      map.invalidateSize();
      fit();
    } catch { /* the pane was replaced before this ran */ }
  }, 120);
  return map;
}
