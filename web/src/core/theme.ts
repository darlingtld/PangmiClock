import { NEUTRAL_ATMOSPHERE, isBlizzard, isHeavyAir, type AtmosphericProfile } from "./atmospheric";
import type { WeatherFace } from "./keeper";
import type { ThermalBand, WeatherCategory } from "./weather";

export interface RGB {
  r: number;
  g: number;
  b: number;
}

export interface DialTheme {
  plateTop: RGB;
  plateBottom: RGB;
  plateTopHex: string;
  plateBottomHex: string;
  ink: string;
  inkMuted: string;
  rehautOuter: string;
  rehautInner: string;
  handEdgeA: string;
  handEdgeB: string;
  shadow: string;
  /** 0 = day plate, 1 = night plate. */
  darkness: number;
  /** BGW9 lume strength, 0...1. */
  lume: number;
  isDark: boolean;
}

export const GOLD = "#c4a15a";
export const VERMILION = "#c84b31";
export const COBALT = "#4a8fe7";
export const FROST = "#cfe6ff";
export const LUME = "#d5f3ff";

export function smoothstep(e0: number, e1: number, x: number): number {
  const t = Math.min(1, Math.max(0, (x - e0) / (e1 - e0)));
  return t * t * (3 - 2 * t);
}

function fromHex(hex: number): RGB {
  return {
    r: ((hex >> 16) & 0xff) / 255,
    g: ((hex >> 8) & 0xff) / 255,
    b: (hex & 0xff) / 255,
  };
}

function mix(a: RGB, b: RGB, k: number): RGB {
  return {
    r: a.r + (b.r - a.r) * k,
    g: a.g + (b.g - a.g) * k,
    b: a.b + (b.b - a.b) * k,
  };
}

export function rgbToHex(c: RGB): string {
  const h = (v: number) => Math.round(Math.min(1, Math.max(0, v)) * 255).toString(16).padStart(2, "0");
  return `#${h(c.r)}${h(c.g)}${h(c.b)}`;
}

export function coolingForCategory(
  category: WeatherCategory | null,
  atmosphere: AtmosphericProfile = NEUTRAL_ATMOSPHERE,
): number {
  switch (category) {
    case "storm": return 0.30;
    case "overcast":
    case "rain":
    case "mist": return 0.18;
    case "snow": return isBlizzard(atmosphere, "snow") ? 0.26 : 0.16;
    default: return 0;
  }
}

export function celestialAlphaFor(weather: WeatherFace): number {
  if (weather.freshness === "unavailable" || weather.category === null) return 0.95;
  const cat = weather.category;
  const atm = weather.atmosphere;
  const fade = 1 - weather.desaturation;
  let target = 0.95;
  if (
    cat === "storm" ||
    atm.precipitation.intensity === "heavy" ||
    atm.fogKind === "rimeFog" ||
    isHeavyAir(atm.airQuality) ||
    isBlizzard(atm, cat)
  ) {
    target = 0.25;
  } else if (
    cat === "overcast" ||
    cat === "mist" ||
    cat === "rain" ||
    cat === "snow" ||
    (atm.airQuality.kind === "haze" && atm.airQuality.tier === "moderate") ||
    (atm.airQuality.kind === "dust" && atm.airQuality.tier === "moderate")
  ) {
    target = 0.48;
  }
  return 0.95 + (target - 0.95) * fade;
}

export function atmosphericTransmittanceFor(weather: WeatherFace): number {
  if (weather.freshness === "unavailable") return 1;
  const aq = weather.atmosphere.airQuality;
  let raw = 1;
  if (isHeavyAir(aq)) raw = 0.1;
  else if ((aq.kind === "haze" || aq.kind === "dust") && aq.tier === "moderate") raw = 0.5;
  else if ((aq.kind === "haze" || aq.kind === "dust") && aq.tier === "light") raw = 0.8;
  const fade = 1 - weather.desaturation;
  return fade >= 0.999 ? raw : 1 + (raw - 1) * fade;
}

export function atmosphericPlateTintFor(weather: WeatherFace): { kind: "haze" | "dust"; mix: number } | null {
  if (weather.freshness === "unavailable") return null;
  const fade = 1 - weather.desaturation;
  if (fade <= 0.01) return null;
  const aq = weather.atmosphere.airQuality;
  if (aq.kind === "dust") {
    const base = aq.tier === "heavy" ? 0.34 : aq.tier === "moderate" ? 0.24 : 0.12;
    return { kind: "dust", mix: base * aq.visualAttenuation * fade };
  }
  if (aq.kind === "haze") {
    const base = aq.tier === "heavy" ? 0.28 : aq.tier === "moderate" ? 0.20 : 0.10;
    return { kind: "haze", mix: base * aq.visualAttenuation * fade };
  }
  return null;
}

export function windSlantFor(weather: WeatherFace): number {
  const w = weather.atmosphere.wind.speedKmh;
  const g = weather.atmosphere.wind.gustKmh ?? w;
  return Math.min(0.9, Math.max(0.08, 0.08 + w / 60 + Math.max(0, g - w) / 200));
}

export function thermalBandColor(band: ThermalBand, dark: boolean): string {
  switch (band) {
    case "frost": return "#dceeff";
    case "cool": return "#5d9ce6";
    case "mild": return "#d7c49e";
    case "warm": return "#d48a45";
    case "hot": return "#d94b30";
    case "neutral": return dark ? "#c8d1dc" : "#4e6078";
  }
}

/** Exact port of DialKit/DialTheme.init(altitude:rising:cooling:alwaysDark:). */
export function resolveDialTheme(
  altitude: number,
  rising: boolean,
  cooling: number,
  alwaysDark: boolean,
): DialTheme {
  const alt = alwaysDark ? -28 : altitude;
  let top = fromHex(0xf6f1e8);
  let bottom = fromHex(0xeae3d5);
  let ink = fromHex(0x1f242d);
  let muted = fromHex(0x5e6673);
  let rOut = fromHex(0xdbd4c6);
  let rIn = fromHex(0xc4bcb0);
  let dark = 0;
  let lume = 0;

  if (alt >= 12) {
    if (cooling > 0) {
      top = mix(top, fromHex(0xcfd8e4), cooling);
      bottom = mix(bottom, fromHex(0xbfc9d6), cooling);
    }
  } else if (alt >= 0) {
    const k = 1 - alt / 12;
    top = mix(top, fromHex(rising ? 0xf0d5ce : 0xe7c59e), k * 0.72);
    bottom = mix(bottom, fromHex(rising ? 0xdcc8c4 : 0xd3af89), k * 0.65);
    if (cooling > 0) {
      const c = cooling * 0.75;
      top = mix(top, fromHex(0xcfd8e4), c);
      bottom = mix(bottom, fromHex(0xbfc9d6), c);
    }
  } else if (alt >= -6) {
    const k = -alt / 6;
    dark = smoothstep(0.38, 0.62, k);
    const flip = smoothstep(0.36, 0.52, k);
    lume = smoothstep(0.42, 0.80, k);
    top = mix(fromHex(rising ? 0xe8c5be : 0xdfb98e), fromHex(0x24304b), smoothstep(0.08, 0.92, k));
    bottom = mix(fromHex(rising ? 0xd2b9b7 : 0xc8a37d), fromHex(0x141c30), smoothstep(0.12, 0.95, k));
    if (cooling > 0) {
      const c = cooling * 0.50;
      top = mix(top, fromHex(dark > 0.5 ? 0x1a2130 : 0x9fb0c8), c);
      bottom = mix(bottom, fromHex(dark > 0.5 ? 0x111724 : 0x8899b4), c);
    }
    ink = mix(fromHex(0x1a2029), fromHex(0xedf2f9), flip);
    muted = mix(fromHex(0x535c6a), fromHex(0xaab6c8), flip);
    rOut = mix(rOut, fromHex(0x283040), dark);
    rIn = mix(rIn, fromHex(0x1a202d), dark);
  } else if (alt >= -12) {
    const k = (-alt - 6) / 6;
    dark = 1;
    lume = 1;
    top = mix(fromHex(0x24304b), fromHex(0x0e1526), k);
    bottom = mix(fromHex(0x141c30), fromHex(0x090d18), k);
    ink = fromHex(0xeaf0f8);
    muted = fromHex(0x96a3b8);
    rOut = mix(fromHex(0x283040), fromHex(0x1b212e), k);
    rIn = mix(fromHex(0x1a202d), fromHex(0x10141d), k);
  } else {
    dark = 1;
    lume = 1;
    top = fromHex(alwaysDark ? 0x0b0f18 : 0x0b101d);
    bottom = fromHex(alwaysDark ? 0x05070b : 0x060911);
    ink = fromHex(0xeaf0f8);
    muted = fromHex(0x8c99ae);
    rOut = fromHex(0x191e29);
    rIn = fromHex(0x0e121a);
  }

  const isDark = dark > 0.5;
  return {
    plateTop: top,
    plateBottom: bottom,
    plateTopHex: rgbToHex(top),
    plateBottomHex: rgbToHex(bottom),
    ink: rgbToHex(ink),
    inkMuted: rgbToHex(muted),
    rehautOuter: rgbToHex(rOut),
    rehautInner: rgbToHex(rIn),
    handEdgeA: isDark ? "#d4dde8" : "#1e395b",
    handEdgeB: isDark ? "#8e9cae" : "#4e7299",
    shadow: isDark ? "rgba(0,0,0,0.48)" : "rgba(22,30,45,0.20)",
    darkness: dark,
    lume,
    isDark,
  };
}
