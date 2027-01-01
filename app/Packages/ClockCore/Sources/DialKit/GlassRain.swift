import ClockCore
import SwiftUI

/// Raindrops stuck to the crystal, over the hands and the Keeper, as on a window in the rain.
///
/// The one rain cue a still widget snapshot carries well: it needs no motion to read.
extension DialRenderer {
    func drawGlassRain(_ ctx: inout GraphicsContext, printing: PrintingPlacement.Placed?) {
        guard !mono, frame.weather.freshness != .unavailable else { return }
        let atm = frame.weather.atmosphere
        let phase = atm.precipitation.phase
        let isSleetGlaze = phase == .sleet
        let heavy: Bool
        switch frame.weather.category {
        case .rain: heavy = atm.precipitation.intensity == .heavy
        case .storm: heavy = true
        case .snow where isSleetGlaze: heavy = false
        default: return
        }
        let strength = (1 - frame.weather.desaturation) * (frame.alwaysDark ? 0.7 : 1)
        guard strength > 0.02 else { return }

        let compact = frame.surface == .widgetCompact
        let watch = frame.surface == .watch
        let widget = frame.surface != .app
        let scale = thermalScale
        let live = frame.motion == .live
        let pale = theme.darkness < 0.35
        let (keeperSize, feet) = keeperGeometry(hourDeg: frame.handAngles().hour)
        let keeper = CGPoint(x: feet.x, y: feet.y - keeperSize * 0.5)
        var c = ctx
        c.clip(to: circle(C, R * 0.97))
        c.opacity = strength

        // Freezing rain / sleet: thin specular glaze-ice sheen arcs along the crystal rim (omitted on Watch).
        if (phase == .freezingRain || phase == .sleet) && !watch {
            let glazeColor = pale ? Color(hex: 0x5A82B4).opacity(0.55) : Color(hex: 0xDCEFFF).opacity(0.52)
            let highlight = Color.white.opacity(pale ? 0.65 : 0.45)
            for (startDeg, endDeg, widthFrac) in [(200.0, 315.0, 0.013), (18.0, 68.0, 0.009)] {
                var arc = Path()
                arc.addArc(center: C, radius: R * 0.948, startAngle: .degrees(startDeg),
                           endAngle: .degrees(endDeg), clockwise: false)
                c.stroke(arc, with: .color(glazeColor),
                         style: StrokeStyle(lineWidth: max(1.2, R * CGFloat(widthFrac) * min(scale, 1.6)), lineCap: .round))
                c.stroke(arc, with: .color(highlight),
                         style: StrokeStyle(lineWidth: max(0.6, R * CGFloat(widthFrac) * 0.35), lineCap: .round))
            }
            if isSleetGlaze { return }
        }

        // Hailstones: angled faceted white stones + bottom-rim bounce flecks (above lightning, below droplets).
        if phase == .hail {
            let hailCount = compact || watch ? 8 : widget ? 12 : 20
            let slant = AtmosphericOptics.windSlant(for: frame.weather)
            let t = live ? frame.ambientPhase : 0.35
            for i in 0..<hailCount {
                let fallU = live
                    ? (Companions.rand(i, 62) + t * (1.25 + 0.4 * Companions.rand(i, 63))).truncatingRemainder(dividingBy: 1)
                    : Companions.rand(i, 62)
                let x = C.x + R * CGFloat(Companions.rand(i, 61) * 1.75 - 0.875) - R * CGFloat(slant * 0.35 * fallU)
                let y = C.y - R * 0.92 + R * 1.84 * CGFloat(fallU)
                let p = CGPoint(x: x, y: y)
                if hypot(p.x - C.x, p.y - C.y) > R * 0.93 { continue }
                let s = R * CGFloat(0.011 + 0.008 * Companions.rand(i, 64)) * min(scale, 1.8)
                if hypot(p.x - keeper.x, p.y - keeper.y) < keeperSize * 0.95 + s { continue }
                if overlapsPrinting(p, radius: s * 1.8, printing) { continue }
                var stone = Path()
                stone.move(to: CGPoint(x: p.x, y: p.y - s))
                stone.addLine(to: CGPoint(x: p.x + s * 0.9, y: p.y - s * 0.15))
                stone.addLine(to: CGPoint(x: p.x + s * 0.15, y: p.y + s))
                stone.addLine(to: CGPoint(x: p.x - s * 0.9, y: p.y + s * 0.1))
                stone.closeSubpath()
                c.fill(stone, with: .color(.white.opacity(0.95)))
                c.stroke(stone, with: .color(pale ? Color(hex: 0x4E6E94) : Color(hex: 0x9FB8DA)),
                         lineWidth: max(0.8, s * 0.18))
            }
            // Subtle bottom-rim hail bounce flecks.
            let bounces = compact || watch ? 3 : 6
            for i in 0..<bounces {
                let bU = live ? (t * 2.2 + Companions.rand(i, 65)).truncatingRemainder(dividingBy: 1) : 0.35
                let bx = C.x + R * CGFloat(Companions.rand(i, 66) * 0.9 - 0.45)
                let by = C.y + R * 0.88 - R * CGFloat(0.06 * sin(bU * .pi))
                let bp = CGPoint(x: bx, y: by)
                if overlapsPrinting(bp, radius: R * 0.03, printing) { continue }
                let br = R * 0.0065 * min(scale, 1.6)
                c.fill(Path(ellipseIn: CGRect(x: bx - br, y: by - br, width: br * 2, height: br * 2)),
                       with: .color(.white.opacity(1 - bU * 0.6)))
            }
        }

        // Fewer, bigger drops on small dials; scaled by precipitation intensity (finer for drizzle).
        let isDrizzle = phase == .drizzle
        let intensityMult: Double = switch atm.precipitation.intensity {
        case .none, .light: isDrizzle ? 0.72 : 0.82
        case .moderate: 1.0
        case .heavy: 1.30
        }
        let baseCount = Double((compact || watch ? 8 : widget ? 13 : 20) + (heavy ? (compact || watch ? 4 : 8) : 0))
        let count = max(6, Int((baseCount * intensityMult).rounded()))
        let sizeMult: CGFloat = isDrizzle ? 0.75 : (heavy ? 1.12 : 1.0)
        let windDrift = CGFloat(AtmosphericOptics.windSlant(for: frame.weather) - 0.08) * R * 0.04

        for i in 0..<count {
            let near = Companions.rand(i, 21)
            let r = R * CGFloat(0.010 + 0.016 * near) * scale * sizeMult
            var x = C.x + R * CGFloat(Companions.rand(i, 22) * 1.7 - 0.85)
            var y = C.y + R * CGFloat(Companions.rand(i, 23) * 1.7 - 0.85)
            let runs = near > (isDrizzle ? 0.76 : 0.62)
            var trail: CGFloat = 0
            if runs {
                let slide = live ? (frame.ambientPhase * 0.03 + Companions.rand(i, 24)).truncatingRemainder(dividingBy: 1)
                                 : 0.3 + 0.5 * Companions.rand(i, 24)
                trail = R * CGFloat(0.10 + 0.22 * slide) * min(scale, 1.6)
                y = C.y - R * 0.8 + (y - (C.y - R * 0.8)) * 0.4 + trail
                x += R * 0.01 * CGFloat(sin(Double(i))) - windDrift * CGFloat(slide)
            }
            if hypot(x - C.x, y - C.y) > R * 0.93 { continue }
            if hypot(x - keeper.x, y - keeper.y) < keeperSize * 0.9 + r { continue }
            if runs { drawTrail(&c, to: CGPoint(x: x, y: y), length: trail, width: r, seed: i) }
            drawDrop(&c, at: CGPoint(x: x, y: y), radius: r, seed: i)
        }
    }

    private func drawDrop(_ c: inout GraphicsContext, at p: CGPoint, radius r: CGFloat, seed: Int) {
        // Slightly pear-shaped: gravity pulls the bottom out.
        let rect = CGRect(x: p.x - r, y: p.y - r * 0.95, width: r * 2, height: r * 2.1)
        let body = Path(ellipseIn: rect)
        let dark = theme.isDark
        // Shadow the drop casts on the dial below, offset like the hands' shadow.
        c.fill(Path(ellipseIn: rect.offsetBy(dx: r * 0.25, dy: r * 0.45)),
               with: .color(Color.black.opacity(dark ? 0.35 : 0.16)))
        // A water drop is a lens: it shows the scene flipped, dark at the top and bright at the bottom.
        c.fill(body, with: .linearGradient(
            Gradient(colors: dark ? [Color(hex: 0x0A1222).opacity(0.75), Color(hex: 0x8FB6E8).opacity(0.55)]
                                  : [Color(hex: 0x5C7591).opacity(0.45), Color.white.opacity(0.85)]),
            startPoint: CGPoint(x: p.x, y: rect.minY), endPoint: CGPoint(x: p.x, y: rect.maxY)))
        c.stroke(body, with: .color(dark ? Color.white.opacity(0.35) : Color(hex: 0x3E5672).opacity(0.55)),
                 lineWidth: max(0.6, r * 0.12))
        // Specular glint, top left.
        c.fill(Path(ellipseIn: CGRect(x: p.x - r * 0.55, y: p.y - r * 0.6, width: r * 0.5, height: r * 0.36)),
               with: .color(Color.white.opacity(0.95)))
        // Caustic: light focused through the drop pools at its lower edge.
        var caustic = Path()
        caustic.addArc(center: CGPoint(x: p.x, y: p.y + r * 0.1), radius: r * 0.7,
                       startAngle: .degrees(35), endAngle: .degrees(145), clockwise: false)
        c.stroke(caustic, with: .color(Color.white.opacity(dark ? 0.5 : 0.8)),
                 style: StrokeStyle(lineWidth: max(0.5, r * 0.16), lineCap: .round))
    }

    /// The wet path a running drop leaves: a thin streak with tiny beads left behind.
    private func drawTrail(_ c: inout GraphicsContext, to p: CGPoint, length: CGFloat, width r: CGFloat, seed: Int) {
        var streak = Path()
        streak.move(to: CGPoint(x: p.x - r * 0.35, y: p.y))
        streak.addQuadCurve(to: CGPoint(x: p.x, y: p.y - length), control: CGPoint(x: p.x - r * 0.5, y: p.y - length * 0.5))
        streak.addQuadCurve(to: CGPoint(x: p.x + r * 0.35, y: p.y), control: CGPoint(x: p.x + r * 0.2, y: p.y - length * 0.5))
        streak.closeSubpath()
        c.fill(streak, with: .linearGradient(
            Gradient(colors: [Color.white.opacity(0), Color.white.opacity(theme.isDark ? 0.18 : 0.35)]),
            startPoint: CGPoint(x: p.x, y: p.y - length), endPoint: p))
        c.stroke(streak, with: .color((theme.isDark ? Color.white : Color(hex: 0x3E5672)).opacity(0.18)),
                 lineWidth: max(0.5, r * 0.08))
        for k in 1...3 {
            let t = CGFloat(k) / 4
            let bead = r * 0.22 * CGFloat(0.6 + Companions.rand(seed + k, 25))
            let q = CGPoint(x: p.x - r * 0.15 * CGFloat(sin(Double(k + seed))), y: p.y - length * t - r)
            drawDrop(&c, at: q, radius: bead, seed: seed + k)
        }
    }
}
