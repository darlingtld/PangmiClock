import Foundation

/// The seven sky categories the dial encodes (spec §2.3).
public enum WeatherCategory: String, Sendable, Codable, CaseIterable {
    case clear, partlyCloudy, overcast, mist, rain, snow, storm

    /// Maps a WMO weather interpretation code (Open-Meteo `weather_code`, 29 codes + decade fallback, spec §2.3, §7.3).
    /// Freezing drizzle/rain (`56, 57, 66, 67`) maps to `.rain` (paired with `.freezingRain` phase);
    /// WMO `97` maps to `.storm`.
    public init(wmoCode: Int) {
        switch wmoCode {
        case 0, 1: self = .clear
        case 2: self = .partlyCloudy
        case 3: self = .overcast
        case 45, 48: self = .mist
        case 51...57, 61...67, 80...82: self = .rain
        case 71...77, 85, 86: self = .snow
        case 95, 96, 97, 99: self = .storm
        case 90...99: self = .storm
        case 80...89, 50...69: self = .rain
        case 70...79: self = .snow
        case 40...49: self = .mist
        default: self = .overcast
        }
    }

    public func name(_ language: DialLanguage) -> String {
        switch (self, language) {
        case (.clear, .english): "Clear"
        case (.partlyCloudy, .english): "Partly cloudy"
        case (.overcast, .english): "Overcast"
        case (.mist, .english): "Mist"
        case (.rain, .english): "Rain"
        case (.snow, .english): "Snow"
        case (.storm, .english): "Thunderstorm"
        case (.clear, _): "晴"
        case (.partlyCloudy, .simplifiedChinese): "多云"
        case (.partlyCloudy, .traditionalChinese): "多雲"
        case (.overcast, .simplifiedChinese): "阴"
        case (.overcast, .traditionalChinese): "陰"
        case (.mist, .simplifiedChinese): "雾"
        case (.mist, .traditionalChinese): "霧"
        case (.rain, _): "雨"
        case (.snow, _): "雪"
        case (.storm, .simplifiedChinese): "雷暴"
        case (.storm, .traditionalChinese): "雷暴"
        }
    }
}

/// One hour of forecast (spec §7.2).
public struct HourWeather: Sendable, Codable, Equatable {
    public var time: Date
    public var weatherCode: Int
    public var temperature: Double
    public var apparentTemperature: Double
    public var precipitationProbability: Double
    public var precipitation: Double
    public var cloudCover: Double
    public var pressure: Double
    public var windSpeed: Double
    /// 10 m wind gusts in km/h (`wind_gusts_10m`, optional for legacy caches).
    public var windGusts: Double?
    public var uvIndex: Double
    public var humidity: Double

    public init(time: Date, weatherCode: Int, temperature: Double, apparentTemperature: Double,
                precipitationProbability: Double, precipitation: Double, cloudCover: Double, pressure: Double,
                windSpeed: Double, windGusts: Double? = nil, uvIndex: Double, humidity: Double) {
        self.time = time
        self.weatherCode = weatherCode
        self.temperature = temperature
        self.apparentTemperature = apparentTemperature
        self.precipitationProbability = precipitationProbability
        self.precipitation = precipitation
        self.cloudCover = cloudCover
        self.pressure = pressure
        self.windSpeed = windSpeed
        self.windGusts = windGusts
        self.uvIndex = uvIndex
        self.humidity = humidity
    }

    public var category: WeatherCategory { WeatherCategory(wmoCode: weatherCode) }
    /// True for freezing drizzle/rain (`56, 57, 66, 67`), which preserves the Forecast Ring ice alert mark.
    public var isFreezingPrecipitation: Bool {
        weatherCode == 56 || weatherCode == 57 || weatherCode == 66 || weatherCode == 67
    }
}

public enum PressureTrend: String, Sendable, Codable {
    case rising, steady, falling
}

/// One 15-minute temperature sample from Open-Meteo `minutely_15` (spec §7.2).
public struct QuarterHourTemperature: Sendable, Codable, Equatable {
    public var time: Date
    public var temperature: Double
    public var apparentTemperature: Double

    public init(time: Date, temperature: Double, apparentTemperature: Double) {
        self.time = time
        self.temperature = temperature
        self.apparentTemperature = apparentTemperature
    }
}

/// Precipitation expected in a future hour, for the Forecast Ring (spec §4).
public struct ForecastMark: Sendable, Equatable {
    /// Hours ahead of now, 1...11.
    public var hoursAhead: Int
    public var isSnow: Bool
    /// Precipitation probability, 0.3...1.
    public var probability: Double
}

/// Upcoming hourly feels-like warmth for the inner Chapter Ring Thermal Arc (spec §4).
public struct ThermalMark: Sendable, Equatable {
    /// Hours ahead of now, 1...11.
    public var hoursAhead: Int
    public var feelsLike: Double
    public var band: ThermalBand

    public init(hoursAhead: Int, feelsLike: Double, band: ThermalBand) {
        self.hoursAhead = hoursAhead
        self.feelsLike = feelsLike
        self.band = band
    }
}

public enum Freshness: Sendable, Equatable {
    case fresh, aging, unavailable
    /// Recorded weather from the archive, shown past the forecast window (Almanac Scrub).
    case recorded
}

/// Where the weather for a displayed moment comes from.
public enum WeatherSource: Sendable, Equatable {
    case forecast
    /// Recorded weather `yearsBack` years before the displayed date; 0 is that day's own history.
    case recorded(yearsBack: Int)
}

/// The series and moment to read for a displayed date: the forecast inside its window
/// (using 15-minute floor-stepped temperature when available), otherwise the archive at
/// the same date and hour, stepping back up to two years.
public struct WeatherReading: Sendable, Equatable {
    public var series: WeatherSnapshot
    /// The moment to read in `series`; differs from the displayed date for past-year readings.
    public var date: Date
    public var source: WeatherSource
    public var hour: HourWeather
    /// Active air temperature (15-minute slot when present, otherwise hourly).
    public var temperature: Double
    /// Active feels-like temperature (15-minute slot when present, otherwise hourly).
    public var apparentTemperature: Double
    /// Timestamp of the active thermal slot (`:00/:15/:30/:45` or `:00` fallback).
    public var thermalTime: Date
    /// True when `temperature` and `apparentTemperature` came from a 15-minute sample.
    public var isQuarterHour: Bool

    public static func resolve(forecast: WeatherSnapshot?, archive: WeatherSnapshot?, at date: Date) -> WeatherReading? {
        if let forecast, let h = forecast.hour(at: date) {
            if let q = forecast.quarterHour(at: date) {
                return WeatherReading(series: forecast, date: date, source: .forecast, hour: h,
                                      temperature: q.temperature, apparentTemperature: q.apparentTemperature,
                                      thermalTime: q.time, isQuarterHour: true)
            }
            return WeatherReading(series: forecast, date: date, source: .forecast, hour: h,
                                  temperature: h.temperature, apparentTemperature: h.apparentTemperature,
                                  thermalTime: h.time, isQuarterHour: false)
        }
        guard let archive else { return nil }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        for years in 0...2 {
            // 29 Feb falls back to 28 Feb in a common year.
            guard let shifted = utc.date(byAdding: .year, value: -years, to: date),
                  let h = archive.hour(at: shifted)
            else { continue }
            return WeatherReading(series: archive, date: shifted, source: .recorded(yearsBack: years), hour: h,
                                  temperature: h.temperature, apparentTemperature: h.apparentTemperature,
                                  thermalTime: h.time, isQuarterHour: false)
        }
        return nil
    }
}

/// Cached forecast for one place, shared through the App Group (spec §7, §9.1).
public struct WeatherSnapshot: Sendable, Codable, Equatable {
    public var latitude: Double
    public var longitude: Double
    public var fetchedAt: Date
    public var hours: [HourWeather]
    /// 15-minute temperature series (`-24h..+72h`), nil for legacy caches and `/v1/archive`.
    public var quarterHours: [QuarterHourTemperature]?
    /// 90 m Copernicus DEM terrain elevation returned by Open-Meteo, in meters.
    public var elevation: Double?

    public init(latitude: Double, longitude: Double, fetchedAt: Date, hours: [HourWeather],
                quarterHours: [QuarterHourTemperature]? = nil, elevation: Double? = nil) {
        self.latitude = latitude
        self.longitude = longitude
        self.fetchedAt = fetchedAt
        self.hours = hours
        self.quarterHours = quarterHours
        self.elevation = elevation
    }

    /// How current the forecast is for `date`, judged by its age at `now`, not at the displayed date:
    /// scrubbing ahead through a fresh forecast keeps it fresh.
    public func freshness(at date: Date, now: Date) -> Freshness {
        guard hour(at: date) != nil else { return .unavailable }
        let age = now.timeIntervalSince(fetchedAt)
        if age < 3 * 3600 { return .fresh }
        if age < 12 * 3600 { return .aging }
        return .unavailable
    }

    /// Returns a compact watch-trimmed snapshot (default: 2 h past + 36 h ahead hourly, 96 quarter-hours ≈ 24 h)
    /// to keep WatchConnectivity envelopes tiny (~2 KB zlib) while preserving near-term thermal accuracy (spec §8a.3).
    public func trimmedForWatch(now: Date = Date(), pastHours: Int = 2, hoursAhead: Int = 36,
                                quarterHoursAhead: Int = 96) -> WeatherSnapshot {
        let minHour = now.addingTimeInterval(-Double(pastHours) * 3600)
        let maxHour = now.addingTimeInterval(Double(hoursAhead) * 3600)
        let trimmedHours = hours.filter { $0.time >= minHour && $0.time <= maxHour }

        let minQ = now.addingTimeInterval(-3600)
        let maxQ = now.addingTimeInterval(Double(quarterHoursAhead) * 900)
        let trimmedQ = quarterHours?.filter { $0.time >= minQ && $0.time <= maxQ }

        return WeatherSnapshot(
            latitude: latitude,
            longitude: longitude,
            fetchedAt: fetchedAt,
            hours: trimmedHours.isEmpty ? Array(hours.prefix(38)) : trimmedHours,
            quarterHours: trimmedQ.flatMap { $0.isEmpty ? nil : $0 },
            elevation: elevation
        )
    }

    /// The forecast hour containing `date`.
    public func hour(at date: Date) -> HourWeather? {
        guard let i = hours.lastIndex(where: { $0.time <= date }),
              date.timeIntervalSince(hours[i].time) < 3600
        else { return nil }
        return hours[i]
    }

    /// The 15-minute temperature slot containing `date` (`floor(date, 900s)`).
    public func quarterHour(at date: Date) -> QuarterHourTemperature? {
        guard let quarterHours,
              let i = quarterHours.lastIndex(where: { $0.time <= date }),
              date.timeIntervalSince(quarterHours[i].time) < 900
        else { return nil }
        return quarterHours[i]
    }

    /// Low and high temperature over the civil day containing `date`.
    /// Prefers `quarterHours` when present so the live 15-minute reading never falls outside the daily range.
    public func dayRange(at date: Date, calendar: Calendar) -> ClosedRange<Double>? {
        if let quarterHours {
            let temps = quarterHours.filter { calendar.isDate($0.time, inSameDayAs: date) }.map(\.temperature)
            if let lo = temps.min(), let hi = temps.max() { return lo...hi }
        }
        let temps = hours.filter { calendar.isDate($0.time, inSameDayAs: date) }.map(\.temperature)
        guard let lo = temps.min(), let hi = temps.max() else { return nil }
        return lo...hi
    }

    /// 3-hour change in sea-level pressure: ≥ +1.5 hPa rising, ≤ −1.5 hPa falling.
    public func pressureTrend(at date: Date) -> PressureTrend? {
        guard let now = hour(at: date), let then = hour(at: date.addingTimeInterval(-3 * 3600)) else { return nil }
        let delta = now.pressure - then.pressure
        return delta >= 1.5 ? .rising : delta <= -1.5 ? .falling : .steady
    }

    /// Hours in the next 11 with precipitation probability ≥ 30%.
    public func forecastMarks(at date: Date) -> [ForecastMark] {
        (1...11).compactMap { ahead in
            guard let h = hour(at: date.addingTimeInterval(Double(ahead) * 3600)),
                  h.precipitationProbability >= 30
            else { return nil }
            return ForecastMark(hoursAhead: ahead, isSnow: h.category == .snow || h.isFreezingPrecipitation,
                                probability: h.precipitationProbability / 100)
        }
    }

    /// Upcoming `+1h..+11h` feels-like warmth marks for the Dial's inner Chapter Ring Thermal Arc (spec §4).
    public func thermalMarks(at date: Date) -> [ThermalMark] {
        (1...11).compactMap { ahead in
            let target = date.addingTimeInterval(Double(ahead) * 3600)
            guard let feels = quarterHour(at: target)?.apparentTemperature ?? hour(at: target)?.apparentTemperature
            else { return nil }
            return ThermalMark(hoursAhead: ahead, feelsLike: feels, band: ThermalBand(feelsLike: feels))
        }
    }

    /// Sequential hourly entries starting from the hour containing `date` (or the next available hour).
    public func upcomingHours(from date: Date, count: Int) -> [HourWeather] {
        guard count > 0, !hours.isEmpty else { return [] }
        let startIndex: Int
        if let i = hours.lastIndex(where: { $0.time <= date }), date.timeIntervalSince(hours[i].time) < 3600 {
            startIndex = i
        } else if let i = hours.firstIndex(where: { $0.time >= date }) {
            startIndex = i
        } else {
            return []
        }
        return Array(hours[startIndex..<min(hours.count, startIndex + count)])
    }
}

/// Coordinates quantized to `0.01°` (~1.11 km) for precise location or `0.05°` (~5.5 km) under reduced accuracy (spec §7.4).
public struct LocationKey: Sendable, Hashable, Codable {
    public static let fineStep: Double = 0.01
    public static let coarseStep: Double = 0.05

    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double, step: Double = LocationKey.fineStep) {
        self.latitude = (latitude / step).rounded() * step
        self.longitude = (longitude / step).rounded() * step
    }

    public init(latitude: Double, longitude: Double, reducedAccuracy: Bool) {
        self.init(latitude: latitude, longitude: longitude, step: reducedAccuracy ? Self.coarseStep : Self.fineStep)
    }

    public var storageName: String {
        String(format: "wx_%.2f_%.2f", latitude, longitude)
    }

    /// Great-circle distance in meters between two WGS84 coordinate pairs.
    public static func distanceMeters(from a: (latitude: Double, longitude: Double),
                                      to b: (latitude: Double, longitude: Double)) -> Double {
        let r = 6_371_000.0
        let dLat = (b.latitude - a.latitude) * .pi / 180
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let lat1 = a.latitude * .pi / 180
        let lat2 = b.latitude * .pi / 180
        let sinLat = sin(dLat / 2), sinLon = sin(dLon / 2)
        let h = sinLat * sinLat + cos(lat1) * cos(lat2) * sinLon * sinLon
        return 2 * r * asin(min(1, sqrt(h)))
    }
}
