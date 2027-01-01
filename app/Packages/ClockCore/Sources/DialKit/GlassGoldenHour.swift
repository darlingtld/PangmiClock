import ClockCore
import SwiftUI

/// The golden hour on the crystal: around sunrise and sunset a warm glow floods the glass from the
/// side the Sun sits on, a bright band runs along the horizon line, the rim facing the Sun burns
/// gold, and long shafts of low light reach across the dial.
///
/// Dawn is rose gold, dusk amber. It builds from 6° below the horizon, peaks as the Sun crosses it,
/// and is gone by 8° up; clouds mute it.
extension DialRenderer {
    func drawGlassGoldenHour(_ ctx: inout GraphicsContext) {
        guard !mono, frame.weather.freshness != .unavailable, !frame.alwaysDark else { return }
        let altitude = frame.sky.sunAltitude
        // Rises from −6°, full from −1° to +2°, gone by +8°.
        let golden = smoothstep(-6, -1, altitude) * (1 - smoothstep(2, 8, altitude))
        let sky: Double = switch frame.weather.category {
        case .clear: 1
        case .partlyCloudy: 0.8
        case .overcast, .mist: 0.35
        default: 0.2
        }
        let strength = golden * sky * (1 - frame.weather.desaturation)
            * max(0.25, AtmosphericOptics.transmittance(for: frame.weather))
        guard strength > 0.02 else { return }

        let rim = R * 0.97
        let scale = min(thermalScale, 1.8)
        let rising = frame.sky.sunRising
        // Dawn rose gold, dusk amber; deepest when the Sun is just below the horizon.
        let deep = 1 - smoothstep(-3, 4, altitude)
        let hot = rising ? Color(hex: 0xFF9A7A).blended(with: Color(hex: 0xFF6F61), by: deep * 0.6)
                         : Color(hex: 0xFFA640).blended(with: Color(hex: 0xF0602A), by: deep * 0.6)
        let light = rising ? Color(hex: 0xFFD9B8) : Color(hex: 0xFFD27A)
        let pale = theme.darkness < 0.35
        let sun = skyPoint(hourAngle: frame.sky.sunHourAngle, radius: DialLayout.orbitRadius)
        let sunDeg = atan2(Double(sun.y - C.y), Double(sun.x - C.x)) * 180 / .pi
        let toward = CGPoint(x: cos(sunDeg * .pi / 180), y: sin(sunDeg * .pi / 180))
        let edge = CGPoint(x: C.x + toward.x * rim, y: C.y + toward.y * rim)
        let far = CGPoint(x: C.x - toward.x * rim, y: C.y - toward.y * rim)
        let live = frame.motion == .live
        let t = live ? frame.ambientPhase : 0

        var c = ctx
        c.clip(to: circle(C, rim))
        c.opacity = strength
        // Light added to a near-white plate shows nothing; paint it there, add it elsewhere.
        if !pale { c.blendMode = .plusLighter }

        // Wash: the whole glass tinted from the Sun's side, fading across the dial.
        c.fill(circle(C, rim), with: .linearGradient(Gradient(stops: [
            .init(color: hot.opacity(pale ? 0.38 : 0.45), location: 0),
            .init(color: hot.opacity(pale ? 0.14 : 0.16), location: 0.45),
            .init(color: hot.opacity(0), location: 1),
        ]), startPoint: edge, endPoint: far))

        // Horizon band: a glowing line along the dial's 9–3 horizon, brightest toward the Sun.
        var band = c
        band.addFilter(.blur(radius: R * 0.03))
        let half = R * 0.05 * scale
        band.fill(Path(CGRect(x: C.x - rim, y: C.y - half, width: rim * 2, height: half * 2)),
                  with: .linearGradient(Gradient(colors: [light.opacity(0.75), hot.opacity(0.25), .clear]),
                                        startPoint: CGPoint(x: edge.x, y: C.y), endPoint: CGPoint(x: far.x, y: C.y)))

        // Long shafts of low light reaching across from the Sun's rim, drifting slowly in the app.
        let shafts = frame.surface == .widgetCompact ? 3 : 5
        var rays = c
        rays.addFilter(.blur(radius: R * 0.015 * scale))
        for k in 0..<shafts {
            let spread = (Double(k) - Double(shafts - 1) / 2) * 11 + (live ? 2.5 * sin(t * 0.25 + Double(k)) : 0)
            let a = (sunDeg + 180 + spread) * .pi / 180
            let len = rim * CGFloat(1.5 + 0.3 * Companions.rand(k, 81))
            let tip = CGPoint(x: edge.x + len * CGFloat(cos(a)), y: edge.y + len * CGFloat(sin(a)))
            let w = R * CGFloat(0.05 + 0.04 * Companions.rand(k, 82)) * scale
            var ray = Path()
            let n = CGPoint(x: -CGFloat(sin(a)) * w, y: CGFloat(cos(a)) * w)
            ray.move(to: CGPoint(x: edge.x + n.x * 0.2, y: edge.y + n.y * 0.2))
            ray.addLine(to: CGPoint(x: tip.x + n.x, y: tip.y + n.y))
            ray.addLine(to: CGPoint(x: tip.x - n.x, y: tip.y - n.y))
            ray.addLine(to: CGPoint(x: edge.x - n.x * 0.2, y: edge.y - n.y * 0.2))
            ray.closeSubpath()
            rays.fill(ray, with: .linearGradient(Gradient(colors: [light.opacity(pale ? 0.32 : 0.4), .clear]),
                                                 startPoint: edge, endPoint: tip))
        }

        // The rim facing the Sun burns gold.
        var arc = Path()
        arc.addArc(center: C, radius: rim * 0.955, startAngle: .degrees(sunDeg - 60), endAngle: .degrees(sunDeg + 60),
                   clockwise: false)
        var soft = c
        soft.addFilter(.blur(radius: R * 0.025))
        soft.stroke(arc, with: .color(hot.opacity(0.8)), style: StrokeStyle(lineWidth: R * 0.05 * scale, lineCap: .round))
        c.stroke(arc, with: .color(light.opacity(0.95)), style: StrokeStyle(lineWidth: R * 0.01 * scale, lineCap: .round))
    }
}
