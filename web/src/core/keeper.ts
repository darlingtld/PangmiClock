import {
  NEUTRAL_ATMOSPHERE,
  airQualityFreshness,
  airQualityHourAt,
  deriveAtmosphericProfile,
  hasAnyAQReading,
  isGaleOrStronger,
  isHeavyAir,
  wearsMaskForAir,
  type AirQualitySnapshot,
  type AtmosphericProfile,
} from "./atmospheric";
import {
  forecastMarks,
  resolveWeatherReading,
  snapshotFreshness,
  thermalBandForFeelsLike,
  thermalMarks,
  weatherCategoryFromWmo,
  type ForecastMark,
  type Freshness,
  type ThermalBand,
  type ThermalMark,
  type WeatherCategory,
  type WeatherSnapshot,
} from "./weather";

export const WARMTH_MIN = -15;
export const WARMTH_MAX = 38;

export function warmthFraction(feelsLike: number): number {
  return Math.min(1, Math.max(0, (feelsLike - WARMTH_MIN) / (WARMTH_MAX - WARMTH_MIN)));
}

export type KeeperOutfit =
  | "snowman"
  | "parka"
  | "bundled"
  | "content"
  | "summer"
  | "melting"
  | "offline";

export function keeperOutfitForFeelsLike(feelsLike: number | null): KeeperOutfit {
  if (feelsLike === null) return "offline";
  if (feelsLike <= -5) return "snowman";
  if (feelsLike < 5) return "parka";
  if (feelsLike < 13) return "bundled";
  if (feelsLike < 22) return "content";
  if (feelsLike < 30) return "summer";
  return "melting";
}

export type KeeperProp = "none" | "umbrella" | "umbrellaInsideOut" | "hailShield" | "snowDusting" | "sunglasses";

export function keeperPropFor(
  category: WeatherCategory | null,
  temperature: number | null,
  isDaylight = true,
  atmosphere: AtmosphericProfile = NEUTRAL_ATMOSPHERE,
): KeeperProp {
  if (atmosphere.precipitation.phase === "hail") return "hailShield";
  const gusty = isGaleOrStronger(atmosphere) || (atmosphere.wind.gustKmh ?? 0) >= 50;
  switch (category) {
    case "storm": return "umbrellaInsideOut";
    case "rain": return gusty ? "umbrellaInsideOut" : "umbrella";
    case "snow": return "snowDusting";
    case "clear":
      return isDaylight && (temperature ?? 0) > 25 && !isHeavyAir(atmosphere.airQuality) ? "sunglasses" : "none";
    default: return "none";
  }
}

export type HourHandResident = "keeper" | "cat" | "bear" | "fox" | "rabbit";
export const ALL_RESIDENTS: readonly HourHandResident[] = ["keeper", "cat", "bear", "fox", "rabbit"];

export interface WeatherFace {
  outfit: KeeperOutfit;
  prop: KeeperProp;
  band: ThermalBand;
  category: WeatherCategory | null;
  temperature: number | null;
  feelsLike: number | null;
  freshness: Freshness;
  desaturation: number;
  warmth: number | null;
  forecast: ForecastMark[];
  thermalArc: ThermalMark[];
  windSpeed: number | null;
  humidity: number | null;
  pressure: number | null;
  precipitationProbability: number | null;
  atmosphere: AtmosphericProfile;
  wearsMask: boolean;
}

export function desaturationForFreshness(freshness: Freshness): number {
  switch (freshness) {
    case "fresh": return 0;
    case "recorded": return 0.15;
    case "aging": return 0.4;
    case "unavailable": return 1;
  }
}

export const OFFLINE_WEATHER_FACE: WeatherFace = {
  outfit: "offline",
  prop: "none",
  band: "neutral",
  category: null,
  temperature: null,
  feelsLike: null,
  freshness: "unavailable",
  desaturation: 1,
  warmth: null,
  forecast: [],
  thermalArc: [],
  windSpeed: null,
  humidity: null,
  pressure: null,
  precipitationProbability: null,
  atmosphere: NEUTRAL_ATMOSPHERE,
  wearsMask: false,
};

export function resolveWeatherFace(
  forecast: WeatherSnapshot | null,
  archive: WeatherSnapshot | null,
  dateMs: number,
  nowMs: number,
  airQuality: AirQualitySnapshot | null = null,
  isDaylight = true,
): WeatherFace {
  const reading = resolveWeatherReading(forecast, archive, dateMs);
  if (!reading) return OFFLINE_WEATHER_FACE;
  const freshness: Freshness =
    reading.source === "forecast" ? snapshotFreshness(reading.series, dateMs, nowMs) : "recorded";
  if (freshness === "unavailable") return OFFLINE_WEATHER_FACE;

  const cat = weatherCategoryFromWmo(reading.hour.weatherCode);
  const feels = reading.apparentTemperature;
  let aqFresh = false;
  let aqHour = null;
  if (airQuality) {
    const sample = airQualityHourAt(airQuality, reading.dateMs);
    aqFresh =
      reading.source === "forecast"
        ? airQualityFreshness(airQuality, reading.dateMs, nowMs) !== "unavailable"
        : hasAnyAQReading(sample);
    aqHour = aqFresh ? sample : null;
  }
  const atmosphere = deriveAtmosphericProfile(reading.hour, reading.temperature, aqHour, aqFresh);
  return {
    outfit: keeperOutfitForFeelsLike(feels),
    prop: keeperPropFor(cat, feels, isDaylight, atmosphere),
    band: thermalBandForFeelsLike(feels),
    category: cat,
    temperature: reading.temperature,
    feelsLike: feels,
    freshness,
    desaturation: desaturationForFreshness(freshness),
    warmth: warmthFraction(feels),
    forecast: reading.source === "forecast" ? forecastMarks(reading.series, dateMs) : [],
    thermalArc: reading.source === "forecast" ? thermalMarks(reading.series, dateMs) : [],
    windSpeed: reading.hour.windSpeed,
    humidity: reading.hour.humidity,
    pressure: reading.hour.pressure,
    precipitationProbability: reading.hour.precipitationProbability,
    atmosphere,
    wearsMask: wearsMaskForAir(atmosphere.airQuality),
  };
}
