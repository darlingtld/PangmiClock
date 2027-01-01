import type { DialPrinting } from "./calendarNames";
import type { SkyState } from "./ephemeris";
import type { WeatherFace } from "./keeper";
import { weatherCategoryName } from "./weather";

export interface SpeechInput {
  date: Date;
  timeZone: string;
  sky: SkyState;
  weather: WeatherFace;
  printing: DialPrinting | null;
}

export function moonPhaseName(angle: number): string {
  if (angle < 10 || angle >= 350) return "New moon";
  if (angle < 80) return "Waxing crescent";
  if (angle < 100) return "First quarter moon";
  if (angle < 170) return "Waxing gibbous moon";
  if (angle < 190) return "Full moon";
  if (angle < 260) return "Waning gibbous moon";
  if (angle < 280) return "Last quarter moon";
  return "Waning crescent";
}

/** Port of DialCanvas.swift `DialSpeech.summary(_:)` (spec §8b.2, §9.8). */
export function buildDialSpeechSummary(input: SpeechInput): string {
  const time = new Intl.DateTimeFormat("en-US", {
    timeZone: input.timeZone,
    hour: "numeric",
    minute: "2-digit",
  }).format(input.date);

  const parts: string[] = [time];
  const { weather, sky, printing } = input;
  if (weather.temperature !== null && weather.category !== null) {
    const whoMap: Record<WeatherFace["outfit"], string> = {
      snowman: "Snowman: freezing",
      parka: "Keeper in a down parka: very cold",
      bundled: "Keeper bundled up: cold",
      content: "Keeper content: mild",
      summer: "Keeper in a T-shirt: warm",
      melting: "Keeper melting: hot",
      offline: "Keeper",
    };
    const propMap: Record<WeatherFace["prop"], string> = {
      umbrella: " with an umbrella",
      umbrellaInsideOut: ", startled, umbrella blown inside out",
      hailShield: ", bracing under an umbrella against hail",
      snowDusting: " with snow on his hat",
      sunglasses: " in sunglasses",
      none: "",
    };
    parts.push(
      `${whoMap[weather.outfit]}${propMap[weather.prop]}, ${Math.round(weather.temperature)} degrees, ${weatherCategoryName(weather.category, "en").toLowerCase()}`,
    );
    const next = weather.forecast[0];
    if (next) {
      parts.push(
        `${next.isSnow ? "Snow" : "Rain"} likely in ${next.hoursAhead} hour${next.hoursAhead === 1 ? "" : "s"}`,
      );
    }
  } else {
    parts.push("Weather unavailable");
  }

  parts.push(sky.sunAltitude > 0 ? "Sun up" : "Sun below the horizon");
  parts.push(moonPhaseName(sky.moonPhaseAngle));
  if (printing) {
    parts.push(printing.gregorian);
    parts.push(`${printing.leapPrefix}${printing.lunar}${printing.solarTerm ? `, ${printing.solarTerm} begins today` : ""}`);
  }
  return `${parts.join(". ")}.`;
}
