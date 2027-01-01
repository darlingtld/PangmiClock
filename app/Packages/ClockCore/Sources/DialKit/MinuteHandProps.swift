import ClockCore
import Foundation
import SwiftUI

// MARK: Minute-Hand Living Props (Variant A: Storybook Horology · spec §2.4)

/// Restrained, weather-matched miniature domestic scenes along the Minute Hand mid-span.
public enum MinuteHandProp: String, CaseIterable, Sendable, Equatable, Hashable {
    /// Clear/partly-cloudy sunny day: 3 gravity-hanging swaying garments + wooden clothespins.
    case laundry
    /// Rain or mist: 3 translucent water beads swelling and dripping from the lower blade edge.
    case rainBeads
    /// Breezy dry non-laundry day: celadon glass `fūrin` wind-chime with swaying paper strip.
    case windChime
    /// Clear/cloudy dusk & calm night: warm glowing miniature paper lantern.
    case duskLantern
    /// Calm/breezy snow or sub-freezing dry frost: thin top-edge snow dusting + 3 tiny translucent icicles (spec §2.4).
    case frostIcicles
}

/// The 5 sunny-day laundry silhouettes rotated deterministically per hour.
public enum LaundryGarment: String, CaseIterable, Sendable, Equatable, Hashable {
    case tee, sock, towel, shorts, handkerchief
}

/// Resolved Minute-Hand Living Prop state for one rendered frame.
public struct MinuteHandPropState: Sendable, Equatable {
    public var prop: MinuteHandProp
    /// Combined opacity (`0...1`) after non-vertical angle, minute-jump window, crossing, and printing gates.
    public var alpha: Double
    /// Three chosen garments when `prop == .laundry`.
    public var garments: [LaundryGarment]
}

/// Pure, deterministic director for **Minute-Hand Living Props** (spec §2.4, tickets 045 & 046).
public enum MinuteHandPropDirector {
    static let laundryFractions: [CGFloat] = [0.27, 0.40, 0.53]

    /// Evaluates which prop (at most 1) should appear and its smooth fade alpha.
    public static func resolve(for frame: DialFrame, minuteDeg: Double, hourDeg: Double,
                               C: CGPoint = .zero, R: CGFloat = 200,
                               printingRect: CGRect? = nil) -> MinuteHandPropState? {
        guard frame.companionsEnabled,
              frame.surface == .app,
              frame.motion == .live,
              frame.ink == .fullColor,
              !frame.isPreview else { return nil }

        if let form = frame.livingHand, !form.carriesMinuteProps { return nil }

        // Suppress while a live minute-tip tap preview is active so the Minute Hand stays clean.
        if let tap = frame.minuteTap, tap.elapsed < MinuteMoverTapEvent.duration {
            return nil
        }

        // Strict disjoint 7s..55s window yielding cleanly to Minute-Hand Movers (56s..6.5s).
        let s = frame.secondsIntoMinute
        guard s >= 7.0 && s <= 55.0 else { return nil }
        let timeFade = min(smoothstep(7.0, 8.0, s), smoothstep(55.0, 54.0, s))

        // Non-vertical angle gate: |sin(minuteDeg)| fades smoothly across 0.55..0.68.
        let horiz = abs(sin(minuteDeg * .pi / 180.0))
        guard horiz > 0.55 else { return nil }
        let angleFade = smoothstep(0.55, 0.68, horiz)

        // Hour-Hand crossing fade across 18°..28° angular separation.
        let sep = shortestDelta(hourDeg, minuteDeg)
        guard sep > 18.0 else { return nil }
        let crossFade = smoothstep(18.0, 28.0, sep)

        guard let prop = selectProp(for: frame) else { return nil }

        // Dial Printing clearance check (fade cleanly if hanging garments would touch the printed date block).
        if let rect = printingRect, propIntersectsPrinting(prop: prop, minuteDeg: minuteDeg, C: C, R: R, rect: rect) {
            return nil
        }

        let alpha = timeFade * angleFade * crossFade
        guard alpha > 0.01 else { return nil }

        let garments: [LaundryGarment] = prop == .laundry ? pickGarments(for: frame) : []
        return MinuteHandPropState(prop: prop, alpha: alpha, garments: garments)
    }

    static func selectProp(for frame: DialFrame) -> MinuteHandProp? {
        let wx = frame.weather
        let offline = wx.freshness == .unavailable
        let atm = wx.atmosphere
        let cat = offline ? nil : wx.category

        // Severe storms, hail, and blizzards keep the Minute Hand clear (spec §2.4).
        if cat == .storm || atm.precipitation.phase == .hail || atm.isBlizzard(category: cat) { return nil }

        // 1. Rain (incl. drizzle & freezing rain) or mist -> clinging lower-edge water beads.
        if cat == .rain || cat == .mist { return .rainBeads }

        let sunAlt = frame.sky.sunAltitude
        let feels = offline ? 18.0 : (wx.feelsLike ?? wx.temperature ?? 18.0)
        let wind = offline ? 6.0 : (wx.windSpeed ?? 0.0)
        let gust = offline ? 0.0 : (atm.wind.gustKmh ?? 0.0)
        let calmish = wind < 29.0 && gust < 45.0
        let airOk = offline || ((atm.airQuality.hazeTier ?? .light) < .moderate && atm.airQuality.dustTier == nil)
        let severeDust = !offline && atm.airQuality.isSevereDust

        // 2. Calm/breezy snow or sub-freezing dry frost -> thin snow tuft + 3 tiny hanging icicles.
        if cat == .snow {
            return calmish ? .frostIcicles : nil
        }
        if !offline && feels <= 0.0 && atm.precipitation.phase == .none && !severeDust {
            return .frostIcicles
        }

        // 3. Sunny / partly-cloudy warm calm daytime -> hanging laundry line (gated against wind, mugginess, haze/dust).
        let sunny = offline || cat == .clear || cat == .partlyCloudy
        let notOppressive = offline || atm.mugginess != .oppressive
        if sunny && sunAlt > 8.0 && feels >= 8.0 && calmish && notOppressive && airOk {
            return .laundry
        }

        // 4. Breezy dry non-laundry daytime -> celadon glass wind-chime (gated against gale & gust >= 50 km/h; ticket 074).
        if wind >= 12.0 && wind < 50.0 && !atm.isGaleOrStronger && gust < 50.0 && sunAlt >= 4.0 && !severeDust {
            return .windChime
        }

        // 5. Calm dry dusk & night -> warm glowing miniature paper lantern (gated against wind & severe dust).
        if sunAlt < 4.0 && calmish && !severeDust {
            return .duskLantern
        }

        return nil
    }

    static func pickGarments(for frame: DialFrame) -> [LaundryGarment] {
        let epochHour = Int(floor(frame.date.timeIntervalSince1970 / 3600.0))
        let seed = frame.castSeed ^ 0x4C41_554E // "LAUN"
        var pool = LaundryGarment.allCases
        var chosen: [LaundryGarment] = []
        chosen.reserveCapacity(3)
        for slot in 0..<3 {
            let r = SecondHandCast.rand01(seed: seed, channel: UInt64(bitPattern: Int64(epochHour)) &* 37 &+ UInt64(slot * 13 + 5))
            let idx = min(pool.count - 1, Int(r * Double(pool.count)))
            chosen.append(pool.remove(at: idx))
        }
        return chosen
    }

    private static func propIntersectsPrinting(prop: MinuteHandProp, minuteDeg: Double,
                                               C: CGPoint, R: CGFloat, rect: CGRect) -> Bool {
        let a = (minuteDeg - 90.0) * .pi / 180.0
        let fracs: [CGFloat] = (prop == .laundry || prop == .frostIcicles) ? laundryFractions : [0.43]
        let g = R * 0.075
        let padded = rect.insetBy(dx: -g * 0.45, dy: -g * 0.45)
        for f in fracs {
            let px = C.x + R * f * CGFloat(cos(a))
            let py = C.y + R * f * CGFloat(sin(a)) + R * 0.025
            let box = CGRect(x: px - g * 0.65, y: py, width: g * 1.30, height: g * 1.35)
            if box.intersects(padded) { return true }
        }
        return false
    }

    private static func shortestDelta(_ a: Double, _ b: Double) -> Double {
        var d = (b - a).truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        return abs(d)
    }

    private static func smoothstep(_ a: Double, _ b: Double, _ x: Double) -> Double {
        guard a != b else { return x >= b ? 1 : 0 }
        let t = max(0, min(1, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }
}

// MARK: Two-Pass Renderer (Lower-Edge Gravity Body + Post-Blade Wooden Clothespins)

struct MinuteHandPropPainter {
    let R: CGFloat
    let C: CGPoint
    let theme: DialTheme
    let style: HandStyle
    let form: LivingHand?
    let ambientPhase: Double
    let windSpeed: Double

    /// Exact vertical clearance down to the tapered lower edge of the Minute Hand blade at `frac`.
    func bladeBottomOffset(frac: CGFloat, minuteDeg: Double) -> CGFloat {
        let sinAbs = CGFloat(abs(sin(minuteDeg * .pi / 180.0)))
        if let form {
            return LivingHand.halfWidth(form, .minute) * 0.5 * R * sinAbs + R * 0.004
        }
        let len: CGFloat = 0.76
        let w = HandPainter.width(.minute, style: style)
        let localHalfW: CGFloat = switch style {
        case .bauhaus: w * 0.48 * R
        default:
            w * (1 - max(0, min(1, (frac - len * 0.18) / (len * 0.82)))) * R
        }
        return localHalfW * sinAbs + R * 0.004
    }

    private func pinPoint(frac: CGFloat, minuteDeg: Double) -> CGPoint {
        let a = (minuteDeg - 90.0) * .pi / 180.0
        let base = CGPoint(x: C.x + R * frac * CGFloat(cos(a)), y: C.y + R * frac * CGFloat(sin(a)))
        return CGPoint(x: base.x, y: base.y + bladeBottomOffset(frac: frac, minuteDeg: minuteDeg))
    }

    /// Pass 1 (drawn immediately BEFORE the Minute Hand blade): gravity-hanging garments, wind-chime, lantern, or rain beads.
    func drawBody(in ctx: inout GraphicsContext, state: MinuteHandPropState, minuteDeg: Double) {
        guard state.alpha > 0.01 else { return }
        var c = ctx
        c.opacity *= state.alpha

        let g = R * 0.068
        let windFrac = min(1.0, max(0.0, windSpeed / 32.0))
        let maxSwayRad = (4.0 + windFrac * 14.0) * .pi / 180.0
        let t = ambientPhase
        let outlineCol = theme.isDark ? Color.white.opacity(0.42) : Color(hex: 0x1E2430).opacity(0.40)
        let strokeW = max(0.8, g * 0.055)

        switch state.prop {
        case .laundry:
            let fracs = MinuteHandPropDirector.laundryFractions
            for (i, garment) in state.garments.prefix(fracs.count).enumerated() {
                let pin = pinPoint(frac: fracs[i], minuteDeg: minuteDeg)
                let sway = sin(t * (2.2 + windSpeed * 0.09) + Double(i) * 1.35) * maxSwayRad
                var gc = c
                gc.translateBy(x: pin.x, y: pin.y)
                gc.rotate(by: .radians(sway))
                drawGarment(&gc, garment, g: g, outline: outlineCol, lineWidth: strokeW)
            }

        case .windChime:
            let pin = pinPoint(frac: 0.42, minuteDeg: minuteDeg)
            let sway = sin(t * (2.8 + windSpeed * 0.08)) * maxSwayRad * 1.15
            var gc = c
            gc.translateBy(x: pin.x, y: pin.y)
            gc.rotate(by: .radians(sway))
            // Suspension cord
            var cord = Path()
            cord.move(to: .zero); cord.addLine(to: CGPoint(x: 0, y: g * 0.25))
            gc.stroke(cord, with: .color(theme.inkMuted), lineWidth: max(0.8, g * 0.05))
            // Celadon glass bell (`fūrin`)
            var bell = Path()
            bell.addArc(center: CGPoint(x: 0, y: g * 0.48), radius: g * 0.34,
                        startAngle: .radians(.pi * 0.88), endAngle: .radians(.pi * 2.12), clockwise: false)
            bell.closeSubpath()
            gc.fill(bell, with: .color(Color(hex: 0x82D2CE).opacity(0.74)))
            gc.stroke(bell, with: .color(Color(hex: 0x3B7E82)), lineWidth: max(0.9, g * 0.055))
            // Fluttering red-and-white paper strip (`tanzaku`)
            gc.rotate(by: .radians(sway * 0.75))
            let strip = CGRect(x: -g * 0.12, y: g * 0.65, width: g * 0.24, height: g * 0.86)
            gc.fill(Path(strip), with: .color(Color(hex: 0xF7EFE2)))
            gc.fill(Path(CGRect(x: strip.minX, y: strip.minY, width: strip.width, height: g * 0.17)),
                    with: .color(DialTheme.vermilion))
            gc.stroke(Path(strip), with: .color(DialTheme.vermilion.opacity(0.85)), lineWidth: max(0.7, g * 0.045))

        case .duskLantern:
            let pin = pinPoint(frac: 0.44, minuteDeg: minuteDeg)
            let sway = sin(t * 2.0) * (6.0 * .pi / 180.0)
            var gc = c
            gc.translateBy(x: pin.x, y: pin.y)
            gc.rotate(by: .radians(sway))
            // Soft warm ambient halo
            let haloR = g * 1.35
            let haloCenter = CGPoint(x: 0, y: g * 0.62)
            gc.fill(Path(ellipseIn: CGRect(x: haloCenter.x - haloR, y: haloCenter.y - haloR,
                                           width: haloR * 2, height: haloR * 2)),
                    with: .radialGradient(Gradient(colors: [Color(hex: 0xFFC45C).opacity(0.55), Color(hex: 0xFFC45C).opacity(0)]),
                                          center: haloCenter, startRadius: g * 0.1, endRadius: haloR))
            var cord = Path()
            cord.move(to: .zero); cord.addLine(to: CGPoint(x: 0, y: g * 0.24))
            gc.stroke(cord, with: .color(DialTheme.gold), lineWidth: max(0.8, g * 0.05))
            let body = Path(ellipseIn: CGRect(x: -g * 0.34, y: g * 0.20, width: g * 0.68, height: g * 0.84))
            gc.fill(body, with: .color(Color(hex: 0xF7B455)))
            gc.stroke(body, with: .color(Color(hex: 0x9C5818)), lineWidth: max(0.9, g * 0.05))
            gc.fill(Path(CGRect(x: -g * 0.18, y: g * 0.18, width: g * 0.36, height: g * 0.08)), with: .color(Color(hex: 0x3A281A)))
            gc.fill(Path(CGRect(x: -g * 0.15, y: g * 1.00, width: g * 0.30, height: g * 0.08)), with: .color(Color(hex: 0x3A281A)))

        case .rainBeads:
            for i in 0..<3 {
                let p = (t * 0.42 + Double(i) * 0.34).truncatingRemainder(dividingBy: 1.0)
                let pin = pinPoint(frac: 0.29 + CGFloat(i) * 0.13, minuteDeg: minuteDeg)
                let dropY: CGFloat = p < 0.72 ? 0 : CGFloat(pow((p - 0.72) / 0.28, 2)) * g * 1.6
                let beadR = g * (0.12 + 0.11 * CGFloat(min(1.0, p / 0.72)))
                let fade = p < 0.85 ? 0.88 : (1.0 - (p - 0.85) / 0.15)
                var bc = c
                bc.opacity *= max(0, fade)
                let col = theme.isDark ? Color(hex: 0x87CEFA) : Color(hex: 0x3E8ED8)
                bc.fill(Path(ellipseIn: CGRect(x: pin.x - beadR, y: pin.y + dropY - beadR * 0.2,
                                               width: beadR * 2, height: beadR * 2.15)),
                        with: .color(col))
                bc.fill(Path(ellipseIn: CGRect(x: pin.x - beadR * 0.45, y: pin.y + dropY,
                                               width: beadR * 0.65, height: beadR * 0.65)),
                        with: .color(.white.opacity(0.75)))
            }

        case .frostIcicles:
            // Thin soft snow dusting along top edge + 3 tiny translucent hanging icicles (spec §2.4).
            let iceFill = theme.isDark ? Color(hex: 0xDDF0FF).opacity(0.82) : Color(hex: 0xC6E3FA).opacity(0.88)
            let iceEdge = theme.isDark ? Color.white.opacity(0.60) : Color(hex: 0x5A82B4).opacity(0.70)
            for (i, frac) in MinuteHandPropDirector.laundryFractions.enumerated() {
                let pin = pinPoint(frac: frac, minuteDeg: minuteDeg)
                let icicleLen = g * (i == 1 ? 0.92 : 0.64)
                let halfW = g * (i == 1 ? 0.14 : 0.11)
                var icicle = Path()
                icicle.move(to: CGPoint(x: pin.x - halfW, y: pin.y - g * 0.04))
                icicle.addLine(to: CGPoint(x: pin.x + halfW, y: pin.y - g * 0.04))
                icicle.addLine(to: CGPoint(x: pin.x, y: pin.y + icicleLen))
                icicle.closeSubpath()
                c.fill(icicle, with: .color(iceFill))
                c.stroke(icicle, with: .color(iceEdge), lineWidth: max(0.6, g * 0.04))
                // Soft snow cap resting on the upper edge opposite the icicle.
                let a = (minuteDeg - 90.0) * .pi / 180.0
                let topX = C.x + R * frac * CGFloat(cos(a))
                let topY = C.y + R * frac * CGFloat(sin(a)) - bladeBottomOffset(frac: frac, minuteDeg: minuteDeg)
                c.fill(Path(ellipseIn: CGRect(x: topX - g * 0.30, y: topY - g * 0.14,
                                              width: g * 0.60, height: g * 0.22)),
                       with: .color(.white.opacity(theme.isDark ? 0.85 : 0.95)))
            }
        }
    }

    /// Pass 2 (drawn immediately AFTER the Minute Hand blade): miniature wooden clothespins biting onto the lower blade edge.
    func drawPins(in ctx: inout GraphicsContext, state: MinuteHandPropState, minuteDeg: Double) {
        guard state.prop == .laundry, state.alpha > 0.01 else { return }
        var c = ctx
        c.opacity *= state.alpha
        let g = R * 0.068
        for frac in MinuteHandPropDirector.laundryFractions.prefix(state.garments.count) {
            let pin = pinPoint(frac: frac, minuteDeg: minuteDeg)
            let rect = CGRect(x: pin.x - g * 0.10, y: pin.y - g * 0.24, width: g * 0.20, height: g * 0.34)
            c.fill(Path(rect), with: .color(Color(hex: 0xC99552)))
            c.stroke(Path(rect), with: .color(Color(hex: 0x6E4A1E)), lineWidth: max(0.7, g * 0.045))
        }
    }

    private func drawGarment(_ gc: inout GraphicsContext, _ kind: LaundryGarment,
                             g: CGFloat, outline: Color, lineWidth: CGFloat) {
        switch kind {
        case .tee:
            var p = Path()
            p.addLines([
                CGPoint(x: -g * 0.38, y: g * 0.06), CGPoint(x: -g * 0.68, y: g * 0.34),
                CGPoint(x: -g * 0.48, y: g * 0.50), CGPoint(x: -g * 0.34, y: g * 0.36),
                CGPoint(x: -g * 0.36, y: g * 1.02), CGPoint(x: g * 0.36, y: g * 1.02),
                CGPoint(x: g * 0.34, y: g * 0.36),  CGPoint(x: g * 0.48, y: g * 0.50),
                CGPoint(x: g * 0.68, y: g * 0.34),  CGPoint(x: g * 0.38, y: g * 0.06),
            ])
            p.closeSubpath()
            gc.fill(p, with: .color(Color(hex: 0xE8735A)))
            gc.stroke(p, with: .color(outline), lineWidth: lineWidth)
            var collar = Path()
            collar.addArc(center: CGPoint(x: 0, y: g * 0.06), radius: g * 0.16,
                          startAngle: .zero, endAngle: .radians(.pi), clockwise: false)
            gc.fill(collar, with: .color(Color(hex: 0xFFF4E6)))

        case .sock:
            var p = Path()
            p.move(to: CGPoint(x: -g * 0.18, y: g * 0.06))
            p.addLine(to: CGPoint(x: -g * 0.18, y: g * 0.72))
            p.addQuadCurve(to: CGPoint(x: g * 0.28, y: g * 0.96), control: CGPoint(x: -g * 0.18, y: g * 1.02))
            p.addQuadCurve(to: CGPoint(x: g * 0.34, y: g * 0.70), control: CGPoint(x: g * 0.48, y: g * 0.88))
            p.addLine(to: CGPoint(x: g * 0.18, y: g * 0.66))
            p.addLine(to: CGPoint(x: g * 0.18, y: g * 0.06))
            p.closeSubpath()
            gc.fill(p, with: .color(Color(hex: 0x5B9BD5)))
            gc.fill(Path(CGRect(x: -g * 0.18, y: g * 0.26, width: g * 0.36, height: g * 0.13)),
                    with: .color(Color(hex: 0xF4D058)))
            gc.stroke(p, with: .color(outline), lineWidth: lineWidth)

        case .towel:
            let rect = CGRect(x: -g * 0.34, y: g * 0.06, width: g * 0.68, height: g * 0.92)
            let p = Path(roundedRect: rect, cornerRadius: g * 0.06)
            gc.fill(p, with: .color(Color(hex: 0xF5E7C4)))
            gc.fill(Path(CGRect(x: -g * 0.34, y: g * 0.66, width: g * 0.68, height: g * 0.14)),
                    with: .color(Color(hex: 0x6CA67B)))
            gc.stroke(p, with: .color(outline), lineWidth: lineWidth)

        case .shorts:
            var p = Path()
            p.addLines([
                CGPoint(x: -g * 0.34, y: g * 0.06), CGPoint(x: g * 0.34, y: g * 0.06),
                CGPoint(x: g * 0.38, y: g * 0.88),  CGPoint(x: g * 0.06, y: g * 0.88),
                CGPoint(x: 0, y: g * 0.50),         CGPoint(x: -g * 0.06, y: g * 0.88),
                CGPoint(x: -g * 0.38, y: g * 0.88),
            ])
            p.closeSubpath()
            gc.fill(p, with: .color(Color(hex: 0x4E83B8)))
            gc.fill(Path(CGRect(x: -g * 0.34, y: g * 0.06, width: g * 0.68, height: g * 0.14)),
                    with: .color(Color(hex: 0xE6B84C)))
            gc.stroke(p, with: .color(outline), lineWidth: lineWidth)

        case .handkerchief:
            var p = Path()
            p.addLines([
                CGPoint(x: 0, y: g * 0.04), CGPoint(x: g * 0.48, y: g * 0.52),
                CGPoint(x: 0, y: g * 0.98), CGPoint(x: -g * 0.48, y: g * 0.52),
            ])
            p.closeSubpath()
            gc.fill(p, with: .color(Color(hex: 0xFAD4DE)))
            gc.fill(Path(ellipseIn: CGRect(x: -g * 0.11, y: g * 0.41, width: g * 0.22, height: g * 0.22)),
                    with: .color(Color(hex: 0xE67A92)))
            gc.stroke(p, with: .color(outline), lineWidth: lineWidth)
        }
    }
}
