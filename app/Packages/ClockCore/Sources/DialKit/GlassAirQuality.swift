import ClockCore
import SwiftUI

/// Air-quality veil and airborne dust/sand particulates on the crystal (`GlassAirQuality`, spec §3.6).
///
/// Follows every glass-layer rule: early exit on `mono` or `.unavailable`, fades by `1 - desaturation`,
/// scales with `thermalScale`, keeps clear of the Keeper and printed date, uses painted dark-edge
/// contrast on pale day plates (`darkness < 0.35`), and renders deterministically in `.snapshot` widgets.
extension DialRenderer {
    func drawGlassAirQuality(_ ctx: inout GraphicsContext, printing: PrintingPlacement.Placed?) {
        guard !mono, frame.weather.freshness != .unavailable else { return }
        let aq = frame.weather.atmosphere.airQuality
        let isDust: Bool
        let tier: AirQualityTier
        let blowing: Bool
        let wet: Double
        switch aq {
        case .dust(let t, let b, _, let w):
            isDust = true; tier = t; blowing = b; wet = w
        case .haze(let t, let w):
            isDust = false; tier = t; blowing = false; wet = w
        case .clean, .unknown:
            return
        }

        let tierStrength: Double = switch tier {
        case .light: 0.35
        case .moderate: 0.62
        case .heavy: 0.88
        }
        let strength = tierStrength * wet * (1 - frame.weather.desaturation) * (frame.alwaysDark ? 0.65 : 1.0)
        guard strength > 0.02 else { return }

        let compact = frame.surface == .widgetCompact
        let watch = frame.surface == .watch
        let widget = frame.surface != .app
        let scale = min(thermalScale, 2.0)
        let pale = theme.darkness < 0.35
        let live = frame.motion == .live
        let t = live ? frame.ambientPhase : 0
        let face = circle(C, R * 0.97)
        let (keeperSize, feet) = keeperGeometry(hourDeg: frame.handAngles().hour)
        let keeper = CGPoint(x: feet.x, y: feet.y - keeperSize * 0.5)

        var c = ctx
        c.clip(to: face)
        c.opacity = strength

        let veilColor: Color = if isDust {
            pale ? Color(hex: 0xC49654) : Color(hex: 0x966E3C)
        } else {
            pale ? Color(hex: 0xAAA496) : Color(hex: 0x6E7480)
        }

        // Soft low-contrast radial veil, slightly cleared around the Keeper so the face stays crisp.
        if watch {
            // Watch skips offscreen blur filters for low-power frame budgets (spec §3.6).
            c.fill(face, with: .radialGradient(Gradient(stops: [
                .init(color: veilColor.opacity(0.08), location: 0),
                .init(color: veilColor.opacity(0.18), location: 0.62),
                .init(color: veilColor.opacity(0.36), location: 1.0),
            ]), center: C, startRadius: 0, endRadius: R * 0.97))
        } else {
            c.drawLayer { layer in
                layer.fill(face, with: .radialGradient(Gradient(stops: [
                    .init(color: veilColor.opacity(0.08), location: 0),
                    .init(color: veilColor.opacity(0.18), location: 0.60),
                    .init(color: veilColor.opacity(0.38), location: 1.0),
                ]), center: C, startRadius: 0, endRadius: R * 0.97))

                var clear = layer
                clear.blendMode = .destinationOut
                clear.addFilter(.blur(radius: keeperSize * 0.25))
                let rw = keeperSize * 0.90
                clear.fill(Path(ellipseIn: CGRect(x: keeper.x - rw, y: keeper.y - rw * 1.05,
                                                  width: rw * 2, height: rw * 2.1)),
                           with: .color(.black))
            }
        }

        guard isDust else { return }

        // Drifting warm ochre particulates (omitted on compact widgets to avoid micro-grit noise).
        if !compact {
            let speckCount = watch ? 16 : widget ? 26 : 54
            let speckColor = pale ? Color(hex: 0x8F6226).opacity(0.68) : Color(hex: 0xDEB46E).opacity(0.62)
            let speed = blowing ? 0.34 : 0.05
            for i in 0..<speckCount {
                let u = live
                    ? (Companions.rand(i, 81) + t * speed * (0.6 + Companions.rand(i, 82))).truncatingRemainder(dividingBy: 1)
                    : Companions.rand(i, 81)
                let x = C.x + R * CGFloat(-0.92 + 1.84 * u)
                let y = C.y + R * CGFloat(-0.85 + 1.70 * Companions.rand(i, 83))
                    + R * 0.025 * CGFloat(sin(u * 8 + Double(i)))
                let p = CGPoint(x: x, y: y)
                if hypot(p.x - C.x, p.y - C.y) > R * 0.94 { continue }
                let r = R * CGFloat(0.004 + 0.0045 * Companions.rand(i, 84)) * scale
                if hypot(p.x - keeper.x, p.y - keeper.y) < keeperSize * 0.95 + r { continue }
                if overlapsPrinting(p, radius: r * 2, printing) { continue }
                c.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                       with: .color(speckColor))
            }
        }

        // Horizontal crystal sand-streaks when `blowing == true` (wind >= 29 km/h or gust >= 50 km/h).
        if blowing {
            let streakCount = compact ? 3 : watch ? 4 : 6
            let streakColor = pale ? Color(hex: 0x8C6028).opacity(0.42) : Color(hex: 0xE6C482).opacity(0.40)
            let lineWidth = max(1, R * 0.0045 * scale)
            for i in 0..<streakCount {
                let y = C.y + R * CGFloat(-0.58 + 1.16 * (Double(i) + 0.5) / Double(streakCount))
                    + R * 0.04 * CGFloat(Companions.rand(i, 85) - 0.5)
                let mid = CGPoint(x: C.x, y: y)
                if overlapsPrinting(mid, radius: R * 0.06, printing) { continue }
                var path = Path()
                path.move(to: CGPoint(x: C.x - R * 0.95, y: y + R * 0.02))
                path.addQuadCurve(to: CGPoint(x: C.x + R * 0.95, y: y - R * 0.02),
                                  control: CGPoint(x: C.x, y: y - R * 0.07 * (i.isMultiple(of: 2) ? 1 : -1)))
                c.stroke(path, with: .color(streakColor),
                         style: StrokeStyle(lineWidth: lineWidth, lineCap: .round,
                                            dash: [R * 0.11 * scale, R * 0.06 * scale],
                                            dashPhase: -CGFloat(t) * R * 0.72))
            }
        }
    }
}
