import { t, lang } from './i18n.js';
import * as ui from './ui.js';
import { icon } from './icons.js';

/**
 * Voice to quote: the shipper says the move in one sentence and the form fills
 * itself. The speech part is the Web Speech API where the browser has it; the
 * parser is plain text matching, so the same sentences work as tappable
 * examples everywhere else. Nothing here talks to the server.
 */
const AR_DIGITS = '٠١٢٣٤٥٦٧٨٩';

const CATEGORY_WORDS = {
  appliance: ['تلاجه', 'ثلاجه', 'غساله', 'بوتاجاز', 'تكييف', 'سخان', 'فريزر', 'ميكروويف', 'دفايه', 'fridge', 'washer', 'oven', 'ac unit'],
  furniture: ['كنبه', 'انتريه', 'سفره', 'سرير', 'دولاب', 'اوضه', 'عفش', 'طقم', 'كرسي', 'ترابيزه', 'مرايه', 'sofa', 'bed', 'wardrobe', 'table', 'chairs'],
  cartons: ['كرتونه', 'كراتين', 'كرتون', 'صناديق', 'صندوق', 'شنطه', 'carton', 'cartons', 'box', 'boxes'],
  stock: ['بضاعه', 'مخزون', 'ستوك', 'stock', 'inventory'],
  electronics: ['تليفزيون', 'تلفزيون', 'شاشه', 'كمبيوتر', 'لابتوب', 'tv', 'monitor', 'laptop'],
  mattress: ['مرتبه', 'مراتب', 'mattress'],
  building_materials: ['اسمنت', 'طوب', 'حديد', 'رمل', 'سيراميك', 'cement', 'bricks', 'tiles'],
  other: ['حاجه', 'حاجات', 'اشياء', 'stuff', 'things'],
};

const NUMBER_WORDS = {
  واحد: 1, واحده: 1, اتنين: 2, اثنين: 2, تلات: 3, تلاته: 3, ثلاثه: 3, ثلاث: 3,
  اربع: 4, اربعه: 4, خمس: 5, خمسه: 5, ست: 6, سته: 6, سبع: 7, سبعه: 7,
  تمانيه: 8, تسعه: 9, عشر: 10, عشره: 10,
  one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9, ten: 10,
};

const FLOOR_WORDS = [
  ['دورين', 2], ['طابقين', 2], ['تلاته ادوار', 3], ['ثلاثه ادوار', 3], ['تلات ادوار', 3],
  ['دور واحد', 1], ['ارضى', 0], ['ارضي', 0], ['من غير سلم', 0], ['بدون سلم', 0], ['مفيش سلم', 0],
  // Ordinals: "الدور التالت" is how people actually say a floor.
  ['الدور التالت', 3], ['الدور الثالث', 3], ['التالت', 3], ['الثالث', 3],
  ['الدور التاني', 2], ['الدور الثاني', 2], ['التاني', 2], ['الثاني', 2],
  ['الدور الرابع', 4], ['الرابع', 4], ['الدور الخامس', 5], ['الخامس', 5],
  ['two flights', 2], ['three flights', 3], ['four flights', 4], ['one flight', 1],
  ['ground floor', 0], ['no stairs', 0],
  ['third floor', 3], ['second floor', 2], ['first floor', 1], ['fourth floor', 4], ['fifth floor', 5],
];

export const EXAMPLES = {
  ar: [
    'عايز أنقل تلاجة و4 كراتين من مدينة نصر للمعادي ومعايا دورين سلم',
    'عندي كنبة وسرير من الزمالك للمهندسين، الدور التالت',
    'بضاعة محل من وسط البلد للإسكندرية من غير سلم',
  ],
  en: [
    'I need to move a fridge and 4 cartons from Nasr City to Maadi, two flights of stairs',
    'A sofa and a bed from Zamalek to Mohandessin, third floor',
    'Shop stock from Cairo Center to Alexandria, no stairs',
  ],
};

export function normalize(text) {
  return String(text || '')
    .replace(/[٠-٩]/g, (d) => String(AR_DIGITS.indexOf(d)))
    .replace(/[\u064B-\u0652\u0670\u0640]/g, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/[^\p{L}\p{N}\s]/gu, ' ')
    .replace(/\s+/g, ' ')
    .trim()
    .toLowerCase();
}

function quantityBefore(text, index) {
  const slice = text.slice(Math.max(0, index - 16), index);
  const digits = slice.match(/(\d+)\s*$/);
  if (digits) return Math.min(99, Math.max(1, Number(digits[1])));
  const lastWord = slice.trim().split(' ').pop();
  // Own-property only: "constructor" would otherwise come back from the prototype.
  const word = Object.hasOwn(NUMBER_WORDS, lastWord) ? NUMBER_WORDS[lastWord] : 1;
  return Number.isFinite(word) ? word : 1;
}

/** Which end of the move a place name sits at, read from the word just before it. */
function directionOf(text, hit) {
  const before = text.slice(Math.max(0, hit.at - 18), hit.at);
  if (/(^|\s)من\s*$/.test(before) || /(^|\s)from\s*$/.test(before)) return 'pickup';
  if (/(^|\s)(الي|الى|to)\s*$/.test(before) || /(^|\s)ل+\s*$/.test(before)) return 'dropoff';
  return '';
}

function zoneHits(text, zones) {
  const hits = [];
  for (const zone of zones) {
    for (const candidate of [zone.nameAr, zone.name]) {
      const name = normalize(candidate);
      if (!name) continue;
      const variants = name.startsWith('ال') ? [name, name.slice(2)] : [name];
      let found = false;
      for (const variant of variants) {
        if (variant.length < 4) continue;
        const at = text.indexOf(variant);
        if (at >= 0) {
          hits.push({ id: zone.id, at, length: variant.length });
          found = true;
          break;
        }
      }
      if (found) break;
    }
  }
  hits.sort((a, b) => a.at - b.at || b.length - a.length);
  return hits;
}

/**
 * Read one sentence into the fields the form already has. Anything the sentence
 * does not mention comes back null so the caller can leave that field alone.
 */
export function parseMoveText(raw, zones = []) {
  const text = normalize(raw);
  const items = new Map();

  for (const [category, words] of Object.entries(CATEGORY_WORDS)) {
    // One match per position: "cartons" also contains "carton", and "كرتونه"
    // contains "كرتون", so counting each word separately doubles the quantity.
    const counted = new Set();
    for (const word of words) {
      const needle = normalize(word);
      if (!needle) continue;
      let from = 0;
      for (;;) {
        const at = text.indexOf(needle, from);
        if (at < 0) break;
        if (!counted.has(at)) {
          counted.add(at);
          items.set(category, (items.get(category) || 0) + quantityBefore(text, at));
        }
        from = at + needle.length;
      }
    }
  }

  // A place is a pickup or a dropoff because of the word before it ("from X",
  // "to Y"), not because of the order it happens to be said in.
  const hits = zoneHits(text, zones);
  let pickupHit = null;
  let dropoffHit = null;
  for (const hit of hits) {
    const dir = directionOf(text, hit);
    if (dir === 'pickup' && !pickupHit) pickupHit = hit;
    else if (dir === 'dropoff' && !dropoffHit) dropoffHit = hit;
  }
  const used = new Set([pickupHit?.at, dropoffHit?.at].filter((at) => at !== undefined));
  const spare = hits.filter((h) => !used.has(h.at));
  if (!pickupHit) pickupHit = spare.shift() || null;
  if (!dropoffHit) dropoffHit = spare.shift() || null;

  const stairsMatch = text.match(/(\d+)\s*(دور|ادوار|طابق|طوابق|flight|flights)/);
  let stairsFloors = stairsMatch ? Math.min(20, Number(stairsMatch[1])) : null;
  if (stairsFloors === null) {
    const spoken = text.match(/([a-z\u0600-\u06FF]+)\s+(دور|ادوار|طابق|طوابق|flight|flights)/);
    if (spoken && Object.hasOwn(NUMBER_WORDS, spoken[1])) stairsFloors = NUMBER_WORDS[spoken[1]];
  }
  if (stairsFloors === null) {
    const found = FLOOR_WORDS.find(([word]) => text.includes(normalize(word)));
    if (found) stairsFloors = found[1];
  }

  return {
    items: Array.from(items, ([category, quantity]) => ({ category, quantity: Math.min(99, quantity) })),
    pickupZoneId: pickupHit?.id || null,
    dropoffZoneId: dropoffHit?.id || null,
    stairsFloors,
  };
}

function examplesHtml() {
  const list = EXAMPLES[lang()] || EXAMPLES.ar;
  return `<div class="voice-examples">
    <div class="tag">${ui.esc(t('voiceExamples'))}</div>
    <div class="voice-eg-list">
      ${list.map((s) => `<button type="button" class="voice-eg" data-voice-example="${ui.esc(s)}">${ui.esc(s)}</button>`).join('')}
    </div>
  </div>`;
}

export function voiceBar() {
  const supported = Boolean(window.SpeechRecognition || window.webkitSpeechRecognition);
  return `
    <div class="voice-bar">
      ${supported
        ? `<button type="button" class="btn sm lime" data-action="voice">${icon('mic', 'ico sm')} ${ui.esc(t('voiceTitle'))}</button>`
        : `<span class="badge amber">${ui.esc(t('voiceUnsupported'))}</span>`}
      <span class="tiny muted">${ui.esc(t('voiceHint'))}</span>
    </div>
    ${examplesHtml()}`;
}

export function mountVoice(host, { zones, onResult }) {
  const button = host.querySelector('[data-action="voice"]');
  const Recognition = window.SpeechRecognition || window.webkitSpeechRecognition;
  if (button && Recognition) {
    button.addEventListener('click', () => {
      const recognition = new Recognition();
      recognition.lang = lang() === 'ar' ? 'ar-EG' : 'en-US';
      recognition.interimResults = false;
      recognition.maxAlternatives = 1;
      const original = button.textContent;
      button.disabled = true;
      button.textContent = `● ${t('voiceListening')}`;
      recognition.onresult = (event) => {
        const said = event.results?.[0]?.[0]?.transcript || '';
        onResult(parseMoveText(said, zones), said);
      };
      recognition.onerror = () => ui.toast(t('voiceNoMatch'), 'err');
      recognition.onend = () => {
        button.disabled = false;
        button.textContent = original;
      };
      try {
        recognition.start();
      } catch {
        button.disabled = false;
        button.textContent = original;
        ui.toast(t('voiceNoMatch'), 'err');
      }
    });
  }

  host.querySelectorAll('[data-voice-example]').forEach((chip) =>
    chip.addEventListener('click', () => {
      const said = chip.dataset.voiceExample;
      onResult(parseMoveText(said, zones), said);
    }),
  );
}
