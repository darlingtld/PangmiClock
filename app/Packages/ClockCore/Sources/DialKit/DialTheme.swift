import ClockCore
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Colors for one frame, resolved from solar altitude (spec §3.1).
public struct DialTheme: Sendable {
    public var plateTop: Color
    public var plateBottom: Color
    public var ink: Color
    public var inkMuted: Color
    public var rehautOuter: Color
    public var rehautInner: Color
    public var surround: Color
    public var handEdgeA: Color
    public var handEdgeB: Color
    public var shadow: Color
    /// 0 = day plate, 1 = night plate.
    public var darkness: Double
    /// BGW9 lume strength, 0...1.
    public var lume: Double

    public var isDark: Bool { darkness > 0.5 }

    public static let gold = Color(hex: 0xC4A15A)
    public static let vermilion = Color(hex: 0xC84B31)
    public static let cobalt = Color(hex: 0x4A8FE7)
    public static let frost = Color(hex: 0xCFE6FF)
    public static let lumeColor = Color(hex: 0xD5F3FF)

    /// - Parameters:
    ///   - altitude: solar altitude in degrees.
    ///   - rising: true on the dawn side of the day.
    ///   - cooling: daylight weather cooling, 0 (clear) to 0.3 (storm).
    public init(altitude: Double, rising: Bool, cooling: Double, alwaysDark: Bool) {
        let alt = alwaysDark ? -28 : altitude
        var top = RGB(0xF6F1E8), bottom = RGB(0xEAE3D5)
        var ink = RGB(0x1F242D), muted = RGB(0x5E6673)
        var rOut = RGB(0xDBD4C6), rIn = RGB(0xC4BCB0)
        var dark = 0.0, lume = 0.0

        switch alt {
        case 12...:
            if cooling > 0 {
                top = top.mix(RGB(0xCFD8E4), cooling)
                bottom = bottom.mix(RGB(0xBFC9D6), cooling)
            }
        case 0..<12:
            let k = 1 - alt / 12
            top = top.mix(rising ? RGB(0xF0D5CE) : RGB(0xE7C59E), k * 0.72)
            bottom = bottom.mix(rising ? RGB(0xDCC8C4) : RGB(0xD3AF89), k * 0.65)
            if cooling > 0 {
                let c = cooling * 0.75
                top = top.mix(RGB(0xCFD8E4), c)
                bottom = bottom.mix(RGB(0xBFC9D6), c)
            }
        case -6..<0:
            let k = -alt / 6
            dark = smoothstep(0.38, 0.62, k)
            let flip = smoothstep(0.36, 0.52, k)
            lume = smoothstep(0.42, 0.80, k)
            top = (rising ? RGB(0xE8C5BE) : RGB(0xDFB98E)).mix(RGB(0x24304B), smoothstep(0.08, 0.92, k))
            bottom = (rising ? RGB(0xD2B9B7) : RGB(0xC8A37D)).mix(RGB(0x141C30), smoothstep(0.12, 0.95, k))
            if cooling > 0 {
                let c = cooling * 0.50
                top = top.mix(dark > 0.5 ? RGB(0x1A2130) : RGB(0x9FB0C8), c)
                bottom = bottom.mix(dark > 0.5 ? RGB(0x111724) : RGB(0x8899B4), c)
            }
            ink = RGB(0x1A2029).mix(RGB(0xEDF2F9), flip)
            muted = RGB(0x535C6A).mix(RGB(0xAAB6C8), flip)
            rOut = rOut.mix(RGB(0x283040), dark)
            rIn = rIn.mix(RGB(0x1A202D), dark)
        case -12 ..< -6:
            let k = (-alt - 6) / 6
            dark = 1; lume = 1
            top = RGB(0x24304B).mix(RGB(0x0E1526), k)
            bottom = RGB(0x141C30).mix(RGB(0x090D18), k)
            ink = RGB(0xEAF0F8); muted = RGB(0x96A3B8)
            rOut = RGB(0x283040).mix(RGB(0x1B212E), k)
            rIn = RGB(0x1A202D).mix(RGB(0x10141D), k)
        default:
            dark = 1; lume = 1
            top = alwaysDark ? RGB(0x0B0F18) : RGB(0x0B101D)
            bottom = alwaysDark ? RGB(0x05070B) : RGB(0x060911)
            ink = RGB(0xEAF0F8); muted = RGB(0x8C99AE)
            rOut = RGB(0x191E29); rIn = RGB(0x0E121A)
        }

        plateTop = top.color; plateBottom = bottom.color
        self.ink = ink.color; inkMuted = muted.color
        rehautOuter = rOut.color; rehautInner = rIn.color
        surround = .black
        darkness = dark; self.lume = lume
        handEdgeA = dark > 0.5 ? Color(hex: 0xD4DDE8) : Color(hex: 0x1E395B)
        handEdgeB = dark > 0.5 ? Color(hex: 0x8E9CAE) : Color(hex: 0x4E7299)
        shadow = dark > 0.5 ? Color.black.opacity(0.48) : Color(red: 22 / 255, green: 30 / 255, blue: 45 / 255).opacity(0.20)
    }

    /// Weather cooling by sky category and Atmospheric Profile (spec §3.1).
    public static func cooling(for category: WeatherCategory?,
                               atmosphere: AtmosphericProfile = .neutral) -> Double {
        switch category {
        case .storm: 0.30
        case .overcast, .rain, .mist: 0.18
        case .snow: atmosphere.isBlizzard(category: .snow) ? 0.26 : 0.16
        default: 0
        }
    }
}

public extension ThermalBand {
    func color(dark: Bool) -> Color {
        switch self {
        case .frost: Color(hex: 0xDCEEFF)
        case .cool: Color(hex: 0x5D9CE6)
        case .mild: Color(hex: 0xD7C49E)
        case .warm: Color(hex: 0xD48A45)
        case .hot: Color(hex: 0xD94B30)
        case .neutral: dark ? Color(hex: 0xC8D1DC) : Color(hex: 0x4E6078)
        }
    }
}

func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
    let t = min(1, max(0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)
}

struct RGB {
    var r, g, b: Double
    init(_ hex: UInt32) {
        r = Double((hex >> 16) & 0xFF) / 255
        g = Double((hex >> 8) & 0xFF) / 255
        b = Double(hex & 0xFF) / 255
    }
    init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
    func mix(_ o: RGB, _ k: Double) -> RGB {
        RGB(r: r + (o.r - r) * k, g: g + (o.g - g) * k, b: b + (o.b - b) * k)
    }
    var color: Color { Color(red: r, green: g, blue: b) }
}

public extension Color {
    init(hex: UInt32) { self = RGB(hex).color }

    /// Blends two colors across iOS 15+, delegating to `Color.mix(with:by:)` on iOS 18+ / macOS 15+ / watchOS 11+.
    func blended(with rhs: Color, by fraction: Double) -> Color {
        if #available(iOS 18.0, macOS 15.0, watchOS 11.0, *) {
            return self.mix(with: rhs, by: fraction)
        }
        return Self.blendedLegacyRGBA(self, with: rhs, by: fraction)
    }

    /// sRGB linear interpolation fallback for iOS 15-17 (exposed `internal` for unit tests).
    internal static func blendedLegacyRGBA(_ lhs: Color, with rhs: Color, by fraction: Double) -> Color {
        let k = min(1, max(0, fraction))
        #if canImport(UIKit) || canImport(AppKit)
        let (r1, g1, b1, a1) = rgbaComponents(lhs)
        let (r2, g2, b2, a2) = rgbaComponents(rhs)
        return Color(.sRGB,
                     red: r1 + (r2 - r1) * k,
                     green: g1 + (g2 - g1) * k,
                     blue: b1 + (b2 - b1) * k,
                     opacity: a1 + (a2 - a1) * k)
        #else
        return k < 0.5 ? lhs : rhs
        #endif
    }

    #if canImport(UIKit)
    internal static func rgbaComponents(_ color: Color) -> (Double, Double, Double, Double) {
        let ui = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        if ui.getRed(&r, green: &g, blue: &b, alpha: &a) {
            return (Double(r), Double(g), Double(b), Double(a))
        }
        var w: CGFloat = 0
        if ui.getWhite(&w, alpha: &a) {
            return (Double(w), Double(w), Double(w), Double(a))
        }
        return (0, 0, 0, 1)
    }
    #elseif canImport(AppKit)
    internal static func rgbaComponents(_ color: Color) -> (Double, Double, Double, Double) {
        let ns = NSColor(color).usingColorSpace(.sRGB) ?? NSColor(color)
        return (Double(ns.redComponent), Double(ns.greenComponent),
                Double(ns.blueComponent), Double(ns.alphaComponent))
    }
    #endif
}

public extension Text {
    /// Applies a text foreground color while returning `Text` on iOS 15+.
    func dialColor(_ color: Color) -> Text {
        if #available(iOS 17.0, macOS 14.0, watchOS 10.0, *) {
            return foregroundStyle(color)
        }
        return foregroundColor(color)
    }
}
