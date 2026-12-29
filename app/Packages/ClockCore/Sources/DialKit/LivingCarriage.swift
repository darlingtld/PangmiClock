import ClockCore
import SwiftUI

// MARK: Living Hand Keeper Seats (spec §2.1a, §2.2)

extension KeeperCarriage {
    /// Gravity-leveled rear seat body and back for each Living Hand form.
    func drawLivingRear(_ form: LivingHand, in ctx: inout GraphicsContext,
                        anchor: CGPoint, size: CGFloat, swingRad: Double, hop: Double) {
        let rOuter = size * (compact ? 0.50 : 0.58)
        let seatY = size * 0.06
        var c = ctx
        c.translateBy(x: anchor.x, y: anchor.y)
        c.rotate(by: .radians(swingRad))

        switch form {
        case .marchingCrowd:
            // Red lacquer palanquin (0xB2342B) with two carry poles.
            let lacquer = Color(hex: 0xB2342B)
            let darkRed = Color(hex: 0x6E1E18)
            let gold = DialTheme.gold
            // Two carry poles extending out past the sides
            var poles = Path()
            poles.addRoundedRect(in: CGRect(x: -rOuter * 1.45, y: seatY - size * 0.02,
                                            width: rOuter * 2.90, height: size * 0.085),
                                 cornerSize: CGSize(width: size * 0.03, height: size * 0.03))
            poles.addRoundedRect(in: CGRect(x: -rOuter * 1.38, y: seatY + size * 0.10,
                                            width: rOuter * 2.76, height: size * 0.065),
                                 cornerSize: CGSize(width: size * 0.025, height: size * 0.025))
            c.fill(poles, with: .color(Color(hex: 0x8F6338)))
            c.stroke(poles, with: .color(Color(hex: 0x4E3219)), lineWidth: max(0.7, size * 0.02))
            // Palanquin seat back and side panels
            let box = CGRect(x: -rOuter * 0.90, y: -size * 0.34, width: rOuter * 1.80, height: size * 0.58)
            c.fill(Path(roundedRect: box, cornerRadius: size * 0.08), with: .color(lacquer))
            c.stroke(Path(roundedRect: box, cornerRadius: size * 0.08), with: .color(gold), lineWidth: max(0.9, size * 0.032))
            // Cushioned seat floor
            c.fill(Path(ellipseIn: CGRect(x: -rOuter * 0.78, y: seatY - size * 0.10,
                                          width: rOuter * 1.56, height: size * 0.32)),
                   with: .color(darkRed))

        case .livingBranch:
            // Woven twig bird's nest
            let barkDark = theme.isDark ? Color(hex: 0x7A5E44) : Color(hex: 0x4B3423)
            let barkMid = theme.isDark ? Color(hex: 0xB3987C) : Color(hex: 0x7A583B)
            let barkLight = theme.isDark ? Color(hex: 0xD8C3AA) : Color(hex: 0xA67D56)
            // Bowl interior
            c.fill(Path(ellipseIn: CGRect(x: -rOuter * 0.96, y: seatY - size * 0.22,
                                          width: rOuter * 1.92, height: size * 0.54)),
                   with: .color(barkDark))
            // Woven arcs
            for k in 0..<5 {
                let offset = CGFloat(k - 2) * size * 0.045
                var twig = Path()
                twig.move(to: CGPoint(x: -rOuter * (1.02 - CGFloat(k) * 0.03), y: seatY - size * 0.14 + offset))
                twig.addQuadCurve(to: CGPoint(x: rOuter * (1.02 - CGFloat(k) * 0.03), y: seatY - size * 0.12 - offset),
                                  control: CGPoint(x: 0, y: seatY + size * 0.34 + offset * 0.4))
                c.stroke(twig, with: .color(k % 2 == 0 ? barkMid : barkLight),
                         style: StrokeStyle(lineWidth: size * 0.055, lineCap: .round))
            }

        case .windLeaves:
            // Curled big-leaf cup
            let leafA = theme.isDark ? Color(hex: 0x6AA36B) : Color(hex: 0x4E854F)
            let leafB = theme.isDark ? Color(hex: 0x9AD08B) : Color(hex: 0x7BB06B)
            var cup = Path()
            cup.move(to: CGPoint(x: -rOuter * 1.12, y: -size * 0.18))
            cup.addQuadCurve(to: CGPoint(x: 0, y: -size * 0.38), control: CGPoint(x: -rOuter * 0.65, y: -size * 0.42))
            cup.addQuadCurve(to: CGPoint(x: rOuter * 1.12, y: -size * 0.14), control: CGPoint(x: rOuter * 0.65, y: -size * 0.40))
            cup.addCurve(to: CGPoint(x: -rOuter * 1.12, y: -size * 0.18),
                         control1: CGPoint(x: rOuter * 0.90, y: seatY + size * 0.36),
                         control2: CGPoint(x: -rOuter * 0.90, y: seatY + size * 0.36))
            c.fill(cup, with: .linearGradient(Gradient(colors: [leafA, leafB]),
                                              startPoint: CGPoint(x: 0, y: -size * 0.38),
                                              endPoint: CGPoint(x: 0, y: seatY + size * 0.30)))
            c.stroke(cup, with: .color(Color(hex: 0x2F5430)), lineWidth: max(0.8, size * 0.028))

        case .starStream:
            // Nebula cloud disc ring
            let disc = Path(ellipseIn: CGRect(x: -rOuter * 0.98, y: -size * 0.14 - rOuter * 0.94,
                                              width: rOuter * 1.96, height: rOuter * 1.88))
            c.fill(disc, with: .radialGradient(
                Gradient(colors: [spine.opacity(0.45), Color(hex: 0x1A284A).opacity(0.88), Color(hex: 0x0E162B).opacity(0.92)]),
                center: CGPoint(x: 0, y: -size * 0.14), startRadius: size * 0.08, endRadius: rOuter))
            c.stroke(disc, with: .color(DialTheme.gold), lineWidth: size * 0.042)
            // Outer tilted orbit ring behind
            var orbit = Path()
            orbit.addArc(center: CGPoint(x: 0, y: seatY + size * 0.02), radius: rOuter * 1.06,
                         startAngle: .degrees(185), endAngle: .degrees(355), clockwise: false)
            c.stroke(orbit, with: .color(Color(hex: 0xF4D282).opacity(0.75)),
                     style: StrokeStyle(lineWidth: size * 0.028, lineCap: .round))

        case .koiStream:
            // Lotus-leaf boat
            let lotus = Color(hex: 0x4E8E5A)
            let lotusDark = Color(hex: 0x2B5936)
            var boat = Path()
            boat.move(to: CGPoint(x: -rOuter * 1.15, y: -size * 0.06))
            boat.addQuadCurve(to: CGPoint(x: 0, y: -size * 0.24), control: CGPoint(x: -rOuter * 0.55, y: -size * 0.26))
            boat.addQuadCurve(to: CGPoint(x: rOuter * 1.15, y: -size * 0.06), control: CGPoint(x: rOuter * 0.55, y: -size * 0.26))
            boat.addCurve(to: CGPoint(x: -rOuter * 1.15, y: -size * 0.06),
                          control1: CGPoint(x: rOuter * 0.85, y: seatY + size * 0.34),
                          control2: CGPoint(x: -rOuter * 0.85, y: seatY + size * 0.34))
            c.fill(boat, with: .color(lotus))
            c.stroke(boat, with: .color(lotusDark), lineWidth: max(0.9, size * 0.032))
            // Radial leaf ribs
            var ribs = Path()
            for k in -2...2 {
                ribs.move(to: CGPoint(x: 0, y: seatY + size * 0.14))
                ribs.addLine(to: CGPoint(x: CGFloat(k) * rOuter * 0.36, y: -size * 0.12))
            }
            c.stroke(ribs, with: .color(Color(hex: 0x9AD2A0).opacity(0.55)), lineWidth: max(0.6, size * 0.018))

        case .pangmiParade:
            // Woven yarn basket
            let wicker = Color(hex: 0xD9B583)
            let wickerDark = Color(hex: 0x8C6639)
            let basket = Path(ellipseIn: CGRect(x: -rOuter * 0.96, y: seatY - size * 0.22,
                                                width: rOuter * 1.92, height: size * 0.56))
            c.fill(basket, with: .color(wicker))
            c.stroke(basket, with: .color(wickerDark), lineWidth: max(1.0, size * 0.04))
            // Soft cushion inside
            c.fill(Path(ellipseIn: CGRect(x: -rOuter * 0.78, y: seatY - size * 0.14,
                                          width: rOuter * 1.56, height: size * 0.34)),
                   with: .color(spine.opacity(0.65)))

        case .brassExpress:
            // Open observation car with brass railings
            let wood = Color(hex: 0x3D2D21)
            let brass = Color(hex: 0xE6C674)
            let brassDark = Color(hex: 0x7A5C22)
            // Back railing bar & vertical posts
            let railTop = -size * 0.26
            var backRail = Path()
            backRail.move(to: CGPoint(x: -rOuter * 0.92, y: railTop))
            backRail.addLine(to: CGPoint(x: rOuter * 0.92, y: railTop))
            for k in -3...3 {
                let x = CGFloat(k) * rOuter * 0.29
                backRail.move(to: CGPoint(x: x, y: railTop))
                backRail.addLine(to: CGPoint(x: x, y: seatY + size * 0.10))
            }
            c.stroke(backRail, with: .color(brass), style: StrokeStyle(lineWidth: max(1.0, size * 0.036), lineCap: .round))
            // Floor deck
            let deck = CGRect(x: -rOuter * 0.98, y: seatY - size * 0.02, width: rOuter * 1.96, height: size * 0.26)
            c.fill(Path(roundedRect: deck, cornerRadius: size * 0.05), with: .color(wood))
            c.stroke(Path(roundedRect: deck, cornerRadius: size * 0.05), with: .color(brassDark), lineWidth: max(0.8, size * 0.026))
        }
    }

    /// Gravity-leveled front lip overlapping the lower 15–20% of the Keeper's shoes/hem.
    func drawLivingFront(_ form: LivingHand, in ctx: inout GraphicsContext,
                         anchor: CGPoint, size: CGFloat, swingRad: Double) {
        let rOuter = size * (compact ? 0.50 : 0.58)
        let lipY = size * 0.08
        var c = ctx
        c.translateBy(x: anchor.x, y: anchor.y)
        c.rotate(by: .radians(swingRad))

        switch form {
        case .marchingCrowd:
            // Sculpted red lacquer palanquin front sill with gold trim
            let bar = CGRect(x: -rOuter * 0.90, y: lipY - size * 0.04, width: rOuter * 1.80, height: size * 0.15)
            c.fill(Path(roundedRect: bar, cornerRadius: size * 0.04), with: .color(Color(hex: 0xB2342B)))
            c.stroke(Path(roundedRect: bar, cornerRadius: size * 0.04), with: .color(DialTheme.gold),
                     lineWidth: max(0.9, size * 0.03))

        case .livingBranch:
            // Overlapping woven twig front rim
            let barkA = theme.isDark ? Color(hex: 0xB3987C) : Color(hex: 0x6E4E33)
            let barkB = theme.isDark ? Color(hex: 0xDFC9AE) : Color(hex: 0x9C724A)
            for k in 0..<2 {
                var lip = Path()
                let dy = CGFloat(k) * size * 0.045
                lip.move(to: CGPoint(x: -rOuter * 0.94, y: lipY - size * 0.03 + dy))
                lip.addQuadCurve(to: CGPoint(x: rOuter * 0.94, y: lipY - size * 0.03 + dy),
                                 control: CGPoint(x: 0, y: lipY + size * 0.17 + dy))
                c.stroke(lip, with: .color(k == 0 ? barkA : barkB),
                         style: StrokeStyle(lineWidth: size * 0.075, lineCap: .round))
            }

        case .windLeaves:
            // Curled big-leaf front lip
            var lip = Path()
            lip.move(to: CGPoint(x: -rOuter * 0.92, y: lipY - size * 0.04))
            lip.addQuadCurve(to: CGPoint(x: rOuter * 0.92, y: lipY - size * 0.04),
                             control: CGPoint(x: 0, y: lipY + size * 0.19))
            c.stroke(lip, with: .color(theme.isDark ? Color(hex: 0x89C47E) : Color(hex: 0x5B9456)),
                     style: StrokeStyle(lineWidth: size * 0.10, lineCap: .round))
            c.stroke(lip, with: .color(Color(hex: 0x2F5430)),
                     style: StrokeStyle(lineWidth: max(0.7, size * 0.022), lineCap: .round))

        case .starStream:
            // Celestial golden front arc with tiny star pips
            var arc = Path()
            arc.move(to: CGPoint(x: -rOuter * 0.94, y: lipY - size * 0.04))
            arc.addQuadCurve(to: CGPoint(x: rOuter * 0.94, y: lipY - size * 0.04),
                             control: CGPoint(x: 0, y: lipY + size * 0.18))
            c.stroke(arc, with: .color(DialTheme.gold), style: StrokeStyle(lineWidth: size * 0.072, lineCap: .round))
            for ox: CGFloat in [-0.45, 0, 0.45] {
                let pr = size * 0.036
                let py = lipY + size * (ox == 0 ? 0.068 : 0.042)
                c.fill(Path(ellipseIn: CGRect(x: ox * rOuter - pr, y: py - pr, width: pr * 2, height: pr * 2)),
                       with: .color(Color(hex: 0xFFF5D1)))
            }

        case .koiStream:
            // Lotus-leaf boat curled prow lip
            var prow = Path()
            prow.move(to: CGPoint(x: -rOuter * 0.98, y: lipY - size * 0.04))
            prow.addQuadCurve(to: CGPoint(x: rOuter * 0.98, y: lipY - size * 0.04),
                              control: CGPoint(x: 0, y: lipY + size * 0.20))
            c.stroke(prow, with: .color(Color(hex: 0x5CA369)), style: StrokeStyle(lineWidth: size * 0.095, lineCap: .round))
            c.stroke(prow, with: .color(Color(hex: 0x2B5936)), style: StrokeStyle(lineWidth: max(0.7, size * 0.022), lineCap: .round))

        case .pangmiParade:
            // Braided yarn basket rim with spine ribbon knot
            var rim = Path()
            rim.move(to: CGPoint(x: -rOuter * 0.92, y: lipY - size * 0.02))
            rim.addQuadCurve(to: CGPoint(x: rOuter * 0.92, y: lipY - size * 0.02),
                             control: CGPoint(x: 0, y: lipY + size * 0.17))
            c.stroke(rim, with: .color(Color(hex: 0xC89C65)), style: StrokeStyle(lineWidth: size * 0.105, lineCap: .round))
            c.stroke(rim, with: .color(Color(hex: 0x7A562C)),
                     style: StrokeStyle(lineWidth: size * 0.032, lineCap: .round, dash: [size * 0.08, size * 0.06]))
            // Spine bow knot centered on front lip
            c.fill(Path(ellipseIn: CGRect(x: -size * 0.06, y: lipY + size * 0.025,
                                          width: size * 0.12, height: size * 0.085)),
                   with: .color(spine))

        case .brassExpress:
            // Brass observation car front handrail with vertical balusters
            let brass = Color(hex: 0xE6C674)
            let darkBrass = Color(hex: 0x6E501A)
            let barRect = CGRect(x: -rOuter * 0.94, y: lipY - size * 0.05, width: rOuter * 1.88, height: size * 0.065)
            c.fill(Path(roundedRect: barRect, cornerRadius: size * 0.02), with: .color(brass))
            c.stroke(Path(roundedRect: barRect, cornerRadius: size * 0.02), with: .color(darkBrass), lineWidth: max(0.6, size * 0.018))
            var balusters = Path()
            for k in -2...2 {
                let x = CGFloat(k) * rOuter * 0.36
                balusters.move(to: CGPoint(x: x, y: lipY + size * 0.01))
                balusters.addLine(to: CGPoint(x: x, y: lipY + size * 0.13))
            }
            c.stroke(balusters, with: .color(brass), style: StrokeStyle(lineWidth: max(0.9, size * 0.028), lineCap: .round))
        }
    }
}
