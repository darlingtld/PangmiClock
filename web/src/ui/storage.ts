import {
  aqLocationKeyStorageName,
  locationKeyStorageName,
  preferredLanguage,
  type AirQualitySnapshot,
  type DialLanguage,
  type HandForm,
  type HandRotationCadence,
  type HandStyleMode,
  type WeatherSnapshot,
} from "../core";

export interface SavedPlace {
  /** Bundled city slug, or null for custom/GPS/geocoded places. */
  slug: string | null;
  name: string;
  latitude: number;
  longitude: number;
  timeZone: string;
  isCurrentLocation?: boolean;
}

export interface WebSettings {
  language: DialLanguage;
  alwaysDark: boolean;
  strictBeijingTime: boolean;
  lichunYearBoundary: boolean;
  handStyle: HandStyleMode;
  handForm: HandForm;
  handRotationCadence: HandRotationCadence;
  companionsEnabled: boolean;
}

const SETTINGS_KEY = "pangmi.web.settings.v1";
const PLACES_KEY = "pangmi.web.places.v1";
const CACHE_INDEX_KEY = "pangmi.web.wxcache.index.v1";
const CACHE_PREFIX = "pangmi.web.wx.";
const AQ_CACHE_PREFIX = "pangmi.web.aq.";
const MAX_SAVED_PLACES = 10;
const MAX_EXTRA_CACHE_CELLS = 16;
const MAX_CACHE_AGE_MS = 7 * 86_400_000;

export const FORECAST_REFRESH_TTL_MS = 30 * 60_000; // 30 minutes (spec §8b.3)
export const ARCHIVE_REFRESH_TTL_MS = 7 * 86_400_000; // 7 days (spec §8b.3)
export const AQ_REFRESH_TTL_MS = 180 * 60_000; // 180 minutes (spec §7.2, §8b.3)

export function defaultSettings(): WebSettings {
  const langs = typeof navigator !== "undefined" ? (navigator.languages ?? [navigator.language]) : ["en"];
  return {
    language: preferredLanguage(langs),
    alwaysDark: false,
    strictBeijingTime: false,
    lichunYearBoundary: false,
    handStyle: "auto",
    handForm: "ambient",
    handRotationCadence: "hourly",
    companionsEnabled: true,
  };
}

export function loadSettings(): WebSettings {
  const base = defaultSettings();
  try {
    const raw = localStorage.getItem(SETTINGS_KEY);
    if (!raw) return base;
    return { ...base, ...(JSON.parse(raw) as Partial<WebSettings>) };
  } catch {
    return base;
  }
}

export function saveSettings(settings: WebSettings): void {
  try {
    localStorage.setItem(SETTINGS_KEY, JSON.stringify(settings));
  } catch {
    // Ignore storage quota errors in private browsing
  }
}

export function loadSavedPlaces(): SavedPlace[] {
  try {
    const raw = localStorage.getItem(PLACES_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? (parsed as SavedPlace[]).slice(0, MAX_SAVED_PLACES) : [];
  } catch {
    return [];
  }
}

export function savePlaces(places: SavedPlace[]): void {
  try {
    localStorage.setItem(PLACES_KEY, JSON.stringify(places.slice(0, MAX_SAVED_PLACES)));
  } catch {
    // Ignore storage quota errors
  }
}

interface CacheIndexEntry {
  key: string;
  touchedAtMs: number;
}

function readCacheIndex(): CacheIndexEntry[] {
  try {
    const raw = localStorage.getItem(CACHE_INDEX_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? (parsed as CacheIndexEntry[]) : [];
  } catch {
    return [];
  }
}

function writeCacheIndex(entries: CacheIndexEntry[]): void {
  try {
    localStorage.setItem(CACHE_INDEX_KEY, JSON.stringify(entries));
  } catch {
    // Ignore storage quota errors
  }
}

function cacheKey(lat: number, lon: number, archive: boolean): string {
  return `${locationKeyStorageName(lat, lon)}${archive ? "-archive" : ""}`;
}

export function loadCachedSnapshot(lat: number, lon: number, archive = false): WeatherSnapshot | null {
  try {
    const raw = localStorage.getItem(CACHE_PREFIX + cacheKey(lat, lon, archive));
    if (!raw) return null;
    return JSON.parse(raw) as WeatherSnapshot;
  } catch {
    return null;
  }
}

export function loadCachedAirQuality(lat: number, lon: number): AirQualitySnapshot | null {
  try {
    const raw = localStorage.getItem(AQ_CACHE_PREFIX + aqLocationKeyStorageName(lat, lon));
    if (!raw) return null;
    return JSON.parse(raw) as AirQualitySnapshot;
  } catch {
    return null;
  }
}

export function saveCachedAirQuality(lat: number, lon: number, snapshot: AirQualitySnapshot): void {
  try {
    localStorage.setItem(AQ_CACHE_PREFIX + aqLocationKeyStorageName(lat, lon), JSON.stringify(snapshot));
  } catch {
    // Ignore storage quota errors
  }
}

export function loadCachedAirQualityWindow(lat: number, lon: number, startIso: string): AirQualitySnapshot | null {
  try {
    const raw = localStorage.getItem(`${AQ_CACHE_PREFIX}hist_${aqLocationKeyStorageName(lat, lon)}_${startIso}`);
    if (!raw) return null;
    return JSON.parse(raw) as AirQualitySnapshot;
  } catch {
    return null;
  }
}

export function saveCachedAirQualityWindow(
  lat: number,
  lon: number,
  startIso: string,
  snapshot: AirQualitySnapshot,
): void {
  try {
    localStorage.setItem(
      `${AQ_CACHE_PREFIX}hist_${aqLocationKeyStorageName(lat, lon)}_${startIso}`,
      JSON.stringify(snapshot),
    );
  } catch {
    // Ignore storage quota errors
  }
}

export function saveCachedSnapshot(
  lat: number,
  lon: number,
  snapshot: WeatherSnapshot,
  protectedPlaces: readonly SavedPlace[],
  archive = false,
): void {
  const key = cacheKey(lat, lon, archive);
  const now = Date.now();
  try {
    localStorage.setItem(CACHE_PREFIX + key, JSON.stringify(snapshot));
  } catch {
    return;
  }

  // LRU prune outside protected saved places (matching SharedStore.pruneCache: 16 extra cells / 7 days)
  const protectedBases = new Set(
    protectedPlaces.map((p) => locationKeyStorageName(p.latitude, p.longitude)),
  );
  const index = readCacheIndex().filter((e) => e.key !== key);
  index.push({ key, touchedAtMs: now });

  const kept: CacheIndexEntry[] = [];
  const extras: CacheIndexEntry[] = [];
  for (const entry of index) {
    const base = entry.key.endsWith("-archive") ? entry.key.slice(0, -8) : entry.key;
    if (protectedBases.has(base)) {
      kept.push(entry);
    } else if (now - entry.touchedAtMs > MAX_CACHE_AGE_MS) {
      localStorage.removeItem(CACHE_PREFIX + entry.key);
    } else {
      extras.push(entry);
    }
  }
  extras.sort((a, b) => a.touchedAtMs - b.touchedAtMs);
  while (extras.length > MAX_EXTRA_CACHE_CELLS) {
    const drop = extras.shift();
    if (drop) localStorage.removeItem(CACHE_PREFIX + drop.key);
  }
  writeCacheIndex([...kept, ...extras]);
}

export function requestPersistentStorage(): void {
  if (typeof navigator !== "undefined" && navigator.storage?.persist) {
    navigator.storage.persist().catch(() => {});
  }
}
