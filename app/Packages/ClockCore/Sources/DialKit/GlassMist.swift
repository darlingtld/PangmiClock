import ClockCore
import SwiftUI

/// Fog condensed on the crystal: a milky veil in front of the hands, as on a window on a foggy morning.
///
/// Thickest at the rim, thinner toward the middle so the hands stay readable. Condensation
/// beads speckle it, a few gather into drips that run down to the bottom, and a soft spot is
/// wiped clear around the Keeper so he can see out.
extension DialRenderer {
    func drawGlassMist(_ ctx: inout GraphicsContext) {
        guard !mono, frame.weather.freshness != .unavailable, frame.weather.category == .mist else { return }
        let strength = (1 - frame.weather.desaturation) * (frame.alwaysDark ? 0.6 : 1)
        guard strength > 0.02 else { return }

        let scale = thermalScale
        let watch = frame.surface == .watch
        let widget = frame.surface != .app
        let compact = frame.surface == .widgetCompact
        let dark = theme.isDark
        let pale = theme.darkness < 0.35
        let isRimeFog = frame.weather.atmosphere.fogKind == .rimeFog
        // At night the fog banks behind already carry the gray; the veil only adds a faint sheen.
        let veil = dark ? Color(hex: 0x8C9AB0) : Color.white
        let face = circle(C, R * 0.97)
        let (keeperSize, feet) = keeperGeometry(hourDeg: frame.handAngles().hour)
        let keeper = CGPoint(x: feet.x, y: feet.y - keeperSize * 0.5)
        let dripWidth = R * 0.006 * scale
        let drips = mistDrips(count: compact ? 3 : 5, keeper: keeper, keeperSize: keeperSize)

        var c = ctx
        c.clip(to: face)
        c.opacity = strength
        c.drawLayer { layer in
            // Milky veil; widgets lean on it more since the fine beads are small there.
            let rim = (dark ? 0.26 : 0.50) * (widget ? 1.1 : 1)
            let middle = (dark ? 0.08 : 0.20) * (widget ? 1.15 : 1)
            layer.fill(face, with: .radialGradient(Gradient(stops: [
                .init(color: veil.opacity(middle), location: 0),
                .init(color: veil.opacity(middle * 1.2), location: 0.6),
                .init(color: veil.opacity(rim), location: 1),
            ]), center: C, startRadius: 0, endRadius: R * 0.97))

            // Uneven breath on the glass: soft blotches drifting very slowly (Watch skips blur filter; spec §3.6).
            var blotches = layer
            if !watch { blotches.addFilter(.blur(radius: R * 0.05)) }
            let t = frame.motion == .live ? frame.ambientPhase * 0.05 : 0
            for i in 0..<(compact ? 5 : 8) {
                let a = Companions.rand(i, 31) * 2 * .pi + t * (0.5 + Companions.rand(i, 32))
                let d = R * CGFloat(0.25 + 0.55 * Companions.rand(i, 33))
                let s = R * CGFloat(0.18 + 0.20 * Companions.rand(i, 34))
                let p = CGPoint(x: C.x + d * CGFloat(cos(a)), y: C.y + d * CGFloat(sin(a)))
                blotches.fill(Path(ellipseIn: CGRect(x: p.x - s, y: p.y - s * 0.7, width: s * 2, height: s * 1.4)),
                              with: .color(veil.opacity(dark ? 0.06 : 0.16)))
            }

            // Wiped clear around the Keeper, soft-edged like a sleeve on cold glass.
            var wipe = layer
            wipe.blendMode = .destinationOut
            if !watch { wipe.addFilter(.blur(radius: keeperSize * 0.25)) }
            let rw = keeperSize * 0.95
            wipe.fill(Path(ellipseIn: CGRect(x: keeper.x - rw, y: keeper.y - rw * 1.1, width: rw * 2, height: rw * 2.2)),
                      with: .color(.black))

            // Each drip clears a line through the mist on its way down.
            var cut = layer
            cut.blendMode = .destinationOut
            for d in drips {
                cut.stroke(d.trail, with: .color(.black), style: StrokeStyle(lineWidth: dripWidth * 1.8, lineCap: .round))
            }
        }

        // Rime fog (WMO 48): delicate crystalline rim frost speckles over the misted glass (spec §3.6).
        if isRimeFog {
            let rimeCount = compact || watch ? 24 : widget ? 42 : 76
            let rimeCol = pale ? Color(hex: 0x5E85B2).opacity(0.75) : Color(hex: 0xE6F2FF).opacity(0.85)
            for i in 0..<rimeCount {
                let a = Companions.rand(i, 71) * 2 * .pi
                let d = R * CGFloat(0.85 + 0.11 * Companions.rand(i, 72))
                let p = CGPoint(x: C.x + d * CGFloat(cos(a)), y: C.y + d * CGFloat(sin(a)))
                if hypot(p.x - keeper.x, p.y - keeper.y) < keeperSize * 1.05 { continue }
                let s = R * CGFloat(0.005 + 0.005 * Companions.rand(i, 73)) * min(scale, 1.8)
                var star = Path()
                star.move(to: CGPoint(x: p.x - s, y: p.y)); star.addLine(to: CGPoint(x: p.x + s, y: p.y))
                star.move(to: CGPoint(x: p.x, y: p.y - s)); star.addLine(to: CGPoint(x: p.x, y: p.y + s))
                c.stroke(star, with: .color(rimeCol), lineWidth: max(0.7, s * 0.35))
            }
        }

        // Condensation beads, denser toward the rim, and a few drips that ran down the glass.
        let beads = compact || watch ? 22 : widget ? 40 : 90
        let bead = dark ? Color.white.opacity(0.45) : Color(hex: 0x6F8296).opacity(0.40)
        for i in 0..<beads {
            let a = Companions.rand(i, 35) * 2 * .pi
            let d = R * CGFloat(0.93 * sqrt(0.25 + 0.75 * Companions.rand(i, 36)))
            let p = CGPoint(x: C.x + d * CGFloat(cos(a)), y: C.y + d * CGFloat(sin(a)))
            if hypot(p.x - keeper.x, p.y - keeper.y) < keeperSize * 1.05 { continue }
            let r = R * CGFloat(0.004 + 0.006 * Companions.rand(i, 37)) * scale
            c.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(bead))
            c.fill(Path(ellipseIn: CGRect(x: p.x - r * 0.5, y: p.y - r * 0.6, width: r * 0.6, height: r * 0.5)),
                   with: .color(.white.opacity(0.8)))
        }
        let ink = (dark ? Color.white : Color(hex: 0x5F7387))
        for d in drips {
            c.stroke(d.trail, with: .color(ink.opacity(0.25)), style: StrokeStyle(lineWidth: dripWidth * 0.6, lineCap: .round))
            let r = dripWidth * 1.4
            c.fill(Path(ellipseIn: CGRect(x: d.end.x - r, y: d.end.y - r, width: r * 2, height: r * 2.3)),
                   with: .color(ink.opacity(0.55)))
            c.fill(Path(ellipseIn: CGRect(x: d.end.x - r * 0.5, y: d.end.y - r * 0.6, width: r * 0.6, height: r * 0.5)),
                   with: .color(.white.opacity(0.9)))
        }
    }

    /// Drips that ran down the misted glass, ending in a bead; none crosses the Keeper.
    private func mistDrips(count: Int, keeper: CGPoint, keeperSize: CGFloat) -> [(trail: Path, end: CGPoint)] {
        (0..<count).compactMap { i in
            let x = C.x + R * CGFloat(Companions.rand(i, 38) * 1.3 - 0.65)
            let top = C.y + R * CGFloat(-0.2 + 0.4 * Companions.rand(i, 39))
            let floor = C.y + sqrt(max(0, (R * 0.93) * (R * 0.93) - (x - C.x) * (x - C.x)))
            let bottom = min(floor - R * 0.02, top + R * CGFloat(0.25 + 0.3 * Companions.rand(i, 40)))
            guard bottom > top else { return nil }
            if abs(x - keeper.x) < keeperSize, top < keeper.y + keeperSize, bottom > keeper.y - keeperSize { return nil }
            var trail = Path()
            trail.move(to: CGPoint(x: x, y: top))
            trail.addQuadCurve(to: CGPoint(x: x, y: bottom), control: CGPoint(x: x + R * 0.01, y: (top + bottom) / 2))
            return (trail, CGPoint(x: x, y: bottom))
        }
    }
}
