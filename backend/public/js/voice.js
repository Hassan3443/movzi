import { t, lang } from './i18n.js';
import * as ui from './ui.js';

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
  واحد: 1, واحده: 1, اتنين: 2, اثنين: 2, تلات: 3, تلاته: 3, ثلاثه: 3,
  اربع: 4, اربعه: 4, خمس: 5, خمسه: 5, ست: 6, سته: 6, سبع: 7, عشر: 10,
  one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, ten: 10,
};

const FLOOR_WORDS = [
  ['دورين', 2], ['طابقين', 2], ['تلاته ادوار', 3], ['ثلاثه ادوار', 3], ['تلات ادوار', 3],
  ['دور واحد', 1], ['ارضى', 0], ['ارضي', 0], ['من غير سلم', 0], ['بدون سلم', 0],
  ['two flights', 2], ['three flights', 3], ['one flight', 1], ['ground floor', 0], ['no stairs', 0],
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
  return NUMBER_WORDS[lastWord] || 1;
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
    for (const word of words) {
      const needle = normalize(word);
      if (!needle) continue;
      let from = 0;
      for (;;) {
        const at = text.indexOf(needle, from);
        if (at < 0) break;
        const quantity = quantityBefore(text, at);
        items.set(category, (items.get(category) || 0) + quantity);
        from = at + needle.length;
      }
    }
  }

  const hits = zoneHits(text, zones);
  const stairsMatch = text.match(/(\d+)\s*(دور|ادوار|طابق|طوابق|flight|flights)/);
  let stairsFloors = stairsMatch ? Math.min(20, Number(stairsMatch[1])) : null;
  if (stairsFloors === null) {
    const found = FLOOR_WORDS.find(([word]) => text.includes(normalize(word)));
    if (found) stairsFloors = found[1];
  }

  return {
    items: Array.from(items, ([category, quantity]) => ({ category, quantity: Math.min(99, quantity) })),
    pickupZoneId: hits[0]?.id || null,
    dropoffZoneId: hits[1]?.id || null,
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
        ? `<button type="button" class="btn sm lime" data-action="voice">🎤 ${ui.esc(t('voiceTitle'))}</button>`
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
