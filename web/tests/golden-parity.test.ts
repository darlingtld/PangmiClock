import { describe, expect, it } from "vitest";
import rawGolden from "../fixtures/clockcore-golden.json";
import {
  BUNDLED_CITIES,
  civilDayBounds,
  computeDayEphemeris,
  computeSky,
  coolingForCategory,
  defaultCityForTimeZone,
  deriveAtmosphericProfile,
  fourPillars,
  ganZhi,
  isSevereHazard,
  keeperOutfitForFeelsLike,
  keeperPropFor,
  lunarDate,
  makeDialPrinting,
  nearestBundledCity,
  resolveDialTheme,
  resolveLivingHand,
  resolveSecondActor,
  searchBundledCities,
  solarTerm,
  sunLongitude,
  thermalBandForFeelsLike,
  warmthFraction,
  wearsMaskForAir,
  weatherCategoryFromWmo,
  type WeatherCategory,
} from "../src/core";

interface GoldenFixture {
  schemaVersion: number;
  ephemerisCases: {
    id: string;
    isoDate: string;
    latitude: number;
    longitude: number;
    sunAltitude: number;
    sunRising: boolean;
    sunHourAngle: number;
    moonHourAngle: number;
    moonAltitude: number;
    moonIllumination: number;
    moonPhaseAngle: number;
    moonBrightLimbZenithAngle: number;
    sunLongitude: number;
    sunriseISO?: string;
    sunsetISO?: string;
    civilDawnISO?: string;
    civilDuskISO?: string;
    moonriseISO?: string;
    moonsetISO?: string;
  }[];
  lunisolarCases: {
    id: string;
    isoDate: string;
    timeZoneID: string;
    strictBeijingTime: boolean;
    lunarYear: number;
    lunarMonth: number;
    lunarDay: number;
    isLeapMonth: boolean;
    solarTermIndex: number;
    solarTermEntryDay: boolean;
    solarTermInstantISO: string;
    pillarsLunarNewYear: string[];
    pillarsLichun: string[];
    printingEN: { gregorian: string; leapPrefix: string; lunar: string; solarTerm?: string };
    printingHans: { gregorian: string; leapPrefix: string; lunar: string; solarTerm?: string };
    printingHant: { gregorian: string; leapPrefix: string; lunar: string; solarTerm?: string };
  }[];
  keeperCases: {
    id: string;
    feelsLike?: number;
    wmoCode?: number;
    outfit: string;
    prop: string;
    band: string;
    warmth?: number;
    category?: string;
  }[];
  themeCases: {
    id: string;
    altitude: number;
    rising: boolean;
    category?: WeatherCategory;
    alwaysDark: boolean;
    darkness: number;
    lume: number;
    isDark: boolean;
    plateTopHex: string;
    plateBottomHex: string;
  }[];
  atmosphericCases: {
    id: string;
    wmoCode: number;
    precipitationMm: number;
    windKmh: number;
    gustKmh?: number;
    cloudCover: number;
    temperature: number;
    feelsLike: number;
    humidity: number;
    isDaylight: boolean;
    pm25?: number;
    pm10?: number;
    dust?: number;
    aod?: number;
    category: WeatherCategory;
    precipPhase: string;
    precipIntensity: string;
    windTier: string;
    cloudDensity: string;
    fogKind: string;
    mugginess: string;
    dewPoint: number;
    airQualityKind: string;
    airQualityTier?: string;
    blowingDust: boolean;
    visualAttenuation: number;
    prop: string;
    wearsMask: boolean;
    isSevereHazard: boolean;
  }[];
}

const golden = rawGolden as unknown as GoldenFixture;

describe("ClockCore Golden Parity (web/fixtures/clockcore-golden.json)", () => {
  it("loads schemaVersion 2 with full case coverage", () => {
    expect(golden.schemaVersion).toBe(2);
    expect(golden.ephemerisCases.length).toBeGreaterThanOrEqual(12);
    expect(golden.lunisolarCases.length).toBeGreaterThanOrEqual(20);
    expect(golden.keeperCases.length).toBeGreaterThanOrEqual(14);
    expect(golden.themeCases.length).toBeGreaterThanOrEqual(11);
    expect(golden.atmosphericCases.length).toBeGreaterThanOrEqual(34);
  });

  describe("AtmosphericProfile golden parity (35 WMO + AQ + compound vectors)", () => {
    for (const c of golden.atmosphericCases) {
      it(`matches Swift ClockCore AtmosphericProfile for ${c.id}`, () => {
        const hour = {
          timeMs: 1_800_000_000_000,
          weatherCode: c.wmoCode,
          temperature: c.temperature,
          apparentTemperature: c.feelsLike,
          precipitationProbability: c.precipitationMm > 0 ? 80 : 0,
          precipitation: c.precipitationMm,
          cloudCover: c.cloudCover,
          pressure: 1010,
          windSpeed: c.windKmh,
          windGusts: c.gustKmh ?? null,
          uvIndex: c.isDaylight ? 4 : 0,
          humidity: c.humidity,
        };
        const hasAQ = c.pm25 !== undefined || c.pm10 !== undefined || c.dust !== undefined || c.aod !== undefined;
        const aqHr = hasAQ
          ? {
              timeMs: 1_800_000_000_000,
              pm25: c.pm25 ?? null,
              pm10: c.pm10 ?? null,
              dust: c.dust ?? null,
              aerosolOpticalDepth: c.aod ?? null,
            }
          : null;
        const atm = deriveAtmosphericProfile(hour, c.temperature, aqHr, hasAQ);
        const cat = weatherCategoryFromWmo(c.wmoCode);
        const prop = keeperPropFor(cat, c.feelsLike, c.isDaylight, atm);
        const aqTier = atm.airQuality.kind === "haze" || atm.airQuality.kind === "dust" ? atm.airQuality.tier : undefined;
        const blowing = atm.airQuality.kind === "dust" ? atm.airQuality.blowing : false;

        expect(cat).toBe(c.category);
        expect(atm.precipitation.phase).toBe(c.precipPhase);
        expect(atm.precipitation.intensity).toBe(c.precipIntensity);
        expect(atm.wind.tier).toBe(c.windTier);
        expect(atm.cloudDensity).toBe(c.cloudDensity);
        expect(atm.fogKind).toBe(c.fogKind);
        expect(atm.mugginess).toBe(c.mugginess);
        expect(atm.dewPoint).toBeCloseTo(c.dewPoint, 2);
        expect(atm.airQuality.kind).toBe(c.airQualityKind);
        expect(aqTier).toBe(c.airQualityTier);
        expect(blowing).toBe(c.blowingDust);
        expect(atm.airQuality.visualAttenuation).toBe(c.visualAttenuation);
        expect(prop).toBe(c.prop);
        expect(wearsMaskForAir(atm.airQuality)).toBe(c.wearsMask);
        expect(isSevereHazard(atm, cat)).toBe(c.isSevereHazard);
      });
    }

    it("aligns Web Ambient Living Hand & Second-Hand Actor weather priorities", () => {
      const now = new Date("2027-01-01T14:00:00Z");
      // Rainy night chooses koiStream (never starStream) and never spawns firefly
      expect(resolveLivingHand("ambient", now, "UTC", "hourly", -20, "rain", 8)).toBe("koiStream");
      expect(resolveSecondActor(-20, "rain", 8, null)).toBe("paperBoat");
      // Blizzard chooses livingBranch and wind actor (never firefly)
      expect(resolveLivingHand("ambient", now, "UTC", "hourly", -20, "snow", 45)).toBe("livingBranch");
      expect(resolveSecondActor(-20, "snow", 45, null)).toBe("wind");
      // Storm chooses brassExpress
      expect(resolveLivingHand("ambient", now, "UTC", "hourly", 30, "storm", 40)).toBe("brassExpress");
    });
  });

  describe("EphemerisEngine parity", () => {
    for (const c of golden.ephemerisCases) {
      it(`matches Swift ClockCore for ${c.id}`, () => {
        const d = new Date(c.isoDate);
        const obs = { latitude: c.latitude, longitude: c.longitude };
        const sky = computeSky(d, obs);

        expect(sky.sunAltitude).toBeCloseTo(c.sunAltitude, 9);
        expect(sky.sunRising).toBe(c.sunRising);
        expect(sky.sunHourAngle).toBeCloseTo(c.sunHourAngle, 9);
        expect(sky.moonHourAngle).toBeCloseTo(c.moonHourAngle, 9);
        expect(sky.moonAltitude).toBeCloseTo(c.moonAltitude, 9);
        expect(sky.moonIllumination).toBeCloseTo(c.moonIllumination, 9);
        expect(sky.moonPhaseAngle).toBeCloseTo(c.moonPhaseAngle, 9);
        expect(sky.moonBrightLimbZenithAngle).toBeCloseTo(c.moonBrightLimbZenithAngle, 9);
        expect(sunLongitude(d)).toBeCloseTo(c.sunLongitude, 9);

        const utcStart = new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()));
        const day = computeDayEphemeris(utcStart, obs);
        const checkInstant = (actual: Date | null, expectedISO?: string) => {
          if (!expectedISO) {
            expect(actual).toBeNull();
          } else {
            expect(actual).not.toBeNull();
            expect(Math.abs(actual!.getTime() - new Date(expectedISO).getTime())).toBeLessThan(1000);
          }
        };
        checkInstant(day.sunrise, c.sunriseISO);
        checkInstant(day.sunset, c.sunsetISO);
        checkInstant(day.civilDawn, c.civilDawnISO);
        checkInstant(day.civilDusk, c.civilDuskISO);
        checkInstant(day.moonrise, c.moonriseISO);
        checkInstant(day.moonset, c.moonsetISO);
      });
    }
  });

  describe("LunisolarEngine & DialPrinting parity", () => {
    for (const c of golden.lunisolarCases) {
      it(`matches Swift GB/T 33661-2017 & printing for ${c.id}`, () => {
        const d = new Date(c.isoDate);
        const { parts, dayStart, dayEnd } = civilDayBounds(d, c.timeZoneID, c.strictBeijingTime);
        const lunar = lunarDate(parts.year, parts.month, parts.day)!;
        const term = solarTerm(dayStart, dayEnd)!;

        expect(lunar.year).toBe(c.lunarYear);
        expect(lunar.month).toBe(c.lunarMonth);
        expect(lunar.day).toBe(c.lunarDay);
        expect(lunar.isLeapMonth).toBe(c.isLeapMonth);

        expect(term.index).toBe(c.solarTermIndex);
        expect(term.isEntryDay).toBe(c.solarTermEntryDay);
        expect(Math.abs(term.instant.getTime() - new Date(c.solarTermInstantISO).getTime())).toBeLessThan(1000);

        const pLny = fourPillars(d, c.timeZoneID, lunar.year, "lunarNewYear", c.strictBeijingTime);
        const pLic = fourPillars(d, c.timeZoneID, lunar.year, "lichun", c.strictBeijingTime);
        expect([ganZhi(pLny.year), ganZhi(pLny.month), ganZhi(pLny.day), ganZhi(pLny.hour)]).toEqual(c.pillarsLunarNewYear);
        expect([ganZhi(pLic.year), ganZhi(pLic.month), ganZhi(pLic.day), ganZhi(pLic.hour)]).toEqual(c.pillarsLichun);

        const checkPrint = (lang: "en" | "zh-Hans" | "zh-Hant", exp: typeof c.printingEN) => {
          const p = makeDialPrinting(d, c.timeZoneID, lang, c.strictBeijingTime)!;
          expect(p.gregorian).toBe(exp.gregorian);
          expect(p.leapPrefix).toBe(exp.leapPrefix);
          expect(p.lunar).toBe(exp.lunar);
          expect(p.solarTerm ?? undefined).toBe(exp.solarTerm);
        };
        checkPrint("en", c.printingEN);
        checkPrint("zh-Hans", c.printingHans);
        checkPrint("zh-Hant", c.printingHant);
      });
    }
  });

  describe("KeeperState & ThermalBand boundary parity", () => {
    for (const c of golden.keeperCases) {
      it(`matches Swift KeeperState for ${c.id}`, () => {
        const feels = c.feelsLike ?? null;
        const cat = c.wmoCode !== undefined ? weatherCategoryFromWmo(c.wmoCode) : null;
        expect(keeperOutfitForFeelsLike(feels)).toBe(c.outfit);
        expect(keeperPropFor(cat, feels)).toBe(c.prop);
        expect(thermalBandForFeelsLike(feels)).toBe(c.band);
        expect(cat ?? undefined).toBe(c.category);
        if (feels !== null && c.warmth !== undefined) {
          expect(warmthFraction(feels)).toBeCloseTo(c.warmth, 10);
        }
      });
    }
  });

  describe("DialTheme solar-altitude & polarity parity", () => {
    for (const c of golden.themeCases) {
      it(`matches Swift DialTheme for ${c.id}`, () => {
        const theme = resolveDialTheme(
          c.altitude,
          c.rising,
          coolingForCategory(c.category ?? null),
          c.alwaysDark,
        );
        expect(theme.darkness).toBeCloseTo(c.darkness, 9);
        expect(theme.lume).toBeCloseTo(c.lume, 9);
        expect(theme.isDark).toBe(c.isDark);
        const assertHexWithin1Lsb = (actual: string, expected: string) => {
          for (const offset of [1, 3, 5]) {
            const a = parseInt(actual.slice(offset, offset + 2), 16);
            const e = parseInt(expected.slice(offset, offset + 2), 16);
            expect(Math.abs(a - e)).toBeLessThanOrEqual(1);
          }
        };
        assertHexWithin1Lsb(theme.plateTopHex, c.plateTopHex);
        assertHexWithin1Lsb(theme.plateBottomHex, c.plateBottomHex);
      });
    }
  });

  describe("Bundled ~120-city index & CJK search", () => {
    it("resolves verified 2-character CJK cities synchronously", () => {
      expect(BUNDLED_CITIES.length).toBeGreaterThanOrEqual(115);
      expect(searchBundledCities("纽约")[0]?.slug).toBe("new-york");
      expect(searchBundledCities("首尔")[0]?.slug).toBe("seoul");
      expect(searchBundledCities("台北")[0]?.slug).toBe("taipei");
      expect(searchBundledCities("臺北")[0]?.slug).toBe("taipei");
      expect(searchBundledCities("东京")[0]?.slug).toBe("tokyo");
      expect(searchBundledCities("伦敦")[0]?.slug).toBe("london");
      expect(defaultCityForTimeZone("Asia/Tokyo").slug).toBe("tokyo");
      expect(nearestBundledCity(31.24, 121.48)?.slug).toBe("shanghai");
    });
  });
});
