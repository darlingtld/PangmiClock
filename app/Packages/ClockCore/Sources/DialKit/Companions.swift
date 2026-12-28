import ClockCore
import SwiftUI

// MARK: Who moves the hands

/// What pushes the second hand round.
enum SecondDriver: Equatable {
    /// A field mouse runs along the inside of the rim, paws on the hand, like a hamster in a wheel.
    case mouse
    /// A puffed-cheek cloud blows the hand round; leaves tumble with it. `strength` is 0.35...1.
    case wind(strength: Double)

    /// km/h of 10 m wind at which the mouse gives up and the wind takes over.
    static let windThreshold = 20.0

    init(weather: WeatherFace) {
        guard weather.freshness != .unavailable else { self = .mouse; return }
        let speed = weather.windSpeed ?? 0
        if weather.category == .storm || speed >= Self.windThreshold {
            self = .wind(strength: min(1, max(0.35, (speed - 10) / 40)))
        } else {
            self = .mouse
        }
    }
}

/// Every third minute a cat stalks the mouse round the rim, pounces, misses its tail, and gives up.
struct CatChase: Equatable {
    /// 0..<1 through the chase.
    var progress: Double
    /// Degrees of rim between the cat's center and the mouse's center.
    var gap: Double
    /// 0...1 while the cat is in the air.
    var leap: Double
    /// Fades in as it creeps up, out as it gives up.
    var opacity: Double

    static let start = 12.0, duration = 30.0
    /// Closest the cat gets: its front paws reach the mouse's tail and no further.
    static let closest = 18.0

    /// Gap keyframes: creep in, stalk, pounce at 52%, fall back, give up.
    static let keys: [(progress: Double, gap: Double)] = [
        (0, 90), (0.15, 55), (0.45, 30), (0.52, closest), (0.60, 28), (0.80, 40), (1, 80),
    ]

    static func at(secondsIntoMinute s: Double, minute: Int) -> CatChase? {
        guard minute % 3 == 0, s >= start, s < start + duration else { return nil }
        let p = (s - start) / duration
        var gap = keys[keys.count - 1].gap
        for i in 1..<keys.count where p <= keys[i].progress {
            let a = keys[i - 1], b = keys[i]
            let k = (p - a.progress) / (b.progress - a.progress)
            gap = a.gap + (b.gap - a.gap) * k * k * (3 - 2 * k)
            break
        }
        let leap = p > 0.45 && p < 0.60 ? sin(.pi * (p - 0.45) / 0.15) : 0
        return CatChase(progress: p, gap: gap, leap: leap, opacity: min(1, p / 0.12, (1 - p) / 0.15))
    }
}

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

/// The Keeper's body language for one frame. Units are the Keeper's size; angles in radians.
struct KeeperPose: Equatable {
    /// Vertical offset, negative is up (breathing, hops).
    var bob = 0.0
    /// Tilt about the feet, positive leans right.
    var lean = 0.0
    var shiver = 0.0
    /// 0 = arm down, 1 = arm raised to wave.
    var wave = 0.0
    var waveSwing = 0.0
    var fan = 0.0
    var sway = 0.0
    var blink = false
    /// 0 = left, 1 = right, while stepping.
    var liftedFoot: Int?

    static let rest = KeeperPose()
}

extension DialFrame {
    /// Seconds into the current minute, continuous.
    var secondsIntoMinute: Double { date.timeIntervalSince1970.truncatingRemainder(dividingBy: 60) }

    /// Real night, from the Sun, so night animals keep their hours even with Always Dark on.
    /// −3° is about where the dial turns dark.
    var isNight: Bool { sky.sunAltitude < -3 }

    func keeperPose(angles: HandAngles) -> KeeperPose {
        var pose = KeeperPose()
        let outfit = weather.outfit, prop = weather.prop
        switch motion {
        case .still:
            return pose
        case .snapshot:
            // Widgets: each timeline entry catches him in a different moment.
            let m = angles.minuteNumber
            if m % 4 == 1 { pose.wave = 0.85 }
            if m % 4 == 3 { pose.bob = -0.06 }
            if prop.holdsUmbrella { pose.sway = m % 2 == 0 ? 0.10 : -0.10 }
            if outfit == .melting { pose.fan = m % 2 == 0 ? 0.3 : -0.25 }
            return pose
        case .live:
            break
        }
        let t = ambientPhase
        pose.bob = -0.012 * (1 + sin(t * 2 * .pi / 3.2))
        pose.blink = t.truncatingRemainder(dividingBy: 4.3) < 0.13
        // Every 15 s he does something.
        let k = t.truncatingRemainder(dividingBy: 15)
        if k < 2.4 {
            let e = sin(.pi * k / 2.4)
            switch outfit {
            case .snowman:
                pose.wave = e
                pose.waveSwing = 0.35 * sin(t * 12) * e
                pose.bob -= 0.07 * abs(sin(k / 2.4 * 4 * .pi)) * e
            case .parka:
                // Stamping his feet and shivering hard.
                pose.shiver = 0.045 * sin(t * 60) * e
                pose.bob -= 0.04 * abs(sin(k / 2.4 * 6 * .pi)) * e
            case .bundled:
                pose.shiver = 0.03 * sin(t * 55) * e
            case .summer:
                pose.wave = e
                pose.waveSwing = 0.25 * sin(t * 9) * e
            case .content, .offline:
                pose.wave = e
                pose.waveSwing = 0.4 * sin(t * 11) * e
            case .melting:
                break
            }
        }
        if outfit == .melting { pose.fan = 0.45 * sin(t * 16) }
        switch prop {
        case .umbrella: pose.sway = 0.10 * sin(t * 1.7)
        case .umbrellaInsideOut:
            pose.sway = 0.18 * sin(t * 13)
            pose.shiver += 0.015 * sin(t * 31)
        default: break
        }
        // He takes a step each time the minute hand is knocked forward, walking the hour hand along.
        if let settle = angles.settle {
            let s = min(1, settle * 1.6)
            pose.bob -= 0.10 * sin(.pi * s)
            let tangentX = cos(angles.hour * .pi / 180)
            pose.lean += 0.14 * sin(.pi * s) * (tangentX >= 0 ? 1 : -1)
            pose.liftedFoot = angles.minuteNumber % 2
        }
        return pose
    }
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

    // MARK: Mouse

    /// Mouse size in points; a little larger on small dials so it reads on iPhone.
    var mouseSize: CGFloat { R * (R < 330 ? 0.095 : 0.075) }
    static let mouseRadius: CGFloat = 0.865

    /// Degrees of rim from the second hand back to the mouse's center.
    var mouseBehindDegrees: Double { Double(0.8 * mouseSize / (Self.mouseRadius * R)) * 180 / .pi }

    /// - Parameters:
    ///   - stride: running cycles, 1 per 3° of hand travel, so the legs keep pace with the hand.
    ///   - scared: the cat is close; wide eye and a bead of sweat.
    func drawMouse(_ ctx: inout GraphicsContext, handDeg: Double, stride: Double, scared: Bool = false) {
        let u = mouseSize
        // Stand far enough behind the hand that the paws, 0.8 sizes ahead, rest on it.
        var c = ctx
        c.translateBy(x: C.x, y: C.y)
        c.rotate(by: .degrees(handDeg - mouseBehindDegrees))
        c.translateBy(x: 0, y: -Self.mouseRadius * R)
        // Feet toward the rim: it runs on the inside of the wheel, upside down at 12 o'clock.
        c.scaleBy(x: 1, y: -1)
        let phase = stride * 2 * .pi
        c.translateBy(x: 0, y: -0.04 * u * abs(sin(phase)))
        c.rotate(by: .radians(0.12))

        let dark = theme.isDark
        let fur = dark ? Color(hex: 0xB7AEA6) : Color(hex: 0x8F8178)
        let furShade = dark ? Color(hex: 0x948A82) : Color(hex: 0x6F635B)
        let belly = Color(hex: 0xE3D8CC)
        let pink = Color(hex: 0xE89AA6)
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * u, y: y * u) }
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
            Path(ellipseIn: CGRect(x: (x - rx) * u, y: (y - ry) * u, width: rx * 2 * u, height: ry * 2 * u))
        }
        let stroke = StrokeStyle(lineWidth: max(1, u * 0.07), lineCap: .round)

        // Tail, swishing as it runs.
        var tail = Path()
        tail.move(to: p(-0.48, 0.05))
        tail.addCurve(to: p(-1.05, -0.25 + 0.12 * sin(phase * 0.5)), control1: p(-0.75, 0.25), control2: p(-0.85, -0.35))
        c.stroke(tail, with: .color(pink.opacity(0.9)), style: StrokeStyle(lineWidth: max(1, u * 0.06), lineCap: .round))

        // Back legs running.
        for k in 0..<2 {
            let a = phase + Double(k) * .pi
            var leg = Path()
            leg.move(to: p(-0.22, 0.15))
            leg.addLine(to: p(-0.22 + 0.17 * sin(a), 0.42 - 0.07 * max(0, cos(a))))
            c.stroke(leg, with: .color(k == 0 ? furShade : fur), style: stroke)
        }
        c.fill(oval(0, 0, 0.5, 0.32), with: .color(fur))
        c.fill(oval(0.05, 0.12, 0.34, 0.17), with: .color(belly))
        // Head, snout, nose.
        c.fill(oval(0.46, -0.08, 0.25, 0.23), with: .color(fur))
        c.fill(oval(0.66, -0.02, 0.13, 0.09), with: .color(fur))
        c.fill(oval(0.79, -0.03, 0.045, 0.04), with: .color(Color(hex: 0xD9667A)))
        c.fill(oval(0.32, -0.32, 0.15, 0.15), with: .color(furShade))
        c.fill(oval(0.33, -0.31, 0.09, 0.09), with: .color(pink))
        if scared {
            c.fill(oval(0.54, -0.15, 0.075, 0.08), with: .color(.white))
            c.stroke(oval(0.54, -0.15, 0.075, 0.08), with: .color(Color(hex: 0x141820)), lineWidth: max(0.6, u * 0.02))
            c.fill(oval(0.57, -0.15, 0.035, 0.04), with: .color(Color(hex: 0x141820)))
            var drop = Path()
            drop.move(to: p(0.42, -0.52))
            drop.addQuadCurve(to: p(0.42, -0.36), control: p(0.50, -0.40))
            drop.addQuadCurve(to: p(0.42, -0.52), control: p(0.34, -0.40))
            c.fill(drop, with: .color(Color(hex: 0x6FB2F0)))
        } else {
            c.fill(oval(0.54, -0.14, 0.04, 0.045), with: .color(Color(hex: 0x141820)))
        }
        // Front paws pressed against the hand.
        for (y, col) in [(0.02, furShade), (0.10, fur)] {
            var arm = Path()
            arm.move(to: p(0.30, 0.08))
            arm.addLine(to: p(0.80, y))
            c.stroke(arm, with: .color(col), style: stroke)
        }
    }

    // MARK: Cat

    var catSize: CGFloat { mouseSize * 1.9 }

    /// Runs on the inside of the rim like the mouse, facing it. Ginger tabby by day, black cat at night.
    func drawCat(_ ctx: inout GraphicsContext, atDeg deg: Double, stride: Double, leap: Double, opacity: Double, night: Bool) {
        let u = catSize
        var c = ctx
        c.opacity = opacity
        c.translateBy(x: C.x, y: C.y)
        c.rotate(by: .degrees(deg))
        c.translateBy(x: 0, y: -Self.mouseRadius * R)
        c.scaleBy(x: 1, y: -1)
        // Feet on the same rim line as the mouse's; lifted off it while leaping.
        let phase = stride * 2 * .pi
        c.translateBy(x: 0, y: 0.42 * mouseSize - 0.45 * u - u * (0.03 * abs(sin(phase)) + 0.35 * leap))
        c.rotate(by: .radians(0.04 - 0.25 * leap))

        let fur = night ? Color(hex: 0x23232B) : Color(hex: 0xE0954A)
        let furShade = night ? Color(hex: 0x15151B) : Color(hex: 0xB86F2E)
        // Outline so the black cat still shows on the night dial.
        let rim = night ? Color(hex: 0x7A8196) : Color(hex: 0x8A5426)
        let belly = night ? Color(hex: 0x34343E) : Color(hex: 0xF5D2A8)
        let pink = Color(hex: 0xE58A9A)
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * u, y: y * u) }
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
            Path(ellipseIn: CGRect(x: (x - rx) * u, y: (y - ry) * u, width: rx * 2 * u, height: ry * 2 * u))
        }
        func tri(_ a: (Double, Double), _ b: (Double, Double), _ d: (Double, Double)) -> Path {
            var t = Path()
            t.addLines([p(a.0, a.1), p(b.0, b.1), p(d.0, d.1)])
            t.closeSubpath()
            return t
        }
        func limb(_ from: CGPoint, _ to: CGPoint, _ color: Color) {
            var l = Path()
            l.move(to: from); l.addLine(to: to)
            c.stroke(l, with: .color(rim), style: StrokeStyle(lineWidth: u * 0.14, lineCap: .round))
            c.stroke(l, with: .color(color), style: StrokeStyle(lineWidth: u * 0.10, lineCap: .round))
        }

        // Tail up and swishing.
        var tail = Path()
        tail.move(to: p(-0.55, -0.05))
        tail.addCurve(to: p(-1.0, -0.58 + 0.10 * sin(phase * 0.5)), control1: p(-0.88, 0.05), control2: p(-1.12, -0.28))
        c.stroke(tail, with: .color(rim), style: StrokeStyle(lineWidth: u * 0.15, lineCap: .round))
        c.stroke(tail, with: .color(fur), style: StrokeStyle(lineWidth: u * 0.11, lineCap: .round))

        // Legs: a gallop while running, stretched fore and aft in the pounce.
        if leap > 0.2 {
            limb(p(-0.40, 0.10), p(-0.95, 0.25), furShade)
            limb(p(-0.30, 0.12), p(-0.88, 0.32), fur)
            limb(p(0.40, 0.08), p(0.98, 0.08), furShade)
            limb(p(0.45, 0.10), p(1.02, 0.18), fur)
        } else {
            for (x, offset, shade) in [(-0.38, 0.0, true), (-0.30, Double.pi, false), (0.38, Double.pi / 2, true), (0.46, 3 * Double.pi / 2, false)] {
                let a = phase + offset
                limb(p(x, 0.12), p(x + 0.2 * sin(a), 0.45 - 0.08 * max(0, cos(a))), shade ? furShade : fur)
            }
        }

        c.fill(oval(0, 0.02, 0.62, 0.27), with: .color(fur))
        c.stroke(oval(0, 0.02, 0.62, 0.27), with: .color(rim), lineWidth: u * 0.025)
        c.fill(oval(0.05, 0.13, 0.42, 0.12), with: .color(belly))
        if !night {
            for x in [-0.32, -0.08, 0.16] {
                var stripe = Path()
                stripe.move(to: p(x, -0.24))
                stripe.addQuadCurve(to: p(x + 0.06, 0.0), control: p(x + 0.11, -0.12))
                c.stroke(stripe, with: .color(Color(hex: 0xA85F24)), style: StrokeStyle(lineWidth: u * 0.06, lineCap: .round))
            }
        }

        // Head, ears, muzzle.
        for ear in [tri((0.48, -0.34), (0.52, -0.62), (0.66, -0.42)), tri((0.70, -0.44), (0.86, -0.62), (0.88, -0.32))] {
            c.fill(ear, with: .color(fur))
            c.stroke(ear, with: .color(rim), lineWidth: u * 0.025)
        }
        c.fill(tri((0.53, -0.40), (0.55, -0.54), (0.62, -0.43)), with: .color(pink.opacity(0.8)))
        c.fill(oval(0.66, -0.20, 0.27, 0.26), with: .color(fur))
        c.stroke(oval(0.66, -0.20, 0.27, 0.26), with: .color(rim), lineWidth: u * 0.025)
        c.fill(oval(0.84, -0.11, 0.12, 0.09), with: .color(belly))
        c.fill(tri((0.92, -0.20), (0.99, -0.20), (0.955, -0.15)), with: .color(pink))

        // Eye: slit pupil; round and wide mid-pounce. Glows at night.
        let eye = night ? Color(hex: 0xF2E14C) : Color(hex: 0x8BC34A)
        let wide = leap > 0.2
        var e = c
        if night { e.addFilter(.shadow(color: eye.opacity(0.9), radius: u * 0.06)) }
        e.fill(oval(0.74, -0.24, wide ? 0.08 : 0.075, wide ? 0.08 : 0.055), with: .color(eye))
        c.fill(oval(0.755, -0.24, wide ? 0.035 : 0.016, wide ? 0.06 : 0.05), with: .color(Color(hex: 0x141820)))

        var whiskers = Path()
        for (y0, y1) in [(-0.12, -0.18), (-0.10, -0.08), (-0.08, 0.02)] {
            whiskers.move(to: p(0.90, y0)); whiskers.addLine(to: p(1.14, y1))
        }
        c.stroke(whiskers, with: .color(night ? Color(hex: 0xA6ACBC) : Color.white.opacity(0.9)),
                 style: StrokeStyle(lineWidth: max(0.6, u * 0.012), lineCap: .round))
    }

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

    // MARK: Wind

    func drawWind(_ ctx: inout GraphicsContext, handDeg: Double, strength: Double, t: Double, leaves: Bool) {
        let w = R * (R < 330 ? 0.16 : 0.13)
        let target = polar(0.70, handDeg)
        let cloud = polar(0.62, handDeg - 30)
        var d = CGPoint(x: target.x - cloud.x, y: target.y - cloud.y)
        let len = max(1, hypot(d.x, d.y))
        d = CGPoint(x: d.x / len, y: d.y / len)
        let n = CGPoint(x: -d.y, y: d.x)
        let dark = theme.isDark
        let puff = dark ? Color(hex: 0xC9D3E3) : Color.white
        let edge = dark ? Color(hex: 0x8E9BB2) : Color(hex: 0xB9C4D2)

        // Gusts streaming from the mouth onto the hand.
        let mouth = CGPoint(x: cloud.x + d.x * w * 0.55, y: cloud.y + d.y * w * 0.55)
        for k in -1...1 {
            let off = CGFloat(k) * w * 0.22
            var g = Path()
            g.move(to: CGPoint(x: mouth.x + n.x * off * 0.4, y: mouth.y + n.y * off * 0.4))
            g.addQuadCurve(to: CGPoint(x: target.x + n.x * off, y: target.y + n.y * off),
                           control: CGPoint(x: (mouth.x + target.x) / 2 + n.x * (off + w * 0.25 * CGFloat(sin(t * 2 + Double(k)))),
                                            y: (mouth.y + target.y) / 2 + n.y * (off + w * 0.25 * CGFloat(sin(t * 2 + Double(k))))))
            var gc = ctx
            gc.opacity = 0.55 * strength + 0.15
            gc.stroke(g, with: .color(dark ? Color(hex: 0xDCE6F5) : Color(hex: 0x8FA9C9)),
                      style: StrokeStyle(lineWidth: max(1.2, w * 0.05), lineCap: .round,
                                         dash: [w * 0.28, w * 0.18], dashPhase: -CGFloat(t) * w * 2.2))
        }

        // Tumbling leaves carried along with the hand.
        if leaves {
            let colors = [Color(hex: 0xD98B3A), Color(hex: 0xC2603A), Color(hex: 0x8FA65A), Color(hex: 0xE0B04A)]
            for k in 0..<5 {
                let r = 0.50 + 0.07 * CGFloat(k) + 0.03 * CGFloat(sin(t * 1.7 + Double(k)))
                let pos = polar(r, handDeg + 4 + Double(k) * 5 + 4 * sin(t * 1.3 + Double(k) * 2))
                var lc = ctx
                lc.translateBy(x: pos.x, y: pos.y)
                lc.rotate(by: .radians(t * (2.5 + Double(k) * 0.4) + Double(k)))
                let s = w * 0.16
                var leaf = Path()
                leaf.move(to: CGPoint(x: -s, y: 0))
                leaf.addQuadCurve(to: CGPoint(x: s, y: 0), control: CGPoint(x: 0, y: -s * 0.8))
                leaf.addQuadCurve(to: CGPoint(x: -s, y: 0), control: CGPoint(x: 0, y: s * 0.8))
                lc.fill(leaf, with: .color(colors[k % colors.count]))
                var vein = Path()
                vein.move(to: CGPoint(x: -s, y: 0)); vein.addLine(to: CGPoint(x: s * 0.9, y: 0))
                lc.stroke(vein, with: .color(.black.opacity(0.25)), lineWidth: max(0.6, s * 0.08))
            }
        }

        // The cloud: puffed cheeks, eyes squeezed shut, blowing hard.
        let breath = 1 + 0.06 * CGFloat(sin(t * 3))
        var body = Path()
        for (x, y, r) in [(-0.45, 0.10, 0.42), (0.0, -0.15, 0.55), (0.45, 0.05, 0.45), (0.15, 0.28, 0.40), (-0.25, 0.30, 0.38)] {
            let rr = CGFloat(r) * w * breath
            body.addEllipse(in: CGRect(x: cloud.x + CGFloat(x) * w - rr, y: cloud.y + CGFloat(y) * w - rr, width: rr * 2, height: rr * 2))
        }
        var cc = ctx
        cc.addFilter(.shadow(color: .black.opacity(0.18), radius: w * 0.08, x: 0, y: w * 0.06))
        cc.fill(body, with: .color(puff))
        ctx.stroke(body, with: .color(edge.opacity(0.6)), lineWidth: max(0.8, w * 0.02))

        let face = CGPoint(x: cloud.x + d.x * w * 0.18, y: cloud.y + d.y * w * 0.18 + w * 0.05)
        let ink = Color(hex: 0x3A4458)
        for side in [-1.0, 1.0] {
            let e = CGPoint(x: face.x - d.x * w * 0.05 + CGFloat(side) * w * 0.2, y: face.y - w * 0.12)
            var lid = Path()
            lid.move(to: CGPoint(x: e.x - w * 0.07, y: e.y))
            lid.addQuadCurve(to: CGPoint(x: e.x + w * 0.07, y: e.y), control: CGPoint(x: e.x, y: e.y + w * 0.06))
            ctx.stroke(lid, with: .color(ink), style: StrokeStyle(lineWidth: max(1, w * 0.035), lineCap: .round))
            let cheek = CGPoint(x: e.x + CGFloat(side) * w * 0.04, y: e.y + w * 0.14)
            let cr = w * 0.09 * breath
            ctx.fill(Path(ellipseIn: CGRect(x: cheek.x - cr, y: cheek.y - cr, width: cr * 2, height: cr * 2)),
                     with: .color(Color(hex: 0xF2A3A8).opacity(0.75)))
        }
        let m = CGPoint(x: face.x + d.x * w * 0.36, y: face.y + d.y * w * 0.36 + w * 0.04)
        ctx.fill(Path(ellipseIn: CGRect(x: m.x - w * 0.07, y: m.y - w * 0.06, width: w * 0.14, height: w * 0.12)),
                 with: .color(ink))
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
