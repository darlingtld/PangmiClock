import Foundation

/// Fetches forecasts (spec §7.1). A protocol so the provider can be swapped or stubbed.
public protocol WeatherDataProvider: Sendable {
    func forecast(latitude: Double, longitude: Double) async throws -> WeatherSnapshot
    /// Recorded hourly weather from `start` to `end` (whole UTC days).
    func archive(latitude: Double, longitude: Double, start: Date, end: Date) async throws -> WeatherSnapshot
}

public enum WeatherError: Error, Equatable {
    case http(Int)
    case malformed
}

/// Open-Meteo `/v1/forecast`: 8 hourly + 2 minutely_15 variables (V = 10, call weight 1.0; spec §7.2).
public struct OpenMeteoProvider: WeatherDataProvider {
    public static let hourlyVariables = [
        "weather_code", "precipitation_probability", "precipitation", "cloud_cover",
        "pressure_msl", "wind_speed_10m", "uv_index", "relative_humidity_2m",
    ]

    /// 15-minute temperature series (`-24h..+72h`), keeping total un-deduplicated variables at 10.
    public static let minutely15Variables = [
        "temperature_2m", "apparent_temperature",
    ]

    /// The archive has no precipitation probability or UV index.
    public static let archiveVariables = [
        "weather_code", "temperature_2m", "apparent_temperature", "precipitation", "cloud_cover",
        "pressure_msl", "wind_speed_10m", "relative_humidity_2m",
    ]

    var baseURL: URL
    var archiveURL: URL
    var apiKey: String?
    var session: URLSession

    /// Commercial endpoints when `apiKey` is set, free endpoints otherwise.
    public init(apiKey: String?, session: URLSession = .shared) {
        self.apiKey = apiKey
        self.baseURL = URL(string: apiKey == nil
            ? "https://api.open-meteo.com/v1/forecast"
            : "https://customer-api.open-meteo.com/v1/forecast")!
        self.archiveURL = URL(string: apiKey == nil
            ? "https://archive-api.open-meteo.com/v1/archive"
            : "https://customer-archive-api.open-meteo.com/v1/archive")!
        self.session = session
    }

    public func archiveRequest(latitude: Double, longitude: Double, start: Date, end: Date) -> URLRequest {
        let day = Date.ISO8601FormatStyle(timeZone: TimeZone(identifier: "UTC")!).year().month().day()
        var c = URLComponents(url: archiveURL, resolvingAgainstBaseURL: false)!
        c.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.2f", latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.2f", longitude)),
            URLQueryItem(name: "start_date", value: start.formatted(day)),
            URLQueryItem(name: "end_date", value: end.formatted(day)),
            URLQueryItem(name: "hourly", value: Self.archiveVariables.joined(separator: ",")),
            URLQueryItem(name: "timezone", value: "GMT"),
            URLQueryItem(name: "timeformat", value: "unixtime"),
        ]
        if let apiKey { c.queryItems!.append(URLQueryItem(name: "apikey", value: apiKey)) }
        var r = URLRequest(url: c.url!)
        r.timeoutInterval = 40
        return r
    }

    public func archive(latitude: Double, longitude: Double, start: Date, end: Date) async throws -> WeatherSnapshot {
        try await fetch(archiveRequest(latitude: latitude, longitude: longitude, start: start, end: end))
    }

    public func request(latitude: Double, longitude: Double) -> URLRequest {
        var c = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)!
        c.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.2f", latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.2f", longitude)),
            URLQueryItem(name: "hourly", value: Self.hourlyVariables.joined(separator: ",")),
            URLQueryItem(name: "past_hours", value: "24"),
            URLQueryItem(name: "forecast_hours", value: "72"),
            URLQueryItem(name: "minutely_15", value: Self.minutely15Variables.joined(separator: ",")),
            // 100 past quarter-hours guarantees full -24h hourly coverage even at :45 past the hour.
            URLQueryItem(name: "past_minutely_15", value: "100"),
            URLQueryItem(name: "forecast_minutely_15", value: "288"),
            URLQueryItem(name: "timezone", value: "GMT"),
            URLQueryItem(name: "timeformat", value: "unixtime"),
        ]
        if let apiKey { c.queryItems!.append(URLQueryItem(name: "apikey", value: apiKey)) }
        var r = URLRequest(url: c.url!)
        r.timeoutInterval = 20
        return r
    }

    public func forecast(latitude: Double, longitude: Double) async throws -> WeatherSnapshot {
        try await fetch(request(latitude: latitude, longitude: longitude))
    }

    private func fetch(_ request: URLRequest) async throws -> WeatherSnapshot {
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw WeatherError.http(http.statusCode)
        }
        return try Self.decode(data, fetchedAt: Date())
    }

    struct Payload: Decodable {
        var latitude: Double
        var longitude: Double
        var elevation: Double?
        var minutely_15: Minutely15?
        var hourly: Hourly

        struct Minutely15: Decodable {
            var time: [Double]
            var temperature_2m: [Double?]
            var apparent_temperature: [Double?]?
        }

        struct Hourly: Decodable {
            var time: [Double]
            var weather_code: [Int?]
            var temperature_2m: [Double?]?
            var apparent_temperature: [Double?]?
            var precipitation_probability: [Double?]?
            var precipitation: [Double?]
            var cloud_cover: [Double?]
            var pressure_msl: [Double?]
            var wind_speed_10m: [Double?]
            var uv_index: [Double?]?
            var relative_humidity_2m: [Double?]
        }
    }

    /// Decodes an Open-Meteo forecast or archive response. Hours missing code or temperature are dropped.
    public static func decode(_ data: Data, fetchedAt: Date) throws -> WeatherSnapshot {
        guard let p = try? JSONDecoder().decode(Payload.self, from: data) else { throw WeatherError.malformed }
        var quarterByUnix: [Int64: QuarterHourTemperature] = [:]
        let quarterHours: [QuarterHourTemperature]? = p.minutely_15.map { m in
            m.time.indices.compactMap { i in
                guard let temp = m.temperature_2m[safe: i] ?? nil else { return nil }
                let unix = Int64(m.time[i].rounded())
                let q = QuarterHourTemperature(
                    time: Date(timeIntervalSince1970: m.time[i]),
                    temperature: temp,
                    apparentTemperature: (m.apparent_temperature?[safe: i] ?? nil) ?? temp
                )
                quarterByUnix[unix] = q
                return q
            }
        }
        let h = p.hourly
        let hours: [HourWeather] = h.time.indices.compactMap { i in
            let unix = Int64(h.time[i].rounded())
            let matchedQ = quarterByUnix[unix]
            guard let code = h.weather_code[safe: i] ?? nil,
                  let temp = (h.temperature_2m?[safe: i] ?? nil) ?? matchedQ?.temperature
            else { return nil }
            let apparent = (h.apparent_temperature?[safe: i] ?? nil) ?? matchedQ?.apparentTemperature ?? temp
            return HourWeather(
                time: Date(timeIntervalSince1970: h.time[i]),
                weatherCode: code,
                temperature: temp,
                apparentTemperature: apparent,
                precipitationProbability: (h.precipitation_probability?[safe: i] ?? nil) ?? 0,
                precipitation: (h.precipitation[safe: i] ?? nil) ?? 0,
                cloudCover: (h.cloud_cover[safe: i] ?? nil) ?? 0,
                pressure: (h.pressure_msl[safe: i] ?? nil) ?? 1013,
                windSpeed: (h.wind_speed_10m[safe: i] ?? nil) ?? 0,
                uvIndex: (h.uv_index?[safe: i] ?? nil) ?? 0,
                humidity: (h.relative_humidity_2m[safe: i] ?? nil) ?? 0
            )
        }
        guard !hours.isEmpty else { throw WeatherError.malformed }
        return WeatherSnapshot(latitude: p.latitude, longitude: p.longitude, fetchedAt: fetchedAt,
                               hours: hours, quarterHours: quarterHours, elevation: p.elevation)
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
