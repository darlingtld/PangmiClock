import ClockCore
import SwiftUI

/// Moonlight on the crystal: when the Moon is up at night, a silver glow washes the glass from
/// the Moon's side, a corona sits around it, the rim facing it shines silver, and a few cold glints
/// catch the bezel there. Thin cloud or mist adds a halo ring around the Moon, as it does in the sky.
///
/// Brightness follows the phase: a full Moon floods the glass, a crescent barely shows, a new Moon
/// shows nothing. Thick cloud mutes it to a diffuse sheen.
extension DialRenderer {
    func drawGlassMoonlight(_ ctx: inout GraphicsContext, printing: PrintingPlacement.Placed?) {
        guard !mono, frame.weather.freshness != .unavailable else { return }
        let night = 1 - smoothstep(-10, -4, frame.sky.sunAltitude)
        let moonUp = smoothstep(-1, 3, frame.sky.moonAltitude)
        // Brightness rises faster than illumination: a half Moon already lights a landscape.
        let phase = pow(frame.sky.moonIllumination, 0.7)
        let sky: Double
        let halo: Bool
        switch frame.weather.category {
        case .clear: (sky, halo) = (1, false)
        case .partlyCloudy: (sky, halo) = (0.8, true)
        case .mist: (sky, halo) = (0.6, true)
        case .overcast: (sky, halo) = (0.35, false)
        default: (sky, halo) = (0.2, false)
        }
        let strength = night * moonUp * phase * sky * (1 - frame.weather.desaturation)
            * AtmosphericOptics.transmittance(for: frame.weather)
        guard strength > 0.02 else { return }

        let rim = R * 0.97
        let scale = min(thermalScale, 1.8)
        let live = frame.motion == .live
        let t = live ? frame.ambientPhase : 0
        let silver = Color(hex: 0xDCE6F5)
        let cold = Color(hex: 0xA9BEDF)
        let pale = theme.darkness < 0.35
        let moon = skyPoint(hourAngle: frame.sky.moonHourAngle, radius: DialLayout.orbitRadius)
        let deg = atan2(Double(moon.y - C.y), Double(moon.x - C.x)) * 180 / .pi
        let toward = CGPoint(x: cos(deg * .pi / 180), y: sin(deg * .pi / 180))
        let edge = CGPoint(x: C.x + toward.x * rim, y: C.y + toward.y * rim)
        let far = CGPoint(x: C.x - toward.x * rim, y: C.y - toward.y * rim)

        var c = ctx
        c.clip(to: circle(C, rim))
        c.opacity = strength
        if !pale { c.blendMode = .plusLighter }

        // Wash: silver light across the glass from the Moon's side.
        c.fill(circle(C, rim), with: .linearGradient(Gradient(stops: [
            .init(color: cold.opacity(0.32), location: 0),
            .init(color: cold.opacity(0.10), location: 0.5),
            .init(color: cold.opacity(0), location: 1),
        ]), startPoint: edge, endPoint: far))

        // Corona: a soft glow around the Moon; spread wider through cloud.
        let corona = R * (0.22 + 0.12 * (1 - sky)) * scale
        c.fill(circle(moon, corona), with: .radialGradient(Gradient(stops: [
            .init(color: silver.opacity(0.55), location: 0),
            .init(color: silver.opacity(0.16), location: 0.4),
            .init(color: silver.opacity(0), location: 1),
        ]), center: moon, startRadius: 0, endRadius: corona))

        // Halo: thin cloud bends moonlight into a faint ring with a warm inner edge.
        if halo {
            let r = R * 0.3 * min(scale, 1.4)
            var ring = c
            ring.addFilter(.blur(radius: R * 0.008 * scale))
            ring.stroke(circle(moon, r * 0.97), with: .color(Color(hex: 0xF2D9B8).opacity(0.35)),
                        lineWidth: R * 0.008 * scale)
            ring.stroke(circle(moon, r), with: .color(silver.opacity(0.55)), lineWidth: R * 0.012 * scale)
        }

        // The rim facing the Moon shines silver.
        var arc = Path()
        arc.addArc(center: C, radius: rim * 0.955, startAngle: .degrees(deg - 45), endAngle: .degrees(deg + 45),
                   clockwise: false)
        var soft = c
        soft.addFilter(.blur(radius: R * 0.02))
        soft.stroke(arc, with: .color(silver.opacity(0.7)), style: StrokeStyle(lineWidth: R * 0.035 * scale, lineCap: .round))
        if pale {
            c.stroke(arc, with: .color(Color(hex: 0x6F86A8).opacity(0.5)),
                     style: StrokeStyle(lineWidth: R * 0.014 * scale, lineCap: .round))
        }
        c.stroke(arc, with: .color(Color.white.opacity(0.9)), style: StrokeStyle(lineWidth: R * 0.007 * scale, lineCap: .round))

        // Cold glints on the bezel near the Moon, slowly pulsing in the app.
        let glints = frame.surface == .widgetCompact ? 2 : 3
        for k in 0..<glints {
            let p = polar(0.93, deg + Double(k - glints / 2) * 30 - 6)
            if overlapsPrinting(p, radius: R * 0.05, printing) { continue }
            let pulse = live ? 0.6 + 0.4 * sin(t * 1.3 + Double(k) * 2.4) : (k == glints / 2 ? 1 : 0.7)
            let s = R * CGFloat(0.045 + 0.02 * Double(k % 2)) * scale * CGFloat(pulse)
            var spark = Path()
            spark.move(to: CGPoint(x: p.x - s, y: p.y)); spark.addLine(to: CGPoint(x: p.x + s, y: p.y))
            spark.move(to: CGPoint(x: p.x, y: p.y - s)); spark.addLine(to: CGPoint(x: p.x, y: p.y + s))
            c.fill(circle(p, s * 0.45), with: .radialGradient(Gradient(colors: [silver.opacity(0.6 * pulse), .clear]),
                                                              center: p, startRadius: 0, endRadius: s * 0.45))
            c.stroke(spark, with: .color(Color.white.opacity(0.9 * pulse)),
                     style: StrokeStyle(lineWidth: max(0.7, s * 0.1), lineCap: .round))
        }
    }
}
