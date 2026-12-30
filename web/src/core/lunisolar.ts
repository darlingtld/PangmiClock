import { nextNewMoon, nextSunLongitude, sunLongitude } from "./ephemeris";

export interface LunarDate {
  /** Gregorian year in which this lunar year's 正月 begins. */
  year: number;
  /** Lunar month, 1...12. */
  month: number;
  /** Day of the lunar month, 1...30. */
  day: number;
  isLeapMonth: boolean;
}

export interface SolarTermState {
  /** 0 = 立春 Start of Spring (λ☉ 315°), increasing by 15° to 23 = 大寒 Major Cold. */
  index: number;
  /** Exact instant the Sun reached this term's longitude. */
  instant: Date;
  /** True when instant falls inside the civil day [dayStart, dayEnd). */
  isEntryDay: boolean;
}

export interface Sexagenary {
  stem: number;
  branch: number;
}

export interface FourPillars {
  year: Sexagenary;
  month: Sexagenary;
  day: Sexagenary;
  hour: Sexagenary;
}

export type ZodiacYearBoundary = "lunarNewYear" | "lichun";

export const BEIJING_TIMEZONE = "Asia/Shanghai";
const BEIJING_OFFSET_SEC = 8 * 3600;

interface MonthLabel {
  year: number;
  month: number;
  leap: boolean;
}

interface Cycle {
  starts: number[];
  labels: MonthLabel[];
}

const cycleCache = new Map<number, Cycle>();

function modInt(a: number, n: number): number {
  return ((a % n) + n) % n;
}

function modFloat(a: number, n: number): number {
  const r = a % n;
  return r < 0 ? r + n : r;
}

/** Days since 1970-01-01 for a proleptic Gregorian civil date (Hinnant's days_from_civil). */
export function dayNumber(year: number, month: number, day: number): number {
  const y = month <= 2 ? year - 1 : year;
  const era = Math.trunc((y >= 0 ? y : y - 399) / 400);
  const yoe = y - era * 400;
  const mp = (month + 9) % 12;
  const doy = Math.trunc((153 * mp + 2) / 5) + day - 1;
  const doe = yoe * 365 + Math.trunc(yoe / 4) - Math.trunc(yoe / 100) + doy;
  return era * 146_097 + doe - 719_468;
}

function beijingDay(date: Date): number {
  return Math.floor((date.getTime() / 1000 + BEIJING_OFFSET_SEC) / 86_400);
}

function beijingMidnight(day: number): Date {
  return new Date((day * 86_400 - BEIJING_OFFSET_SEC) * 1000);
}

function decemberSolstice(year: number): Date | null {
  const start = beijingMidnight(dayNumber(year, 12, 1));
  return nextSunLongitude(270, start, 40);
}

function containsPrincipalTerm(startDay: number, endDay: number): boolean {
  const a = sunLongitude(beijingMidnight(startDay));
  let b = sunLongitude(beijingMidnight(endDay));
  if (b < a) b += 360;
  return Math.floor(b / 30) > Math.floor(a / 30);
}

function computeCycle(y: number): Cycle | null {
  const ws1 = decemberSolstice(y);
  const ws2 = decemberSolstice(y + 1);
  if (!ws1 || !ws2) return null;
  const d1 = beijingDay(ws1);
  const d2 = beijingDay(ws2);

  const moons: number[] = [];
  let cursor = new Date(ws1.getTime() - 35 * 86_400_000);
  while (true) {
    const newMoon = nextNewMoon(cursor);
    if (!newMoon) break;
    const day = beijingDay(newMoon);
    if (day > d2) break;
    moons.push(day);
    cursor = new Date(newMoon.getTime() + 86_400_000);
  }

  let first = -1;
  let last = -1;
  for (let i = moons.length - 1; i >= 0; i--) {
    const m = moons[i]!;
    if (last === -1 && m <= d2) last = i;
    if (first === -1 && m <= d1) first = i;
  }
  if (first === -1 || last === -1 || last <= first) return null;

  const starts = moons.slice(first, last + 1);
  const monthCount = starts.length - 1;
  let leapIndex: number | null = null;
  if (monthCount === 13) {
    for (let i = 1; i < monthCount; i++) {
      if (!containsPrincipalTerm(starts[i]!, starts[i + 1]!)) {
        leapIndex = i;
        break;
      }
    }
  }

  const labels: MonthLabel[] = [];
  let month = 11;
  let year = y;
  for (let i = 0; i < monthCount; i++) {
    if (i > 0 && i !== leapIndex) {
      month = (month % 12) + 1;
      if (month === 1) year = y + 1;
    }
    labels.push({ year, month, leap: i === leapIndex });
  }
  return { starts, labels };
}

function getCycle(solsticeYear: number): Cycle | null {
  const cached = cycleCache.get(solsticeYear);
  if (cached) return cached;
  const computed = computeCycle(solsticeYear);
  if (computed) cycleCache.set(solsticeYear, computed);
  return computed;
}

/** GB/T 33661-2017 lunar date for a civil Gregorian date. */
export function lunarDate(year: number, month: number, day: number): LunarDate | null {
  const target = dayNumber(year, month, day);
  for (const solsticeYear of [year - 1, year]) {
    const c = getCycle(solsticeYear);
    if (!c) continue;
    for (let i = 0; i < c.labels.length; i++) {
      const start = c.starts[i]!;
      const end = c.starts[i + 1]!;
      if (start <= target && target < end) {
        const label = c.labels[i]!;
        return {
          year: label.year,
          month: label.month,
          day: target - start + 1,
          isLeapMonth: label.leap,
        };
      }
    }
  }
  return null;
}

/** The Solar Term in force at the end of the civil day [dayStart, dayEnd). */
export function solarTerm(dayStart: Date, dayEnd: Date): SolarTermState | null {
  const longitude = sunLongitude(dayEnd);
  const sinceLichun = modFloat(longitude - 315, 360);
  const index = Math.floor(sinceLichun / 15) % 24;
  const target = modFloat(315 + 15 * index, 360);
  const instant = nextSunLongitude(target, new Date(dayEnd.getTime() - 20 * 86_400_000), 25);
  if (!instant) return null;
  return {
    index,
    instant,
    isEntryDay: instant.getTime() >= dayStart.getTime() && instant.getTime() < dayEnd.getTime(),
  };
}

export interface CivilParts {
  year: number;
  month: number;
  day: number;
  hour: number;
  minute: number;
  second: number;
  /** 1 = Sunday ... 7 = Saturday (matching Foundation Calendar.weekday). */
  weekday: number;
}

const WEEKDAY_MAP: Record<string, number> = {
  Sun: 1,
  Mon: 2,
  Tue: 3,
  Wed: 4,
  Thu: 5,
  Fri: 6,
  Sat: 7,
};

const partsFormatterCache = new Map<string, Intl.DateTimeFormat>();

function getPartsFormatter(timeZone: string): Intl.DateTimeFormat {
  let fmt = partsFormatterCache.get(timeZone);
  if (!fmt) {
    fmt = new Intl.DateTimeFormat("en-US", {
      timeZone,
      year: "numeric",
      month: "numeric",
      day: "numeric",
      hour: "numeric",
      minute: "numeric",
      second: "numeric",
      weekday: "short",
      hourCycle: "h23",
    });
    partsFormatterCache.set(timeZone, fmt);
  }
  return fmt;
}

export function civilParts(date: Date, timeZone: string): CivilParts {
  const parts = getPartsFormatter(timeZone).formatToParts(date);
  let year = 1970, month = 1, day = 1, hour = 0, minute = 0, second = 0, weekday = 1;
  for (const p of parts) {
    if (p.type === "year") year = parseInt(p.value, 10);
    else if (p.type === "month") month = parseInt(p.value, 10);
    else if (p.type === "day") day = parseInt(p.value, 10);
    else if (p.type === "hour") hour = parseInt(p.value, 10) % 24;
    else if (p.type === "minute") minute = parseInt(p.value, 10);
    else if (p.type === "second") second = parseInt(p.value, 10);
    else if (p.type === "weekday") weekday = WEEKDAY_MAP[p.value] ?? 1;
  }
  return { year, month, day, hour, minute, second, weekday };
}

/** Exact timezone offset in seconds (local - UTC) at `date`. */
export function timeZoneOffsetSeconds(date: Date, timeZone: string): number {
  const p = civilParts(date, timeZone);
  const asUtcMs = Date.UTC(p.year, p.month - 1, p.day, p.hour, p.minute, p.second);
  return Math.round((asUtcMs - Math.floor(date.getTime() / 1000) * 1000) / 1000);
}

/** Exact UTC instant of civil midnight `00:00:00` for `(year, month, day)` in `timeZone`. */
export function zonedMidnight(year: number, month: number, day: number, timeZone: string): Date {
  const guessMs = Date.UTC(year, month - 1, day, 0, 0, 0);
  const off1 = timeZoneOffsetSeconds(new Date(guessMs), timeZone);
  const candidate1 = new Date(guessMs - off1 * 1000);
  const off2 = timeZoneOffsetSeconds(candidate1, timeZone);
  return new Date(guessMs - off2 * 1000);
}

/** Civil day bounds [dayStart, dayEnd) in `timeZone` (or UTC+8 when strictBeijingTime). */
export function civilDayBounds(date: Date, timeZone: string, strictBeijingTime = false): {
  parts: CivilParts;
  dayStart: Date;
  dayEnd: Date;
} {
  if (strictBeijingTime) {
    const p = civilParts(date, BEIJING_TIMEZONE);
    const dn = dayNumber(p.year, p.month, p.day);
    return {
      parts: p,
      dayStart: beijingMidnight(dn),
      dayEnd: beijingMidnight(dn + 1),
    };
  }
  const p = civilParts(date, timeZone);
  const dayStart = zonedMidnight(p.year, p.month, p.day, timeZone);
  const nextCivil = new Date(Date.UTC(p.year, p.month - 1, p.day + 1));
  const dayEnd = zonedMidnight(
    nextCivil.getUTCFullYear(),
    nextCivil.getUTCMonth() + 1,
    nextCivil.getUTCDate(),
    timeZone,
  );
  return { parts: p, dayStart, dayEnd };
}

/** Year, month (Jieqi-bounded, Five Tigers), day, and hour pillars. */
export function fourPillars(
  date: Date,
  timeZone: string,
  lunarYear: number,
  boundary: ZodiacYearBoundary,
  strictBeijingTime = false,
): FourPillars {
  const tz = strictBeijingTime ? BEIJING_TIMEZONE : timeZone;
  const c = civilParts(date, tz);
  const civilYear = c.year;

  const lichun = nextSunLongitude(315, beijingMidnight(dayNumber(civilYear, 1, 1)), 60);
  const lichunYear = lichun ? (date.getTime() >= lichun.getTime() ? civilYear : civilYear - 1) : civilYear;
  const yearNumber = boundary === "lichun" ? lichunYear : lunarYear;
  const year: Sexagenary = { stem: modInt(yearNumber - 4, 10), branch: modInt(yearNumber - 4, 12) };

  const monthIndex = Math.floor(modFloat(sunLongitude(date) - 315, 360) / 30);
  const tigerStem = modInt(lichunYear - 4, 10) * 2 + 2;
  const month: Sexagenary = { stem: modInt(tigerStem + monthIndex, 10), branch: modInt(2 + monthIndex, 12) };

  const dayIndex = modInt(dayNumber(civilYear, c.month, c.day) + 2_440_577, 60);
  const day: Sexagenary = { stem: dayIndex % 10, branch: dayIndex % 12 };

  const hourBranch = Math.trunc((c.hour + 1) / 2) % 12;
  const hour: Sexagenary = { stem: modInt(day.stem * 2 + hourBranch, 10), branch: hourBranch };

  return { year, month, day, hour };
}
