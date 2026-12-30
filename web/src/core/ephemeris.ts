import {
  type AstroTime,
  Body,
  Equator,
  Horizon,
  HourAngle,
  Illumination,
  MakeTime,
  MoonPhase,
  Observer as AstroObserver,
  SearchAltitude,
  SearchMoonPhase,
  SearchRiseSet,
  SearchSunLongitude,
  SunPosition,
} from "astronomy-engine";

export interface GeoObserver {
  latitude: number;
  longitude: number;
}

export interface SkyState {
  /** Solar altitude in degrees, refraction-corrected. */
  sunAltitude: number;
  /** True when the Sun is climbing (dawn side of the day). */
  sunRising: boolean;
  /** Sun hour angle in hours, 0 = local solar noon, range -12..<12. */
  sunHourAngle: number;
  /** Moon hour angle in hours, 0 = upper culmination, range -12..<12. */
  moonHourAngle: number;
  moonAltitude: number;
  /** Illuminated fraction of the lunar disc, 0...1. */
  moonIllumination: number;
  /** Ecliptic phase angle, 0 = new, 90 = first quarter, 180 = full, 270 = last quarter. */
  moonPhaseAngle: number;
  /** Angle from observer zenith to Moon's bright limb, degrees (chi - q). */
  moonBrightLimbZenithAngle: number;
}

export interface DayEphemeris {
  sunrise: Date | null;
  sunset: Date | null;
  civilDawn: Date | null;
  civilDusk: Date | null;
  moonrise: Date | null;
  moonset: Date | null;
}

function signedHours(h: number): number {
  const wrapped = h % 24;
  return wrapped >= 12 ? wrapped - 24 : wrapped;
}

/** chi - q: bright-limb position angle minus parallactic angle (Meeus ch. 14 & 48). */
function brightLimbZenithAngle(
  sunRA: number,
  sunDec: number,
  moonRA: number,
  moonDec: number,
  moonHourAngleHours: number,
  latitude: number,
): number {
  const rad = Math.PI / 180;
  const a0 = sunRA * 15 * rad;
  const d0 = sunDec * rad;
  const a = moonRA * 15 * rad;
  const d = moonDec * rad;
  const chi = Math.atan2(
    Math.cos(d0) * Math.sin(a0 - a),
    Math.sin(d0) * Math.cos(d) - Math.cos(d0) * Math.sin(d) * Math.cos(a0 - a),
  );
  const h = moonHourAngleHours * 15 * rad;
  const phi = latitude * rad;
  const q = Math.atan2(Math.sin(h), Math.tan(phi) * Math.cos(d) - Math.sin(d) * Math.cos(h));
  return (chi - q) / rad;
}

/** Per-frame sky state matching ClockCore/EphemerisEngine.sky(at:observer:). */
export function computeSky(date: Date, observer: GeoObserver): SkyState {
  const time = MakeTime(date);
  const obs = new AstroObserver(observer.latitude, observer.longitude, 0);

  const sunEq = Equator(Body.Sun, time, obs, true, true);
  const sunHor = Horizon(time, obs, sunEq.ra, sunEq.dec, "normal");
  const sunHA = HourAngle(Body.Sun, time, obs);

  const later = time.AddDays(2.0 / 1440);
  const sunEq2 = Equator(Body.Sun, later, obs, true, true);
  const sunAlt2 = Horizon(later, obs, sunEq2.ra, sunEq2.dec, "normal").altitude;

  const moonEq = Equator(Body.Moon, time, obs, true, true);
  const moonHor = Horizon(time, obs, moonEq.ra, moonEq.dec, "normal");
  const moonHA = HourAngle(Body.Moon, time, obs);
  const illum = Illumination(Body.Moon, time);
  const phase = MoonPhase(time);

  const tilt = brightLimbZenithAngle(
    sunEq.ra,
    sunEq.dec,
    moonEq.ra,
    moonEq.dec,
    moonHA,
    observer.latitude,
  );

  return {
    sunAltitude: sunHor.altitude,
    sunRising: sunAlt2 > sunHor.altitude,
    sunHourAngle: signedHours(sunHA),
    moonHourAngle: signedHours(moonHA),
    moonAltitude: moonHor.altitude,
    moonIllumination: illum.phase_fraction,
    moonPhaseAngle: phase,
    moonBrightLimbZenithAngle: tilt,
  };
}

/** Rise/set and twilight instants in the 24h starting at startOfDay. */
export function computeDayEphemeris(startOfDay: Date, observer: GeoObserver): DayEphemeris {
  const t0 = MakeTime(startOfDay);
  const obs = new AstroObserver(observer.latitude, observer.longitude, 0);
  const toDate = (r: AstroTime | null): Date | null => (r ? r.date : null);
  return {
    sunrise: toDate(SearchRiseSet(Body.Sun, obs, +1, t0, 1, 0)),
    sunset: toDate(SearchRiseSet(Body.Sun, obs, -1, t0, 1, 0)),
    civilDawn: toDate(SearchAltitude(Body.Sun, obs, +1, t0, 1, -6)),
    civilDusk: toDate(SearchAltitude(Body.Sun, obs, -1, t0, 1, -6)),
    moonrise: toDate(SearchRiseSet(Body.Moon, obs, +1, t0, 1, 0)),
    moonset: toDate(SearchRiseSet(Body.Moon, obs, -1, t0, 1, 0)),
  };
}

export function nextSunLongitude(degrees: number, after: Date, limitDays = 400): Date | null {
  const r = SearchSunLongitude(degrees, MakeTime(after), limitDays);
  return r ? r.date : null;
}

export function nextNewMoon(after: Date): Date | null {
  const r = SearchMoonPhase(0, MakeTime(after), 40);
  return r ? r.date : null;
}

export function sunLongitude(date: Date): number {
  return SunPosition(MakeTime(date)).elon;
}
