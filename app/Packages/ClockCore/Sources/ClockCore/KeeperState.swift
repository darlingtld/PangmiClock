import Foundation

/// How warm it feels, in degrees; the one temperature everything on the dial dresses for.
///
/// People dress for 体感 (feels-like), not the thermometer: 5° with wind feels like 1°.
/// The hands, the plate, the batons, and the Keeper all read this value.
public enum Warmth {
    /// The range the dial's color scale spans, coldest to hottest.
    public static let scale: ClosedRange<Double> = -15...38

    /// 0 at the cold end of `scale`, 1 at the hot end.
    public static func fraction(_ feelsLike: Double) -> Double {
        min(1, max(0, (feelsLike - scale.lowerBound) / (scale.upperBound - scale.lowerBound)))
    }
}

/// The Temperature Keeper's outfit, chosen by feels-like temperature (spec §2.2).
public enum KeeperOutfit: String, Sendable, CaseIterable {
    /// ≤ −5°: a snowman with a top hat and scarf.
    case snowman
    /// −5…5°: long down parka, trapper hat with ear flaps, mittens, scarf.
    case parka
    /// 5…13°: knit beanie with pom-pom, scarf, buttoned coat.
    case bundled
    /// 13…22°: cap and vest.
    case content
    /// 22…30°: short sleeves, shorts, sun cap.
    case summer
    /// ≥ 30°: straw hat, sweating, fanning himself.
    case melting
    case offline

    public init(feelsLike: Double?) {
        guard let t = feelsLike else { self = .offline; return }
        switch t {
        case ...(-5): self = .snowman
        case ..<5: self = .parka
        case ..<13: self = .bundled
        case ..<22: self = .content
        case ..<30: self = .summer
        default: self = .melting
        }
    }

    /// Wears a coat over his body (buttons, coat arms).
    public var coated: Bool { self == .parka || self == .bundled || self == .content }
}

/// The prop layered on any outfit, chosen by sky category, daylight, and Atmospheric Profile (spec §2.2, §7.3).
public enum KeeperProp: String, Sendable, CaseIterable {
    case none, umbrella, umbrellaInsideOut, hailShield, snowDusting, sunglasses

    public init(category: WeatherCategory?, temperature: Double?,
                isDaylight: Bool = true, atmosphere: AtmosphericProfile = .neutral) {
        if atmosphere.precipitation.phase == .hail {
            self = .hailShield
            return
        }
        let gusty = atmosphere.isGaleOrStronger || (atmosphere.wind.gustKmh ?? 0) >= 50
        switch category {
        case .storm:
            self = .umbrellaInsideOut
        case .rain:
            self = gusty ? .umbrellaInsideOut : .umbrella
        case .snow:
            self = .snowDusting
        case .clear where isDaylight && (temperature ?? 0) > 25 && !atmosphere.airQuality.isHeavyAir:
            self = .sunglasses
        default:
            self = .none
        }
    }

    public var isStartled: Bool { self == .umbrellaInsideOut }
    public var holdsUmbrella: Bool { self == .umbrella || self == .umbrellaInsideOut || self == .hailShield }
}

/// Thermal Spine color band on the hour and minute hands (spec §2.1).
public enum ThermalBand: Sendable, Equatable {
    case frost, cool, mild, warm, hot, neutral

    public init(feelsLike: Double?) {
        guard let t = feelsLike else { self = .neutral; return }
        switch t {
        case ..<0: self = .frost
        case ..<15: self = .cool
        case ..<25: self = .mild
        case ..<32: self = .warm
        default: self = .hot
        }
    }
}

/// Everything the weather layer contributes to one rendered frame.
public struct WeatherFace: Sendable, Equatable {
    public var outfit: KeeperOutfit
    public var prop: KeeperProp
    public var band: ThermalBand
    public var category: WeatherCategory?
    /// Air temperature, shown as the number.
    public var temperature: Double?
    /// Feels-like temperature, which the outfit and colors follow. Falls back to air temperature.
    public var feelsLike: Double?
    public var freshness: Freshness
    public var forecast: [ForecastMark]
    /// Upcoming `+1h..+11h` hourly feels-like warmth marks for the Thermal Arc (spec §4).
    public var thermalArc: [ThermalMark]
    /// 10 m wind speed in km/h; decides whether the wind or the mouse drives the second hand.
    public var windSpeed: Double?
    /// Structured 6-dimension weather modifier layer (spec §7.3, GLOSSARY: Atmospheric Profile).
    public var atmosphere: AtmosphericProfile
    /// Orthogonal haze/dust mask accessory state across all 5 Hour-Hand Residents (spec §2.2).
    public var wearsMask: Bool

    /// 0 = full color, 0.4 = aging, 1 = neutral (spec §7.6).
    public var desaturation: Double {
        switch freshness {
        case .fresh: 0
        case .recorded: 0.15
        case .aging: 0.4
        case .unavailable: 1
        }
    }

    public static let offline = WeatherFace(outfit: .offline, prop: .none, band: .neutral, category: nil,
                                            temperature: nil, freshness: .unavailable, forecast: [],
                                            atmosphere: .neutral, wearsMask: false)

    /// 0 (freezing) … 1 (sweltering) of feels-like across `Warmth.scale`; nil when there's no weather.
    public var warmth: Double? {
        guard freshness != .unavailable, let t = feelsLike ?? temperature else { return nil }
        return Warmth.fraction(t)
    }

    public init(outfit: KeeperOutfit, prop: KeeperProp, band: ThermalBand, category: WeatherCategory?,
                temperature: Double?, feelsLike: Double? = nil, freshness: Freshness, forecast: [ForecastMark],
                thermalArc: [ThermalMark] = [], windSpeed: Double? = nil,
                atmosphere: AtmosphericProfile = .neutral, wearsMask: Bool? = nil) {
        self.outfit = outfit
        self.prop = prop
        self.band = band
        self.category = category
        self.temperature = temperature
        self.feelsLike = feelsLike ?? temperature
        self.freshness = freshness
        self.forecast = forecast
        self.thermalArc = thermalArc
        self.windSpeed = windSpeed
        self.atmosphere = atmosphere
        self.wearsMask = wearsMask ?? (freshness != .unavailable && atmosphere.wearsMask)
    }

    /// Resolves the face for the displayed `date` at real time `now`: the forecast inside its window,
    /// recorded weather from `archive` past it, paired with optional Air Quality and daylight state.
    public init(snapshot: WeatherSnapshot?, archive: WeatherSnapshot? = nil,
                airQuality: AirQualitySnapshot? = nil, at date: Date, now: Date,
                isDaylight: Bool = true) {
        guard let reading = WeatherReading.resolve(forecast: snapshot, archive: archive, at: date) else {
            self = .offline
            return
        }
        let freshness: Freshness = reading.source == .forecast ? reading.series.freshness(at: date, now: now) : .recorded
        guard freshness != .unavailable else { self = .offline; return }
        let hour = reading.hour
        let feels = reading.apparentTemperature
        let aqFresh: Bool
        let aqHour: AirQualityHour?
        if let airQuality {
            let sample = airQuality.hour(at: reading.date)
            switch reading.source {
            case .forecast:
                aqFresh = airQuality.freshness(at: reading.date, now: now) != .unavailable
            case .recorded:
                aqFresh = sample?.hasAnyReading == true
            }
            aqHour = aqFresh ? sample : nil
        } else {
            aqFresh = false
            aqHour = nil
        }
        let atmosphere = AtmosphericProfile.derive(
            hour: hour,
            temperature: reading.temperature,
            airQualityHour: aqHour,
            airQualityAvailable: aqFresh
        )
        self.init(
            outfit: KeeperOutfit(feelsLike: feels),
            prop: KeeperProp(category: hour.category, temperature: feels,
                             isDaylight: isDaylight, atmosphere: atmosphere),
            band: ThermalBand(feelsLike: feels),
            category: hour.category,
            temperature: reading.temperature,
            feelsLike: feels,
            freshness: freshness,
            // Forecast Ring and Thermal Arc belong to live/forecast views only, hidden in Almanac Scrub.
            forecast: reading.source == .forecast ? reading.series.forecastMarks(at: date) : [],
            thermalArc: reading.source == .forecast ? reading.series.thermalMarks(at: date) : [],
            windSpeed: hour.windSpeed,
            atmosphere: atmosphere,
            wearsMask: atmosphere.wearsMask
        )
    }
}
