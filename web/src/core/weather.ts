import type { DialLanguage } from "./calendarNames";

export type WeatherCategory =
  | "clear"
  | "partlyCloudy"
  | "overcast"
  | "mist"
  | "rain"
  | "snow"
  | "storm";

export function weatherCategoryFromWmo(wmoCode: number): WeatherCategory {
  if (wmoCode === 0 || wmoCode === 1) return "clear";
  if (wmoCode === 2) return "partlyCloudy";
  if (wmoCode === 3) return "overcast";
  if (wmoCode === 45 || wmoCode === 48) return "mist";
  if ((wmoCode >= 51 && wmoCode <= 57) || (wmoCode >= 61 && wmoCode <= 67) || (wmoCode >= 80 && wmoCode <= 82)) {
    return "rain";
  }
  if ((wmoCode >= 71 && wmoCode <= 77) || wmoCode === 85 || wmoCode === 86) {
    return "snow";
  }
  if (wmoCode === 95 || wmoCode === 96 || wmoCode === 97 || wmoCode === 99) return "storm";
  if (wmoCode >= 90 && wmoCode <= 99) return "storm";
  if ((wmoCode >= 80 && wmoCode <= 89) || (wmoCode >= 50 && wmoCode <= 69)) return "rain";
  if (wmoCode >= 70 && wmoCode <= 79) return "snow";
  if (wmoCode >= 40 && wmoCode <= 49) return "mist";
  return "overcast";
}

export function isFreezingPrecipitationCode(wmoCode: number): boolean {
  return wmoCode === 56 || wmoCode === 57 || wmoCode === 66 || wmoCode === 67;
}

export function weatherCategoryName(category: WeatherCategory, language: DialLanguage): string {
  switch (category) {
    case "clear": return language === "en" ? "Clear" : "晴";
    case "partlyCloudy": return language === "en" ? "Partly cloudy" : language === "zh-Hant" ? "多雲" : "多云";
    case "overcast": return language === "en" ? "Overcast" : language === "zh-Hant" ? "陰" : "阴";
    case "mist": return language === "en" ? "Mist" : language === "zh-Hant" ? "霧" : "雾";
    case "rain": return language === "en" ? "Rain" : "雨";
    case "snow": return language === "en" ? "Snow" : "雪";
    case "storm": return language === "en" ? "Thunderstorm" : "雷暴";
  }
}

export interface HourWeather {
  /** Unix epoch milliseconds. */
  timeMs: number;
  weatherCode: number;
  temperature: number;
  apparentTemperature: number;
  precipitationProbability: number;
  precipitation: number;
  cloudCover: number;
  pressure: number;
  windSpeed: number;
  windGusts?: number | null;
  uvIndex: number;
  humidity: number;
}

export interface QuarterHourTemperature {
  timeMs: number;
  temperature: number;
  apparentTemperature: number;
}

export type PressureTrend = "rising" | "steady" | "falling";
export type Freshness = "fresh" | "aging" | "unavailable" | "recorded";

export interface ForecastMark {
  hoursAhead: number;
  isSnow: boolean;
  probability: number;
}

export type ThermalBand = "frost" | "cool" | "mild" | "warm" | "hot" | "neutral";

export function thermalBandForFeelsLike(feelsLike: number | null): ThermalBand {
  if (feelsLike === null) return "neutral";
  if (feelsLike < 0) return "frost";
  if (feelsLike < 15) return "cool";
  if (feelsLike < 25) return "mild";
  if (feelsLike < 32) return "warm";
  return "hot";
}

export interface ThermalMark {
  hoursAhead: number;
  feelsLike: number;
  band: ThermalBand;
}

export interface WeatherSnapshot {
  latitude: number;
  longitude: number;
  fetchedAtMs: number;
  hours: HourWeather[];
  quarterHours?: QuarterHourTemperature[];
  elevation?: number;
}

export interface WeatherReading {
  series: WeatherSnapshot;
  dateMs: number;
  source: "forecast" | "recorded";
  yearsBack: number;
  hour: HourWeather;
  temperature: number;
  apparentTemperature: number;
  thermalTimeMs: number;
  isQuarterHour: boolean;
}

export function hourAt(snapshot: WeatherSnapshot, dateMs: number): HourWeather | null {
  for (let i = snapshot.hours.length - 1; i >= 0; i--) {
    const h = snapshot.hours[i]!;
    if (h.timeMs <= dateMs) {
      return dateMs - h.timeMs < 3_600_000 ? h : null;
    }
  }
  return null;
}

export function quarterHourAt(snapshot: WeatherSnapshot, dateMs: number): QuarterHourTemperature | null {
  const qs = snapshot.quarterHours;
  if (!qs) return null;
  for (let i = qs.length - 1; i >= 0; i--) {
    const q = qs[i]!;
    if (q.timeMs <= dateMs) {
      return dateMs - q.timeMs < 900_000 ? q : null;
    }
  }
  return null;
}

export function snapshotFreshness(snapshot: WeatherSnapshot, dateMs: number, nowMs: number): Freshness {
  if (!hourAt(snapshot, dateMs)) return "unavailable";
  const ageSec = (nowMs - snapshot.fetchedAtMs) / 1000;
  if (ageSec < 3 * 3600) return "fresh";
  if (ageSec < 12 * 3600) return "aging";
  return "unavailable";
}

export function forecastMarks(snapshot: WeatherSnapshot, dateMs: number): ForecastMark[] {
  const out: ForecastMark[] = [];
  for (let ahead = 1; ahead <= 11; ahead++) {
    const h = hourAt(snapshot, dateMs + ahead * 3_600_000);
    if (h && h.precipitationProbability >= 30) {
      out.push({
        hoursAhead: ahead,
        isSnow: weatherCategoryFromWmo(h.weatherCode) === "snow" || isFreezingPrecipitationCode(h.weatherCode),
        probability: h.precipitationProbability / 100,
      });
    }
  }
  return out;
}

export function thermalMarks(snapshot: WeatherSnapshot, dateMs: number): ThermalMark[] {
  const out: ThermalMark[] = [];
  for (let ahead = 1; ahead <= 11; ahead++) {
    const target = dateMs + ahead * 3_600_000;
    const feels = quarterHourAt(snapshot, target)?.apparentTemperature ?? hourAt(snapshot, target)?.apparentTemperature;
    if (feels !== undefined) {
      out.push({ hoursAhead: ahead, feelsLike: feels, band: thermalBandForFeelsLike(feels) });
    }
  }
  return out;
}

export function pressureTrend(snapshot: WeatherSnapshot, dateMs: number): PressureTrend | null {
  const nowH = hourAt(snapshot, dateMs);
  const prevH = hourAt(snapshot, dateMs - 3 * 3_600_000);
  if (!nowH || !prevH) return null;
  const delta = nowH.pressure - prevH.pressure;
  return delta >= 1.5 ? "rising" : delta <= -1.5 ? "falling" : "steady";
}

export function resolveWeatherReading(
  forecast: WeatherSnapshot | null,
  archive: WeatherSnapshot | null,
  dateMs: number,
): WeatherReading | null {
  if (forecast) {
    const h = hourAt(forecast, dateMs);
    if (h) {
      const q = quarterHourAt(forecast, dateMs);
      if (q) {
        return {
          series: forecast,
          dateMs,
          source: "forecast",
          yearsBack: 0,
          hour: h,
          temperature: q.temperature,
          apparentTemperature: q.apparentTemperature,
          thermalTimeMs: q.timeMs,
          isQuarterHour: true,
        };
      }
      return {
        series: forecast,
        dateMs,
        source: "forecast",
        yearsBack: 0,
        hour: h,
        temperature: h.temperature,
        apparentTemperature: h.apparentTemperature,
        thermalTimeMs: h.timeMs,
        isQuarterHour: false,
      };
    }
  }
  if (!archive) return null;
  const d = new Date(dateMs);
  for (let years = 0; years <= 2; years++) {
    const shifted = new Date(Date.UTC(
      d.getUTCFullYear() - years,
      d.getUTCMonth(),
      Math.min(d.getUTCDate(), d.getUTCMonth() === 1 ? 28 : 31),
      d.getUTCHours(),
      d.getUTCMinutes(),
      d.getUTCSeconds(),
    ));
    const h = hourAt(archive, shifted.getTime());
    if (h) {
      return {
        series: archive,
        dateMs: shifted.getTime(),
        source: "recorded",
        yearsBack: years,
        hour: h,
        temperature: h.temperature,
        apparentTemperature: h.apparentTemperature,
        thermalTimeMs: h.timeMs,
        isQuarterHour: false,
      };
    }
  }
  return null;
}

export function locationKeyStorageName(latitude: number, longitude: number, step = 0.01): string {
  const qLat = Math.round(latitude / step) * step;
  const qLon = Math.round(longitude / step) * step;
  return `wx_${qLat.toFixed(2)}_${qLon.toFixed(2)}`;
}

export function distanceMeters(lat1: number, lon1: number, lat2: number, lon2: number): number {
  const r = 6_371_000;
  const dLat = ((lat2 - lat1) * Math.PI) / 180;
  const dLon = ((lon2 - lon1) * Math.PI) / 180;
  const rLat1 = (lat1 * Math.PI) / 180;
  const rLat2 = (lat2 * Math.PI) / 180;
  const sinLat = Math.sin(dLat / 2);
  const sinLon = Math.sin(dLon / 2);
  const h = sinLat * sinLat + Math.cos(rLat1) * Math.cos(rLat2) * sinLon * sinLon;
  return 2 * r * Math.asin(Math.min(1, Math.sqrt(h)));
}
