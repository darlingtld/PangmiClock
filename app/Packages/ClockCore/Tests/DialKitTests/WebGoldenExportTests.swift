import ClockCore
@testable import DialKit
import Foundation
import SwiftUI
import Testing

/// Opt-in exporter for `web/fixtures/clockcore-golden.json` (spec §8b.4).
/// Run with: `EXPORT_WEB_GOLDEN=1 swift test --filter WebGoldenExportTests`
@Suite("WebGoldenExport")
struct WebGoldenExportTests {
    struct GoldenFixture: Codable {
        var schemaVersion: Int
        var ephemerisCases: [EphemerisCase]
        var lunisolarCases: [LunisolarCase]
        var keeperCases: [KeeperCase]
        var themeCases: [ThemeCase]
        var atmosphericCases: [AtmosphericCase]
    }

    struct AtmosphericCase: Codable {
        var id: String
        var wmoCode: Int
        var precipitationMm: Double
        var windKmh: Double
        var gustKmh: Double?
        var cloudCover: Double
        var temperature: Double
        var feelsLike: Double
        var humidity: Double
        var isDaylight: Bool
        var pm25: Double?
        var pm10: Double?
        var dust: Double?
        var aod: Double?
        var category: String
        var precipPhase: String
        var precipIntensity: String
        var windTier: String
        var cloudDensity: String
        var fogKind: String
        var mugginess: String
        var dewPoint: Double
        var airQualityKind: String
        var airQualityTier: String?
        var blowingDust: Bool
        var visualAttenuation: Double
        var prop: String
        var wearsMask: Bool
        var isSevereHazard: Bool
    }

    struct EphemerisCase: Codable {
        var id: String
        var isoDate: String
        var latitude: Double
        var longitude: Double
        var sunAltitude: Double
        var sunRising: Bool
        var sunHourAngle: Double
        var moonHourAngle: Double
        var moonAltitude: Double
        var moonIllumination: Double
        var moonPhaseAngle: Double
        var moonBrightLimbZenithAngle: Double
        var sunLongitude: Double
        var sunriseISO: String?
        var sunsetISO: String?
        var civilDawnISO: String?
        var civilDuskISO: String?
        var moonriseISO: String?
        var moonsetISO: String?
    }

    struct LunisolarCase: Codable {
        var id: String
        var isoDate: String
        var timeZoneID: String
        var strictBeijingTime: Bool
        var lunarYear: Int
        var lunarMonth: Int
        var lunarDay: Int
        var isLeapMonth: Bool
        var solarTermIndex: Int
        var solarTermEntryDay: Bool
        var solarTermInstantISO: String
        var pillarsLunarNewYear: [String]
        var pillarsLichun: [String]
        var printingEN: PrintingOut
        var printingHans: PrintingOut
        var printingHant: PrintingOut
    }

    struct PrintingOut: Codable {
        var gregorian: String
        var leapPrefix: String
        var lunar: String
        var solarTerm: String?
    }

    struct KeeperCase: Codable {
        var id: String
        var feelsLike: Double?
        var wmoCode: Int?
        var outfit: String
        var prop: String
        var band: String
        var warmth: Double?
        var category: String?
    }

    struct ThemeCase: Codable {
        var id: String
        var altitude: Double
        var rising: Bool
        var category: String?
        var alwaysDark: Bool
        var darkness: Double
        var lume: Double
        var isDark: Bool
        var plateTopHex: String
        var plateBottomHex: String
    }

    static func hex(_ color: DialTheme, top: Bool) -> String {
        let (r, g, b, _) = Color.rgbaComponents(top ? color.plateTop : color.plateBottom)
        return String(format: "#%02x%02x%02x", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()))
    }

    static func iso(_ d: Date?) -> String? {
        guard let d else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: d)
    }

    static func parseISO(_ s: String) -> Date {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)!
    }

    @Test func exportGoldenWhenEnabled() throws {
        guard ProcessInfo.processInfo.environment["EXPORT_WEB_GOLDEN"] == "1" else {
            return
        }

        // 1. Ephemeris cases (12): both hemispheres, equatorial, high-lat, polar midnight sun & polar night
        let ephInputs: [(String, String, Double, Double)] = [
            ("shanghai-winter-noon", "2026-12-30T04:00:00Z", 31.23, 121.47),
            ("shanghai-summer-sunset", "2026-06-21T11:00:00Z", 31.23, 121.47),
            ("beijing-spring-dawn", "2026-03-20T22:15:00Z", 39.90, 116.41),
            ("tokyo-autumn-night", "2026-09-23T14:30:00Z", 35.68, 139.65),
            ("london-winter-twilight", "2026-12-21T16:15:00Z", 51.51, -0.13),
            ("newyork-vernal-noon", "2026-03-20T17:00:00Z", 40.71, -74.01),
            ("sydney-southern-summer", "2026-01-15T02:00:00Z", -33.87, 151.21),
            ("sydney-southern-winter-night", "2026-06-21T12:00:00Z", -33.87, 151.21),
            ("singapore-equatorial", "2026-03-20T05:00:00Z", 1.35, 103.82),
            ("reykjavik-high-lat-june", "2026-06-21T23:30:00Z", 64.15, -21.94),
            ("tromso-midnight-sun", "2026-06-21T00:00:00Z", 69.65, 18.96),
            ("tromso-polar-night", "2026-12-21T11:00:00Z", 69.65, 18.96),
        ]

        let ephemerisCases: [EphemerisCase] = ephInputs.map { id, isoStr, lat, lon in
            let d = Self.parseISO(isoStr)
            let obs = Observer(latitude: lat, longitude: lon)
            let sky = EphemerisEngine.sky(at: d, observer: obs)
            let dayStart = Calendar(identifier: .gregorian).date(bySettingHour: 0, minute: 0, second: 0, of: d)!
            // Start of UTC day for deterministic rise/set comparison
            var utcCal = Calendar(identifier: .gregorian)
            utcCal.timeZone = TimeZone(identifier: "UTC")!
            let utcDayStart = utcCal.startOfDay(for: d)
            _ = dayStart
            let day = EphemerisEngine.day(startingAt: utcDayStart, observer: obs)
            return EphemerisCase(
                id: id, isoDate: isoStr, latitude: lat, longitude: lon,
                sunAltitude: sky.sunAltitude, sunRising: sky.sunRising,
                sunHourAngle: sky.sunHourAngle, moonHourAngle: sky.moonHourAngle,
                moonAltitude: sky.moonAltitude, moonIllumination: sky.moonIllumination,
                moonPhaseAngle: sky.moonPhaseAngle, moonBrightLimbZenithAngle: sky.moonBrightLimbZenithAngle,
                sunLongitude: EphemerisEngine.sunLongitude(at: d),
                sunriseISO: Self.iso(day.sunrise), sunsetISO: Self.iso(day.sunset),
                civilDawnISO: Self.iso(day.civilDawn), civilDuskISO: Self.iso(day.civilDusk),
                moonriseISO: Self.iso(day.moonrise), moonsetISO: Self.iso(day.moonset)
            )
        }

        // 2. Lunisolar cases (20): Solar Terms, leap months (2025 leap 6, 2028 leap 5), LNY, NYE, strictBeijingTime
        let luniInputs: [(String, String, String, Bool)] = [
            ("2025-leap6-day1", "2025-07-25T04:00:00Z", "Asia/Shanghai", false),
            ("2025-leap6-mid", "2025-08-10T04:00:00Z", "Asia/Shanghai", false),
            ("2026-xiaohan", "2026-01-05T08:00:00Z", "Asia/Shanghai", false),
            ("2026-dahan", "2026-01-20T08:00:00Z", "Asia/Shanghai", false),
            ("2026-lichun", "2026-02-04T08:00:00Z", "Asia/Shanghai", false),
            ("2026-lny-eve", "2026-02-16T08:00:00Z", "Asia/Shanghai", false),
            ("2026-lny-day1", "2026-02-17T08:00:00Z", "Asia/Shanghai", false),
            ("2026-yushui", "2026-02-18T12:00:00Z", "Asia/Shanghai", false),
            ("2026-jingzhe", "2026-03-05T12:00:00Z", "Asia/Shanghai", false),
            ("2026-chunfen", "2026-03-20T12:00:00Z", "Asia/Shanghai", false),
            ("2026-qingming", "2026-04-05T08:00:00Z", "Asia/Shanghai", false),
            ("2026-guyu", "2026-04-20T08:00:00Z", "Asia/Shanghai", false),
            ("2026-lixia", "2026-05-05T12:00:00Z", "Asia/Shanghai", false),
            ("2026-xiazhi", "2026-06-21T08:00:00Z", "Asia/Shanghai", false),
            ("2026-qiufen", "2026-09-23T08:00:00Z", "Asia/Shanghai", false),
            ("2026-dongzhi", "2026-12-22T08:00:00Z", "Asia/Shanghai", false),
            ("2026-dec30", "2026-12-30T04:00:00Z", "Asia/Shanghai", false),
            ("2028-leap5-day1", "2028-06-23T04:00:00Z", "Asia/Shanghai", false),
            ("sf-local-vs-beijing-false", "2026-02-16T20:00:00Z", "America/Los_Angeles", false),
            ("sf-local-vs-beijing-true", "2026-02-16T20:00:00Z", "America/Los_Angeles", true),
        ]

        let lunisolarCases: [LunisolarCase] = luniInputs.map { id, isoStr, tzID, strictBJ in
            let d = Self.parseISO(isoStr)
            let tz = TimeZone(identifier: tzID)!
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = strictBJ ? LunisolarEngine.beijing : tz
            let c = cal.dateComponents([.year, .month, .day], from: d)
            let dayStart = cal.startOfDay(for: d)
            let dayEnd = cal.date(byAdding: .day, value: 1, to: dayStart)!
            let lunar = LunisolarEngine.lunarDate(year: c.year!, month: c.month!, day: c.day!)!
            let term = LunisolarEngine.solarTerm(dayStart: dayStart, dayEnd: dayEnd)!
            let pLny = LunisolarEngine.pillars(at: d, timeZone: cal.timeZone, lunarYear: lunar.year, boundary: .lunarNewYear)
            let pLic = LunisolarEngine.pillars(at: d, timeZone: cal.timeZone, lunarYear: lunar.year, boundary: .lichun)
            func fmtP(_ p: FourPillars) -> [String] {
                [CalendarNames.ganZhi(p.year), CalendarNames.ganZhi(p.month), CalendarNames.ganZhi(p.day), CalendarNames.ganZhi(p.hour)]
            }
            func mkPrint(_ lang: DialLanguage) -> PrintingOut {
                let pr = DialPrinting.make(for: d, timeZone: tz, language: lang, strictBeijingTime: strictBJ)!
                return PrintingOut(gregorian: pr.gregorian, leapPrefix: pr.leapPrefix, lunar: pr.lunar, solarTerm: pr.solarTerm)
            }
            return LunisolarCase(
                id: id, isoDate: isoStr, timeZoneID: tzID, strictBeijingTime: strictBJ,
                lunarYear: lunar.year, lunarMonth: lunar.month, lunarDay: lunar.day, isLeapMonth: lunar.isLeapMonth,
                solarTermIndex: term.index, solarTermEntryDay: term.isEntryDay,
                solarTermInstantISO: Self.iso(term.instant)!,
                pillarsLunarNewYear: fmtP(pLny), pillarsLichun: fmtP(pLic),
                printingEN: mkPrint(.english), printingHans: mkPrint(.simplifiedChinese), printingHant: mkPrint(.traditionalChinese)
            )
        }

        // 3. Keeper & WeatherFace boundary cases (14)
        let keeperInputs: [(String, Double?, Int?)] = [
            ("offline", nil, nil),
            ("extreme-cold-snow", -15.0, 75),
            ("snowman-boundary", -5.0, 71),
            ("parka-just-above", -4.9, 3),
            ("frost-band-below-zero", -0.1, 2),
            ("cool-band-at-zero", 0.0, 0),
            ("parka-upper-edge", 4.9, 45),
            ("bundled-at-5", 5.0, 61),
            ("content-at-13", 13.0, 95),
            ("mild-band-at-15", 15.0, 0),
            ("summer-at-22", 22.0, 0),
            ("sunglasses-clear-26", 26.0, 0),
            ("melting-at-30", 30.0, 1),
            ("hot-band-at-32", 32.0, 0),
        ]

        let keeperCases: [KeeperCase] = keeperInputs.map { id, feels, wmo in
            let cat = wmo.map { WeatherCategory(wmoCode: $0) }
            let outfit = KeeperOutfit(feelsLike: feels)
            let prop = KeeperProp(category: cat, temperature: feels)
            let band = ThermalBand(feelsLike: feels)
            let bandName: String = switch band {
            case .frost: "frost"
            case .cool: "cool"
            case .mild: "mild"
            case .warm: "warm"
            case .hot: "hot"
            case .neutral: "neutral"
            }
            return KeeperCase(
                id: id, feelsLike: feels, wmoCode: wmo,
                outfit: outfit.rawValue, prop: prop.rawValue, band: bandName,
                warmth: feels.map { Warmth.fraction($0) }, category: cat?.rawValue
            )
        }

        // 4. DialTheme solar-altitude & polarity cases (11)
        let themeInputs: [(String, Double, Bool, WeatherCategory?, Bool)] = [
            ("clear-day", 45, true, .clear, false),
            ("overcast-day", 30, false, .overcast, false),
            ("storm-day", 20, false, .storm, false),
            ("sunrise-golden", 4, true, .clear, false),
            ("sunset-golden", 4, false, .clear, false),
            ("civil-twilight-early", -1.5, false, .clear, false),
            ("civil-twilight-flip", -3.0, false, .clear, false),
            ("civil-twilight-late", -5.2, true, .clear, false),
            ("nautical-twilight", -9.0, false, .clear, false),
            ("deep-night", -28.0, false, .clear, false),
            ("always-dark-day", 45.0, true, .clear, true),
        ]

        let themeCases: [ThemeCase] = themeInputs.map { id, alt, rising, cat, alwaysDark in
            let t = DialTheme(altitude: alt, rising: rising, cooling: DialTheme.cooling(for: cat), alwaysDark: alwaysDark)
            return ThemeCase(
                id: id, altitude: alt, rising: rising, category: cat?.rawValue, alwaysDark: alwaysDark,
                darkness: t.darkness, lume: t.lume, isDark: t.isDark,
                plateTopHex: Self.hex(t, top: true), plateBottomHex: Self.hex(t, top: false)
            )
        }

        // 5. Atmospheric Profile cases (34): all 29 WMO codes + decade fallback, freezing rain, hail gate,
        // gusts, Magnus dew point, haze/dust + wet attenuation, daylight sunglasses gate, mask, severe hazard
        struct AtmInput {
            let id: String
            let wmo: Int
            let mm: Double
            let wind: Double
            let gust: Double?
            let cloud: Double
            let temp: Double
            let feels: Double
            let rh: Double
            let day: Bool
            let pm25: Double?
            let pm10: Double?
            let dust: Double?
            let aod: Double?
            init(_ id: String, wmo: Int, mm: Double = 0, wind: Double = 8, gust: Double? = nil,
                 cloud: Double = 10, temp: Double = 20, feels: Double = 20, rh: Double = 50,
                 day: Bool = true, pm25: Double? = nil, pm10: Double? = nil,
                 dust: Double? = nil, aod: Double? = nil) {
                self.id = id; self.wmo = wmo; self.mm = mm; self.wind = wind; self.gust = gust
                self.cloud = cloud; self.temp = temp; self.feels = feels; self.rh = rh; self.day = day
                self.pm25 = pm25; self.pm10 = pm10; self.dust = dust; self.aod = aod
            }
        }
        let atmInputs: [AtmInput] = [
            AtmInput("wmo-0-clear-day-warm", wmo: 0, temp: 26, feels: 27, day: true, pm25: 8, pm10: 14, dust: 2, aod: 0.1),
            AtmInput("wmo-0-clear-night-warm-no-sunglasses", wmo: 0, temp: 28, feels: 29, rh: 60, day: false, pm25: 8, pm10: 14, dust: 2, aod: 0.1),
            AtmInput("wmo-1-mainly-clear", wmo: 1, cloud: 15),
            AtmInput("wmo-2-partly-cloudy", wmo: 2, cloud: 45),
            AtmInput("wmo-3-overcast", wmo: 3, cloud: 95),
            AtmInput("wmo-45-fog", wmo: 45, cloud: 100, temp: 9, feels: 8, rh: 98),
            AtmInput("wmo-48-rime-fog", wmo: 48, cloud: 100, temp: -6, feels: -9, rh: 99, day: false),
            AtmInput("wmo-51-light-drizzle", wmo: 51, mm: 0.4, cloud: 90, rh: 92),
            AtmInput("wmo-53-mod-drizzle", wmo: 53, mm: 1.4, cloud: 92, rh: 94),
            AtmInput("wmo-55-dense-drizzle", wmo: 55, mm: 2.0, cloud: 95, rh: 95),
            AtmInput("wmo-56-freezing-drizzle-light", wmo: 56, mm: 0.5, cloud: 98, temp: -1, feels: -4, rh: 95),
            AtmInput("wmo-57-freezing-drizzle-dense", wmo: 57, mm: 1.8, cloud: 98, temp: -2, feels: -5, rh: 95),
            AtmInput("wmo-61-light-rain", wmo: 61, mm: 1.5, cloud: 95, rh: 90),
            AtmInput("wmo-63-moderate-rain", wmo: 63, mm: 4.5, cloud: 100, rh: 92),
            AtmInput("wmo-65-heavy-rain", wmo: 65, mm: 12.0, wind: 24, gust: 40, cloud: 100, rh: 96),
            AtmInput("wmo-66-freezing-rain-light", wmo: 66, mm: 1.5, cloud: 100, temp: -1, feels: -5, rh: 95),
            AtmInput("wmo-67-freezing-rain-heavy", wmo: 67, mm: 8.5, cloud: 100, temp: -2, feels: -6, rh: 96),
            AtmInput("wmo-71-light-snow", wmo: 71, mm: 0.4, cloud: 92, temp: -2, feels: -4, rh: 85),
            AtmInput("wmo-73-moderate-snow", wmo: 73, mm: 2.0, cloud: 96, temp: -4, feels: -8, rh: 88),
            AtmInput("wmo-75-blizzard", wmo: 75, mm: 4.5, wind: 45, gust: 70, cloud: 100, temp: -12, feels: -22, rh: 88),
            AtmInput("wmo-77-snow-grains-sleet", wmo: 77, mm: 1.0, cloud: 95, temp: -3, feels: -7, rh: 86),
            AtmInput("wmo-80-rain-shower-light", wmo: 80, mm: 1.2, cloud: 75),
            AtmInput("wmo-81-rain-shower-mod", wmo: 81, mm: 4.0, cloud: 85),
            AtmInput("wmo-82-rain-shower-violent", wmo: 82, mm: 15.0, wind: 35, gust: 56, cloud: 100),
            AtmInput("wmo-85-snow-shower-light", wmo: 85, mm: 0.6, cloud: 80, temp: -1, feels: -4),
            AtmInput("wmo-86-snow-shower-heavy", wmo: 86, mm: 3.5, cloud: 95, temp: -5, feels: -11),
            AtmInput("wmo-95-humid-storm", wmo: 95, mm: 6.0, wind: 22, gust: 44, cloud: 100, temp: 33, feels: 39, rh: 78),
            AtmInput("wmo-96-no-hail-below-threshold", wmo: 96, mm: 1.2, wind: 30, gust: 52, cloud: 100),
            AtmInput("wmo-96-light-hail-at-threshold", wmo: 96, mm: 3.0, wind: 30, gust: 52, cloud: 100),
            AtmInput("wmo-97-heavy-storm", wmo: 97, mm: 12.0, wind: 55, gust: 80, cloud: 100),
            AtmInput("wmo-99-heavy-hailstorm", wmo: 99, mm: 18.0, wind: 38, gust: 72, cloud: 100, temp: 24, feels: 25, rh: 88),
            AtmInput("decade-fallback-42-mist", wmo: 42, cloud: 80, rh: 90),
            AtmInput("aq-beijing-heavy-haze", wmo: 3, wind: 4, gust: 8, cloud: 70, temp: 2, feels: -1, rh: 70, pm25: 310, pm10: 342, dust: 20, aod: 0.28),
            AtmInput("aq-riyadh-sandstorm-clear-hot", wmo: 1, wind: 42, gust: 68, cloud: 20, temp: 31, feels: 30, rh: 12, pm25: 314, pm10: 2772, dust: 4619, aod: 0.91),
            AtmInput("aq-haze-wet-deposition-50pct", wmo: 63, mm: 4.5, wind: 12, gust: 20, cloud: 100, temp: 18, feels: 18, rh: 92, pm25: 90, pm10: 110, dust: 10, aod: 0.55),
        ]

        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        let atmosphericCases: [AtmosphericCase] = atmInputs.map { c in
            let hr = HourWeather(
                time: t0, weatherCode: c.wmo, temperature: c.temp, apparentTemperature: c.feels,
                precipitationProbability: c.mm > 0 ? 80 : 0, precipitation: c.mm, cloudCover: c.cloud,
                pressure: 1010, windSpeed: c.wind, windGusts: c.gust, uvIndex: c.day ? 4 : 0, humidity: c.rh
            )
            let aqHr: AirQualityHour? = (c.pm25 != nil || c.pm10 != nil || c.dust != nil || c.aod != nil)
                ? AirQualityHour(time: t0, pm25: c.pm25, pm10: c.pm10, dust: c.dust, aerosolOpticalDepth: c.aod)
                : nil
            let atm = AtmosphericProfile.derive(hour: hr, temperature: c.temp, airQualityHour: aqHr, airQualityAvailable: aqHr != nil)
            let cat = hr.category
            let prop = KeeperProp(category: cat, temperature: c.feels, isDaylight: c.day, atmosphere: atm)
            let aqTier: String? = switch atm.airQuality {
            case .haze(let t, _), .dust(let t, _, _, _): t.rawValue
            case .unknown, .clean: nil
            }
            return AtmosphericCase(
                id: c.id, wmoCode: c.wmo, precipitationMm: c.mm, windKmh: c.wind, gustKmh: c.gust,
                cloudCover: c.cloud, temperature: c.temp, feelsLike: c.feels, humidity: c.rh, isDaylight: c.day,
                pm25: c.pm25, pm10: c.pm10, dust: c.dust, aod: c.aod,
                category: cat.rawValue,
                precipPhase: atm.precipitation.phase.rawValue,
                precipIntensity: atm.precipitation.intensity.rawValue,
                windTier: atm.wind.tier.rawValue,
                cloudDensity: atm.cloudDensity.rawValue,
                fogKind: atm.fogKind.rawValue,
                mugginess: atm.mugginess.rawValue,
                dewPoint: ((atm.dewPoint ?? 0) * 1000).rounded() / 1000,
                airQualityKind: atm.airQuality.kindName,
                airQualityTier: aqTier,
                blowingDust: atm.airQuality.isBlowingDust,
                visualAttenuation: atm.airQuality.visualAttenuation,
                prop: prop.rawValue,
                wearsMask: atm.wearsMask,
                isSevereHazard: atm.isSevereHazard(category: cat)
            )
        }

        let fixture = GoldenFixture(
            schemaVersion: 2,
            ephemerisCases: ephemerisCases,
            lunisolarCases: lunisolarCases,
            keeperCases: keeperCases,
            themeCases: themeCases,
            atmosphericCases: atmosphericCases
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(fixture)

        // Resolve repo root from this test file path (.../app/Packages/ClockCore/Tests/DialKitTests/WebGoldenExportTests.swift)
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // DialKitTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // ClockCore
            .deletingLastPathComponent() // Packages
            .deletingLastPathComponent() // app
            .deletingLastPathComponent() // repo root
        let outDir = repoRoot.appendingPathComponent("web/fixtures", isDirectory: true)
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        let outFile = outDir.appendingPathComponent("clockcore-golden.json")
        try data.write(to: outFile, options: .atomic)
        #expect(FileManager.default.fileExists(atPath: outFile.path))
    }
}
