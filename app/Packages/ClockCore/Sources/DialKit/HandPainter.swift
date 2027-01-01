import ClockCore
import SwiftUI

/// Hour, minute, and second hands in five artistic styles.
///
/// Every style carries the same information: the Thermal Spine color on the hour and minute
/// hands and the weather counterweight on the second hand. Geometry is in the hand's local frame:
/// origin at the pinion, pointing up (−y), units of R.
struct HandPainter {
    let style: HandStyle
    let theme: DialTheme
    let R: CGFloat
    let mono: Bool
    /// Temperature color for the spine, already faded toward neutral when data is stale.
    let spine: Color
    let category: WeatherCategory?
    /// 0...1 how frosted / how hot the hands look (ThermalLook).
    var frost: Double = 0
    var heat: Double = 0
    /// Bolder rime on small dials (DialRenderer.thermalScale).
    var detailScale: CGFloat = 1
    /// Compact widgets extend the hour tip to 0.60R so it stays unobstructed past the enlarged Carriage.
    var compact: Bool = false
    /// Structured modifiers for subtle ice/sand counterweight highlights (spec §2.3).
    var atmosphere: AtmosphericProfile = .neutral

    enum Kind { case hour, minute }

    // MARK: Proportions (thicker than the original 0.038R / 0.028R Dauphine)

    /// Hand length and half-width as fractions of R; also used to keep the date clear of the hands.
    static func length(_ k: Kind, compact: Bool = false) -> CGFloat {
        k == .hour ? (compact ? DialLayout.hourHandLengthCompact : DialLayout.hourHandLength) : 0.76
    }
    static func width(_ k: Kind, style: HandStyle) -> CGFloat {
        switch style {
        case .observatory: k == .hour ? 0.064 : 0.048
        case .oilPainting: k == .hour ? 0.078 : 0.060
        case .bauhaus: k == .hour ? 0.070 : 0.052
        case .inkBrush: k == .hour ? 0.084 : 0.064
        case .artDeco: k == .hour ? 0.072 : 0.054
        }
    }

    func length(_ k: Kind) -> CGFloat { Self.length(k, compact: compact) }
    func width(_ k: Kind) -> CGFloat { Self.width(k, style: style) }

    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * R, y: y * R) }

    // MARK: Hour and minute

    func drawHand(_ ctx: inout GraphicsContext, kind: Kind, deg: Double, center: CGPoint) {
        var c = ctx
        c.translateBy(x: center.x, y: center.y)
        c.rotate(by: .degrees(deg))
        let len = length(kind), w = width(kind)
        let outline = silhouette(kind, len: len, w: w)

        if mono {
            c.fill(outline, with: .color(.white))
            return
        }
        var s = c
        s.translateBy(x: R * 0.010, y: R * 0.016)
        s.addFilter(.blur(radius: R * 0.008))
        s.fill(outline, with: .color(theme.shadow))
        drawHeatAura(c, outline: outline)

        switch style {
        case .observatory: observatory(&c, outline, len: len, w: w)
        case .oilPainting: oilPainting(&c, outline, kind: kind, len: len, w: w)
        case .bauhaus: bauhaus(&c, outline, kind: kind, len: len, w: w)
        case .inkBrush: inkBrush(&c, outline, len: len, w: w)
        case .artDeco: artDeco(&c, outline, kind: kind, len: len, w: w)
        }

        drawRime(&c, outline: outline, len: len, w: w, tintOnly: false)
    }

    func drawHeatAura(_ c: GraphicsContext, outline: Path) {
        guard heat > 0.05 else { return }
        // Hot to the touch: an orange aura behind the hand.
        var g = c
        g.addFilter(.blur(radius: R * 0.022))
        g.fill(outline, with: .color(ThermalLook.copper.opacity(0.65 * heat)))
    }

    func drawRime(_ c: inout GraphicsContext, outline: Path, len: CGFloat, w: CGFloat, tintOnly: Bool) {
        guard frost > 0.05 else { return }
        // Rime: a frosted coating and a white crust along the edges, with glints of ice.
        if !tintOnly {
            c.fill(outline, with: .color(Color(hex: 0xE6F1FC).opacity(0.28 * frost)))
            c.stroke(outline, with: .color(Color.white.opacity(0.75 * frost)),
                     style: StrokeStyle(lineWidth: R * 0.007 * detailScale, lineJoin: .round))
        }
        for k in 0..<5 {
            let t = 0.25 + 0.14 * CGFloat(k)
            let side: CGFloat = k % 2 == 0 ? -1 : 1
            let pt = p(side * w * (1 - t) * 0.7, -len * t)
            let r = R * 0.006 * min(detailScale, 1.6)
            c.fill(Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)),
                   with: .color(Color.white.opacity(0.9 * frost)))
        }
    }

    func silhouette(_ kind: Kind, len: CGFloat, w: CGFloat) -> Path {
        var path = Path()
        let tail: CGFloat = 0.10
        switch style {
        case .observatory:
            // Dauphine: widest a fifth of the way out, sharp tip.
            path.move(to: p(0, tail))
            path.addLine(to: p(-w, -len * 0.18))
            path.addLine(to: p(0, -len))
            path.addLine(to: p(w, -len * 0.18))
            path.closeSubpath()
        case .oilPainting:
            // Wobbly painted stroke: bulging body, rounded paddle tip.
            path.move(to: p(-w * 0.55, tail))
            path.addCurve(to: p(-w * 0.75, -len * 0.82), control1: p(-w * 1.15, -len * 0.25), control2: p(-w * 0.45, -len * 0.6))
            path.addQuadCurve(to: p(w * 0.75, -len * 0.82), control: p(0, -len * 1.06))
            path.addCurve(to: p(w * 0.55, tail), control1: p(w * 0.5, -len * 0.55), control2: p(w * 1.2, -len * 0.3))
            path.addQuadCurve(to: p(-w * 0.55, tail), control: p(0, tail + w * 0.6))
        case .bauhaus:
            // Plain architectural bar; the hour hand's Thermal Spine disc lives in the Keeper Carriage at 0.38R
            // while the clean square tip projects unobstructed to 0.56R (0.60R compact).
            let half = w * 0.48
            path.addRect(CGRect(x: -half * R, y: -len * R, width: half * 2 * R, height: (len + tail) * R))
        case .inkBrush:
            // Calligraphy stroke: heavy press near the pinion, lifting to a fine split tip.
            path.move(to: p(-w * 0.35, tail))
            path.addCurve(to: p(-w * 0.12, -len * 0.96), control1: p(-w * 1.25, -len * 0.18), control2: p(-w * 0.55, -len * 0.7))
            path.addLine(to: p(0.004, -len))
            path.addCurve(to: p(w * 0.5, tail * 0.4), control1: p(w * 0.4, -len * 0.62), control2: p(w * 1.05, -len * 0.2))
            path.addQuadCurve(to: p(-w * 0.35, tail), control: p(w * 0.1, tail + w * 0.5))
        case .artDeco:
            // Stepped skyscraper: three tiers narrowing upward, then a pointed crown.
            let left: [(CGFloat, CGFloat)] = [
                (-0.6, tail), (-1.0, 0.02), (-1.0, -0.30), (-0.78, -0.30),
                (-0.78, -0.58), (-0.52, -0.58), (-0.52, -0.82),
            ]
            let pts = left.map { p(w * $0.0, $0.1 < 0 ? len * $0.1 : $0.1) }
            path.addLines(pts + [p(0, -len)] + pts.reversed().map { CGPoint(x: -$0.x, y: $0.y) })
            path.closeSubpath()
        }
        return path
    }

    func spineLine(len: CGFloat, from: CGFloat = 0.16, to: CGFloat = 0.78) -> Path {
        var s = Path()
        s.move(to: p(0, -len * from))
        s.addLine(to: p(0, -len * to))
        return s
    }

    func lumeFilament(_ c: inout GraphicsContext, len: CGFloat, w: CGFloat) {
        guard theme.lume > 0.1 else { return }
        c.stroke(spineLine(len: len, from: 0.26, to: 0.70), with: .color(DialTheme.lumeColor.opacity(theme.lume * 0.7)),
                 style: StrokeStyle(lineWidth: max(1, w * R * 0.18), lineCap: .round))
    }

    // MARK: Observatory: faceted blued steel, bright ridge, temperature inlay

    func observatory(_ c: inout GraphicsContext, _ outline: Path, len: CGFloat, w: CGFloat) {
        var left = Path(), right = Path()
        left.move(to: p(0, 0.10)); left.addLine(to: p(-w, -len * 0.18)); left.addLine(to: p(0, -len)); left.closeSubpath()
        right.move(to: p(0, 0.10)); right.addLine(to: p(w, -len * 0.18)); right.addLine(to: p(0, -len)); right.closeSubpath()
        c.fill(left, with: .linearGradient(Gradient(colors: [theme.handEdgeA, theme.handEdgeA.opacity(0.85)]),
                                           startPoint: p(-w, 0), endPoint: p(0, 0)))
        c.fill(right, with: .linearGradient(Gradient(colors: [theme.handEdgeB.opacity(0.9), theme.handEdgeB]),
                                            startPoint: p(0, 0), endPoint: p(w, 0)))
        c.stroke(outline, with: .color(Color.black.opacity(0.25)), lineWidth: R * 0.003)
        c.stroke(spineLine(len: len), with: .color(spine), style: StrokeStyle(lineWidth: w * R * 0.62, lineCap: .round))
        c.stroke(spineLine(len: len, from: 0.2, to: 0.74), with: .color(Color.white.opacity(0.35)),
                 style: StrokeStyle(lineWidth: w * R * 0.12, lineCap: .round))
        lumeFilament(&c, len: len, w: w)
    }

    // MARK: Oil Painting: impasto strokes, warm umber body, painted highlights

    func oilPainting(_ c: inout GraphicsContext, _ outline: Path, kind: Kind, len: CGFloat, w: CGFloat) {
        let body = theme.isDark ? Color(hex: 0x6B4A33) : Color(hex: 0x3B2A20)
        let warm = theme.isDark ? Color(hex: 0xC8935E) : Color(hex: 0x8A5A36)
        c.fill(outline, with: .linearGradient(Gradient(colors: [body, warm, body]),
                                              startPoint: p(-w, 0), endPoint: p(w, 0)))
        var paint = c
        paint.clip(to: outline)
        // Brush bristle ridges running along the stroke.
        for k in 0..<7 {
            let x = -w + w * 2 * CGFloat(k) / 6
            var bristle = Path()
            bristle.move(to: p(x * 0.9, 0.08))
            bristle.addCurve(to: p(x * 0.5, -len * 0.98), control1: p(x * 1.1, -len * 0.3), control2: p(x * 0.7, -len * 0.7))
            paint.stroke(bristle, with: .color((k % 2 == 0 ? Color.white : Color.black).opacity(0.12)),
                         style: StrokeStyle(lineWidth: R * w * 0.12, lineCap: .round))
        }
        // Thick dab of temperature color laid on top, the way a painter loads the brush.
        var dab = Path()
        dab.move(to: p(-w * 0.25, -len * 0.20))
        dab.addCurve(to: p(-w * 0.15, -len * 0.80), control1: p(-w * 0.6, -len * 0.45), control2: p(-w * 0.1, -len * 0.62))
        dab.addQuadCurve(to: p(w * 0.22, -len * 0.20), control: p(w * 0.55, -len * 0.5))
        dab.closeSubpath()
        paint.fill(dab, with: .color(spine))
        paint.stroke(dab, with: .color(Color.white.opacity(0.35)), lineWidth: R * 0.004)
        // Specular impasto highlights.
        for (y, x) in [(0.32, -0.3), (0.55, 0.25), (0.72, -0.1)] {
            paint.fill(Path(ellipseIn: CGRect(x: (x * w - w * 0.18) * R, y: (-len * y - w * 0.1) * R,
                                              width: w * 0.36 * R, height: w * 0.2 * R)),
                       with: .color(Color.white.opacity(0.45)))
        }
        c.stroke(outline, with: .color(Color.black.opacity(0.45)), style: StrokeStyle(lineWidth: R * 0.005, lineJoin: .round))
        lumeFilament(&c, len: len, w: w)
    }

    // MARK: Bauhaus: flat primaries, no gradients, a black outline

    func bauhaus(_ c: inout GraphicsContext, _ outline: Path, kind: Kind, len: CGFloat, w: CGFloat) {
        let base = theme.isDark ? Color(hex: 0xF2EEE4) : Color(hex: 0x161616)
        c.fill(outline, with: .color(base))
        let half = w * 0.5
        // Exposed architectural tip cap carries the Thermal Spine color (hour disc sits inside KeeperCarriage).
        let capFrac: CGFloat = kind == .hour ? 0.13 : 0.20
        c.fill(Path(CGRect(x: -half * 0.96 * R, y: -len * R, width: half * 1.92 * R, height: len * capFrac * R)), with: .color(spine))
        c.fill(Path(CGRect(x: -half * 0.4 * R, y: -len * 0.62 * R, width: half * 0.8 * R, height: len * 0.4 * R)),
               with: .color(spine))
        c.stroke(outline, with: .color(theme.isDark ? .black : .white.opacity(0.5)), lineWidth: R * 0.004)
        lumeFilament(&c, len: len, w: w)
    }

    // MARK: Ink Brush: black ink with dry-brush streaks and a red seal

    func inkBrush(_ c: inout GraphicsContext, _ outline: Path, len: CGFloat, w: CGFloat) {
        let ink = theme.isDark ? Color(hex: 0xE9E4D8) : Color(hex: 0x14110F)
        c.fill(outline, with: .color(ink))
        var dry = c
        dry.clip(to: outline)
        // Dry-brush gaps where the bristles ran out of ink.
        for k in 0..<5 {
            let x = -w * 0.6 + w * 1.2 * CGFloat(k) / 4
            var gap = Path()
            gap.move(to: p(x, -len * 0.55))
            gap.addCurve(to: p(x * 0.3, -len * 0.98), control1: p(x * 0.9, -len * 0.7), control2: p(x * 0.5, -len * 0.85))
            dry.stroke(gap, with: .color((theme.isDark ? Color.black : Color.white).opacity(0.35)),
                       style: StrokeStyle(lineWidth: R * w * 0.08, lineCap: .round))
        }
        // Square seal (印章) in temperature color near the pinion.
        let seal = w * 0.62
        c.fill(Path(roundedRect: CGRect(x: -seal * 0.5 * R, y: -(len * 0.26 + seal * 0.5) * R, width: seal * R, height: seal * R),
                    cornerRadius: seal * 0.12 * R), with: .color(spine))
        c.stroke(Path(roundedRect: CGRect(x: -seal * 0.34 * R, y: -(len * 0.26 + seal * 0.34) * R, width: seal * 0.68 * R,
                                          height: seal * 0.68 * R), cornerRadius: seal * 0.06 * R),
                 with: .color(Color.white.opacity(0.75)), lineWidth: R * 0.003)
        lumeFilament(&c, len: len, w: w)
    }

    // MARK: Art Deco: polished gold tiers with a temperature enamel inlay

    func artDeco(_ c: inout GraphicsContext, _ outline: Path, kind: Kind, len: CGFloat, w: CGFloat) {
        let gold = [Color(hex: 0x8A6A2E), Color(hex: 0xF3DA94), Color(hex: 0xB8913F), Color(hex: 0xF7E6B0), Color(hex: 0x8A6A2E)]
        c.fill(outline, with: .linearGradient(Gradient(colors: gold), startPoint: p(-w, 0), endPoint: p(w, 0)))
        // Enamel inlay inside the middle tier.
        var enamel = Path()
        enamel.move(to: p(-w * 0.38, -len * 0.12))
        enamel.addLine(to: p(-w * 0.38, -len * 0.62))
        enamel.addLine(to: p(0, -len * 0.78))
        enamel.addLine(to: p(w * 0.38, -len * 0.62))
        enamel.addLine(to: p(w * 0.38, -len * 0.12))
        enamel.closeSubpath()
        c.fill(enamel, with: .color(spine))
        c.stroke(enamel, with: .color(Color(hex: 0x6B5021)), lineWidth: R * 0.003)
        // Sunburst engraving lines on the lowest tier.
        var engrave = Path()
        for k in -2...2 {
            engrave.move(to: p(0, 0.06))
            engrave.addLine(to: p(w * 0.22 * CGFloat(k), -len * 0.10))
        }
        c.stroke(engrave, with: .color(Color(hex: 0x6B5021).opacity(0.6)), lineWidth: R * 0.002)
        c.stroke(outline, with: .color(Color(hex: 0x5C4318)), style: StrokeStyle(lineWidth: R * 0.004, lineJoin: .miter))
        lumeFilament(&c, len: len, w: w)
    }

    // MARK: Second hand: style-matched shaft, weather counterweight

    func accent(_ category: WeatherCategory?) -> Color {
        let base: Color = switch category {
        case .clear: DialTheme.gold
        case .partlyCloudy, .overcast: theme.isDark ? Color(hex: 0xBCC7D6) : Color(hex: 0x6A7688)
        case .mist: theme.isDark ? Color(hex: 0xA6B6C9) : Color(hex: 0x7E8D9E)
        case .rain: DialTheme.cobalt
        case .snow: theme.isDark ? Color(hex: 0xDCEEFF) : Color(hex: 0x5F8FBF)
        case .storm: DialTheme.vermilion
        case nil: theme.isDark ? Color(hex: 0xB8C4D4) : Color(hex: 0x4E5B6E)
        }
        // Subtle matte sand-gold tint on clear/cloudy heavy dust without inventing a new icon (spec §2.3).
        if atmosphere.airQuality.dustTier == .heavy,
           category == .clear || category == .partlyCloudy || category == .overcast {
            return base.blended(with: Color(hex: 0xC8A05A), by: 0.45)
        }
        return base
    }

    func drawSecond(_ ctx: inout GraphicsContext, deg: Double, center: CGPoint) {
        let color = mono ? Color.white : accent(category)
        var c = ctx
        c.translateBy(x: center.x, y: center.y)
        c.rotate(by: .degrees(deg))
        let len: CGFloat = 0.82, tail: CGFloat = 0.22
        let width: CGFloat = switch style {
        case .bauhaus: 0.016
        case .oilPainting, .inkBrush: 0.015
        default: 0.012
        }

        var shaft = Path()
        switch style {
        case .oilPainting, .inkBrush:
            // Tapered brush line.
            shaft.move(to: p(-width * 0.6, tail * 0.8))
            shaft.addQuadCurve(to: p(0, -len), control: p(-width * 0.9, -len * 0.4))
            shaft.addQuadCurve(to: p(width * 0.6, tail * 0.8), control: p(width * 0.9, -len * 0.4))
            shaft.closeSubpath()
        default:
            shaft.addRoundedRect(in: CGRect(x: -width * 0.5 * R, y: -len * R, width: width * R, height: (len + tail * 0.8) * R),
                                 cornerSize: CGSize(width: width * 0.5 * R, height: width * 0.5 * R))
        }
        if !mono {
            var s = c
            s.translateBy(x: R * 0.007, y: R * 0.012)
            s.fill(shaft, with: .color(theme.shadow))
        }
        c.fill(shaft, with: .color(color))

        // Tip ornament.
        if style == .artDeco {
            var star = Path()
            for k in 0..<8 {
                let a = Double(k) * .pi / 4
                let r: CGFloat = k % 2 == 0 ? 0.032 : 0.014
                let pt = p(r * CGFloat(sin(a)), -len * 0.86 - r * CGFloat(cos(a)))
                k == 0 ? star.move(to: pt) : star.addLine(to: pt)
            }
            star.closeSubpath()
            c.fill(star, with: .color(color))
        } else if style == .bauhaus {
            c.fill(Path(CGRect(x: -0.02 * R, y: -(len * 0.86 + 0.02) * R, width: 0.04 * R, height: 0.04 * R)), with: .color(color))
        } else {
            c.fill(Path(ellipseIn: CGRect(x: -0.017 * R, y: -(len * 0.86 + 0.017) * R, width: 0.034 * R, height: 0.034 * R)),
                   with: .color(color))
        }
        counterweight(&c, color: color, y: tail * 0.86 * R, r: 0.04 * R)
    }

    /// The weather motif on the second hand's tail (spec §2.3), drawn larger.
    func counterweight(_ c: inout GraphicsContext, color: Color, y cy: CGFloat, r cr: CGFloat) {
        let stroke = StrokeStyle(lineWidth: R * 0.009, lineCap: .round)
        let hole = theme.isDark ? Color(hex: 0x111622) : Color(hex: 0xF4EFE6)
        func circle(_ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: -r, y: cy - r, width: r * 2, height: r * 2)) }
        switch mono ? nil : category {
        case .clear:
            c.fill(circle(cr), with: .color(color))
            c.fill(circle(cr * 0.45), with: .color(hole))
            var rays = Path()
            for k in 0..<8 {
                let a = Double(k) * .pi / 4
                rays.move(to: CGPoint(x: cr * 1.2 * cos(a), y: cy + cr * 1.2 * sin(a)))
                rays.addLine(to: CGPoint(x: cr * 1.55 * cos(a), y: cy + cr * 1.55 * sin(a)))
            }
            c.stroke(rays, with: .color(color), style: stroke)
        case .partlyCloudy, .overcast:
            c.stroke(circle(cr), with: .color(color), style: stroke)
            if category == .overcast { c.fill(circle(cr * 0.5), with: .color(color)) }
        case .mist:
            var bars = Path()
            for o in [-0.6, 0, 0.6] {
                bars.move(to: CGPoint(x: -cr, y: cy + CGFloat(o) * cr))
                bars.addLine(to: CGPoint(x: cr, y: cy + CGFloat(o) * cr))
            }
            c.stroke(bars, with: .color(color), style: stroke)
        case .rain:
            var drop = Path()
            drop.move(to: CGPoint(x: 0, y: cy - cr * 1.35))
            drop.addCurve(to: CGPoint(x: 0, y: cy + cr * 1.05), control1: CGPoint(x: cr * 1.05, y: cy - cr * 0.1),
                          control2: CGPoint(x: cr * 1.1, y: cy + cr * 0.95))
            drop.addCurve(to: CGPoint(x: 0, y: cy - cr * 1.35), control1: CGPoint(x: -cr * 1.1, y: cy + cr * 0.95),
                          control2: CGPoint(x: -cr * 1.05, y: cy - cr * 0.1))
            c.fill(drop, with: .color(color))
            if atmosphere.precipitation.phase == .freezingRain {
                c.fill(circle(cr * 0.34), with: .color(Color(hex: 0xEBF8FF).opacity(0.95)))
            }
        case .snow:
            var crystal = Path()
            for k in 0..<3 {
                let a = Double(k) * .pi / 3
                crystal.move(to: CGPoint(x: -cr * 1.2 * cos(a), y: cy - cr * 1.2 * sin(a)))
                crystal.addLine(to: CGPoint(x: cr * 1.2 * cos(a), y: cy + cr * 1.2 * sin(a)))
            }
            c.stroke(crystal, with: .color(color), style: stroke)
        case .storm:
            var bolt = Path()
            bolt.addLines([CGPoint(x: cr * 0.4, y: cy - cr * 1.35), CGPoint(x: -cr * 0.75, y: cy - cr * 0.05),
                           CGPoint(x: cr * 0.15, y: cy - cr * 0.05), CGPoint(x: -cr * 0.5, y: cy + cr * 1.4),
                           CGPoint(x: cr * 0.78, y: cy + cr * 0.1), CGPoint(x: -cr * 0.12, y: cy + cr * 0.1)])
            bolt.closeSubpath()
            c.fill(bolt, with: .color(color))
            if atmosphere.precipitation.phase == .hail {
                c.fill(circle(cr * 0.30), with: .color(Color(hex: 0xEBF8FF).opacity(0.95)))
            }
        case nil:
            c.fill(circle(cr * 0.7), with: .color(color))
        }
    }
}
