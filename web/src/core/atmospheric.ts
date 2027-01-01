import { weatherCategoryFromWmo, type Freshness, type HourWeather, type WeatherCategory } from "./weather";

export type PrecipitationPhase = "none" | "drizzle" | "rain" | "freezingRain" | "sleet" | "snow" | "hail";
export type IntensityTier = "none" | "light" | "moderate" | "heavy";
export type WindTier = "calm" | "breezy" | "windy" | "gale" | "storm";
export type CloudDensity = "clear" | "scattered" | "broken" | "overcast";
export type FogKind = "none" | "mist" | "rimeFog";
export type Mugginess = "comfortable" | "sticky" | "oppressive";
export type AirQualityTier = "light" | "moderate" | "heavy";

export interface PrecipitationState {
  phase: PrecipitationPhase;
  intensity: IntensityTier;
}

export interface WindState {
  tier: WindTier;
  speedKmh: number;
  gustKmh: number | null;
}

export type AirQualityState =
  | { kind: "unknown"; visualAttenuation: 1 }
  | { kind: "clean"; visualAttenuation: 1 }
  | { kind: "haze"; tier: AirQualityTier; visualAttenuation: number }
  | {
      kind: "dust";
      tier: AirQualityTier;
      blowing: boolean;
      hazeUnder: AirQualityTier | null;
      visualAttenuation: number;
    };

export interface AirQualityHour {
  timeMs: number;
  pm25: number | null;
  pm10: number | null;
  dust: number | null;
  aerosolOpticalDepth: number | null;
  usAQI?: number | null;
  europeanAQI?: number | null;
}

export interface AirQualitySnapshot {
  latitude: number;
  longitude: number;
  fetchedAtMs: number;
  hours: AirQualityHour[];
}

export interface AtmosphericProfile {
  precipitation: PrecipitationState;
  wind: WindState;
  cloudDensity: CloudDensity;
  fogKind: FogKind;
  mugginess: Mugginess;
  dewPoint: number | null;
  airQuality: AirQualityState;
}

export const NEUTRAL_ATMOSPHERE: AtmosphericProfile = {
  precipitation: { phase: "none", intensity: "none" },
  wind: { tier: "calm", speedKmh: 0, gustKmh: null },
  cloudDensity: "clear",
  fogKind: "none",
  mugginess: "comfortable",
  dewPoint: null,
  airQuality: { kind: "unknown", visualAttenuation: 1 },
};

/** Earliest global CAMS archive date on Open-Meteo Air Quality (2022-08-04T00:00:00Z). */
export const AQ_EARLIEST_HISTORY_MS = 1_659_571_200_000;

export function intensityFromMm(mm: number): IntensityTier {
  if (mm <= 0) return "none";
  if (mm < 2.5) return "light";
  if (mm < 7.6) return "moderate";
  return "heavy";
}

export function resolvePrecipitation(wmoCode: number, precipitationMm: number): PrecipitationState {
  if (wmoCode === 56 || wmoCode === 57 || wmoCode === 66 || wmoCode === 67) {
    return { phase: "freezingRain", intensity: intensityFromMm(Math.max(precipitationMm, 0.2)) };
  }
  if (wmoCode === 99) return { phase: "hail", intensity: "heavy" };
  if (wmoCode === 96) {
    return precipitationMm >= 2.5
      ? { phase: "hail", intensity: "light" }
      : { phase: "rain", intensity: "heavy" };
  }
  if (wmoCode >= 51 && wmoCode <= 55) {
    return { phase: "drizzle", intensity: precipitationMm >= 1.3 ? "moderate" : "light" };
  }
  if (wmoCode === 77) {
    return { phase: "sleet", intensity: intensityFromMm(Math.max(precipitationMm, 0.2)) };
  }
  const cat = weatherCategoryFromWmo(wmoCode);
  if (cat === "snow") {
    const intensity: IntensityTier =
      wmoCode === 75 || wmoCode === 86
        ? "heavy"
        : wmoCode === 73
          ? "moderate"
          : intensityFromMm(Math.max(precipitationMm, 0.2));
    return { phase: "snow", intensity };
  }
  if (cat === "rain" || cat === "storm") {
    const intensity: IntensityTier =
      wmoCode === 65 || wmoCode === 82 || wmoCode === 97
        ? "heavy"
        : intensityFromMm(Math.max(precipitationMm, 0.2));
    return { phase: "rain", intensity };
  }
  return { phase: "none", intensity: "none" };
}

export function windTierForKmh(kmh: number): WindTier {
  if (kmh < 12) return "calm";
  if (kmh < 29) return "breezy";
  if (kmh < 50) return "windy";
  if (kmh < 75) return "gale";
  return "storm";
}

export function cloudDensityForPercent(pct: number): CloudDensity {
  if (pct < 20) return "clear";
  if (pct < 50) return "scattered";
  if (pct < 80) return "broken";
  return "overcast";
}

export function fogKindForWmo(wmoCode: number): FogKind {
  if (wmoCode === 45) return "mist";
  if (wmoCode === 48) return "rimeFog";
  return "none";
}

/** Magnus dew-point formula (`a = 17.62, b = 243.12°C`; spec §7.3). */
export function dewPointCelsius(temperature: number, relativeHumidity: number): number {
  const a = 17.62;
  const b = 243.12;
  const rh = Math.max(1, Math.min(100, relativeHumidity));
  const gamma = Math.log(rh / 100) + (a * temperature) / (b + temperature);
  return (b * gamma) / (a - gamma);
}

export function mugginessForDewPoint(dp: number): Mugginess {
  if (dp <= 12.8) return "comfortable";
  if (dp < 18.3) return "sticky";
  return "oppressive";
}

export function hasAnyAQReading(h: AirQualityHour | null | undefined): boolean {
  return Boolean(h && (h.pm25 !== null || h.pm10 !== null || h.dust !== null || h.aerosolOpticalDepth !== null));
}

export function classifyAirQuality(
  hour: AirQualityHour | null,
  windKmh: number,
  gustKmh: number | null,
  precipitationMm: number,
): AirQualityState {
  if (!hour || !hasAnyAQReading(hour)) return { kind: "unknown", visualAttenuation: 1 };
  const pm25 = hour.pm25 ?? 0;
  const pm10 = hour.pm10 ?? 0;
  const dust = hour.dust ?? 0;
  const aod = hour.aerosolOpticalDepth ?? 0;
  const ratio = pm25 > 0 ? pm10 / pm25 : 0;

  let dustTier: AirQualityTier | null = null;
  if (dust >= 1000 || pm10 >= 600) dustTier = "heavy";
  else if (dust >= 200 || (pm10 >= 350 && ratio >= 2)) dustTier = "moderate";
  else if (dust >= 50 || (pm10 >= 150 && ratio >= 2)) dustTier = "light";

  let hazeTier: AirQualityTier | null = null;
  if (pm25 >= 150 || aod >= 1.0) hazeTier = "heavy";
  else if (pm25 >= 75 || aod >= 0.6) hazeTier = "moderate";
  else if (pm25 >= 35 || aod >= 0.4) hazeTier = "light";

  const visualAttenuation = precipitationMm >= 2.5 ? 0.5 : 1.0;
  if (dustTier) {
    const blowing = windKmh >= 29 || (gustKmh ?? 0) >= 50;
    return { kind: "dust", tier: dustTier, blowing, hazeUnder: hazeTier, visualAttenuation };
  }
  if (hazeTier) {
    return { kind: "haze", tier: hazeTier, visualAttenuation };
  }
  return { kind: "clean", visualAttenuation: 1 };
}

export function airQualityHourAt(snapshot: AirQualitySnapshot, dateMs: number): AirQualityHour | null {
  for (let i = snapshot.hours.length - 1; i >= 0; i--) {
    const h = snapshot.hours[i]!;
    if (h.timeMs <= dateMs) {
      return dateMs - h.timeMs < 3_600_000 ? h : null;
    }
  }
  return null;
}

export function airQualityFreshness(snapshot: AirQualitySnapshot, dateMs: number, nowMs: number): Freshness {
  const h = airQualityHourAt(snapshot, dateMs);
  if (!hasAnyAQReading(h)) return "unavailable";
  const ageSec = (nowMs - snapshot.fetchedAtMs) / 1000;
  if (ageSec < 12 * 3600) return "fresh";
  if (ageSec < 24 * 3600) return "aging";
  return "unavailable";
}

export function aqLocationKeyStorageName(latitude: number, longitude: number): string {
  const lat = Math.round(latitude / 0.1) * 0.1;
  const lon = Math.round(longitude / 0.1) * 0.1;
  return `aq_${lat.toFixed(1)}_${lon.toFixed(1)}`;
}

export function aqScrubWindow(dateMs: number, nowMs = Date.now()): { startIso: string; endIso: string } | null {
  if (dateMs < AQ_EARLIEST_HISTORY_MS) return null;
  const windowMs = 14 * 86_400_000;
  const rawStart = Math.floor(dateMs / windowMs) * windowMs;
  const start = Math.max(AQ_EARLIEST_HISTORY_MS, rawStart);
  const end = Math.min(nowMs, start + 13 * 86_400_000);
  return {
    startIso: new Date(start).toISOString().slice(0, 10),
    endIso: new Date(end).toISOString().slice(0, 10),
  };
}

export function isWindyOrStronger(atm: AtmosphericProfile): boolean {
  return (
    atm.wind.tier === "windy" ||
    atm.wind.tier === "gale" ||
    atm.wind.tier === "storm" ||
    (atm.wind.gustKmh ?? 0) >= 50
  );
}

export function isGaleOrStronger(atm: AtmosphericProfile): boolean {
  return atm.wind.tier === "gale" || atm.wind.tier === "storm";
}

export function isHeavyAir(aq: AirQualityState): boolean {
  return (aq.kind === "haze" || aq.kind === "dust") && aq.tier === "heavy";
}

export function isSevereDust(aq: AirQualityState): boolean {
  return aq.kind === "dust" && (aq.tier === "heavy" || aq.blowing);
}

export function wearsMaskForAir(aq: AirQualityState): boolean {
  if (aq.kind === "dust") return true;
  if (aq.kind === "haze") return aq.tier === "moderate" || aq.tier === "heavy";
  return false;
}

export function isBlizzard(atm: AtmosphericProfile, category: WeatherCategory | null): boolean {
  return category === "snow" && isWindyOrStronger(atm);
}

export function isSevereHazard(atm: AtmosphericProfile, category: WeatherCategory | null): boolean {
  return (
    category === "storm" ||
    atm.precipitation.phase === "hail" ||
    isGaleOrStronger(atm) ||
    isBlizzard(atm, category) ||
    isSevereDust(atm.airQuality)
  );
}

export function isClearSkyVisibility(atm: AtmosphericProfile, category: WeatherCategory | null): boolean {
  if (category !== "clear" && category !== "partlyCloudy") return false;
  if (atm.fogKind !== "none") return false;
  if (atm.airQuality.kind === "dust") return false;
  if (atm.airQuality.kind === "haze" && (atm.airQuality.tier === "moderate" || atm.airQuality.tier === "heavy")) {
    return false;
  }
  return true;
}

export function deriveAtmosphericProfile(
  hour: HourWeather,
  temperature: number | null = null,
  airQualityHour: AirQualityHour | null = null,
  airQualityAvailable = true,
): AtmosphericProfile {
  const temp = temperature ?? hour.temperature;
  const dp = dewPointCelsius(temp, hour.humidity);
  const gust = hour.windGusts ?? null;
  const airQuality = airQualityAvailable
    ? classifyAirQuality(airQualityHour, hour.windSpeed, gust, hour.precipitation)
    : ({ kind: "unknown", visualAttenuation: 1 } as const);
  return {
    precipitation: resolvePrecipitation(hour.weatherCode, hour.precipitation),
    wind: { tier: windTierForKmh(hour.windSpeed), speedKmh: hour.windSpeed, gustKmh: gust },
    cloudDensity: cloudDensityForPercent(hour.cloudCover),
    fogKind: fogKindForWmo(hour.weatherCode),
    mugginess: mugginessForDewPoint(dp),
    dewPoint: dp,
    airQuality,
  };
}
