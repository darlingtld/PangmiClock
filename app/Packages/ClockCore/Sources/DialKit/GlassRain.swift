import ClockCore
import SwiftUI

/// Raindrops stuck to the crystal, over the hands and the Keeper, as on a window in the rain.
///
/// The one rain cue a still widget snapshot carries well: it needs no motion to read.
extension DialRenderer {
    func drawGlassRain(_ ctx: inout GraphicsContext) {
        guard !mono, frame.weather.freshness != .unavailable else { return }
        let heavy: Bool
        switch frame.weather.category {
        case .rain: heavy = false
        case .storm: heavy = true
        default: return
        }
        let strength = (1 - frame.weather.desaturation) * (frame.alwaysDark ? 0.7 : 1)
        guard strength > 0.02 else { return }

        let compact = frame.surface == .widgetCompact
        let widget = frame.surface != .app
        // Fewer, bigger drops on small dials so each one reads as water on glass.
        let count = (compact ? 9 : widget ? 14 : 22) + (heavy ? (compact ? 5 : 10) : 0)
        let scale = thermalScale
        let live = frame.motion == .live
        // Keep the Keeper's face readable: no drop lands on him.
        let (keeperSize, feet) = keeperGeometry(hourDeg: frame.handAngles().hour)
        let keeper = CGPoint(x: feet.x, y: feet.y - keeperSize * 0.5)
        var c = ctx
        c.clip(to: circle(C, R * 0.97))
        c.opacity = strength

        for i in 0..<count {
            let near = Companions.rand(i, 21)
            let r = R * CGFloat(0.010 + 0.016 * near) * scale
            var x = C.x + R * CGFloat(Companions.rand(i, 22) * 1.7 - 0.85)
            var y = C.y + R * CGFloat(Companions.rand(i, 23) * 1.7 - 0.85)
            // The biggest drops get heavy enough to run, leaving a trail of beads above them.
            let runs = near > 0.62
            var trail: CGFloat = 0
            if runs {
                let slide = live ? (frame.ambientPhase * 0.03 + Companions.rand(i, 24)).truncatingRemainder(dividingBy: 1)
                                 : 0.3 + 0.5 * Companions.rand(i, 24)
                trail = R * CGFloat(0.10 + 0.22 * slide) * min(scale, 1.6)
                y = C.y - R * 0.8 + (y - (C.y - R * 0.8)) * 0.4 + trail
                x += R * 0.01 * CGFloat(sin(Double(i)))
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
