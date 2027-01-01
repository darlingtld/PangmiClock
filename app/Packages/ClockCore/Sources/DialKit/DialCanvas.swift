import ClockCore
import SwiftUI

/// The dial as a SwiftUI view. The app wraps it in a frame clock; widgets use it directly.
public struct DialCanvas: View {
    let frame: DialFrame

    public init(frame: DialFrame) {
        self.frame = frame
    }

    public var body: some View {
        Canvas(rendersAsynchronously: false) { ctx, size in
            DialRenderer(frame: frame, size: size).draw(in: &ctx)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement()
        .accessibilityLabel(Text(DialSpeech.summary(frame)))
    }
}

/// The one VoiceOver summary, Keeper first (spec §9.8).
public enum DialSpeech {
    public static func summary(_ f: DialFrame) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.timeZone = f.timeZone
        let time = f.date.formatted(style)
        var parts = [time]
        if let t = f.weather.temperature, let c = f.weather.category {
            let who: String = switch f.weather.outfit {
            case .snowman: "Snowman: freezing"
            case .parka: "Keeper in a down parka: very cold"
            case .bundled: "Keeper bundled up: cold"
            case .content: "Keeper content: mild"
            case .summer: "Keeper in a T-shirt: warm"
            case .melting: "Keeper melting: hot"
            case .offline: "Keeper"
            }
            let prop: String = switch f.weather.prop {
            case .umbrella: " with an umbrella"
            case .umbrellaInsideOut: ", startled, umbrella blown inside out"
            case .hailShield: ", bracing under an umbrella against hail"
            case .snowDusting: " with snow on his hat"
            case .sunglasses: " in sunglasses"
            case .none: ""
            }
            parts.append("\(who)\(prop), \(Int(t.rounded())) degrees, \(c.name(.english).lowercased())")
            if let next = f.weather.forecast.first {
                parts.append("\(next.isSnow ? "Snow" : "Rain") likely in \(next.hoursAhead) hour\(next.hoursAhead == 1 ? "" : "s")")
            }
        } else {
            parts.append("Weather unavailable")
        }
        parts.append(f.sky.sunAltitude > 0 ? "Sun up" : "Sun below the horizon")
        parts.append(moonPhaseName(f.sky.moonPhaseAngle))
        if let p = f.printing {
            parts.append(p.gregorian)
            parts.append("\(p.leapPrefix)\(p.lunar)" + (p.solarTerm.map { ", \($0) begins today" } ?? ""))
        }
        return parts.joined(separator: ". ") + "."
    }

    public static func moonPhaseName(_ angle: Double) -> String {
        switch angle {
        case ..<10, 350...: "New moon"
        case ..<80: "Waxing crescent"
        case ..<100: "First quarter moon"
        case ..<170: "Waxing gibbous moon"
        case ..<190: "Full moon"
        case ..<260: "Waning gibbous moon"
        case ..<280: "Last quarter moon"
        default: "Waning crescent"
        }
    }
}
