export const nowIso = (): string => new Date().toISOString();

export const isoFromNow = (ms: number): string => new Date(Date.now() + ms).toISOString();

export const minutes = (n: number) => n * 60_000;
export const hours = (n: number) => n * 60 * 60_000;
export const days = (n: number) => n * 24 * 60 * 60_000;

export function isPast(iso: string): boolean {
  return Date.parse(iso) <= Date.now();
}

/** Start of the local (Africa/Cairo) day containing `at`, as a UTC instant. */
export function startOfCairoDay(at: Date = new Date()): Date {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Africa/Cairo',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(at);
  // Cairo is UTC+2 (UTC+3 during DST). Build the instant from the offset in force.
  const offsetMinutes = cairoOffsetMinutes(at);
  const utcMidnight = Date.parse(`${parts}T00:00:00Z`);
  return new Date(utcMidnight - offsetMinutes * 60_000);
}

export function cairoOffsetMinutes(at: Date = new Date()): number {
  const dtf = new Intl.DateTimeFormat('en-US', {
    timeZone: 'Africa/Cairo',
    hour12: false,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
  });
  const map: Record<string, string> = {};
  for (const p of dtf.formatToParts(at)) map[p.type] = p.value;
  const asUtc = Date.UTC(
    Number(map.year),
    Number(map.month) - 1,
    Number(map.day),
    Number(map.hour === '24' ? '00' : map.hour),
    Number(map.minute),
    Number(map.second),
  );
  return Math.round((asUtc - at.getTime()) / 60_000);
}

export function formatCairo(iso: string): string {
  return new Intl.DateTimeFormat('en-GB', {
    timeZone: 'Africa/Cairo',
    dateStyle: 'medium',
    timeStyle: 'short',
  }).format(new Date(iso));
}
