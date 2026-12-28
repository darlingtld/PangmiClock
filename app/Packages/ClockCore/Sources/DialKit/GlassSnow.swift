import ClockCore
import SwiftUI

/// Snow settling on the crystal: flakes stuck to the glass and a drift piled along its lower rim.
///
/// Falling flakes sit behind the hands and freeze in a widget snapshot; this layer sits in front
/// of everything and reads at a glance. A storm of snow piles deeper. When it's above freezing the
/// stuck flakes are half melted into beads. Nothing lands on the Keeper.
extension DialRenderer {
    func drawGlassSnow(_ ctx: inout GraphicsContext) {
        guard !mono, frame.weather.freshness != .unavailable, frame.weather.category == .snow else { return }
        let strength = (1 - frame.weather.desaturation) * (frame.alwaysDark ? 0.7 : 1)
        guard strength > 0.02 else { return }

        let compact = frame.surface == .widgetCompact
        let widget = frame.surface != .app
        let scale = thermalScale
        let dark = theme.isDark
        let feels = frame.weather.feelsLike ?? frame.weather.temperature ?? 0
        // 0 below −2°, 1 at +3°: how far the stuck flakes have melted.
        let melt = smoothstep(-2, 3, feels)
        let (keeperSize, feet) = keeperGeometry(hourDeg: frame.handAngles().hour)
        let keeper = CGPoint(x: feet.x, y: feet.y - keeperSize * 0.5)
        let rim = R * 0.97

        var c = ctx
        c.clip(to: circle(C, rim))
        c.opacity = strength

        // The drift: snow piled on the inside of the lower rim, deepest at six o'clock, lumpy on top.
        let depth = R * CGFloat(compact ? 0.16 : widget ? 0.12 : 0.09) * CGFloat(1 - 0.6 * melt)
        if depth > R * 0.01 {
            var drift = Path()
            let span = 70.0 // degrees either side of six o'clock
            let steps = 28
            for s in 0...steps {
                let deg = 180 - span + 2 * span * Double(s) / Double(steps)
                let edge = 1 - pow(abs(deg - 180) / span, 2)
                let lump = 0.75 + 0.25 * sin(Double(s) * 1.7) * Companions.rand(s, 51)
                let p = polar(0.97 - (depth / R) * CGFloat(edge * lump), deg)
                if s == 0 { drift.move(to: p) } else { drift.addLine(to: p) }
            }
            // Back along the rim, from the far end to the start.
            for s in 0...steps {
                drift.addLine(to: polar(1.0, 180 + span - 2 * span * Double(s) / Double(steps)))
            }
            drift.closeSubpath()
            let snow = dark ? Color(hex: 0xE4ECF8) : Color.white
            let shade = dark ? Color(hex: 0x8C9DB8) : Color(hex: 0xB9CBE0)
            c.fill(drift, with: .linearGradient(Gradient(colors: [snow, snow, shade]),
                                                startPoint: CGPoint(x: C.x, y: C.y + rim - depth * 1.1),
                                                endPoint: CGPoint(x: C.x, y: C.y + rim)))
            c.stroke(drift, with: .color(shade.opacity(0.9)), lineWidth: max(0.8, R * 0.004 * scale))
            // Sparkle on the crust.
            for i in 0..<(compact ? 5 : 9) {
                let deg = 180 - span * 0.85 + 2 * span * 0.85 * Companions.rand(i, 52)
                let p = polar(0.97 - (depth / R) * 0.55, deg)
                let r = R * 0.004 * scale
                c.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                       with: .color(.white.opacity(0.95)))
            }
        }

        // Flakes stuck to the glass, denser toward the rim where the wind packs them.
        let count = compact ? 12 : widget ? 18 : 30
        for i in 0..<count {
            let a = Companions.rand(i, 53) * 2 * .pi
            let d = R * CGFloat(0.92 * sqrt(0.2 + 0.8 * Companions.rand(i, 54)))
            let p = CGPoint(x: C.x + d * CGFloat(cos(a)), y: C.y + d * CGFloat(sin(a)))
            let r = R * CGFloat(0.018 + 0.016 * Companions.rand(i, 55)) * scale
            if hypot(p.x - keeper.x, p.y - keeper.y) < keeperSize * 0.9 + r { continue }
            if p.y > C.y + rim - depth * 1.2 { continue } // already in the drift
            let half = Companions.rand(i, 56) < melt
            if half { meltedFlake(&c, at: p, radius: r, seed: i, dark: dark) }
            else { stuckFlake(&c, at: p, radius: r, angle: Companions.rand(i, 57) * .pi / 3, dark: dark) }
        }
    }

    /// A six-armed crystal flattened on the glass, with a faint frosty halo.
    private func stuckFlake(_ c: inout GraphicsContext, at p: CGPoint, radius r: CGFloat, angle: Double, dark: Bool) {
        var fc = c
        fc.translateBy(x: p.x, y: p.y)
        fc.rotate(by: .radians(angle))
        fc.fill(Path(ellipseIn: CGRect(x: -r * 1.15, y: -r * 1.15, width: r * 2.3, height: r * 2.3)),
                with: .radialGradient(Gradient(colors: [Color.white.opacity(0.55), .clear]),
                                      center: .zero, startRadius: 0, endRadius: r * 1.15))
        var flake = Path()
        for k in 0..<6 {
            let a = Double(k) * .pi / 3
            let tip = CGPoint(x: r * cos(a), y: r * sin(a))
            flake.move(to: .zero); flake.addLine(to: tip)
            for (t, len) in [(0.45, 0.32), (0.72, 0.22)] {
                let m = CGPoint(x: tip.x * t, y: tip.y * t)
                for side in [-1.0, 1.0] {
                    let b = a + side * .pi / 3
                    flake.move(to: m)
                    flake.addLine(to: CGPoint(x: m.x + r * len * cos(b), y: m.y + r * len * sin(b)))
                }
            }
        }
        let w = max(0.8, r * 0.13)
        if !dark {
            // A blue under-stroke so a white flake reads on a pale dial.
            fc.stroke(flake, with: .color(Color(hex: 0x7F9CC2).opacity(0.8)),
                      style: StrokeStyle(lineWidth: w * 2.1, lineCap: .round))
        }
        fc.stroke(flake, with: .color(.white), style: StrokeStyle(lineWidth: w, lineCap: .round))
        fc.fill(Path(ellipseIn: CGRect(x: -w, y: -w, width: w * 2, height: w * 2)), with: .color(.white))
    }

    /// A flake melting above freezing: a soft slushy disc turning into a bead of water.
    private func meltedFlake(_ c: inout GraphicsContext, at p: CGPoint, radius r: CGFloat, seed: Int, dark: Bool) {
        let rr = r * 0.55
        let rect = CGRect(x: p.x - rr, y: p.y - rr * 0.9, width: rr * 2, height: rr * 2)
        c.fill(Path(ellipseIn: rect.insetBy(dx: -rr * 0.4, dy: -rr * 0.4)),
               with: .color(Color.white.opacity(dark ? 0.18 : 0.45)))
        c.fill(Path(ellipseIn: rect), with: .linearGradient(
            Gradient(colors: dark ? [Color(hex: 0x0A1222).opacity(0.6), Color(hex: 0x9FC2EC).opacity(0.6)]
                                  : [Color(hex: 0x6A829E).opacity(0.45), Color.white.opacity(0.9)]),
            startPoint: CGPoint(x: p.x, y: rect.minY), endPoint: CGPoint(x: p.x, y: rect.maxY)))
        c.stroke(Path(ellipseIn: rect), with: .color((dark ? Color.white : Color(hex: 0x3E5672)).opacity(0.45)),
                 lineWidth: max(0.5, rr * 0.12))
        c.fill(Path(ellipseIn: CGRect(x: p.x - rr * 0.55, y: p.y - rr * 0.6, width: rr * 0.5, height: rr * 0.36)),
               with: .color(.white.opacity(0.95)))
    }
}
