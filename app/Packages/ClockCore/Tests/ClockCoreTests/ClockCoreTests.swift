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
    @Test("WMO codes (29 codes + decade fallback) map to the seven categories", arguments: [
        (0, WeatherCategory.clear), (1, .clear), (2, .partlyCloudy), (3, .overcast),
        (45, .mist), (48, .mist), (42, .mist),
        (51, .rain), (55, .rain), (56, .rain), (57, .rain),
        (61, .rain), (65, .rain), (66, .rain), (67, .rain), (82, .rain),
        (71, .snow), (73, .snow), (77, .snow), (86, .snow),
        (95, .storm), (96, .storm), (97, .storm), (99, .storm), (98, .storm),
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

    @Test("Open-Meteo decode carries forward null weather_code and drops hours missing temperature")
    func decode() throws {
        let json = """
        {"latitude":39.9,"longitude":116.4,"hourly":{"time":[1800000000,1800003600,1800007200],
        "weather_code":[61,null,61],"temperature_2m":[5.5,6,null],"apparent_temperature":[3,4,5],
        "precipitation_probability":[0,10,null],"precipitation":[0,0,0],"cloud_cover":[0,0,0],
        "pressure_msl":[1020,1019,1018],"wind_speed_10m":[1,2,3],"wind_gusts_10m":[5,12,20],
        "uv_index":[0,0,0],"relative_humidity_2m":[40,41,42]}}
        """
        let s = try OpenMeteoProvider.decode(Data(json.utf8), fetchedAt: Date())
        #expect(s.hours.count == 2)
        #expect(s.hours[0].temperature == 5.5 && s.hours[0].category == .rain && s.hours[0].windGusts == 5)
        #expect(s.hours[1].temperature == 6 && s.hours[1].weatherCode == 61 && s.hours[1].windGusts == 12)
        #expect(throws: WeatherError.malformed) { try OpenMeteoProvider.decode(Data("{}".utf8), fetchedAt: Date()) }
    }

    @Test("Request uses commercial hosts only with a key and requests 9h + 2 m15 + 6 AQ vars")
    func endpoint() {
        let free = OpenMeteoProvider(apiKey: nil).request(latitude: 39.9, longitude: 116.4).url!
        let paid = OpenMeteoProvider(apiKey: "k").request(latitude: 39.9, longitude: 116.4).url!
        #expect(free.host == "api.open-meteo.com" && !free.query!.contains("apikey"))
        #expect(paid.host == "customer-api.open-meteo.com" && paid.query!.contains("apikey=k"))
        #expect(OpenMeteoProvider.hourlyVariables.count == 9)
        #expect(OpenMeteoProvider.hourlyVariables.contains("wind_gusts_10m"))
        #expect(OpenMeteoProvider.minutely15Variables.count == 2)
        #expect(OpenMeteoProvider.airQualityVariables.count == 6)
        let q = free.query!
        #expect(q.contains("past_hours=24") && q.contains("forecast_hours=72"))
        #expect(q.contains("past_minutely_15=100") && q.contains("forecast_minutely_15=288"))
        #expect(q.contains("minutely_15=temperature_2m,apparent_temperature"))
        #expect(!q.contains("current="))
        let freeAQ = OpenMeteoProvider(apiKey: nil).airQualityRequest(latitude: 39.92, longitude: 116.41).url!
        let paidAQ = OpenMeteoProvider(apiKey: "k").airQualityRequest(latitude: 39.92, longitude: 116.41).url!
        #expect(freeAQ.host == "air-quality-api.open-meteo.com")
        #expect(paidAQ.host == "customer-air-quality-api.open-meteo.com" && paidAQ.query!.contains("apikey=k"))
    }

    @Test("AtmosphericProfile classifies precipitation, wind, mugginess, AQ haze/dust, wet attenuation, and daylight props")
    func atmosphericProfileAndProps() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)

        // Freezing rain (66): category .rain, phase .freezingRain, Forecast Ring keeps ice mark
        let frHour = HourWeather(time: t0, weatherCode: 66, temperature: -1, apparentTemperature: -5,
                                 precipitationProbability: 80, precipitation: 3.0, cloudCover: 100,
                                 pressure: 1008, windSpeed: 14, windGusts: 24, uvIndex: 0, humidity: 95)
        let frProfile = AtmosphericProfile.derive(hour: frHour)
        #expect(frHour.category == .rain)
        #expect(frProfile.precipitation.phase == .freezingRain)
        #expect(frProfile.precipitation.intensity == .moderate)
        let frSnap = WeatherSnapshot(latitude: 0, longitude: 0, fetchedAt: t0, hours: [
            HourWeather(time: t0, weatherCode: 0, temperature: 0, apparentTemperature: 0,
                        precipitationProbability: 0, precipitation: 0, cloudCover: 0,
                        pressure: 1010, windSpeed: 5, uvIndex: 0, humidity: 50),
            HourWeather(time: t0.addingTimeInterval(3600), weatherCode: 66, temperature: -1, apparentTemperature: -5,
                        precipitationProbability: 80, precipitation: 3.0, cloudCover: 100,
                        pressure: 1008, windSpeed: 14, uvIndex: 0, humidity: 95),
        ])
        #expect(frSnap.forecastMarks(at: t0.addingTimeInterval(60)).first?.isSnow == true)

        // WMO 96 hail gate (< 2.5 mm/h -> rain.heavy, >= 2.5 mm/h -> hail.light); 99 -> hail.heavy
        #expect(PrecipitationState.resolve(wmoCode: 96, precipitation: 1.0) == PrecipitationState(phase: .rain, intensity: .heavy))
        #expect(PrecipitationState.resolve(wmoCode: 96, precipitation: 3.0) == PrecipitationState(phase: .hail, intensity: .light))
        #expect(PrecipitationState.resolve(wmoCode: 99, precipitation: 0.5) == PrecipitationState(phase: .hail, intensity: .heavy))

        // Hail prop -> .hailShield; clear warm night -> NO sunglasses
        let hailProfile = AtmosphericProfile(precipitation: .init(phase: .hail, intensity: .heavy))
        #expect(KeeperProp(category: .storm, temperature: 24, isDaylight: true, atmosphere: hailProfile) == .hailShield)
        #expect(KeeperProp(category: .clear, temperature: 28, isDaylight: true) == .sunglasses)
        #expect(KeeperProp(category: .clear, temperature: 28, isDaylight: false) == .none)

        // Rain with gale gust >= 50 km/h blows umbrella inside-out
        let gustyRain = AtmosphericProfile(precipitation: .init(phase: .rain, intensity: .moderate),
                                           wind: WindState(speedKmh: 35, gustKmh: 55))
        #expect(KeeperProp(category: .rain, temperature: 18, isDaylight: true, atmosphere: gustyRain) == .umbrellaInsideOut)

        // Sandstorm dust vs haze + 50% wet-deposition attenuation when precip >= 2.5 mm/h
        let dryDust = AirQualityState.classify(
            hour: AirQualityHour(time: t0, pm25: 180, pm10: 1200, dust: 1500, aerosolOpticalDepth: 0.9),
            windKmh: 42, gustKmh: 65, precipitationMm: 0
        )
        #expect(dryDust == .dust(tier: .heavy, blowing: true, hazeUnder: .heavy, visualAttenuation: 1.0))
        #expect(dryDust.wearsMask)
        #expect(KeeperProp(category: .clear, temperature: 30, isDaylight: true,
                           atmosphere: AtmosphericProfile(airQuality: dryDust)) == .none)

        let wetHaze = AirQualityState.classify(
            hour: AirQualityHour(time: t0, pm25: 90, pm10: 110, dust: 10, aerosolOpticalDepth: 0.5),
            windKmh: 10, gustKmh: 18, precipitationMm: 4.0
        )
        #expect(wetHaze == .haze(tier: .moderate, visualAttenuation: 0.5))

        // Magnus dew-point mugginess (33°C @ 78% RH -> ~28.6°C dew point -> oppressive)
        let dp = Mugginess.dewPointCelsius(temperature: 33, relativeHumidity: 78)
        #expect(dp > 27 && dp < 30)
        #expect(Mugginess(dewPointCelsius: dp) == .oppressive)
    }

    @Test("Air Quality decode preserves nulls and returns nil on all-null pre-2022 responses")
    func airQualityDecode() throws {
        let allNull = """
        {"latitude":39.9,"longitude":116.4,"hourly":{"time":[1600000000,1600003600],
        "pm2_5":[null,null],"pm10":[null,null],"dust":[null,null],"aerosol_optical_depth":[null,null]}}
        """
        #expect(try OpenMeteoProvider.decodeAirQuality(Data(allNull.utf8), fetchedAt: Date()) == nil)

        let partial = """
        {"latitude":39.9,"longitude":116.4,"hourly":{"time":[1800000000,1800003600],
        "pm2_5":[null,82.5],"pm10":[null,105.0],"dust":[null,12.0],"aerosol_optical_depth":[null,0.55],
        "us_aqi":[null,165],"european_aqi":[null,92]}}
        """
        let decoded = try OpenMeteoProvider.decodeAirQuality(Data(partial.utf8), fetchedAt: Date())
        let aq = try #require(decoded)
        #expect(aq.hours.count == 2)
        #expect(aq.hours[0].pm25 == nil && !aq.hours[0].hasAnyReading)
        #expect(aq.hours[1].pm25 == 82.5 && aq.hours[1].usAQI == 165)
    }

    @Test("Open-Meteo 8h + 2 m15 split aligns full-hour temperatures and retains quarterHours + elevation")
    func decodeSplitMinutely15() throws {
        let json = """
        {"latitude":31.23,"longitude":121.47,"elevation":14.5,
        "minutely_15":{"time":[1800000000,1800000900,1800001800,1800002700,1800003600],
        "temperature_2m":[19.6,19.3,18.9,18.4,18.0],"apparent_temperature":[18.1,17.8,17.2,16.5,16.0]},
        "hourly":{"time":[1800000000,1800003600],
        "weather_code":[2,61],"precipitation_probability":[10,80],"precipitation":[0,1.2],
        "cloud_cover":[40,90],"pressure_msl":[1015,1012],"wind_speed_10m":[11,22],
        "uv_index":[3,1],"relative_humidity_2m":[54,82]}}
        """
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        let s = try OpenMeteoProvider.decode(Data(json.utf8), fetchedAt: t0)
        #expect(s.elevation == 14.5)
        #expect(s.quarterHours?.count == 5)
        #expect(s.hours.count == 2)
        #expect(s.hours[0].temperature == 19.6 && s.hours[0].apparentTemperature == 18.1)
        #expect(s.hours[1].temperature == 18.0 && s.hours[1].category == .rain)

        // 14:15:30 resolves to the 14:15 quarter-hour slot (floor-step, no linear interpolation).
        let at1415 = t0.addingTimeInterval(15 * 60 + 30)
        let reading = try #require(WeatherReading.resolve(forecast: s, archive: nil, at: at1415))
        #expect(reading.isQuarterHour)
        #expect(reading.temperature == 19.3 && reading.apparentTemperature == 17.8)
        #expect(reading.thermalTime == t0.addingTimeInterval(900))

        // WeatherFace dresses and reports from the 15-minute slot.
        let face = WeatherFace(snapshot: s, at: at1415, now: at1415)
        #expect(face.temperature == 19.3 && face.feelsLike == 17.8)
        #expect(face.thermalArc.count == 1 && face.thermalArc[0].hoursAhead == 1)

        // dayRange brackets the live 15-minute temperature even if intrahour dips below full-hour values.
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let range = try #require(s.dayRange(at: at1415, calendar: utc))
        #expect(range.contains(reading.temperature))
    }

    @Test("ThermalArc marks cover +1h..+11h for forecast and clear in archive or offline")
    func thermalArcMarks() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        let s = Self.snapshot(fetchedAt: t0, hours: [
            (0, 0, 20, 0), (1, 0, 26, 0), (2, 0, 33, 0), (3, 0, 14, 0), (4, 0, -2, 0),
        ] + (5...12).map { (Double($0), 0, 18, 0) })
        let marks = s.thermalMarks(at: t0.addingTimeInterval(60))
        #expect(marks.count == 11)
        #expect(marks.prefix(4).map(\.band) == [.warm, .hot, .cool, .frost])
        let face = WeatherFace(snapshot: s, at: t0.addingTimeInterval(60), now: t0.addingTimeInterval(60))
        #expect(face.thermalArc.count == 11)
        #expect(WeatherFace.offline.thermalArc.isEmpty)
        let upcoming = s.upcomingHours(from: t0.addingTimeInterval(600), count: 6)
        #expect(upcoming.count == 6 && upcoming[0].time == t0)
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
        var aqCalls = 0
        var result: Result<WeatherSnapshot, WeatherError>
        var aqResult: Result<AirQualitySnapshot?, WeatherError>
        init(_ result: Result<WeatherSnapshot, WeatherError>,
             aqResult: Result<AirQualitySnapshot?, WeatherError> = .success(nil)) {
            self.result = result
            self.aqResult = aqResult
        }
        func forecast(latitude: Double, longitude: Double) async throws -> WeatherSnapshot {
            calls += 1
            return try result.get()
        }
        func archive(latitude: Double, longitude: Double, start: Date, end: Date) async throws -> WeatherSnapshot {
            calls += 1
            return try result.get()
        }
        func airQuality(latitude: Double, longitude: Double) async throws -> AirQualitySnapshot? {
            aqCalls += 1
            return try aqResult.get()
        }
        func airQualityArchive(latitude: Double, longitude: Double, start: Date, end: Date) async throws -> AirQualitySnapshot? {
            aqCalls += 1
            return try aqResult.get()
        }
    }

    @Test("Air Quality sub-cap, isolated 429 backoff, and Almanac Scrub window date gate never block Forecast")
    func airQualityQuotaAndBackoffIsolation() async {
        let s = Self.store()
        s.hasObservatoryPass = true
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        let wx = Self.snapshot(fetchedAt: t0, hours: [(0, 0, 20, 0)])
        let aqSnap = AirQualitySnapshot(latitude: 39.9, longitude: 116.4, fetchedAt: t0, hours: [
            AirQualityHour(time: t0, pm25: 90, pm10: 120, dust: 15, aerosolOpticalDepth: 0.65),
        ])

        // 1. AQ 429 backs off AQ only; Forecast still succeeds cleanly!
        let aqFailing = CountingProvider(.success(wx), aqResult: .failure(.http(429)))
        let svc = WeatherService(store: s, provider: aqFailing)
        #expect(await svc.airQuality(latitude: 39.9, longitude: 116.4, now: t0) == nil)
        #expect(s.airQualityBackoffUntil() > t0.addingTimeInterval(40))
        #expect(s.backoffUntil() <= t0)
        #expect(await svc.snapshot(latitude: 39.9, longitude: 116.4, maxAge: 0, now: t0) == wx)
        #expect(await aqFailing.calls == 1)

        // 2. AQ daily sub-cap caps at 8/day while Forecast still has remaining calls inside 36/day
        let s2 = Self.store()
        for _ in 0..<SharedStore.airQualityDailySubCap {
            #expect(s2.claimAirQualityCall(now: t0, subCap: SharedStore.airQualityDailySubCap, totalCap: SharedStore.dailyCallCap))
        }
        #expect(!s2.claimAirQualityCall(now: t0, subCap: SharedStore.airQualityDailySubCap, totalCap: SharedStore.dailyCallCap))
        #expect(s2.claimCall(now: t0, cap: SharedStore.dailyCallCap))

        // 3. Almanac Scrub AQ skips dates before 2022-08-04 without network calls, caches >= 2022-08-04 permanently
        let s3 = Self.store()
        s3.hasObservatoryPass = true
        let scrubProvider = CountingProvider(.success(wx), aqResult: .success(aqSnap))
        let svc3 = WeatherService(store: s3, provider: scrubProvider)
        let preHistory = Date(timeIntervalSince1970: 1_600_000_000) // 2020
        #expect(await svc3.airQualityForScrub(latitude: 39.9, longitude: 116.4, date: preHistory, now: t0) == nil)
        #expect(await scrubProvider.aqCalls == 0)

        let validPast = Date(timeIntervalSince1970: 1_750_000_000) // 2025
        #expect(await svc3.airQualityForScrub(latitude: 39.9, longitude: 116.4, date: validPast, now: t0) == aqSnap)
        #expect(await svc3.airQualityForScrub(latitude: 39.9, longitude: 116.4, date: validPast, now: t0.addingTimeInterval(86_400)) == aqSnap)
        #expect(await scrubProvider.aqCalls == 1)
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

    @Test("Location key quantizes adaptively: 0.01° precise and 0.05° reduced accuracy")
    func locationKey() {
        #expect(LocationKey(latitude: 39.904, longitude: 116.397) == LocationKey(latitude: 39.901, longitude: 116.403))
        #expect(LocationKey(latitude: 39.904, longitude: 116.397).storageName == "wx_39.90_116.40")
        #expect(LocationKey(latitude: 39.911, longitude: 116.397).storageName == "wx_39.91_116.40")
        // Reduced accuracy snaps to 0.05° (~5.5 km) grid.
        let coarseA = LocationKey(latitude: 39.911, longitude: 116.412, reducedAccuracy: true)
        let coarseB = LocationKey(latitude: 39.892, longitude: 116.388, reducedAccuracy: true)
        #expect(coarseA == coarseB && coarseA.storageName == "wx_39.90_116.40")
        #expect(LocationKey.distanceMeters(from: (31.2300, 121.4700), to: (31.2350, 121.4700)) > 500)
    }

    @Test("WeatherService backs off on HTTP 403 and enforces 10-min GPS travel cooldown")
    func quota403AndTravelCooldown() async {
        let s = Self.store()
        s.hasObservatoryPass = true
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        let snapA = Self.snapshot(fetchedAt: t0, hours: [(0, 0, 18, 0)])
        let p = CountingProvider(.success(snapA))
        let service = WeatherService(store: s, provider: p)

        // First GPS cell fetch succeeds and records travel timestamp.
        #expect(await service.snapshot(latitude: 31.23, longitude: 121.47, maxAge: 1800,
                                       travelCooldown: WeatherService.travelFetchCooldown, now: t0) == snapA)
        #expect(await p.calls == 1)

        // Moving to a new uncached cell 3 minutes later is throttled (zero network call).
        #expect(await service.snapshot(latitude: 31.30, longitude: 121.50, maxAge: 1800,
                                       travelCooldown: WeatherService.travelFetchCooldown,
                                       now: t0.addingTimeInterval(180)) == nil)
        #expect(await p.calls == 1)

        // Moving into a cell that already has a fresh cache serves it at zero quota cost.
        let cachedB = Self.snapshot(fetchedAt: t0, hours: [(0, 0, 15, 0)])
        s.save(cachedB, for: LocationKey(latitude: 31.35, longitude: 121.55))
        #expect(await service.snapshot(latitude: 31.35, longitude: 121.55, maxAge: 1800,
                                       travelCooldown: WeatherService.travelFetchCooldown,
                                       now: t0.addingTimeInterval(200)) == cachedB)
        #expect(await p.calls == 1)

        // After 10 minutes, new cell fetch proceeds.
        #expect(await service.snapshot(latitude: 31.30, longitude: 121.50, maxAge: 1800,
                                       travelCooldown: WeatherService.travelFetchCooldown,
                                       now: t0.addingTimeInterval(605)) == snapA)
        #expect(await p.calls == 2)

        // HTTP 403 (commercial over-quota) triggers backoff just like 429/5xx.
        let overQuota = CountingProvider(.failure(.http(403)))
        let s2 = Self.store()
        s2.hasObservatoryPass = true
        let svc2 = WeatherService(store: s2, provider: overQuota)
        _ = await svc2.snapshot(latitude: 1, longitude: 1, maxAge: 0, now: t0)
        #expect(s2.backoffUntil() > t0.addingTimeInterval(40))
    }

    @Test("SharedStore prunes stale non-protected cache files and caps extra cells at 16")
    func cachePruning() throws {
        let s = Self.store()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let snap = Self.snapshot(fetchedAt: now, hours: [(0, 0, 20, 0)])
        let protected = LocationKey(latitude: 31.23, longitude: 121.47)
        let stale = LocationKey(latitude: 35.00, longitude: 139.00)
        s.save(snap, for: protected)
        s.save(snap, for: stale)
        // Backdate both files to 10 days old: protected survives, stale is pruned.
        let tenDaysAgo = now.addingTimeInterval(-10 * 86_400)
        try FileManager.default.setAttributes([.modificationDate: tenDaysAgo], ofItemAtPath: s.url(protected, archive: false).path)
        try FileManager.default.setAttributes([.modificationDate: tenDaysAgo], ofItemAtPath: s.url(stale, archive: false).path)
        // Add 18 recent extra cells: only the 16 newest extra cells survive.
        for i in 0..<18 {
            let key = LocationKey(latitude: 40.0 + Double(i) * 0.05, longitude: 116.0)
            s.save(snap, for: key)
            let mtime = now.addingTimeInterval(-Double(18 - i) * 60)
            try FileManager.default.setAttributes([.modificationDate: mtime], ofItemAtPath: s.url(key, archive: false).path)
        }
        s.pruneCache(keeping: [protected], now: now)
        #expect(s.snapshot(for: protected) != nil)
        #expect(s.snapshot(for: stale) == nil)
        #expect(s.snapshot(for: LocationKey(latitude: 40.0, longitude: 116.0)) == nil)
        #expect(s.snapshot(for: LocationKey(latitude: 40.05, longitude: 116.0)) == nil)
        #expect(s.snapshot(for: LocationKey(latitude: 40.10, longitude: 116.0)) != nil)
    }

    @Test("SharedPlaces.saveCurrentLocation enforces monotonic timestamps and preserves valid names")
    func monotonicCurrentLocation() {
        let suite = UserDefaults(suiteName: "test.places.\(UUID().uuidString)")!
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        let precise = SharedPlaces.Place(id: nil, name: "上海市", latitude: 31.23, longitude: 121.47,
                                         timeZoneID: "Asia/Shanghai", updatedAt: t0,
                                         isReducedAccuracy: false, nameLanguage: .simplifiedChinese)
        _ = SharedPlaces.saveCurrentLocation(precise, in: suite)

        // Older fix from a widget must not overwrite a newer fix.
        let older = SharedPlaces.Place(id: nil, name: "Old", latitude: 31.0, longitude: 121.0,
                                       timeZoneID: "Asia/Shanghai", updatedAt: t0.addingTimeInterval(-120),
                                       isReducedAccuracy: true, nameLanguage: .simplifiedChinese)
        #expect(SharedPlaces.saveCurrentLocation(older, in: suite).name == "上海市")

        // Newer nearby fix with empty name (offline geocode) preserves existing valid name.
        let offline = SharedPlaces.Place(id: nil, name: "", latitude: 31.24, longitude: 121.48,
                                         timeZoneID: "Asia/Shanghai", updatedAt: t0.addingTimeInterval(60),
                                         isReducedAccuracy: false, nameLanguage: nil)
        let saved = SharedPlaces.saveCurrentLocation(offline, in: suite)
        #expect(saved.name == "上海市" && saved.latitude == 31.24)
    }
}

@Suite("Settings")
struct SettingsTests {
    @Test("Settings saved before auto-rotation existed still decode and migrate old defaults")
    func oldSettingsDecode() throws {
        let old = #"{"language":"zh-Hant","alwaysDark":true,"strictBeijingTime":false,"lichunYearBoundary":true,"keepAwakeWhileCharging":false}"#
        let s = try JSONDecoder().decode(SharedPlaces.Settings.self, from: Data(old.utf8))
        #expect(s.language == .traditionalChinese && s.alwaysDark && s.lichunYearBoundary)
        #expect(s.keepAwake == .never) // legacy keepAwakeWhileCharging: false
        #expect(s.handStyle == .auto)
        #expect(s.handForm == .ambient)
        #expect(s.handRotationCadence == .hourly)
        let charging = try JSONDecoder().decode(SharedPlaces.Settings.self,
                                                from: Data(#"{"keepAwakeWhileCharging":true}"#.utf8))
        #expect(charging.keepAwake == .whileCharging)
        var round = s
        round.handStyle = .fixed(.inkBrush)
        round.keepAwake = .always
        let back = try JSONDecoder().decode(SharedPlaces.Settings.self, from: JSONEncoder().encode(round))
        #expect(back.handStyle == .fixed(.inkBrush) && back.keepAwake == .always)
    }

    @Test("HandForm, HandStyleMode, and HandRotationCadence decode tolerantly and migrate cleanly")
    func handFormSettings() throws {
        let bogus = try JSONDecoder().decode(
            SharedPlaces.Settings.self,
            from: Data(#"{"handForm":"bogus","handStyle":"bogus","handRotationCadence":"bogus","alwaysDark":true}"#.utf8)
        )
        #expect(bogus.handForm == .ambient && bogus.handStyle == .auto && bogus.handRotationCadence == .hourly && bogus.alwaysDark)

        // Pre-rotation unmodified defaults upgrade cleanly to auto-rotation.
        let legacyDefaults = try JSONDecoder().decode(
            SharedPlaces.Settings.self,
            from: Data(#"{"handStyle":"observatory","handForm":"classic"}"#.utf8)
        )
        #expect(legacyDefaults.handStyle == .auto && legacyDefaults.handForm == .ambient)

        // Pre-rotation explicit custom picks stay preserved.
        let legacyCustom = try JSONDecoder().decode(
            SharedPlaces.Settings.self,
            from: Data(#"{"handStyle":"inkBrush","handForm":"livingBranch"}"#.utf8)
        )
        #expect(legacyCustom.handStyle == .fixed(.inkBrush) && legacyCustom.handForm == .living(.livingBranch))

        // Explicit manual Observatory + Classic saved after cadence exists stays preserved.
        let explicitClassic = try JSONDecoder().decode(
            SharedPlaces.Settings.self,
            from: Data(#"{"handStyle":"observatory","handForm":"classic","handRotationCadence":"daily"}"#.utf8)
        )
        #expect(explicitClassic.handStyle == .fixed(.observatory) && explicitClassic.handForm == .classic && explicitClassic.handRotationCadence == .daily)

        var custom = SharedPlaces.Settings()
        custom.handForm = .living(.pangmiParade)
        custom.handStyle = .fixed(.artDeco)
        custom.handRotationCadence = .quarterHour
        let back = try JSONDecoder().decode(SharedPlaces.Settings.self, from: JSONEncoder().encode(custom))
        #expect(back.handForm == .living(.pangmiParade) && back.handStyle == .fixed(.artDeco) && back.handRotationCadence == .quarterHour)

        for form in HandForm.allCases {
            #expect(HandForm(rawValue: form.rawValue) == form)
        }
        for mode in HandStyleMode.allCases {
            #expect(HandStyleMode(rawValue: mode.rawValue) == mode)
        }
        for cadence in HandRotationCadence.allCases {
            #expect(HandRotationCadence(rawValue: cadence.rawValue) == cadence)
        }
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

    @Test("LockedBox serializes concurrent mutations safely")
    func lockedBoxConcurrency() async {
        let box = LockedBox<Int>(0)
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<8 {
                group.addTask {
                    for _ in 0..<250 {
                        box.withLock { $0 += 1 }
                    }
                }
            }
        }
        #expect(box.withLock { $0 } == 2_000)
    }

    @Test("SharedPlaces.resolveActivePlace selects saved city, then current location, then first saved")
    func activePlaceResolution() {
        let tokyo = SharedPlaces.Place(id: "tokyo", name: "Tokyo", latitude: 35.68, longitude: 139.69, timeZoneID: "Asia/Tokyo")
        let paris = SharedPlaces.Place(id: "paris", name: "Paris", latitude: 48.85, longitude: 2.35, timeZoneID: "Europe/Paris")
        let gps = SharedPlaces.Place(id: nil, name: "Cupertino", latitude: 37.33, longitude: -122.01, timeZoneID: "America/Los_Angeles")

        #expect(SharedPlaces.resolveActivePlace(selectedID: "paris", saved: [tokyo, paris], current: gps) == paris)
        #expect(SharedPlaces.resolveActivePlace(selectedID: nil, saved: [tokyo, paris], current: gps) == gps)
        #expect(SharedPlaces.resolveActivePlace(selectedID: "deleted", saved: [tokyo, paris], current: gps) == gps)
        #expect(SharedPlaces.resolveActivePlace(selectedID: nil, saved: [tokyo, paris], current: nil) == tokyo)
        #expect(SharedPlaces.resolveActivePlace(selectedID: nil, saved: [], current: nil) == nil)
    }
}
