import ClockCore
import SwiftUI

/// Sunlight on the crystal on a clear day: a warm glare where the sun sits on the dial, a bright
/// arc of reflection on the rim facing it, star glints along the bezel, and a chain of lens-flare
/// ghosts across the glass. Low sun turns it golden; it fades out at sunset and never draws at night.
extension DialRenderer {
    func drawGlassSun(_ ctx: inout GraphicsContext, printing: PrintingPlacement.Placed?) {
        guard !mono, frame.weather.freshness != .unavailable,
              frame.weather.category == .clear || frame.weather.category == .partlyCloudy else { return }
        let altitude = frame.sky.sunAltitude
        // Fades in over the first 3° above the horizon; half strength through broken cloud.
        let day = smoothstep(-0.5, 3, altitude) * (1 - theme.darkness)
        let strength = day * (1 - frame.weather.desaturation)
            * AtmosphericOptics.transmittance(for: frame.weather)
            * (frame.weather.category == .partlyCloudy ? 0.5 : 1) * (frame.alwaysDark ? 0 : 1)
        guard strength > 0.02 else { return }

        let rim = R * 0.97
        let scale = min(thermalScale, 1.8)
        // Golden at low sun, near white at noon.
        let low = 1 - smoothstep(4, 25, altitude)
        let warm = Color(hex: 0xFFF4D6).blended(with: Color(hex: 0xFFB54A), by: low * 0.7)
        let live = frame.motion == .live
        let t = live ? frame.ambientPhase : 0
        let sun = skyPoint(hourAngle: frame.sky.sunHourAngle, radius: DialLayout.orbitRadius)
        let dx = sun.x - C.x, dy = sun.y - C.y
        let dist = max(1, hypot(dx, dy))
        let toward = CGPoint(x: dx / dist, y: dy / dist)
        let sunDeg = atan2(Double(dy), Double(dx)) * 180 / .pi
        let (keeperSize, feet) = keeperGeometry(hourDeg: frame.handAngles().hour)
        let keeper = CGPoint(x: feet.x, y: feet.y - keeperSize * 0.5)

        // Adding light to a near-white day plate shows nothing, so by day the glare is painted in
        // saturated gold over the plate; on darker plates it is added as light.
        let pale = theme.darkness < 0.35
        let gold = Color(hex: 0xFFC93C).blended(with: Color(hex: 0xFF9A2E), by: low * 0.6)
        let amber = Color(hex: 0xD98A1C)

        var c = ctx
        c.clip(to: circle(C, rim))
        c.opacity = strength
        if !pale { c.blendMode = .plusLighter }

        // Glare: a soft warm bloom over the sun's spot on the dial.
        let bloom = pale ? gold : warm
        c.fill(circle(sun, R * 0.6), with: .radialGradient(Gradient(stops: [
            .init(color: bloom.opacity(pale ? 0.42 : 0.55), location: 0),
            .init(color: bloom.opacity(pale ? 0.14 : 0.18), location: 0.35),
            .init(color: bloom.opacity(0), location: 1),
        ]), center: sun, startRadius: 0, endRadius: R * 0.6))

        // Reflection on the curved crystal: a bright crescent along the rim facing the sun.
        var crescent = Path()
        crescent.addArc(center: C, radius: rim * 0.955, startAngle: .degrees(sunDeg - 48),
                        endAngle: .degrees(sunDeg + 48), clockwise: false)
        var soft = c
        soft.addFilter(.blur(radius: R * 0.02))
        soft.stroke(crescent, with: .color((pale ? gold : .white).opacity(pale ? 0.55 : 0.7)),
                    style: StrokeStyle(lineWidth: R * 0.035 * scale, lineCap: .round))
        if pale {
            // A thin amber edge, then the white highlight, so the reflection reads against white.
            c.stroke(crescent, with: .color(amber.opacity(0.55)),
                     style: StrokeStyle(lineWidth: R * 0.016 * scale, lineCap: .round))
        }
        c.stroke(crescent, with: .color(Color.white.opacity(0.95)),
                 style: StrokeStyle(lineWidth: R * 0.008 * scale, lineCap: .round))

        // Lens-flare ghosts: hexagons and rings strung from the sun through the center to the far side.
        // Pale plates need deeper tints to show; each ghost keeps a hue of the spectrum.
        let ghosts: [(along: CGFloat, size: CGFloat, ring: Bool, tint: Color)] = pale ? [
            (0.35, 0.045, false, Color(hex: 0xF2A93B)),
            (-0.15, 0.03, true, Color(hex: 0x5FA8E8)),
            (-0.45, 0.075, false, Color(hex: 0x5CC48C)),
            (-0.8, 0.11, true, Color(hex: 0xE07AB0)),
            (-1.05, 0.05, false, Color(hex: 0xF2A93B)),
        ] : [
            (0.35, 0.045, false, Color(hex: 0xFFE7A8)),
            (-0.15, 0.03, true, Color(hex: 0xBFE3FF)),
            (-0.45, 0.075, false, Color(hex: 0xC8F0D8)),
            (-0.8, 0.11, true, Color(hex: 0xFFD0E6)),
            (-1.05, 0.05, false, Color(hex: 0xFFE7A8)),
        ]
        for (i, g) in ghosts.enumerated() {
            let p = CGPoint(x: C.x + toward.x * dist * g.along, y: C.y + toward.y * dist * g.along)
            let s = R * g.size * scale
            if hypot(p.x - C.x, p.y - C.y) > rim - s { continue }
            if hypot(p.x - keeper.x, p.y - keeper.y) < keeperSize * 0.8 + s { continue }
            // The date and lunar line stay legible.
            if overlapsPrinting(p, radius: s, printing) { continue }
            let hex = hexagon(p, s, rotation: Double(i) * 0.3)
            if g.ring {
                c.stroke(circle(p, s), with: .color(g.tint.opacity(pale ? 0.45 : 0.35)), lineWidth: max(0.8, s * 0.12))
            } else {
                c.fill(hex, with: .radialGradient(Gradient(colors: [g.tint.opacity(pale ? 0.06 : 0.12),
                                                                    g.tint.opacity(pale ? 0.26 : 0.32)]),
                                                  center: p, startRadius: 0, endRadius: s))
                if pale { c.stroke(hex, with: .color(g.tint.opacity(0.3)), lineWidth: max(0.6, s * 0.06)) }
            }
        }

        // Star glints where the light catches the bezel; in the app they twinkle in turn.
        let glints = frame.surface == .widgetCompact ? 2 : 3
        for k in 0..<glints {
            let deg = sunDeg + Double(k - glints / 2) * 34 + 8
            let p = polar(0.93, deg)
            let pulse = live ? 0.55 + 0.45 * sin(t * 2.2 + Double(k) * 2.1) : (k == glints / 2 ? 1 : 0.7)
            starGlint(&c, at: p, size: R * CGFloat(0.06 + 0.03 * Double(k % 2)) * scale * CGFloat(pulse),
                      color: pale ? gold : warm, edge: pale ? amber : nil, opacity: pulse)
        }
    }

    private func hexagon(_ p: CGPoint, _ s: CGFloat, rotation: Double) -> Path {
        var path = Path()
        for k in 0..<6 {
            let a = Double(k) * .pi / 3 + rotation
            let q = CGPoint(x: p.x + s * CGFloat(cos(a)), y: p.y + s * CGFloat(sin(a)))
            if k == 0 { path.move(to: q) } else { path.addLine(to: q) }
        }
        path.closeSubpath()
        return path
    }

    /// A four-pointed sparkle with a hot center.
    private func starGlint(_ c: inout GraphicsContext, at p: CGPoint, size s: CGFloat, color: Color, edge: Color?,
                           opacity: Double) {
        var star = Path()
        for (k, len) in [s, s * 0.45, s, s * 0.45, s, s * 0.45, s, s * 0.45].enumerated() {
            let a = Double(k) * .pi / 4 - .pi / 2
            let tip = CGPoint(x: p.x + len * CGFloat(cos(a)), y: p.y + len * CGFloat(sin(a)))
            let mid = Double(k) * .pi / 4 - .pi / 2 + .pi / 8
            let waist = CGPoint(x: p.x + s * 0.09 * CGFloat(cos(mid)), y: p.y + s * 0.09 * CGFloat(sin(mid)))
            if k == 0 { star.move(to: tip) } else { star.addLine(to: tip) }
            star.addLine(to: waist)
        }
        star.closeSubpath()
        c.fill(circle(p, s * 0.5), with: .radialGradient(Gradient(colors: [color.opacity(0.6 * opacity), .clear]),
                                                         center: p, startRadius: 0, endRadius: s * 0.5))
        if let edge { c.stroke(star, with: .color(edge.opacity(0.7 * opacity)), lineWidth: max(0.8, s * 0.07)) }
        c.fill(star, with: .color(Color.white.opacity(0.95 * opacity)))
    }
}
