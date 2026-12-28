import Foundation
import Testing
@testable import ClockCore

@Suite("Lunisolar calendar")
struct LunisolarTests {
    @Test("Chinese New Year falls on 正月初一", arguments: [
        (2023, 1, 22), (2024, 2, 10), (2025, 1, 29), (2026, 2, 17), (2027, 2, 6), (2033, 1, 31),
    ])
    func newYear(_ y: Int, _ m: Int, _ d: Int) throws {
        let l = try #require(LunisolarEngine.lunarDate(year: y, month: m, day: d))
        #expect(l == LunarDate(year: y, month: 1, day: 1, isLeapMonth: false))
        let eve = try #require(LunisolarEngine.lunarDate(year: y, month: m, day: d - 1 == 0 ? 1 : d - 1))
        if d > 1 { #expect(eve.month == 12 && eve.year == y - 1) }
    }

    @Test("Leap months start where GB/T 33661 puts them", arguments: [
        (2020, 5, 23, 4), (2023, 3, 22, 2), (2025, 7, 25, 6), (2033, 12, 22, 11),
    ])
    func leapMonths(_ y: Int, _ m: Int, _ d: Int, _ month: Int) throws {
        let l = try #require(LunisolarEngine.lunarDate(year: y, month: m, day: d))
        #expect(l.month == month && l.day == 1 && l.isLeapMonth)
        let before = try #require(LunisolarEngine.lunarDate(year: y, month: m, day: d - 1))
        #expect(before.month == month && !before.isLeapMonth)
    }

    @Test("Festival anchors")
    func festivals() throws {
        // 腊八 2026-01-26, 冬月初一 2025-12-20, 中秋 2025, 端午 2025
        #expect(LunisolarEngine.lunarDate(year: 2026, month: 1, day: 26)
            == LunarDate(year: 2025, month: 12, day: 8, isLeapMonth: false))
        #expect(LunisolarEngine.lunarDate(year: 2025, month: 12, day: 20)
            == LunarDate(year: 2025, month: 11, day: 1, isLeapMonth: false))
        #expect(LunisolarEngine.lunarDate(year: 2025, month: 10, day: 6)
            == LunarDate(year: 2025, month: 8, day: 15, isLeapMonth: false))
        #expect(LunisolarEngine.lunarDate(year: 2025, month: 5, day: 31)
            == LunarDate(year: 2025, month: 5, day: 5, isLeapMonth: false))
    }

    @Test("Winter Solstice 2025 instant and entry day")
    func winterSolstice() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = LunisolarEngine.beijing
        let start = cal.date(from: DateComponents(year: 2025, month: 12, day: 21))!
        let end = cal.date(byAdding: .day, value: 1, to: start)!
        let term = try #require(LunisolarEngine.solarTerm(dayStart: start, dayEnd: end))
        #expect(term.index == 21)
        #expect(term.isEntryDay)
        // 2025-12-21 15:03 UTC (23:03 Beijing), within a minute
        let expected = Date(timeIntervalSince1970: 1_766_329_380)
        #expect(abs(term.instant.timeIntervalSince(expected)) < 90)

        let next = cal.date(byAdding: .day, value: 1, to: end)!
        let after = try #require(LunisolarEngine.solarTerm(dayStart: end, dayEnd: next))
        #expect(after.index == 21 && !after.isEntryDay)
    }

    @Test("Day pillar anchors")
    func dayPillar() {
        let utc = TimeZone(identifier: "UTC")!
        func day(_ y: Int, _ m: Int, _ d: Int) -> Sexagenary {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = utc
            let date = cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
            return LunisolarEngine.pillars(at: date, timeZone: utc, lunarYear: y, boundary: .lunarNewYear).day
        }
        #expect(day(1949, 10, 1) == Sexagenary(stem: 0, branch: 0)) // 甲子
        #expect(day(2000, 1, 1) == Sexagenary(stem: 4, branch: 6))  // 戊午
    }

    @Test("Year pillar switches at Lunar New Year by default and at Lichun on request")
    func yearBoundary() throws {
        let bj = LunisolarEngine.beijing
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = bj
        // 2026-02-10: after 立春 (Feb 4) but before New Year (Feb 17)
        let date = cal.date(from: DateComponents(year: 2026, month: 2, day: 10, hour: 12))!
        let lunar = try #require(LunisolarEngine.lunarDate(year: 2026, month: 2, day: 10))
        #expect(lunar.year == 2025)
        let byNewYear = LunisolarEngine.pillars(at: date, timeZone: bj, lunarYear: lunar.year, boundary: .lunarNewYear)
        let byLichun = LunisolarEngine.pillars(at: date, timeZone: bj, lunarYear: lunar.year, boundary: .lichun)
        #expect(CalendarNames.ganZhi(byNewYear.year) == "乙巳")
        #expect(CalendarNames.ganZhi(byLichun.year) == "丙午")
        #expect(CalendarNames.ganZhi(byLichun.month) == "庚寅") // first month of a 丙 year
    }

    @Test("Dial printing in three languages")
    func printing() throws {
        let bj = LunisolarEngine.beijing
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = bj
        let date = cal.date(from: DateComponents(year: 2025, month: 7, day: 25, hour: 9))!
        let hans = try #require(DialPrinting.make(for: date, timeZone: bj, language: .simplifiedChinese))
        #expect(hans.gregorian == "周五 · 7月25日")
        #expect(hans.leapPrefix == "闰" && hans.lunar == "六月初一")
        let hant = try #require(DialPrinting.make(for: date, timeZone: bj, language: .traditionalChinese))
        #expect(hant.gregorian == "週五 · 7月25日" && hant.leapPrefix == "閏")
        let en = try #require(DialPrinting.make(for: date, timeZone: bj, language: .english))
        #expect(en.gregorian == "FRI · JUL 25" && en.leapPrefix == "Leap " && en.lunar == "6th Mo · 1")
        // 大暑 2025 began on July 22, so it isn't printed on July 25.
        #expect(hans.solarTerm == nil && en.solarTerm == nil)
    }

    @Test("A Solar Term is printed on the day it begins and on no other day")
    func termOnlyOnEntryDay() throws {
        let bj = LunisolarEngine.beijing
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = bj
        func term(_ m: Int, _ d: Int, _ y: Int = 2026) -> String? {
            DialPrinting.make(for: cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!,
                              timeZone: bj, language: .simplifiedChinese)?.solarTerm
        }
        // 冬至 2026 began on December 22 (Beijing); 小寒 2027 begins on January 5.
        #expect(term(12, 22) == "冬至")
        for d in [21, 23, 28, 31] { #expect(term(12, d) == nil, "Dec \(d)") }
        #expect(term(1, 5, 2027) == "小寒")
        #expect(term(1, 4, 2027) == nil)
        // Every civil day of a year shows at most one term, and exactly 24 days show one.
        let days = (0..<365).compactMap { i -> String? in
            let date = cal.date(byAdding: .day, value: i, to: cal.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: 12))!)!
            return DialPrinting.make(for: date, timeZone: bj, language: .simplifiedChinese)?.solarTerm
        }
        #expect(days.count == 24)
        #expect(Set(days).count == 24)
    }
}

@Suite("Sky")
struct SkyTests {
    @Test("Noon sun is high and midnight sun is low in Beijing")
    func sunAltitude() {
        let beijing = Observer(latitude: 39.9, longitude: 116.4)
        let noon = Date(timeIntervalSince1970: 1_750_478_400) // 2025-06-21 04:00 UTC = 12:00 local
        let midnight = noon.addingTimeInterval(12 * 3600)
        let day = EphemerisEngine.sky(at: noon, observer: beijing)
        #expect(day.sunAltitude > 70 && day.sunAltitude < 74)
        #expect(abs(day.sunHourAngle) < 0.5)
        #expect(EphemerisEngine.sky(at: midnight, observer: beijing).sunAltitude < -20)
    }

    @Test("Polar night has no sunrise")
    func polarNight() {
        let svalbard = Observer(latitude: 78.2, longitude: 15.6)
        let start = Date(timeIntervalSince1970: 1_766_275_200) // 2025-12-21 00:00 UTC
        let e = EphemerisEngine.day(startingAt: start, observer: svalbard)
        #expect(e.sunrise == nil && e.sunset == nil)
    }
}

@Suite("Weather")
struct WeatherTests {
    @Test("WMO codes map to the seven categories", arguments: [
        (0, WeatherCategory.clear), (1, .clear), (2, .partlyCloudy), (3, .overcast), (45, .mist),
        (55, .rain), (66, .snow), (73, .snow), (82, .rain), (86, .snow), (95, .storm), (99, .storm),
    ])
    func wmo(_ code: Int, _ category: WeatherCategory) {
        #expect(WeatherCategory(wmoCode: code) == category)
    }

    @Test("Keeper outfit boundaries follow feels-like", arguments: [
        (-10.0, KeeperOutfit.snowman), (-5.0, .snowman), (-4.9, .parka), (4.9, .parka), (5.0, .bundled),
        (12.9, .bundled), (13.0, .content), (21.9, .content), (22.0, .summer), (29.9, .summer), (30.0, .melting),
    ])
    func outfits(_ t: Double, _ outfit: KeeperOutfit) {
        #expect(KeeperOutfit(feelsLike: t) == outfit)
    }

    @Test("Wind chill dresses the Keeper: 5° air feeling like 1° means the parka")
    func dressesForFeelsLike() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let hour = HourWeather(time: start, weatherCode: 0, temperature: 5, apparentTemperature: 1,
                               precipitationProbability: 0, precipitation: 0, cloudCover: 0, pressure: 1029,
                               windSpeed: 7, uvIndex: 2, humidity: 53)
        let face = WeatherFace(snapshot: WeatherSnapshot(latitude: 31, longitude: 121, fetchedAt: start, hours: [hour]),
                               at: start.addingTimeInterval(600), now: start.addingTimeInterval(600))
        #expect(face.outfit == .parka)
        #expect(face.temperature == 5)
        #expect(face.band == .cool)
    }

    @Test("Sunglasses only when clear and above 25°C")
    func sunglasses() {
        #expect(KeeperProp(category: .clear, temperature: 25.5) == .sunglasses)
        #expect(KeeperProp(category: .clear, temperature: 25) == .none)
        #expect(KeeperProp(category: .partlyCloudy, temperature: 35) == .none)
        #expect(KeeperProp(category: .storm, temperature: 20).isStartled)
    }

    static func snapshot(fetchedAt: Date, hours: [(Double, Int, Double, Double)]) -> WeatherSnapshot {
        WeatherSnapshot(latitude: 0, longitude: 0, fetchedAt: fetchedAt, hours: hours.map { offset, code, temp, pop in
            HourWeather(time: fetchedAt.addingTimeInterval(offset * 3600), weatherCode: code, temperature: temp,
                        apparentTemperature: temp, precipitationProbability: pop, precipitation: 0, cloudCover: 0,
                        pressure: 1013, windSpeed: 0, uvIndex: 0, humidity: 50)
        })
    }

    @Test("Freshness tiers and offline face")
    func freshness() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        let s = Self.snapshot(fetchedAt: t0, hours: (0..<24).map { (Double($0), 61, 10, 80) })
        func at(_ h: Double) -> Date { t0.addingTimeInterval(h * 3600) }
        #expect(s.freshness(at: at(1), now: at(1)) == .fresh)
        #expect(s.freshness(at: at(5), now: at(5)) == .aging)
        #expect(s.freshness(at: at(13), now: at(13)) == .unavailable)
        #expect(s.freshness(at: at(30), now: at(0)) == .unavailable) // past the last hour
        #expect(WeatherFace(snapshot: s, at: at(13), now: at(13)) == .offline)
        // Scrubbing ahead through a fresh forecast keeps it fresh: age is judged at the real time.
        #expect(s.freshness(at: at(13), now: at(0.5)) == .fresh)
        let face = WeatherFace(snapshot: s, at: at(0.5), now: at(0.5))
        #expect(face.prop == .umbrella && face.outfit == .bundled && face.desaturation == 0)
    }

    @Test("Forecast ring marks only ≥30% hours within +11h")
    func forecastRing() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        let s = Self.snapshot(fetchedAt: t0, hours: [
            (0, 0, 20, 0), (1, 0, 20, 29), (2, 61, 20, 30), (3, 71, 0, 90), (12, 61, 20, 100),
        ] + (4...11).map { (Double($0), 0, 20, 0) })
        let marks = s.forecastMarks(at: t0.addingTimeInterval(60))
        #expect(marks.map(\.hoursAhead) == [2, 3])
        #expect(marks.map(\.isSnow) == [false, true])
    }

    @Test("Open-Meteo decode drops hours with missing code or temperature")
    func decode() throws {
        let json = """
        {"latitude":39.9,"longitude":116.4,"hourly":{"time":[1800000000,1800003600,1800007200],
        "weather_code":[0,null,61],"temperature_2m":[5.5,6,null],"apparent_temperature":[3,4,5],
        "precipitation_probability":[0,10,null],"precipitation":[0,0,0],"cloud_cover":[0,0,0],
        "pressure_msl":[1020,1019,1018],"wind_speed_10m":[1,2,3],"uv_index":[0,0,0],"relative_humidity_2m":[40,41,42]}}
        """
        let s = try OpenMeteoProvider.decode(Data(json.utf8), fetchedAt: Date())
        #expect(s.hours.count == 1)
        #expect(s.hours[0].temperature == 5.5 && s.hours[0].category == .clear)
        #expect(throws: WeatherError.malformed) { try OpenMeteoProvider.decode(Data("{}".utf8), fetchedAt: Date()) }
    }

    @Test("Request uses the commercial host only with a key")
    func endpoint() {
        let free = OpenMeteoProvider(apiKey: nil).request(latitude: 39.9, longitude: 116.4).url!
        let paid = OpenMeteoProvider(apiKey: "k").request(latitude: 39.9, longitude: 116.4).url!
        #expect(free.host == "api.open-meteo.com" && !free.query!.contains("apikey"))
        #expect(paid.host == "customer-api.open-meteo.com" && paid.query!.contains("apikey=k"))
        #expect(free.query!.contains("past_hours=24") && free.query!.contains("forecast_hours=72"))
    }

    static func store() -> SharedStore {
        let name = "test.\(UUID().uuidString)"
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return SharedStore(defaults: UserDefaults(suiteName: name)!, directory: dir)
    }

    @Test("Per-device cap allows 36 calls a day and resets the next day")
    func quota() {
        let s = Self.store()
        let day1 = Date(timeIntervalSince1970: 1_800_000_000)
        #expect((0..<36).allSatisfy { _ in s.claimCall(now: day1) })
        #expect(!s.claimCall(now: day1))
        #expect(s.claimCall(now: day1.addingTimeInterval(86_400)))
    }

    actor CountingProvider: WeatherDataProvider {
        var calls = 0
        var result: Result<WeatherSnapshot, WeatherError>
        init(_ result: Result<WeatherSnapshot, WeatherError>) { self.result = result }
        func forecast(latitude: Double, longitude: Double) async throws -> WeatherSnapshot {
            calls += 1
            return try result.get()
        }
        func archive(latitude: Double, longitude: Double, start: Date, end: Date) async throws -> WeatherSnapshot {
            calls += 1
            return try result.get()
        }
    }

    @Test("The archive is cached apart from the forecast and refetched weekly")
    func archiveCache() async {
        let s = Self.store()
        s.hasObservatoryPass = true
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        let forecast = Self.snapshot(fetchedAt: t0, hours: [(0, 0, 5, 0)])
        let archive = Self.snapshot(fetchedAt: t0, hours: [(-24 * 180, 0, 34, 0)])
        s.save(forecast, for: LocationKey(latitude: 1, longitude: 1))
        let p = CountingProvider(.success(archive))
        let service = WeatherService(store: s, provider: p)
        #expect(await service.archive(latitude: 1, longitude: 1, now: t0) == archive)
        #expect(await service.archive(latitude: 1, longitude: 1, now: t0.addingTimeInterval(6 * 86_400)) == archive)
        #expect(await p.calls == 1)
        // The forecast cache is untouched.
        #expect(s.snapshot(for: LocationKey(latitude: 1, longitude: 1)) == forecast)
        _ = await service.archive(latitude: 1, longitude: 1, now: t0.addingTimeInterval(8 * 86_400))
        #expect(await p.calls == 2)
    }

    @Test("Past the forecast, the dial reads recorded weather for that date, stepping back a year")
    func recordedWeather() throws {
        let now = Date(timeIntervalSince1970: 1_798_450_200) // 2026-12-28
        let forecast = Self.snapshot(fetchedAt: now, hours: (0..<72).map { (Double($0), 0, 5, 0) })
        // Last July: 34°, feeling like 40°.
        let julyLastYear = Date(timeIntervalSince1970: 1_784_000_000) // 2026-07-14
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let archive = WeatherSnapshot(latitude: 0, longitude: 0, fetchedAt: now, hours: [
            HourWeather(time: julyLastYear, weatherCode: 0, temperature: 34, apparentTemperature: 40,
                        precipitationProbability: 0, precipitation: 0, cloudCover: 0, pressure: 1005,
                        windSpeed: 3, uvIndex: 0, humidity: 70),
        ])
        // Inside the forecast window the forecast wins.
        let soon = now.addingTimeInterval(3600)
        #expect(WeatherReading.resolve(forecast: forecast, archive: archive, at: soon)?.source == .forecast)

        // Scrubbed to 14 July 2027: the archive's 14 July 2026, same hour.
        let july = try #require(utc.date(byAdding: .year, value: 1, to: julyLastYear)).addingTimeInterval(600)
        let reading = try #require(WeatherReading.resolve(forecast: forecast, archive: archive, at: july))
        #expect(reading.source == .recorded(yearsBack: 1))
        #expect(reading.hour.temperature == 34)
        let face = WeatherFace(snapshot: forecast, archive: archive, at: july, now: now)
        #expect(face.outfit == .melting)
        #expect(face.freshness == .recorded)
        #expect(face.forecast.isEmpty)
        #expect(face.warmth! > 0.9)

        // A past date inside the archive reads its own day.
        let past = julyLastYear.addingTimeInterval(600)
        #expect(WeatherReading.resolve(forecast: forecast, archive: archive, at: past)?.source == .recorded(yearsBack: 0))
        // No archive: past the forecast the Keeper stays gray.
        #expect(WeatherFace(snapshot: forecast, at: july, now: now) == .offline)
    }

    @Test("No Pass means no network call")
    func passGate() async {
        let s = Self.store()
        let p = CountingProvider(.failure(.malformed))
        #expect(await WeatherService(store: s, provider: p).snapshot(latitude: 1, longitude: 1, maxAge: 0) == nil)
        #expect(await p.calls == 0)
    }

    @Test("Fresh cache is reused; 503 serves the stale cache and backs off")
    func cacheAndBackoff() async {
        let s = Self.store()
        s.hasObservatoryPass = true
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        let snap = Self.snapshot(fetchedAt: t0, hours: [(0, 0, 20, 0)])
        s.save(snap, for: LocationKey(latitude: 1, longitude: 1))

        let ok = CountingProvider(.success(snap))
        #expect(await WeatherService(store: s, provider: ok).snapshot(latitude: 1, longitude: 1, maxAge: 1800,
                                                                      now: t0.addingTimeInterval(600)) == snap)
        #expect(await ok.calls == 0)

        let down = CountingProvider(.failure(.http(503)))
        let later = t0.addingTimeInterval(3600)
        let service = WeatherService(store: s, provider: down)
        #expect(await service.snapshot(latitude: 1, longitude: 1, maxAge: 1800, now: later) == snap)
        #expect(await service.snapshot(latitude: 1, longitude: 1, maxAge: 1800, now: later.addingTimeInterval(10)) == snap)
        #expect(await down.calls == 1)
        #expect(s.backoffUntil() > later.addingTimeInterval(40))
    }

    @Test("Location key rounds to 0.02°")
    func locationKey() {
        #expect(LocationKey(latitude: 39.909, longitude: 116.397) == LocationKey(latitude: 39.905, longitude: 116.403))
        #expect(LocationKey(latitude: 39.909, longitude: 116.397).storageName == "wx_39.90_116.40")
        #expect(LocationKey(latitude: 39.911, longitude: 116.397).storageName == "wx_39.92_116.40")
    }
}

@Suite("Settings")
struct SettingsTests {
    @Test("Settings saved before hand styles existed still decode, defaulting to Observatory")
    func oldSettingsDecode() throws {
        let old = #"{"language":"zh-Hant","alwaysDark":true,"strictBeijingTime":false,"lichunYearBoundary":true,"keepAwakeWhileCharging":false}"#
        let s = try JSONDecoder().decode(SharedPlaces.Settings.self, from: Data(old.utf8))
        #expect(s.language == .traditionalChinese && s.alwaysDark && s.lichunYearBoundary)
        #expect(s.keepAwake == .never) // legacy keepAwakeWhileCharging: false
        #expect(s.handStyle == .observatory)
        let charging = try JSONDecoder().decode(SharedPlaces.Settings.self,
                                                from: Data(#"{"keepAwakeWhileCharging":true}"#.utf8))
        #expect(charging.keepAwake == .whileCharging)
        var round = s
        round.handStyle = .inkBrush
        round.keepAwake = .always
        let back = try JSONDecoder().decode(SharedPlaces.Settings.self, from: JSONEncoder().encode(round))
        #expect(back.handStyle == .inkBrush && back.keepAwake == .always)
    }

    @Test("Keep-awake modes", arguments: [
        // mode, active, charging, battery, holds screen
        (KeepAwake.never, true, true, Float(1), false),
        (.whileCharging, true, true, 0.5, true),
        (.whileCharging, true, false, 0.9, false),
        (.always, true, false, 0.9, true),
        (.always, true, false, 0.15, true),
        (.always, true, false, 0.14, false), // low battery releases the screen
        (.always, true, true, 0.05, true),   // plugged in: low charge doesn't matter
        (.always, true, false, -1, true),    // level unknown (simulator)
        (.always, false, true, 1, false),    // app in background never holds it
    ])
    func keepAwake(_ mode: KeepAwake, _ active: Bool, _ charging: Bool, _ level: Float, _ expected: Bool) {
        #expect(mode.holdsScreen(active: active, charging: charging, batteryLevel: level) == expected)
    }

    @Test("Always-on throttles only on battery")
    func throttle() {
        #expect(KeepAwake.always.throttles(charging: false))
        #expect(!KeepAwake.always.throttles(charging: true))
        #expect(!KeepAwake.whileCharging.throttles(charging: false))
    }
}
