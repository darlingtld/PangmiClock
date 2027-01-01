import ClockCore
import SwiftUI

/// Wind across the crystal: gust streaks sweeping the glass and leaves caught against it.
///
/// Widgets have no second hand, so the wind cloud that drives it never appears there; this
/// layer carries wind on every surface, and reads in a still snapshot. Same threshold as the
/// cloud: a storm, or 10 m wind of at least `SecondHandCast.highWindThreshold`.
extension DialRenderer {
    func drawGlassWind(_ ctx: inout GraphicsContext) {
        guard !mono, frame.weather.freshness != .unavailable else { return }
        let atm = frame.weather.atmosphere
        let blizzard = atm.isBlizzard(category: frame.weather.category)
        let blowingDust = atm.airQuality.isBlowingDust
        let baseGust = SecondHandCast.windGust(for: frame.weather)
        let gust: Double
        if let baseGust {
            gust = baseGust
        } else if blizzard || blowingDust || (atm.wind.gustKmh ?? 0) >= 50 {
            gust = 0.65
        } else {
            return
        }
        let strength = (1 - frame.weather.desaturation) * (frame.alwaysDark ? 0.6 : 1)
        guard strength > 0.02 else { return }

        let compact = frame.surface == .widgetCompact
        let watch = frame.surface == .watch
        let widget = frame.surface != .app
        let scale = thermalScale
        let dark = theme.isDark
        let pale = theme.darkness < 0.35
        let live = frame.motion == .live
        let t = live ? frame.ambientPhase : 0
        let (keeperSize, feet) = keeperGeometry(hourDeg: frame.handAngles().hour)
        let keeper = CGPoint(x: feet.x, y: feet.y - keeperSize * 0.5)

        var c = ctx
        c.clip(to: circle(C, R * 0.97))
        c.opacity = strength

        // Gust streaks: long dashed curves sweeping left to right, adapted for blizzard snow and sandstorms.
        let streaks = (compact || watch ? 3 : widget ? 4 : 6) + Int(gust * 2) + (blizzard ? 2 : 0)
        let ink: Color = if blizzard {
            pale ? Color(hex: 0x7090B8) : Color(hex: 0xEBF5FF)
        } else if atm.airQuality.dustTier != nil {
            pale ? Color(hex: 0x9C6E34) : Color(hex: 0xE4BE7A)
        } else {
            dark ? Color(hex: 0xDCE6F5) : Color(hex: 0x7F9BBE)
        }
        let streakSpeed: CGFloat = blizzard ? 0.90 : 0.60
        for i in 0..<streaks {
            let y = C.y + R * CGFloat(-0.62 + 1.24 * (Double(i) + 0.5) / Double(streaks)) + R * 0.05 * CGFloat(Companions.rand(i, 41) - 0.5)
            let x0 = C.x - R * CGFloat(0.95 - 0.3 * Companions.rand(i, 42))
            let x1 = x0 + R * CGFloat(0.8 + 0.6 * Companions.rand(i, 43))
            let bow = R * CGFloat(0.10 + 0.08 * Companions.rand(i, 44)) * (i % 2 == 0 ? -1 : 1)
            var g = Path()
            g.move(to: CGPoint(x: x0, y: y))
            g.addCurve(to: CGPoint(x: x1, y: y - bow * 0.3),
                       control1: CGPoint(x: x0 + (x1 - x0) * 0.35, y: y + bow),
                       control2: CGPoint(x: x0 + (x1 - x0) * 0.7, y: y - bow))
            if i % 2 == 1 && !blizzard {
                let r = R * 0.035 * min(scale, 1.6)
                g.addArc(center: CGPoint(x: x1, y: y - bow * 0.3 - r), radius: r,
                         startAngle: .degrees(90), endAngle: .degrees(-200), clockwise: true)
            }
            let w = max(1, R * CGFloat((blizzard ? 0.007 : 0.006) + 0.004 * gust) * scale * 0.8)
            c.stroke(g, with: .color(ink.opacity((blizzard ? 0.45 : 0.35) + 0.35 * gust)),
                     style: StrokeStyle(lineWidth: w, lineCap: .round,
                                        dash: [R * 0.09 * scale, R * 0.05 * scale],
                                        dashPhase: -CGFloat(t) * R * streakSpeed))
        }

        // Blizzard replaces blowing leaves with fine horizontal driving-snow grit across the crystal (spec §3.6).
        if blizzard {
            let gritCount = compact || watch ? 14 : widget ? 22 : 36
            let gritFill = pale ? Color.white : Color(hex: 0xE8F3FF)
            let gritEdge = pale ? Color(hex: 0x6F8FB5).opacity(0.65) : Color.clear
            for i in 0..<gritCount {
                let u = live
                    ? (Companions.rand(i, 91) + t * (0.42 + 0.25 * gust)).truncatingRemainder(dividingBy: 1)
                    : Companions.rand(i, 91)
                let p = CGPoint(x: C.x + R * CGFloat(-0.92 + 1.84 * u),
                                y: C.y + R * CGFloat(-0.82 + 1.64 * Companions.rand(i, 92)))
                if hypot(p.x - C.x, p.y - C.y) > R * 0.94 { continue }
                let r = R * CGFloat(0.005 + 0.006 * Companions.rand(i, 93)) * min(scale, 1.8)
                if hypot(p.x - keeper.x, p.y - keeper.y) < keeperSize * 0.9 + r { continue }
                let pellet = Path(ellipseIn: CGRect(x: p.x - r * 1.5, y: p.y - r * 0.75, width: r * 3.0, height: r * 1.5))
                c.fill(pellet, with: .color(gritFill.opacity(0.85)))
                if pale { c.stroke(pellet, with: .color(gritEdge), lineWidth: 0.6) }
            }
            return
        }

        // Leaves: skip in snow, hail, and dust/sandstorms (spec §3.6, ticket 074).
        guard frame.weather.category != .snow,
              atm.precipitation.phase != .hail,
              atm.airQuality.dustTier == nil else { return }
        let warm = frame.weather.warmth ?? 0.5
        let palette = warm > 0.6
            ? [Color(hex: 0x7FA34A), Color(hex: 0x9BBB55), Color(hex: 0xC9A640), Color(hex: 0x6E9440)]
            : [Color(hex: 0xD98B3A), Color(hex: 0xC2603A), Color(hex: 0xE0B04A), Color(hex: 0x9E5A2E)]
        let wet = frame.weather.category == .rain || frame.weather.category == .storm
        let count = compact ? 4 : widget ? 6 : 8
        for i in 0..<count {
            // Pressed flat against the glass (bigger, still) or tumbling past (smaller, with a blur trail).
            let pressed = i % 3 == 0 || (wet && i % 2 == 0)
            let speed = 0.05 + 0.05 * gust
            let u = live && !pressed ? (t * speed + Companions.rand(i, 45)).truncatingRemainder(dividingBy: 1)
                                     : Companions.rand(i, 45)
            var p = CGPoint(x: C.x + R * CGFloat(-0.85 + 1.7 * u),
                            y: C.y + R * CGFloat(-0.7 + 1.4 * Companions.rand(i, 46))
                                + R * 0.06 * CGFloat(sin(u * 9 + Double(i))))
            if hypot(p.x - C.x, p.y - C.y) > R * 0.88 { p = CGPoint(x: C.x + (p.x - C.x) * 0.7, y: C.y + (p.y - C.y) * 0.7) }
            let s = R * CGFloat(pressed ? 0.055 : 0.038) * CGFloat(0.8 + 0.4 * Companions.rand(i, 47)) * min(scale, 2)
            if hypot(p.x - keeper.x, p.y - keeper.y) < keeperSize * 0.9 + s { continue }
            let spin = pressed ? Companions.rand(i, 48) * 2 * .pi : t * (2 + gust * 2) + Double(i)
            drawLeaf(&c, at: p, size: s, angle: spin, color: palette[i % palette.count],
                     pressed: pressed, wet: wet && pressed, gust: gust)
        }
    }

    private func drawLeaf(_ c: inout GraphicsContext, at p: CGPoint, size s: CGFloat, angle: Double, color: Color,
                          pressed: Bool, wet: Bool, gust: Double) {
        if !pressed {
            // Motion trail behind a tumbling leaf.
            var trail = Path()
            trail.move(to: CGPoint(x: p.x - s * 0.6, y: p.y))
            trail.addLine(to: CGPoint(x: p.x - s * CGFloat(2.5 + 2 * gust), y: p.y + s * 0.2))
            c.stroke(trail, with: .linearGradient(Gradient(colors: [color.opacity(0.45), color.opacity(0)]),
                                                  startPoint: p, endPoint: CGPoint(x: p.x - s * 4, y: p.y)),
                     style: StrokeStyle(lineWidth: s * 0.5, lineCap: .round))
        }
        var lc = c
        lc.translateBy(x: p.x, y: p.y)
        lc.rotate(by: .radians(angle))
        // A tumbling leaf seen edge-on looks narrower.
        let squash: CGFloat = pressed ? 1 : CGFloat(0.45 + 0.55 * abs(cos(angle * 1.3)))
        var leaf = Path()
        leaf.move(to: CGPoint(x: -s, y: 0))
        leaf.addCurve(to: CGPoint(x: s, y: 0), control1: CGPoint(x: -s * 0.4, y: -s * 0.75 * squash),
                      control2: CGPoint(x: s * 0.5, y: -s * 0.55 * squash))
        leaf.addCurve(to: CGPoint(x: -s, y: 0), control1: CGPoint(x: s * 0.5, y: s * 0.55 * squash),
                      control2: CGPoint(x: -s * 0.4, y: s * 0.75 * squash))
        if pressed {
            // Shadow on the dial below the glass.
            var sh = lc
            sh.translateBy(x: s * 0.18, y: s * 0.3)
            sh.fill(leaf, with: .color(.black.opacity(theme.isDark ? 0.4 : 0.18)))
        }
        lc.fill(leaf, with: .linearGradient(Gradient(colors: [color, color.blended(with: .black, by: 0.25)]),
                                            startPoint: CGPoint(x: 0, y: -s * 0.6), endPoint: CGPoint(x: 0, y: s * 0.6)))
        lc.stroke(leaf, with: .color(.black.opacity(0.22)), lineWidth: max(0.5, s * 0.05))
        // Midrib, side veins, and a short stem.
        var vein = Path()
        vein.move(to: CGPoint(x: -s * 1.25, y: s * 0.08)); vein.addLine(to: CGPoint(x: s * 0.9, y: 0))
        for k in 1...3 {
            let x = -s + s * 0.45 * CGFloat(k)
            vein.move(to: CGPoint(x: x, y: 0)); vein.addLine(to: CGPoint(x: x + s * 0.28, y: -s * 0.3 * squash))
            vein.move(to: CGPoint(x: x, y: 0)); vein.addLine(to: CGPoint(x: x + s * 0.28, y: s * 0.3 * squash))
        }
        lc.stroke(vein, with: .color(.black.opacity(0.28)), style: StrokeStyle(lineWidth: max(0.5, s * 0.06), lineCap: .round))
        if wet {
            // Wet leaf: a glossy sheen and a bead of water.
            lc.fill(Path(ellipseIn: CGRect(x: -s * 0.5, y: -s * 0.4, width: s * 0.6, height: s * 0.22)),
                    with: .color(.white.opacity(0.45)))
            lc.fill(Path(ellipseIn: CGRect(x: s * 0.2, y: s * 0.05, width: s * 0.22, height: s * 0.24)),
                    with: .color(.white.opacity(0.7)))
        }
    }
}
