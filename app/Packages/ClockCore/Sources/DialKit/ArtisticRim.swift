import ClockCore
import SwiftUI

// MARK: Variant A · Astrolabe & 5-Style Artistic Rim (spec §1.3)

extension DialRenderer {
    /// Shortest angular distance in degrees (0...180).
    private func rimAngleDiff(_ a: Double, _ b: Double) -> Double {
        let d = (a - b + 540).truncatingRemainder(dividingBy: 360)
        return abs((d < 0 ? d + 360 : d) - 180)
    }

    private var rimSecondDeg: Double {
        frame.isPreview ? 0 : frame.seconds * 6
    }

    private var rimPhase: Double {
        frame.motion == .still ? 0 : frame.ambientPhase
    }

    /// Dynamic artistic outer halo painted into the pure-black surround (`0.985R..1.11R`),
    /// adapting to the active `HandStyle`, real solar altitude/azimuth, and live bezel scrubbing.
    /// Full-screen color app only; widgets and StandBy monochrome stay edge-to-edge and clean.
    func drawOuterHalo(_ ctx: inout GraphicsContext) {
        guard frame.surface == .app, !mono else { return }

        let weatherMode = AtmosphericOptics.rimWeatherMode(for: frame.weather)
        let fade = 1 - frame.weather.desaturation
        let speedScale: Double = switch weatherMode {
        case .gale: 1.4
        case .icy: 1.2
        default: 1.0
        }
        let t = rimPhase * speedScale
        let secDeg = rimSecondDeg
        let alt = frame.sky.sunAltitude
        let sunDeg = frame.sky.sunHourAngle * 15
        let breath = 0.85 + 0.15 * sin(t * 1.1)

        // All 5 HandStyle outer-halo geometries stay intact; only 4 high-signal severe extremes modulate them (spec §1.2).
        var haloCtx = ctx
        if weatherMode == .storm {
            haloCtx.opacity = 1 - 0.28 * fade // 0.72× steady dim at full freshness
        } else if weatherMode == .dust {
            haloCtx.opacity = 1 - 0.16 * fade // softened specular edge in severe/blowing dust
        }

        switch frame.handStyle {
        case .observatory:
            drawObservatoryHalo(&haloCtx, t: t, secDeg: secDeg, alt: alt, sunDeg: sunDeg, breath: breath)
        case .inkBrush:
            drawInkBrushHalo(&haloCtx, t: t, secDeg: secDeg)
        case .oilPainting:
            drawOilPaintingHalo(&haloCtx, t: t, secDeg: secDeg, alt: alt)
        case .artDeco:
            drawArtDecoHalo(&haloCtx, t: t, secDeg: secDeg)
        case .bauhaus:
            drawBauhausHalo(&haloCtx, t: t, secDeg: secDeg)
        }

        // Restrained outer-halo severe-weather accent overlays (`0.985R..1.08R`).
        if fade > 0.02 {
            switch weatherMode {
            case .storm:
                let flash = frame.motion == .live ? Self.flicker(frame.ambientPhase) : 0.85
                if flash > 0.05 {
                    let (_, feet) = keeperGeometry(hourDeg: frame.handAngles().hour)
                    let strikeRight = feet.x <= C.x
                    var pulse = Path()
                    pulse.addArc(center: C, radius: R * 1.018,
                                 startAngle: .degrees(strikeRight ? -65 : 115),
                                 endAngle: .degrees(strikeRight ? 55 : 245), clockwise: false)
                    var pc = ctx
                    pc.addFilter(.blur(radius: R * 0.016))
                    pc.stroke(pulse, with: .color(Color(hex: 0xD2CEFF).opacity(0.62 * flash * fade)),
                              style: StrokeStyle(lineWidth: R * 0.020, lineCap: .round))
                }
            case .icy:
                ctx.fill(circle(C, R * 1.095), with: .radialGradient(Gradient(stops: [
                    .init(color: .clear, location: 0.88),
                    .init(color: Color(hex: 0xCCE2FF).opacity(0.24 * fade * breath), location: 0.92),
                    .init(color: .clear, location: 1.0),
                ]), center: C, startRadius: 0, endRadius: R * 1.095))
            case .dust:
                ctx.fill(circle(C, R * 1.095), with: .radialGradient(Gradient(stops: [
                    .init(color: .clear, location: 0.88),
                    .init(color: Color(hex: 0xC89650).opacity(0.28 * fade), location: 0.92),
                    .init(color: .clear, location: 1.0),
                ]), center: C, startRadius: 0, endRadius: R * 1.095))
            case .gale, .none:
                break
            }
        }

        // Interactive Time-Scrubbing bezel feedback glow at 0.996R.
        if frame.scrubPulse > 0.02 {
            var sc = ctx
            sc.addFilter(.blur(radius: R * 0.014))
            sc.stroke(circle(C, R * 0.996),
                      with: .color(Color(hex: 0xF4D282).opacity(0.65 * frame.scrubPulse)),
                      lineWidth: R * 0.012)
        }
    }

    // MARK: 1. Observatory · Solar Corona & Nocturnal Aurora Astrolabe Halo

    private func drawObservatoryHalo(_ ctx: inout GraphicsContext, t: Double, secDeg: Double,
                                     alt: Double, sunDeg: Double, breath: Double) {
        let warm = alt >= -4
        let hueA = warm ? (alt < 12 ? Color(hex: 0xF49E5C) : Color(hex: 0xE8CC84)) : Color(hex: 0x5C9EEE)
        let hueB = warm ? Color(hex: 0xDAB062) : Color(hex: 0x88D8E8)

        // Soft breathing radial corona outside 0.975R..1.115R.
        ctx.fill(circle(C, R * 1.115), with: .radialGradient(Gradient(stops: [
            .init(color: .clear, location: 0.86),
            .init(color: hueA.opacity(0.42 * breath), location: 0.89),
            .init(color: hueB.opacity(0.16 * breath), location: 0.95),
            .init(color: .clear, location: 1.0),
        ]), center: C, startRadius: 0, endRadius: R * 1.115))

        // Directional solar flare / nocturnal aurora ribbons locked to real Sun & Moon azimuths (single filtered layer).
        let layers = warm ? 2 : 3
        ctx.drawLayer { gc in
            gc.addFilter(.shadow(color: warm ? Color(hex: 0xF2B863) : Color(hex: 0x7DD3FC), radius: R * 0.025))
            for k in 0..<layers {
                let centerDeg = (sunDeg + sin(t * (0.28 + Double(k) * 0.12) + Double(k) * 2.1) * 18 + (k == 1 ? 180 : 0))
                    .truncatingRemainder(dividingBy: 360)
                let span = warm ? Double(58 + k * 14) : Double(72 + k * 18)
                let rArc = R * (1.008 + CGFloat(k) * 0.017 + 0.004 * CGFloat(sin(t * 1.6 + Double(k))))
                var arc = Path()
                arc.addArc(center: C, radius: rArc,
                           startAngle: .degrees(centerDeg - span / 2 - 90),
                           endAngle: .degrees(centerDeg + span / 2 - 90), clockwise: false)
                let col: Color = k == 0
                    ? (warm ? Color(hex: 0xFFD48A).opacity(0.68) : Color(hex: 0x87E0FF).opacity(0.58))
                    : (warm ? Color(hex: 0xDCAF69).opacity(0.34) : Color(hex: 0x9B82F5).opacity(0.36))
                gc.stroke(arc, with: .color(col),
                          style: StrokeStyle(lineWidth: R * (0.012 - CGFloat(k) * 0.0025), lineCap: .round))
            }
        }

        // Fine outer astrolabe orbit track + 12 starlight nodes brightening near the sweeping second hand.
        ctx.stroke(circle(C, R * 1.032),
                   with: .color((warm ? Color(hex: 0xD6B87A) : Color(hex: 0xA5CDF5)).opacity(0.26)),
                   lineWidth: max(0.8, R * 0.0026))
        for i in 0..<12 {
            let deg = Double(i) * 30 + frame.bezelRotation * 0.35
            let p = polar(1.032, deg)
            let nearSec = frame.motion == .live && !frame.isPreview ? max(0, 1 - rimAngleDiff(deg, secDeg) / 28) : 0
            let col = warm ? Color(hex: 0xF8DC94).opacity(0.32 + 0.65 * nearSec)
                           : Color(hex: 0xCDECFF).opacity(0.28 + 0.70 * nearSec)
            ctx.fill(circle(p, R * (0.0055 + 0.005 * CGFloat(nearSec))), with: .color(col))
        }
    }

    // MARK: 2. Ink Brush · Flowing Shan-Shui Celadon Wash + Vermilion Chop Seal

    private func drawInkBrushHalo(_ ctx: inout GraphicsContext, t: Double, secDeg: Double) {
        // Single offscreen blur pass for all 5 celadon wash arcs instead of 5 separate filter passes.
        ctx.drawLayer { ic in
            ic.addFilter(.blur(radius: R * 0.018))
            for k in 0..<5 {
                let drift = (t * (8 + Double(k) * 2.5) + Double(k) * 72).truncatingRemainder(dividingBy: 360)
                let span = 55 + 15 * sin(t + Double(k))
                let rArc = R * (1.018 + 0.012 * CGFloat(sin(t * 0.8 + Double(k))))
                var arc = Path()
                arc.addArc(center: C, radius: rArc, startAngle: .degrees(drift - 90),
                           endAngle: .degrees(drift + span - 90), clockwise: false)
                let col = k.isMultiple(of: 2) ? Color(hex: 0x549A9C).opacity(0.36) : Color(hex: 0x9AC6BA).opacity(0.24)
                ic.stroke(arc, with: .color(col),
                          style: StrokeStyle(lineWidth: R * (0.030 - CGFloat(k) * 0.003), lineCap: .round))
            }
        }
        if !frame.isPreview {
            let seal = polar(1.030, secDeg)
            let half = R * 0.015
            var sc = ctx
            sc.addFilter(.shadow(color: DialTheme.vermilion, radius: R * 0.02))
            sc.fill(Path(roundedRect: CGRect(x: seal.x - half, y: seal.y - half, width: half * 2, height: half * 2),
                         cornerRadius: R * 0.006),
                    with: .color(DialTheme.vermilion))
        }
    }

    // MARK: 3. Oil Painting · Swirling Starry-Night Impasto Dashes

    private func drawOilPaintingHalo(_ ctx: inout GraphicsContext, t: Double, secDeg: Double, alt: Double) {
        let night = alt < -3
        let palette: [Color] = night
            ? [Color(hex: 0x2D5DA8), Color(hex: 0x4F89D8), Color(hex: 0xE9C46A), Color(hex: 0x90C4F0)]
            : [Color(hex: 0xE9B45A), Color(hex: 0xD97B48), Color(hex: 0x5E92B8), Color(hex: 0xF2D898)]
        let count = 48
        for i in 0..<count {
            let deg = (Double(i) * (360.0 / Double(count)) + t * 5.5).truncatingRemainder(dividingBy: 360)
            let wave = sin(Double(i) * 0.8 + t * 2.2)
            let r0 = 1.008 + 0.022 * Double(i % 3) / 2.0 + 0.006 * wave
            let near = frame.motion == .live && !frame.isPreview ? max(0, 1 - rimAngleDiff(deg, secDeg) / 35) : 0
            var dash = Path()
            dash.addArc(center: C, radius: R * CGFloat(r0),
                        startAngle: .degrees(deg - 90), endAngle: .degrees(deg + 5.2 - 90), clockwise: false)
            ctx.stroke(dash, with: .color(palette[i % palette.count].opacity(0.42 + 0.48 * near)),
                       style: StrokeStyle(lineWidth: R * CGFloat(0.011 + 0.005 * near), lineCap: .round))
        }
    }

    // MARK: 4. Art Deco · Architectural Stepped Brass Sunburst Rays

    private func drawArtDecoHalo(_ ctx: inout GraphicsContext, t: Double, secDeg: Double) {
        let rays = 36
        for i in 0..<rays {
            let deg = Double(i) * 10 + t * 1.6 + frame.bezelRotation * 0.5
            let major = i.isMultiple(of: 3)
            let near = frame.motion == .live && !frame.isPreview ? max(0, 1 - rimAngleDiff(deg, secDeg) / 26) : 0
            let len = CGFloat((major ? 0.068 : 0.036) + 0.022 * near)
            var ray = Path()
            ray.move(to: polar(0.992, deg))
            ray.addLine(to: polar(0.992 + len, deg))
            let col = major ? Color(hex: 0xE4C06C).opacity(0.50 + 0.45 * near)
                            : DialTheme.gold.opacity(0.26 + 0.40 * near)
            ctx.stroke(ray, with: .color(col), lineWidth: max(1, R * (major ? 0.007 : 0.0032)))
        }
        ctx.stroke(circle(C, R * 1.030), with: .color(DialTheme.gold.opacity(0.45)), lineWidth: max(1, R * 0.0035))
    }

    // MARK: 5. Bauhaus · Orbiting Primary-Color Geometric Arcs

    private func drawBauhausHalo(_ ctx: inout GraphicsContext, t: Double, secDeg: Double) {
        let arcs: [(Color, Double, Double, CGFloat)] = [
            (DialTheme.cobalt, t * 9, 68, 1.022),
            (DialTheme.vermilion, secDeg - 18, 36, 1.022),
            (Color(hex: 0xE8B838), 180 - t * 6, 52, 1.044),
        ]
        for (col, startDeg, span, r) in arcs {
            var arc = Path()
            arc.addArc(center: C, radius: R * r,
                       startAngle: .degrees(startDeg - 90),
                       endAngle: .degrees(startDeg + span - 90), clockwise: false)
            ctx.stroke(arc, with: .color(col), style: StrokeStyle(lineWidth: R * 0.012, lineCap: .butt))
        }
        if !frame.isPreview {
            ctx.fill(circle(polar(1.044, secDeg), R * 0.012), with: .color(Color(hex: 0xF4EFE6)))
        }
    }

    // MARK: Engraved Astrolabe Rehaut Overlay (0.928R..0.985R)

    func drawAstrolabeRehaut(_ ctx: inout GraphicsContext) {
        guard !mono, frame.surface != .widgetCompact else { return }
        let secDeg = rimSecondDeg
        let liveSec = frame.surface == .app && frame.motion == .live && !frame.isPreview

        // 72 precision astrolabe ticks inside Rehaut (every 5°), rotating with bezel scrub.
        for i in 0..<72 {
            let deg = Double(i) * 5 + frame.bezelRotation
            let major = i.isMultiple(of: 6)
            let near = liveSec ? max(0, 1 - rimAngleDiff(deg, secDeg) / 18) : 0
            var tick = Path()
            tick.move(to: polar(major ? 0.936 : 0.952, deg))
            tick.addLine(to: polar(0.978, deg))
            let col: Color = near > 0.2
                ? Color(hex: 0xE8C470).opacity(0.35 + 0.65 * near)
                : (theme.isDark ? Color(hex: 0xD2E0F4).opacity(0.22) : Color(hex: 0x1F242D).opacity(0.20))
            ctx.stroke(tick, with: .color(col), lineWidth: max(0.7, R * (major ? 0.004 : 0.002)))
        }

        // Full-screen app adds the 8 cardinal Solar Terms + gliding luminous vernier jewel.
        guard frame.surface == .app else { return }

        let chinese = frame.printing?.language.isChinese ?? true
        let terms = chinese
            ? ["冬至", "立春", "春分", "立夏", "夏至", "立秋", "秋分", "立冬"]
            : ["WS", "LC", "VE", "LX", "SS", "LQ", "AE", "LD"]
        let termColor = theme.isDark ? Color(hex: 0xD8C08A).opacity(0.56) : Color(hex: 0x483E30).opacity(0.58)
        let termFont: Font = chinese
            ? Font.custom("Songti SC", size: max(7, R * 0.025)).weight(.medium)
            : .system(size: max(7, R * 0.024), weight: .medium, design: .serif)

        for i in 0..<8 {
            let deg = Double(i) * 45 + 22.5 + frame.bezelRotation
            let p = polar(0.956, deg)
            var tc = ctx
            tc.translateBy(x: p.x, y: p.y)
            tc.rotate(by: .degrees(deg))
            tc.draw(Text(terms[i]).font(termFont).dialColor(termColor), at: .zero)
        }

        if liveSec {
            let vp = polar(0.956, secDeg)
            var vc = ctx
            vc.addFilter(.shadow(color: DialTheme.gold, radius: R * 0.02))
            vc.fill(circle(vp, R * 0.011),
                    with: .color(frame.scrubPulse > 0.1 ? Color(hex: 0xFFE49E) : DialTheme.gold))
        }
    }
}
