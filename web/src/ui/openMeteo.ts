import {
  hasAnyAQReading,
  type AirQualityHour,
  type AirQualitySnapshot,
  type DialLanguage,
  type HourWeather,
  type QuarterHourTemperature,
  type WeatherSnapshot,
} from "../core";

/** Configurable API roots (spec §8b.3: direct Open-Meteo browser fetch in v1, 1-line Worker cutover later). */
const FORECAST_URL = "https://api.open-meteo.com/v1/forecast";
const ARCHIVE_URL = "https://archive-api.open-meteo.com/v1/archive";
const AIR_QUALITY_URL = "https://air-quality-api.open-meteo.com/v1/air-quality";
const GEOCODING_URL = "https://geocoding-api.open-meteo.com/v1/search";
const BIGDATACLOUD_URL = "https://api.bigdatacloud.net/data/reverse-geocode-client";

const HOURLY_VARS = [
  "weather_code",
  "precipitation_probability",
  "precipitation",
  "cloud_cover",
  "pressure_msl",
  "wind_speed_10m",
  "wind_gusts_10m",
  "uv_index",
  "relative_humidity_2m",
].join(",");

const MINUTELY_15_VARS = "temperature_2m,apparent_temperature";

const ARCHIVE_VARS = [
  "weather_code",
  "temperature_2m",
  "apparent_temperature",
  "precipitation",
  "cloud_cover",
  "pressure_msl",
  "wind_speed_10m",
  "wind_gusts_10m",
  "relative_humidity_2m",
].join(",");

const AIR_QUALITY_VARS = [
  "pm2_5",
  "pm10",
  "dust",
  "aerosol_optical_depth",
  "us_aqi",
  "european_aqi",
].join(",");

// Priority sequential queue with isolated Forecast vs Air Quality backoffs (spec §8b.3):
// Forecast always runs ahead of Air Quality, and an Air Quality 429 never stalls Forecast.
let backoffUntilMs = 0;
let aqBackoffUntilMs = 0;
let queueActive = false;
interface QueueItem {
  priority: number;
  run: () => Promise<void>;
}
const pendingQueue: QueueItem[] = [];

function drainQueue(): void {
  if (queueActive || pendingQueue.length === 0) return;
  queueActive = true;
  pendingQueue.sort((a, b) => a.priority - b.priority);
  const next = pendingQueue.shift()!;
  void next.run().finally(() => {
    queueActive = false;
    drainQueue();
  });
}

function enqueue<T>(fn: () => Promise<T>, priority = 0, isAQ = false): Promise<T> {
  return new Promise<T>((resolve, reject) => {
    pendingQueue.push({
      priority,
      run: async () => {
        try {
          const until = isAQ ? aqBackoffUntilMs : backoffUntilMs;
          const wait = until - Date.now();
          if (wait > 0) {
            if (isAQ) throw new Error("AQ backed off");
            await new Promise((r) => setTimeout(r, Math.min(wait, 15_000)));
          }
          resolve(await fn());
        } catch (err) {
          reject(err);
        }
      },
    });
    drainQueue();
  });
}

interface RawOpenMeteoResponse {
  latitude?: number;
  longitude?: number;
  elevation?: number;
  hourly?: {
    time?: number[];
    weather_code?: (number | null)[];
    temperature_2m?: (number | null)[];
    apparent_temperature?: (number | null)[];
    precipitation_probability?: (number | null)[];
    precipitation?: (number | null)[];
    cloud_cover?: (number | null)[];
    pressure_msl?: (number | null)[];
    wind_speed_10m?: (number | null)[];
    wind_gusts_10m?: (number | null)[];
    uv_index?: (number | null)[];
    relative_humidity_2m?: (number | null)[];
  };
  minutely_15?: {
    time?: number[];
    temperature_2m?: (number | null)[];
    apparent_temperature?: (number | null)[];
  };
}

function parseSnapshot(j: RawOpenMeteoResponse, lat: number, lon: number): WeatherSnapshot {
  const h = j.hourly ?? {};
  const times = h.time ?? [];
  const qRaw = j.minutely_15;
  const quarterHours: QuarterHourTemperature[] | undefined = qRaw?.time
    ? qRaw.time.map((t, i) => ({
        timeMs: t * 1000,
        temperature: qRaw.temperature_2m?.[i] ?? 0,
        apparentTemperature: qRaw.apparent_temperature?.[i] ?? qRaw.temperature_2m?.[i] ?? 0,
      }))
    : undefined;

  // Map quarter-hour temperature onto hourly rows when forecast omits hourly temperature_2m (V = 10 call weight 1.0)
  const qMap = new Map<number, QuarterHourTemperature>();
  if (quarterHours) {
    for (const q of quarterHours) qMap.set(q.timeMs, q);
  }

  // Single-hour null `weather_code` carries forward the previous valid hour's code (matching Swift OpenMeteoProvider).
  const firstValidCode = (h.weather_code ?? []).find((c): c is number => c !== null && c !== undefined) ?? 0;
  let lastValidCode: number | null = null;
  const hours: HourWeather[] = times.map((t, i) => {
    const explicit = h.weather_code?.[i];
    if (explicit !== null && explicit !== undefined) lastValidCode = explicit;
    const timeMs = t * 1000;
    const qMatch = qMap.get(timeMs);
    const temp = h.temperature_2m?.[i] ?? qMatch?.temperature ?? 0;
    const feels = h.apparent_temperature?.[i] ?? qMatch?.apparentTemperature ?? temp;
    return {
      timeMs,
      weatherCode: lastValidCode ?? firstValidCode,
      temperature: temp,
      apparentTemperature: feels,
      precipitationProbability: h.precipitation_probability?.[i] ?? 0,
      precipitation: h.precipitation?.[i] ?? 0,
      cloudCover: h.cloud_cover?.[i] ?? 0,
      pressure: h.pressure_msl?.[i] ?? 1013,
      windSpeed: h.wind_speed_10m?.[i] ?? 0,
      windGusts: h.wind_gusts_10m?.[i] ?? null,
      uvIndex: h.uv_index?.[i] ?? 0,
      humidity: h.relative_humidity_2m?.[i] ?? 50,
    };
  });

  return {
    latitude: j.latitude ?? lat,
    longitude: j.longitude ?? lon,
    fetchedAtMs: Date.now(),
    hours,
    quarterHours,
    elevation: j.elevation,
  };
}

async function fetchJsonWithBackoff<T>(url: string, isAQ = false): Promise<T> {
  const res = await fetch(url);
  if (res.status === 429 || res.status >= 500) {
    const retryAfter = parseInt(res.headers.get("Retry-After") ?? "5", 10);
    const until = Date.now() + (Number.isFinite(retryAfter) ? retryAfter : 5) * 1000;
    if (isAQ) aqBackoffUntilMs = until;
    else backoffUntilMs = until;
    throw new Error(`HTTP ${res.status}`);
  }
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  return (await res.json()) as T;
}

interface RawAirQualityResponse {
  latitude?: number;
  longitude?: number;
  hourly?: {
    time?: number[];
    pm2_5?: (number | null)[];
    pm10?: (number | null)[];
    dust?: (number | null)[];
    aerosol_optical_depth?: (number | null)[];
    us_aqi?: (number | null)[];
    european_aqi?: (number | null)[];
  };
}

function parseAirQuality(j: RawAirQualityResponse, lat: number, lon: number): AirQualitySnapshot | null {
  const h = j.hourly ?? {};
  const times = h.time ?? [];
  const hours: AirQualityHour[] = times.map((t, i) => ({
    timeMs: t * 1000,
    pm25: h.pm2_5?.[i] ?? null,
    pm10: h.pm10?.[i] ?? null,
    dust: h.dust?.[i] ?? null,
    aerosolOpticalDepth: h.aerosol_optical_depth?.[i] ?? null,
    usAQI: h.us_aqi?.[i] ?? null,
    europeanAQI: h.european_aqi?.[i] ?? null,
  }));
  if (!hours.some((row) => hasAnyAQReading(row))) return null;
  return {
    latitude: j.latitude ?? lat,
    longitude: j.longitude ?? lon,
    fetchedAtMs: Date.now(),
    hours,
  };
}

/** Direct browser fetch for Open-Meteo Air Quality (`0.1°`, 6 hourly vars, weight 1.0, isolated backoff; spec §8b.3). */
export function fetchAirQuality(latitude: number, longitude: number): Promise<AirQualitySnapshot | null> {
  const params = new URLSearchParams({
    latitude: latitude.toFixed(1),
    longitude: longitude.toFixed(1),
    hourly: AIR_QUALITY_VARS,
    past_hours: "24",
    forecast_hours: "72",
    timezone: "GMT",
    timeformat: "unixtime",
  });
  return enqueue(async () => {
    const raw = await fetchJsonWithBackoff<RawAirQualityResponse>(`${AIR_QUALITY_URL}?${params.toString()}`, true);
    return parseAirQuality(raw, latitude, longitude);
  }, 1, true);
}

/** On-demand `<= 14d` historical Air Quality window for Almanac Scrub dates `>= 2022-08-04` (weight 1.0). */
export function fetchAirQualityWindow(
  latitude: number,
  longitude: number,
  startIso: string,
  endIso: string,
): Promise<AirQualitySnapshot | null> {
  const params = new URLSearchParams({
    latitude: latitude.toFixed(1),
    longitude: longitude.toFixed(1),
    start_date: startIso,
    end_date: endIso,
    hourly: AIR_QUALITY_VARS,
    timezone: "GMT",
    timeformat: "unixtime",
  });
  return enqueue(async () => {
    const raw = await fetchJsonWithBackoff<RawAirQualityResponse>(`${AIR_QUALITY_URL}?${params.toString()}`, true);
    return parseAirQuality(raw, latitude, longitude);
  }, 2, true);
}

/** Direct browser fetch for exact OpenMeteoProvider.swift forecast params (weight 1.0, ~13 KB). */
export function fetchForecast(latitude: number, longitude: number): Promise<WeatherSnapshot> {
  const params = new URLSearchParams({
    latitude: latitude.toFixed(2),
    longitude: longitude.toFixed(2),
    hourly: HOURLY_VARS,
    past_hours: "24",
    forecast_hours: "72",
    minutely_15: MINUTELY_15_VARS,
    past_minutely_15: "100",
    forecast_minutely_15: "288",
    timezone: "GMT",
    timeformat: "unixtime",
  });
  return enqueue(async () => {
    const raw = await fetchJsonWithBackoff<RawOpenMeteoResponse>(`${FORECAST_URL}?${params.toString()}`);
    return parseSnapshot(raw, latitude, longitude);
  });
}

/** Lazy 14-day window historical archive fetch for Almanac Scrub (weight 1.0). */
export function fetchArchiveWindow(latitude: number, longitude: number, targetDate: Date): Promise<WeatherSnapshot> {
  // Use last year's 14-day window centered on the target calendar day (safely before archive 5-day lag)
  const ref = new Date(Date.UTC(
    Math.min(targetDate.getUTCFullYear(), new Date().getUTCFullYear() - 1),
    targetDate.getUTCMonth(),
    targetDate.getUTCDate(),
  ));
  const start = new Date(ref.getTime() - 7 * 86_400_000);
  const end = new Date(ref.getTime() + 6 * 86_400_000);
  const isoDay = (d: Date) => d.toISOString().slice(0, 10);

  const params = new URLSearchParams({
    latitude: latitude.toFixed(2),
    longitude: longitude.toFixed(2),
    start_date: isoDay(start),
    end_date: isoDay(end),
    hourly: ARCHIVE_VARS,
    timezone: "GMT",
    timeformat: "unixtime",
  });
  return enqueue(async () => {
    const raw = await fetchJsonWithBackoff<RawOpenMeteoResponse>(`${ARCHIVE_URL}?${params.toString()}`);
    return parseSnapshot(raw, latitude, longitude);
  });
}

export interface GeocodedCity {
  name: string;
  country: string;
  admin1?: string;
  latitude: number;
  longitude: number;
  timeZone: string;
}

/** Long-tail Open-Meteo Geocoding search (runs after bundled 120-city synchronous index). */
export async function searchOpenMeteoCities(query: string, lang: DialLanguage): Promise<GeocodedCity[]> {
  const q = query.trim();
  if (q.length < 2) return [];
  const params = new URLSearchParams({
    name: q,
    count: "8",
    language: lang === "en" ? "en" : "zh",
    format: "json",
  });
  const data = await fetchJsonWithBackoff<{
    results?: {
      name: string;
      country?: string;
      admin1?: string;
      latitude: number;
      longitude: number;
      timezone?: string;
    }[];
  }>(`${GEOCODING_URL}?${params.toString()}`);
  return (data.results ?? []).map((r) => ({
    name: r.name,
    country: r.country ?? "",
    admin1: r.admin1,
    latitude: r.latitude,
    longitude: r.longitude,
    timeZone: r.timezone ?? "UTC",
  }));
}

/**
 * BigDataCloud Free Client-Side Reverse Geocode fallback (spec §8b.3):
 * zero key, CORS *, verified en / zh-Hans / zh-Hant support.
 */
export async function reverseGeocodeBigDataCloud(
  latitude: number,
  longitude: number,
  lang: DialLanguage,
): Promise<string | null> {
  const locLang = lang === "zh-Hant" ? "zh-Hant" : lang === "zh-Hans" ? "zh-Hans" : "en";
  const url = `${BIGDATACLOUD_URL}?latitude=${latitude.toFixed(4)}&longitude=${longitude.toFixed(4)}&localityLanguage=${locLang}`;
  try {
    const res = await fetch(url);
    if (!res.ok) return null;
    const j = (await res.json()) as { city?: string; locality?: string; principalSubdivision?: string };
    return j.city || j.locality || j.principalSubdivision || null;
  } catch {
    return null;
  }
}
