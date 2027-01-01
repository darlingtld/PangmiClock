import Foundation

// MARK: - Precipitation

public enum PrecipitationPhase: String, Sendable, Codable, Equatable, CaseIterable {
    case none, drizzle, rain, freezingRain, sleet, snow, hail
}

public enum IntensityTier: String, Sendable, Codable, Equatable, CaseIterable, Comparable {
    case none, light, moderate, heavy

    private var rank: Int {
        switch self {
        case .none: 0
        case .light: 1
        case .moderate: 2
        case .heavy: 3
        }
    }

    public static func < (lhs: IntensityTier, rhs: IntensityTier) -> Bool { lhs.rank < rhs.rank }

    /// Standard AMS / Open-Meteo hourly liquid-equivalent thresholds (mm/h, spec §7.3).
    public static func from(mmPerHour mm: Double) -> IntensityTier {
        if mm <= 0 { return .none }
        if mm < 2.5 { return .light }
        if mm < 7.6 { return .moderate }
        return .heavy
    }
}

public struct PrecipitationState: Sendable, Codable, Equatable {
    public var phase: PrecipitationPhase
    public var intensity: IntensityTier

    public static let none = PrecipitationState(phase: .none, intensity: .none)

    public init(phase: PrecipitationPhase, intensity: IntensityTier) {
        self.phase = phase
        self.intensity = intensity
    }

    /// Maps WMO code + hourly precipitation (mm/h) into phase and intensity (spec §7.3).
    public static func resolve(wmoCode code: Int, precipitation mm: Double) -> PrecipitationState {
        switch code {
        case 56, 57, 66, 67:
            return PrecipitationState(phase: .freezingRain, intensity: .from(mmPerHour: max(mm, 0.2)))
        case 99:
            return PrecipitationState(phase: .hail, intensity: .heavy)
        case 96:
            // Open-Meteo `main` models sometimes emit 96 for strong non-hail storms; gate hail at >= 2.5 mm/h.
            return mm >= 2.5
                ? PrecipitationState(phase: .hail, intensity: .light)
                : PrecipitationState(phase: .rain, intensity: .heavy)
        case 51...55:
            return PrecipitationState(phase: .drizzle, intensity: mm >= 1.3 ? .moderate : .light)
        case 77:
            return PrecipitationState(phase: .sleet, intensity: .from(mmPerHour: max(mm, 0.2)))
        default:
            let category = WeatherCategory(wmoCode: code)
            switch category {
            case .snow:
                let intensity: IntensityTier = if code == 75 || code == 86 {
                    .heavy
                } else if code == 73 {
                    .moderate
                } else {
                    .from(mmPerHour: max(mm, 0.2))
                }
                return PrecipitationState(phase: .snow, intensity: intensity)
            case .rain, .storm:
                let intensity: IntensityTier = (code == 65 || code == 82 || code == 97)
                    ? .heavy
                    : .from(mmPerHour: max(mm, 0.2))
                return PrecipitationState(phase: .rain, intensity: intensity)
            default:
                return .none
            }
        }
    }
}

// MARK: - Wind

public enum WindTier: String, Sendable, Codable, Equatable, CaseIterable, Comparable {
    case calm, breezy, windy, gale, storm

    private var rank: Int {
        switch self {
        case .calm: 0
        case .breezy: 1
        case .windy: 2
        case .gale: 3
        case .storm: 4
        }
    }

    public static func < (lhs: WindTier, rhs: WindTier) -> Bool { lhs.rank < rhs.rank }

    /// Beaufort 10 m mean wind thresholds in km/h (spec §7.3).
    public init(kmh: Double) {
        switch kmh {
        case ..<12: self = .calm
        case ..<29: self = .breezy
        case ..<50: self = .windy
        case ..<75: self = .gale
        default: self = .storm
        }
    }
}

public struct WindState: Sendable, Codable, Equatable {
    public var tier: WindTier
    public var speedKmh: Double
    public var gustKmh: Double?

    public static let calm = WindState(tier: .calm, speedKmh: 0, gustKmh: nil)

    public init(tier: WindTier, speedKmh: Double, gustKmh: Double? = nil) {
        self.tier = tier
        self.speedKmh = speedKmh
        self.gustKmh = gustKmh
    }

    public init(speedKmh: Double, gustKmh: Double? = nil) {
        self.tier = WindTier(kmh: speedKmh)
        self.speedKmh = speedKmh
        self.gustKmh = gustKmh
    }
}

// MARK: - Cloud, Fog & Mugginess

public enum CloudDensity: String, Sendable, Codable, Equatable, CaseIterable {
    case clear, scattered, broken, overcast

    public init(percent: Double) {
        switch percent {
        case ..<20: self = .clear
        case ..<50: self = .scattered
        case ..<80: self = .broken
        default: self = .overcast
        }
    }
}

public enum FogKind: String, Sendable, Codable, Equatable, CaseIterable {
    case none, mist, rimeFog

    public init(wmoCode: Int) {
        switch wmoCode {
        case 45: self = .mist
        case 48: self = .rimeFog
        default: self = .none
        }
    }
}

public enum Mugginess: String, Sendable, Codable, Equatable, CaseIterable {
    case comfortable, sticky, oppressive

    /// Magnus dew-point formula (`a = 17.62, b = 243.12°C`, spec §7.3).
    public static func dewPointCelsius(temperature: Double, relativeHumidity: Double) -> Double {
        let a = 17.62
        let b = 243.12
        let rh = max(1.0, min(100.0, relativeHumidity))
        let gamma = log(rh / 100.0) + (a * temperature) / (b + temperature)
        return (b * gamma) / (a - gamma)
    }

    /// NWS dew-point comfort bands (`<= 12.8`, `< 18.3`, `>= 18.3°C`).
    public init(dewPointCelsius dp: Double) {
        if dp <= 12.8 { self = .comfortable }
        else if dp < 18.3 { self = .sticky }
        else { self = .oppressive }
    }
}

// MARK: - Air Quality

public enum AirQualityTier: String, Sendable, Codable, Equatable, CaseIterable, Comparable {
    case light, moderate, heavy

    private var rank: Int {
        switch self {
        case .light: 1
        case .moderate: 2
        case .heavy: 3
        }
    }

    public static func < (lhs: AirQualityTier, rhs: AirQualityTier) -> Bool { lhs.rank < rhs.rank }
}

/// Visual Air Quality classification driven strictly by raw concentrations (`pm2_5`, `pm10`, `dust`, `aod`),
/// never lagged gas-mixed AQI indices (spec §7.3).
public enum AirQualityState: Sendable, Codable, Equatable {
    case unknown
    case clean
    case haze(tier: AirQualityTier, visualAttenuation: Double)
    case dust(tier: AirQualityTier, blowing: Bool, hazeUnder: AirQualityTier?, visualAttenuation: Double)

    public var kindName: String {
        switch self {
        case .unknown: "unknown"
        case .clean: "clean"
        case .haze: "haze"
        case .dust: "dust"
        }
    }

    public var hazeTier: AirQualityTier? {
        switch self {
        case .haze(let tier, _): tier
        case .dust(_, _, let under, _): under
        case .unknown, .clean: nil
        }
    }

    public var dustTier: AirQualityTier? {
        if case .dust(let tier, _, _, _) = self { return tier }
        return nil
    }

    public var isBlowingDust: Bool {
        if case .dust(_, let blowing, _, _) = self { return blowing }
        return false
    }

    public var isSevereDust: Bool {
        if case .dust(let tier, let blowing, _, _) = self {
            return tier == .heavy || blowing
        }
        return false
    }

    public var isHeavyAir: Bool {
        switch self {
        case .haze(let tier, _), .dust(let tier, _, _, _): tier == .heavy
        case .unknown, .clean: false
        }
    }

    public var wearsMask: Bool {
        switch self {
        case .haze(let tier, _): tier >= .moderate
        case .dust: true
        case .unknown, .clean: false
        }
    }

    public var visualAttenuation: Double {
        switch self {
        case .haze(_, let v), .dust(_, _, _, let v): v
        case .unknown, .clean: 1.0
        }
    }

    /// Classifies one hourly air-quality sample under wind and wet-deposition precipitation (spec §7.3).
    public static func classify(hour: AirQualityHour?, windKmh: Double, gustKmh: Double?,
                                precipitationMm: Double) -> AirQualityState {
        guard let hour, hour.hasAnyReading else { return .unknown }
        let pm25 = hour.pm25 ?? 0
        let pm10 = hour.pm10 ?? 0
        let dust = hour.dust ?? 0
        let aod = hour.aerosolOpticalDepth ?? 0
        let ratio = pm25 > 0 ? pm10 / pm25 : 0

        let dustTier: AirQualityTier?
        if dust >= 1000 || pm10 >= 600 {
            dustTier = .heavy
        } else if dust >= 200 || (pm10 >= 350 && ratio >= 2.0) {
            dustTier = .moderate
        } else if dust >= 50 || (pm10 >= 150 && ratio >= 2.0) {
            dustTier = .light
        } else {
            dustTier = nil
        }

        let hazeTier: AirQualityTier?
        if pm25 >= 150 || aod >= 1.0 {
            hazeTier = .heavy
        } else if pm25 >= 75 || aod >= 0.6 {
            hazeTier = .moderate
        } else if pm25 >= 35 || aod >= 0.4 {
            hazeTier = .light
        } else {
            hazeTier = nil
        }

        let wetAttenuation = precipitationMm >= 2.5 ? 0.5 : 1.0
        if let dustTier {
            let blowing = windKmh >= 29 || (gustKmh ?? 0) >= 50
            return .dust(tier: dustTier, blowing: blowing, hazeUnder: hazeTier, visualAttenuation: wetAttenuation)
        }
        if let hazeTier {
            return .haze(tier: hazeTier, visualAttenuation: wetAttenuation)
        }
        return .clean
    }
}

/// One hourly sample from Open-Meteo `/v1/air-quality` (spec §7.2).
/// Optional fields preserve `null` values without coercing missing data to `0`.
public struct AirQualityHour: Sendable, Codable, Equatable {
    public var time: Date
    public var pm25: Double?
    public var pm10: Double?
    public var dust: Double?
    public var aerosolOpticalDepth: Double?
    public var usAQI: Int?
    public var europeanAQI: Int?

    public init(time: Date, pm25: Double? = nil, pm10: Double? = nil, dust: Double? = nil,
                aerosolOpticalDepth: Double? = nil, usAQI: Int? = nil, europeanAQI: Int? = nil) {
        self.time = time
        self.pm25 = pm25
        self.pm10 = pm10
        self.dust = dust
        self.aerosolOpticalDepth = aerosolOpticalDepth
        self.usAQI = usAQI
        self.europeanAQI = europeanAQI
    }

    public var hasAnyReading: Bool {
        pm25 != nil || pm10 != nil || dust != nil || aerosolOpticalDepth != nil
    }
}

/// Cached hourly Air Quality series shared through the App Group under `aq_%.1f_%.1f.json` (spec §7.2).
public struct AirQualitySnapshot: Sendable, Codable, Equatable {
    public var latitude: Double
    public var longitude: Double
    public var fetchedAt: Date
    public var hours: [AirQualityHour]

    public init(latitude: Double, longitude: Double, fetchedAt: Date, hours: [AirQualityHour]) {
        self.latitude = latitude
        self.longitude = longitude
        self.fetchedAt = fetchedAt
        self.hours = hours
    }

    /// Air Quality ages after 12 h and expires to `.unavailable` (`.unknown`) after 24 h without
    /// degrading core Forecast `.fresh` status (spec §7.2).
    public func freshness(at date: Date, now: Date) -> Freshness {
        guard let h = hour(at: date), h.hasAnyReading else { return .unavailable }
        let age = now.timeIntervalSince(fetchedAt)
        if age < 12 * 3600 { return .fresh }
        if age < 24 * 3600 { return .aging }
        return .unavailable
    }

    /// The hourly Air Quality sample containing `date`.
    public func hour(at date: Date) -> AirQualityHour? {
        guard let i = hours.lastIndex(where: { $0.time <= date }),
              date.timeIntervalSince(hours[i].time) < 3600
        else { return nil }
        return hours[i]
    }

    /// Compact 36-hour watch-trimmed slice (~1 KB zlib) for WatchConnectivity sync (spec §8a.3).
    public func trimmedForWatch(now: Date = Date(), pastHours: Int = 2, hoursAhead: Int = 36) -> AirQualitySnapshot {
        let minHour = now.addingTimeInterval(-Double(pastHours) * 3600)
        let maxHour = now.addingTimeInterval(Double(hoursAhead) * 3600)
        let trimmed = hours.filter { $0.time >= minHour && $0.time <= maxHour }
        return AirQualitySnapshot(
            latitude: latitude,
            longitude: longitude,
            fetchedAt: fetchedAt,
            hours: trimmed.isEmpty ? Array(hours.prefix(38)) : trimmed
        )
    }
}

/// Decoupled `0.1°` (~11 km) spatial key for Open-Meteo Air Quality caching (CAMS 45 km global / 11 km Europe, spec §7.2).
public struct AirQualityLocationKey: Sendable, Hashable, Codable {
    public static let step: Double = 0.1
    /// Earliest global CAMS archive date served by Open-Meteo Air Quality (2022-08-04T00:00:00Z).
    public static let earliestHistoryDate = Date(timeIntervalSince1970: 1_659_571_200)

    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = (latitude / Self.step).rounded() * Self.step
        self.longitude = (longitude / Self.step).rounded() * Self.step
    }

    public init(locationKey: LocationKey) {
        self.init(latitude: locationKey.latitude, longitude: locationKey.longitude)
    }

    public var storageName: String {
        String(format: "aq_%.1f_%.1f", latitude, longitude)
    }

    public func archiveStorageName(windowStartTag: String) -> String {
        String(format: "aq_hist_%.1f_%.1f_%@", latitude, longitude, windowStartTag)
    }

    /// Computes an aligned 14-day UTC history window covering `date` if `date >= 2022-08-04`, else `nil`.
    public static func scrubWindow(for date: Date, now: Date = Date()) -> (start: Date, end: Date, startTag: String)? {
        guard date >= earliestHistoryDate else { return nil }
        let windowSeconds = 14.0 * 86_400.0
        let epochDays = floor(date.timeIntervalSince1970 / windowSeconds)
        let rawStart = Date(timeIntervalSince1970: epochDays * windowSeconds)
        let start = max(earliestHistoryDate, rawStart)
        let end = min(now, start.addingTimeInterval(13.0 * 86_400.0))
        let fmt = Date.ISO8601FormatStyle(timeZone: TimeZone(identifier: "UTC")!).year().month().day()
        return (start: start, end: end, startTag: start.formatted(fmt))
    }
}

// MARK: - Atmospheric Profile

/// The 6-dimension weather intensity and compound-condition modifier layer paired with the 7 sky categories
/// on `WeatherFace` (spec §7.3, GLOSSARY: Atmospheric Profile).
public struct AtmosphericProfile: Sendable, Codable, Equatable {
    public var precipitation: PrecipitationState
    public var wind: WindState
    public var cloudDensity: CloudDensity
    public var fogKind: FogKind
    public var mugginess: Mugginess
    public var dewPoint: Double?
    public var airQuality: AirQualityState

    public static let neutral = AtmosphericProfile(
        precipitation: .none,
        wind: .calm,
        cloudDensity: .clear,
        fogKind: .none,
        mugginess: .comfortable,
        dewPoint: nil,
        airQuality: .unknown
    )

    public init(precipitation: PrecipitationState = .none, wind: WindState = .calm,
                cloudDensity: CloudDensity = .clear, fogKind: FogKind = .none,
                mugginess: Mugginess = .comfortable, dewPoint: Double? = nil,
                airQuality: AirQualityState = .unknown) {
        self.precipitation = precipitation
        self.wind = wind
        self.cloudDensity = cloudDensity
        self.fogKind = fogKind
        self.mugginess = mugginess
        self.dewPoint = dewPoint
        self.airQuality = airQuality
    }

    public var isWindyOrStronger: Bool {
        wind.tier >= .windy || (wind.gustKmh ?? 0) >= 50
    }

    public var isGaleOrStronger: Bool {
        wind.tier >= .gale
    }

    public var wearsMask: Bool {
        airQuality.wearsMask
    }

    public func isBlizzard(category: WeatherCategory?) -> Bool {
        category == .snow && isWindyOrStronger
    }

    public func isSevereHazard(category: WeatherCategory?) -> Bool {
        category == .storm
            || precipitation.phase == .hail
            || isGaleOrStronger
            || isBlizzard(category: category)
            || airQuality.isSevereDust
    }

    public func isClearSkyVisibility(category: WeatherCategory?) -> Bool {
        guard category == .clear || category == .partlyCloudy, fogKind == .none else { return false }
        if let h = airQuality.hazeTier, h >= .moderate { return false }
        if airQuality.dustTier != nil { return false }
        return true
    }

    /// Derives the complete 6-dimension `AtmosphericProfile` from a forecast/archive hour and optional Air Quality sample.
    public static func derive(hour: HourWeather, temperature: Double? = nil,
                              airQualityHour: AirQualityHour? = nil,
                              airQualityAvailable: Bool = true) -> AtmosphericProfile {
        let temp = temperature ?? hour.temperature
        let dp = Mugginess.dewPointCelsius(temperature: temp, relativeHumidity: hour.humidity)
        let aq: AirQualityState = airQualityAvailable
            ? .classify(hour: airQualityHour, windKmh: hour.windSpeed, gustKmh: hour.windGusts,
                        precipitationMm: hour.precipitation)
            : .unknown
        return AtmosphericProfile(
            precipitation: .resolve(wmoCode: hour.weatherCode, precipitation: hour.precipitation),
            wind: WindState(speedKmh: hour.windSpeed, gustKmh: hour.windGusts),
            cloudDensity: CloudDensity(percent: hour.cloudCover),
            fogKind: FogKind(wmoCode: hour.weatherCode),
            mugginess: Mugginess(dewPointCelsius: dp),
            dewPoint: dp,
            airQuality: aq
        )
    }
}
