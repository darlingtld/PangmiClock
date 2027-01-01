import ClockCore
import Foundation
import SwiftUI

// MARK: Per-form hour & minute hand painters (spec §2.1a)

extension LivingHandPainter {
    func drawForm(_ ctx: inout GraphicsContext, kind: HandPainter.Kind, deg: Double, len: CGFloat, hw: CGFloat) {
        switch form {
        case .marchingCrowd: drawMarchingCrowd(&ctx, kind: kind, deg: deg, len: len, hw: hw)
        case .livingBranch:  drawLivingBranch(&ctx, kind: kind, deg: deg, len: len, hw: hw)
        case .windLeaves:    drawWindLeaves(&ctx, kind: kind, deg: deg, len: len, hw: hw)
        case .starStream:    drawStarStream(&ctx, kind: kind, deg: deg, len: len, hw: hw)
        case .koiStream:     drawKoiStream(&ctx, kind: kind, deg: deg, len: len, hw: hw)
        case .pangmiParade:  drawPangmiParade(&ctx, kind: kind, deg: deg, len: len, hw: hw)
        case .brassExpress:  drawBrassExpress(&ctx, kind: kind, deg: deg, len: len, hw: hw)
        }
    }

    // MARK: 1. Marching Crowd (行旅人潮)

    private func drawMarchingCrowd(_ ctx: inout GraphicsContext, kind: HandPainter.Kind, deg: Double, len: CGFloat, hw: CGFloat) {
        let mono = base.mono
        let spine = mono ? Color.white : base.spine
        let dark = base.theme.isDark

        // Continuous dashed footpath from pinion (0.06R) to tip (len).
        var road = Path()
        road.move(to: worldPoint(r: 0.06, deg: deg))
        road.addLine(to: worldPoint(r: len, deg: deg))
        strokeReadingLine(&ctx, road, width: mono ? R * 0.006 : R * 0.007,
                          color: mono ? .white : spine.opacity(0.90),
                          dash: [u * 0.30, u * 0.20])

        let n = count(kind == .hour ? 5 : 7)
        let v = kind == .hour ? 0.025 : 0.05
        let faceLeft = isLeftHalf(deg)
        let coats: [Color] = dark
            ? [Color(hex: 0xD8E0EB), Color(hex: 0xB8C7DC), Color(hex: 0xE6CF9E), Color(hex: 0xC9B4D4)]
            : [Color(hex: 0x263449), Color(hex: 0x3E4E66), Color(hex: 0x5C4332), Color(hex: 0x2F4C46)]
        let ink = mono ? Color.white : (dark ? Color(hex: 0xF2EEE6) : Color(hex: 0x1D2430))

        for i in 0..<n {
            let d = drift(i, of: n, v: v, len: len)
            guard d.alpha > 0.02 else { continue }
            let lat = CGFloat((Companions.rand(i, 71) - 0.5) * 0.55) * hw * R
            let pt = worldPoint(r: d.r, deg: deg, lateral: lat)
            let phase = 2.0 * .pi * (t * 1.8 + Double(i) * 0.37)
            let swing = sin(phase)
            let bob = -abs(swing) * Double(u) * 0.08
            let coat = mono ? Color.white : coats[i % coats.count]

            var wc = ctx
            wc.opacity *= d.alpha
            wc.translateBy(x: pt.x, y: pt.y + CGFloat(bob))
            if faceLeft { wc.scaleBy(x: -1, y: 1) }

            // Striding legs
            var legs = Path()
            let legLen = u * 0.34
            let stride = CGFloat(swing) * u * 0.20
            legs.move(to: CGPoint(x: 0, y: 0))
            legs.addLine(to: CGPoint(x: stride, y: legLen))
            legs.move(to: CGPoint(x: 0, y: 0))
            legs.addLine(to: CGPoint(x: -stride, y: legLen))
            wc.stroke(legs, with: .color(ink), style: StrokeStyle(lineWidth: max(1, u * 0.09), lineCap: .round))

            // Torso / cloak (u * 0.5)
            let bodyRect = CGRect(x: -u * 0.16, y: -u * 0.48, width: u * 0.32, height: u * 0.50)
            wc.fill(Path(roundedRect: bodyRect, cornerRadius: u * 0.12), with: .color(coat))

            // Spine-colored scarf trailing back
            if !mono {
                var scarf = Path()
                scarf.move(to: CGPoint(x: u * 0.10, y: -u * 0.42))
                scarf.addLine(to: CGPoint(x: -u * 0.26, y: -u * 0.36 + CGFloat(swing) * u * 0.05))
                wc.stroke(scarf, with: .color(spine), style: StrokeStyle(lineWidth: max(1, u * 0.09), lineCap: .round))
            }

            // Head circle (u * 0.16 radius)
            let headR = u * 0.16
            let headY = -u * 0.62
            wc.fill(Path(ellipseIn: CGRect(x: -headR, y: headY - headR, width: headR * 2, height: headR * 2)),
                    with: .color(mono ? .white : Color(hex: 0xF0D2B8)))

            // Weather adaptations: rain/storm mini umbrella, snow cap, frost hat, heat fan, night lantern (spec §2.1a).
            if !mono && (weatherCategory == .rain || weatherCategory == .storm) {
                var umb = Path()
                umb.addArc(center: CGPoint(x: 0, y: headY - headR * 1.25), radius: headR * 1.9,
                           startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                umb.closeSubpath()
                wc.fill(umb, with: .color(weatherCategory == .storm ? DialTheme.vermilion : DialTheme.cobalt))
            } else if !mono && (base.frost > 0.3 || weatherCategory == .snow) {
                var hat = Path()
                hat.addArc(center: CGPoint(x: 0, y: headY - headR * 0.15), radius: headR * 1.15,
                           startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
                hat.closeSubpath()
                wc.fill(hat, with: .color(.white))
            }
            if !mono && base.heat > 0.5 {
                var fan = Path()
                let fx = u * 0.22, fy = -u * 0.34
                fan.move(to: CGPoint(x: fx, y: fy))
                fan.addArc(center: CGPoint(x: fx, y: fy), radius: u * 0.22,
                           startAngle: .degrees(-65 + swing * 20), endAngle: .degrees(15 + swing * 20), clockwise: false)
                fan.closeSubpath()
                wc.fill(fan, with: .color(Color(hex: 0xF4E2B8)))
            }
            if night {
                let lx = u * 0.26, ly = -u * 0.26
                var stick = Path()
                stick.move(to: CGPoint(x: u * 0.08, y: -u * 0.32))
                stick.addLine(to: CGPoint(x: lx, y: ly - u * 0.08))
                wc.stroke(stick, with: .color(ink), lineWidth: max(0.7, u * 0.04))
                drawGlow(&wc, at: CGPoint(x: lx, y: ly + u * 0.04), radius: u * 0.11, color: spine)
            }
        }

        // Tip marker: leader carrying a pennant flag whose flag sits at `len`.
        let tipPt = worldPoint(r: len, deg: deg)
        let leaderPt = worldPoint(r: len - 0.045, deg: deg)
        var lc = ctx
        lc.translateBy(x: leaderPt.x, y: leaderPt.y)
        if faceLeft { lc.scaleBy(x: -1, y: 1) }
        lc.fill(Path(roundedRect: CGRect(x: -u * 0.17, y: -u * 0.50, width: u * 0.34, height: u * 0.54),
                     cornerRadius: u * 0.12), with: .color(mono ? .white : (dark ? Color(hex: 0xEFE8DC) : Color(hex: 0x1F2D42))))
        lc.fill(Path(ellipseIn: CGRect(x: -u * 0.16, y: -u * 0.80, width: u * 0.32, height: u * 0.32)),
                with: .color(mono ? .white : Color(hex: 0xF0D2B8)))

        // Flag pole from leader to exact tip at `len` + pennant centered at `len`.
        var pole = Path()
        pole.move(to: CGPoint(x: leaderPt.x, y: leaderPt.y - u * 0.22))
        pole.addLine(to: tipPt)
        ctx.stroke(pole, with: .color(mono ? .white : DialTheme.gold),
                   style: StrokeStyle(lineWidth: max(1.1, R * 0.006), lineCap: .round))

        var pennant = Path()
        let dirX: CGFloat = faceLeft ? -1 : 1
        let flap = CGFloat(sin(t * 5.0)) * u * 0.08
        pennant.move(to: tipPt)
        pennant.addLine(to: CGPoint(x: tipPt.x - dirX * u * 0.55, y: tipPt.y - u * 0.26 + flap))
        pennant.addLine(to: CGPoint(x: tipPt.x - dirX * u * 0.48, y: tipPt.y + u * 0.22 + flap))
        pennant.closeSubpath()
        ctx.fill(pennant, with: .color(spine))
        if !mono {
            ctx.fill(Path(ellipseIn: CGRect(x: tipPt.x - R * 0.011, y: tipPt.y - R * 0.011,
                                            width: R * 0.022, height: R * 0.022)),
                     with: .color(DialTheme.gold))
        }
    }

    // MARK: 2. Living Branch (四时枝桠)

    private func drawLivingBranch(_ ctx: inout GraphicsContext, kind: HandPainter.Kind, deg: Double, len: CGFloat, hw: CGFloat) {
        let mono = base.mono
        let dark = base.theme.isDark
        let bark = mono ? Color.white : (dark ? Color(hex: 0xC9B39A) : Color(hex: 0x5A3F2C))
        let spine = mono ? Color.white : base.spine
        let seedKind = kind == .hour ? 1 : 2
        let wobbleSign: CGFloat = Companions.rand(seedKind, 70) < 0.5 ? -1 : 1
        let wobble = wobbleSign * hw * 0.35 * R

        // Build tapered bough along rotated hand frame (pinion at 0, tip at -len*R).
        var rc = ctx
        rc.translateBy(x: C.x, y: C.y)
        rc.rotate(by: .degrees(deg))

        let p0 = CGPoint(x: 0, y: -0.06 * R)
        let pMid = CGPoint(x: wobble, y: -len * 0.45 * R)
        let pEnd = CGPoint(x: 0, y: -len * R)

        func boughPt(_ s: CGFloat) -> CGPoint {
            let mt = 1 - s
            return CGPoint(
                x: mt * mt * p0.x + 2 * mt * s * pMid.x + s * s * pEnd.x,
                y: mt * mt * p0.y + 2 * mt * s * pMid.y + s * s * pEnd.y
            )
        }

        // Tapered bark polygon from hw*0.9 at base to hw*0.25 at tip.
        let steps = 16
        var leftEdge: [CGPoint] = []
        var rightEdge: [CGPoint] = []
        for k in 0...steps {
            let s = CGFloat(k) / CGFloat(steps)
            let pt = boughPt(s)
            let halfW = (hw * 0.45 * (1 - s) + hw * 0.125 * s) * R
            leftEdge.append(CGPoint(x: pt.x - halfW, y: pt.y))
            rightEdge.append(CGPoint(x: pt.x + halfW, y: pt.y))
        }
        var bough = Path()
        bough.addLines(leftEdge + rightEdge.reversed())
        bough.closeSubpath()
        rc.fill(bough, with: .color(bark))

        // Snow pads on top of the bough when snowing.
        if !mono && base.category == .snow {
            for k in [3, 7, 11] {
                let s = CGFloat(k) / CGFloat(steps)
                let pt = boughPt(s)
                rc.fill(Path(ellipseIn: CGRect(x: pt.x - u * 0.28, y: pt.y - u * 0.14,
                                               width: u * 0.56, height: u * 0.24)),
                        with: .color(.white.opacity(0.92)))
            }
        }

        // Thermal Spine ribbon tied at 0.30 len.
        if !mono {
            let ribPt = boughPt(0.28)
            let sway = CGFloat(sin(t * 2.4)) * u * 0.12
            var knot = Path()
            knot.addRoundedRect(in: CGRect(x: ribPt.x - hw * 0.34 * R, y: ribPt.y - u * 0.10,
                                           width: hw * 0.68 * R, height: u * 0.20),
                                cornerSize: CGSize(width: u * 0.08, height: u * 0.08))
            rc.fill(knot, with: .color(spine))
            var tail1 = Path(), tail2 = Path()
            tail1.move(to: ribPt)
            tail1.addQuadCurve(to: CGPoint(x: ribPt.x + u * 0.45 + sway, y: ribPt.y + u * 0.48),
                               control: CGPoint(x: ribPt.x + u * 0.35, y: ribPt.y + u * 0.16))
            tail2.move(to: ribPt)
            tail2.addQuadCurve(to: CGPoint(x: ribPt.x + u * 0.22 + sway * 0.7, y: ribPt.y + u * 0.56),
                               control: CGPoint(x: ribPt.x + u * 0.14, y: ribPt.y + u * 0.24))
            rc.stroke(tail1, with: .color(spine), style: StrokeStyle(lineWidth: max(1.2, u * 0.11), lineCap: .round))
            rc.stroke(tail2, with: .color(spine.opacity(0.85)), style: StrokeStyle(lineWidth: max(1.0, u * 0.09), lineCap: .round))
        }

        // 3 alternating twigs at 0.35 / 0.55 / 0.72 len.
        let twigFracs: [CGFloat] = [0.35, 0.55, 0.72]
        let swayAmpDeg = 4.0 + min(wind, 32.0) / 32.0 * 14.0
        var blossomAnchors: [(pt: CGPoint, idx: Int)] = []

        for (ti, frac) in twigFracs.enumerated() {
            let side: CGFloat = ti % 2 == 0 ? -1 : 1
            let basePt = boughPt(frac)
            let twigLen = hw * (1.05 - CGFloat(ti) * 0.15) * R
            let swayRad = sin(t * 2.2 + Double(ti) * 1.4) * swayAmpDeg * .pi / 180.0
            let tipX = basePt.x + side * twigLen * CGFloat(cos(swayRad))
            let tipY = basePt.y - twigLen * 0.55 + twigLen * CGFloat(sin(swayRad)) * 0.4
            var twig = Path()
            twig.move(to: basePt)
            twig.addQuadCurve(to: CGPoint(x: tipX, y: tipY),
                              control: CGPoint(x: (basePt.x + tipX) * 0.5, y: basePt.y - twigLen * 0.18))
            rc.stroke(twig, with: .color(bark), style: StrokeStyle(lineWidth: max(1.0, hw * 0.16 * R), lineCap: .round))

            // Convert local twig points to world space for upright blossoms/leaves.
            let a = deg * .pi / 180.0
            let ca = CGFloat(cos(a)), sa = CGFloat(sin(a))
            func toWorld(_ p: CGPoint) -> CGPoint {
                CGPoint(x: C.x + p.x * ca - p.y * sa, y: C.y + p.x * sa + p.y * ca)
            }
            blossomAnchors.append((toWorld(CGPoint(x: tipX, y: tipY)), ti * 2))
            blossomAnchors.append((toWorld(CGPoint(x: (basePt.x + tipX) * 0.55, y: (basePt.y + tipY) * 0.55)), ti * 2 + 1))
        }
        // Add 2 more leaves along upper bough (total 8, scaled on compact widgets).
        do {
            let a = deg * .pi / 180.0
            let ca = CGFloat(cos(a)), sa = CGFloat(sin(a))
            func toWorld(_ p: CGPoint) -> CGPoint {
                CGPoint(x: C.x + p.x * ca - p.y * sa, y: C.y + p.x * sa + p.y * ca)
            }
            blossomAnchors.append((toWorld(boughPt(0.84)), 6))
            blossomAnchors.append((toWorld(boughPt(0.46)), 7))
        }

        let leafCount = count(blossomAnchors.count)
        for item in blossomAnchors.prefix(leafCount) {
            let col = mono ? Color.white : SeasonPalette.leaf(season, item.idx)
            let swayDeg = sin(t * 2.5 + Double(item.idx) * 0.9) * swayAmpDeg
            var lc = ctx
            lc.translateBy(x: item.pt.x, y: item.pt.y)
            lc.rotate(by: .degrees(swayDeg))
            if season == .spring {
                // 5-petal sakura blossom (upright)
                for p in 0..<5 {
                    let pa = Double(p) * 2.0 * .pi / 5.0
                    let pr = u * 0.16
                    let cx = cos(pa) * Double(u * 0.15)
                    let cy = sin(pa) * Double(u * 0.15)
                    lc.fill(Path(ellipseIn: CGRect(x: cx - pr, y: cy - pr, width: pr * 2, height: pr * 2)), with: .color(col))
                }
                if !mono {
                    lc.fill(Path(ellipseIn: CGRect(x: -u * 0.07, y: -u * 0.07, width: u * 0.14, height: u * 0.14)),
                            with: .color(Color(hex: 0xE6A64C)))
                }
            } else {
                // Oval leaf with midrib
                let lr = u * 0.34
                var leaf = Path()
                leaf.move(to: CGPoint(x: 0, y: lr * 0.5))
                leaf.addQuadCurve(to: CGPoint(x: 0, y: -lr * 0.7), control: CGPoint(x: lr * 0.65, y: -lr * 0.1))
                leaf.addQuadCurve(to: CGPoint(x: 0, y: lr * 0.5), control: CGPoint(x: -lr * 0.65, y: -lr * 0.1))
                lc.fill(leaf, with: .color(col))
                if !mono && SeasonPalette.hasSnowEdge(season, item.idx) {
                    lc.stroke(leaf, with: .color(.white.opacity(0.85)), lineWidth: max(0.8, u * 0.05))
                }
            }
        }

        // Tip marker: seasonal bud or flower centered at `len` (radius u * 0.30).
        let tipPt = worldPoint(r: len, deg: deg)
        let budR = u * 0.30
        if mono {
            ctx.fill(Path(ellipseIn: CGRect(x: tipPt.x - budR, y: tipPt.y - budR, width: budR * 2, height: budR * 2)),
                     with: .color(.white))
        } else {
            let budCol = season == .winter ? Color(hex: 0xC8323C) : SeasonPalette.leaf(season, 0)
            for p in 0..<5 {
                let pa = Double(p) * 2.0 * .pi / 5.0
                let pr = budR * 0.55
                let px = tipPt.x + CGFloat(cos(pa)) * budR * 0.52
                let py = tipPt.y + CGFloat(sin(pa)) * budR * 0.52
                ctx.fill(Path(ellipseIn: CGRect(x: px - pr, y: py - pr, width: pr * 2, height: pr * 2)),
                         with: .color(budCol))
            }
            ctx.fill(Path(ellipseIn: CGRect(x: tipPt.x - budR * 0.34, y: tipPt.y - budR * 0.34,
                                            width: budR * 0.68, height: budR * 0.68)),
                     with: .color(spine))
        }
    }

    // MARK: 3. Wind-Blown Leaves (风卷落叶)

    private func drawWindLeaves(_ ctx: inout GraphicsContext, kind: HandPainter.Kind, deg: Double, len: CGFloat, hw: CGFloat) {
        let mono = base.mono
        let spine = mono ? Color.white : base.spine

        // Rotated along-axis frame: +x points outward from pinion to tip, -y is skyward.
        var ac = ctx
        ac.translateBy(x: C.x, y: C.y)
        ac.rotate(by: .degrees(deg - 90.0))
        if isLeftHalf(deg) { ac.scaleBy(x: 1, y: -1) }

        // Continuous airflow spiral reading line from 0.06R to len.
        var spiral = Path()
        let steps = 32
        for k in 0...steps {
            let s = Double(k) / Double(steps)
            let x = (0.06 + CGFloat(s) * (len - 0.06)) * R
            let amp = hw * 0.42 * R * CGFloat(1.0 - s * 0.55) * CGFloat(sin(s * .pi))
            let y = sin(2.0 * .pi * (s * 2.2 - t * 0.6)) * Double(amp)
            let pt = CGPoint(x: x, y: CGFloat(y))
            if k == 0 { spiral.move(to: pt) } else { spiral.addLine(to: pt) }
        }
        strokeReadingLine(&ac, spiral, width: R * 0.006, color: mono ? .white : spine.opacity(isPalePlate ? 0.85 : 0.55))

        // Drifting spinning leaves.
        let n = count(kind == .hour ? 9 : 12)
        let v = kind == .hour ? 0.04 : 0.08
        for i in 0..<n {
            let d = drift(i, of: n, v: v, len: len)
            guard d.alpha > 0.02 else { continue }
            let lat = hw * R * CGFloat(sin(2.0 * .pi * (d.u * 2.2 + t * 0.6 + Double(i) * 0.3))) * CGFloat(1.0 - d.u * 0.5)
            let sz = u * CGFloat(0.62 + Companions.rand(i, 74) * 0.25)
            let spinDeg = t * 90.0 + Double(i) * 40.0
            let dusty = atmosphere.airQuality.dustTier == .heavy
            let col: Color = if mono {
                .white
            } else if dusty {
                i % 2 == 0 ? Color(hex: 0xC69A56) : Color(hex: 0xA87C3C)
            } else {
                SeasonPalette.leaf(season, i)
            }

            var lc = ac
            lc.opacity *= d.alpha
            lc.translateBy(x: d.r * R, y: lat)
            lc.rotate(by: .degrees(spinDeg))
            var leaf = Path()
            leaf.move(to: CGPoint(x: -sz * 0.5, y: 0))
            leaf.addQuadCurve(to: CGPoint(x: sz * 0.5, y: 0), control: CGPoint(x: 0, y: -sz * 0.42))
            leaf.addQuadCurve(to: CGPoint(x: -sz * 0.5, y: 0), control: CGPoint(x: 0, y: sz * 0.42))
            lc.fill(leaf, with: .color(col))
            if !mono {
                if isPalePlate {
                    lc.stroke(leaf, with: .color(Color(hex: 0x3D2E28).opacity(0.55)), lineWidth: max(0.8, sz * 0.06))
                }
                var vein = Path()
                vein.move(to: CGPoint(x: -sz * 0.42, y: 0))
                vein.addLine(to: CGPoint(x: sz * 0.40, y: 0))
                lc.stroke(vein, with: .color((isPalePlate ? Color(hex: 0x3D2E28) : Color.white).opacity(0.40)),
                          lineWidth: max(0.6, sz * 0.05))
                if SeasonPalette.hasSnowEdge(season, i) || weatherCategory == .snow {
                    lc.stroke(leaf, with: .color(.white.opacity(0.85)), lineWidth: max(0.7, sz * 0.06))
                }
            }
        }

        // Lead leaf tip marker centered at `len` pointing outward (+x), size u * 1.0.
        let leadSz = u * 1.05
        var lead = Path()
        let tx = len * R
        lead.move(to: CGPoint(x: tx - leadSz * 0.52, y: 0))
        lead.addQuadCurve(to: CGPoint(x: tx + leadSz * 0.48, y: 0), control: CGPoint(x: tx, y: -leadSz * 0.40))
        lead.addQuadCurve(to: CGPoint(x: tx - leadSz * 0.52, y: 0), control: CGPoint(x: tx, y: leadSz * 0.40))
        ac.fill(lead, with: .color(mono ? .white : spine))
        if !mono {
            ac.stroke(lead, with: .color(isPalePlate ? Color(hex: 0x3D2E28).opacity(0.65) : Color.white.opacity(0.55)),
                      lineWidth: max(0.9, R * 0.0045))
        }
    }

    // MARK: 4. Star Stream (星河连珠)

    private func drawStarStream(_ ctx: inout GraphicsContext, kind: HandPainter.Kind, deg: Double, len: CGFloat, hw: CGFloat) {
        let mono = base.mono
        let spine = mono ? Color.white : base.spine

        let n = count(kind == .hour ? 6 : 8)
        var pts: [CGPoint] = [worldPoint(r: 0.06, deg: deg)]
        for i in 0..<n {
            let f = 0.20 + 0.72 * (Double(i) / Double(max(1, n - 1)))
            let side: CGFloat = i % 2 == 0 ? -1 : 1
            let mag = CGFloat(0.22 + 0.18 * Companions.rand(i, 78))
            let lat = side * hw * mag * R
            pts.append(worldPoint(r: len * CGFloat(f), deg: deg, lateral: lat))
        }
        let tipPt = worldPoint(r: len, deg: deg)
        pts.append(tipPt)

        // Constellation polyline thread from pinion through stars to tip.
        var thread = Path()
        thread.addLines(pts)
        strokeReadingLine(&ctx, thread, width: mono ? R * 0.006 : R * 0.006,
                          color: mono ? .white : spine.opacity(0.88))

        // Twinkling constellation stars.
        for i in 0..<n {
            let pt = pts[i + 1]
            let twinkle = 0.8 + 0.4 * sin(t * 2.4 + Double(i))
            let sr = u * CGFloat(0.22 + 0.08 * Companions.rand(i, 79)) * CGFloat(twinkle)
            let sPath = starPath(at: pt, outerR: sr)
            if mono {
                ctx.fill(sPath, with: .color(.white))
            } else if isPalePlate {
                ctx.fill(sPath, with: .color(Color(hex: 0xF4D282)))
                ctx.stroke(sPath, with: .color(Color(hex: 0x6B5021)), lineWidth: max(0.8, sr * 0.16))
            } else {
                drawGlow(&ctx, at: pt, radius: sr * 0.55, color: Color(hex: 0xF4D282))
                ctx.fill(sPath, with: .color(Color(hex: 0xFFF7D6)))
            }
        }

        // 6 stardust motes drifting outward at v = 0.06 (hour half).
        let moteN = count(6)
        let v = kind == .hour ? 0.03 : 0.06
        for i in 0..<moteN {
            let d = drift(i, of: moteN, v: v, len: len)
            guard d.alpha > 0.02 else { continue }
            let lat = CGFloat((Companions.rand(i, 80) - 0.5) * 1.1) * hw * R
            let mp = worldPoint(r: d.r, deg: deg, lateral: lat)
            var mc = ctx
            mc.opacity *= d.alpha
            drawGlow(&mc, at: mp, radius: max(1.2, u * 0.09), color: spine)
        }

        // Tip marker: bright 5-point star centered at `len` (radius R * 0.045).
        let tipStar = starPath(at: tipPt, outerR: R * 0.045, rotation: t * 0.3)
        if mono {
            ctx.fill(tipStar, with: .color(.white))
        } else if isPalePlate {
            ctx.fill(tipStar, with: .color(Color(hex: 0xF4D282)))
            ctx.stroke(tipStar, with: .color(Color(hex: 0x6B5021)), lineWidth: max(1.0, R * 0.005))
        } else {
            drawGlow(&ctx, at: tipPt, radius: R * 0.032, color: spine)
            ctx.fill(tipStar, with: .color(Color(hex: 0xFFF8DC)))
        }
    }

    // MARK: 5. Koi & Swallows (鱼群飞鸟)

    private func drawKoiStream(_ ctx: inout GraphicsContext, kind: HandPainter.Kind, deg: Double, len: CGFloat, hw: CGFloat) {
        let mono = base.mono
        let spine = mono ? Color.white : base.spine
        let koiMode = wet || night

        var ac = ctx
        ac.translateBy(x: C.x, y: C.y)
        ac.rotate(by: .degrees(deg - 90.0))
        if isLeftHalf(deg) { ac.scaleBy(x: 1, y: -1) }

        // Sinuous water ribbon reading line (0.06R to len, opacity 0.6).
        var ribbon = Path()
        let steps = 28
        for k in 0...steps {
            let s = Double(k) / Double(steps)
            let x = (0.06 + CGFloat(s) * (len - 0.06)) * R
            let y = sin(s * 3.0 * .pi - t * 2.0) * Double(hw * 0.25 * R) * sin(s * .pi)
            let pt = CGPoint(x: x, y: CGFloat(y))
            if k == 0 { ribbon.move(to: pt) } else { ribbon.addLine(to: pt) }
        }
        strokeReadingLine(&ac, ribbon, width: R * 0.008, color: mono ? .white : spine.opacity(isPalePlate ? 0.78 : 0.60))

        if koiMode {
            let n = count(kind == .hour ? 3 : 4)
            let v = kind == .hour ? 0.02 : 0.04
            for i in 0..<n {
                let d = drift(i, of: n, v: v, len: len)
                guard d.alpha > 0.02 else { continue }
                let lat = CGFloat((Companions.rand(i, 82) - 0.5) * 0.9) * hw * R
                let wag = sin(t * 6.0 + Double(i) * 1.4)
                var kc = ac
                kc.opacity *= d.alpha
                kc.translateBy(x: d.r * R, y: lat)
                drawKoi(&kc, sz: u * 0.94, wag: wag, vermilion: i % 2 == 0)
            }
            // Ripple rings at tip + lead koi head at `len`.
            let tx = len * R
            if !mono {
                for k in 0..<2 {
                    let phase = (t * 0.7 + Double(k) * 0.5).truncatingRemainder(dividingBy: 1.0)
                    let rr = u * CGFloat(0.28 + phase * 0.55)
                    ac.stroke(Path(ellipseIn: CGRect(x: tx - rr, y: -rr, width: rr * 2, height: rr * 2)),
                              with: .color(spine.opacity(0.60 * (1.0 - phase))), lineWidth: max(0.8, R * 0.004))
                }
            }
            var lead = ac
            lead.translateBy(x: tx - u * 0.28, y: 0)
            drawKoi(&lead, sz: u * 1.08, wag: sin(t * 6.0), vermilion: true)
        } else {
            let n = count(kind == .hour ? 4 : 5)
            let v = kind == .hour ? 0.03 : 0.06
            for i in 0..<n {
                let d = drift(i, of: n, v: v, len: len)
                guard d.alpha > 0.02 else { continue }
                let lat = CGFloat((Companions.rand(i, 83) - 0.5) * 0.95) * hw * R
                let flap = sin(t * 8.0 + Double(i) * 1.1)
                var sc = ac
                sc.opacity *= d.alpha
                sc.translateBy(x: d.r * R, y: lat)
                drawSwallow(&sc, sz: u * 0.72, flap: flap, accent: spine)
            }
            // Lead swallow at `len`.
            var lead = ac
            lead.translateBy(x: len * R, y: 0)
            drawSwallow(&lead, sz: u * 0.90, flap: sin(t * 8.0), accent: spine)
        }
    }

    private func drawKoi(_ c: inout GraphicsContext, sz: CGFloat, wag: Double, vermilion: Bool) {
        let mono = base.mono
        let bodyCol = mono ? Color.white : (vermilion ? Color(hex: 0xD9482B) : Color(hex: 0xF5EFE3))
        let spotCol = mono ? Color.white : (vermilion ? Color(hex: 0xF8F2E7) : Color(hex: 0xD9482B))
        let wagY = CGFloat(wag) * sz * 0.22

        // Fish body pointing toward +x
        var body = Path()
        body.move(to: CGPoint(x: sz * 0.52, y: 0))
        body.addQuadCurve(to: CGPoint(x: -sz * 0.36, y: wagY * 0.35), control: CGPoint(x: sz * 0.12, y: -sz * 0.28))
        body.addQuadCurve(to: CGPoint(x: sz * 0.52, y: 0), control: CGPoint(x: sz * 0.12, y: sz * 0.28))
        c.fill(body, with: .color(bodyCol))

        // Tail fin
        var tail = Path()
        tail.move(to: CGPoint(x: -sz * 0.30, y: wagY * 0.35))
        tail.addLine(to: CGPoint(x: -sz * 0.66, y: wagY - sz * 0.24))
        tail.addLine(to: CGPoint(x: -sz * 0.52, y: wagY))
        tail.addLine(to: CGPoint(x: -sz * 0.66, y: wagY + sz * 0.24))
        tail.closeSubpath()
        c.fill(tail, with: .color(bodyCol.opacity(0.88)))

        if !mono {
            if isPalePlate {
                c.stroke(body, with: .color(Color(hex: 0x2B2520).opacity(0.42)), lineWidth: max(0.7, sz * 0.045))
            }
            c.fill(Path(ellipseIn: CGRect(x: -sz * 0.04, y: -sz * 0.13, width: sz * 0.28, height: sz * 0.22)),
                   with: .color(spotCol))
            c.fill(Path(ellipseIn: CGRect(x: sz * 0.32, y: -sz * 0.08, width: sz * 0.07, height: sz * 0.07)),
                   with: .color(Color(hex: 0x1A1E26)))
        }
    }

    private func drawSwallow(_ c: inout GraphicsContext, sz: CGFloat, flap: Double, accent: Color) {
        let mono = base.mono
        let wingCol = mono ? Color.white : (base.theme.isDark ? Color(hex: 0xCBD8EC) : Color(hex: 0x223047))
        let wingSpan = sz * CGFloat(0.56 + 0.18 * flap)
        let sweep = sz * CGFloat(0.18 * flap)

        // Chevron wings + forked tail pointing toward +x
        var bird = Path()
        bird.move(to: CGPoint(x: sz * 0.42, y: 0))
        bird.addQuadCurve(to: CGPoint(x: -sz * 0.18, y: -wingSpan), control: CGPoint(x: sz * 0.16, y: -wingSpan * 0.55 - sweep))
        bird.addQuadCurve(to: CGPoint(x: -sz * 0.10, y: -sz * 0.08), control: CGPoint(x: -sz * 0.02, y: -wingSpan * 0.35))
        bird.addLine(to: CGPoint(x: -sz * 0.55, y: -sz * 0.18))
        bird.addLine(to: CGPoint(x: -sz * 0.30, y: 0))
        bird.addLine(to: CGPoint(x: -sz * 0.55, y: sz * 0.18))
        bird.addLine(to: CGPoint(x: -sz * 0.10, y: sz * 0.08))
        bird.addQuadCurve(to: CGPoint(x: -sz * 0.18, y: wingSpan), control: CGPoint(x: -sz * 0.02, y: wingSpan * 0.35))
        bird.addQuadCurve(to: CGPoint(x: sz * 0.42, y: 0), control: CGPoint(x: sz * 0.16, y: wingSpan * 0.55 + sweep))
        bird.closeSubpath()
        c.fill(bird, with: .color(wingCol))

        if !mono {
            c.fill(Path(ellipseIn: CGRect(x: sz * 0.08, y: -sz * 0.07, width: sz * 0.22, height: sz * 0.14)),
                   with: .color(accent))
        }
    }

    // MARK: 6. Pangmi Cat Parade (胖咪猫步)

    private func drawPangmiParade(_ ctx: inout GraphicsContext, kind: HandPainter.Kind, deg: Double, len: CGFloat, hw: CGFloat) {
        let mono = base.mono
        let spine = mono ? Color.white : base.spine
        let dark = base.theme.isDark

        // Wavy yarn strand reading line (±hw*0.25, R*0.008) from 0.06R to len.
        var yarn = Path()
        let steps = 28
        for k in 0...steps {
            let s = Double(k) / Double(steps)
            let r = 0.06 + CGFloat(s) * (len - 0.06)
            let lat = sin(s * 4.0 * .pi) * Double(hw * 0.25 * R) * sin(s * .pi)
            let pt = worldPoint(r: r, deg: deg, lateral: CGFloat(lat))
            if k == 0 { yarn.move(to: pt) } else { yarn.addLine(to: pt) }
        }
        strokeReadingLine(&ctx, yarn, width: mono ? R * 0.006 : R * 0.008, color: mono ? .white : spine)

        let n = count(kind == .hour ? 2 : 3)
        let v = kind == .hour ? 0.015 : 0.03
        let faceLeft = isLeftHalf(deg)
        let furColors: [Color] = [Color(hex: 0xE69A4C), Color(hex: 0xF3ECE1), Color(hex: 0x5A616E)]

        // Paw-print dots between the cats.
        for i in 0..<(n * 2) {
            let d = drift(i, of: n * 2, v: v, len: len)
            guard d.alpha > 0.08, i % 2 == 1 else { continue }
            let pt = worldPoint(r: d.r, deg: deg)
            let pr = max(1.2, u * 0.08)
            var pc = ctx
            pc.opacity *= d.alpha * 0.7
            pc.fill(Path(ellipseIn: CGRect(x: pt.x - pr, y: pt.y - pr, width: pr * 2, height: pr * 2)),
                    with: .color(mono ? .white : (dark ? Color(hex: 0xE6D8C5) : Color(hex: 0x5C4636))))
        }

        // Plump walking cats (upright, round body u*0.45, ears, tail curl).
        for i in 0..<n {
            let d = drift(i, of: n, v: v, len: len)
            guard d.alpha > 0.02 else { continue }
            let pt = worldPoint(r: d.r, deg: deg)
            let step = sin(2.0 * .pi * (t * 1.4 + Double(i) * 0.43))
            let fur = mono ? Color.white : furColors[i % furColors.count]
            let edge = mono ? Color.white : Color(hex: 0x26201C).opacity(0.65)

            var cc = ctx
            cc.opacity *= d.alpha
            cc.translateBy(x: pt.x, y: pt.y - CGFloat(abs(step)) * u * 0.05)
            if faceLeft { cc.scaleBy(x: -1, y: 1) }

            // Curled tail
            var tail = Path()
            tail.move(to: CGPoint(x: -u * 0.34, y: -u * 0.08))
            tail.addCurve(to: CGPoint(x: -u * 0.56, y: -u * 0.46 + CGFloat(step) * u * 0.08),
                          control1: CGPoint(x: -u * 0.62, y: -u * 0.05),
                          control2: CGPoint(x: -u * 0.66, y: -u * 0.36))
            cc.stroke(tail, with: .color(fur), style: StrokeStyle(lineWidth: max(1.4, u * 0.13), lineCap: .round))

            // Little stepping paws
            let pSwing = CGFloat(step) * u * 0.10
            for px in [-u * 0.22 + pSwing, -u * 0.05 - pSwing, u * 0.14 + pSwing, u * 0.28 - pSwing] {
                cc.fill(Path(ellipseIn: CGRect(x: px - u * 0.06, y: u * 0.12, width: u * 0.12, height: u * 0.15)),
                        with: .color(fur))
            }

            // Plump round body (u * 0.45 height)
            let body = Path(ellipseIn: CGRect(x: -u * 0.40, y: -u * 0.28, width: u * 0.78, height: u * 0.46))
            cc.fill(body, with: .color(fur))
            if !mono { cc.stroke(body, with: .color(edge), lineWidth: max(0.7, u * 0.03)) }

            // Head & pointed ears
            let headR = u * 0.24
            let hx = u * 0.32, hy = -u * 0.22
            var ears = Path()
            ears.addLines([CGPoint(x: hx - headR * 0.75, y: hy - headR * 0.4),
                           CGPoint(x: hx - headR * 0.55, y: hy - headR * 1.35),
                           CGPoint(x: hx - headR * 0.05, y: hy - headR * 0.7)])
            ears.addLines([CGPoint(x: hx + headR * 0.05, y: hy - headR * 0.7),
                           CGPoint(x: hx + headR * 0.55, y: hy - headR * 1.35),
                           CGPoint(x: hx + headR * 0.75, y: hy - headR * 0.4)])
            cc.fill(ears, with: .color(fur))
            cc.fill(Path(ellipseIn: CGRect(x: hx - headR, y: hy - headR, width: headR * 2, height: headR * 2)),
                    with: .color(fur))

            if !mono {
                // Collar in spine color + bright eyes
                var collar = Path()
                collar.move(to: CGPoint(x: hx - headR * 0.65, y: hy + headR * 0.65))
                collar.addLine(to: CGPoint(x: hx + headR * 0.35, y: hy + headR * 0.78))
                cc.stroke(collar, with: .color(spine), style: StrokeStyle(lineWidth: max(1.1, u * 0.08), lineCap: .round))
                let er = u * 0.042
                cc.fill(Path(ellipseIn: CGRect(x: hx + headR * 0.18 - er, y: hy - headR * 0.15 - er, width: er * 2, height: er * 2)),
                        with: .color(Color(hex: 0x1A1817)))
            }
        }

        // Tip marker: small brass bell centered at `len`.
        let tipPt = worldPoint(r: len, deg: deg)
        let bellR = u * 0.32
        let bell = Path(ellipseIn: CGRect(x: tipPt.x - bellR, y: tipPt.y - bellR, width: bellR * 2, height: bellR * 2))
        ctx.fill(bell, with: .color(mono ? .white : DialTheme.gold))
        if !mono {
            ctx.stroke(bell, with: .color(Color(hex: 0x6B5021)), lineWidth: max(0.9, R * 0.004))
            var slit = Path()
            slit.move(to: CGPoint(x: tipPt.x - bellR * 0.55, y: tipPt.y + bellR * 0.25))
            slit.addLine(to: CGPoint(x: tipPt.x + bellR * 0.55, y: tipPt.y + bellR * 0.25))
            ctx.stroke(slit, with: .color(Color(hex: 0x4A3512)), lineWidth: max(0.9, u * 0.06))
        }
    }

    // MARK: 7. Brass Express (铜轨列车)

    private func drawBrassExpress(_ ctx: inout GraphicsContext, kind: HandPainter.Kind, deg: Double, len: CGFloat, hw: CGFloat) {
        let mono = base.mono
        let spine = mono ? Color.white : base.spine
        let dark = base.theme.isDark
        let railCol = mono ? Color.white : (dark ? Color(hex: 0xD6B56A) : Color(hex: 0x7A5E29))
        let sleeperCol = mono ? Color.white : (dark ? Color(hex: 0x8F7249) : Color(hex: 0x5A4326))

        // Along-axis rotated frame: +x points outward to tip, -y is skyward (roofs on -y side).
        var ac = ctx
        ac.translateBy(x: C.x, y: C.y)
        ac.rotate(by: .degrees(deg - 90.0))
        if isLeftHalf(deg) { ac.scaleBy(x: 1, y: -1) }

        let railY = hw * 0.35 * R
        let xStart = 0.06 * R
        let xEnd = len * R

        // Sleepers every u * 0.35
        var sleepers = Path()
        var sx = xStart
        while sx <= xEnd {
            sleepers.move(to: CGPoint(x: sx, y: -railY * 1.25))
            sleepers.addLine(to: CGPoint(x: sx, y: railY * 1.25))
            sx += max(2, u * 0.35)
        }
        ac.stroke(sleepers, with: .color(sleeperCol.opacity(mono ? 0.8 : 0.75)), lineWidth: max(1.0, R * 0.005))

        // Twin rails from 0.06R to len
        var rails = Path()
        for ry in [-railY, railY] {
            rails.move(to: CGPoint(x: xStart, y: ry))
            rails.addLine(to: CGPoint(x: xEnd, y: ry))
        }
        ac.stroke(rails, with: .color(railCol), style: StrokeStyle(lineWidth: mono ? R * 0.006 : R * 0.007, lineCap: .round))

        // Locomotive fixed with its front at `len`, followed by 4 / 3 cars behind it.
        let carCount = count(kind == .hour ? 3 : 4)
        let locoLen = u * 1.15
        let carLen = u * 0.82
        let gap = u * 0.14
        let carH = hw * 0.95 * R
        let brassBody = mono ? Color.white : Color(hex: 0x3A2E24)
        let brassTrim = mono ? Color.white : Color(hex: 0xE2BF6B)

        // Trailing cars
        var cursorX = xEnd - locoLen - gap
        for i in 0..<carCount {
            let x0 = cursorX - carLen
            guard x0 > xStart + u * 0.15 else { break }
            let bounce = CGFloat(sin(t * 5.0 + Double(i) * 1.2)) * u * 0.03
            let rect = CGRect(x: x0, y: -carH * 0.82 + bounce, width: carLen, height: carH * 0.88)

            // Coupler
            var coupler = Path()
            coupler.move(to: CGPoint(x: cursorX, y: -carH * 0.25 + bounce))
            coupler.addLine(to: CGPoint(x: cursorX + gap, y: -carH * 0.25))
            ac.stroke(coupler, with: .color(brassTrim), lineWidth: max(1.0, R * 0.005))

            // Car body + spine-color roof
            ac.fill(Path(roundedRect: rect, cornerRadius: u * 0.09), with: .color(brassBody))
            if !mono {
                let roof = CGRect(x: x0 - u * 0.03, y: rect.minY - u * 0.09, width: carLen + u * 0.06, height: u * 0.16)
                ac.fill(Path(roundedRect: roof, cornerRadius: u * 0.06), with: .color(spine))
                ac.stroke(Path(roundedRect: rect, cornerRadius: u * 0.09), with: .color(brassTrim), lineWidth: max(0.7, R * 0.003))

                // Windows (lit at night with pale-plate rule)
                for wIdx in 0..<3 {
                    let wx = x0 + carLen * (0.18 + CGFloat(wIdx) * 0.30)
                    let wy = rect.minY + rect.height * 0.34
                    let wRect = CGRect(x: wx, y: wy, width: carLen * 0.18, height: rect.height * 0.34)
                    if night {
                        ac.fill(Path(wRect), with: .color(isPalePlate ? Color(hex: 0xF4D282) : Color(hex: 0xFFF3C4)))
                        if isPalePlate {
                            ac.stroke(Path(wRect), with: .color(Color(hex: 0x6B5021)), lineWidth: 0.6)
                        }
                    } else {
                        ac.fill(Path(wRect), with: .color(Color(hex: 0x8BA6C4).opacity(0.65)))
                    }
                }
            }

            // Turning wheels along bottom rail
            drawWheel(&ac, at: CGPoint(x: x0 + carLen * 0.24, y: rect.maxY + u * 0.05), r: u * 0.14, angleDeg: t * 360.0)
            drawWheel(&ac, at: CGPoint(x: x0 + carLen * 0.76, y: rect.maxY + u * 0.05), r: u * 0.14, angleDeg: t * 360.0)

            cursorX = x0 - gap
        }

        // Locomotive with front nose at `xEnd` (exact `len`).
        let locoBounce = CGFloat(sin(t * 5.0)) * u * 0.025
        let lx0 = xEnd - locoLen
        let boilerRect = CGRect(x: lx0, y: -carH * 0.85 + locoBounce, width: locoLen * 0.94, height: carH * 0.90)
        ac.fill(Path(roundedRect: boilerRect, cornerRadius: u * 0.12), with: .color(brassBody))
        // Cab at rear of locomotive
        let cabRect = CGRect(x: lx0, y: -carH * 1.12 + locoBounce, width: locoLen * 0.38, height: carH * 0.55)
        ac.fill(Path(roundedRect: cabRect, cornerRadius: u * 0.06), with: .color(mono ? .white : spine))
        // Chimney near front of boiler
        let chimX = lx0 + locoLen * 0.74
        let chimY = boilerRect.minY
        ac.fill(Path(CGRect(x: chimX - u * 0.08, y: chimY - u * 0.26, width: u * 0.16, height: u * 0.28)),
                with: .color(brassTrim))

        if !mono {
            // Spine boiler band
            ac.fill(Path(CGRect(x: lx0 + locoLen * 0.48, y: boilerRect.minY, width: locoLen * 0.14, height: boilerRect.height)),
                    with: .color(spine))
            ac.stroke(Path(roundedRect: boilerRect, cornerRadius: u * 0.12), with: .color(brassTrim), lineWidth: max(0.8, R * 0.004))

            // Smoke rings drifting backward from chimney at v = 0.25
            for sIdx in 0..<4 {
                let raw = (Double(sIdx) / 4.0 + t * 0.25).truncatingRemainder(dividingBy: 1.0)
                let p = raw < 0 ? raw + 1.0 : raw
                let sx = chimX - CGFloat(p) * locoLen * 1.6
                let sy = chimY - u * 0.30 - CGFloat(p) * u * 0.55
                let sr = u * CGFloat(0.10 + p * 0.22)
                ac.stroke(Path(ellipseIn: CGRect(x: sx - sr, y: sy - sr, width: sr * 2, height: sr * 2)),
                          with: .color((dark ? Color.white : Color(hex: 0x6E7887)).opacity((1.0 - p) * 0.55)),
                          lineWidth: max(0.8, u * 0.05))
            }
        }

        drawWheel(&ac, at: CGPoint(x: lx0 + locoLen * 0.24, y: boilerRect.maxY + u * 0.06), r: u * 0.18, angleDeg: t * 360.0)
        drawWheel(&ac, at: CGPoint(x: lx0 + locoLen * 0.68, y: boilerRect.maxY + u * 0.06), r: u * 0.16, angleDeg: t * 360.0)

        // Tip marker: locomotive lamp centered at exact `xEnd` (`len`).
        drawGlow(&ac, at: CGPoint(x: xEnd, y: -carH * 0.38 + locoBounce), radius: u * 0.18)
    }

    private func drawWheel(_ c: inout GraphicsContext, at pt: CGPoint, r: CGFloat, angleDeg: Double) {
        let rim = Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2))
        if base.mono {
            c.fill(rim, with: .color(.white))
            return
        }
        c.fill(rim, with: .color(Color(hex: 0x26201A)))
        c.stroke(rim, with: .color(Color(hex: 0xE2BF6B)), lineWidth: max(0.9, r * 0.24))
        let a = angleDeg * .pi / 180.0
        var spoke = Path()
        spoke.move(to: CGPoint(x: pt.x - r * 0.8 * CGFloat(cos(a)), y: pt.y - r * 0.8 * CGFloat(sin(a))))
        spoke.addLine(to: CGPoint(x: pt.x + r * 0.8 * CGFloat(cos(a)), y: pt.y + r * 0.8 * CGFloat(sin(a))))
        c.stroke(spoke, with: .color(Color(hex: 0xE2BF6B)), lineWidth: max(0.6, r * 0.16))
    }
}
