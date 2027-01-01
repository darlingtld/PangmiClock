import {
  ALL_HAND_STYLES,
  V1_LIVING_HANDS,
  cityBySlug,
  cityDisplayName,
  nearestBundledCity,
  type DialLanguage,
  type HandForm,
  type HandStyleMode,
  type WeatherCategory,
} from "../core";
import type { SavedPlace } from "./storage";

export interface SessionUrlOverrides {
  place?: SavedPlace;
  style?: HandStyleMode;
  form?: HandForm;
  alwaysDark?: boolean;
  language?: DialLanguage;
  fixedDate?: Date;
  scrubDays?: number;
  /** Deterministic dev/CI visual snapshot overrides (spec §8b.4). */
  debugWeather?: WeatherCategory;
  debugWmo?: number;
  debugTemp?: number;
  debugFeelsLike?: number;
  debugWind?: number;
  debugGust?: number;
  debugDust?: number;
  debugPm25?: number;
}

const VALID_CATEGORIES: Record<WeatherCategory, true> = {
  clear: true,
  partlyCloudy: true,
  overcast: true,
  mist: true,
  rain: true,
  snow: true,
  storm: true,
};

/** Parses session-scoped URL query parameters without mutating saved localStorage preferences (spec §8b.3). */
export function parseSessionUrl(search: string): SessionUrlOverrides {
  const p = new URLSearchParams(search);
  const out: SessionUrlOverrides = {};

  const lang = p.get("lang");
  if (lang === "en" || lang === "zh-Hans" || lang === "zh-Hant") out.language = lang;

  const citySlug = p.get("city");
  if (citySlug) {
    const entry = cityBySlug(citySlug);
    if (entry) {
      out.place = {
        slug: entry.slug,
        name: cityDisplayName(entry, out.language ?? "en"),
        latitude: entry.lat,
        longitude: entry.lon,
        timeZone: entry.tz,
      };
    }
  } else {
    const lat = Number(p.get("lat"));
    const lon = Number(p.get("lon"));
    if (p.has("lat") && p.has("lon") && Number.isFinite(lat) && Number.isFinite(lon)) {
      const clampedLat = Math.max(-90, Math.min(90, lat));
      const clampedLon = Math.max(-180, Math.min(180, lon));
      out.place = {
        slug: null,
        name: p.get("name")?.trim() || `${clampedLat.toFixed(1)}°, ${clampedLon.toFixed(1)}°`,
        latitude: clampedLat,
        longitude: clampedLon,
        timeZone: p.get("tz")?.trim() || Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC",
      };
    }
  }

  const style = p.get("style");
  if (style === "auto" || (ALL_HAND_STYLES as readonly string[]).includes(style ?? "")) {
    out.style = style as HandStyleMode;
  }

  const form = p.get("form");
  if (form === "classic" || form === "ambient" || (V1_LIVING_HANDS as readonly string[]).includes(form ?? "")) {
    out.form = form as HandForm;
  }

  if (p.get("dark") === "1") out.alwaysDark = true;

  const at = p.get("at");
  if (at) {
    const parsed = new Date(at);
    if (!Number.isNaN(parsed.getTime())) out.fixedDate = parsed;
  }

  const scrubDays = Number(p.get("scrubDays"));
  if (p.has("scrubDays") && Number.isFinite(scrubDays)) {
    out.scrubDays = Math.max(-365, Math.min(365, Math.round(scrubDays)));
  }

  const dbgWx = p.get("debugWeather");
  if (dbgWx && Object.hasOwn(VALID_CATEGORIES, dbgWx)) {
    out.debugWeather = dbgWx as WeatherCategory;
  }
  if (p.has("debugTemp") && Number.isFinite(Number(p.get("debugTemp")))) {
    out.debugTemp = Number(p.get("debugTemp"));
  }
  if (p.has("debugFeels") && Number.isFinite(Number(p.get("debugFeels")))) {
    out.debugFeelsLike = Number(p.get("debugFeels"));
  }
  if (p.has("debugWmo") && Number.isFinite(Number(p.get("debugWmo")))) {
    out.debugWmo = Number(p.get("debugWmo"));
  }
  if (p.has("debugWind") && Number.isFinite(Number(p.get("debugWind")))) {
    out.debugWind = Number(p.get("debugWind"));
  }
  if (p.has("debugGust") && Number.isFinite(Number(p.get("debugGust")))) {
    out.debugGust = Number(p.get("debugGust"));
  }
  if (p.has("debugDust") && Number.isFinite(Number(p.get("debugDust")))) {
    out.debugDust = Number(p.get("debugDust"));
  }
  if (p.has("debugPm25") && Number.isFinite(Number(p.get("debugPm25")))) {
    out.debugPm25 = Number(p.get("debugPm25"));
  }

  return out;
}

export interface ShareUrlInput {
  baseHref: string;
  place: SavedPlace;
  style: HandStyleMode;
  form: HandForm;
  alwaysDark: boolean;
  language: DialLanguage;
  scrubOffsetSec: number;
}

/**
 * Builds a shareable Web Dial URL enforcing the GPS privacy guard (spec §8b.3):
 * when sharing "Current Location", exports the matched bundled city slug (<50 km)
 * or `0.1°` (~11 km) rounded coordinates, never leaking street-level GPS.
 */
export function buildShareUrl(input: ShareUrlInput): string {
  const url = new URL(input.baseHref);
  url.search = "";

  if (input.place.slug) {
    url.searchParams.set("city", input.place.slug);
  } else if (input.place.isCurrentLocation) {
    const near = nearestBundledCity(input.place.latitude, input.place.longitude, 50);
    if (near) {
      url.searchParams.set("city", near.slug);
    } else {
      url.searchParams.set("lat", (Math.round(input.place.latitude * 10) / 10).toFixed(1));
      url.searchParams.set("lon", (Math.round(input.place.longitude * 10) / 10).toFixed(1));
      url.searchParams.set("name", input.place.name);
      url.searchParams.set("tz", input.place.timeZone);
    }
  } else {
    url.searchParams.set("lat", input.place.latitude.toFixed(2));
    url.searchParams.set("lon", input.place.longitude.toFixed(2));
    url.searchParams.set("name", input.place.name);
    url.searchParams.set("tz", input.place.timeZone);
  }

  url.searchParams.set("style", input.style);
  url.searchParams.set("form", input.form);
  url.searchParams.set("lang", input.language);
  if (input.alwaysDark) url.searchParams.set("dark", "1");
  if (Math.abs(input.scrubOffsetSec) >= 86_400) {
    url.searchParams.set("scrubDays", String(Math.round(input.scrubOffsetSec / 86_400)));
  }
  return url.toString();
}
