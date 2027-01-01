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
        let weatherCooling: Double = frame.weather.freshness == .unavailable
            ? 0
            : DialTheme.cooling(for: frame.weather.category, atmosphere: frame.weather.atmosphere)
                * (1 - frame.weather.desaturation)
        theme = DialTheme(altitude: frame.sky.sunAltitude, rising: frame.sky.sunRising,
                          cooling: weatherCooling, alwaysDark: frame.alwaysDark)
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
            WeatherScene(category: category, atmosphere: frame.weather.atmosphere,
                         isDaylight: frame.sky.sunAltitude > -0.833,
                         transmittance: AtmosphericOptics.transmittance(for: frame.weather),
                         windSlant: AtmosphericOptics.windSlant(for: frame.weather),
                         cloudSpeed: AtmosphericOptics.cloudSpeedMultiplier(for: frame.weather),
                         R: R, C: C, dark: theme.isDark, phase: frame.ambientPhase,
                         fade: frame.weather.desaturation, alwaysDark: frame.alwaysDark,
                         compact: frame.surface == .widgetCompact || frame.surface == .watch,
                         sun: skyPoint(hourAngle: frame.sky.sunHourAngle, radius: DialLayout.orbitRadius))
                .draw(in: &ctx)
        }
        drawThermalPlate(&ctx, look)
        drawChapterRing(&ctx, look)
        if let printing { drawPrinting(&ctx, printing) }
        let printingRect: CGRect? = printing.map { p in
            p.lines.reduce(CGRect.null) { acc, item in
                let cx = p.placed.center.x + item.box.offset.x
                let cy = p.placed.center.y + item.box.offset.y
                let r = CGRect(x: cx - item.box.size.width / 2, y: cy - item.box.size.height / 2,
                               width: item.box.size.width, height: item.box.size.height)
                return acc.union(r)
            }
        }
        drawHands(&ctx, look, printingRect: printingRect)
        // Lightning lights the dial and hands; hail & raindrops stay above lightning; haze/dust sits at the mist/wind tier.
        drawGlassLightning(&ctx)
        drawGlassRain(&ctx, printing: printingBounds)
        drawGlassMist(&ctx)
        drawGlassAirQuality(&ctx, printing: printingBounds)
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

        let celestialOcclusion = mono ? 0.95 : AtmosphericOptics.celestialAlpha(for: frame.weather)
        let hazyLight = !mono && (frame.weather.atmosphere.airQuality.hazeTier == .light
                                  || frame.weather.atmosphere.airQuality.dustTier == .light)

        func alpha(_ p: CGPoint, altitude: Double) -> Double {
            if overlapsPrinting(p, radius: body, printing) { return 0 }
            let above = celestialOcclusion
            return altitude > -0.833 ? above : Double(DialLayout.belowHorizonAlpha) * (above / 0.95)
        }

        let sunAlpha = alpha(sun, altitude: frame.sky.sunAltitude)
        if sunAlpha > 0 {
            var c = ctx
            c.opacity = sunAlpha
            if mono {
                c.stroke(circle(sun, body), with: .color(.white), lineWidth: R * 0.006)
            } else {
                let haloRadius = body * (celestialOcclusion < 0.6 ? 1.8 : 2.5)
                let haloColor = hazyLight ? Color(hex: 0xE8B264) : Color(hex: 0xF2CE7D)
                c.fill(circle(sun, haloRadius), with: .radialGradient(
                    Gradient(colors: [haloColor.opacity(frame.sky.sunAltitude > 0 ? 0.35 : 0.08), .clear]),
                    center: sun, startRadius: body * 0.3, endRadius: haloRadius))
                c.fill(circle(sun, body), with: .radialGradient(
                    Gradient(colors: [hazyLight ? Color(hex: 0xF5D294) : Color(hex: 0xFCE7B2), Color(hex: 0xC59A45)]),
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

        if !mono && look.heat > 0.05 && frame.surface != .watch {
            // One combined blur pass for all 13 glowing batons instead of 13 offscreen passes per frame (omitted on Watch).
            ctx.drawLayer { glow in
                glow.addFilter(.blur(radius: R * 0.012))
                var hotDouble = Path()
                for off in [-DialLayout.doubleBatonSpreadDegrees, DialLayout.doubleBatonSpreadDegrees] {
                    hotDouble.move(to: polar(DialLayout.batonInner, Double(off)))
                    hotDouble.addLine(to: polar(DialLayout.batonOuter, Double(off)))
                }
                glow.stroke(hotDouble, with: .color(ThermalLook.copper.opacity(0.7 * look.heat)),
                            lineWidth: R * 0.0135 * 1.8)
                var hotSingle = Path()
                for h in 1..<12 {
                    let deg = Double(h) * 30
                    hotSingle.move(to: polar(DialLayout.batonInner, deg))
                    hotSingle.addLine(to: polar(DialLayout.batonOuter, deg))
                }
                glow.stroke(hotSingle, with: .color(ThermalLook.copper.opacity(0.7 * look.heat)),
                            lineWidth: R * DialLayout.batonWidth * 1.8)
            }
        }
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

        if frame.surface != .widgetCompact && frame.surface != .watch {
            for h in 1...12 {
                let text = Text(String(format: "%02d", h * 5))
                    .font(.system(size: R * DialLayout.numeralSize, weight: .medium).monospacedDigit())
                    .dialColor((mono ? Color.white : theme.inkMuted).opacity(0.85))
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
        let arcFrac: CGFloat = switch frame.surface {
        case .widgetCompact: DialLayout.thermalArcWidthCompact
        case .watch: DialLayout.thermalArcWidthWatch
        default: DialLayout.thermalArcWidth
        }
        let w = R * arcFrac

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
        guard !(frame.surface == .watch && mono) else { return }
        guard frame.weather.freshness != .unavailable, !frame.weather.forecast.isEmpty else { return }
        let hourDeg = frame.handAngles(settled: true).hour
        let r = R * DialLayout.forecastRingRadius
        let w = R * (frame.surface == .watch ? DialLayout.forecastRingWidthWatch : DialLayout.forecastRingWidth)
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
        let lastY: CGFloat
        var texts: [(Text, CGFloat)]
        if frame.surface == .watch {
            // Watch Dial caps Dial Printing at 2 compact lines (1 line in Always-On mono; spec §8a.1).
            let y1: CGFloat = 0.36
            let y2: CGFloat = 0.50
            lastY = mono ? y1 : y2
            texts = [
                (Text(p.gregorian)
                    .font(.system(size: max(8.5, R * 0.102), weight: .semibold))
                    .dialColor(ink.opacity(mono ? 0.72 : 0.90)), y1),
            ]
            if !mono {
                let secondary: Text
                if let term = p.solarTerm {
                    secondary = Text(term).dialColor(gold)
                } else {
                    secondary = Text(p.leapPrefix).dialColor(gold) + Text(p.lunar).dialColor(muted)
                }
                #if os(watchOS)
                let secondaryFont = Font.system(size: max(8.0, R * 0.098), weight: .medium, design: .serif)
                #else
                let secondaryFont = p.language.isChinese
                    ? Font.custom("Songti SC", size: max(8.0, R * 0.098)).weight(.medium)
                    : Font.system(size: max(8.0, R * 0.098), weight: .medium, design: .serif)
                #endif
                texts.append((secondary.font(secondaryFont), y2))
            }
        } else {
            lastY = p.language.isChinese ? DialLayout.lunarYChinese
                : p.solarTerm == nil ? DialLayout.lunarYEnglish : DialLayout.termYEnglish
            texts = [
                (Text(p.gregorian).font(.system(size: R * DialLayout.gregorianSize, weight: .medium))
                    .dialColor(ink.opacity(0.86)), DialLayout.gregorianY),
            ]
            if p.language.isChinese {
                var line = Text(p.leapPrefix).dialColor(gold) + Text(p.lunar).dialColor(ink.opacity(0.88))
                if let term = p.solarTerm {
                    line = line + Text(" · ").dialColor(muted.opacity(0.7)) + Text(term).dialColor(gold)
                }
                texts.append((line.font(Font.custom("Songti SC", size: R * DialLayout.lunarSizeChinese).weight(.medium)),
                              DialLayout.lunarYChinese))
            } else {
                let line = Text(p.leapPrefix).dialColor(gold) + Text(p.lunar).dialColor(ink.opacity(0.88))
                texts.append((line.font(.system(size: R * DialLayout.lunarSizeEnglish, weight: .medium, design: .serif)),
                              DialLayout.lunarYEnglish))
                if let term = p.solarTerm {
                    texts.append((Text(term)
                        .font(.system(size: R * DialLayout.termSizeEnglish, weight: .medium, design: .serif).italic())
                        .dialColor(gold), DialLayout.termYEnglish))
                }
            }
        }
        let mid = ((frame.surface == .watch ? 0.36 : DialLayout.gregorianY) + lastY) / 2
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
                     halfWidth: R * (frame.livingHand.map { LivingHand.halfWidth($0, .hour) }
                                     ?? HandPainter.width(.hour, style: frame.handStyle))),
            .segment(from: C, to: polar(HandPainter.length(.minute, compact: compact), minuteDeg),
                     halfWidth: R * (frame.livingHand.map { LivingHand.halfWidth($0, .minute) }
                                     ?? HandPainter.width(.minute, style: frame.handStyle))),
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
        if printing.lines.count > 1 {
            ctx.fill(circle(printing.placed.divider, R * 0.0045), with: .color((mono ? Color.white : DialTheme.gold).opacity(0.7)))
        }
    }

    /// Keeper size and hand-tip anchor for this surface.
    func keeperGeometry(hourDeg: Double) -> (size: CGFloat, anchor: CGPoint) {
        let compact = frame.surface == .widgetCompact
        // Big app dials (iPad) and the Large / Extra-Large widgets get a bigger Keeper; Watch Dial gets ~1.35× wrist scale.
        let large = (frame.surface == .app && R >= DialLayout.largeDialRadius) || frame.surface == .widgetFull
        let fraction: CGFloat = if frame.surface == .watch {
            DialLayout.keeperSizeWatch
        } else if compact {
            DialLayout.keeperSizeCompact
        } else if large {
            DialLayout.keeperSizeLarge
        } else {
            DialLayout.keeperSize
        }
        return (R * fraction, polar(compact ? DialLayout.keeperAnchorCompact : DialLayout.keeperAnchor, hourDeg))
    }

    /// Single-source-of-truth hit circle for tapping the Temperature Keeper directly on the Dial (spec §6.5).
    /// Hit test along the settled Minute Hand outer shaft (`0.48R..0.78R`) for live Minute-Hand Mover tap previews.
    public static func isInsideMinuteTipHitTarget(_ point: CGPoint, in size: CGSize, frame: DialFrame) -> Bool {
        let R = Self.dialRadius(in: size, surface: frame.surface)
        let C = CGPoint(x: size.width / 2, y: size.height / 2)
        let deg = frame.handAngles(settled: true).minute
        let a = (deg - 90) * .pi / 180
        let p0 = CGPoint(x: C.x + R * 0.48 * cos(a), y: C.y + R * 0.48 * sin(a))
        let p1 = CGPoint(x: C.x + R * 0.78 * cos(a), y: C.y + R * 0.78 * sin(a))
        let vx = p1.x - p0.x, vy = p1.y - p0.y
        let len2 = max(1e-6, vx * vx + vy * vy)
        let t = max(0, min(1, ((point.x - p0.x) * vx + (point.y - p0.y) * vy) / len2))
        let closest = CGPoint(x: p0.x + vx * t, y: p0.y + vy * t)
        return hypot(point.x - closest.x, point.y - closest.y) <= max(22, R * 0.085)
    }

    /// Circular approximation of the Minute Hand outer-shaft hit zone for iOS 15 tap overlay.
    public static func minuteTipHitTarget(in size: CGSize, frame: DialFrame) -> (center: CGPoint, radius: CGFloat) {
        let R = Self.dialRadius(in: size, surface: frame.surface)
        let C = CGPoint(x: size.width / 2, y: size.height / 2)
        let a = (frame.handAngles(settled: true).minute - 90) * .pi / 180
        let center = CGPoint(x: C.x + R * 0.63 * cos(a), y: C.y + R * 0.63 * sin(a))
        return (center, max(24, R * 0.14))
    }

    public static func keeperHitTarget(in size: CGSize, frame: DialFrame) -> (center: CGPoint, radius: CGFloat) {
        keeperHitTarget(in: size, hourDeg: frame.handAngles(settled: true).hour, surface: frame.surface)
    }

    public static func keeperHitTarget(in size: CGSize, hourDeg: Double, surface: DialSurface) -> (center: CGPoint, radius: CGFloat) {
        let R = Self.dialRadius(in: size, surface: surface)
        let C = CGPoint(x: size.width / 2, y: size.height / 2)
        let compact = surface == .widgetCompact
        let large = surface == .widgetFull || R >= 330
        let fraction: CGFloat = if surface == .watch {
            DialLayout.keeperSizeWatch
        } else if compact {
            DialLayout.keeperSizeCompact
        } else if large {
            DialLayout.keeperSizeLarge
        } else {
            DialLayout.keeperSize
        }
        let keeperSize = R * fraction
        let r = R * (compact ? DialLayout.keeperAnchorCompact : DialLayout.keeperAnchor)
        let a = (hourDeg - 90) * .pi / 180
        let anchor = CGPoint(x: C.x + r * cos(a), y: C.y + r * sin(a))
        return (CGPoint(x: anchor.x, y: anchor.y - keeperSize * 0.32), max(26, keeperSize * 0.85))
    }

    // MARK: Hands (spec §2)

    func drawHands(_ ctx: inout GraphicsContext, _ look: ThermalLook, printingRect: CGRect? = nil) {
        let angles = frame.handAngles()
        let hourDeg = angles.hour, minuteDeg = angles.minute
        let spine = mono ? Color.black : frame.weather.band.color(dark: theme.isDark)
            .blended(with: ThermalBand.neutral.color(dark: theme.isDark), by: frame.weather.desaturation)

        let compact = frame.surface == .widgetCompact
        let offline = frame.weather.freshness == .unavailable
        let weatherCategory = offline ? nil : frame.weather.category
        let painter = HandPainter(style: frame.handStyle, theme: theme, R: R, mono: mono, spine: spine,
                                  category: weatherCategory,
                                  frost: look.frost, heat: look.heat, detailScale: thermalScale, compact: compact,
                                  atmosphere: offline ? .neutral : frame.weather.atmosphere)
        let living = frame.livingHand
        let lp = living.map { form in
            LivingHandPainter(
                form: form, base: painter,
                t: mono ? 0 : ((frame.motion == .live || frame.motion == .snapshot) ? frame.ambientPhase : 0),
                season: DialSeason.at(frame.date),
                night: frame.isNight,
                wet: weatherCategory == .rain || weatherCategory == .storm || weatherCategory == .mist,
                wind: offline ? 0 : (frame.weather.windSpeed ?? 0),
                weatherCategory: weatherCategory,
                atmosphere: offline ? .neutral : frame.weather.atmosphere,
                surface: frame.surface, R: R, C: C
            )
        }
        let companions = Companions(R: R, C: C, theme: theme)
        let secondDeg = frame.isPreview ? 0 : frame.seconds * 6

        let (keeperSize, anchor) = keeperGeometry(hourDeg: hourDeg)
        let pose = KeeperDirector.resolve(for: frame, hourDeg: hourDeg, minuteDeg: minuteDeg,
                                          secondDeg: secondDeg, minuteNumber: angles.minuteNumber)
        let swingRad = KeeperCarriage.pendulumAngle(for: frame, pose: pose, mono: mono)
        let tapDip = KeeperCarriage.tapDip(pose: pose, mono: mono)
        let resident = HourHandResident.resolve(for: frame)
        let carriage = KeeperCarriage(style: frame.handStyle, theme: theme, spine: spine,
                                      mono: mono, compact: compact, frost: look.frost, heat: look.heat,
                                      form: living, isWatch: frame.surface == .watch)
        let keeper = KeeperRenderer(size: keeperSize,
                                    outfit: frame.weather.outfit, prop: frame.weather.prop,
                                    temperature: frame.weather.temperature, theme: theme, mono: mono,
                                    simplified: false, showLabel: !compact,
                                    desaturation: frame.weather.desaturation,
                                    pose: pose, handStyle: frame.handStyle,
                                    swingRad: swingRad, tapDip: tapDip, cradled: true,
                                    resident: resident, windSpeed: frame.weather.windSpeed ?? 0,
                                    atmosphere: offline ? .neutral : frame.weather.atmosphere,
                                    wearsMask: !offline && frame.weather.wearsMask)

        // 1. TRUE PHYSICAL WATCH STACK — Hour Hand assembly (pre-blade peekBehind → blade → Carriage rear → Resident → Carriage front & plaque → over-lip sitSwing legs / peekBehind paws).
        keeper.drawPeekBehind(in: &ctx, standingOn: anchor)
        if let lp {
            lp.drawHand(&ctx, kind: .hour, deg: hourDeg)
        } else {
            painter.drawHand(&ctx, kind: .hour, deg: hourDeg, center: C)
        }
        decorateHand(&ctx, deg: hourDeg, length: painter.length(.hour),
                     halfWidth: living.map { LivingHand.halfWidth($0, .hour) } ?? painter.width(.hour),
                     seed: 200, look)
        carriage.drawRear(in: &ctx, anchor: anchor, size: keeperSize, hourDeg: hourDeg, swingRad: swingRad, hop: pose.hop)
        keeper.draw(in: &ctx, standingOn: anchor)
        carriage.drawFront(in: &ctx, anchor: anchor, size: keeperSize, swingRad: swingRad,
                           temperature: frame.weather.temperature,
                           showPlaque: !compact && !(frame.surface == .watch && (mono || offline)))
        keeper.drawOverLipLegs(in: &ctx, standingOn: anchor)
        keeper.drawPeekPaws(in: &ctx, standingOn: anchor)

        // 2. Minute-Hand Living Props (sunny laundry / wind-chime / dusk lantern / rain beads) + solid Minute Hand + post-blade clothespins.
        let minuteProp = MinuteHandPropDirector.resolve(for: frame, minuteDeg: minuteDeg, hourDeg: hourDeg,
                                                        C: C, R: R, printingRect: printingRect)
        let propPainter = MinuteHandPropPainter(R: R, C: C, theme: theme, style: frame.handStyle,
                                                form: living,
                                                ambientPhase: frame.ambientPhase,
                                                windSpeed: frame.weather.windSpeed ?? 0)
        if let minuteProp {
            propPainter.drawBody(in: &ctx, state: minuteProp, minuteDeg: minuteDeg)
        }
        if let lp {
            lp.drawHand(&ctx, kind: .minute, deg: minuteDeg)
        } else {
            painter.drawHand(&ctx, kind: .minute, deg: minuteDeg, center: C)
        }
        decorateHand(&ctx, deg: minuteDeg, length: painter.length(.minute),
                     halfWidth: living.map { LivingHand.halfWidth($0, .minute) } ?? painter.width(.minute),
                     seed: 210, look)
        if let minuteProp {
            propPainter.drawPins(in: &ctx, state: minuteProp, minuteDeg: minuteDeg)
        }

        // Minute-Hand Mover drives the `:00` minute jump (or plays an interactive minute-tip tap preview).
        if let visit = MinuteMoverDirector.resolve(for: frame) {
            companions.drawMinuteMover(&ctx, visit: visit,
                                       settledMinuteDeg: Double(visit.targetMinute) * 6,
                                       liveMinuteDeg: minuteDeg,
                                       season: DialSeason.at(frame.date))
        }

        // 3. Weather Second Hand and active Second-Hand Actor / Rim Cameo.
        // Watch Dial draws the stepped second hand when wrist-up (or opportunistic LTPO3 .seconds), omitting Dial Companions.
        if frame.surface == .app || (frame.surface == .watch && frame.showWatchSecondHand && !frame.isPreview) {
            if let lp {
                lp.drawSecond(&ctx, deg: secondDeg)
            } else {
                painter.drawSecond(&ctx, deg: secondDeg, center: C)
            }
            if let cast = SecondHandCast.resolve(for: frame) {
                let s = frame.secondsIntoMinute
                let atm = frame.weather.atmosphere
                let windParticles: Companions.WindParticulateMode = if offline {
                    .leaves
                } else if weatherCategory == .snow {
                    .snow
                } else if atm.airQuality.dustTier != nil {
                    .sand
                } else if weatherCategory == .rain || weatherCategory == .storm {
                    .none
                } else {
                    .leaves
                }
                let raining = !offline && (weatherCategory == .rain || weatherCategory == .storm)
                let freezingRain = !offline && atm.precipitation.phase == .freezingRain
                let stormy = !offline && weatherCategory == .storm
                if let cameo = cast.cameo {
                    companions.drawCameo(&ctx, active: cameo, actor: cast.actor, handDeg: secondDeg,
                                         seconds: s, ambientPhase: frame.ambientPhase, night: frame.isNight,
                                         weather: frame.weather)
                }
                if let outgoing = cast.outgoing, let p = cast.handoffProgress {
                    if p < 0.5 {
                        companions.drawActor(&ctx, actor: outgoing, handDeg: secondDeg, seconds: s,
                                             ambientPhase: frame.ambientPhase, reaction: cast.reaction,
                                             windStrength: cast.windStrength, windParticles: windParticles,
                                             raining: raining, freezingRain: freezingRain, stormy: stormy, opacity: 1 - p * 2)
                    } else {
                        companions.drawActor(&ctx, actor: cast.actor, handDeg: secondDeg, seconds: s,
                                             ambientPhase: frame.ambientPhase, reaction: cast.reaction,
                                             windStrength: cast.windStrength, windParticles: windParticles,
                                             raining: raining, freezingRain: freezingRain, stormy: stormy, opacity: (p - 0.5) * 2)
                    }
                } else {
                    companions.drawActor(&ctx, actor: cast.actor, handDeg: secondDeg, seconds: s,
                                         ambientPhase: frame.ambientPhase, reaction: cast.reaction,
                                         windStrength: cast.windStrength, windParticles: windParticles,
                                         raining: raining, freezingRain: freezingRain, stormy: stormy)
                }
            }
        }

        if let lp {
            lp.drawCap(&ctx)
        } else {
            let cap = R * 0.042
            ctx.fill(circle(C, cap), with: .color(mono ? .white : (theme.isDark ? Color(hex: 0xCBD4E0) : Color(hex: 0x2E3A4D))))
            ctx.fill(circle(C, cap * 0.45), with: .color(spine))
        }
    }

}
