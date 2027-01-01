import ClockCore
import SwiftUI

/// How cold or hot it feels, as two 0...1 intensities the whole dial dresses for.
struct ThermalLook: Equatable {
    var frost: Double
    var heat: Double

    static let none = ThermalLook(frost: 0, heat: 0)

    init(frost: Double, heat: Double) {
        self.frost = frost
        self.heat = heat
    }

    /// Frost builds from a feels-like of 10° and is full at −5°; heat builds from 22° and is full at 33°.
    /// Stale weather fades both away.
    init(weather: WeatherFace) {
        guard let w = weather.warmth else { self = .none; return }
        let fade = 1 - weather.desaturation
        frost = smoothstep(Warmth.fraction(10), Warmth.fraction(-5), w) * fade
        heat = smoothstep(Warmth.fraction(22), Warmth.fraction(33), w) * fade
    }

    static let icy = Color(hex: 0xDCEEFF)
    static let ice = Color(hex: 0x9CC8EE)
    static let copper = Color(hex: 0xE0763A)
    static let molten = Color(hex: 0xE58A3C)
}

extension DialRenderer {
    var thermal: ThermalLook { mono ? .none : ThermalLook(weather: frame.weather) }

    /// How much bolder frost, icicles, and drips draw on a small dial so they still read at a glance.
    var thermalScale: CGFloat {
        switch frame.surface {
        case .app: 1
        case .widgetFull: 1.6
        case .widgetCompact: 2.4
        case .watch: 1.65
        }
    }

    /// Widgets lean on the plate tint more, since the fine detail is small there.
    private var tintStrength: Double { frame.surface == .app ? 1 : 1.35 }

    // MARK: Plate

    /// The plate cools to ice blue in the cold, warms to apricot in the heat, and shifts subtly for haze/dust.
    /// When thermal heat and dust coincide, the warm blend caps via `max(heatMix, dustMix)` instead of stacking (spec §2.2a, §3.1).
    func plateColors(_ look: ThermalLook) -> (Color, Color) {
        var top = theme.plateTop, bottom = theme.plateBottom
        if look.frost > 0 {
            let (a, b) = theme.isDark ? (Color(hex: 0x17284C), Color(hex: 0x0B1631))
                                      : (Color(hex: 0xDCEAF8), Color(hex: 0xC4D8EE))
            top = top.blended(with: a, by: min(1, look.frost * 0.6 * tintStrength))
            bottom = bottom.blended(with: b, by: min(1, look.frost * 0.6 * tintStrength))
        }

        let heatMix = look.heat > 0 ? min(1, look.heat * 0.55 * tintStrength) : 0
        let aqTint = AtmosphericOptics.plateTint(for: frame.weather)

        if let aqTint, aqTint.kind == .dust {
            let (a, b) = theme.isDark ? (Color(hex: 0x221A12), Color(hex: 0x18120C))
                                      : (Color(hex: 0xDFC396), Color(hex: 0xD2B180))
            let capped = min(0.55, max(heatMix, aqTint.mix * tintStrength))
            top = top.blended(with: a, by: capped)
            bottom = bottom.blended(with: b, by: capped)
        } else {
            if heatMix > 0 {
                let (a, b) = theme.isDark ? (Color(hex: 0x2E1D15), Color(hex: 0x1E130D))
                                          : (Color(hex: 0xF8DAB0), Color(hex: 0xF0C08E))
                top = top.blended(with: a, by: heatMix)
                bottom = bottom.blended(with: b, by: heatMix)
            }
            if let aqTint, aqTint.kind == .haze {
                let (a, b) = theme.isDark ? (Color(hex: 0x161A22), Color(hex: 0x10131A))
                                          : (Color(hex: 0xD5D0C5), Color(hex: 0xC7C2B6))
                let hazeMix = min(0.38, aqTint.mix * tintStrength)
                top = top.blended(with: a, by: hazeMix)
                bottom = bottom.blended(with: b, by: hazeMix)
            }
        }
        return (top, bottom)
    }

    /// Rime at the rim and fern frost growing in toward the hands; heat glow and shimmer rising instead.
    func drawThermalPlate(_ ctx: inout GraphicsContext, _ look: ThermalLook) {
        var c = ctx
        c.clip(to: circle(C, R * DialLayout.rehautInner))
        if look.frost > 0.02 { drawFrost(&c, look.frost) }
        if look.heat > 0.02 { drawHeat(&c, look.heat) }
    }

    private func drawFrost(_ c: inout GraphicsContext, _ f: Double) {
        c.fill(circle(C, R), with: .radialGradient(Gradient(stops: [
            .init(color: .clear, location: 0.55),
            .init(color: ThermalLook.icy.opacity(0.10 + 0.30 * f), location: 0.86),
            .init(color: Color.white.opacity(0.25 + 0.40 * f), location: 1),
        ]), center: C, startRadius: 0, endRadius: R * DialLayout.rehautInner))

        // Fern frost: crystals that branch as they grow inward from the rim, longer the colder it is.
        // Fewer, longer crystals on small dials so each one is visible.
        let count = frame.surface == .widgetCompact ? 18 : frame.surface == .widgetFull ? 30 : 44
        let reach = Double(min(1.5, thermalScale))
        var ferns = Path()
        for k in 0..<count {
            let deg = Double(k) / Double(count) * 360 + Companions.rand(k, 3) * 6
            let length = (0.07 + 0.15 * Companions.rand(k, 4)) * f * reach
            let bend = (Companions.rand(k, 5) - 0.5) * 20
            var prev = polar(0.925, deg)
            ferns.move(to: prev)
            for s in 1...6 {
                let t = Double(s) / 6
                let pt = polar(0.925 - CGFloat(length * t), deg + bend * t)
                ferns.addLine(to: pt)
                let branch = R * CGFloat(length) * 0.38 * CGFloat(1.05 - t)
                let dir = atan2(pt.y - prev.y, pt.x - prev.x)
                for side in [-1.0, 1.0] {
                    let a = dir + side * .pi / 4
                    ferns.move(to: pt)
                    ferns.addLine(to: CGPoint(x: pt.x + branch * cos(a), y: pt.y + branch * sin(a)))
                }
                ferns.move(to: pt)
                prev = pt
            }
        }
        let width = max(0.8, R * 0.0035 * thermalScale)
        if !theme.isDark {
            // A blue under-stroke so white frost reads on a pale plate.
            c.stroke(ferns, with: .color(Color(hex: 0x6F94C0).opacity(0.85 * f)),
                     style: StrokeStyle(lineWidth: width * 2.6, lineCap: .round))
        }
        c.stroke(ferns, with: .color(Color.white.opacity(0.40 + 0.50 * f)), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }

    private func drawHeat(_ c: inout GraphicsContext, _ h: Double) {
        c.fill(circle(C, R), with: .radialGradient(Gradient(stops: [
            .init(color: .clear, location: 0.45),
            .init(color: Color(hex: 0xF2A05A).opacity(0.18 * h), location: 0.8),
            .init(color: ThermalLook.copper.opacity(0.40 * h), location: 1),
        ]), center: C, startRadius: 0, endRadius: R * DialLayout.rehautInner))

        // Heat shimmer: wavy columns of hot air rising up the dial.
        var waves = Path()
        let t = frame.motion == .live ? frame.ambientPhase : 0
        for k in 0..<7 {
            let x0 = C.x + R * CGFloat(-0.6 + 0.2 * Double(k))
            let rise = (t * 0.08 + Companions.rand(k, 6)).truncatingRemainder(dividingBy: 1)
            let y0 = C.y + R * CGFloat(0.75 - 1.3 * rise)
            waves.move(to: CGPoint(x: x0, y: y0))
            for s in 1...8 {
                waves.addLine(to: CGPoint(x: x0 + R * 0.02 * CGFloat(sin(Double(s) * 1.6 + t * 3 + Double(k))),
                                          y: y0 - R * 0.05 * CGFloat(s)))
            }
        }
        c.stroke(waves, with: .color(Color(hex: 0xE8894A).opacity(0.25 * h)),
                 style: StrokeStyle(lineWidth: R * 0.006, lineCap: .round, lineJoin: .round))
    }

    // MARK: Markers and hands

    /// Baton gradient pulled toward ice in the cold and copper in the heat.
    func thermalTint(_ color: Color, _ look: ThermalLook) -> Color {
        var c = color
        if look.frost > 0 { c = c.blended(with: Color(hex: 0xA9C9EA), by: look.frost * 0.45) }
        if look.heat > 0 { c = c.blended(with: ThermalLook.copper, by: look.heat * 0.5) }
        return c
    }

    /// Icicles or melting drips hanging from a marker's lower end.
    func decorateBaton(_ ctx: inout GraphicsContext, from p0: CGPoint, to p1: CGPoint, width: CGFloat, seed: Int,
                       _ look: ThermalLook) {
        let low = p0.y > p1.y ? p0 : p1, high = p0.y > p1.y ? p1 : p0
        let hang = CGPoint(x: low.x, y: low.y + width * 0.4)
        let g = thermalScale
        if look.frost > 0.2 {
            let k = (look.frost - 0.2) / 0.8
            icicle(&ctx, at: hang, length: R * g * CGFloat(0.02 + 0.045 * k) * CGFloat(0.7 + 0.6 * Companions.rand(seed, 9)),
                   width: R * 0.0075 * g)
            // The second, shorter icicle would crowd a small dial.
            if look.frost > 0.55 && frame.surface == .app {
                let mid = CGPoint(x: (low.x * 0.6 + high.x * 0.4), y: (low.y * 0.6 + high.y * 0.4) + width * 0.4)
                icicle(&ctx, at: mid, length: R * CGFloat(0.012 + 0.03 * k) * CGFloat(0.6 + 0.6 * Companions.rand(seed, 10)),
                       width: R * 0.0055)
            }
        }
        if look.heat > 0.3 { meltDrip(&ctx, at: hang, seed: seed, heat: look.heat) }
    }

    /// Frost and icicles on the hour and minute hands, hanging straight down whatever the hand's angle.
    func decorateHand(_ ctx: inout GraphicsContext, deg: Double, length: CGFloat, halfWidth: CGFloat, seed: Int,
                      _ look: ThermalLook) {
        guard look.frost > 0.3 else { return }
        let k = (look.frost - 0.3) / 0.7
        for (i, t) in [0.52, 0.80].enumerated() {
            let a = (deg - 90) * .pi / 180
            let r = length * CGFloat(t)
            // The hand's lower edge at that point.
            let edge = halfWidth * CGFloat(1 - t) * CGFloat(abs(cos(a))) * 0.8
            let p = CGPoint(x: C.x + R * r * cos(a), y: C.y + R * r * sin(a) + R * edge)
            icicle(&ctx, at: p, length: R * thermalScale * CGFloat(0.02 + 0.04 * k) * CGFloat(0.8 + 0.4 * Companions.rand(seed + i, 11)),
                   width: R * 0.007 * thermalScale)
        }
    }

    func icicle(_ ctx: inout GraphicsContext, at p: CGPoint, length: CGFloat, width: CGFloat) {
        var path = Path()
        path.move(to: CGPoint(x: p.x - width, y: p.y))
        path.addQuadCurve(to: CGPoint(x: p.x, y: p.y + length), control: CGPoint(x: p.x - width * 0.3, y: p.y + length * 0.6))
        path.addQuadCurve(to: CGPoint(x: p.x + width, y: p.y), control: CGPoint(x: p.x + width * 0.3, y: p.y + length * 0.6))
        path.closeSubpath()
        ctx.fill(path, with: .linearGradient(
            Gradient(colors: [Color.white.opacity(0.95), Color(hex: 0xBFDDF7).opacity(0.8), ThermalLook.ice.opacity(0.4)]),
            startPoint: p, endPoint: CGPoint(x: p.x, y: p.y + length)))
        ctx.stroke(path, with: .color(Color(hex: 0x7FA9D1).opacity(theme.isDark ? 0.45 : 0.75)),
                   lineWidth: max(0.5, width * 0.18))
        var shine = Path()
        shine.move(to: CGPoint(x: p.x - width * 0.35, y: p.y + length * 0.08))
        shine.addLine(to: CGPoint(x: p.x - width * 0.1, y: p.y + length * 0.55))
        ctx.stroke(shine, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: max(0.5, width * 0.22), lineCap: .round))
    }

    /// A bead of molten metal swelling on the marker and dripping off.
    func meltDrip(_ ctx: inout GraphicsContext, at p: CGPoint, seed: Int, heat: Double) {
        let w = R * 0.009
        let cycle = 2.6 + Companions.rand(seed, 7)
        let t = frame.motion == .live
            ? (frame.ambientPhase / cycle + Companions.rand(seed, 8)).truncatingRemainder(dividingBy: 1)
            : 0.35 + 0.3 * Companions.rand(seed, 8)
        var c = ctx
        c.opacity = heat
        // The bead stays put, swelling.
        let bead = w * CGFloat(0.6 + 0.5 * min(1, t * 2))
        c.fill(Path(ellipseIn: CGRect(x: p.x - bead, y: p.y - bead * 0.4, width: bead * 2, height: bead * 1.8)),
               with: .color(ThermalLook.molten))
        // Then a drop falls away and fades.
        if t > 0.5 {
            let k = (t - 0.5) / 0.5
            let y = p.y + bead + R * 0.07 * CGFloat(k * k)
            var drop = Path()
            drop.move(to: CGPoint(x: p.x, y: y - w * 1.4))
            drop.addQuadCurve(to: CGPoint(x: p.x, y: y + w), control: CGPoint(x: p.x + w * 1.3, y: y + w * 0.2))
            drop.addQuadCurve(to: CGPoint(x: p.x, y: y - w * 1.4), control: CGPoint(x: p.x - w * 1.3, y: y + w * 0.2))
            var d = c
            d.opacity = heat * (1 - k)
            d.fill(drop, with: .color(ThermalLook.molten))
        }
    }
}
