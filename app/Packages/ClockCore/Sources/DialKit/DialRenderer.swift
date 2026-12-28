import ClockCore
import SwiftUI

/// Draws the whole dial into a SwiftUI `GraphicsContext` (spec §9.4).
/// Shared verbatim by the app and every widget family.
public struct DialRenderer {
    let frame: DialFrame
    let theme: DialTheme
    let R: CGFloat
    let C: CGPoint

    /// Shared dial radius inside `size`. The full-screen app reserves ~10.5% margin around `0.985R`
    /// so the dynamic outer halo (`0.985R..1.11R`) renders cleanly inside the Canvas without clipping.
    public static func dialRadius(in size: CGSize, surface: DialSurface) -> CGFloat {
        min(size.width, size.height) / 2 * (surface == .app ? 0.895 : 1.0)
    }

    public init(frame: DialFrame, size: CGSize) {
        self.frame = frame
        theme = DialTheme(altitude: frame.sky.sunAltitude, rising: frame.sky.sunRising,
                          cooling: frame.weather.freshness == .unavailable ? 0 : DialTheme.cooling(for: frame.weather.category),
                          alwaysDark: frame.alwaysDark)
        R = Self.dialRadius(in: size, surface: frame.surface)
        C = CGPoint(x: size.width / 2, y: size.height / 2)
    }

    var mono: Bool { frame.ink == .monochrome }

    public func draw(in ctx: inout GraphicsContext) {
        // Variant A outer artistic halo lives in the pure-black surround (`0.985R..1.11R`), outside the dial clip.
        drawOuterHalo(&ctx)
        let face = Path(ellipseIn: CGRect(x: C.x - R * 0.985, y: C.y - R * 0.985, width: R * 1.97, height: R * 1.97))
        ctx.clip(to: face)
        let printing = frame.surface == .widgetCompact ? nil : frame.printing.map { placePrinting($0, in: ctx) }
        let printingBounds = printing?.placed
        let look = thermal
        drawPlate(&ctx, look)
        drawSky(&ctx, printing: printingBounds)
        if !mono && frame.weather.freshness != .unavailable, let category = frame.weather.category {
            WeatherScene(category: category, R: R, C: C, dark: theme.isDark, phase: frame.ambientPhase,
                         fade: frame.weather.desaturation, alwaysDark: frame.alwaysDark,
                         compact: frame.surface == .widgetCompact,
                         sun: skyPoint(hourAngle: frame.sky.sunHourAngle, radius: DialLayout.orbitRadius))
                .draw(in: &ctx)
        }
        drawThermalPlate(&ctx, look)
        drawChapterRing(&ctx, look)
        if let printing { drawPrinting(&ctx, printing) }
        drawHands(&ctx, look)
        // Lightning lights the dial and hands; raindrops on the glass stay on top of it.
        drawGlassLightning(&ctx)
        drawGlassRain(&ctx)
        drawGlassMist(&ctx)
        drawGlassWind(&ctx)
        drawGlassSnow(&ctx)
        drawGlassSun(&ctx, printing: printingBounds)
        drawGlassStars(&ctx, printing: printingBounds)
        drawGlassMoonlight(&ctx, printing: printingBounds)
        drawGlassGoldenHour(&ctx)
    }

    // MARK: Geometry

    /// Point at `r` (fraction of R) and `deg` clockwise from 12 o'clock.
    func polar(_ r: CGFloat, _ deg: Double) -> CGPoint {
        let a = (deg - 90) * .pi / 180
        return CGPoint(x: C.x + R * r * cos(a), y: C.y + R * r * sin(a))
    }

    func circle(_ center: CGPoint, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    // MARK: Plate

    func drawPlate(_ ctx: inout GraphicsContext, _ look: ThermalLook) {
        let rect = CGRect(x: C.x - R, y: C.y - R, width: R * 2, height: R * 2)
        if mono {
            ctx.fill(Path(rect), with: .color(.black))
            return
        }
        let (top, bottom) = plateColors(look)
        ctx.fill(Path(rect), with: .linearGradient(
            Gradient(colors: [top, bottom]),
            startPoint: CGPoint(x: C.x, y: C.y - R), endPoint: CGPoint(x: C.x, y: C.y + R)))
    }

    // MARK: Sky Dome (spec §3.2-3.5)

    /// Hour angle 0 (culmination) is at 12 o'clock; -6h rises at 9, +6h sets at 3.
    func skyPoint(hourAngle: Double, radius: CGFloat) -> CGPoint {
        polar(radius, hourAngle * 15)
    }

    /// True when a body of `radius` at `p` would sit on the printed date.
    func overlapsPrinting(_ p: CGPoint, radius: CGFloat, _ printing: PrintingPlacement.Placed?) -> Bool {
        guard let printing else { return false }
        let pad = R * PrintingPlacement.clearance
        return printing.bounds.insetBy(dx: -radius - pad, dy: -radius - pad).contains(p)
    }

    func drawSky(_ ctx: inout GraphicsContext, printing: PrintingPlacement.Placed?) {
        let ink = mono ? Color.white : DialTheme.gold
        if !mono {
            var horizon = Path()
            horizon.move(to: CGPoint(x: C.x - R * DialLayout.horizonHalfWidth, y: C.y))
            horizon.addLine(to: CGPoint(x: C.x + R * DialLayout.horizonHalfWidth, y: C.y))
            ctx.stroke(horizon, with: .color(ink.opacity(theme.isDark ? 0.24 : 0.30)), lineWidth: R * 0.0026)
        }
        let body = R * DialLayout.bodyRadius
        let sun = skyPoint(hourAngle: frame.sky.sunHourAngle, radius: DialLayout.orbitRadius)
        let moon = skyPoint(hourAngle: frame.sky.moonHourAngle, radius: DialLayout.orbitRadius)

        func alpha(_ p: CGPoint, altitude: Double) -> Double {
            if overlapsPrinting(p, radius: body, printing) { return 0 }
            return altitude > -0.833 ? 0.95 : Double(DialLayout.belowHorizonAlpha)
        }

        let sunAlpha = alpha(sun, altitude: frame.sky.sunAltitude)
        if sunAlpha > 0 {
            var c = ctx
            c.opacity = sunAlpha
            if mono {
                c.stroke(circle(sun, body), with: .color(.white), lineWidth: R * 0.006)
            } else {
                c.fill(circle(sun, body * 2.5), with: .radialGradient(
                    Gradient(colors: [Color(hex: 0xF2CE7D).opacity(frame.sky.sunAltitude > 0 ? 0.35 : 0.08), .clear]),
                    center: sun, startRadius: body * 0.3, endRadius: body * 2.5))
                c.fill(circle(sun, body), with: .radialGradient(
                    Gradient(colors: [Color(hex: 0xFCE7B2), Color(hex: 0xC59A45)]),
                    center: CGPoint(x: sun.x - body * 0.3, y: sun.y - body * 0.3), startRadius: body * 0.1, endRadius: body))
            }
        }

        let moonAlpha = alpha(moon, altitude: frame.sky.moonAltitude)
        if moonAlpha > 0 {
            var c = ctx
            c.opacity = moonAlpha
            c.translateBy(x: moon.x, y: moon.y)
            // χ − q runs counterclockwise from the zenith (east is left facing the Moon).
            // The lit half faces +x before rotation; y-down rotation is visually clockwise.
            c.rotate(by: .degrees(-(90 + frame.sky.moonBrightLimbZenithAngle)))
            let disc = circle(.zero, body)
            c.fill(disc, with: .color(mono ? .black : (theme.isDark ? Color(hex: 0x2E374B) : Color(hex: 0x58647A))))
            c.fill(litLimb(radius: body, illumination: frame.sky.moonIllumination),
                   with: .color(mono ? .white : (theme.isDark ? Color(hex: 0xE4ECF7) : Color(hex: 0xF3F6FA))))
            c.stroke(disc, with: .color(mono ? .white : Color(hex: 0xD9E5F5).opacity(0.35)), lineWidth: R * 0.0025)
        }
    }

    /// Lit region of the lunar disc with the sunlit side toward +x.
    func litLimb(radius r: CGFloat, illumination k: Double) -> Path {
        var p = Path()
        p.addArc(center: .zero, radius: r, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
        // Terminator: an ellipse whose x semi-axis runs from +r (new) through 0 (quarter) to -r (full).
        let terminatorX = r * CGFloat(1 - 2 * k)
        let steps = 24
        for i in 0...steps {
            let a = Double.pi / 2 - Double.pi * Double(i) / Double(steps)
            p.addLine(to: CGPoint(x: terminatorX * CGFloat(cos(a)), y: r * CGFloat(sin(a))))
        }
        p.closeSubpath()
        return p
    }

    // MARK: Chapter ring and Forecast Ring (spec §1.3, §4)

    func drawChapterRing(_ ctx: inout GraphicsContext, _ look: ThermalLook) {
        let ink = mono ? Color.white : theme.ink
        if !mono {
            var rehaut = Path()
            rehaut.addPath(circle(C, R * DialLayout.rehautOuter))
            rehaut.addPath(circle(C, R * DialLayout.rehautInner))
            ctx.fill(rehaut, with: .linearGradient(
                Gradient(colors: [theme.rehautOuter, theme.rehautInner]),
                startPoint: CGPoint(x: C.x - R, y: C.y - R), endPoint: CGPoint(x: C.x + R, y: C.y + R)),
                style: FillStyle(eoFill: true))
        }
        drawAstrolabeRehaut(&ctx)
        ctx.stroke(circle(C, R * DialLayout.rehautInner), with: .color(ink.opacity(0.18)), lineWidth: R * 0.003)

        drawThermalArc(&ctx)
        drawForecastRing(&ctx)

        if frame.surface == .app || frame.surface == .widgetFull {
            for r in [DialLayout.trackOuter, DialLayout.trackInner] {
                ctx.stroke(circle(C, R * r), with: .color(ink.opacity(0.55)), lineWidth: R * 0.0035)
            }
        }
        var minor = Path(), major = Path()
        for m in 0..<60 {
            let five = m % 5 == 0
            let p0 = polar(DialLayout.trackOuter, Double(m) * 6)
            let p1 = polar(five ? DialLayout.fiveMinuteTickInner : 0.894, Double(m) * 6)
            if five { major.move(to: p0); major.addLine(to: p1) } else { minor.move(to: p0); minor.addLine(to: p1) }
        }
        ctx.stroke(minor, with: .color(ink.opacity(0.38)), style: StrokeStyle(lineWidth: R * 0.0028, lineCap: .round))
        ctx.stroke(major, with: .color(ink.opacity(0.85)), style: StrokeStyle(lineWidth: R * 0.0065, lineCap: .round))

        for h in 0..<12 {
            let deg = Double(h) * 30
            if h == 0 {
                for (i, off) in [-DialLayout.doubleBatonSpreadDegrees, DialLayout.doubleBatonSpreadDegrees].enumerated() {
                    drawBaton(&ctx, deg + Double(off), width: R * 0.0135, seed: 100 + i, look)
                }
            } else {
                drawBaton(&ctx, deg, width: R * DialLayout.batonWidth, seed: h, look)
            }
        }

        if frame.surface != .widgetCompact {
            for h in 1...12 {
                let text = Text(String(format: "%02d", h * 5))
                    .font(.system(size: R * DialLayout.numeralSize, weight: .medium).monospacedDigit())
                    .foregroundStyle((mono ? Color.white : theme.inkMuted).opacity(0.85))
                ctx.draw(text, at: polar(DialLayout.numeralRadius, Double(h) * 30))
            }
        }
    }

    func drawBaton(_ ctx: inout GraphicsContext, _ deg: Double, width: CGFloat, seed: Int, _ look: ThermalLook) {
        let p0 = polar(DialLayout.batonInner, deg), p1 = polar(DialLayout.batonOuter, deg)
        var line = Path()
        line.move(to: p0); line.addLine(to: p1)
        if mono {
            ctx.stroke(line, with: .color(.white), lineWidth: width)
            return
        }
        var shadow = line
        shadow = shadow.offsetBy(dx: R * 0.004, dy: R * 0.006)
        ctx.stroke(shadow, with: .color(theme.shadow), lineWidth: width)
        if look.heat > 0.05 {
            // Glowing hot.
            var glow = ctx
            glow.addFilter(.blur(radius: R * 0.012))
            glow.stroke(line, with: .color(ThermalLook.copper.opacity(0.7 * look.heat)), lineWidth: width * 1.8)
        }
        let dark = theme.isDark
        let metal = dark ? [Color(hex: 0xB8C4D4), Color(hex: 0xEDF4FC), Color(hex: 0x8593A6)]
                         : [Color(hex: 0x3C4654), Color(hex: 0x657285), Color(hex: 0x262E3A)]
        ctx.stroke(line, with: .linearGradient(
            Gradient(colors: metal.map { thermalTint($0, look) }),
            startPoint: p0, endPoint: p1), lineWidth: width)
        if look.frost > 0.05 {
            // A cap of snow along the marker.
            ctx.stroke(line, with: .color(Color.white.opacity(0.55 * look.frost)),
                       style: StrokeStyle(lineWidth: width * 0.45, lineCap: .round))
        }
        decorateBaton(&ctx, from: p0, to: p1, width: width, seed: seed, look)
        if theme.lume > 0.05 {
            var core = Path()
            core.move(to: polar(DialLayout.batonInner + 0.014, deg))
            core.addLine(to: polar(DialLayout.batonOuter - 0.014, deg))
            ctx.stroke(core, with: .color(DialTheme.lumeColor.opacity(theme.lume * 0.9)),
                       style: StrokeStyle(lineWidth: width * 0.34, lineCap: .round))
        }
    }

    /// Inner Chapter Ring `+1h..+11h` Thermal Arc (Variant A: Dual-Track, spec §4).
    func drawThermalArc(_ ctx: inout GraphicsContext) {
        guard !mono, frame.weather.freshness != .unavailable else { return }
        let marks = frame.weather.thermalArc.sorted { $0.hoursAhead < $1.hoursAhead }
        guard !marks.isEmpty else { return }
        let fade = 1 - frame.weather.desaturation
        guard fade > 0.01 else { return }

        let hourDeg = frame.handAngles(settled: true).hour
        let r = R * DialLayout.thermalArcRadius
        let w = R * (frame.surface == .widgetCompact ? DialLayout.thermalArcWidthCompact : DialLayout.thermalArcWidth)

        // Subtle dark hairline underlay on pale porcelain day plates keeps frost-silver and champagne crisp.
        if theme.darkness < 0.35, let first = marks.first, let last = marks.last {
            let a0 = hourDeg + Double(first.hoursAhead) * 30 - 15 - 90
            let a1 = hourDeg + Double(last.hoursAhead) * 30 + 15 - 90
            var under = Path()
            under.addArc(center: C, radius: r, startAngle: .degrees(a0), endAngle: .degrees(a1), clockwise: false)
            ctx.stroke(under, with: .color(Color(hex: 0x1A202C).opacity(0.22 * fade)),
                       style: StrokeStyle(lineWidth: w + max(1.2, R * 0.0055), lineCap: .round))
        }

        let subSteps = 8
        for i in marks.indices {
            let cur = marks[i]
            let prev = i > 0 ? marks[i - 1] : cur
            let next = i < marks.count - 1 ? marks[i + 1] : cur
            let cPrev = thermalArcRGB(prev.band)
            let cCur = thermalArcRGB(cur.band)
            let cNext = thermalArcRGB(next.band)
            let baseStart = hourDeg + Double(cur.hoursAhead) * 30 - 15

            for s in 0..<subSteps {
                let f0 = Double(s) / Double(subSteps)
                let f1 = Double(s + 1) / Double(subSteps)
                let fm = (f0 + f1) * 0.5
                let rgb: RGB
                if fm < 0.30, i > 0 {
                    rgb = cPrev.mix(cCur, 0.5 + smoothstep(0, 0.30, fm) * 0.5)
                } else if fm > 0.70, i < marks.count - 1 {
                    rgb = cCur.mix(cNext, smoothstep(0.70, 1.0, fm) * 0.5)
                } else {
                    rgb = cCur
                }
                let isCap = (i == 0 && s == 0) || (i == marks.count - 1 && s == subSteps - 1)
                let deg0 = baseStart + f0 * 30 - 90
                let deg1 = baseStart + f1 * 30 - 90 + (isCap ? 0 : 0.45)
                var seg = Path()
                seg.addArc(center: C, radius: r, startAngle: .degrees(deg0), endAngle: .degrees(deg1), clockwise: false)
                let col = rgb.color
                if theme.isDark {
                    ctx.stroke(seg, with: .color(col.opacity(0.26 * fade)),
                               style: StrokeStyle(lineWidth: w * 2.0, lineCap: isCap ? .round : .butt))
                }
                ctx.stroke(seg, with: .color(col.opacity((theme.isDark ? 0.92 : 0.90) * fade)),
                           style: StrokeStyle(lineWidth: w, lineCap: isCap ? .round : .butt))
            }
        }
    }

    private func thermalArcRGB(_ band: ThermalBand) -> RGB {
        switch band {
        case .frost: RGB(0xDCEEFF)
        case .cool: RGB(0x5D9CE6)
        case .mild: RGB(0xD7C49E)
        case .warm: RGB(0xD48A45)
        case .hot: RGB(0xD94B30)
        case .neutral: theme.isDark ? RGB(0xC8D1DC) : RGB(0x4E6078)
        }
    }
    func drawForecastRing(_ ctx: inout GraphicsContext) {
        guard frame.weather.freshness != .unavailable, !frame.weather.forecast.isEmpty else { return }
        let hourDeg = frame.handAngles(settled: true).hour
        let r = R * DialLayout.forecastRingRadius, w = R * DialLayout.forecastRingWidth
        for mark in frame.weather.forecast {
            let start = hourDeg + Double(mark.hoursAhead) * 30 - 15
            var arc = Path()
            arc.addArc(center: C, radius: r, startAngle: .degrees(start - 90), endAngle: .degrees(start + 15 - 90),
                       clockwise: false)
            if mono {
                ctx.stroke(arc, with: .color(.white), style: StrokeStyle(lineWidth: w * 0.6, lineCap: .butt,
                                                                          dash: mark.isSnow ? [w * 0.5, w * 0.5] : []))
                continue
            }
            let col = mark.isSnow ? DialTheme.frost : DialTheme.cobalt
            let a = 0.4 + 0.45 * (mark.probability - 0.3) / 0.7
            ctx.stroke(arc, with: .color(col.opacity(a * 0.32)), lineWidth: w * 1.9)
            ctx.stroke(arc, with: .color(col.opacity(a)), style: StrokeStyle(lineWidth: w * 0.68, lineCap: .butt))
        }
    }

    // MARK: Dial Printing (spec §5.1)

    /// The date lines ready to draw, and where they go.
    struct Printing {
        var lines: [(text: GraphicsContext.ResolvedText, box: PrintingPlacement.Box)]
        var placed: PrintingPlacement.Placed
    }

    /// Resolves the date lines and picks a spot the hands and the Keeper leave clear.
    func placePrinting(_ p: DialPrinting, in ctx: GraphicsContext) -> Printing {
        let ink = mono ? Color.white : theme.ink
        let muted = mono ? Color.white : theme.inkMuted
        let gold = mono ? Color.white : DialTheme.gold

        // Line offsets keep the original vertical rhythm, measured from the block's middle.
        let lastY = p.language.isChinese ? DialLayout.lunarYChinese
            : p.solarTerm == nil ? DialLayout.lunarYEnglish : DialLayout.termYEnglish
        let mid = (DialLayout.gregorianY + lastY) / 2
        var texts: [(Text, CGFloat)] = [
            (Text(p.gregorian).font(.system(size: R * DialLayout.gregorianSize, weight: .medium))
                .foregroundStyle(ink.opacity(0.86)), DialLayout.gregorianY),
        ]
        if p.language.isChinese {
            var line = Text(p.leapPrefix).foregroundStyle(gold) + Text(p.lunar).foregroundStyle(ink.opacity(0.88))
            if let term = p.solarTerm {
                line = line + Text(" · ").foregroundStyle(muted.opacity(0.7)) + Text(term).foregroundStyle(gold)
            }
            texts.append((line.font(Font.custom("Songti SC", size: R * DialLayout.lunarSizeChinese).weight(.medium)),
                          DialLayout.lunarYChinese))
        } else {
            let line = Text(p.leapPrefix).foregroundStyle(gold) + Text(p.lunar).foregroundStyle(ink.opacity(0.88))
            texts.append((line.font(.system(size: R * DialLayout.lunarSizeEnglish, weight: .medium, design: .serif)),
                          DialLayout.lunarYEnglish))
            if let term = p.solarTerm {
                texts.append((Text(term)
                    .font(.system(size: R * DialLayout.termSizeEnglish, weight: .medium, design: .serif).italic())
                    .foregroundStyle(gold), DialLayout.termYEnglish))
            }
        }
        let lines = texts.map { text, y in
            let resolved = ctx.resolve(text)
            let size = resolved.measure(in: CGSize(width: R * 2, height: R))
            return (text: resolved, box: PrintingPlacement.Box(offset: CGPoint(x: 0, y: R * (y - mid)), size: size))
        }
        let placed = PrintingPlacement.place(boxes: lines.map(\.box),
                                             dividerOffset: CGPoint(x: 0, y: R * (DialLayout.dividerY - mid)),
                                             obstacles: printingObstacles(), C: C, R: R)
        return Printing(lines: lines, placed: placed)
    }

    /// The hour and minute hands as thick segments, plus the Keeper's body.
    /// Uses the settled angles so the date doesn't hop while the minute hand bounces.
    func printingObstacles() -> [PrintingPlacement.Obstacle] {
        let angles = frame.handAngles(settled: true)
        let hourDeg = angles.hour, minuteDeg = angles.minute
        let compact = frame.surface == .widgetCompact
        var obstacles: [PrintingPlacement.Obstacle] = [
            .segment(from: C, to: polar(HandPainter.length(.hour, compact: compact), hourDeg),
                     halfWidth: R * HandPainter.width(.hour, style: frame.handStyle)),
            .segment(from: C, to: polar(HandPainter.length(.minute, compact: compact), minuteDeg),
                     halfWidth: R * HandPainter.width(.minute, style: frame.handStyle)),
        ]
        let (size, anchor) = keeperGeometry(hourDeg: hourDeg)
        // Covers the Temperature Keeper, Keeper Carriage, and lower temperature plaque together.
        obstacles.append(.disc(center: CGPoint(x: anchor.x, y: anchor.y - size * 0.25), radius: size * 0.85))
        return obstacles
    }

    func drawPrinting(_ ctx: inout GraphicsContext, _ printing: Printing) {
        let c = printing.placed.center
        for line in printing.lines {
            ctx.draw(line.text, at: CGPoint(x: c.x + line.box.offset.x, y: c.y + line.box.offset.y))
        }
        ctx.fill(circle(printing.placed.divider, R * 0.0045), with: .color((mono ? Color.white : DialTheme.gold).opacity(0.7)))
    }

    /// Keeper size and hand-tip anchor for this surface.
    func keeperGeometry(hourDeg: Double) -> (size: CGFloat, anchor: CGPoint) {
        let compact = frame.surface == .widgetCompact
        // Big app dials (iPad) and the Large / Extra-Large widgets get a bigger Keeper.
        let large = (frame.surface == .app && R >= DialLayout.largeDialRadius) || frame.surface == .widgetFull
        let fraction = compact ? DialLayout.keeperSizeCompact : large ? DialLayout.keeperSizeLarge : DialLayout.keeperSize
        return (R * fraction, polar(compact ? DialLayout.keeperAnchorCompact : DialLayout.keeperAnchor, hourDeg))
    }

    /// Single-source-of-truth hit circle for tapping the Temperature Keeper directly on the Dial (spec §6.5).
    public static func keeperHitTarget(in size: CGSize, frame: DialFrame) -> (center: CGPoint, radius: CGFloat) {
        keeperHitTarget(in: size, hourDeg: frame.handAngles(settled: true).hour, surface: frame.surface)
    }

    public static func keeperHitTarget(in size: CGSize, hourDeg: Double, surface: DialSurface) -> (center: CGPoint, radius: CGFloat) {
        let R = Self.dialRadius(in: size, surface: surface)
        let C = CGPoint(x: size.width / 2, y: size.height / 2)
        let compact = surface == .widgetCompact
        let large = surface == .widgetFull || R >= 330
        let fraction = compact ? DialLayout.keeperSizeCompact : large ? DialLayout.keeperSizeLarge : DialLayout.keeperSize
        let keeperSize = R * fraction
        let r = R * (compact ? DialLayout.keeperAnchorCompact : DialLayout.keeperAnchor)
        let a = (hourDeg - 90) * .pi / 180
        let anchor = CGPoint(x: C.x + r * cos(a), y: C.y + r * sin(a))
        return (CGPoint(x: anchor.x, y: anchor.y - keeperSize * 0.32), max(26, keeperSize * 0.85))
    }

    // MARK: Hands (spec §2)

    func drawHands(_ ctx: inout GraphicsContext, _ look: ThermalLook) {
        let angles = frame.handAngles()
        let hourDeg = angles.hour, minuteDeg = angles.minute
        let spine = mono ? Color.black : frame.weather.band.color(dark: theme.isDark)
            .mix(with: ThermalBand.neutral.color(dark: theme.isDark), by: frame.weather.desaturation)

        let compact = frame.surface == .widgetCompact
        let painter = HandPainter(style: frame.handStyle, theme: theme, R: R, mono: mono, spine: spine,
                                  category: frame.weather.freshness == .unavailable ? nil : frame.weather.category,
                                  frost: look.frost, heat: look.heat, detailScale: thermalScale, compact: compact)
        let companions = Companions(R: R, C: C, theme: theme)
        let live = frame.motion == .live && !mono
        let secondDeg = frame.isPreview ? 0 : frame.seconds * 6

        // 1. TRUE PHYSICAL WATCH STACK — Hour Hand assembly (blade → Carriage rear → Keeper → Carriage front & plaque → over-lip sitSwing legs).
        painter.drawHand(&ctx, kind: .hour, deg: hourDeg, center: C)
        decorateHand(&ctx, deg: hourDeg, length: painter.length(.hour), halfWidth: painter.width(.hour), seed: 200, look)

        let (keeperSize, anchor) = keeperGeometry(hourDeg: hourDeg)
        let pose = KeeperDirector.resolve(for: frame, hourDeg: hourDeg, minuteDeg: minuteDeg,
                                          secondDeg: secondDeg, minuteNumber: angles.minuteNumber)
        let swingRad = KeeperCarriage.pendulumAngle(for: frame, pose: pose, mono: mono)
        let tapDip = KeeperCarriage.tapDip(pose: pose, mono: mono)
        let carriage = KeeperCarriage(style: frame.handStyle, theme: theme, spine: spine,
                                      mono: mono, compact: compact, frost: look.frost, heat: look.heat)
        let keeper = KeeperRenderer(size: keeperSize,
                                    outfit: frame.weather.outfit, prop: frame.weather.prop,
                                    temperature: frame.weather.temperature, theme: theme, mono: mono,
                                    simplified: false, showLabel: !compact,
                                    desaturation: frame.weather.desaturation,
                                    pose: pose, handStyle: frame.handStyle,
                                    swingRad: swingRad, tapDip: tapDip, cradled: true)

        carriage.drawRear(in: &ctx, anchor: anchor, size: keeperSize, hourDeg: hourDeg, swingRad: swingRad, hop: pose.hop)
        keeper.draw(in: &ctx, standingOn: anchor)
        carriage.drawFront(in: &ctx, anchor: anchor, size: keeperSize, swingRad: swingRad,
                           temperature: frame.weather.temperature, showPlaque: !compact)
        keeper.drawOverLipLegs(in: &ctx, standingOn: anchor)

        // 2. Minute Hand sweeps solidly above the Hour Hand + Keeper Carriage assembly with its natural cast shadow.
        painter.drawHand(&ctx, kind: .minute, deg: minuteDeg, center: C)
        decorateHand(&ctx, deg: minuteDeg, length: painter.length(.minute), halfWidth: painter.width(.minute), seed: 210, look)

        // Minute-hand visitor lands at the top of each minute, knocking the hand forward.
        if live, frame.companionsEnabled, !frame.isPreview, frame.surface == .app,
           let visit = BirdVisit.at(secondsIntoMinute: frame.secondsIntoMinute, minute: angles.minuteNumber) {
            drawBird(&ctx, companions, visit: visit, minuteDeg: minuteDeg)
        }

        // 3. Weather Second Hand and active Second-Hand Actor / Rim Cameo.
        if frame.surface == .app {
            painter.drawSecond(&ctx, deg: secondDeg, center: C)
            if let cast = SecondHandCast.resolve(for: frame) {
                let s = frame.secondsIntoMinute
                let leaves = frame.weather.category != .snow && frame.weather.category != .rain
                if let cameo = cast.cameo {
                    companions.drawCameo(&ctx, active: cameo, actor: cast.actor, handDeg: secondDeg,
                                         seconds: s, ambientPhase: frame.ambientPhase, night: frame.isNight)
                }
                if let outgoing = cast.outgoing, let p = cast.handoffProgress {
                    if p < 0.5 {
                        companions.drawActor(&ctx, actor: outgoing, handDeg: secondDeg, seconds: s,
                                             ambientPhase: frame.ambientPhase, reaction: cast.reaction,
                                             windStrength: cast.windStrength, leaves: leaves, opacity: 1 - p * 2)
                    } else {
                        companions.drawActor(&ctx, actor: cast.actor, handDeg: secondDeg, seconds: s,
                                             ambientPhase: frame.ambientPhase, reaction: cast.reaction,
                                             windStrength: cast.windStrength, leaves: leaves, opacity: (p - 0.5) * 2)
                    }
                } else {
                    companions.drawActor(&ctx, actor: cast.actor, handDeg: secondDeg, seconds: s,
                                         ambientPhase: frame.ambientPhase, reaction: cast.reaction,
                                         windStrength: cast.windStrength, leaves: leaves)
                }
            }
        }

        let cap = R * 0.042
        ctx.fill(circle(C, cap), with: .color(mono ? .white : (theme.isDark ? Color(hex: 0xCBD4E0) : Color(hex: 0x2E3A4D))))
        ctx.fill(circle(C, cap * 0.45), with: .color(spine))
    }

    /// Flies (or glides) in from the rim, perches on the minute hand's tip (the hand jumps as it lands), then leaves.
    func drawBird(_ ctx: inout GraphicsContext, _ companions: Companions, visit: BirdVisit, minuteDeg: Double) {
        let visitor = Visitor.choose(minute: visit.minute, night: frame.isNight)
        let b = companions.birdSize()
        // Perch just behind the tip, standing on the hand.
        let tipDeg = Double(visit.minute) * 6
        let perch = polar(0.68, tipDeg)
        let standing = CGPoint(x: perch.x, y: perch.y - b * 0.42)
        let side = Companions.rand(visit.minute, 1) < 0.5 ? -1.0 : 1.0
        // Flights start and end just inside the rim so the bird is visible the whole way.
        let edge = polar(0.90, tipDeg + side * 55)
        func ease(_ x: Double) -> Double { x * x * (3 - 2 * x) }
        func lerp(_ a: CGPoint, _ b: CGPoint, _ k: Double, hop: CGFloat) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k - hop * CGFloat(sin(.pi * k)))
        }
        // Fades in at the rim on arrival and out at the rim on departure, as if flying on and off the dial.
        var c = ctx
        switch visit.phase {
        case .arriving:
            let k = ease(visit.progress)
            c.opacity = min(1, visit.progress / 0.25)
            companions.drawVisitor(&c, visitor, center: lerp(edge, standing, k, hop: R * 0.12),
                                   facingRight: standing.x > edge.x, flap: sin(visit.progress * 40))
        case .perched:
            // Rides the hand as it bounces, then bobs.
            let now = polar(0.68, minuteDeg)
            let pos = CGPoint(x: now.x, y: now.y - b * 0.42 - b * 0.03 * CGFloat(abs(sin(visit.progress * 9))))
            companions.drawVisitor(&c, visitor, center: pos, facingRight: side < 0, flap: nil)
        case .leaving:
            let k = ease(visit.progress)
            let away = polar(0.90, tipDeg - side * 55)
            c.opacity = 1 - max(0, visit.progress - 0.75) / 0.25
            companions.drawVisitor(&c, visitor, center: lerp(standing, away, k, hop: R * 0.12),
                                   facingRight: away.x > standing.x, flap: sin(visit.progress * 40))
        }
    }
}
