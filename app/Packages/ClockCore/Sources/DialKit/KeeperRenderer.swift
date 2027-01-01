import ClockCore
import SwiftUI

/// Draws the Temperature Keeper on the hour-hand tip (spec §2.2, §8, §9.3).
///
/// Drawn in code from the validated prototype. `KeeperRenderer` is the seam where the
/// designer's layered vector assets replace these paths without touching callers.
struct KeeperRenderer {
    let size: CGFloat
    let outfit: KeeperOutfit
    let prop: KeeperProp
    let temperature: Double?
    let theme: DialTheme
    let mono: Bool
    /// Head, hat or snowball, and the prop only. Off everywhere today: at the enlarged
    /// widget size the full figure reads better than a floating head.
    var simplified = false
    /// The small temperature label under his feet; widgets show the number beside the dial instead.
    var showLabel = true
    let desaturation: Double
    /// Breathing, blinking, waving, stepping; `.rest` draws him still.
    var pose: KeeperPose
    /// Matches the active Hour Hand style for brushwork and contour assimilation (spec §2.2).
    var handStyle: HandStyle = .observatory
    /// Gravity-leveled Carriage pendulum angle (radians) and direct tap seat dip (Keeper units).
    var swingRad: Double = 0
    var tapDip: Double = 0
    /// Seated inside a `KeeperCarriage` (clipped seat shadow, integrated plaque, over-lip `sitSwing` legs).
    var cradled: Bool = true
    /// Active personified resident riding inside the Carriage (spec §2.2).
    var resident: HourHandResident = .keeper
    /// 10 m wind speed in km/h (drives subtle rain-umbrella canopy tilt).
    var windSpeed: Double = 0
    /// Structured weather modifiers (spec §7.3) and orthogonal haze/dust mask state (spec §2.2).
    var atmosphere: AtmosphericProfile = .neutral
    var wearsMask: Bool = false

    init(size: CGFloat, outfit: KeeperOutfit, prop: KeeperProp, temperature: Double?, theme: DialTheme, mono: Bool,
         simplified: Bool = false, showLabel: Bool = true, desaturation: Double, pose: KeeperPose = .rest,
         handStyle: HandStyle = .observatory, swingRad: Double = 0, tapDip: Double = 0, cradled: Bool = true,
         resident: HourHandResident = .keeper, windSpeed: Double = 0,
         atmosphere: AtmosphericProfile = .neutral, wearsMask: Bool = false) {
        self.size = size
        self.outfit = outfit
        self.prop = prop
        self.temperature = temperature
        self.theme = theme
        self.mono = mono
        self.simplified = simplified
        self.showLabel = showLabel
        self.desaturation = desaturation
        self.pose = pose
        self.handStyle = handStyle
        self.swingRad = swingRad
        self.tapDip = tapDip
        self.cradled = cradled
        self.resident = resident
        self.windSpeed = windSpeed
        self.atmosphere = atmosphere
        self.wearsMask = wearsMask
    }

    /// True when the resident is currently tucked behind the Hour Hand blade & Carriage rear (`peekBehind`).
    var isPeekingBehind: Bool {
        cradled && !simplified && !mono && outfit != .snowman && !prop.holdsUmbrella
            && pose.vignette == .peekBehind && pose.envelope > 0.35
    }

    private var peekSide: Double {
        sin(pose.hourDeg * .pi / 180.0) >= 0 ? -1.0 : 1.0
    }

    /// Pre-Blade Pass (drawn BEFORE the Hour Hand blade & Carriage rear): resident peeks half-head, ears, and darting eyes over the rim.
    func drawPeekBehind(in ctx: inout GraphicsContext, standingOn anchor: CGPoint) {
        guard isPeekingBehind else { return }
        let side = peekSide
        let bob = sin(pose.t * 1.9) * 0.04
        var c = ctx
        c.translateBy(x: anchor.x, y: anchor.y)
        c.rotate(by: .radians(swingRad))
        c.translateBy(x: side * size * 0.24, y: -size * (0.28 + bob))
        c.rotate(by: .radians(side * 0.16))
        let p = Pen(ctx: c, s: size, mono: mono,
                    tint: outfit == .offline ? 0 : desaturation, dark: theme.isDark, style: handStyle)
        let pal = residentPalette(isSnow: false)
        drawResidentEars(p, pal: pal, droop: 0.20)
        p.ball(center: (0, -0.16), radius: 0.25, light: pal.light, dark: pal.dark,
               edge: Color(hex: theme.isDark ? 0xC79B76 : 0xB98A66))
        drawResidentSnoutAndStripes(p, pal: pal, isSnow: false)
        // Wide darting eyes peeking over the Hour Hand!
        let dart = pose.glanceX * 0.030
        for x in [-0.095, 0.095] {
            p.fill(p.circle(x, -0.19, 0.052), .white, edge: Color(hex: 0x141820))
            p.fill(p.circle(x + dart, -0.19, 0.025), Color(hex: 0x141820))
        }
        drawKeeperHat(p, parka: outfit == .parka, cold: outfit == .parka || outfit == .bundled,
                      summer: outfit == .summer, offline: outfit == .offline,
                      gray: Color(hex: theme.isDark ? 0x8C99AE : 0x8A93A3), isMelting: outfit == .melting)
    }

    /// Foreground Rim Pass (drawn AFTER `KeeperCarriage.drawFront`): two tiny paws gripping the Carriage edge while peeking behind.
    func drawPeekPaws(in ctx: inout GraphicsContext, standingOn anchor: CGPoint) {
        guard isPeekingBehind else { return }
        let side = peekSide
        var c = ctx
        c.translateBy(x: anchor.x, y: anchor.y)
        c.rotate(by: .radians(swingRad))
        let p = Pen(ctx: c, s: size, mono: mono,
                    tint: outfit == .offline ? 0 : desaturation, dark: theme.isDark, style: handStyle)
        let pal = residentPalette(isSnow: false)
        for px in [side * 0.12 - 0.12, side * 0.12 + 0.12] {
            p.fill(Path(ellipseIn: p.rect(px - 0.075, -0.015, 0.15, 0.11)), pal.light,
                   edge: Color(hex: theme.isDark ? 0xC79B76 : 0xB98A66))
        }
    }

    private func seatedContext(in ctx: GraphicsContext, anchor: CGPoint) -> (GraphicsContext, Double) {
        let sit = mono ? 0 : pose.sit
        let handSin = abs(sin(pose.hourDeg * .pi / 180))
        // Cradled sitDrop lifts knees slightly so dangling over-lip shoes stay clear above the lower temperature plaque.
        let seatDrop = cradled
            ? (outfit == .snowman ? 0.06 * sit : 0.09 * sit)
            : (outfit == .snowman ? 0.08 * sit : (0.14 + 0.06 * handSin) * sit)
        let baseLift = simplified ? 0.10 : (cradled ? 0.46 : 0.55)

        var c = ctx
        c.translateBy(x: anchor.x, y: anchor.y)
        c.rotate(by: .radians(swingRad + pose.lean))
        c.translateBy(x: size * pose.shiver, y: size * (pose.bob + seatDrop + tapDip - baseLift))
        if !mono && (sit > 0.01 || pose.stretch > 0.01) {
            let sx = 1 + (outfit == .snowman ? 0.14 * sit : 0) - 0.04 * pose.stretch
            let sy = 1 - (outfit == .snowman ? 0.13 * sit : 0) + 0.06 * pose.stretch
            c.scaleBy(x: sx, y: sy)
        }
        return (c, seatDrop)
    }

    func draw(in ctx: inout GraphicsContext, standingOn anchor: CGPoint) {
        if isPeekingBehind { return }
        let sit = mono ? 0 : pose.sit
        let (c, seatDrop) = seatedContext(in: ctx, anchor: anchor)
        let pen = Pen(ctx: c, s: size, mono: mono,
                      tint: outfit == .offline ? 0 : desaturation, dark: theme.isDark, style: handStyle)

        if !simplified {
            // Only uncradled fallback draws the legacy floating shadow oval; cradled shadow lives on the Carriage seat.
            if !cradled {
                let shadowW = 0.80 + 0.16 * sit
                pen.fill(Path(ellipseIn: pen.rect(-shadowW / 2, 0.44 - pose.bob - seatDrop * 0.8, shadowW, 0.28)),
                         mono ? .clear : theme.shadow, outline: false)
            }
            if outfit != .snowman && !(cradled && !mono && sit > 0.15) {
                feet(pen)
            }
        }
        switch outfit {
        case .snowman: snowman(pen)
        case .melting: melting(pen)
        case .parka, .bundled, .content, .summer, .offline: keeper(pen)
        }
        if prop != .none { drawProp(pen) }
        drawVignetteProps(pen)

        // Uncradled fallback label; cradled dials render temperature inside the cast Carriage plaque.
        if !cradled && showLabel && !simplified {
            var lc = ctx
            lc.translateBy(x: anchor.x, y: anchor.y - size * 0.55)
            let labelPen = Pen(ctx: lc, s: size, mono: mono,
                               tint: outfit == .offline ? 0 : desaturation, dark: theme.isDark, style: handStyle)
            label(labelPen)
        }
    }

    /// Foreground pass drawn IN FRONT of `KeeperCarriage.drawFront` when seated (`sitSwing`),
    /// so both swinging shins and shoes dangle naturally outside the Carriage rim above the lower plaque.
    func drawOverLipLegs(in ctx: inout GraphicsContext, standingOn anchor: CGPoint) {
        guard cradled, !simplified, !mono, outfit != .snowman, pose.sit > 0.15 else { return }
        let (c, _) = seatedContext(in: ctx, anchor: anchor)
        let pen = Pen(ctx: c, s: size, mono: mono,
                      tint: outfit == .offline ? 0 : desaturation, dark: theme.isDark, style: handStyle)
        feet(pen)
    }

    // MARK: Outfits

    func snowman(_ p: Pen) {
        let snow = theme.isDark ? Color(hex: 0xF2F7FF) : .white
        let shade = theme.isDark ? Color(hex: 0xC9D8EC) : Color(hex: 0xDFE8F4)
        let edge = theme.isDark ? Color(hex: 0xAEBED6) : Color(hex: 0xBCCAD8)
        let twig = Color(hex: theme.isDark ? 0x8A6B4E : 0x6B4E35)
        if !simplified {
            p.ball(center: (0, 0.24), radius: 0.34, light: snow, dark: shade, edge: edge)
            // Left twig arm responds to pose.leftArm (stretch, dance, rainPlay, tapBounce).
            let la = 115 * .pi / 180 + pose.leftArm * 0.72
            let lEnd = (-0.30 + 0.38 * cos(la), 0.12 + 0.38 * sin(la))
            p.line([(-0.30, 0.12), lEnd], twig, 0.035)
            if !prop.holdsUmbrella {
                // Right twig arm responds to pose.rightArm and legacy pose.wave.
                let lift = max(pose.wave, min(1, abs(pose.rightArm) / 2.0))
                let a = (65 - 115 * lift) * .pi / 180 + pose.waveSwing + pose.rightArm * 0.2
                let end = (0.30 + 0.38 * cos(a), 0.12 + 0.38 * sin(a))
                p.line([(0.30, 0.12), end], twig, 0.035)
                if lift > 0.3 {
                    p.line([end, (end.0 + 0.08 * cos(a - 0.6), end.1 + 0.08 * sin(a - 0.6))], twig, 0.025)
                    p.line([end, (end.0 + 0.08 * cos(a + 0.6), end.1 + 0.08 * sin(a + 0.6))], twig, 0.025)
                }
            }
        }
        var head = p
        head.ctx.translateBy(x: pose.glanceX * 0.03 * size, y: (-0.22 + pose.headNod * 0.05) * size)
        head.ctx.rotate(by: .radians(pose.headTilt))
        head.ctx.translateBy(x: 0, y: 0.22 * size)
        let startled = prop.isStartled || pose.flinch > 0.2 || pose.tapBounce > 0.25
        let drowsy = (pose.vignette == .doze || pose.vignette == .boredSleep) && pose.envelope > 0.25
        if resident != .keeper {
            var earPen = head
            earPen.ctx.translateBy(x: 0, y: -0.06 * size)
            drawResidentEars(earPen, pal: residentPalette(isSnow: true), droop: drowsy ? 0.5 : 0)
        }
        head.ball(center: (0, -0.22), radius: 0.24, light: snow, dark: shade, edge: edge)
        head.fill(head.poly([(0, -0.24), (0.22, -0.18), (0.01, -0.15)]), Color(hex: 0xD97A2B))
        if startled {
            wideEyes(head, y: -0.29, dx: 0.09)
            head.fill(head.circle(0, -0.15, 0.04), Color(hex: 0x141820))
        } else {
            if pose.blink || drowsy {
                head.stroke(head.line((-0.12, -0.29), (-0.06, -0.29)), Color(hex: 0x141820), 0.02)
                head.stroke(head.line((0.06, -0.29), (0.12, -0.29)), Color(hex: 0x141820), 0.02)
            } else {
                head.fill(head.circle(-0.09 + pose.glanceX * 0.02, -0.29, 0.025), Color(hex: 0x141820))
                head.fill(head.circle(0.09 + pose.glanceX * 0.02, -0.29, 0.025), Color(hex: 0x141820))
            }
            head.stroke(head.arc(0, -0.17, 0.09, 0.15 * .pi, 0.85 * .pi), Color(hex: 0x141820), 0.022)
        }
        if wearsMask && !mono {
            // Snowman pulls its scarf up to half-cover the carrot nose in haze/dust (spec §2.2).
            let scarfEdge = theme.isDark ? Color(hex: 0xDAE4F4).opacity(0.75) : Color(hex: 0x1F242D).opacity(0.65)
            head.fill(Path(roundedRect: head.rect(-0.16, -0.19, 0.32, 0.13),
                           cornerSize: CGSize(width: size * 0.04, height: size * 0.04)),
                      DialTheme.cobalt, edge: scarfEdge)
        }
        // Top hat slides slightly over one eye when dozing, tilts in gale/sandstorm, and lifts on :00 Hat Tip.
        var hatPen = head
        let windDuck = (atmosphere.isGaleOrStronger || atmosphere.airQuality.isSevereDust) ? 0.14 : 0.0
        let hatDrop = drowsy ? 0.07 * pose.envelope : (pose.vignette == .hatTip ? -0.12 * pose.envelope : 0)
        let hatRot = pose.hatTilt + windDuck + (drowsy ? 0.22 * pose.envelope : 0)
        hatPen.ctx.translateBy(x: 0, y: (-0.44 + hatDrop) * size)
        hatPen.ctx.rotate(by: .radians(hatRot))
        hatPen.ctx.translateBy(x: 0, y: 0.44 * size)
        let hat = Color(hex: theme.isDark ? 0x10141D : 0x1B212C)
        hatPen.fill(Path(hatPen.rect(-0.17, -0.46, 0.34, 0.06)), hat)
        hatPen.fill(Path(hatPen.rect(-0.12, -0.70, 0.24, 0.25)), hat)
        hatPen.fill(Path(hatPen.rect(-0.12, -0.50, 0.24, 0.05)), DialTheme.vermilion)
        if !simplified {
            p.fill(Path(p.rect(-0.17, -0.05, 0.34, 0.09)), DialTheme.cobalt)
            p.fill(Path(p.rect(0.10, -0.03, 0.09, 0.28)), DialTheme.cobalt)
        }
    }

    func melting(_ p: Pen) {
        let skin = Color(hex: 0xE8B98F)
        if !simplified {
            p.fill(p.poly([(-0.22, 0.10), (-0.18, 0.52), (0.18, 0.52), (0.22, 0.10)]), Color(hex: 0xF2F0E4),
                   edge: Color(hex: theme.isDark ? 0xC9CCB9 : 0xB8BBA8))
            // Left hand wipes the brow (or stretches up during Stretch).
            let lLift = min(1, max(0, pose.leftArm / 2.2))
            p.stroke(p.quad((-0.22, 0.14), (-0.42, -0.05 - 0.18 * lLift), (-0.20 - 0.12 * lLift, -0.30 - 0.22 * lLift)), skin, 0.08)
            p.stroke(p.line((0.22, 0.14), (0.40, -0.02)), skin, 0.08)
            // Folding fan tucks away cleanly while enjoying a popsicle (spec §2.4).
            let hideFan = pose.vignette == .popsicle && pose.envelope > 0.2
            if !prop.holdsUmbrella && !hideFan { fan(p) }
        }
        let meltPal = residentPalette(isSnow: false)
        drawResidentTail(p, pal: meltPal)
        drawResidentEars(p, pal: meltPal, droop: pose.vignette == .boredSleep ? 0.6 : 0)
        p.ball(center: (0, -0.16), radius: 0.25, light: meltPal.light, dark: meltPal.dark,
               edge: Color(hex: theme.isDark ? 0xC79B76 : 0xB98A66))
        drawResidentSnoutAndStripes(p, pal: meltPal, isSnow: false)
        if !mono {
            p.fill(p.circle(-0.15, -0.12, 0.06), Color(hex: 0xE8876A).opacity(0.55), outline: false)
            p.fill(p.circle(0.15, -0.12, 0.06), Color(hex: 0xE8876A).opacity(0.55), outline: false)
        }
        let drowsy = (pose.vignette == .doze || pose.vignette == .boredSleep) && pose.envelope > 0.25
        let singing = pose.vignette == .sing && pose.envelope > 0.25
        if prop.isStartled {
            wideEyes(p, y: -0.22, dx: 0.10)
            p.fill(p.circle(0, -0.08, 0.045), Color(hex: 0x8A3B28))
        } else if pose.blink || drowsy || singing {
            p.stroke(p.line((-0.14, -0.22), (-0.06, -0.22)), Color(hex: 0x141820), 0.024)
            p.stroke(p.line((0.06, -0.22), (0.14, -0.22)), Color(hex: 0x141820), 0.024)
            if singing {
                p.fill(p.circle(0, -0.08, 0.038), Color(hex: 0xB84A39), outline: false)
            } else {
                p.stroke(p.arc(0, -0.09, 0.055, 0.15 * .pi, 0.85 * .pi), Color(hex: 0x141820), 0.022)
            }
        } else {
            p.stroke(p.arc(-0.10, -0.22, 0.05, 1.15 * .pi, 1.85 * .pi), Color(hex: 0x141820), 0.028)
            p.stroke(p.arc(0.10, -0.22, 0.05, 1.15 * .pi, 1.85 * .pi), Color(hex: 0x141820), 0.028)
            p.fill(p.circle(0, -0.08, 0.045), Color(hex: 0x8A3B28))
        }
        if wearsMask && !mono { drawMask(p, y: -0.14) }
        for (x, y) in [(-0.30, -0.32), (0.30, -0.38), (0.34, -0.10)] { p.fill(drop(p, x, y), Color(hex: 0x5D9CE6)) }

        // Straw hat, tilted (honors :00 Hat Tip).
        var h = p
        let hatLift = pose.vignette == .hatTip ? -0.10 * pose.envelope : 0.0
        h.ctx.translateBy(x: 0, y: (-0.42 + hatLift) * size)
        h.ctx.rotate(by: .radians(-0.12 + pose.hatTilt))
        h.ctx.translateBy(x: 0, y: 0.42 * size)
        h.fill(Path(ellipseIn: h.rect(-0.46, -0.56, 0.92, 0.32)), Color(hex: 0xE7C97A))
        h.fill(h.arc(0, -0.42, 0.24, .pi, 2 * .pi, close: true), Color(hex: 0xD4B465))
        h.fill(Path(h.rect(-0.23, -0.45, 0.46, 0.05)), DialTheme.vermilion)

        // Hat-top rising heat waves hide whenever holding an umbrella (spec §2.2).
        if !simplified && !mono && !prop.holdsUmbrella {
            for x in [-0.28, 0.28] {
                var w = Path()
                w.move(to: p.pt(x, -0.62))
                w.addQuadCurve(to: p.pt(x, -0.86), control: p.pt(x + 0.06, -0.74))
                w.addQuadCurve(to: p.pt(x, -1.10), control: p.pt(x - 0.06, -0.98))
                p.stroke(w, Color(hex: 0xD48A45).opacity(0.45), 0.022)
            }
        }
    }

    func keeper(_ p: Pen) {
        let offline = outfit == .offline
        let parka = outfit == .parka
        let cold = parka || outfit == .bundled
        let summer = outfit == .summer
        let gray = Color(hex: theme.isDark ? 0x8C99AE : 0x8A93A3)
        let coat: Color = switch outfit {
        case .parka: Color(hex: 0xC8453A)      // red down parka
        case .bundled: Color(hex: 0x5D9CE6)    // blue wool coat
        case .content: Color(hex: 0x7FA98C)    // sage vest
        case .summer: Color(hex: 0xF4C542)     // yellow tee
        default: gray
        }
        let resPal = residentPalette(isSnow: false)
        let skin = resPal.dark
        let edge = theme.isDark ? Color.white.opacity(0.15) : Color.black.opacity(0.12)
        // Coat sleeves to the wrist when cold, short sleeves in summer, bare arms with the vest.
        let sleeve: Color? = cold ? coat : nil
        let mitten = parka ? Color(hex: 0xF2EDE4) : DialTheme.vermilion
        if !simplified {
            drawResidentTail(p, pal: resPal)
            if parka {
                // Puffy quilted body down to the knees.
                p.fill(p.poly([(-0.27, 0.05), (-0.25, 0.60), (0.25, 0.60), (0.27, 0.05)]), coat, edge: edge)
                for y in [0.20, 0.34, 0.48] {
                    var seam = Path()
                    seam.move(to: p.pt(-0.25, y)); seam.addQuadCurve(to: p.pt(0.25, y), control: p.pt(0, y + 0.04))
                    p.stroke(seam, Color.black.opacity(0.22), 0.016)
                }
                p.stroke(p.poly([(0, 0.06), (0, 0.60)]), Color(hex: 0x6E1F18), 0.018)
            } else if summer {
                // T-shirt and shorts with bare knees.
                p.fill(p.poly([(-0.21, 0.06), (-0.19, 0.36), (0.19, 0.36), (0.21, 0.06)]), coat, edge: edge)
                p.fill(p.poly([(-0.19, 0.34), (-0.20, 0.48), (0.20, 0.48), (0.19, 0.34)]), Color(hex: 0x3F7FBF), edge: edge)
                p.stroke(p.poly([(-0.11, 0.48), (-0.11, 0.56)]), skin, 0.08)
                p.stroke(p.poly([(0.11, 0.48), (0.11, 0.56)]), skin, 0.08)
            } else {
                p.fill(p.poly([(-0.22, 0.06), (-0.19, 0.54), (0.19, 0.54), (0.22, 0.06)]), coat, edge: edge)
                for y in [0.16, 0.30, 0.44] { p.fill(p.circle(0, y, 0.022), Color(hex: theme.isDark ? 0x1F242D : 0x3A4350)) }
            }
            if cold {
                // Scarf with a tail; the parka's is thicker and striped.
                let scarf = parka ? Color(hex: 0xF2EDE4) : DialTheme.vermilion
                p.fill(Path(p.rect(-0.20, -0.02, 0.40, parka ? 0.12 : 0.09)), scarf)
                p.fill(Path(p.rect(0.09, 0.01, 0.09, 0.28)), scarf)
                if parka {
                    for y in [0.12, 0.20] { p.fill(Path(p.rect(0.09, y, 0.09, 0.03)), DialTheme.vermilion, outline: false) }
                }
            }
            let shoulderX = parka ? 0.25 : 0.21
            func arm(_ a: (Double, Double), _ b: (Double, Double), _ end: (Double, Double)) {
                if let sleeve {
                    p.stroke(p.quad(a, b, end), sleeve, parka ? 0.12 : 0.09)
                    p.fill(p.circle(end.0, end.1, parka ? 0.065 : 0.055), mitten)
                } else {
                    p.stroke(p.quad(a, b, end), skin, 0.08)
                    if summer {
                        // Short sleeve over the upper arm.
                        let mid = ((a.0 * 0.65 + b.0 * 0.35), (a.1 * 0.65 + b.1 * 0.35))
                        p.stroke(p.poly([a, mid]), coat, 0.11)
                    }
                }
            }
            // Left arm responds dynamically to stretch, dance, peer, warmCup, rainPlay, and tapBounce.
            if abs(pose.leftArm) > 0.05 {
                let la = (110 + pose.leftArm * 55) * .pi / 180
                let end = (-shoulderX + 0.38 * cos(la), 0.16 + 0.38 * sin(la))
                arm((-shoulderX, 0.16), (-shoulderX + 0.22 * cos(la - 0.3), 0.16 + 0.22 * sin(la - 0.3)), end)
                if sleeve == nil { p.fill(p.circle(end.0, end.1, 0.055), skin, outline: false) }
            } else {
                arm((-shoulderX, 0.16), (-shoulderX - 0.21, 0.28), (-0.30, 0.56))
            }
            if !prop.holdsUmbrella {
                let rRaise = max(pose.wave, min(1, abs(pose.rightArm) / 2.0))
                if rRaise > 0.05 {
                    let a = (70 - 135 * rRaise) * .pi / 180 + pose.waveSwing + (pose.rightArm > 0 ? 0.45 : 0)
                    let end = (shoulderX + 0.40 * cos(a), 0.16 + 0.40 * sin(a))
                    arm((shoulderX, 0.16), (shoulderX + 0.24 * cos(a + 0.35), 0.16 + 0.24 * sin(a + 0.35)), end)
                    if sleeve == nil { p.fill(p.circle(end.0, end.1, 0.055), skin, outline: false) }
                } else {
                    arm((shoulderX, 0.16), (shoulderX + 0.21, 0.28), (0.30, 0.56))
                }
            }
        }
        var head = p
        head.ctx.translateBy(x: pose.glanceX * 0.03 * size, y: (-0.16 + pose.headNod * 0.06) * size)
        head.ctx.rotate(by: .radians(pose.headTilt))
        head.ctx.translateBy(x: 0, y: 0.16 * size)
        let startled = prop.isStartled || pose.flinch > 0.2 || pose.tapBounce > 0.25
        let drowsy = (pose.vignette == .doze || pose.vignette == .boredSleep) && pose.envelope > 0.25
        let singing = pose.vignette == .sing && pose.envelope > 0.25
        let yawning = (pose.vignette == .stretch && pose.envelope > 0.35)
            || (pose.vignette == .boredSleep && pose.envelope > 0.25 && pose.t.truncatingRemainder(dividingBy: 6.0) < 1.3)
        drawResidentEars(head, pal: resPal, droop: drowsy ? 0.65 : (pose.hop > 0.04 ? -0.25 : 0))
        head.ball(center: (0, -0.16), radius: 0.25, light: resPal.light, dark: resPal.dark,
                  edge: Color(hex: theme.isDark ? 0xC79B76 : 0xB98A66))
        drawResidentSnoutAndStripes(head, pal: resPal, isSnow: false)
        if startled {
            wideEyes(head, y: -0.20, dx: 0.10)
            head.fill(head.circle(0, -0.08, 0.04), Color(hex: 0x8A3B28))
        } else {
            let ink = Color(hex: 0x141820)
            let gx = pose.glanceX * 0.025
            if drowsy {
                // Sleepy downward-curved eyelids.
                head.stroke(head.arc(-0.10 + gx, -0.20, 0.048, 0.1 * .pi, 0.9 * .pi), ink, 0.026)
                head.stroke(head.arc(0.10 + gx, -0.20, 0.048, 0.1 * .pi, 0.9 * .pi), ink, 0.026)
            } else if pose.blink {
                head.stroke(head.line((-0.14 + gx, -0.20), (-0.06 + gx, -0.20)), ink, 0.024)
                head.stroke(head.line((0.06 + gx, -0.20), (0.14 + gx, -0.20)), ink, 0.024)
            } else {
                head.stroke(head.arc(-0.10 + gx, -0.20, 0.05, 1.1 * .pi, 1.9 * .pi), ink, 0.026)
                head.stroke(head.arc(0.10 + gx, -0.20, 0.05, 1.1 * .pi, 1.9 * .pi), ink, 0.026)
            }
            if singing {
                let open = 0.06 + 0.03 * abs(sin(pose.t * 7.5))
                head.fill(Path(ellipseIn: head.rect(-0.042, -0.11, 0.084, open)), Color(hex: 0xC94E52))
            } else if yawning {
                head.fill(Path(ellipseIn: head.rect(-0.045, -0.11, 0.09, 0.10)), Color(hex: 0x8A3B28))
            } else if parka && pose.vignette != .warmCup && pose.vignette != .sitSwing {
                // Teeth-gritting frown instead of a smile when shivering cold (warms into a smile while sipping cocoa or relaxing).
                head.stroke(head.arc(0, -0.03, 0.06, 1.15 * .pi, 1.85 * .pi), ink, 0.026)
            } else {
                head.stroke(head.arc(0, -0.12, 0.07, 0.15 * .pi, 0.85 * .pi), ink, 0.026)
            }
        }
        if cold && !mono {
            // Wind-bitten cheeks.
            for x in [-0.15, 0.15] {
                p.fill(p.circle(x, -0.10, 0.045), Color(hex: 0xE8665A).opacity(parka ? 0.6 : 0.4), outline: false)
            }
        }
        if wearsMask && !mono { drawMask(head, y: -0.14) }
        if summer && !mono {
            // A bead of sweat on his temple; oppressive mugginess adds a second heavier drop (spec §2.2).
            p.fill(drop(p, 0.20, -0.26), Color(hex: 0x7EC3F0))
            if atmosphere.mugginess == .oppressive && (temperature ?? 0) >= 26 {
                p.fill(drop(p, -0.21, -0.22), Color(hex: 0x5D9CE6))
            }
        }
        var hat = head
        let tipLift = pose.vignette == .hatTip ? -0.10 * pose.envelope : 0
        hat.ctx.translateBy(x: 0, y: (-0.36 + tipLift) * size)
        hat.ctx.rotate(by: .radians(pose.hatTilt))
        hat.ctx.translateBy(x: 0, y: 0.36 * size)
        drawKeeperHat(hat, parka: parka, cold: cold, summer: summer, offline: offline, gray: gray, isMelting: false)
        // Visible cold breath puffs extended to all non-snowman residents at feels-like <= 2°C (spec §2.2).
        let coldBreath = parka || ((temperature ?? 20) <= 2.0 && !offline)
        if coldBreath && !mono && !simplified && !wearsMask {
            let puff = 0.5 + 0.5 * sin(pose.t * 2.4)
            for (i, r) in [0.04, 0.055, 0.07].enumerated() {
                head.fill(head.circle(-0.30 - Double(i) * 0.09, -0.10 - Double(i) * 0.04, r * (0.8 + 0.3 * puff)),
                          Color.white.opacity(0.55 - 0.13 * Double(i)), outline: false)
            }
        }
    }

    // MARK: 5 Hour-Hand Resident Silhouettes (Ears, Tails, Snout & Ear-Clearing Hats)

    private struct ResidentPalette {
        let light: Color
        let dark: Color
        let earOut: Color?
        let earIn: Color?
        let muzzle: Color?
        let nose: Color?
        let tail: Color?
    }

    private func residentPalette(isSnow: Bool) -> ResidentPalette {
        if isSnow {
            return ResidentPalette(light: .white, dark: Color(hex: 0xD6E4F5),
                                   earOut: Color(hex: 0xE8F2FC), earIn: Color(hex: 0xB6D0EC),
                                   muzzle: nil, nose: nil, tail: nil)
        }
        switch resident {
        case .keeper:
            return ResidentPalette(light: Color(hex: 0xF2D6B8), dark: Color(hex: 0xE0B28C),
                                   earOut: nil, earIn: nil, muzzle: nil, nose: nil, tail: nil)
        case .pangmiCat:
            return ResidentPalette(light: Color(hex: 0xF8BE74), dark: Color(hex: 0xE28F3B),
                                   earOut: Color(hex: 0xE28F3B), earIn: Color(hex: 0xF7B4B8),
                                   muzzle: Color(hex: 0xFFF4E2), nose: Color(hex: 0xE87E8B), tail: Color(hex: 0xE28F3B))
        case .littleBear:
            return ResidentPalette(light: Color(hex: 0xB07B54), dark: Color(hex: 0x8A5A38),
                                   earOut: Color(hex: 0x8A5A38), earIn: Color(hex: 0xD8B292),
                                   muzzle: Color(hex: 0xF0DEC6), nose: Color(hex: 0x3B2518), tail: nil)
        case .littleFox:
            return ResidentPalette(light: Color(hex: 0xE67D42), dark: Color(hex: 0xC65722),
                                   earOut: Color(hex: 0xC65722), earIn: Color(hex: 0xF6E8D5),
                                   muzzle: Color(hex: 0xFAF2E6), nose: Color(hex: 0x1F1E24), tail: Color(hex: 0xD9642A))
        case .littleRabbit:
            return ResidentPalette(light: Color(hex: 0xFFFBF4), dark: Color(hex: 0xE8DFD2),
                                   earOut: Color(hex: 0xEFE7DC), earIn: Color(hex: 0xF5B8C0),
                                   muzzle: .white, nose: Color(hex: 0xE88592), tail: nil)
        }
    }

    private func drawResidentTail(_ p: Pen, pal: ResidentPalette) {
        guard let tailCol = pal.tail, !simplified else { return }
        let wag = sin(pose.t * 3.4) * 0.14
        let w = resident == .littleFox ? 0.12 : 0.085
        p.stroke(p.quad((-0.19, 0.42), (-0.43 - wag, 0.34), (-0.37 - wag, 0.12)), tailCol, w)
        if resident == .littleFox {
            p.fill(p.circle(-0.37 - wag, 0.12, 0.062), Color(hex: 0xFAF2E6), outline: false)
        }
    }

    private func drawResidentEars(_ p: Pen, pal: ResidentPalette, droop: Double) {
        guard let earOut = pal.earOut, let earIn = pal.earIn else { return }
        let edge = Color(hex: theme.isDark ? 0xC79B76 : 0x5C4838).opacity(0.45)
        switch resident {
        case .keeper: break
        case .pangmiCat:
            for s in [-1.0, 1.0] {
                p.fill(p.poly([(s * 0.11, -0.34), (s * 0.27, -0.54), (s * 0.26, -0.22)]), earOut, edge: edge)
                if !mono { p.fill(p.poly([(s * 0.15, -0.34), (s * 0.24, -0.46), (s * 0.23, -0.26)]), earIn, outline: false) }
            }
        case .littleBear:
            for s in [-1.0, 1.0] {
                p.fill(p.circle(s * 0.22, -0.36, 0.105), earOut, edge: edge)
                if !mono { p.fill(p.circle(s * 0.22, -0.36, 0.055), earIn, outline: false) }
            }
        case .littleFox:
            for s in [-1.0, 1.0] {
                p.fill(p.poly([(s * 0.09, -0.34), (s * 0.30, -0.60), (s * 0.26, -0.20)]), earOut, edge: edge)
                if !mono { p.fill(p.poly([(s * 0.22, -0.50), (s * 0.30, -0.60), (s * 0.28, -0.44)]), earIn, outline: false) }
            }
        case .littleRabbit:
            for s in [-1.0, 1.0] {
                var ep = p
                ep.ctx.translateBy(x: s * 0.14 * size, y: -0.36 * size)
                ep.ctx.rotate(by: .radians(s * (0.20 + droop * 0.32)))
                ep.fill(Path(ellipseIn: ep.rect(-0.075, -0.43, 0.15, 0.46)), earOut, edge: edge)
                if !mono { ep.fill(Path(ellipseIn: ep.rect(-0.036, -0.34, 0.072, 0.30)), earIn, outline: false) }
            }
        }
    }

    private func drawResidentSnoutAndStripes(_ p: Pen, pal: ResidentPalette, isSnow: Bool) {
        guard !isSnow, resident != .keeper else { return }
        if !mono && resident == .pangmiCat {
            let stripe = Color(hex: 0x9C5519)
            for sx in [-0.07, 0.0, 0.07] {
                p.stroke(p.line((sx, -0.37), (sx * 0.8, -0.31)), stripe, 0.020)
            }
            let whisker = Color(hex: 0x462812).opacity(0.60)
            for s in [-1.0, 1.0] {
                p.stroke(p.line((s * 0.18, -0.13), (s * 0.32, -0.16)), whisker, 0.014)
                p.stroke(p.line((s * 0.18, -0.09), (s * 0.31, -0.08)), whisker, 0.014)
            }
        }
        if !mono, let muzzle = pal.muzzle {
            p.fill(Path(ellipseIn: p.rect(-0.105, -0.16, 0.21, 0.14)), muzzle, outline: false)
        }
        if let nose = pal.nose {
            p.fill(p.circle(0, -0.13, 0.034), nose, outline: false)
        }
    }

    private func drawKeeperHat(_ hat: Pen, parka: Bool, cold: Bool, summer: Bool,
                               offline: Bool, gray: Color, isMelting: Bool) {
        // Animal residents wear slightly narrower crown-perched hats so ears emerge cleanly on both sides.
        let animal = resident != .keeper
        let hw = animal ? 0.82 : 1.0
        if isMelting {
            hat.fill(Path(ellipseIn: hat.rect(-0.42 * hw, -0.52, 0.84 * hw, 0.24)), Color(hex: 0xE7C97A))
            hat.fill(hat.arc(0, -0.40, 0.21 * hw, .pi, 2 * .pi, close: true), Color(hex: 0xD4B465))
        } else if parka {
            let fur = Color(hex: 0xE8DCC6)
            hat.fill(hat.arc(0, -0.33, 0.25 * hw, .pi, 2 * .pi, close: true), Color(hex: 0x6B4A33))
            if !animal {
                for x in [-0.23, 0.23] { hat.fill(Path(ellipseIn: hat.rect(x - 0.07, -0.34, 0.14, 0.24)), fur) }
            }
            hat.fill(Path(roundedRect: hat.rect(-0.27 * hw, -0.40, 0.54 * hw, 0.09),
                          cornerSize: CGSize(width: size * 0.04, height: size * 0.04)), fur)
        } else if cold {
            hat.fill(hat.arc(0, -0.34, 0.23 * hw, .pi, 2 * .pi, close: true), DialTheme.cobalt)
            hat.fill(Path(hat.rect(-0.23 * hw, -0.36, 0.46 * hw, 0.07)), DialTheme.cobalt)
            hat.fill(hat.circle(0, -0.58, 0.065), theme.isDark ? Color(hex: 0xDCEEFF) : .white)
        } else if summer {
            let cap = Color(hex: 0xE8553E)
            hat.fill(hat.arc(0, -0.36, 0.22 * hw, .pi, 2 * .pi, close: true), cap)
            hat.fill(Path(ellipseIn: hat.rect(-0.02, -0.40, 0.34 * hw, 0.08)), cap)
        } else {
            let cap = offline ? gray : Color(hex: 0xA8946A)
            var top = Path()
            top.addArc(center: hat.pt(0, -0.40), radius: size * 0.24 * hw, startAngle: .radians(.pi), endAngle: .radians(2 * .pi),
                       clockwise: false, transform: CGAffineTransform(translationX: 0, y: -0.40 * size)
                           .scaledBy(x: 1, y: 0.11 / (0.24 * hw)).translatedBy(x: 0, y: 0.40 * size))
            top.closeSubpath()
            hat.fill(top, cap)
            hat.fill(Path(hat.rect(-0.24 * hw, -0.42, 0.48 * hw, 0.05)), cap)
        }
    }

    // MARK: Props

    func drawProp(_ p: Pen) {
        let hatTop: Double, hatHalf: Double
        switch outfit {
        case .snowman: (hatTop, hatHalf) = (-0.70, 0.14)
        case .melting: (hatTop, hatHalf) = (-0.66, 0.20)
        case .bundled: (hatTop, hatHalf) = (-0.57, 0.19)
        case .parka: (hatTop, hatHalf) = (-0.58, 0.24)
        case .summer: (hatTop, hatHalf) = (-0.58, 0.20)
        case .content, .offline: (hatTop, hatHalf) = (-0.51, 0.21)
        }
        switch prop {
        case .none: break
        case .sunglasses:
            let y = outfit == .melting ? -0.22 : -0.20
            let lens = Color(hex: 0x10141C)
            for x in [-0.105, 0.105] { p.fill(Path(ellipseIn: p.rect(x - 0.088, y - 0.062, 0.176, 0.124)), lens) }
            var frame = Path()
            frame.move(to: p.pt(-0.02, y - 0.01))
            frame.addQuadCurve(to: p.pt(0.02, y - 0.01), control: p.pt(0, y - 0.035))
            frame.move(to: p.pt(-0.19, y - 0.01)); frame.addLine(to: p.pt(-0.245, y + 0.01))
            frame.move(to: p.pt(0.19, y - 0.01)); frame.addLine(to: p.pt(0.245, y + 0.01))
            p.stroke(frame, lens, 0.024)
            if !mono {
                for x in [-0.13, 0.08] {
                    p.fill(Path(ellipseIn: p.rect(x - 0.022, y - 0.037, 0.044, 0.024)), .white.opacity(0.55), outline: false)
                }
            }
        case .snowDusting:
            var pile = Path()
            for (k, scale) in [(-0.55, 0.42), (0.0, 0.55), (0.55, 0.42)] {
                pile.addPath(p.circle(k * hatHalf, hatTop, hatHalf * scale))
            }
            let edge = theme.isDark ? Color(red: 200 / 255, green: 215 / 255, blue: 235 / 255).opacity(0.75)
                                    : Color(red: 140 / 255, green: 160 / 255, blue: 190 / 255).opacity(0.85)
            p.stroke(pile, edge, 0.03)
            p.fill(pile, .white, outline: false)
            if !simplified {
                for (x, y) in [(-0.44, -0.55), (0.42, -0.32), (-0.38, 0.02), (0.46, 0.14)] {
                    p.fill(p.circle(x, y, 0.032), .white, edge: edge)
                }
            }
        case .umbrella, .umbrellaInsideOut, .hailShield:
            umbrella(p, insideOut: prop == .umbrellaInsideOut, hailShield: prop == .hailShield)
        }
        if prop.isStartled && !simplified {
            var lines = Path()
            for (x0, y0, x1, y1) in [(-0.52, -0.50, -0.66, -0.62), (-0.40, -0.62, -0.46, -0.80), (-0.58, -0.30, -0.76, -0.32)] {
                lines.move(to: p.pt(x0, y0)); lines.addLine(to: p.pt(x1, y1))
            }
            p.stroke(lines, DialTheme.vermilion, 0.03)
        }
    }

    /// Compact haze/dust mask with dual-polarity hairline edge stroke so light-furred residents stay sharp on Widgets & Watch.
    private func drawMask(_ p: Pen, y: Double) {
        let fill = Color(hex: 0xECE8E0)
        let edge = theme.isDark ? Color(hex: 0xDAE4F4).opacity(0.75) : Color(hex: 0x1F242D).opacity(0.65)
        let strap = Color(hex: 0x98A0AE).opacity(0.75)
        p.stroke(p.line((-0.23, y + 0.03), (-0.13, y + 0.04)), strap, 0.015)
        p.stroke(p.line((0.13, y + 0.04), (0.23, y + 0.03)), strap, 0.015)
        let maskRect = Path(roundedRect: p.rect(-0.14, y - 0.01, 0.28, 0.12),
                            cornerSize: CGSize(width: size * 0.04, height: size * 0.04))
        p.fill(maskRect, fill, edge: edge)
        p.stroke(p.line((-0.09, y + 0.05), (0.09, y + 0.05)), Color(hex: 0xB8B2A6).opacity(0.7), 0.012)
    }

    func umbrella(_ p0: Pen, insideOut: Bool, hailShield: Bool = false) {
        var p = p0
        let cx = hailShield ? 0.08 : 0.18
        let base = hailShield ? -0.58 : -0.80
        let r = hailShield ? 0.66 : 0.62
        let shaft = Color(hex: theme.isDark ? 0xC8D1DC : 0x2A303B)
        let canopyA = hailShield ? Color(hex: 0x24324A) : Color(hex: 0x3D6FB6)
        let canopyB = hailShield ? Color(hex: 0x3B4F70) : Color(hex: 0x6FA8EC)
        let isFreezing = atmosphere.precipitation.phase == .freezingRain
        let isDrizzle = atmosphere.precipitation.phase == .drizzle
        // Upgraded animated rain umbrella: subtle wind tilt, gentler sway in drizzle, low brace in hail, and lightning duck (spec §2.2).
        let windTilt = insideOut ? 0.0 : (hailShield ? -0.06 : (-0.08 - min(1.0, max(0.0, windSpeed / 32.0)) * (isDrizzle ? 0.07 : 0.14)))
        let shakePhase = pose.t.truncatingRemainder(dividingBy: 12.0)
        let shake = (!insideOut && !hailShield && !mono && shakePhase > 11.2) ? sin(pose.t * 42.0) * 0.11 : 0.0
        let stormDuck = pose.flinch * 0.14
        p.ctx.translateBy(x: cx * size, y: (0.08 + stormDuck) * size)
        p.ctx.rotate(by: .radians(pose.sway * (isDrizzle ? 0.5 : 1.0) + windTilt + shake))
        p.ctx.translateBy(x: -cx * size, y: -0.08 * size)
        if insideOut {
            p.ctx.translateBy(x: cx * size, y: base * size)
            p.ctx.rotate(by: .radians(0.28))
            p.ctx.translateBy(x: -cx * size, y: -base * size)
        }
        var stick = Path()
        stick.move(to: p.pt(cx, insideOut ? base : base - r * 0.98))
        stick.addLine(to: p.pt(cx, 0.16))
        stick.addArc(center: p.pt(cx - 0.06, 0.16), radius: size * 0.06, startAngle: .zero, endAngle: .radians(.pi),
                     clockwise: false)
        p.stroke(stick, shaft, 0.035)

        if insideOut {
            var cup = Path()
            cup.move(to: p.pt(cx - r * 0.95, base - r * 0.75))
            cup.addQuadCurve(to: p.pt(cx + r * 0.95, base - r * 0.75), control: p.pt(cx, base + r * 0.30))
            for i in 0..<4 {
                let xa = cx + r * 0.95 - Double(i) / 4 * 1.9 * r, xb = cx + r * 0.95 - Double(i + 1) / 4 * 1.9 * r
                cup.addQuadCurve(to: p.pt(xb, base - r * 0.75), control: p.pt((xa + xb) / 2, base - r * 0.95))
            }
            cup.closeSubpath()
            p.fill(cup, canopyB, edge: canopyA)
            var ribs = Path()
            for i in 0...4 {
                ribs.move(to: p.pt(cx, base - r * 0.05))
                ribs.addLine(to: p.pt(cx + r * 0.95 - Double(i) / 4 * 1.9 * r, base - r * 0.75))
            }
            p.stroke(ribs, shaft, 0.015)
        } else {
            var canopy = Path()
            canopy.move(to: p.pt(cx - r, base))
            canopy.addArc(center: p.pt(cx, base), radius: size * r, startAngle: .radians(.pi), endAngle: .radians(2 * .pi),
                          clockwise: false)
            for i in 0..<4 {
                let xa = cx + r - Double(i) / 4 * 2 * r, xb = cx + r - Double(i + 1) / 4 * 2 * r
                canopy.addQuadCurve(to: p.pt(xb, base), control: p.pt((xa + xb) / 2, base - r * 0.16))
            }
            canopy.closeSubpath()
            p.fill(canopy, canopyA, outline: false)
            if !mono {
                var panels = p
                panels.ctx.clip(to: canopy)
                for i in [1, 3] {
                    var wedge = Path()
                    wedge.move(to: p.pt(cx, base))
                    wedge.addArc(center: p.pt(cx, base), radius: size * r * 1.05,
                                 startAngle: .radians(.pi + Double(i) / 4 * .pi),
                                 endAngle: .radians(.pi + Double(i + 1) / 4 * .pi), clockwise: false)
                    wedge.closeSubpath()
                    panels.fill(wedge, canopyB, outline: false)
                }
            }
            p.stroke(canopy, theme.isDark ? Color(red: 220 / 255, green: 235 / 255, blue: 1).opacity(0.55)
                                          : Color(red: 30 / 255, green: 45 / 255, blue: 70 / 255).opacity(0.55), 0.02)
            p.fill(p.circle(cx, base - r, 0.035), shaft)
            if isFreezing && !mono {
                // Thin specular icy rim highlight along the umbrella edge in freezing rain (spec §2.2a).
                p.stroke(p.arc(cx, base, r, .pi * 1.08, .pi * 1.92), Color(hex: 0xE6F6FF).opacity(0.92), 0.028)
            }
            if hailShield && !mono && !simplified {
                // Crisp white hailstones bouncing off the braced reinforced canopy (spec §2.2a).
                for (idx, hx) in [-0.30, 0.04, 0.32].enumerated() {
                    let bounce = abs(sin(pose.t * 5.8 + Double(idx) * 2.1))
                    let hy = base - r - 0.04 - bounce * 0.16
                    p.fill(p.circle(cx + hx, hy, 0.040), .white, edge: Color(hex: 0x5E7CA0))
                }
            } else if !mono && !simplified {
                // Rhythmic water-splash glints popping off the umbrella canopy in rain.
                for s in 0..<2 {
                    let sp = (pose.t * 0.85 + Double(s) * 0.52).truncatingRemainder(dividingBy: 1.0)
                    if sp < 0.34 {
                        let k = sp / 0.34
                        let sx = cx + (s == 0 ? -0.24 : 0.22)
                        let sy = base - r - 0.03 - k * 0.18
                        let splashCol = Color(hex: 0xBEE6FF).opacity(1.0 - k)
                        p.fill(p.circle(sx - k * 0.08, sy, 0.038), splashCol, outline: false)
                        p.fill(p.circle(sx + k * 0.08, sy + 0.02, 0.028), splashCol, outline: false)
                    }
                }
            }
        }
        // A mitten for the snowman, a paw/hand for everyone else.
        p.fill(p.circle(cx, 0.08, 0.06), outfit == .snowman ? DialTheme.cobalt : residentPalette(isSnow: false).light)
    }

    // MARK: Details

    func wideEyes(_ p: Pen, y: Double, dx: Double) {
        for x in [-dx, dx] {
            p.fill(p.circle(x, y, 0.058), .white, edge: Color(hex: 0x141820))
            p.fill(p.circle(x, y + 0.008, 0.026), Color(hex: 0x141820))
        }
    }

    /// Two small shoes (standing/stepping) or alternating bent swinging legs when seated (`pose.sit > 0.15`).
    func feet(_ p: Pen) {
        let shoe = theme.isDark ? Color(hex: 0x2A2F3A) : Color(hex: 0x3A3F4A)
        if !mono && pose.sit > 0.15 {
            let pants = outfit == .summer ? Color(hex: 0xC78A52) : (outfit == .offline ? Color(hex: 0x5F6670) : Color(hex: 0x2C384B))
            for (side, swing) in [(-1.0, pose.leftLegSwing), (1.0, pose.rightLegSwing)] {
                let kneeX = side * 0.13 + swing * 0.07
                let footX = kneeX + swing * 0.13
                let footY = (cradled ? 0.55 : 0.58) - abs(swing) * 0.05
                p.stroke(p.quad((side * 0.10, 0.41), (kneeX, 0.47), (footX, footY)), pants, 0.10)
                p.fill(Path(ellipseIn: p.rect(footX - 0.074, footY - 0.022, 0.148, 0.076)), shoe)
            }
            return
        }
        for (i, x) in [-0.09, 0.09].enumerated() {
            let lifted = pose.liftedFoot == i
            p.fill(Path(ellipseIn: p.rect(x - 0.075 + (lifted ? 0.04 : 0), 0.52 - (lifted ? 0.08 : 0), 0.15, 0.07)), shoe)
        }
    }

    func fan(_ p0: Pen) {
        var p = p0
        p.ctx.translateBy(x: 0.44 * size, y: -0.06 * size)
        p.ctx.rotate(by: .radians(0.35 + pose.fan))
        p.fill(p.arc(0, 0, 0.16, 1.15 * .pi, 1.85 * .pi, close: true, throughCenter: true), Color(hex: 0xE8A0A0))
        var ribs = Path()
        for i in -2...2 {
            let a = 1.5 * Double.pi + Double(i) * 0.14
            ribs.move(to: .zero)
            ribs.addLine(to: p.pt(cos(a) * 0.16, sin(a) * 0.16))
        }
        p.stroke(ribs, Color(hex: 0xB86A6A), 0.018)
    }

    func drop(_ p: Pen, _ x: Double, _ y: Double) -> Path {
        var d = Path()
        d.move(to: p.pt(x, y - 0.05))
        d.addQuadCurve(to: p.pt(x, y + 0.08), control: p.pt(x + 0.05, y + 0.03))
        d.addQuadCurve(to: p.pt(x, y - 0.05), control: p.pt(x - 0.05, y + 0.03))
        return d
    }

    func label(_ p: Pen) {
        let text = temperature.map { "\(Int($0.rounded()))°" } ?? "--°"
        let color = mono ? Color.white : theme.isDark ? Color(hex: 0xAAB6C8) : Color(hex: 0x5E6673)
        p.ctx.draw(Text(text).font(.system(size: size * 0.26, weight: .semibold).monospacedDigit()).dialColor(color),
                   at: p.pt(0, 0.88))
    }
}

/// Drawing helpers in the Keeper's local frame, units of `s`, y down.
struct Pen {
    var ctx: GraphicsContext
    let s: CGFloat
    let mono: Bool
    /// Pull toward neutral gray, 0...1 (aging weather).
    let tint: Double
    let dark: Bool
    /// Active Hour Hand artistic style for brushwork and contour assimilation (spec §2.2).
    var style: HandStyle = .observatory

    func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * s, y: y * s) }
    func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect {
        CGRect(x: x * s, y: y * s, width: w * s, height: h * s)
    }
    func circle(_ x: Double, _ y: Double, _ r: Double) -> Path { Path(ellipseIn: rect(x - r, y - r, 2 * r, 2 * r)) }
    func poly(_ pts: [(Double, Double)]) -> Path {
        var p = Path()
        p.addLines(pts.map { pt($0.0, $0.1) })
        p.closeSubpath()
        return p
    }
    func line(_ a: (Double, Double), _ b: (Double, Double)) -> Path {
        var p = Path()
        p.move(to: pt(a.0, a.1)); p.addLine(to: pt(b.0, b.1))
        return p
    }
    func line(_ pts: [(Double, Double)], _ c: Color, _ w: Double) {
        stroke(line(pts[0], pts[1]), c, w)
    }
    func quad(_ a: (Double, Double), _ ctl: (Double, Double), _ b: (Double, Double)) -> Path {
        var p = Path()
        p.move(to: pt(a.0, a.1)); p.addQuadCurve(to: pt(b.0, b.1), control: pt(ctl.0, ctl.1))
        return p
    }
    /// Canvas-style arc: angles increase clockwise on screen.
    func arc(_ x: Double, _ y: Double, _ r: Double, _ a0: Double, _ a1: Double,
             close: Bool = false, throughCenter: Bool = false) -> Path {
        var p = Path()
        if throughCenter { p.move(to: pt(x, y)) }
        p.addArc(center: pt(x, y), radius: r * s, startAngle: .radians(a0), endAngle: .radians(a1), clockwise: false)
        if close { p.closeSubpath() }
        return p
    }

    func color(_ c: Color) -> Color {
        let base = style == .inkBrush ? c.blended(with: Color(hex: dark ? 0xD8D0C0 : 0x524B42), by: 0.10) : c
        return tint > 0 ? base.blended(with: Color(hex: 0x8C96A6), by: tint) : base
    }

    private var styleStroke: (color: Color, width: CGFloat)? {
        switch style {
        case .observatory: nil
        case .inkBrush: (dark ? Color(hex: 0xEFE9DC).opacity(0.75) : Color(hex: 0x181412).opacity(0.80), s * 0.032)
        case .oilPainting: (Color(hex: 0x2E1F16).opacity(0.72), s * 0.030)
        case .artDeco: (Color(hex: 0xB99242).opacity(0.82), s * 0.026)
        case .bauhaus: (dark ? Color.white.opacity(0.92) : Color(hex: 0x121212).opacity(0.92), s * 0.032)
        }
    }

    /// Full color: style-assimilated fill (optional edge). Monochrome: black fill with a white outline.
    func fill(_ path: Path, _ c: Color, outline: Bool = true, edge: Color? = nil) {
        if mono {
            ctx.fill(path, with: .color(.black))
            if outline { ctx.stroke(path, with: .color(.white), lineWidth: s * 0.035) }
            return
        }
        ctx.fill(path, with: .color(color(c)))
        if let edge {
            let rim = styleStroke
            ctx.stroke(path, with: .color(rim?.color ?? color(edge)), lineWidth: rim?.width ?? (s * 0.025))
        } else if outline, let rim = styleStroke {
            ctx.stroke(path, with: .color(rim.color), lineWidth: rim.width * 0.8)
        }
    }

    func stroke(_ path: Path, _ c: Color, _ w: Double) {
        ctx.stroke(path, with: .color(mono ? .white : color(c)),
                   style: StrokeStyle(lineWidth: w * s, lineCap: .round, lineJoin: .round))
    }

    func ball(center: (Double, Double), radius: Double, light: Color, dark: Color, edge: Color) {
        let path = circle(center.0, center.1, radius)
        if mono { fill(path, .black); return }
        let c = pt(center.0, center.1)
        if style == .bauhaus {
            // Bauhaus uses flat primary fills without spherical gradients.
            ctx.fill(path, with: .color(color(dark)))
        } else {
            ctx.fill(path, with: .radialGradient(Gradient(colors: [color(light), color(dark)]),
                                                  center: CGPoint(x: c.x - radius * s * 0.35, y: c.y - radius * s * 0.35),
                                                  startRadius: radius * s * 0.2, endRadius: radius * s))
        }
        let rim = styleStroke
        ctx.stroke(path, with: .color(rim?.color ?? color(edge)), lineWidth: rim?.width ?? (s * 0.025))
        if style == .oilPainting {
            // Painterly impasto highlight dab on the upper-left crown.
            let rx = radius * s * 0.34, ry = radius * s * 0.18
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - radius * s * 0.28 - rx, y: c.y - radius * s * 0.28 - ry,
                                            width: rx * 2, height: ry * 2)),
                     with: .color(Color(hex: 0xFFF4E0).opacity(0.42)))
        }
    }
}
