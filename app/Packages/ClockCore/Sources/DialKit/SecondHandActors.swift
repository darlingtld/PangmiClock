import ClockCore
import SwiftUI

// MARK: Second-Hand Actors (Variant A: Illustrated · spec §2.4)

extension Companions {
    /// Dual-polarity hairline edge stroke: subtle dark edge on pale day plates so white/light figures pop;
    /// crisp light rim stroke on dark obsidian night plates so dark figures pop.
    var edgeStrokeColor: Color {
        theme.isDark ? Color(hex: 0xDAE4F4).opacity(0.68) : Color(hex: 0x1F242D).opacity(0.42)
    }

    var edgeLineWidth: CGFloat { max(0.85, mouseSize * 0.045) }

    enum WindParticulateMode { case leaves, snow, sand, none }

    /// Draws one Second-Hand Actor anchored to the civil second hand at `handDeg`, strictly inside `0.58R..0.89R`.
    func drawActor(_ ctx: inout GraphicsContext, actor: SecondHandActor, handDeg: Double,
                   seconds s: Double, ambientPhase t: Double, reaction: ActorReaction,
                   windStrength: Double, windParticles: WindParticulateMode = .leaves,
                   raining: Bool = false, freezingRain: Bool = false, stormy: Bool = false,
                   opacity: Double = 1) {
        guard opacity > 0.01 else { return }
        var c = ctx
        c.opacity *= opacity
        switch actor {
        case .mouse:
            drawMouse(&c, handDeg: handDeg, stride: s * 2, reaction: reaction)
        case .wind:
            drawWind(&c, handDeg: handDeg, strength: windStrength, t: t, particles: windParticles)
        case .firefly:
            drawFirefly(&c, handDeg: handDeg, t: t, reaction: reaction)
        case .ants:
            drawAntRelay(&c, handDeg: handDeg, stride: s * 2, reaction: reaction)
        case .paperBoat:
            drawPaperBoat(&c, handDeg: handDeg, t: t, reaction: reaction)
        case .paperPlane:
            drawPaperPlane(&c, handDeg: handDeg, t: t, reaction: reaction)
        case .scarab:
            drawScarab(&c, handDeg: handDeg, stride: s * 2, reaction: reaction)
        case .acrobat:
            drawAcrobat(&c, handDeg: handDeg, t: t, reaction: reaction)
        case .miniTrain:
            drawMiniTrain(&c, handDeg: handDeg, stride: s * 2, t: t, reaction: reaction)
        case .koi:
            drawPondKoi(&c, handDeg: handDeg, t: t, reaction: reaction)
        case .ghost:
            drawShyGhost(&c, handDeg: handDeg, t: t, reaction: reaction)
        case .comet:
            drawMiniComet(&c, handDeg: handDeg, t: t)
        case .jadeRabbit:
            drawJadeRabbit(&c, handDeg: handDeg, seconds: s, reaction: reaction)
        }
        if raining {
            drawActorRainUmbrella(&c, actor: actor, handDeg: handDeg, t: t,
                                  freezingRain: freezingRain, stormy: stormy)
        }
    }

    /// Bespoke gravity-upright mini rain umbrellas for 5 character/terrestrial Second-Hand Actors during `.rain` & `.storm` (spec §2.4).
    private func drawActorRainUmbrella(_ ctx: inout GraphicsContext, actor: SecondHandActor,
                                       handDeg: Double, t: Double,
                                       freezingRain: Bool = false, stormy: Bool = false) {
        let u = mouseSize
        let (anchor, canopyColor, dots): (CGPoint, Color, Bool)
        switch actor {
        case .mouse:
            anchor = polar(Self.mouseRadius, handDeg - mouseBehindDegrees)
            canopyColor = Color(hex: 0x4FA866) // emerald lotus-leaf umbrella
            dots = false
        case .ants:
            anchor = polar(0.862, handDeg - Double(0.45 * u / (0.862 * R)) * 180 / .pi)
            canopyColor = Color(hex: 0x5EB254) // clover rain canopy
            dots = false
        case .acrobat:
            anchor = polar(0.69, handDeg)
            canopyColor = Color(hex: 0xE04C3C) // red-and-white miniature circus parasol
            dots = true
        case .ghost:
            anchor = polar(0.74, handDeg - 4.0)
            canopyColor = Color(hex: 0x79C4F2).opacity(0.88) // translucent sky-blue mini umbrella
            dots = false
        case .scarab:
            anchor = polar(0.855, handDeg - Double(0.95 * u / (0.855 * R)) * 180 / .pi)
            canopyColor = Color(hex: 0xD9443A) // red mushroom umbrella
            dots = true
        default:
            return
        }

        let sway = sin(t * 3.8) * 0.10
        var c = ctx
        c.translateBy(x: anchor.x, y: anchor.y - (actor == .acrobat ? u * 0.60 : u * 0.22))
        c.rotate(by: .radians(sway))

        let shaft = theme.isDark ? Color(hex: 0xDCE4F0) : Color(hex: 0x2C3440)
        var stem = Path()
        stem.move(to: CGPoint(x: 0, y: u * 0.10))
        stem.addLine(to: CGPoint(x: 0, y: -u * 0.92))
        c.stroke(stem, with: .color(shaft), style: StrokeStyle(lineWidth: max(0.9, u * 0.065), lineCap: .round))

        var dome = Path()
        dome.addArc(center: CGPoint(x: 0, y: -u * 0.72), radius: u * 0.62,
                    startAngle: .radians(.pi), endAngle: .radians(2 * .pi), clockwise: false)
        dome.closeSubpath()
        fillOutlined(&c, dome, fill: canopyColor)

        if dots {
            for sx in [-0.26, 0.0, 0.26] {
                c.fill(Path(ellipseIn: CGRect(x: sx * u - u * 0.085, y: -u * 1.06, width: u * 0.17, height: u * 0.17)),
                       with: .color(.white.opacity(0.92)))
            }
        }
    }

    /// Helper: transforms `c` into the rim-grounded frame at radius `r`, trailing `lagDeg` behind `handDeg`
    /// with feet planted toward the inner rim wall (+y) and facing clockwise (+x).
    func enterRim(_ c: inout GraphicsContext, handDeg: Double, radius r: CGFloat, lagDeg: Double, bounce: CGFloat = 0) {
        c.translateBy(x: C.x, y: C.y)
        c.rotate(by: .degrees(handDeg - lagDeg))
        c.translateBy(x: 0, y: -r * R)
        c.scaleBy(x: 1, y: -1)
        if bounce != 0 { c.translateBy(x: 0, y: -bounce) }
    }

    /// Helper: transforms `c` into the clockwise tangent-aligned frame at radius `r`, `leadDeg` ahead of `handDeg`.
    func enterTangent(_ c: inout GraphicsContext, handDeg: Double, radius r: CGFloat, leadDeg: Double, tilt: Double = 0) {
        c.translateBy(x: C.x, y: C.y)
        c.rotate(by: .degrees(handDeg + leadDeg))
        c.translateBy(x: 0, y: -r * R)
        if tilt != 0 { c.rotate(by: .radians(tilt)) }
    }

    func fillOutlined(_ c: inout GraphicsContext, _ path: Path, fill: Color, stroke: Color? = nil, width: CGFloat? = nil) {
        c.fill(path, with: .color(fill))
        c.stroke(path, with: .color(stroke ?? edgeStrokeColor),
                 style: StrokeStyle(lineWidth: width ?? edgeLineWidth, lineCap: .round, lineJoin: .round))
    }

    // MARK: 1. Field Mouse (Rim Runner · rim-grounded)

    func drawMouse(_ ctx: inout GraphicsContext, handDeg: Double, stride: Double, reaction: ActorReaction) {
        let u = mouseSize
        let phase = stride * 2 * .pi
        var c = ctx
        let bounce = u * (0.04 * CGFloat(abs(sin(phase))) + 0.25 * CGFloat(reaction.hop))
        enterRim(&c, handDeg: handDeg, radius: Self.mouseRadius, lagDeg: mouseBehindDegrees, bounce: bounce)
        c.rotate(by: .radians(0.12 - 0.14 * reaction.flinch))

        let dark = theme.isDark
        let fur = dark ? Color(hex: 0xB7AEA6) : Color(hex: 0x8F8178)
        let furShade = dark ? Color(hex: 0x948A82) : Color(hex: 0x6F635B)
        let belly = Color(hex: 0xE3D8CC)
        let pink = Color(hex: 0xE89AA6)
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * u, y: y * u) }
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
            Path(ellipseIn: CGRect(x: (x - rx) * u, y: (y - ry) * u, width: rx * 2 * u, height: ry * 2 * u))
        }
        let limbStroke = StrokeStyle(lineWidth: max(1, u * 0.07), lineCap: .round)

        var tail = Path()
        tail.move(to: p(-0.48, 0.05))
        tail.addCurve(to: p(-1.05, -0.25 + 0.12 * sin(phase * 0.5)), control1: p(-0.75, 0.25), control2: p(-0.85, -0.35))
        c.stroke(tail, with: .color(pink.opacity(0.9)), style: StrokeStyle(lineWidth: max(1, u * 0.06), lineCap: .round))

        for k in 0..<2 {
            let a = phase + Double(k) * .pi
            var leg = Path()
            leg.move(to: p(-0.22, 0.15))
            leg.addLine(to: p(-0.22 + 0.17 * sin(a), 0.42 - 0.07 * max(0, cos(a))))
            c.stroke(leg, with: .color(k == 0 ? furShade : fur), style: limbStroke)
        }
        fillOutlined(&c, oval(0, 0, 0.5, 0.32), fill: fur)
        c.fill(oval(0.05, 0.12, 0.34, 0.17), with: .color(belly))
        fillOutlined(&c, oval(0.46, -0.08, 0.25, 0.23), fill: fur)
        c.fill(oval(0.66, -0.02, 0.13, 0.09), with: .color(fur))
        c.fill(oval(0.79, -0.03, 0.045, 0.04), with: .color(Color(hex: 0xD9667A)))
        fillOutlined(&c, oval(0.32, -0.32, 0.15, 0.15), fill: furShade)
        c.fill(oval(0.33, -0.31, 0.09, 0.09), with: .color(pink))

        let scared = reaction.scared || reaction.flinch > 0.2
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
        for (y, col) in [(0.02, furShade), (0.10, fur)] {
            var arm = Path()
            arm.move(to: p(0.30, 0.08))
            arm.addLine(to: p(0.80, y))
            c.stroke(arm, with: .color(col), style: limbStroke)
        }
    }

    // MARK: 2. Puffing Wind Cloud (Elemental Force · gravity-upright)

    func drawWind(_ ctx: inout GraphicsContext, handDeg: Double, strength: Double, t: Double,
                  particles: WindParticulateMode) {
        let w = R * (R < 330 ? 0.14 : 0.115)
        let target = polar(0.72, handDeg)
        let cloud = polar(0.65, handDeg - 24)
        var d = CGPoint(x: target.x - cloud.x, y: target.y - cloud.y)
        let len = max(1, hypot(d.x, d.y))
        d = CGPoint(x: d.x / len, y: d.y / len)
        let n = CGPoint(x: -d.y, y: d.x)
        let dark = theme.isDark
        let puff = dark ? Color(hex: 0xC9D3E3) : Color.white
        let edge = dark ? Color(hex: 0x8E9BB2) : Color(hex: 0x6E7C90)

        let mouth = CGPoint(x: cloud.x + d.x * w * 0.50, y: cloud.y + d.y * w * 0.50)
        for k in -1...1 {
            let off = CGFloat(k) * w * 0.20
            var g = Path()
            g.move(to: CGPoint(x: mouth.x + n.x * off * 0.4, y: mouth.y + n.y * off * 0.4))
            g.addQuadCurve(to: CGPoint(x: target.x + n.x * off, y: target.y + n.y * off),
                           control: CGPoint(x: (mouth.x + target.x) / 2 + n.x * (off + w * 0.22 * CGFloat(sin(t * 2 + Double(k)))),
                                            y: (mouth.y + target.y) / 2 + n.y * (off + w * 0.22 * CGFloat(sin(t * 2 + Double(k))))))
            var gc = ctx
            gc.opacity = (0.55 * strength + 0.15) * ctx.opacity
            gc.stroke(g, with: .color(dark ? Color(hex: 0xDCE6F5) : Color(hex: 0x7A98BC)),
                      style: StrokeStyle(lineWidth: max(1.1, w * 0.048), lineCap: .round,
                                         dash: [w * 0.26, w * 0.16], dashPhase: -CGFloat(t) * w * 2.2))
        }

        switch particles {
        case .leaves:
            let colors = [Color(hex: 0xD98B3A), Color(hex: 0xC2603A), Color(hex: 0x8FA65A), Color(hex: 0xE0B04A)]
            for k in 0..<4 {
                let r = 0.60 + 0.055 * CGFloat(k) + 0.02 * CGFloat(sin(t * 1.7 + Double(k)))
                let pos = polar(r, handDeg + 4 + Double(k) * 5 + 3 * sin(t * 1.3 + Double(k) * 2))
                var lc = ctx
                lc.translateBy(x: pos.x, y: pos.y)
                lc.rotate(by: .radians(t * (2.5 + Double(k) * 0.4) + Double(k)))
                let s = w * 0.15
                var leaf = Path()
                leaf.move(to: CGPoint(x: -s, y: 0))
                leaf.addQuadCurve(to: CGPoint(x: s, y: 0), control: CGPoint(x: 0, y: -s * 0.8))
                leaf.addQuadCurve(to: CGPoint(x: -s, y: 0), control: CGPoint(x: 0, y: s * 0.8))
                lc.fill(leaf, with: .color(colors[k % colors.count]))
                lc.stroke(leaf, with: .color(edgeStrokeColor), lineWidth: max(0.6, s * 0.08))
            }
        case .snow:
            for k in 0..<5 {
                let r = 0.59 + 0.048 * CGFloat(k) + 0.02 * CGFloat(sin(t * 1.9 + Double(k)))
                let pos = polar(r, handDeg + 4 + Double(k) * 4.5 + 3 * sin(t * 1.5 + Double(k) * 2))
                let s = w * 0.075
                ctx.fill(Path(ellipseIn: CGRect(x: pos.x - s, y: pos.y - s, width: s * 2, height: s * 2)),
                         with: .color(.white.opacity(0.92)))
                if !dark {
                    ctx.stroke(Path(ellipseIn: CGRect(x: pos.x - s, y: pos.y - s, width: s * 2, height: s * 2)),
                               with: .color(Color(hex: 0x6E8CB2).opacity(0.65)), lineWidth: 0.7)
                }
            }
        case .sand:
            let grainCol = dark ? Color(hex: 0xE2BA76) : Color(hex: 0x9C6E34)
            for k in 0..<6 {
                let r = 0.59 + 0.042 * CGFloat(k) + 0.018 * CGFloat(sin(t * 2.2 + Double(k)))
                let pos = polar(r, handDeg + 3 + Double(k) * 4 + 2.5 * sin(t * 1.8 + Double(k)))
                let s = w * 0.055
                ctx.fill(Path(ellipseIn: CGRect(x: pos.x - s * 1.3, y: pos.y - s * 0.8, width: s * 2.6, height: s * 1.6)),
                         with: .color(grainCol.opacity(0.85)))
            }
        case .none:
            break
        }

        let breath = 1 + 0.05 * CGFloat(sin(t * 3))
        var body = Path()
        for (x, y, r) in [(-0.42, 0.09, 0.38), (0.0, -0.14, 0.50), (0.42, 0.05, 0.40), (0.14, 0.25, 0.36), (-0.22, 0.26, 0.34)] {
            let rr = CGFloat(r) * w * breath
            body.addEllipse(in: CGRect(x: cloud.x + CGFloat(x) * w - rr, y: cloud.y + CGFloat(y) * w - rr, width: rr * 2, height: rr * 2))
        }
        var cc = ctx
        cc.addFilter(.shadow(color: .black.opacity(0.18), radius: w * 0.08, x: 0, y: w * 0.06))
        cc.fill(body, with: .color(puff))
        ctx.stroke(body, with: .color(edge.opacity(0.65)), lineWidth: max(0.9, w * 0.025))

        let face = CGPoint(x: cloud.x + d.x * w * 0.16, y: cloud.y + d.y * w * 0.16 + w * 0.04)
        let ink = Color(hex: 0x3A4458)
        for side in [-1.0, 1.0] {
            let e = CGPoint(x: face.x - d.x * w * 0.05 + CGFloat(side) * w * 0.18, y: face.y - w * 0.11)
            var lid = Path()
            lid.move(to: CGPoint(x: e.x - w * 0.065, y: e.y))
            lid.addQuadCurve(to: CGPoint(x: e.x + w * 0.065, y: e.y), control: CGPoint(x: e.x, y: e.y + w * 0.055))
            ctx.stroke(lid, with: .color(ink), style: StrokeStyle(lineWidth: max(1, w * 0.035), lineCap: .round))
            let cheek = CGPoint(x: e.x + CGFloat(side) * w * 0.04, y: e.y + w * 0.13)
            let cr = w * 0.085 * breath
            ctx.fill(Path(ellipseIn: CGRect(x: cheek.x - cr, y: cheek.y - cr, width: cr * 2, height: cr * 2)),
                     with: .color(Color(hex: 0xF2A3A8).opacity(0.78)))
        }
        let m = CGPoint(x: face.x + d.x * w * 0.34, y: face.y + d.y * w * 0.34 + w * 0.04)
        ctx.fill(Path(ellipseIn: CGRect(x: m.x - w * 0.065, y: m.y - w * 0.055, width: w * 0.13, height: w * 0.11)),
                 with: .color(ink))
    }

    // MARK: 3. Lantern Firefly (Front Tower · tangent-aligned)

    func drawFirefly(_ ctx: inout GraphicsContext, handDeg: Double, t: Double, reaction: ActorReaction) {
        let u = mouseSize
        let aPos = polar(0.78, handDeg)
        let bPos = polar(0.79, handDeg + 9)
        var tow = Path()
        tow.move(to: aPos)
        tow.addQuadCurve(to: bPos, control: CGPoint(
            x: (aPos.x + bPos.x) / 2,
            y: (aPos.y + bPos.y) / 2 - u * 0.15 * CGFloat(sin(t * 5))
        ))
        ctx.stroke(tow, with: .color(Color(hex: 0xF6D365).opacity(theme.isDark ? 0.85 : 0.72)),
                   style: StrokeStyle(lineWidth: max(0.9, u * 0.042), lineCap: .round))

        var c = ctx
        let tilt = 0.08 * sin(t * 6) + (reaction.wiggle ? 0.14 * sin(t * 18) : 0) - 0.15 * reaction.flinch
        enterTangent(&c, handDeg: handDeg, radius: 0.79, leadDeg: 9, tilt: tilt)
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
            Path(ellipseIn: CGRect(x: (x - rx) * u, y: (y - ry) * u, width: rx * 2 * u, height: ry * 2 * u))
        }

        let pulse = 0.75 + 0.25 * sin(t * 7)
        let glowCenter = CGPoint(x: -0.30 * u, y: 0.03 * u)
        c.fill(Path(ellipseIn: CGRect(x: glowCenter.x - 0.48 * u, y: glowCenter.y - 0.48 * u, width: 0.96 * u, height: 0.96 * u)),
               with: .radialGradient(Gradient(colors: [Color(hex: 0xFFE47D).opacity(0.85 * pulse), .clear]),
                                     center: glowCenter, startRadius: 0, endRadius: 0.48 * u))

        // Translucent fluttering wings
        let flap = sin(t * 36) * 0.24
        for side in [-1.0, 1.0] {
            var wc = c
            wc.translateBy(x: -0.02 * u, y: CGFloat(side) * (0.24 - 0.08 * flap) * u)
            wc.rotate(by: .radians(side * (0.48 - flap)))
            fillOutlined(&wc, oval(0, 0, 0.28, 0.11), fill: Color(hex: 0xE1EEFF).opacity(0.62))
        }

        let thorax = theme.isDark ? Color(hex: 0x4B5568) : Color(hex: 0x2C3440)
        fillOutlined(&c, oval(0.14, 0, 0.22, 0.11), fill: thorax)
        fillOutlined(&c, oval(0.36, 0, 0.10, 0.10), fill: thorax)
        fillOutlined(&c, oval(-0.24, 0.02, 0.20, 0.13), fill: Color(hex: 0xF6D365),
                     stroke: theme.isDark ? Color(hex: 0xFFF4C2).opacity(0.8) : Color(hex: 0x9C721A).opacity(0.6))
    }

    // MARK: 4. Ant Relay Crew (Tiny Crew · rim-grounded)

    func drawAntRelay(_ ctx: inout GraphicsContext, handDeg: Double, stride: Double, reaction: ActorReaction) {
        let u = mouseSize
        let phase = stride * 2 * .pi
        let bodyCol = theme.isDark ? Color(hex: 0x96684E) : Color(hex: 0x3D2920)
        let legCol = theme.isDark ? Color(hex: 0xD2B8A6) : Color(hex: 0x3D2920)

        for k in 0..<3 {
            var c = ctx
            let lag = Double(k - 1) * 3.8 + 1.5
            let bounce = u * (0.025 * CGFloat(abs(sin(phase * 1.4 + Double(k)))) + 0.16 * CGFloat(reaction.hop))
            enterRim(&c, handDeg: handDeg, radius: 0.862, lagDeg: lag, bounce: bounce)
            let a = u * 0.54
            func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
                Path(ellipseIn: CGRect(x: (x - rx) * a, y: (y - ry) * a, width: rx * 2 * a, height: ry * 2 * a))
            }
            let ls = StrokeStyle(lineWidth: max(0.85, a * 0.095), lineCap: .round)
            for leg in -1...1 {
                let swing = sin(phase * 1.6 + Double(k + leg)) * 0.16 * a
                var l = Path()
                l.move(to: CGPoint(x: Double(leg) * 0.22 * a, y: 0.08 * a))
                l.addLine(to: CGPoint(x: Double(leg) * 0.26 * a + swing, y: 0.42 * a))
                c.stroke(l, with: .color(legCol), style: ls)
            }
            var hoist = Path()
            hoist.move(to: CGPoint(x: 0.18 * a, y: -0.05 * a))
            hoist.addLine(to: CGPoint(x: 0.28 * a, y: -0.34 * a))
            c.stroke(hoist, with: .color(legCol), style: ls)

            fillOutlined(&c, oval(-0.34, 0.04, 0.24, 0.16), fill: bodyCol, width: max(0.7, a * 0.055))
            fillOutlined(&c, oval(0, 0, 0.16, 0.11), fill: bodyCol, width: max(0.7, a * 0.055))
            fillOutlined(&c, oval(0.28, -0.05, 0.16, 0.13), fill: bodyCol, width: max(0.7, a * 0.055))
        }
    }

    // MARK: 5. Origami Paper Boat (Track Glider · tangent-aligned)

    func drawPaperBoat(_ ctx: inout GraphicsContext, handDeg: Double, t: Double, reaction: ActorReaction) {
        let u = mouseSize
        let bob = sin(t * 4.5) * 0.05 + (reaction.ripple ? sin(t * 14) * 0.09 : 0) - 0.12 * reaction.flinch
        var c = ctx
        enterTangent(&c, handDeg: handDeg, radius: 0.765, leadDeg: 3.8, tilt: bob)
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * u, y: y * u) }

        let wakeColor = theme.isDark ? Color(hex: 0x82B9F5).opacity(0.6) : DialTheme.cobalt.opacity(0.55)
        for k in 0..<2 {
            let off = -0.68 - Double(k) * 0.30
            var w = Path()
            w.move(to: p(off, -0.18 - Double(k) * 0.07))
            w.addQuadCurve(to: p(off, 0.18 + Double(k) * 0.07), control: p(off - 0.18, 0))
            c.stroke(w, with: .color(wakeColor), style: StrokeStyle(lineWidth: max(0.85, u * 0.042), lineCap: .round))
        }

        var hull = Path()
        hull.addLines([p(-0.56, 0.02), p(0.62, 0.02), p(0.38, 0.32), p(-0.38, 0.32)])
        hull.closeSubpath()
        fillOutlined(&c, hull, fill: Color(hex: 0xF5F2EB))

        var sail = Path()
        sail.addLines([p(-0.28, 0.02), p(0.04, -0.52), p(0.30, 0.02)])
        sail.closeSubpath()
        fillOutlined(&c, sail, fill: Color(hex: 0xFCFBF7))

        var stripe = Path()
        stripe.addLines([p(-0.42, 0.18), p(0.44, 0.18), p(0.38, 0.30), p(-0.38, 0.30)])
        stripe.closeSubpath()
        c.fill(stripe, with: .color(DialTheme.cobalt))
    }

    // MARK: 6. Paper Airplane (Front Tower · tangent-aligned)

    func drawPaperPlane(_ ctx: inout GraphicsContext, handDeg: Double, t: Double, reaction: ActorReaction) {
        let u = mouseSize
        let aPos = polar(0.79, handDeg), bPos = polar(0.795, handDeg + 10)
        var slip = Path()
        slip.move(to: aPos); slip.addLine(to: bPos)
        ctx.stroke(slip, with: .color(theme.isDark ? Color(hex: 0xDCE8F8).opacity(0.55) : Color(hex: 0x5E6C80).opacity(0.55)),
                   style: StrokeStyle(lineWidth: max(0.9, u * 0.038), lineCap: .round,
                                      dash: [u * 0.18, u * 0.16], dashPhase: -CGFloat(t) * u * 1.8))

        let bank = sin(t * 3.2) * 0.10 + (reaction.wiggle ? sin(t * 16) * 0.16 : 0) - 0.14 * reaction.flinch
        var c = ctx
        enterTangent(&c, handDeg: handDeg, radius: 0.795, leadDeg: 10, tilt: bank)
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * u, y: y * u) }

        var wing = Path()
        wing.addLines([p(0.68, 0), p(-0.52, -0.36), p(-0.28, 0), p(-0.52, 0.34)])
        wing.closeSubpath()
        fillOutlined(&c, wing, fill: Color(hex: 0xF7F4EC))

        var fold = Path()
        fold.addLines([p(0.68, 0), p(-0.28, 0), p(-0.46, 0.16)])
        fold.closeSubpath()
        c.fill(fold, with: .color(DialTheme.vermilion.opacity(0.85)))
    }

    // MARK: 7. Star-Rolling Scarab (Rim Runner · rim-grounded)

    func drawScarab(_ ctx: inout GraphicsContext, handDeg: Double, stride: Double, reaction: ActorReaction) {
        let u = mouseSize
        let phase = stride * 2 * .pi
        let lag = Double(0.95 * u / (0.855 * R)) * 180 / .pi
        var c = ctx
        enterRim(&c, handDeg: handDeg, radius: 0.855, lagDeg: lag,
                 bounce: u * (0.02 * CGFloat(abs(sin(phase))) + 0.18 * CGFloat(reaction.hop)))
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * u, y: y * u) }
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
            Path(ellipseIn: CGRect(x: (x - rx) * u, y: (y - ry) * u, width: rx * 2 * u, height: ry * 2 * u))
        }

        // Glowing golden star orb pressed against the second hand (+x)
        let orbCenter = p(0.56, 0.05)
        c.fill(Path(ellipseIn: CGRect(x: orbCenter.x - 0.44 * u, y: orbCenter.y - 0.44 * u, width: 0.88 * u, height: 0.88 * u)),
               with: .radialGradient(Gradient(colors: [Color(hex: 0xF6D273).opacity(0.68), .clear]),
                                     center: orbCenter, startRadius: 0, endRadius: 0.44 * u))
        fillOutlined(&c, oval(0.56, 0.05, 0.27, 0.27), fill: DialTheme.gold,
                     stroke: theme.isDark ? Color(hex: 0xFFF2C6).opacity(0.75) : Color(hex: 0x7A5B18).opacity(0.55))

        // Beetle walking backward (head at -x, hind legs pushing orb at +x)
        let legCol = theme.isDark ? Color(hex: 0xA5B8E6) : Color(hex: 0x1E2A4A)
        let kick = sin(phase * (reaction.kick ? 2.2 : 1.1))
        var legs = Path()
        legs.move(to: p(0.18, 0.04)); legs.addLine(to: p(0.36, -0.06 + 0.08 * kick))
        legs.move(to: p(0.16, 0.14)); legs.addLine(to: p(0.36, 0.20 - 0.08 * kick))
        legs.move(to: p(-0.22, 0.12)); legs.addLine(to: p(-0.34 + 0.08 * kick, 0.38))
        c.stroke(legs, with: .color(legCol), style: StrokeStyle(lineWidth: max(1, u * 0.06), lineCap: .round))

        fillOutlined(&c, oval(-0.08, 0.04, 0.34, 0.23), fill: Color(hex: 0x2A3B66))
        fillOutlined(&c, oval(-0.42, 0.12, 0.13, 0.13), fill: Color(hex: 0x202D50))
    }

    // MARK: 8. Tightrope Acrobat (Hand Rider · gravity-upright)

    func drawAcrobat(_ ctx: inout GraphicsContext, handDeg: Double, t: Double, reaction: ActorReaction) {
        let u = mouseSize
        let pt = polar(0.69, handDeg)
        var c = ctx
        c.translateBy(x: pt.x, y: pt.y)
        let wobble = sin(t * 3.4) * 0.10 + (reaction.wobble ? sin(t * 15) * 0.22 : 0) + 0.16 * reaction.flinch
        c.rotate(by: .radians(wobble))
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * u, y: y * u) }

        // Flexing gold balance pole
        var pole = Path()
        pole.move(to: p(-0.92, -0.34 + wobble * 0.4))
        pole.addQuadCurve(to: p(0.92, -0.34 - wobble * 0.4), control: p(0, -0.44))
        c.stroke(pole, with: .color(DialTheme.gold), style: StrokeStyle(lineWidth: max(1.1, u * 0.055), lineCap: .round))

        let bodyCol = theme.isDark ? Color(hex: 0xD5DDE8) : Color(hex: 0x252D3A)
        var legs = Path()
        legs.move(to: p(-0.07, -0.22)); legs.addLine(to: p(-0.09, 0.02))
        legs.move(to: p(0.07, -0.22)); legs.addLine(to: p(0.11, 0.02))
        c.stroke(legs, with: .color(bodyCol), style: StrokeStyle(lineWidth: max(1.1, u * 0.075), lineCap: .round))

        let torso = Path(roundedRect: CGRect(x: -0.14 * u, y: -0.54 * u, width: 0.28 * u, height: 0.34 * u),
                         cornerRadius: 0.08 * u)
        fillOutlined(&c, torso, fill: bodyCol)
        fillOutlined(&c, Path(ellipseIn: CGRect(x: -0.13 * u, y: -0.81 * u, width: 0.26 * u, height: 0.26 * u)), fill: bodyCol)
        var hat = Path()
        hat.addRect(CGRect(x: -0.18 * u, y: -0.80 * u, width: 0.36 * u, height: 0.04 * u))
        hat.addRect(CGRect(x: -0.11 * u, y: -0.99 * u, width: 0.22 * u, height: 0.20 * u))
        fillOutlined(&c, hat, fill: bodyCol)
        c.fill(Path(CGRect(x: -0.11 * u, y: -0.84 * u, width: 0.22 * u, height: 0.05 * u)), with: .color(DialTheme.gold))
    }

    // MARK: 9. Clockwork Mini Train (Track Glider · rim-grounded)

    func drawMiniTrain(_ ctx: inout GraphicsContext, handDeg: Double, stride: Double, t: Double, reaction: ActorReaction) {
        let u = mouseSize
        let phase = stride * 2 * .pi
        let lag = Double(0.72 * u / (0.855 * R)) * 180 / .pi
        var c = ctx
        enterRim(&c, handDeg: handDeg, radius: 0.855, lagDeg: lag,
                 bounce: u * (0.015 * CGFloat(abs(sin(phase * 1.5))) + 0.10 * CGFloat(reaction.hop)))

        // Rising fading white smoke puffs (-y points toward dial center)
        let puffs = reaction.puff ? 4 : 3
        for k in 0..<puffs {
            let age = (t * 1.4 + Double(k) / Double(puffs)).truncatingRemainder(dividingBy: 1)
            let pr = (0.07 + age * 0.14) * u
            let cx = (0.40 - age * 0.95) * u, cy = (-0.42 - age * 0.55) * u
            var sc = c
            sc.opacity *= (1 - age) * 0.72
            let puffPath = Path(ellipseIn: CGRect(x: cx - pr, y: cy - pr, width: pr * 2, height: pr * 2))
            sc.fill(puffPath, with: .color(theme.isDark ? Color(hex: 0xDCE6F5) : .white))
            sc.stroke(puffPath, with: .color(edgeStrokeColor.opacity(0.6)), lineWidth: max(0.6, u * 0.025))
        }

        let steel = Color(hex: 0x2B4A70)
        let brass = Color(hex: 0xD4A553)
        fillOutlined(&c, Path(roundedRect: CGRect(x: -1.10 * u, y: -0.18 * u, width: 0.52 * u, height: 0.42 * u), cornerRadius: 0.06 * u), fill: steel)
        fillOutlined(&c, Path(roundedRect: CGRect(x: -0.46 * u, y: -0.26 * u, width: 0.36 * u, height: 0.50 * u), cornerRadius: 0.05 * u), fill: steel)
        fillOutlined(&c, Path(roundedRect: CGRect(x: -0.12 * u, y: -0.14 * u, width: 0.68 * u, height: 0.38 * u), cornerRadius: 0.06 * u), fill: steel)
        fillOutlined(&c, Path(CGRect(x: 0.32 * u, y: -0.36 * u, width: 0.14 * u, height: 0.24 * u)), fill: brass)
        for wx in [-0.96, -0.72, -0.32, 0.08, 0.38] {
            fillOutlined(&c, Path(ellipseIn: CGRect(x: (wx - 0.11) * u, y: 0.17 * u, width: 0.22 * u, height: 0.22 * u)), fill: brass)
        }
    }

    // MARK: 10. Pond Koi (Track Glider · tangent-aligned)

    func drawPondKoi(_ ctx: inout GraphicsContext, handDeg: Double, t: Double, reaction: ActorReaction) {
        let u = mouseSize
        let swish = sin(t * (reaction.fast ? 14 : 6.5))
        var c = ctx
        enterTangent(&c, handDeg: handDeg, radius: 0.77, leadDeg: -3.5, tilt: swish * 0.06 - 0.10 * reaction.flinch)
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * u, y: y * u) }
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
            Path(ellipseIn: CGRect(x: (x - rx) * u, y: (y - ry) * u, width: rx * 2 * u, height: ry * 2 * u))
        }

        // Trailing water arc
        var arc = Path()
        arc.addArc(center: p(-0.35, 0), radius: 0.55 * u, startAngle: .degrees(130), endAngle: .degrees(230), clockwise: false)
        c.stroke(arc, with: .color(theme.isDark ? DialTheme.gold.opacity(0.45) : DialTheme.cobalt.opacity(0.40)),
                 style: StrokeStyle(lineWidth: max(0.85, u * 0.036), lineCap: .round))

        let ivory = Color(hex: 0xF7F3EB)
        var tail = Path()
        tail.move(to: p(-0.42, 0))
        tail.addQuadCurve(to: p(-0.96, -0.22 + swish * 0.22), control: p(-0.78, -0.28 + swish * 0.18))
        tail.addQuadCurve(to: p(-0.92, 0.24 + swish * 0.22), control: p(-0.72, swish * 0.10))
        tail.addQuadCurve(to: p(-0.42, 0), control: p(-0.70, 0.20 + swish * 0.14))
        fillOutlined(&c, tail, fill: ivory)

        for side in [-1.0, 1.0] {
            var fc = c
            fc.translateBy(x: 0.08 * u, y: CGFloat(side) * 0.24 * u)
            fc.rotate(by: .radians(side * 0.45))
            fillOutlined(&fc, oval(0, 0, 0.20, 0.09), fill: ivory)
        }

        var body = Path()
        body.move(to: p(0.56, 0))
        body.addCurve(to: p(-0.48, swish * 0.08), control1: p(0.32, -0.28), control2: p(-0.18, -0.22))
        body.addCurve(to: p(0.56, 0), control1: p(-0.18, 0.22), control2: p(0.32, 0.28))
        fillOutlined(&c, body, fill: ivory)

        c.fill(oval(0.20, -0.04, 0.16, 0.10), with: .color(DialTheme.vermilion))
        c.fill(oval(-0.14, 0.05, 0.12, 0.08), with: .color(DialTheme.vermilion))
    }

    // MARK: 11. Shy Little Ghost [Rare] (Elemental Force · gravity-upright)

    func drawShyGhost(_ ctx: inout GraphicsContext, handDeg: Double, t: Double, reaction: ActorReaction) {
        let u = mouseSize
        let pt = polar(0.73, handDeg - 6.5)
        var c = ctx
        c.opacity *= 0.88
        c.translateBy(x: pt.x, y: pt.y + u * 0.08 * CGFloat(sin(t * 3.8)))
        c.rotate(by: .radians(sin(t * 2.1) * 0.10))
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * u, y: y * u) }

        var sheet = Path()
        sheet.addArc(center: p(0, -0.16), radius: 0.34 * u, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        sheet.addLine(to: p(0.34, 0.32))
        sheet.addQuadCurve(to: p(0.11, 0.32), control: p(0.22, 0.18))
        sheet.addQuadCurve(to: p(-0.11, 0.32), control: p(0, 0.18))
        sheet.addQuadCurve(to: p(-0.34, 0.32), control: p(-0.22, 0.18))
        sheet.closeSubpath()
        fillOutlined(&c, sheet, fill: Color(hex: 0xF4F6FA))

        let blink = reaction.shy || reaction.flinch > 0.2
        for ex in [-0.11, 0.11] {
            if blink {
                c.fill(Path(CGRect(x: (ex - 0.05) * u, y: -0.18 * u, width: 0.10 * u, height: 0.03 * u)), with: .color(Color(hex: 0x141820)))
            } else {
                c.fill(Path(ellipseIn: CGRect(x: (ex - 0.048) * u, y: -0.228 * u, width: 0.096 * u, height: 0.096 * u)),
                       with: .color(Color(hex: 0x141820)))
            }
        }
        for cx in [-0.20, 0.20] {
            c.fill(Path(ellipseIn: CGRect(x: (cx - 0.05) * u, y: -0.14 * u, width: 0.10 * u, height: 0.10 * u)),
                   with: .color(Color(hex: 0xF2A3A8).opacity(0.68)))
        }
    }

    // MARK: 12. Mini Comet [Rare] (Elemental Force · tangent-aligned)

    func drawMiniComet(_ ctx: inout GraphicsContext, handDeg: Double, t: Double) {
        let u = mouseSize
        var tail = Path()
        tail.addArc(center: C, radius: R * 0.80,
                    startAngle: .degrees(handDeg - 10 - 90), endAngle: .degrees(handDeg + 6 - 90), clockwise: false)
        ctx.stroke(tail, with: .color(Color(hex: 0xFAD674).opacity(theme.isDark ? 0.82 : 0.72)),
                   style: StrokeStyle(lineWidth: max(1.4, u * 0.09), lineCap: .round))

        for k in 0..<4 {
            let mp = polar(0.80 + (k % 2 == 0 ? 0.015 : -0.015), handDeg - 2 - Double(k) * 3.5)
            let mr = max(1, u * CGFloat(0.045 - Double(k) * 0.007))
            ctx.fill(Path(ellipseIn: CGRect(x: mp.x - mr, y: mp.y - mr, width: mr * 2, height: mr * 2)),
                     with: .color(Color(hex: 0xFFE8A3)))
        }

        var c = ctx
        enterTangent(&c, handDeg: handDeg, radius: 0.80, leadDeg: 6)
        let pulse = 0.85 + 0.15 * sin(t * 8)
        c.fill(Path(ellipseIn: CGRect(x: -0.52 * u, y: -0.52 * u, width: 1.04 * u, height: 1.04 * u)),
               with: .radialGradient(Gradient(colors: [Color(hex: 0xFFECA8).opacity(0.9 * pulse), .clear]),
                                     center: .zero, startRadius: 0, endRadius: 0.52 * u))

        var star = Path()
        for k in 0..<8 {
            let a = Double(k) * .pi / 4
            let rr = (k % 2 == 0 ? 0.34 : 0.13) * u
            let pt = CGPoint(x: cos(a) * rr, y: sin(a) * rr)
            k == 0 ? star.move(to: pt) : star.addLine(to: pt)
        }
        star.closeSubpath()
        fillOutlined(&c, star, fill: Color(hex: 0xFCE394),
                     stroke: theme.isDark ? Color(hex: 0xFFF8DB).opacity(0.8) : Color(hex: 0x9C721A).opacity(0.6))
    }

    // MARK: 13. Jade Rabbit [Rare] (Rim Runner · rim-grounded)

    func drawJadeRabbit(_ ctx: inout GraphicsContext, handDeg: Double, seconds s: Double, reaction: ActorReaction) {
        let u = mouseSize
        let bound = abs(sin(s * 2.2 * .pi))
        let lag = Double(0.85 * u / (0.855 * R)) * 180 / .pi
        var c = ctx
        enterRim(&c, handDeg: handDeg, radius: 0.855, lagDeg: lag,
                 bounce: u * (0.22 * CGFloat(bound) + 0.15 * CGFloat(reaction.hop)))
        c.rotate(by: .radians(-0.18 * cos(s * 2.2 * .pi) - 0.12 * reaction.flinch))
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
            Path(ellipseIn: CGRect(x: (x - rx) * u, y: (y - ry) * u, width: rx * 2 * u, height: ry * 2 * u))
        }

        let fur = Color(hex: 0xF5F2EA)
        fillOutlined(&c, oval(-0.48, -0.02, 0.12, 0.12), fill: fur)
        fillOutlined(&c, oval(-0.04, 0.04, 0.44, 0.26), fill: fur)
        fillOutlined(&c, oval(0.38, -0.14, 0.20, 0.20), fill: fur)

        for (ex, ey, rot, inner) in [(0.24, -0.50, -0.25, true), (0.36, -0.48, -0.08, false)] {
            var ec = c
            ec.translateBy(x: ex * u, y: ey * u)
            ec.rotate(by: .radians(rot))
            fillOutlined(&ec, oval(0, 0, 0.08, 0.25), fill: fur)
            if inner { ec.fill(oval(0, 0, 0.04, 0.16), with: .color(Color(hex: 0xE8A5AE))) }
        }

        c.fill(oval(0.45, -0.17, 0.038, 0.038), with: .color(DialTheme.vermilion))
        var paws = Path()
        paws.move(to: CGPoint(x: 0.32 * u, y: 0.05 * u))
        paws.addLine(to: CGPoint(x: 0.76 * u, y: 0.02 * u))
        c.stroke(paws, with: .color(edgeStrokeColor), style: StrokeStyle(lineWidth: max(1.5, u * 0.11), lineCap: .round))
        c.stroke(paws, with: .color(fur), style: StrokeStyle(lineWidth: max(1.0, u * 0.075), lineCap: .round))
    }
}
