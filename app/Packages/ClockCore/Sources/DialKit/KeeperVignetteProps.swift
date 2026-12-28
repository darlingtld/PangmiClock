import ClockCore
import SwiftUI

// MARK: Keeper Vignette Temporary Micro-Props (Variant A · spec §2.4)

extension KeeperRenderer {
    /// Dual-polarity hairline edge stroke so micro-props stay sharp on both warm-ivory porcelain and obsidian night.
    var propEdgeColor: Color {
        theme.isDark ? Color(hex: 0xDAE4F4).opacity(0.68) : Color(hex: 0x1F242D).opacity(0.42)
    }

    /// Draws the active Keeper Vignette's temporary micro-prop cleanly inside `0.75 * keeperSize`.
    /// Omitted on StandBy monochrome silhouettes, storm bracing, and simplified renders.
    func drawVignetteProps(_ p0: Pen) {
        guard !mono, !simplified, prop != .umbrellaInsideOut,
              let vignette = pose.vignette, pose.envelope > 0.08 else { return }

        var p = p0
        p.ctx.opacity *= min(1, pose.envelope * 1.35)
        let t = pose.t
        let edge = propEdgeColor

        switch vignette {
        case .warmCup:
            guard prop != .umbrella else { return }
            // Terracotta mug held with both hands at chest + 2 softly rising steam wisps.
            let mug = Path(roundedRect: p.rect(-0.11, 0.14, 0.22, 0.18),
                           cornerSize: CGSize(width: size * 0.04, height: size * 0.04))
            p.fill(mug, Color(hex: 0xC8623B), edge: edge)
            // Tiny handle on right
            p.stroke(p.arc(0.11, 0.23, 0.045, -.pi / 2, .pi / 2), Color(hex: 0xC8623B), 0.025)
            // 2 faint curved steam wisps
            let steamColor = theme.isDark ? Color(hex: 0xEBF2FF).opacity(0.65) : Color(hex: 0x788496).opacity(0.55)
            for (idx, sx) in [-0.045, 0.045].enumerated() {
                let lift = (t * 0.9 + Double(idx) * 0.5).truncatingRemainder(dividingBy: 1)
                var sc = p
                sc.ctx.opacity *= (1 - lift) * 0.85
                var w = Path()
                w.move(to: sc.pt(sx, 0.10 - lift * 0.06))
                w.addQuadCurve(to: sc.pt(sx, -0.06 - lift * 0.14),
                               control: sc.pt(sx + (idx == 0 ? 0.05 : -0.05), 0.02 - lift * 0.11))
                sc.stroke(w, steamColor, 0.024)
            }

        case .snowball:
            // Miniature crisp snowball tossing gently in a parabolic arc above his right hand.
            let arc = abs(sin(t * 5.2))
            let bx = 0.34, by = 0.06 - arc * 0.36
            let ballEdge = theme.isDark ? Color(hex: 0xC8DCF8).opacity(0.8) : Color(hex: 0x647DA0).opacity(0.65)
            p.fill(p.circle(bx, by, 0.09), .white, edge: ballEdge)

        case .spyglass:
            guard prop != .umbrella else { return }
            // Compact brass observatory spyglass sweeping slowly near eye level.
            var sc = p
            sc.ctx.translateBy(x: 0.18 * size, y: -0.18 * size)
            sc.ctx.rotate(by: .radians(-0.22 + 0.16 * sin(t * 1.8)))
            let tube = Path(roundedRect: sc.rect(-0.04, -0.045, 0.34, 0.09),
                            cornerSize: CGSize(width: size * 0.03, height: size * 0.03))
            sc.fill(tube, DialTheme.gold, edge: edge)
            sc.fill(Path(sc.rect(0.24, -0.06, 0.08, 0.12)), Color(hex: 0xE8C97E), edge: edge)

        case .popsicle:
            guard prop != .umbrella else { return }
            // Refreshing two-tone miniature popsicle bobbing gently by right hand.
            var pc = p
            pc.ctx.translateBy(x: 0.30 * size, y: (0.04 + 0.04 * sin(t * 4.0)) * size)
            pc.ctx.rotate(by: .radians(-0.24))
            pc.stroke(pc.line((0, 0.08), (0, 0.20)), Color(hex: 0xD7B07A), 0.036)
            let body = Path(roundedRect: pc.rect(-0.065, -0.10, 0.13, 0.18),
                            cornerSize: CGSize(width: size * 0.05, height: size * 0.05))
            pc.fill(body, Color(hex: 0xF06B6B), edge: edge)
            pc.fill(Path(pc.rect(-0.058, 0.01, 0.116, 0.06)), Color(hex: 0xFFE4A3), outline: false)

        case .rainPlay:
            guard prop == .umbrella else { return }
            // 2 tiny cobalt raindrops falling & bouncing off his extended free left hand.
            for k in 0..<2 {
                let drop = (t * 1.5 + Double(k) * 0.5).truncatingRemainder(dividingBy: 1)
                let dx = -0.36 - Double(k) * 0.09
                let dy = -0.24 + drop * 0.40
                var dc = p
                dc.ctx.opacity *= sin(.pi * drop)
                dc.fill(dc.circle(dx, dy, 0.034), DialTheme.cobalt, outline: false)
            }

        case .doze, .boredSleep:
            // 2 gently rising "z"/"Z" sleep bubbles beside the resident's head.
            let zColor = theme.isDark ? Color(hex: 0xD5F3FF).opacity(0.85) : Color(hex: 0x414E62).opacity(0.75)
            for k in 0..<2 {
                let age = (t * 0.45 + Double(k) * 0.5).truncatingRemainder(dividingBy: 1)
                var zc = p
                zc.ctx.opacity *= sin(.pi * age) * 0.92
                let pt = zc.pt(0.26 + age * 0.18 + Double(k) * 0.05, -0.26 - age * 0.42)
                let glyph = (vignette == .boredSleep && age > 0.55) ? "Z" : "z"
                zc.ctx.draw(
                    Text(glyph).font(.system(size: max(7, size * (0.14 + age * 0.10)), weight: .bold))
                        .foregroundStyle(zColor),
                    at: pt
                )
            }

        case .sing:
            // 3 ascending fading musical notes drifting up-right while singing happily (spec §2.2).
            let noteColor = theme.isDark ? Color(hex: 0xF5D27B) : Color(hex: 0xB57B1C)
            for k in 0..<3 {
                let age = (t * 0.55 + Double(k) * 0.33).truncatingRemainder(dividingBy: 1)
                var nc = p
                nc.ctx.opacity *= sin(.pi * age) * 0.92
                let pt = nc.pt(0.32 + 0.14 * sin(age * 5.0 + Double(k)), -0.32 - age * 0.56)
                nc.ctx.draw(
                    Text(k.isMultiple(of: 2) ? "♪" : "♫")
                        .font(.system(size: max(8, size * (0.20 + Double(k) * 0.04)), weight: .bold))
                        .foregroundStyle(noteColor),
                    at: pt
                )
            }

        case .readBook:
            guard prop != .umbrella else { return }
            // Miniature open hardcover book held at chest with cream pages and periodic turning page.
            let cover = Path(roundedRect: p.rect(-0.22, 0.12, 0.44, 0.24),
                             cornerSize: CGSize(width: size * 0.03, height: size * 0.03))
            p.fill(cover, Color(hex: 0xC95A42), edge: edge)
            p.fill(Path(p.rect(-0.19, 0.14, 0.18, 0.19)), Color(hex: 0xFAF5EA), outline: false)
            p.fill(Path(p.rect(0.01, 0.14, 0.18, 0.19)), Color(hex: 0xFAF5EA), outline: false)
            p.stroke(p.line((0, 0.14), (0, 0.33)), Color(hex: 0xB8A992), 0.015)
            let flip = sin(t * 2.2)
            if flip > 0.40 {
                let w = 0.14 * (flip - 0.40)
                p.fill(Path(p.rect(-0.02, 0.14, w, 0.19)), Color(hex: 0xFFFDF7), outline: false)
            }

        case .sitSwing, .stretch, .dance, .peer, .peekBehind, .stargaze, .hatTip:
            break
        }
    }
}
