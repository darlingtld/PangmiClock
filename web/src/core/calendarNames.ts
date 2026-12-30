import {
  civilDayBounds,
  lunarDate,
  solarTerm,
  type LunarDate,
  type Sexagenary,
} from "./lunisolar";

export type DialLanguage = "en" | "zh-Hans" | "zh-Hant";

export interface DialPrinting {
  gregorian: string;
  /** "", "闰", "閏", or "Leap ". */
  leapPrefix: string;
  /** "冬月十八" or "11th Mo · 18". */
  lunar: string;
  /** Solar Term beginning today, or null. */
  solarTerm: string | null;
  language: DialLanguage;
}

const WEEKDAYS_EN = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"] as const;
const MONTHS_EN = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"] as const;
const WEEKDAY_HANZI = ["日", "一", "二", "三", "四", "五", "六"] as const;

const LUNAR_MONTHS_HANS = ["正月", "二月", "三月", "四月", "五月", "六月", "七月", "八月", "九月", "十月", "冬月", "腊月"] as const;
const LUNAR_MONTHS_HANT = ["正月", "二月", "三月", "四月", "五月", "六月", "七月", "八月", "九月", "十月", "冬月", "臘月"] as const;
const LUNAR_DAYS = [
  "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
  "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
  "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十",
] as const;

const TERMS_HANS = [
  "立春", "雨水", "惊蛰", "春分", "清明", "谷雨", "立夏", "小满", "芒种", "夏至", "小暑", "大暑",
  "立秋", "处暑", "白露", "秋分", "寒露", "霜降", "立冬", "小雪", "大雪", "冬至", "小寒", "大寒",
] as const;

const TERMS_HANT = [
  "立春", "雨水", "驚蟄", "春分", "清明", "穀雨", "立夏", "小滿", "芒種", "夏至", "小暑", "大暑",
  "立秋", "處暑", "白露", "秋分", "寒露", "霜降", "立冬", "小雪", "大雪", "冬至", "小寒", "大寒",
] as const;

const TERMS_EN = [
  "Start of Spring", "Rain Water", "Awakening of Insects", "Spring Equinox", "Pure Brightness",
  "Grain Rain", "Start of Summer", "Grain Buds", "Grain in Ear", "Summer Solstice", "Minor Heat",
  "Major Heat", "Start of Autumn", "End of Heat", "White Dew", "Autumn Equinox", "Cold Dew",
  "Frost's Descent", "Start of Winter", "Minor Snow", "Major Snow", "Winter Solstice",
  "Minor Cold", "Major Cold",
] as const;

export const STEMS = ["甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸"] as const;
export const BRANCHES = ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"] as const;
const ZODIAC_HANS = ["鼠", "牛", "虎", "兔", "龙", "蛇", "马", "羊", "猴", "鸡", "狗", "猪"] as const;
const ZODIAC_HANT = ["鼠", "牛", "虎", "兔", "龍", "蛇", "馬", "羊", "猴", "雞", "狗", "豬"] as const;
const ZODIAC_EN = ["Rat", "Ox", "Tiger", "Rabbit", "Dragon", "Snake", "Horse", "Goat", "Monkey", "Rooster", "Dog", "Pig"] as const;

export function preferredLanguage(languages: readonly string[]): DialLanguage {
  const first = languages[0];
  if (!first || !first.toLowerCase().startsWith("zh")) return "en";
  const low = first.toLowerCase();
  if (low.includes("hant") || low.includes("-tw") || low.includes("-hk") || low.includes("-mo")) {
    return "zh-Hant";
  }
  return "zh-Hans";
}

function ordinal(n: number): string {
  const mod100 = n % 100;
  if (mod100 === 11 || mod100 === 12 || mod100 === 13) return `${n}th`;
  switch (n % 10) {
    case 1: return `${n}st`;
    case 2: return `${n}nd`;
    case 3: return `${n}rd`;
    default: return `${n}th`;
  }
}

export function gregorianLine(weekday: number, month: number, day: number, language: DialLanguage): string {
  if (language === "en") return `${WEEKDAYS_EN[weekday - 1]} · ${MONTHS_EN[month - 1]} ${day}`;
  if (language === "zh-Hans") return `周${WEEKDAY_HANZI[weekday - 1]} · ${month}月${day}日`;
  return `週${WEEKDAY_HANZI[weekday - 1]} · ${month}月${day}日`;
}

export function leapPrefix(language: DialLanguage): string {
  if (language === "en") return "Leap ";
  return language === "zh-Hans" ? "闰" : "閏";
}

export function lunarLine(date: LunarDate, language: DialLanguage): string {
  if (language === "en") return `${ordinal(date.month)} Mo · ${date.day}`;
  const months = language === "zh-Hans" ? LUNAR_MONTHS_HANS : LUNAR_MONTHS_HANT;
  return `${months[date.month - 1]}${LUNAR_DAYS[date.day - 1]}`;
}

export function solarTermName(index: number, language: DialLanguage): string {
  if (language === "en") return TERMS_EN[index] ?? "";
  return (language === "zh-Hans" ? TERMS_HANS[index] : TERMS_HANT[index]) ?? "";
}

export function zodiacName(branch: number, language: DialLanguage): string {
  if (language === "en") return ZODIAC_EN[branch] ?? "";
  return (language === "zh-Hans" ? ZODIAC_HANS[branch] : ZODIAC_HANT[branch]) ?? "";
}

export function ganZhi(s: Sexagenary): string {
  return `${STEMS[s.stem]}${BRANCHES[s.branch]}`;
}

const printingCache = new Map<string, DialPrinting>();

export function makeDialPrinting(
  date: Date,
  timeZone: string,
  language: DialLanguage,
  strictBeijingTime = false,
): DialPrinting | null {
  const { parts, dayStart, dayEnd } = civilDayBounds(date, timeZone, strictBeijingTime);
  const key = `${parts.year}-${parts.month}-${parts.day}|${strictBeijingTime ? "BJ" : timeZone}|${language}`;
  const cached = printingCache.get(key);
  if (cached) return cached;

  const lunar = lunarDate(parts.year, parts.month, parts.day);
  const term = solarTerm(dayStart, dayEnd);
  if (!lunar || !term) return null;

  const result: DialPrinting = {
    gregorian: gregorianLine(parts.weekday, parts.month, parts.day, language),
    leapPrefix: lunar.isLeapMonth ? leapPrefix(language) : "",
    lunar: lunarLine(lunar, language),
    solarTerm: term.isEntryDay ? solarTermName(term.index, language) : null,
    language,
  };
  if (printingCache.size > 64) printingCache.clear();
  printingCache.set(key, result);
  return result;
}
