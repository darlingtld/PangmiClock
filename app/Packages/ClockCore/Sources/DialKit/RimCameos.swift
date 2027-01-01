import ClockCore
import SwiftUI

// MARK: Rim Cameos (8 mid-minute micro-events, 12s..50s, <= 4 elements · spec §2.4)

extension Companions {
    func drawCameo(_ ctx: inout GraphicsContext, active: ActiveCameo, actor: SecondHandActor,
                   handDeg: Double, seconds s: Double, ambientPhase t: Double, night: Bool,
                   weather: WeatherFace = .offline) {
        guard active.opacity > 0.01 else { return }
        var c = ctx
        c.opacity *= active.opacity

        switch active.cameo {
        case .cat:
            if let gap = active.catGap {
                drawCat(&c, atDeg: handDeg - mouseBehindDegrees - gap, stride: s * 1.5,
                        leap: active.catLeap, opacity: 1, night: night,
                        swatKoi: actor == .koi && active.progress > 0.45 && active.progress < 0.65, t: t)
            }
        case .escort:
            drawEscort(&c, progress: active.progress, handDeg: handDeg, t: t, season: active.season)
        case .nightSpark:
            drawNightSpark(&c, progress: active.progress, handDeg: handDeg, t: t)
        case .seasonal:
            drawSeasonalDrift(&c, progress: active.progress, handDeg: handDeg, t: t, season: active.season, weather: weather)
        case .crane:
            drawOrigamiCrane(&c, progress: active.progress, handDeg: handDeg, t: t)
        case .hitchhiker:
            drawHitchhiker(&c, progress: active.progress, handDeg: handDeg)
        case .ripple:
            drawRaindropRipple(&c, progress: active.progress, handDeg: handDeg, t: t)
        case .lantern:
            drawFestivalLantern(&c, progress: active.progress, handDeg: handDeg, t: t, festival: active.festival)
        }
    }

    // MARK: 1. Stalking Cat (Field Mouse chase & Pond Koi ripple swat)

    var catSize: CGFloat { mouseSize * 1.9 }

    func drawCat(_ ctx: inout GraphicsContext, atDeg deg: Double, stride: Double, leap: Double,
                 opacity: Double, night: Bool, swatKoi: Bool = false, t: Double = 0) {
        let u = catSize
        var c = ctx
        c.opacity *= opacity
        c.translateBy(x: C.x, y: C.y)
        c.rotate(by: .degrees(deg))
        c.translateBy(x: 0, y: -Self.mouseRadius * R)
        c.scaleBy(x: 1, y: -1)
        let phase = stride * 2 * .pi
        c.translateBy(x: 0, y: 0.42 * mouseSize - 0.45 * u - u * (0.03 * abs(sin(phase)) + 0.35 * leap))
        c.rotate(by: .radians(0.04 - 0.25 * leap))

        let fur = night ? Color(hex: 0x23232B) : Color(hex: 0xE0954A)
        let furShade = night ? Color(hex: 0x15151B) : Color(hex: 0xB86F2E)
        let rim = night ? Color(hex: 0x7A8196) : Color(hex: 0x8A5426)
        let belly = night ? Color(hex: 0x34343E) : Color(hex: 0xF5D2A8)
        let pink = Color(hex: 0xE58A9A)
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * u, y: y * u) }
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
            Path(ellipseIn: CGRect(x: (x - rx) * u, y: (y - ry) * u, width: rx * 2 * u, height: ry * 2 * u))
        }
        func tri(_ a: (Double, Double), _ b: (Double, Double), _ d: (Double, Double)) -> Path {
            var path = Path()
            path.addLines([p(a.0, a.1), p(b.0, b.1), p(d.0, d.1)])
            path.closeSubpath()
            return path
        }
        func limb(_ from: CGPoint, _ to: CGPoint, _ color: Color) {
            var l = Path()
            l.move(to: from); l.addLine(to: to)
            c.stroke(l, with: .color(rim), style: StrokeStyle(lineWidth: u * 0.14, lineCap: .round))
            c.stroke(l, with: .color(color), style: StrokeStyle(lineWidth: u * 0.10, lineCap: .round))
        }

        var tail = Path()
        tail.move(to: p(-0.55, -0.05))
        tail.addCurve(to: p(-1.0, -0.58 + 0.10 * sin(phase * 0.5)), control1: p(-0.88, 0.05), control2: p(-1.12, -0.28))
        c.stroke(tail, with: .color(rim), style: StrokeStyle(lineWidth: u * 0.15, lineCap: .round))
        c.stroke(tail, with: .color(fur), style: StrokeStyle(lineWidth: u * 0.11, lineCap: .round))

        if swatKoi {
            limb(p(-0.35, 0.12), p(-0.38, 0.44), furShade)
            limb(p(0.38, 0.10), p(0.95, -0.14 * sin(t * 25)), fur)
        } else if leap > 0.2 {
            limb(p(-0.40, 0.10), p(-0.95, 0.25), furShade)
            limb(p(-0.30, 0.12), p(-0.88, 0.32), fur)
            limb(p(0.40, 0.08), p(0.98, 0.08), furShade)
            limb(p(0.45, 0.10), p(1.02, 0.18), fur)
        } else {
            for (x, offset, shade) in [(-0.38, 0.0, true), (-0.30, Double.pi, false), (0.38, Double.pi / 2, true), (0.46, 3 * Double.pi / 2, false)] {
                let a = phase + offset
                limb(p(x, 0.12), p(x + 0.2 * sin(a), 0.45 - 0.08 * max(0, cos(a))), shade ? furShade : fur)
            }
        }

        c.fill(oval(0, 0.02, 0.62, 0.27), with: .color(fur))
        c.stroke(oval(0, 0.02, 0.62, 0.27), with: .color(rim), lineWidth: u * 0.025)
        c.fill(oval(0.05, 0.13, 0.42, 0.12), with: .color(belly))
        if !night {
            for x in [-0.32, -0.08, 0.16] {
                var stripe = Path()
                stripe.move(to: p(x, -0.24))
                stripe.addQuadCurve(to: p(x + 0.06, 0.0), control: p(x + 0.11, -0.12))
                c.stroke(stripe, with: .color(Color(hex: 0xA85F24)), style: StrokeStyle(lineWidth: u * 0.06, lineCap: .round))
            }
        }

        for ear in [tri((0.48, -0.34), (0.52, -0.62), (0.66, -0.42)), tri((0.70, -0.44), (0.86, -0.62), (0.88, -0.32))] {
            c.fill(ear, with: .color(fur))
            c.stroke(ear, with: .color(rim), lineWidth: u * 0.025)
        }
        c.fill(tri((0.53, -0.40), (0.55, -0.54), (0.62, -0.43)), with: .color(pink.opacity(0.8)))
        c.fill(oval(0.66, -0.20, 0.27, 0.26), with: .color(fur))
        c.stroke(oval(0.66, -0.20, 0.27, 0.26), with: .color(rim), lineWidth: u * 0.025)
        c.fill(oval(0.84, -0.11, 0.12, 0.09), with: .color(belly))
        c.fill(tri((0.92, -0.20), (0.99, -0.20), (0.955, -0.15)), with: .color(pink))

        let eye = night ? Color(hex: 0xF2E14C) : Color(hex: 0x8BC34A)
        let wide = leap > 0.2
        var e = c
        if night { e.addFilter(.shadow(color: eye.opacity(0.9), radius: u * 0.06)) }
        e.fill(oval(0.74, -0.24, wide ? 0.08 : 0.075, wide ? 0.08 : 0.055), with: .color(eye))
        c.fill(oval(0.755, -0.24, wide ? 0.035 : 0.016, wide ? 0.06 : 0.05), with: .color(Color(hex: 0x141820)))

        var whiskers = Path()
        for (y0, y1) in [(-0.12, -0.18), (-0.10, -0.08), (-0.08, 0.02)] {
            whiskers.move(to: p(0.90, y0)); whiskers.addLine(to: p(1.14, y1))
        }
        c.stroke(whiskers, with: .color(night ? Color(hex: 0xA6ACBC) : Color.white.opacity(0.9)),
                 style: StrokeStyle(lineWidth: max(0.6, u * 0.012), lineCap: .round))
    }

    // MARK: 2. Dragonfly / Butterfly Escort

    func drawEscort(_ ctx: inout GraphicsContext, progress: Double, handDeg: Double, t: Double, season: DialSeason) {
        let u = mouseSize
        let isDragonfly = season == .summer
        let arc = sin(progress * .pi)
        let pt = polar(0.89 - 0.14 * CGFloat(arc), handDeg + 12 - 22 * progress)
        var c = ctx
        c.translateBy(x: pt.x, y: pt.y)
        c.rotate(by: .degrees(handDeg - 10))
        let flap = abs(sin(t * (isDragonfly ? 34 : 16)))
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
            Path(ellipseIn: CGRect(x: (x - rx) * u, y: (y - ry) * u, width: rx * 2 * u, height: ry * 2 * u))
        }

        if isDragonfly {
            fillOutlined(&c, oval(-0.08, 0, 0.42, 0.055), fill: Color(hex: 0x5BB7C5))
            for side in [-1.0, 1.0] {
                var wc = c
                wc.translateBy(x: 0.08 * u, y: CGFloat(side * (0.24 * (0.4 + 0.6 * flap))) * u)
                wc.rotate(by: .radians(side * 0.2))
                fillOutlined(&wc, oval(0, 0, 0.11, 0.28 * (0.4 + 0.6 * flap)), fill: Color(hex: 0xD8F2F7).opacity(0.75))
            }
        } else {
            for side in [-1.0, 1.0] {
                var wc = c
                wc.translateBy(x: 0.08 * u, y: CGFloat(side * (0.22 * (0.3 + 0.7 * flap))) * u)
                wc.rotate(by: .radians(side * 0.25))
                fillOutlined(&wc, oval(0, 0, 0.22, 0.20 * (0.3 + 0.7 * flap)), fill: Color(hex: 0xE39D46))
            }
            c.fill(oval(0, 0, 0.24, 0.05), with: .color(Color(hex: 0x242A34)))
        }
    }

    // MARK: 3. Rim Shooting Star & Companion Fireflies (4 elements total)

    func drawNightSpark(_ ctx: inout GraphicsContext, progress: Double, handDeg: Double, t: Double) {
        let u = mouseSize
        let starDeg = handDeg + 36 - progress * 62
        let head = polar(0.87, starDeg), tail = polar(0.87, starDeg + 14)
        var streak = Path()
        streak.move(to: tail); streak.addLine(to: head)
        ctx.stroke(streak, with: .color(Color(hex: 0xFFE496)), style: StrokeStyle(lineWidth: max(1.2, u * 0.05), lineCap: .round))
        let hr = u * 0.075
        ctx.fill(Path(ellipseIn: CGRect(x: head.x - hr, y: head.y - hr, width: hr * 2, height: hr * 2)),
                 with: .color(Color(hex: 0xFFF2C2)))

        for k in 0..<3 {
            let fp = polar(0.76 + 0.05 * CGFloat(sin(t * 2 + Double(k) * 2)), handDeg - 6 + Double(k) * 7 + 4 * sin(t * 3 + Double(k)))
            var fc = ctx
            fc.opacity *= 0.45 + 0.55 * abs(sin(t * 4 + Double(k)))
            let r = u * 0.06
            fc.fill(Path(ellipseIn: CGRect(x: fp.x - r * 2, y: fp.y - r * 2, width: r * 4, height: r * 4)),
                    with: .radialGradient(Gradient(colors: [Color(hex: 0xFFE488).opacity(0.8), .clear]),
                                          center: fp, startRadius: 0, endRadius: r * 2))
            fc.fill(Path(ellipseIn: CGRect(x: fp.x - r, y: fp.y - r, width: r * 2, height: r * 2)), with: .color(Color(hex: 0xFFF2B2)))
        }
    }

    // MARK: 4. Seasonal Drift (24 Solar Terms · strictly 4 elements)

    func drawSeasonalDrift(_ ctx: inout GraphicsContext, progress: Double, handDeg: Double, t: Double,
                           season: DialSeason, weather: WeatherFace = .offline) {
        let u = mouseSize
        let offline = weather.freshness == .unavailable
        let forceSnow = !offline && weather.category == .snow
        let forceSand = !offline && weather.atmosphere.airQuality.dustTier != nil
        let effectiveSeason: DialSeason = forceSnow ? .winter : season
        let pal: Color = if forceSand {
            theme.isDark ? Color(hex: 0xE0B670) : Color(hex: 0xA87638)
        } else {
            switch effectiveSeason {
            case .spring: Color(hex: 0xF2B5C4)
            case .summer: Color(hex: 0xF4F6FA)
            case .autumn: Color(hex: 0xD96B38)
            case .winter: Color(hex: 0xCFE6FF)
            }
        }

        for k in 0..<4 {
            let pt = polar(0.66 + 0.055 * CGFloat(k) + 0.02 * CGFloat(sin(t * 2 + Double(k))),
                           handDeg + 24 - progress * 42 + Double(k) * 6)
            var pc = ctx
            pc.translateBy(x: pt.x, y: pt.y)
            pc.rotate(by: .radians(t * 1.8 + Double(k) * 1.4))
            if forceSand {
                fillOutlined(&pc, Path(ellipseIn: CGRect(x: -0.10 * u, y: -0.07 * u, width: 0.20 * u, height: 0.14 * u)), fill: pal)
                continue
            }
            switch effectiveSeason {
            case .winter:
                var star = Path()
                for a in 0..<3 {
                    let ang = Double(a) * .pi / 3
                    star.move(to: CGPoint(x: -0.14 * u * cos(ang), y: -0.14 * u * sin(ang)))
                    star.addLine(to: CGPoint(x: 0.14 * u * cos(ang), y: 0.14 * u * sin(ang)))
                }
                pc.stroke(star, with: .color(theme.isDark ? pal : Color(hex: 0x5F8FBF)),
                          style: StrokeStyle(lineWidth: max(1, u * 0.045), lineCap: .round))
            case .summer:
                var stem = Path()
                stem.move(to: CGPoint(x: 0, y: 0.14 * u)); stem.addLine(to: CGPoint(x: 0, y: -0.04 * u))
                pc.stroke(stem, with: .color(theme.isDark ? Color(hex: 0xEAF0F8) : Color(hex: 0x6C7A8C)), lineWidth: max(0.8, u * 0.035))
                fillOutlined(&pc, Path(ellipseIn: CGRect(x: -0.10 * u, y: -0.18 * u, width: 0.20 * u, height: 0.20 * u)), fill: pal)
            case .spring, .autumn:
                fillOutlined(&pc, Path(ellipseIn: CGRect(x: -0.15 * u, y: -0.08 * u, width: 0.30 * u, height: 0.16 * u)), fill: pal)
            }
        }
    }

    // MARK: 5. Origami Crane Companion

    func drawOrigamiCrane(_ ctx: inout GraphicsContext, progress: Double, handDeg: Double, t: Double) {
        let u = mouseSize
        let arc = sin(progress * .pi)
        let pt = polar(0.89 - 0.13 * CGFloat(arc), handDeg + 16 - 10 * progress)
        var c = ctx
        c.translateBy(x: pt.x, y: pt.y)
        c.rotate(by: .degrees(handDeg + 5))
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * u, y: y * u) }
        let flap = sin(t * 10) * 0.24

        var body = Path()
        body.addLines([p(0.45, -0.08), p(0.14, 0.06), p(-0.42, -0.18), p(-0.12, 0.12)])
        body.closeSubpath()
        fillOutlined(&c, body, fill: Color(hex: 0xF8F5EE))

        var wing = Path()
        wing.addLines([p(0.10, 0.02), p(-0.10, -0.42 + flap), p(-0.22, 0.04)])
        wing.closeSubpath()
        fillOutlined(&c, wing, fill: Color(hex: 0xFFFFFF))
        c.fill(Path(ellipseIn: CGRect(x: 0.28 * u, y: -0.08 * u, width: 0.08 * u, height: 0.08 * u)), with: .color(DialTheme.vermilion))
    }

    // MARK: 6. Baton Hitchhiker (Miniature Ladybug)

    func drawHitchhiker(_ ctx: inout GraphicsContext, progress: Double, handDeg: Double) {
        let u = mouseSize
        let batonDeg = ((handDeg + (0.5 - progress) * 32) / 30).rounded() * 30
        let pt = polar(0.84, batonDeg)
        var c = ctx
        c.translateBy(x: pt.x, y: pt.y)
        c.rotate(by: .degrees(batonDeg))

        fillOutlined(&c, Path(ellipseIn: CGRect(x: -0.15 * u, y: -0.15 * u, width: 0.30 * u, height: 0.30 * u)), fill: DialTheme.vermilion)
        c.fill(Path(ellipseIn: CGRect(x: -0.07 * u, y: -0.21 * u, width: 0.14 * u, height: 0.14 * u)), with: .color(Color(hex: 0x1A2029)))
        for (dx, dy) in [(-0.05, 0.0), (0.06, -0.03), (0.02, 0.07)] {
            c.fill(Path(ellipseIn: CGRect(x: (dx - 0.025) * u, y: (dy - 0.025) * u, width: 0.05 * u, height: 0.05 * u)),
                   with: .color(Color(hex: 0x1A2029)))
        }
    }

    // MARK: 7. Raindrop Ripple (2 concentric rings)

    func drawRaindropRipple(_ ctx: inout GraphicsContext, progress: Double, handDeg: Double, t: Double) {
        let u = mouseSize
        let pt = polar(0.77, handDeg + 9 - progress * 12)
        for k in 0..<2 {
            let ring = (t * 0.9 + Double(k) * 0.5).truncatingRemainder(dividingBy: 1)
            let r = (0.10 + ring * 0.42) * u
            var rc = ctx
            rc.opacity *= (1 - ring) * 0.75
            rc.stroke(Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)),
                      with: .color(DialTheme.cobalt), lineWidth: max(1, u * 0.042))
        }
    }

    // MARK: 8. Festival Sky Lantern (Offline lunar & Winter Solstice)

    func drawFestivalLantern(_ ctx: inout GraphicsContext, progress: Double, handDeg: Double, t: Double,
                             festival: DialFestival?) {
        let u = mouseSize
        let pt = polar(0.85 - 0.04 * CGFloat(sin(progress * .pi)), handDeg + 18 - progress * 28)
        var c = ctx
        c.translateBy(x: pt.x, y: pt.y)
        c.rotate(by: .radians(sin(t * 2.2) * 0.08))

        let glow = Color(hex: 0xFFC462)
        c.fill(Path(ellipseIn: CGRect(x: -0.55 * u, y: -0.55 * u, width: 1.10 * u, height: 1.10 * u)),
               with: .radialGradient(Gradient(colors: [glow.opacity(0.65), .clear]), center: .zero, startRadius: 0, endRadius: 0.55 * u))

        let bodyCol: Color = festival == .winterSolstice ? DialTheme.gold : Color(hex: 0xE5673E)
        fillOutlined(&c, Path(roundedRect: CGRect(x: -0.18 * u, y: -0.24 * u, width: 0.36 * u, height: 0.42 * u), cornerRadius: 0.14 * u),
                     fill: bodyCol)
        c.fill(Path(CGRect(x: -0.10 * u, y: -0.28 * u, width: 0.20 * u, height: 0.05 * u)), with: .color(DialTheme.gold))
        c.fill(Path(CGRect(x: -0.10 * u, y: 0.18 * u, width: 0.20 * u, height: 0.05 * u)), with: .color(DialTheme.gold))
    }
}
