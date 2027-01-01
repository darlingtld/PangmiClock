import type { DialLanguage } from "./calendarNames";
import { timeZoneOffsetSeconds } from "./lunisolar";
import {
  NEUTRAL_ATMOSPHERE,
  isClearSkyVisibility,
  isSevereDust,
  isSevereHazard,
  isWindyOrStronger,
  type AtmosphericProfile,
} from "./atmospheric";
import type { WeatherCategory } from "./weather";

export type HandStyle = "observatory" | "inkBrush" | "oilPainting" | "artDeco" | "bauhaus";
export const ALL_HAND_STYLES: readonly HandStyle[] = [
  "observatory",
  "inkBrush",
  "oilPainting",
  "artDeco",
  "bauhaus",
];

export type HandStyleMode = "auto" | HandStyle;

/** Curated v1 Web Dial Living Hands (spec §8b.1); Phase 2 extends via registry. */
export type LivingHand = "starStream" | "livingBranch" | "koiStream" | "brassExpress";
export const V1_LIVING_HANDS: readonly LivingHand[] = [
  "starStream",
  "livingBranch",
  "koiStream",
  "brassExpress",
];

export type HandForm = "classic" | "ambient" | LivingHand;

/** Curated v1 Web Dial Second-Hand Actors (spec §8b.1). */
export type SecondHandActor = "mouse" | "wind" | "firefly" | "paperBoat";
export const V1_SECOND_ACTORS: readonly SecondHandActor[] = ["mouse", "wind", "firefly", "paperBoat"];

/** Curated v1 Web Dial Minute-Hand Movers (spec §8b.1). */
export type MinuteHandMover = "sparrow" | "raindropPlop" | "watchmakerMallet";
export const V1_MINUTE_MOVERS: readonly MinuteHandMover[] = ["sparrow", "raindropPlop", "watchmakerMallet"];

export type HandRotationCadence = "quarterHour" | "hourly" | "daily";

export function rotationSlot(date: Date, timeZone: string, cadence: HandRotationCadence): number {
  const localSec = date.getTime() / 1000 + timeZoneOffsetSeconds(date, timeZone);
  if (cadence === "quarterHour") return Math.floor(localSec / 900);
  if (cadence === "hourly") return Math.floor(localSec / 3600);
  return Math.floor(localSec / 86_400);
}

export function resolveHandStyle(
  mode: HandStyleMode,
  date: Date,
  timeZone: string,
  cadence: HandRotationCadence,
): HandStyle {
  if (mode !== "auto") return mode;
  const slot = rotationSlot(date, timeZone, cadence);
  const idx = ((slot % ALL_HAND_STYLES.length) + ALL_HAND_STYLES.length) % ALL_HAND_STYLES.length;
  return ALL_HAND_STYLES[idx] ?? "observatory";
}

export function resolveLivingHand(
  form: HandForm,
  date: Date,
  timeZone: string,
  cadence: HandRotationCadence,
  sunAltitude: number,
  category: WeatherCategory | null,
  windSpeed: number | null = null,
  atmosphere: AtmosphericProfile = NEUTRAL_ATMOSPHERE,
): LivingHand | null {
  if (form === "classic") return null;
  if (form !== "ambient") return form;
  // Aligned Ambient priority (spec §2.1a, §8b.4): severe/snow/rain/dry-wind precede clear-night starStream.
  if (category === "storm" || atmosphere.precipitation.phase === "hail" || isSevereDust(atmosphere.airQuality)) {
    return "brassExpress";
  }
  if (category === "snow" || atmosphere.fogKind === "rimeFog") return "livingBranch";
  if (category === "rain" || category === "mist") return "koiStream";
  if ((isWindyOrStronger(atmosphere) || (windSpeed ?? 0) >= 29) && atmosphere.airQuality.kind !== "dust") {
    return "livingBranch";
  }
  if (sunAltitude < -3) {
    if (category === null || isClearSkyVisibility(atmosphere, category)) return "starStream";
    return "brassExpress";
  }
  const slot = rotationSlot(date, timeZone, cadence);
  const pool: readonly (LivingHand | null)[] = [null, "livingBranch", "brassExpress", "koiStream", "starStream"];
  const idx = ((slot % pool.length) + pool.length) % pool.length;
  return pool[idx] ?? null;
}

export function resolveSecondActor(
  sunAltitude: number,
  category: WeatherCategory | null,
  windSpeed: number | null,
  manualIndex: number | null,
  atmosphere: AtmosphericProfile = NEUTRAL_ATMOSPHERE,
): SecondHandActor {
  if (manualIndex !== null) {
    const idx = ((manualIndex % V1_SECOND_ACTORS.length) + V1_SECOND_ACTORS.length) % V1_SECOND_ACTORS.length;
    return V1_SECOND_ACTORS[idx] ?? "mouse";
  }
  const severe = category !== null && isSevereHazard(atmosphere, category);
  const precip =
    category === "rain" || category === "snow" || category === "storm" || atmosphere.precipitation.phase !== "none";
  if ((windSpeed ?? 0) >= 20 || category === "storm" || severe) return "wind";
  if (category === "rain") return "paperBoat";
  if (sunAltitude < -6 && !precip && !severe && (category === null || isClearSkyVisibility(atmosphere, category))) {
    return "firefly";
  }
  return "mouse";
}

export function handStyleName(style: HandStyleMode, lang: DialLanguage): string {
  switch (style) {
    case "auto": return lang === "en" ? "Auto Rotate" : lang === "zh-Hant" ? "自動輪換" : "自动轮换";
    case "observatory": return lang === "en" ? "Observatory" : "天文台";
    case "oilPainting": return lang === "en" ? "Oil Painting" : lang === "zh-Hant" ? "油畫" : "油画";
    case "bauhaus": return lang === "en" ? "Bauhaus" : "包豪斯";
    case "inkBrush": return lang === "en" ? "Ink Brush" : "水墨";
    case "artDeco": return lang === "en" ? "Art Deco" : lang === "zh-Hant" ? "裝飾藝術" : "装饰艺术";
  }
}

export function handFormName(form: HandForm, lang: DialLanguage): string {
  switch (form) {
    case "classic": return lang === "en" ? "Classic" : lang === "zh-Hant" ? "經典" : "经典";
    case "ambient": return lang === "en" ? "Ambient" : lang === "zh-Hant" ? "隨境幻化" : "随境幻化";
    case "starStream": return lang === "en" ? "Star Stream" : lang === "zh-Hant" ? "星河連珠" : "星河连珠";
    case "livingBranch": return lang === "en" ? "Living Branch" : lang === "zh-Hant" ? "四時枝椏" : "四时枝桠";
    case "koiStream": return lang === "en" ? "Koi & Swallows" : lang === "zh-Hant" ? "魚群飛鳥" : "鱼群飞鸟";
    case "brassExpress": return lang === "en" ? "Brass Express" : lang === "zh-Hant" ? "銅軌列車" : "铜轨列车";
  }
}
