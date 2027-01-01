import ClockCore
import SwiftUI

/// Shared optical attenuation and atmospheric transmittance curves derived from `WeatherFace` (spec §3, §1.2).
public enum AtmosphericOptics {
    /// Sun and Moon above-horizon disc opacity under clouds, precipitation, fog, and air quality.
    /// Keeps astronomical positions subtly legible even in severe storms/sandstorms (`0.25`) instead of
    /// harsh 0.95 glare or complete erasure.
    public static func celestialAlpha(for weather: WeatherFace) -> Double {
        guard weather.freshness != .unavailable, let cat = weather.category else { return 0.95 }
        let atm = weather.atmosphere
        let fade = 1 - weather.desaturation
        let target: Double
        if cat == .storm
            || atm.precipitation.intensity == .heavy
            || atm.fogKind == .rimeFog
            || atm.airQuality.isHeavyAir
            || atm.isBlizzard(category: cat) {
            target = 0.25
        } else if cat == .overcast || cat == .mist || cat == .rain || cat == .snow
            || atm.airQuality.hazeTier == .moderate || atm.airQuality.dustTier == .moderate {
            target = 0.48
        } else {
            target = 0.95
        }
        return 0.95 + (target - 0.95) * fade
    }

    /// Atmospheric light transmittance for `GlassSun`, `GlassGoldenHour`, `GlassStars`, `GlassMoonlight`,
    /// and `WeatherScene.sunbeams` (spec §3.2, §3.6).
    public static func transmittance(for weather: WeatherFace) -> Double {
        guard weather.freshness != .unavailable else { return 1.0 }
        let aq = weather.atmosphere.airQuality
        let raw: Double
        if aq.isHeavyAir {
            raw = 0.1
        } else if aq.hazeTier == .moderate || aq.dustTier == .moderate {
            raw = 0.5
        } else if aq.hazeTier == .light || aq.dustTier == .light {
            raw = 0.8
        } else {
            raw = 1.0
        }
        let fade = 1 - weather.desaturation
        return fade >= 0.999 ? raw : 1.0 + (raw - 1.0) * fade
    }

    /// Subtle plate tint from haze (`<= 0.28`) or dust (`<= 0.34`), scaled by wet attenuation and freshness.
    public struct PlateTint: Equatable, Sendable {
        public enum Kind: Sendable { case haze, dust }
        public var kind: Kind
        public var mix: Double
    }

    public static func plateTint(for weather: WeatherFace) -> PlateTint? {
        guard weather.freshness != .unavailable else { return nil }
        let fade = 1 - weather.desaturation
        guard fade > 0.01 else { return nil }
        switch weather.atmosphere.airQuality {
        case .dust(let tier, _, _, let wet):
            let base: Double = switch tier {
            case .light: 0.12
            case .moderate: 0.24
            case .heavy: 0.34
            }
            return PlateTint(kind: .dust, mix: min(0.34, base) * wet * fade)
        case .haze(let tier, let wet):
            let base: Double = switch tier {
            case .light: 0.10
            case .moderate: 0.20
            case .heavy: 0.28
            }
            return PlateTint(kind: .haze, mix: min(0.28, base) * wet * fade)
        case .clean, .unknown:
            return nil
        }
    }

    /// Horizontal wind slant factor (`0.08...0.90`) for rain, hail, and snow drift from 10 m wind & gusts.
    public static func windSlant(for weather: WeatherFace) -> Double {
        let w = weather.atmosphere.wind.speedKmh
        let g = weather.atmosphere.wind.gustKmh ?? w
        return min(0.90, max(0.08, 0.08 + w / 60.0 + max(0, g - w) / 200.0))
    }

    /// Cloud scroll speed multiplier (`1.0...3.8`) from 10 m wind speed.
    public static func cloudSpeedMultiplier(for weather: WeatherFace) -> Double {
        min(3.8, 1.0 + weather.atmosphere.wind.speedKmh / 18.0)
    }

    /// Four high-signal severe-weather outer-halo responses for `ArtisticRim` (spec §1.2).
    public enum RimWeatherMode: Equatable, Sendable {
        case none
        case storm
        case icy
        case dust
        case gale
    }

    public static func rimWeatherMode(for weather: WeatherFace) -> RimWeatherMode {
        guard weather.freshness != .unavailable else { return .none }
        let cat = weather.category
        let atm = weather.atmosphere
        if cat == .storm { return .storm }
        if atm.isBlizzard(category: cat) || atm.fogKind == .rimeFog { return .icy }
        if atm.airQuality.isSevereDust { return .dust }
        if atm.isGaleOrStronger { return .gale }
        return .none
    }
}
