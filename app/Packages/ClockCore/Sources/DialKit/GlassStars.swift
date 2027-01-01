import ClockCore
import SwiftUI

/// The night sky reflected in the crystal on a clear night: stars of several magnitudes, the
/// brightest with four-point diffraction spikes, a faint Milky Way band, and now and then a shooting
/// star. Moonlight on the glass is its own layer: DialRenderer.drawGlassMoonlight.
///
/// The field turns once per sidereal day, so the stars wheel slowly across the glass through the
/// night. Moonlight washes out the faint ones. Stars come out through nautical twilight and are gone
/// by dawn; nothing lands on the Keeper or the printed date.
extension DialRenderer {
    func drawGlassStars(_ ctx: inout GraphicsContext, printing: PrintingPlacement.Placed?) {
        guard !mono, frame.weather.freshness != .unavailable,
              frame.weather.category == .clear || frame.weather.category == .partlyCloudy else { return }
        // Out from civil dusk (−4°), full by −10°.
        let night = 1 - smoothstep(-10, -4, frame.sky.sunAltitude)
        let strength = night * (1 - frame.weather.desaturation)
            * AtmosphericOptics.transmittance(for: frame.weather)
            * (frame.weather.category == .partlyCloudy ? 0.5 : 1)
        guard strength > 0.02 else { return }

        let rim = R * 0.97
        let compact = frame.surface == .widgetCompact
        let widget = frame.surface != .app
        let scale = min(thermalScale, 1.8)
        let live = frame.motion == .live
        let t = live ? frame.ambientPhase : 0
        // A bright Moon above the horizon drowns the faintest stars.
        let moonUp = smoothstep(-1, 3, frame.sky.moonAltitude)
        let moonGlare = moonUp * frame.sky.moonIllumination
        let (keeperSize, feet) = keeperGeometry(hourDeg: frame.handAngles().hour)
        let keeper = CGPoint(x: feet.x, y: feet.y - keeperSize * 0.5)
        // One turn per sidereal day.
        let spin = (frame.date.timeIntervalSince1970.truncatingRemainder(dividingBy: 86_164.1) / 86_164.1) * 2 * .pi

        var c = ctx
        c.clip(to: circle(C, rim))
        c.opacity = strength

        // The Milky Way: a soft diagonal band of haze, turning with the field.
        if !compact && moonGlare < 0.7 {
            var band = c
            band.addFilter(.blur(radius: R * 0.08))
            band.opacity = strength * (1 - moonGlare) * 0.9
            band.translateBy(x: C.x, y: C.y)
            band.rotate(by: .radians(spin + 0.6))
            band.fill(Path(ellipseIn: CGRect(x: -R * 1.1, y: -R * 0.16, width: R * 2.2, height: R * 0.32)),
                      with: .color(Color(hex: 0xC9D6FF).opacity(0.10)))
        }

        let count = compact ? 16 : widget ? 26 : 48
        for i in 0..<count {
            // Magnitude: most stars faint, a few bright. The faint end fades under moonlight.
            let mag = pow(Companions.rand(i, 71), 2.2)
            let fade = 1 - moonGlare * (1 - mag) * 0.85
            guard fade > 0.08 else { continue }
            let a = Companions.rand(i, 72) * 2 * .pi + spin
            let d = R * CGFloat(0.9 * sqrt(Companions.rand(i, 73)))
            let p = CGPoint(x: C.x + d * CGFloat(cos(a)), y: C.y + d * CGFloat(sin(a)))
            let r = R * CGFloat(0.004 + 0.010 * mag) * scale
            if hypot(p.x - keeper.x, p.y - keeper.y) < keeperSize * 0.85 + r * 3 { continue }
            if overlapsPrinting(p, radius: r * 3, printing) { continue }
            // Twinkle: each star on its own beat in the app; a still widget varies them by seed instead.
            let twinkle = live ? 0.55 + 0.45 * sin(t * (1.5 + 2.5 * Companions.rand(i, 74)) + Double(i) * 1.7)
                               : 0.7 + 0.3 * Companions.rand(i, 75)
            // Hot blue-white, white, or warm, as real stars are.
            let hue = Companions.rand(i, 76)
            let tint = hue < 0.3 ? Color(hex: 0xBFD4FF) : hue > 0.85 ? Color(hex: 0xFFE2B8) : Color.white
            let alpha = fade * twinkle
            c.fill(circle(p, r * 2.6), with: .radialGradient(Gradient(colors: [tint.opacity(0.35 * alpha), .clear]),
                                                             center: p, startRadius: 0, endRadius: r * 2.6))
            c.fill(circle(p, r), with: .color(tint.opacity(alpha)))
            if mag > 0.55 { spikes(&c, at: p, length: r * CGFloat(3 + 3 * twinkle), width: r * 0.35, tint: tint, alpha: alpha) }
        }

        shootingStar(&c, t: t, live: live, scale: scale, keeper: keeper, keeperSize: keeperSize)
    }

    /// Four-point diffraction spikes on a bright star.
    private func spikes(_ c: inout GraphicsContext, at p: CGPoint, length l: CGFloat, width w: CGFloat, tint: Color, alpha: Double) {
        for (dx, dy) in [(1.0, 0.0), (0.0, 1.0)] {
            var s = Path()
            s.move(to: CGPoint(x: p.x - l * dx, y: p.y - l * dy))
            s.addLine(to: CGPoint(x: p.x + l * dx, y: p.y + l * dy))
            c.stroke(s, with: .linearGradient(
                Gradient(stops: [.init(color: tint.opacity(0), location: 0), .init(color: tint.opacity(0.9 * alpha), location: 0.5),
                                 .init(color: tint.opacity(0), location: 1)]),
                startPoint: CGPoint(x: p.x - l * dx, y: p.y - l * dy), endPoint: CGPoint(x: p.x + l * dx, y: p.y + l * dy)),
                style: StrokeStyle(lineWidth: max(0.6, w), lineCap: .round))
        }
    }

    /// In the app a meteor streaks across about once every 12 s; a widget entry catches one about every third entry.
    private func shootingStar(_ c: inout GraphicsContext, t: Double, live: Bool, scale: CGFloat,
                              keeper: CGPoint, keeperSize: CGFloat) {
        let cycle = 12.0
        let n = Int(frame.ambientPhase / cycle)
        let u: Double
        if live {
            u = (t.truncatingRemainder(dividingBy: cycle)) / 0.9 // 0.9 s across
            guard u <= 1 else { return }
        } else {
            guard Companions.rand(n, 77) < 0.34 else { return }
            u = 0.6
        }
        let start = CGPoint(x: C.x + R * CGFloat(-0.7 + 0.5 * Companions.rand(n, 78)), y: C.y - R * CGFloat(0.4 + 0.35 * Companions.rand(n, 79)))
        let dir = CGPoint(x: 0.85, y: 0.5)
        let travel = R * 0.9
        let head = CGPoint(x: start.x + dir.x * travel * CGFloat(u), y: start.y + dir.y * travel * CGFloat(u))
        if hypot(head.x - keeper.x, head.y - keeper.y) < keeperSize * 1.2 { return }
        let tail = R * 0.42 * min(scale, 1.4) * CGFloat(min(1, u * 3))
        let from = CGPoint(x: head.x - dir.x * tail, y: head.y - dir.y * tail)
        var path = Path()
        path.move(to: from); path.addLine(to: head)
        let fade = live ? 1 - max(0, u - 0.7) / 0.3 : 1
        let w = R * 0.011 * scale
        var glow = c
        glow.addFilter(.blur(radius: w * 1.5))
        glow.stroke(path, with: .linearGradient(Gradient(colors: [Color(hex: 0xBFD4FF).opacity(0), Color(hex: 0xBFD4FF).opacity(0.8 * fade)]),
                                                startPoint: from, endPoint: head),
                    style: StrokeStyle(lineWidth: w * 3, lineCap: .round))
        c.stroke(path, with: .linearGradient(Gradient(colors: [Color.white.opacity(0), Color.white.opacity(fade)]),
                                             startPoint: from, endPoint: head),
                 style: StrokeStyle(lineWidth: w, lineCap: .round))
        c.fill(circle(head, w * 1.1), with: .color(.white.opacity(fade)))
    }
}
