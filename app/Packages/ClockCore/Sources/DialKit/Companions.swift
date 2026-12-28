import ClockCore
import SwiftUI

// MARK: Minute-hand visitors and Keeper pose

/// Who lands on the minute hand. Night brings the owl and a flying squirrel, taking turns by minute.
enum Visitor: Equatable {
    case sparrow, owl, flyingSquirrel

    static func choose(minute: Int, night: Bool) -> Visitor {
        guard night else { return .sparrow }
        return minute % 2 == 1 ? .flyingSquirrel : .owl
    }
}

/// The bird that lands on the minute hand once a minute; its landing knocks the hand to the next minute.
struct BirdVisit: Equatable {
    enum Phase: Equatable { case arriving, perched, leaving }

    var phase: Phase
    /// 0..<1 through the phase.
    var progress: Double
    /// The minute the hand shows once the bird has landed; seeds the flight path.
    var minute: Int

    static let arrive = 4.0, perch = 3.5, leave = 3.0

    /// The visit at `s` seconds into minute `minute`, or nil while the bird is away.
    static func at(secondsIntoMinute s: Double, minute: Int) -> BirdVisit? {
        if s >= 60 - arrive {
            return BirdVisit(phase: .arriving, progress: (s - (60 - arrive)) / arrive, minute: (minute + 1) % 60)
        }
        if s < perch { return BirdVisit(phase: .perched, progress: s / perch, minute: minute) }
        if s < perch + leave { return BirdVisit(phase: .leaving, progress: (s - perch) / leave, minute: minute) }
        return nil
    }
}

extension DialFrame {
    /// Seconds into the current minute, continuous.
    var secondsIntoMinute: Double { date.timeIntervalSince1970.truncatingRemainder(dividingBy: 60) }

    /// Real night, from the Sun, so night animals keep their hours even with Always Dark on.
    /// −3° is about where the dial turns dark.
    var isNight: Bool { sky.sunAltitude < -3 }
}

// MARK: Drawing

/// The mouse, the wind, and the bird. Each draws in its own upright frame so it stays the right way up.
struct Companions {
    let R: CGFloat
    let C: CGPoint
    let theme: DialTheme

    func polar(_ r: CGFloat, _ deg: Double) -> CGPoint {
        let a = (deg - 90) * .pi / 180
        return CGPoint(x: C.x + R * r * cos(a), y: C.y + R * r * sin(a))
    }

    static func rand(_ i: Int, _ channel: Int) -> Double {
        var x = UInt64(truncatingIfNeeded: i &* 2_654_435_761 &+ channel &* 40_503 &+ 977)
        x ^= x >> 13; x = x &* 0x5BD1_E995; x ^= x >> 15
        return Double(x % 10_000) / 10_000
    }

    // MARK: Scale & Rim Anchor (shared by SecondHandActors.swift & RimCameos.swift)

    /// Base actor size in points; optically boosted on compact iPhone dials (R < 330).
    var mouseSize: CGFloat { R * (R < 330 ? 0.095 : 0.075) }
    static let mouseRadius: CGFloat = 0.865

    /// Degrees of rim from the second hand back to a rim-runner's center.
    var mouseBehindDegrees: Double { Double(0.8 * mouseSize / (Self.mouseRadius * R)) * 180 / .pi }

    // MARK: Flying squirrel

    /// Dorsal view while gliding, membrane spread between its limbs; sits up holding an acorn when perched.
    /// - Parameter glide: −1...1 ripple of the membrane in flight; nil when perched.
    func drawFlyingSquirrel(_ ctx: inout GraphicsContext, center: CGPoint, facingRight: Bool, glide: Double?) {
        let b = birdSize() * 1.15
        var c = ctx
        c.translateBy(x: center.x, y: center.y)
        if !facingRight { c.scaleBy(x: -1, y: 1) }
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * b, y: y * b) }
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
            Path(ellipseIn: CGRect(x: (x - rx) * b, y: (y - ry) * b, width: rx * 2 * b, height: ry * 2 * b))
        }
        let fur = Color(hex: 0x8C7B6B), furDark = Color(hex: 0x6C5D50)
        let belly = Color(hex: 0xE8DED0), edge = Color(hex: 0xCDBFAE)
        let tailCol = Color(hex: 0x7A6A5B), paw = Color(hex: 0xD9B4A0)
        let ink = Color(hex: 0x141820)
        var shadow = c
        shadow.addFilter(.shadow(color: .black.opacity(0.3), radius: b * 0.08, x: b * 0.05, y: b * 0.1))

        if let glide {
            c.scaleBy(x: 1, y: 1 + 0.05 * glide)
            shadow.scaleBy(x: 1, y: 1 + 0.05 * glide)
            shadow.fill(oval(-0.74, 0, 0.34, 0.13), with: .color(tailCol))
            var membrane = Path()
            membrane.move(to: p(0.42, -0.40))
            membrane.addQuadCurve(to: p(-0.42, -0.42), control: p(0, -0.26))
            membrane.addQuadCurve(to: p(-0.42, 0.42), control: p(-0.30, 0))
            membrane.addQuadCurve(to: p(0.42, 0.40), control: p(0, 0.26))
            membrane.addQuadCurve(to: p(0.42, -0.40), control: p(0.30, 0))
            shadow.fill(membrane, with: .color(fur))
            c.stroke(membrane, with: .color(edge), lineWidth: max(0.8, b * 0.035))
            c.fill(oval(0, 0, 0.36, 0.16), with: .color(furDark))
            for (x, y) in [(0.42, -0.40), (-0.42, -0.42), (-0.42, 0.42), (0.42, 0.40)] {
                c.fill(oval(x, y, 0.05, 0.05), with: .color(paw))
            }
            c.fill(oval(0.50, 0, 0.17, 0.16), with: .color(fur))
            c.fill(oval(0.42, -0.13, 0.05, 0.05), with: .color(furDark))
            c.fill(oval(0.42, 0.13, 0.05, 0.05), with: .color(furDark))
            for y in [-0.07, 0.07] {
                c.fill(oval(0.58, y, 0.055, 0.055), with: .color(ink))
                c.fill(oval(0.595, y - 0.02, 0.016, 0.016), with: .color(.white))
            }
            return
        }

        // Perched: sitting up on the hand with its tail curled over its back.
        var tail = Path()
        tail.move(to: p(-0.16, 0.30))
        tail.addCurve(to: p(-0.40, -0.55), control1: p(-0.66, 0.25), control2: p(-0.72, -0.45))
        tail.addQuadCurve(to: p(-0.22, -0.48), control: p(-0.28, -0.66))
        shadow.stroke(tail, with: .color(tailCol), style: StrokeStyle(lineWidth: b * 0.22, lineCap: .round))
        c.stroke(tail, with: .color(edge.opacity(0.6)), style: StrokeStyle(lineWidth: b * 0.07, lineCap: .round))
        c.fill(oval(0.06, 0.40, 0.15, 0.06), with: .color(paw))
        shadow.fill(oval(0, 0.05, 0.26, 0.32), with: .color(fur))
        c.fill(oval(0.08, 0.10, 0.16, 0.22), with: .color(belly))
        // Folded membrane along its side.
        var fold = Path()
        fold.move(to: p(0.18, -0.12))
        fold.addQuadCurve(to: p(-0.22, 0.30), control: p(-0.22, -0.02))
        c.stroke(fold, with: .color(edge), style: StrokeStyle(lineWidth: max(0.8, b * 0.04), lineCap: .round))
        c.fill(oval(0.12, -0.36, 0.21, 0.20), with: .color(fur))
        c.fill(oval(0.02, -0.55, 0.06, 0.07), with: .color(furDark))
        c.fill(oval(0.20, -0.38, 0.075, 0.075), with: .color(ink))
        c.fill(oval(0.22, -0.405, 0.022, 0.022), with: .color(.white))
        c.fill(oval(0.33, -0.31, 0.025, 0.02), with: .color(Color(hex: 0xD98A94)))
        // Acorn held in both paws.
        c.fill(oval(0.31, -0.08, 0.08, 0.10), with: .color(Color(hex: 0xA86B3C)))
        c.fill(oval(0.31, -0.17, 0.09, 0.05), with: .color(Color(hex: 0x6E4A2A)))
        c.fill(oval(0.25, -0.06, 0.04, 0.04), with: .color(paw))
        c.fill(oval(0.37, -0.04, 0.04, 0.04), with: .color(paw))
    }

    /// Draws whichever visitor is landing on the minute hand.
    func drawVisitor(_ ctx: inout GraphicsContext, _ visitor: Visitor, center: CGPoint, facingRight: Bool, flap: Double?) {
        switch visitor {
        case .sparrow: drawBird(&ctx, center: center, facingRight: facingRight, flap: flap, owl: false)
        case .owl: drawBird(&ctx, center: center, facingRight: facingRight, flap: flap, owl: true)
        case .flyingSquirrel: drawFlyingSquirrel(&ctx, center: center, facingRight: facingRight, glide: flap)
        }
    }


    // MARK: Bird

    func birdSize() -> CGFloat { R * (R < 330 ? 0.11 : 0.085) }

    /// - Parameter flap: wing angle while flying; nil when perched with wings folded.
    func drawBird(_ ctx: inout GraphicsContext, center: CGPoint, facingRight: Bool, flap: Double?, owl: Bool) {
        let b = birdSize()
        var c = ctx
        c.translateBy(x: center.x, y: center.y)
        if !facingRight { c.scaleBy(x: -1, y: 1) }
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * b, y: y * b) }
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
            Path(ellipseIn: CGRect(x: (x - rx) * b, y: (y - ry) * b, width: rx * 2 * b, height: ry * 2 * b))
        }
        let body = owl ? Color(hex: 0x7D7468) : Color(hex: 0x8B5E3C)
        let wingCol = owl ? Color(hex: 0x5F574D) : Color(hex: 0x6B4429)
        let belly = owl ? Color(hex: 0xD6CDBD) : Color(hex: 0xEAD7BA)
        let ink = Color(hex: 0x141820)

        var shadow = c
        shadow.addFilter(.shadow(color: .black.opacity(0.25), radius: b * 0.08, x: b * 0.06, y: b * 0.1))

        if flap == nil {
            // Feet gripping the hand.
            var legs = Path()
            legs.move(to: p(-0.04, 0.26)); legs.addLine(to: p(-0.08, 0.45))
            legs.move(to: p(0.08, 0.26)); legs.addLine(to: p(0.10, 0.45))
            c.stroke(legs, with: .color(Color(hex: 0xC08A3E)), style: StrokeStyle(lineWidth: max(1, b * 0.05), lineCap: .round))
        }
        var tail = Path()
        tail.addLines([p(-0.36, -0.04), p(-0.74, -0.20), p(-0.70, 0.06), p(-0.36, 0.12)])
        tail.closeSubpath()
        shadow.fill(tail, with: .color(wingCol))
        shadow.fill(oval(0, 0.02, 0.42, 0.30), with: .color(body))
        c.fill(oval(0.06, 0.10, 0.30, 0.19), with: .color(belly))

        if owl {
            c.fill(oval(0.18, -0.30, 0.28, 0.25), with: .color(body))
            var tufts = Path()
            tufts.addLines([p(0.0, -0.44), p(-0.06, -0.62), p(0.10, -0.50)])
            tufts.addLines([p(0.30, -0.50), p(0.42, -0.64), p(0.40, -0.44)])
            c.fill(tufts, with: .color(body))
            c.fill(oval(0.18, -0.28, 0.22, 0.18), with: .color(belly))
            for x in [0.08, 0.29] {
                c.fill(oval(x, -0.30, 0.085, 0.085), with: .color(Color(hex: 0xF2C94C)))
                c.fill(oval(x + 0.01, -0.30, 0.04, 0.045), with: .color(ink))
            }
            var beak = Path()
            beak.addLines([p(0.15, -0.22), p(0.23, -0.22), p(0.19, -0.13)])
            beak.closeSubpath()
            c.fill(beak, with: .color(Color(hex: 0xD9A441)))
        } else {
            c.fill(oval(0.32, -0.24, 0.22, 0.21), with: .color(body))
            c.fill(oval(0.36, -0.18, 0.12, 0.08), with: .color(belly))
            c.fill(oval(0.40, -0.29, 0.042, 0.045), with: .color(ink))
            c.fill(oval(0.41, -0.305, 0.014, 0.014), with: .color(.white))
            var beak = Path()
            beak.addLines([p(0.51, -0.27), p(0.68, -0.22), p(0.51, -0.17)])
            beak.closeSubpath()
            c.fill(beak, with: .color(Color(hex: 0xE39A3B)))
        }

        var wing = Path()
        if let flap {
            // Spread wing rotating about the shoulder.
            var w = c
            w.translateBy(x: -0.02 * b, y: -0.06 * b)
            w.rotate(by: .radians(-0.9 * flap))
            wing.move(to: .zero)
            wing.addQuadCurve(to: p(-0.70, -0.25), control: p(-0.25, -0.50))
            wing.addQuadCurve(to: .zero, control: p(-0.40, 0.05))
            w.fill(wing, with: .color(wingCol))
        } else {
            wing.move(to: p(0.16, -0.06))
            wing.addQuadCurve(to: p(-0.40, 0.04), control: p(-0.12, -0.22))
            wing.addQuadCurve(to: p(0.16, -0.06), control: p(-0.05, 0.16))
            c.fill(wing, with: .color(wingCol))
        }
    }
}
