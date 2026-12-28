import Foundation

/// The seven sky categories the dial encodes (spec §2.3).
public enum WeatherCategory: String, Sendable, Codable, CaseIterable {
    case clear, partlyCloudy, overcast, mist, rain, snow, storm

    /// Maps a WMO weather interpretation code (Open-Meteo `weather_code`).
    public init(wmoCode: Int) {
        switch wmoCode {
        case 0, 1: self = .clear
        case 2: self = .partlyCloudy
        case 3: self = .overcast
        case 45, 48: self = .mist
        case 51...55, 61...65, 80...82: self = .rain
        case 56, 57, 66, 67, 71...77, 85, 86: self = .snow
        case 95, 96, 99: self = .storm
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
    public var uvIndex: Double
    public var humidity: Double

    public init(time: Date, weatherCode: Int, temperature: Double, apparentTemperature: Double,
                precipitationProbability: Double, precipitation: Double, cloudCover: Double, pressure: Double,
                windSpeed: Double, uvIndex: Double, humidity: Double) {
        self.time = time
        self.weatherCode = weatherCode
        self.temperature = temperature
        self.apparentTemperature = apparentTemperature
        self.precipitationProbability = precipitationProbability
        self.precipitation = precipitation
        self.cloudCover = cloudCover
        self.pressure = pressure
        self.windSpeed = windSpeed
        self.uvIndex = uvIndex
        self.humidity = humidity
    }

    public var category: WeatherCategory { WeatherCategory(wmoCode: weatherCode) }
}

public enum PressureTrend: String, Sendable, Codable {
    case rising, steady, falling
}

/// Precipitation expected in a future hour, for the Forecast Ring (spec §4).
public struct ForecastMark: Sendable, Equatable {
    /// Hours ahead of now, 1...11.
    public var hoursAhead: Int
    public var isSnow: Bool
    /// Precipitation probability, 0.3...1.
    public var probability: Double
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

/// The series and moment to read for a displayed date: the forecast inside its window,
/// otherwise the archive at the same date and hour, stepping back up to two years.
public struct WeatherReading: Sendable, Equatable {
    public var series: WeatherSnapshot
    /// The moment to read in `series`; differs from the displayed date for past-year readings.
    public var date: Date
    public var source: WeatherSource
    public var hour: HourWeather

    public static func resolve(forecast: WeatherSnapshot?, archive: WeatherSnapshot?, at date: Date) -> WeatherReading? {
        if let forecast, let h = forecast.hour(at: date) {
            return WeatherReading(series: forecast, date: date, source: .forecast, hour: h)
        }
        guard let archive else { return nil }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        for years in 0...2 {
            // 29 Feb falls back to 28 Feb in a common year.
            guard let shifted = utc.date(byAdding: .year, value: -years, to: date),
                  let h = archive.hour(at: shifted)
            else { continue }
            return WeatherReading(series: archive, date: shifted, source: .recorded(yearsBack: years), hour: h)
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

    public init(latitude: Double, longitude: Double, fetchedAt: Date, hours: [HourWeather]) {
        self.latitude = latitude
        self.longitude = longitude
        self.fetchedAt = fetchedAt
        self.hours = hours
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

    /// The forecast hour containing `date`.
    public func hour(at date: Date) -> HourWeather? {
        guard let i = hours.lastIndex(where: { $0.time <= date }),
              date.timeIntervalSince(hours[i].time) < 3600
        else { return nil }
        return hours[i]
    }

    /// Low and high temperature over the civil day containing `date`.
    public func dayRange(at date: Date, calendar: Calendar) -> ClosedRange<Double>? {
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
            return ForecastMark(hoursAhead: ahead, isSnow: h.category == .snow,
                                probability: h.precipitationProbability / 100)
        }
    }
}

/// Coordinates rounded to 0.02° (~2 km), the cache and dedup key (spec §7.4).
public struct LocationKey: Sendable, Hashable, Codable {
    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = (latitude / 0.02).rounded() * 0.02
        self.longitude = (longitude / 0.02).rounded() * 0.02
    }

    public var storageName: String {
        String(format: "wx_%.2f_%.2f", latitude, longitude)
    }
}
