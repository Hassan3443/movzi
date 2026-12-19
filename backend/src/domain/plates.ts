/**
 * Egyptian plates, as drivers write them. The letters can be Arabic or Latin and
 * the digits can be Arabic-Indic or Latin, so a plate is normalised to one shape
 * before it is stored or compared: Arabic-Indic digits become Latin, Latin
 * letters are upper-cased, and the parts are separated by a single space.
 */

const ARABIC_INDIC = '٠١٢٣٤٥٦٧٨٩';

/** Digits a driver may type, mapped to the Latin digit we store. */
export function normaliseDigits(input: string): string {
  return input.replace(/[٠-٩]/g, (d) => String(ARABIC_INDIC.indexOf(d))).replace(/[۰-۹]/g, (d) =>
    String('۰۱۲۳۴۵۶۷۸۹'.indexOf(d)),
  );
}

/** A plate in one shape: the letters, then the digits, separated by one space. */
export function normalisePlate(input: string): string {
  const cleaned = normaliseDigits(input)
    .replace(/[أإآ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .toUpperCase()
    .replace(/[^0-9A-Z\u0621-\u064A\s]+/g, ' ')
    .trim()
    .replace(/\s+/g, ' ');
  // The letters keep the spacing he wrote - «س ر ق» is how the plate reads -
  // and the digits follow after one space.
  const m = /^([\u0621-\u064AA-Z][\u0621-\u064AA-Z\s]*?)\s*([0-9]+)$/.exec(cleaned);
  if (m) return `${m[1].trim()} ${m[2]}`;
  return cleaned;
}

/**
 * Two letters and three digits at least, one group of letters and one of digits.
 * Deliberately loose on the letters - Egyptian plates use two to four - and firm
 * on the digits, because a plate with no numbers is a typo.
 */
export function isValidPlate(input: string): boolean {
  const plate = normalisePlate(input);
  // The letters part may itself contain spaces when he writes «س ر ق».
  return /^[\u0621-\u064AA-Z](?:\s?[\u0621-\u064AA-Z]){1,5}\s[0-9]{2,6}$/.test(plate);
}
