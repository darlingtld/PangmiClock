import ClockCore
import SwiftUI

/// Lightning across the crystal in a storm: a forked bolt in front of the hands, the dial washed
/// with its light, and its glare caught on the glass and the rim.
///
/// In the app it strikes every four seconds with a double flicker. A widget snapshot can't flash,
/// so every widget entry holds a strike mid-flash, a different bolt each entry. The bolt keeps to the
/// side of the dial away from the Keeper.
extension DialRenderer {
    static let lightningCycle = 4.0

    func drawGlassLightning(_ ctx: inout GraphicsContext) {
        guard !mono, frame.weather.freshness != .unavailable, frame.weather.category == .storm else { return }
        let strength = (1 - frame.weather.desaturation) * (frame.alwaysDark ? 0.7 : 1)
        let phase = frame.ambientPhase
        let flash = frame.motion == .live ? Self.flicker(phase) : 0.85
        guard strength * flash > 0.02 else { return }

        let rim = R * 0.97
        let scale = min(thermalScale, 1.8)
        let strike = Int(phase / Self.lightningCycle)
        let (keeperSize, feet) = keeperGeometry(hourDeg: frame.handAngles().hour)
        let keeper = CGPoint(x: feet.x, y: feet.y - keeperSize * 0.5)
        // Strike down the half of the dial the Keeper isn't on.
        let side: CGFloat = keeper.x > C.x ? -1 : 1
        let (bolt, forks, tip) = boltPaths(strike: strike, side: side, scale: scale)
        let top = CGPoint(x: C.x + side * R * 0.25, y: C.y - rim)

        var c = ctx
        c.clip(to: circle(C, rim))
        c.opacity = strength * flash

        // The dial lit up: a cold white-violet wash, brightest where the bolt is.
        c.fill(circle(C, rim), with: .radialGradient(Gradient(stops: [
            .init(color: Color(hex: 0xF4F2FF).opacity(0.55), location: 0),
            .init(color: Color(hex: 0xC9C6FF).opacity(0.22), location: 0.5),
            .init(color: Color(hex: 0x9A97E0).opacity(0.05), location: 1),
        ]), center: CGPoint(x: (top.x + tip.x) / 2, y: (top.y + tip.y) / 2), startRadius: 0, endRadius: R * 1.5))

        // The bolt: a wide violet glow, then a hot white core; forks thinner.
        var glow = c
        glow.addFilter(.blur(radius: R * 0.03 * scale))
        glow.stroke(bolt, with: .color(Color(hex: 0xB7A8FF).opacity(0.9)),
                    style: StrokeStyle(lineWidth: R * 0.05 * scale, lineCap: .round, lineJoin: .round))
        glow.stroke(forks, with: .color(Color(hex: 0xB7A8FF).opacity(0.7)),
                    style: StrokeStyle(lineWidth: R * 0.025 * scale, lineCap: .round, lineJoin: .round))
        if !theme.isDark {
            // On a pale daytime dial a white bolt vanishes: give it a deep violet edge.
            c.stroke(bolt, with: .color(Color(hex: 0x4B3FA8).opacity(0.85)),
                     style: StrokeStyle(lineWidth: R * 0.026 * scale, lineCap: .round, lineJoin: .round))
            c.stroke(forks, with: .color(Color(hex: 0x4B3FA8).opacity(0.7)),
                     style: StrokeStyle(lineWidth: R * 0.015 * scale, lineCap: .round, lineJoin: .round))
        }
        c.stroke(bolt, with: .color(Color(hex: 0xFFF7D6)),
                 style: StrokeStyle(lineWidth: R * 0.016 * scale, lineCap: .round, lineJoin: .round))
        c.stroke(bolt, with: .color(.white),
                 style: StrokeStyle(lineWidth: R * 0.007 * scale, lineCap: .round, lineJoin: .round))
        c.stroke(forks, with: .color(Color(hex: 0xFFF7D6)),
                 style: StrokeStyle(lineWidth: R * 0.008 * scale, lineCap: .round, lineJoin: .round))

        // Glare on the glass: a diagonal sheen across the crystal and a bright arc on the rim near the strike.
        var sheen = c
        sheen.blendMode = .plusLighter
        let a = CGPoint(x: C.x - side * R * 0.9, y: C.y - R * 0.9), b = CGPoint(x: C.x + side * R * 0.9, y: C.y + R * 0.9)
        var band = Path()
        band.move(to: CGPoint(x: a.x, y: a.y + R * 0.25))
        band.addLine(to: CGPoint(x: a.x + side * R * 0.25, y: a.y))
        band.addLine(to: CGPoint(x: b.x, y: b.y - R * 0.25))
        band.addLine(to: CGPoint(x: b.x - side * R * 0.25, y: b.y))
        band.closeSubpath()
        sheen.fill(band, with: .linearGradient(
            Gradient(colors: [.white.opacity(0), .white.opacity(theme.isDark ? 0.12 : 0.08), .white.opacity(0)]),
            startPoint: CGPoint(x: C.x - R * 0.18, y: C.y + side * R * 0.18),
            endPoint: CGPoint(x: C.x + R * 0.18, y: C.y - side * R * 0.18)))
        var arc = Path()
        let startDeg = side > 0 ? -50.0 : -130.0
        arc.addArc(center: C, radius: rim * 0.985, startAngle: .degrees(startDeg), endAngle: .degrees(startDeg + 80),
                   clockwise: false)
        sheen.stroke(arc, with: .color(.white.opacity(0.75)),
                     style: StrokeStyle(lineWidth: R * 0.012 * scale, lineCap: .round))
    }

    /// Two strikes a cycle, the second fainter, as real lightning flickers.
    static func flicker(_ phase: Double) -> Double {
        let t = phase.truncatingRemainder(dividingBy: lightningCycle)
        let first = max(0, 1 - t / 0.18)
        let second = t > 0.28 ? 0.7 * max(0, 1 - (t - 0.28) / 0.22) : 0
        return max(first, second)
    }

    /// A zigzag channel from the top rim, with two forks; the same strike gives the same bolt.
    private func boltPaths(strike: Int, side: CGFloat, scale: CGFloat) -> (Path, Path, CGPoint) {
        var bolt = Path(), forks = Path()
        var p = CGPoint(x: C.x + side * R * CGFloat(0.15 + 0.35 * Companions.rand(strike, 61)), y: C.y - R)
        bolt.move(to: p)
        let steps = 8
        for k in 0..<steps {
            let jag = R * CGFloat(Companions.rand(strike * 13 + k, 62) * 0.26 - 0.13)
            // Drift outward so the channel stays on its half of the dial.
            p = CGPoint(x: p.x + jag + side * R * 0.02, y: p.y + R * 0.19)
            bolt.addLine(to: p)
            if k == 2 || k == 5 {
                let dir: CGFloat = Companions.rand(strike * 13 + k, 63) > 0.5 ? 1 : -1
                var q = p
                forks.move(to: q)
                for j in 0..<3 {
                    q = CGPoint(x: q.x + dir * R * CGFloat(0.06 + 0.06 * Companions.rand(strike * 17 + k * 3 + j, 64)),
                                y: q.y + R * CGFloat(0.08 + 0.05 * Companions.rand(strike * 19 + j, 65)))
                    forks.addLine(to: q)
                }
            }
        }
        return (bolt, forks, p)
    }
}
