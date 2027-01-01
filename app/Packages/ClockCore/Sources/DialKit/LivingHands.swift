import ClockCore
import Foundation
import SwiftUI

// MARK: Frame resolution & Ambient director

public extension DialFrame {
    /// Active Living Hand form for this frame; `nil` when `handForm == .classic` (or unsupported on `.watch`).
    var livingHand: LivingHand? {
        let effective = surface == .watch ? handForm.watchResolved : handForm
        switch effective {
        case .classic: return nil
        case .living(let form): return form
        case .ambient: return LivingHandDirector.ambient(for: self)
        }
    }
}

/// Pure, deterministic selector for `HandStyleMode.auto` (定期轮换, spec §2.1).
/// Cycles cleanly through all five `HandStyle` values with zero consecutive repeats, synced across app and widgets.
public enum HandStyleDirector {
    public static func style(at date: Date, timeZone: TimeZone, cadence: HandRotationCadence) -> HandStyle {
        let slot = cadence.slot(for: date, timeZone: timeZone)
        return LivingHandDirector.pick(from: HandStyle.allCases, slot: slot, salt: 62)
    }
}

/// Pure, deterministic ambient selector for `HandForm.ambient` (随境幻化, spec §2.1a).
/// Uses `handRotationCadence.slot` without `castSeed` so the app and widgets show the same form within each slot.
public enum LivingHandDirector {
    /// Deterministic per-cycle permutation picker: visits every item once per cycle and
    /// guarantees consecutive slots (`slot` and `slot + 1`) never repeat the same item.
    static func pick<T: Equatable>(from list: [T], slot: Int, salt: Int) -> T {
        precondition(!list.isEmpty)
        let n = list.count
        if n == 1 { return list[0] }
        if n == 2 { return list[((slot % 2) + 2) % 2] }

        let cycle = slot >= 0 ? slot / n : (slot - n + 1) / n
        let pos = slot - cycle * n

        func rawPerm(_ c: Int) -> [T] {
            var arr = list
            for i in stride(from: n - 1, through: 1, by: -1) {
                let j = min(i, Int(Companions.rand(c &* 31 &+ i, salt) * Double(i + 1)))
                arr.swapAt(i, j)
            }
            return arr
        }

        var current = rawPerm(cycle)
        // Since n >= 3, swapping indices 0 and 1 never alters index n - 1, so prevLast is invariant.
        let prevLast = rawPerm(cycle - 1)[n - 1]
        if current[0] == prevLast {
            current.swapAt(0, 1)
        }
        return current[pos]
    }

    public static func ambient(for frame: DialFrame) -> LivingHand {
        let offline = frame.weather.freshness == .unavailable
        let atm = frame.weather.atmosphere
        let cat = offline ? nil : frame.weather.category
        let slot = frame.handRotationCadence.slot(for: frame.date, timeZone: frame.timeZone)

        // New Ambient priority (spec §2.1a, ticket 073): severe hazards -> snow/rimeFog -> rain/mist -> dry high wind -> festival -> clear night -> day rotation.
        if !offline && (cat == .storm || atm.precipitation.phase == .hail || atm.airQuality.isSevereDust) {
            return .brassExpress
        }
        if !offline && (cat == .snow || atm.fogKind == .rimeFog) {
            return .livingBranch
        }
        if !offline && (cat == .rain || cat == .mist) {
            return .koiStream
        }
        let dryHighWind = !offline && (atm.isWindyOrStronger || (frame.weather.windSpeed ?? 0) >= 29) && atm.airQuality.dustTier == nil
        if dryHighWind {
            return .windLeaves
        }
        if DialFestival.at(frame.date, timeZone: frame.timeZone) != nil { return .marchingCrowd }
        if frame.isNight {
            if offline || atm.isClearSkyVisibility(category: cat) { return .starStream }
            return Self.pick(from: [.brassExpress, .pangmiParade, .marchingCrowd], slot: slot, salt: 61)
        }
        return Self.pick(from: [.livingBranch, .marchingCrowd, .pangmiParade, .koiStream, .brassExpress], slot: slot, salt: 61)
    }
}

// MARK: Form geometry & prop gate

extension LivingHand {
    /// Obstacle half-width in R units (stays within Ink Brush's 0.084 / 0.064 bounds).
    static func halfWidth(_ form: LivingHand, _ kind: HandPainter.Kind) -> CGFloat {
        switch (form, kind) {
        case (.marchingCrowd, .hour): 0.070
        case (.marchingCrowd, .minute): 0.060
        case (.livingBranch, .hour): 0.075
        case (.livingBranch, .minute): 0.062
        case (.windLeaves, .hour): 0.080
        case (.windLeaves, .minute): 0.064
        case (.starStream, .hour): 0.060
        case (.starStream, .minute): 0.052
        case (.koiStream, .hour): 0.065
        case (.koiStream, .minute): 0.058
        case (.pangmiParade, .hour): 0.072
        case (.pangmiParade, .minute): 0.062
        case (.brassExpress, .hour): 0.064
        case (.brassExpress, .minute): 0.054
        }
    }

    /// Only forms with a physical line/branch/rail carry Minute-Hand Living Props.
    var carriesMinuteProps: Bool {
        switch self {
        case .livingBranch, .pangmiParade, .brassExpress: true
        case .marchingCrowd, .windLeaves, .starStream, .koiStream: false
        }
    }

    /// Reading-line / joinery color for the Keeper Carriage blade yoke.
    func joineryColor(spine: Color, theme: DialTheme) -> Color {
        switch self {
        case .livingBranch: theme.isDark ? Color(hex: 0xC9B39A) : Color(hex: 0x5A3F2C)
        case .brassExpress: Color(hex: 0xB8913F)
        default: spine
        }
    }
}

// MARK: Seasonal foliage palette

enum SeasonPalette {
    static func leaf(_ season: DialSeason, _ i: Int) -> Color {
        switch season {
        case .spring: i % 2 == 0 ? Color(hex: 0xF3B6C8) : Color(hex: 0xFADBE4)
        case .summer: i % 2 == 0 ? Color(hex: 0x5E8C4A) : Color(hex: 0x86B062)
        case .autumn: i % 2 == 0 ? Color(hex: 0xD9762B) : Color(hex: 0xE8B83A)
        case .winter: i % 3 == 2 ? Color(hex: 0xC8323C) : Color(hex: 0x3E6B5A)
        }
    }

    static func hasSnowEdge(_ season: DialSeason, _ i: Int) -> Bool {
        season == .winter && i % 3 != 2
    }
}

// MARK: Living Hand Painter

/// Renders hour, minute, and second hands plus center cap for the seven Living Hand forms.
struct LivingHandPainter {
    let form: LivingHand
    let base: HandPainter
    /// Animation phase in seconds (`0` when `.still` or `mono`).
    let t: Double
    let season: DialSeason
    let night: Bool
    let wet: Bool
    let wind: Double
    let weatherCategory: WeatherCategory?
    let atmosphere: AtmosphericProfile
    let surface: DialSurface
    let R: CGFloat
    let C: CGPoint

    /// Element unit size scaled for compact iPhone and widget readability.
    var u: CGFloat {
        let k: CGFloat = switch surface {
        case .app: 1.0
        case .widgetFull: 1.15
        case .widgetCompact: 1.35
        case .watch: 1.20
        }
        return R * 0.050 * (R < 330 ? 1.15 : 1.0) * k
    }

    var isPalePlate: Bool { base.theme.darkness < 0.35 }

    func count(_ n: Int) -> Int {
        switch surface {
        case .widgetCompact: max(2, Int((Double(n) * 0.6).rounded()))
        case .watch: max(3, Int((Double(n) * 0.72).rounded()))
        default: n
        }
    }

    /// Outward conveyor drift along the hand axis (`r` in R units, `alpha` smoothed at both ends).
    func drift(_ i: Int, of n: Int, v: Double, len: CGFloat) -> (u: Double, r: CGFloat, alpha: Double) {
        let raw = (Double(i) / Double(max(1, n)) + t * v).truncatingRemainder(dividingBy: 1.0)
        let frac = raw < 0 ? raw + 1.0 : raw
        let r = len * CGFloat(0.16 + 0.72 * frac)
        let alpha = smoothstep(0.0, 0.12, frac) * smoothstep(1.0, 0.88, frac)
        return (frac, r, alpha)
    }

    /// World point along the hand at radius `r` (in R units) and perpendicular offset `lateral` (in points).
    func worldPoint(r: CGFloat, deg: Double, lateral: CGFloat = 0) -> CGPoint {
        let a = (deg - 90.0) * .pi / 180.0
        let ca = CGFloat(cos(a)), sa = CGFloat(sin(a))
        return CGPoint(x: C.x + r * R * ca - lateral * sa,
                       y: C.y + r * R * sa + lateral * ca)
    }

    /// True when the hand points into the left semicircle (6–12 o'clock), so upright figures mirror left
    /// and along-axis figures flip `y` so roofs and fins stay skyward.
    func isLeftHalf(_ deg: Double) -> Bool {
        cos((deg - 90.0) * .pi / 180.0) < -1e-6
    }

    /// Strokes a form's continuous reading line with a subtle dark backing on pale day plates
    /// so mild champagne and frost Thermal Spine colors stay readable at a glance.
    func strokeReadingLine(_ c: inout GraphicsContext, _ path: Path, width: CGFloat,
                           color: Color, dash: [CGFloat] = []) {
        let style = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: dash)
        if !base.mono && isPalePlate {
            let backStyle = StrokeStyle(lineWidth: width + max(1.0, R * 0.0045),
                                        lineCap: .round, lineJoin: .round, dash: dash)
            c.stroke(path, with: .color(Color(hex: 0x2A241E).opacity(0.32)), style: backStyle)
        }
        c.stroke(path, with: .color(color), style: style)
    }

    /// Paints a glowing dot/lantern/lamp respecting the pale-plate rule.
    func drawGlow(_ c: inout GraphicsContext, at pt: CGPoint, radius: CGFloat,
                  color: Color = Color(hex: 0xF4D282), edge: Color = Color(hex: 0x6B5021)) {
        if base.mono {
            c.fill(Path(ellipseIn: CGRect(x: pt.x - radius, y: pt.y - radius, width: radius * 2, height: radius * 2)),
                   with: .color(.white))
            return
        }
        if isPalePlate {
            let disc = Path(ellipseIn: CGRect(x: pt.x - radius, y: pt.y - radius, width: radius * 2, height: radius * 2))
            c.fill(disc, with: .color(color))
            c.stroke(disc, with: .color(edge), lineWidth: max(0.8, radius * 0.25))
        } else {
            var glow = c
            glow.blendMode = .plusLighter
            let hr = radius * 2.2
            glow.fill(Path(ellipseIn: CGRect(x: pt.x - hr, y: pt.y - hr, width: hr * 2, height: hr * 2)),
                      with: .radialGradient(Gradient(colors: [color.opacity(0.85), color.opacity(0)]),
                                            center: pt, startRadius: radius * 0.1, endRadius: hr))
            c.fill(Path(ellipseIn: CGRect(x: pt.x - radius, y: pt.y - radius, width: radius * 2, height: radius * 2)),
                   with: .color(Color(hex: 0xFFF5D1)))
        }
    }

    /// Paints a 5-point star centered at `pt` with outer radius `outerR`.
    func starPath(at pt: CGPoint, outerR: CGFloat, innerRatio: CGFloat = 0.44, rotation: Double = 0) -> Path {
        var path = Path()
        for k in 0..<10 {
            let a = rotation + Double(k) * .pi / 5.0 - .pi / 2.0
            let r = k % 2 == 0 ? outerR : outerR * innerRatio
            let p = CGPoint(x: pt.x + r * CGFloat(cos(a)), y: pt.y + r * CGFloat(sin(a)))
            if k == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }

    // MARK: Hour and minute hand

    func drawHand(_ ctx: inout GraphicsContext, kind: HandPainter.Kind, deg: Double) {
        let len = base.length(kind)
        let hw = LivingHand.halfWidth(form, kind)
        let envelope = Path(roundedRect: CGRect(
            x: -hw * 0.7 * R,
            y: -len * R,
            width: hw * 1.4 * R,
            height: (len + 0.06) * R
        ), cornerRadius: hw * 0.4 * R)

        if !base.mono && base.heat > 0.05 {
            var hc = ctx
            hc.translateBy(x: C.x, y: C.y)
            hc.rotate(by: .degrees(deg))
            base.drawHeatAura(hc, outline: envelope)
        }

        var target = ctx
        if !base.mono {
            target.addFilter(.shadow(color: base.theme.shadow, radius: R * 0.008, x: R * 0.010, y: R * 0.016))
        }
        target.drawLayer { layer in
            drawForm(&layer, kind: kind, deg: deg, len: len, hw: hw)

            if !base.mono && base.frost > 0.05 {
                var fc = layer
                fc.translateBy(x: C.x, y: C.y)
                fc.rotate(by: .degrees(deg))
                fc.blendMode = .sourceAtop
                fc.fill(envelope, with: .color(Color(hex: 0xE6F1FC).opacity(0.35 * base.frost)))
                base.drawRime(&fc, outline: envelope, len: len, w: hw, tintOnly: true)
            }
        }
    }

    // MARK: Second hand

    func drawSecond(_ ctx: inout GraphicsContext, deg: Double) {
        let color = base.mono ? Color.white : base.accent(base.category)
        var c = ctx
        c.translateBy(x: C.x, y: C.y)
        c.rotate(by: .degrees(deg))

        let len: CGFloat = 0.82
        let tail: CGFloat = 0.22
        let lineW = R * 0.008
        let tipY = -len * 0.86 * R
        let tipR = R * 0.022

        // Shaft path per form (runs from +tail*0.8*R up to -len*R).
        var shaft = Path()
        switch form {
        case .marchingCrowd:
            shaft.move(to: CGPoint(x: 0, y: tail * 0.8 * R))
            shaft.addLine(to: CGPoint(x: 0, y: -len * R))
        case .livingBranch:
            shaft.move(to: CGPoint(x: 0, y: tail * 0.8 * R))
            shaft.addCurve(to: CGPoint(x: 0, y: -len * R),
                           control1: CGPoint(x: -R * 0.014, y: -len * 0.22 * R),
                           control2: CGPoint(x: R * 0.012, y: -len * 0.62 * R))
        case .windLeaves, .koiStream, .pangmiParade:
            let amp: CGFloat = form == .windLeaves ? 0.016 : (form == .koiStream ? 0.012 : 0.010)
            let waves: Double = form == .windLeaves ? 2.5 : 3.0
            let steps = 28
            for k in 0...steps {
                let frac = Double(k) / Double(steps)
                let y = (tail * 0.8 - CGFloat(frac) * (len + tail * 0.8)) * R
                let env = sin(frac * .pi)
                let x = sin(frac * waves * 2 * .pi) * Double(amp * R) * env
                let pt = CGPoint(x: x, y: y)
                if k == 0 { shaft.move(to: pt) } else { shaft.addLine(to: pt) }
            }
        case .starStream:
            shaft.move(to: CGPoint(x: 0, y: tail * 0.8 * R))
            shaft.addLine(to: CGPoint(x: R * 0.008, y: -len * 0.35 * R))
            shaft.addLine(to: CGPoint(x: -R * 0.007, y: -len * 0.65 * R))
            shaft.addLine(to: CGPoint(x: 0, y: -len * R))
        case .brassExpress:
            shaft.move(to: CGPoint(x: 0, y: tail * 0.8 * R))
            shaft.addLine(to: CGPoint(x: 0, y: -len * R))
        }

        if !base.mono {
            var sc = c
            sc.translateBy(x: R * 0.007, y: R * 0.012)
            sc.stroke(shaft, with: .color(base.theme.shadow), style: StrokeStyle(lineWidth: lineW, lineCap: .round))
        }
        c.stroke(shaft, with: .color(color), style: StrokeStyle(lineWidth: lineW, lineCap: .round, lineJoin: .round))

        if form == .brassExpress {
            var ties = Path()
            for k in 1...7 {
                let y = -len * CGFloat(k) * 0.11 * R
                ties.move(to: CGPoint(x: -R * 0.011, y: y))
                ties.addLine(to: CGPoint(x: R * 0.011, y: y))
            }
            c.stroke(ties, with: .color(color.opacity(0.7)), lineWidth: max(0.8, R * 0.004))
        }

        // Tip ornament at 0.86 len (radius R * 0.022).
        switch form {
        case .marchingCrowd:
            // Pennant flag tip
            var flag = Path()
            flag.move(to: CGPoint(x: 0, y: tipY - tipR * 1.1))
            flag.addLine(to: CGPoint(x: tipR * 1.8, y: tipY - tipR * 0.3))
            flag.addLine(to: CGPoint(x: 0, y: tipY + tipR * 0.5))
            flag.closeSubpath()
            c.fill(flag, with: .color(color))

        case .livingBranch, .windLeaves:
            // Single leaf tip
            var leaf = Path()
            leaf.move(to: CGPoint(x: 0, y: tipY + tipR))
            leaf.addQuadCurve(to: CGPoint(x: 0, y: tipY - tipR * 1.3), control: CGPoint(x: tipR * 1.1, y: tipY - tipR * 0.2))
            leaf.addQuadCurve(to: CGPoint(x: 0, y: tipY + tipR), control: CGPoint(x: -tipR * 1.1, y: tipY - tipR * 0.2))
            c.fill(leaf, with: .color(base.mono ? .white : (form == .livingBranch ? SeasonPalette.leaf(season, 0) : color)))

        case .starStream:
            // Comet tip with 3-dot tail
            let star = starPath(at: CGPoint(x: 0, y: tipY), outerR: tipR * 1.15)
            c.fill(star, with: .color(color))
            for k in 1...3 {
                let r = tipR * (0.42 - CGFloat(k) * 0.09)
                let y = tipY + tipR * CGFloat(k) * 1.15
                c.fill(Path(ellipseIn: CGRect(x: -r, y: y - r, width: r * 2, height: r * 2)),
                       with: .color(color.opacity(1.0 - Double(k) * 0.24)))
            }

        case .koiStream:
            // Small fish tip
            var fish = Path()
            fish.move(to: CGPoint(x: 0, y: tipY - tipR * 1.25))
            fish.addQuadCurve(to: CGPoint(x: 0, y: tipY + tipR * 0.6), control: CGPoint(x: tipR * 0.9, y: tipY - tipR * 0.2))
            fish.addQuadCurve(to: CGPoint(x: 0, y: tipY - tipR * 1.25), control: CGPoint(x: -tipR * 0.9, y: tipY - tipR * 0.2))
            fish.move(to: CGPoint(x: 0, y: tipY + tipR * 0.5))
            fish.addLine(to: CGPoint(x: -tipR * 0.65, y: tipY + tipR * 1.2))
            fish.addLine(to: CGPoint(x: tipR * 0.65, y: tipY + tipR * 1.2))
            fish.closeSubpath()
            c.fill(fish, with: .color(color))

        case .pangmiParade:
            // Feather tip
            var feather = Path()
            feather.move(to: CGPoint(x: 0, y: tipY + tipR * 1.1))
            feather.addQuadCurve(to: CGPoint(x: 0, y: tipY - tipR * 1.35), control: CGPoint(x: tipR * 0.85, y: tipY - tipR * 0.3))
            feather.addQuadCurve(to: CGPoint(x: 0, y: tipY + tipR * 1.1), control: CGPoint(x: -tipR * 0.85, y: tipY - tipR * 0.3))
            c.fill(feather, with: .color(color))
            var quill = Path()
            quill.move(to: CGPoint(x: 0, y: tipY + tipR * 1.2))
            quill.addLine(to: CGPoint(x: 0, y: tipY - tipR * 1.1))
            c.stroke(quill, with: .color(base.mono ? .black : .white.opacity(0.6)), lineWidth: max(0.7, R * 0.003))

        case .brassExpress:
            // Signal-lamp tip
            let housing = Path(ellipseIn: CGRect(x: -tipR, y: tipY - tipR, width: tipR * 2, height: tipR * 2))
            c.fill(housing, with: .color(base.mono ? .white : Color(hex: 0x3D2E1A)))
            drawGlow(&c, at: CGPoint(x: 0, y: tipY), radius: tipR * 0.65, color: color)
        }

        // Preserve the spec §2.3 weather counterweight unchanged.
        base.counterweight(&c, color: color, y: tail * 0.86 * R, r: 0.04 * R)
    }

    // MARK: Center cap

    func drawCap(_ ctx: inout GraphicsContext) {
        let capR = R * 0.050
        let circle = { (r: CGFloat) in Path(ellipseIn: CGRect(x: C.x - r, y: C.y - r, width: r * 2, height: r * 2)) }

        if base.mono {
            ctx.fill(circle(capR), with: .color(.white))
            ctx.fill(circle(capR * 0.45), with: .color(.black))
            return
        }

        let dark = base.theme.isDark
        switch form {
        case .marchingCrowd:
            // Round plaza drum
            ctx.fill(circle(capR), with: .color(Color(hex: 0xB2342B)))
            ctx.fill(circle(capR * 0.82), with: .color(Color(hex: 0xEEDDC2)))
            ctx.stroke(circle(capR), with: .color(Color(hex: 0x6E1F19)), lineWidth: max(1, R * 0.005))
            for k in 0..<8 {
                let a = Double(k) * .pi / 4.0
                let pt = CGPoint(x: C.x + capR * 0.90 * CGFloat(cos(a)), y: C.y + capR * 0.90 * CGFloat(sin(a)))
                let r = capR * 0.08
                ctx.fill(Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)),
                         with: .color(DialTheme.gold))
            }

        case .livingBranch:
            // Tree-stump rings
            ctx.fill(circle(capR), with: .color(dark ? Color(hex: 0x7A5E44) : Color(hex: 0x5A3F2C)))
            ctx.fill(circle(capR * 0.84), with: .color(dark ? Color(hex: 0xC9B39A) : Color(hex: 0xDFC7A7)))
            for f: CGFloat in [0.68, 0.54] {
                ctx.stroke(circle(capR * f), with: .color(Color(hex: 0x7A5B3E).opacity(0.55)),
                           lineWidth: max(0.7, R * 0.003))
            }

        case .windLeaves:
            // Wind-eye swirl
            ctx.fill(circle(capR), with: .color(dark ? Color(hex: 0x263448) : Color(hex: 0xDCE7F0)))
            ctx.stroke(circle(capR), with: .color(dark ? base.spine.opacity(0.85) : Color(hex: 0x4A5B6E)),
                       lineWidth: max(1.1, R * 0.0055))
            for k in 0..<3 {
                var arc = Path()
                let baseA = Double(k) * 2.0 * .pi / 3.0 + t * 0.8
                arc.addArc(center: C, radius: capR * 0.70, startAngle: .radians(baseA),
                           endAngle: .radians(baseA + 1.3), clockwise: false)
                ctx.stroke(arc, with: .color(dark ? base.spine : Color(hex: 0x3D556E)),
                           style: StrokeStyle(lineWidth: max(1.1, R * 0.006), lineCap: .round))
            }

        case .starStream:
            // Astrolabe disc
            ctx.fill(circle(capR), with: .color(Color(hex: 0x162238)))
            ctx.stroke(circle(capR), with: .color(DialTheme.gold), lineWidth: max(1.1, R * 0.006))
            ctx.stroke(circle(capR * 0.74), with: .color(DialTheme.gold.opacity(0.65)), lineWidth: max(0.7, R * 0.003))
            var ticks = Path()
            for k in 0..<4 {
                let a = Double(k) * .pi / 2.0
                ticks.move(to: CGPoint(x: C.x + capR * 0.52 * CGFloat(cos(a)), y: C.y + capR * 0.52 * CGFloat(sin(a))))
                ticks.addLine(to: CGPoint(x: C.x + capR * 0.96 * CGFloat(cos(a)), y: C.y + capR * 0.96 * CGFloat(sin(a))))
            }
            ctx.stroke(ticks, with: .color(DialTheme.gold), lineWidth: max(0.8, R * 0.004))

        case .koiStream:
            // Lily pad with V-notch
            var pad = Path()
            pad.move(to: C)
            pad.addArc(center: C, radius: capR, startAngle: .degrees(24), endAngle: .degrees(336), clockwise: false)
            pad.closeSubpath()
            ctx.fill(pad, with: .color(Color(hex: 0x4E8A58)))
            ctx.stroke(pad, with: .color(Color(hex: 0x2F5E38)), lineWidth: max(0.9, R * 0.004))
            var veins = Path()
            for k in 1...5 {
                let a = Double(k) * .pi / 3.0
                veins.move(to: C)
                veins.addLine(to: CGPoint(x: C.x + capR * 0.85 * CGFloat(cos(a)), y: C.y + capR * 0.85 * CGFloat(sin(a))))
            }
            ctx.stroke(veins, with: .color(Color(hex: 0x86C28E).opacity(0.55)), lineWidth: max(0.6, R * 0.003))

        case .pangmiParade:
            // Yarn ball with spine-color wraps
            ctx.fill(circle(capR), with: .color(Color(hex: 0xF2E5CF)))
            var clipped = ctx
            clipped.clip(to: circle(capR))
            for k in -2...2 {
                let off = CGFloat(k) * capR * 0.34
                var s1 = Path()
                s1.move(to: CGPoint(x: C.x - capR, y: C.y + off))
                s1.addQuadCurve(to: CGPoint(x: C.x + capR, y: C.y + off * 0.6), control: CGPoint(x: C.x, y: C.y + off - capR * 0.3))
                clipped.stroke(s1, with: .color(base.spine.opacity(0.8)), lineWidth: max(1, R * 0.006))
                var s2 = Path()
                s2.move(to: CGPoint(x: C.x + off, y: C.y - capR))
                s2.addQuadCurve(to: CGPoint(x: C.x + off * 0.6, y: C.y + capR), control: CGPoint(x: C.x + off + capR * 0.3, y: C.y))
                clipped.stroke(s2, with: .color(base.spine.opacity(0.5)), lineWidth: max(0.9, R * 0.005))
            }
            ctx.stroke(circle(capR), with: .color(Color(hex: 0x8C735B)), lineWidth: max(0.8, R * 0.004))

        case .brassExpress:
            // Turntable
            ctx.fill(circle(capR), with: .color(Color(hex: 0x2A231B)))
            ctx.stroke(circle(capR), with: .color(Color(hex: 0xD4B062)), lineWidth: max(1.2, R * 0.007))
            var bridge = Path()
            bridge.addRect(CGRect(x: C.x - capR * 0.92, y: C.y - capR * 0.24, width: capR * 1.84, height: capR * 0.48))
            ctx.fill(bridge, with: .color(Color(hex: 0x8C6B2E)))
            ctx.stroke(bridge, with: .color(Color(hex: 0xF3DA94)), lineWidth: max(0.7, R * 0.003))
        }

        // Always finish with the Thermal Spine center disc.
        ctx.fill(circle(R * 0.042 * 0.45), with: .color(base.spine))
    }
}
