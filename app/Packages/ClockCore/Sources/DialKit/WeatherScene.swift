import ClockCore
import SwiftUI

/// The weather you can see falling across the dial: snowflakes when it snows, raindrops when it rains,
/// lightning in a storm, drifting clouds, fog banks, sunbeams. Drawn on every surface, widgets included.
///
/// Particles come from a fixed seed table, so a widget timeline entry and the app frame at the same
/// time look the same. `phase` animates them in the app; widgets pass a time-derived phase.
struct WeatherScene {
    let category: WeatherCategory
    let R: CGFloat
    let C: CGPoint
    let dark: Bool
    let phase: Double
    /// 0 = full strength, 1 = neutral (aging or offline weather fades out).
    let fade: Double
    let alwaysDark: Bool
    /// Widgets get fewer, larger particles so they read at small sizes.
    let compact: Bool
    /// Where the Sun sits on the dial; clear-sky rays fan out from here.
    let sun: CGPoint

    var strength: Double { (1 - fade) * (alwaysDark ? 0.6 : 1) }

    func draw(in ctx: inout GraphicsContext) {
        guard strength > 0.02 else { return }
        var layer = ctx
        layer.clip(to: Path(ellipseIn: CGRect(x: C.x - R * 0.93, y: C.y - R * 0.93, width: R * 1.86, height: R * 1.86)))
        switch category {
        case .clear: sunbeams(&layer)
        case .partlyCloudy: clouds(&layer, count: 3, opacity: 0.30)
        case .overcast: clouds(&layer, count: 5, opacity: 0.42)
        case .mist: fog(&layer)
        case .rain: rain(&layer, heavy: false)
        case .snow: snow(&layer)
        case .storm:
            clouds(&layer, count: 4, opacity: 0.45, stormy: true)
            rain(&layer, heavy: true)
            // Lightning strikes in front of the hands: DialRenderer.drawGlassLightning.
        }
    }

    // MARK: Particles

    /// Deterministic 0..<1 values for particle `i`, independent per channel.
    func rand(_ i: Int, _ channel: Int) -> Double {
        let a = UInt64(bitPattern: Int64(i)) &* 2_654_435_761
        let b = UInt64(bitPattern: Int64(channel)) &* 40_503
        var x = a &+ b
        x ^= x >> 13; x = x &* 0x5BD1_E995; x ^= x >> 15
        return Double(x % 10_000) / 10_000
    }

    func wrap(_ v: Double, _ n: Double) -> Double {
        let r = v.truncatingRemainder(dividingBy: n)
        return r < 0 ? r + n : r
    }

    /// Position of particle `i` falling at `speed` (diameters per second) with horizontal `drift`.
    func fall(_ i: Int, speed: Double, drift: Double, sway: Double = 0) -> CGPoint {
        let span = Double(R) * 2.2
        let x = rand(i, 1) * span + drift * phase * Double(R) + sin(phase * (0.6 + rand(i, 4)) + Double(i)) * sway * Double(R)
        let y = rand(i, 2) * span + speed * phase * Double(R) * (0.75 + rand(i, 3) * 0.5)
        return CGPoint(x: C.x - R * 1.1 + CGFloat(wrap(x, span)), y: C.y - R * 1.1 + CGFloat(wrap(y, span)))
    }

    // MARK: Snow: six-armed flakes of mixed size, drifting and swaying

    func snow(_ ctx: inout GraphicsContext) {
        let count = compact ? 26 : 70
        let ink = dark ? Color.white : Color(hex: 0x7B95B8)
        let glow = dark ? Color(hex: 0xCFE3FF) : Color.white
        for i in 0..<count {
            let p = fall(i, speed: 0.10, drift: 0.02, sway: 0.03)
            let near = rand(i, 5)
            let r = R * CGFloat((compact ? 0.030 : 0.014) + near * (compact ? 0.030 : 0.022))
            let alpha = (0.55 + near * 0.45) * strength
            var c = ctx
            c.opacity = alpha
            c.translateBy(x: p.x, y: p.y)
            c.rotate(by: .radians(phase * (rand(i, 6) - 0.5) + Double(i)))
            c.fill(Path(ellipseIn: CGRect(x: -r * 1.2, y: -r * 1.2, width: r * 2.4, height: r * 2.4)),
                   with: .radialGradient(Gradient(colors: [glow.opacity(0.5), .clear]), center: .zero,
                                         startRadius: 0, endRadius: r * 1.2))
            var flake = Path()
            for k in 0..<6 {
                let a = Double(k) * .pi / 3
                let tip = CGPoint(x: r * cos(a), y: r * sin(a))
                flake.move(to: .zero); flake.addLine(to: tip)
                // Little side barbs make it read as a snowflake, not a dot.
                let mid = CGPoint(x: tip.x * 0.55, y: tip.y * 0.55)
                for side in [-1.0, 1.0] {
                    let b = a + side * 0.7
                    flake.move(to: mid)
                    flake.addLine(to: CGPoint(x: mid.x + r * 0.35 * cos(b), y: mid.y + r * 0.35 * sin(b)))
                }
            }
            c.stroke(flake, with: .color(ink), style: StrokeStyle(lineWidth: max(1, r * 0.16), lineCap: .round))
        }
        // Snow settling on the glass, drift included, is drawn over the hands: DialRenderer.drawGlassSnow.
    }

    // MARK: Rain: slanted teardrops, splashes on the bottom rim, beads on the glass

    func rain(_ ctx: inout GraphicsContext, heavy: Bool) {
        let count = (compact ? 22 : 60) + (heavy ? (compact ? 12 : 40) : 0)
        let col = dark ? Color(hex: 0x9CC8FF) : Color(hex: 0x3D6FB6)
        let slant = heavy ? 0.28 : 0.16
        for i in 0..<count {
            let p = fall(i, speed: heavy ? 1.5 : 1.0, drift: -slant)
            let near = rand(i, 5)
            let len = R * CGFloat((compact ? 0.10 : 0.07) + near * 0.06)
            let w = R * CGFloat((compact ? 0.014 : 0.008) + near * 0.006)
            var c = ctx
            c.opacity = (0.45 + near * 0.5) * strength
            c.translateBy(x: p.x, y: p.y)
            c.rotate(by: .radians(slant))
            // Teardrop: round head at the bottom, tapering streak above.
            var drop = Path()
            drop.move(to: CGPoint(x: 0, y: -len))
            drop.addQuadCurve(to: CGPoint(x: w, y: 0), control: CGPoint(x: w * 0.4, y: -len * 0.3))
            drop.addArc(center: .zero, radius: w, startAngle: .zero, endAngle: .degrees(180), clockwise: false)
            drop.addQuadCurve(to: CGPoint(x: 0, y: -len), control: CGPoint(x: -w * 0.4, y: -len * 0.3))
            c.fill(drop, with: .linearGradient(Gradient(colors: [col.opacity(0), col]),
                                               startPoint: CGPoint(x: 0, y: -len), endPoint: .zero))
        }
        // Splash rings where drops hit the bottom rim.
        let splashes = compact ? 4 : 9
        for i in 0..<splashes {
            let life = wrap(phase * 1.3 + rand(i, 7), 1)
            let x = C.x + R * CGFloat(rand(i, 8) * 1.3 - 0.65)
            let y = C.y + R * CGFloat(0.80 + rand(i, 9) * 0.08)
            let rr = R * CGFloat(0.02 + life * (compact ? 0.07 : 0.05))
            var c = ctx
            c.opacity = (1 - life) * 0.7 * strength
            c.stroke(Path(ellipseIn: CGRect(x: x - rr, y: y - rr * 0.35, width: rr * 2, height: rr * 0.7)),
                     with: .color(col), lineWidth: max(1, R * 0.006))
        }
        // Drops stuck to the crystal are drawn over the hands: DialRenderer.drawGlassRain.
    }

    // MARK: Clouds: soft puffy shapes drifting slowly across

    func clouds(_ ctx: inout GraphicsContext, count: Int, opacity: Double, stormy: Bool = false) {
        let col = stormy ? Color(hex: 0x4A5468) : dark ? Color(hex: 0x8E9BB2) : Color.white
        let shade = stormy ? Color(hex: 0x2E3546) : dark ? Color(hex: 0x5F6B82) : Color(hex: 0xC9D2DE)
        for i in 0..<count {
            let span = Double(R) * 3
            let x = C.x - R * 1.5 + CGFloat(wrap(rand(i, 1) * span + phase * Double(R) * 0.02 * (1 + rand(i, 2)), span))
            let y = C.y - R * 0.70 + R * CGFloat(i) * (1.2 / CGFloat(count))
            let s = R * CGFloat(0.20 + rand(i, 3) * 0.14) * (compact ? 1.2 : 1)
            var puff = Path()
            for (dx, dy, r) in [(-0.9, 0.15, 0.55), (-0.35, -0.25, 0.75), (0.35, -0.15, 0.65), (0.95, 0.15, 0.5), (0, 0.25, 0.7)] {
                puff.addEllipse(in: CGRect(x: x + s * CGFloat(dx - r), y: y + s * CGFloat(dy - r),
                                           width: s * CGFloat(r * 2), height: s * CGFloat(r * 2)))
            }
            var c = ctx
            c.opacity = opacity * strength
            c.fill(puff, with: .linearGradient(Gradient(colors: [col, shade]),
                                               startPoint: CGPoint(x: x, y: y - s), endPoint: CGPoint(x: x, y: y + s)))
        }
    }

    // MARK: Fog: wide horizontal banks drifting at different speeds

    func fog(_ ctx: inout GraphicsContext) {
        let col = dark ? Color(hex: 0xB6C2D4) : Color(hex: 0xF4F6F9)
        var c = ctx
        // Blurred overlapping ellipses read as rolling fog banks rather than flat stripes.
        c.addFilter(.blur(radius: R * 0.06))
        c.opacity = 0.75 * strength
        for i in 0..<7 {
            let y = C.y - R * 0.70 + R * CGFloat(i) * 0.24
            let drift = CGFloat(sin(phase * 0.15 * (1 + Double(i) * 0.3) + Double(i) * 1.9)) * R * 0.3
            let w = R * CGFloat(1.1 + rand(i, 1) * 0.8)
            let h = R * CGFloat(0.12 + rand(i, 2) * 0.08)
            let x = C.x + drift + R * CGFloat(rand(i, 3) - 0.5) * 0.8
            c.fill(Path(ellipseIn: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h)), with: .color(col))
        }
    }

    // MARK: Clear: warm rays from the Sun (cool, fainter rays at night)

    func sunbeams(_ ctx: inout GraphicsContext) {
        var c = ctx
        c.opacity = (dark ? 0.10 : 0.26) * strength
        let rays = 12
        let turn = phase * 0.02
        for k in 0..<rays {
            let a = Double(k) / Double(rays) * 2 * .pi + turn
            var ray = Path()
            ray.move(to: sun)
            ray.addLine(to: CGPoint(x: sun.x + R * 2 * CGFloat(cos(a - 0.07)), y: sun.y + R * 2 * CGFloat(sin(a - 0.07))))
            ray.addLine(to: CGPoint(x: sun.x + R * 2 * CGFloat(cos(a + 0.07)), y: sun.y + R * 2 * CGFloat(sin(a + 0.07))))
            ray.closeSubpath()
            c.fill(ray, with: .radialGradient(Gradient(colors: [(dark ? Color(hex: 0xB9CCF0) : Color(hex: 0xFFD98A)), .clear]),
                                               center: sun, startRadius: R * 0.05, endRadius: R * 1.4))
        }
    }
}
