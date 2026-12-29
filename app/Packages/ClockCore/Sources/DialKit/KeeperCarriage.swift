import ClockCore
import SwiftUI

/// Variant A (Tourbillon Gimbal & Style-Native Ring) **Keeper Carriage** (spec §2.2).
///
/// Welds the Temperature Keeper physically into the Hour Hand at `0.38R` (`0.34R` compact) using:
/// 1. `drawRear` — blade-aligned structural joinery + gravity-leveled style-native cradle + surface-clipped contact shadow.
/// 2. `drawFront` — sculpted front lip overlapping lower `15%..20%` of shoes/hem + cast lower temperature plaque.
/// Drawn together on the Hour Hand layer (beneath the solid Minute Hand) with continuous frost/heat finish.
struct KeeperCarriage {
    let style: HandStyle
    let theme: DialTheme
    let spine: Color
    let mono: Bool
    let compact: Bool
    let frost: Double
    let heat: Double
    var form: LivingHand? = nil
    /// Watch Dial locks a dark rounded pill backing with hairline gold edge for 40mm day-plate contrast (spec §8a.1).
    var isWatch: Bool = false

    /// Gravity-leveled damped pendulum angle in radians (spec §2.2, ticket 040).
    /// - Live steady ticking: calm ±0.8° breathing sway.
    /// - Bezel Time-Scrubbing: damped pendulum tilt up to ±14°, settling over 0.65 s on release.
    /// - Direct Keeper tap: rapidly damped ±4° oscillation.
    /// - `.still`, `.snapshot`, and StandBy `mono`: strictly `0`.
    static func pendulumAngle(for frame: DialFrame, pose: KeeperPose, mono: Bool) -> Double {
        guard !mono, frame.motion == .live else { return 0 }
        let t = frame.ambientPhase
        // Calm ±0.8° horological breathing sway (0.014 rad ≈ 0.80°).
        let calm = 0.014 * sin(t * 1.7)
        // Damped scrub pendulum capped at ±14° (0.2443 rad).
        let scrubMax = 14.0 * .pi / 180.0
        let scrubSwing: Double
        if frame.scrubPulse > 0.001 {
            let phase = frame.bezelRotation * .pi / 180.0
            let wave = sin(phase * 1.8) * 0.72 + cos(phase * 0.9) * 0.28
            scrubSwing = wave * scrubMax * frame.scrubPulse
        } else {
            scrubSwing = 0
        }
        // Direct tap rebound: ±4° (0.0698 rad) rapidly damped oscillation.
        let tapSwing: Double
        if pose.tapBounce > 0.001 {
            let decay = pose.tapBounce
            tapSwing = (4.0 * .pi / 180.0) * sin((1.0 - decay) * .pi * 3.0) * decay
        } else {
            tapSwing = 0
        }
        return max(-scrubMax, min(scrubMax, calm + scrubSwing + tapSwing))
    }

    /// Crisp 2%–3% downward seat dip during a direct Keeper tap rebound (in Keeper size units).
    static func tapDip(pose: KeeperPose, mono: Bool) -> Double {
        guard !mono, pose.tapBounce > 0.001 else { return 0 }
        return 0.028 * sin(pose.tapBounce * .pi * 2.0) * pose.tapBounce
    }

    // MARK: Style Palette

    private struct Palette {
        let rimA: Color
        let rimB: Color
        let fill: Color
        let inner: Color
        let accent: Color
        let plaqueBg: Color
        let plaqueFg: Color
        let plaqueEdge: Color
    }

    private var palette: Palette {
        if mono {
            return Palette(rimA: .white, rimB: .white, fill: .black, inner: .black,
                           accent: .white, plaqueBg: .black, plaqueFg: .white, plaqueEdge: .white)
        }
        switch style {
        case .observatory:
            return Palette(
                rimA: theme.isDark ? Color(hex: 0xDDE5F0) : Color(hex: 0x2E4C73),
                rimB: theme.isDark ? Color(hex: 0x8E9DB3) : Color(hex: 0x162842),
                fill: theme.isDark ? Color(hex: 0x141C2C).opacity(0.88) : Color(hex: 0xF4EFE6).opacity(0.84),
                inner: theme.isDark ? Color(hex: 0x8298BA).opacity(0.38) : Color(hex: 0x264266).opacity(0.24),
                accent: theme.lume > 0.2 ? DialTheme.lumeColor : spine,
                plaqueBg: theme.isDark ? Color(hex: 0x182235) : Color(hex: 0x213654),
                plaqueFg: theme.lume > 0.3 ? Color(hex: 0xD6FAF2) : Color(hex: 0xF4EFE6),
                plaqueEdge: theme.isDark ? Color(hex: 0xB9C7DA) : DialTheme.gold
            )
        case .inkBrush:
            return Palette(
                rimA: theme.isDark ? Color(hex: 0xE6DFD1) : Color(hex: 0x1D1916),
                rimB: theme.isDark ? Color(hex: 0xB9B09E) : Color(hex: 0x3C352F),
                fill: theme.isDark ? Color(hex: 0x1E1C1A).opacity(0.78) : Color(hex: 0xF4EEE0).opacity(0.88),
                inner: theme.isDark ? Color(hex: 0xE6DFD1).opacity(0.28) : Color(hex: 0x28231E).opacity(0.22),
                accent: DialTheme.vermilion,
                plaqueBg: theme.isDark ? Color(hex: 0x24201C) : Color(hex: 0xF5EFE0),
                plaqueFg: theme.isDark ? Color(hex: 0xEFE9DC) : Color(hex: 0x1B1714),
                plaqueEdge: DialTheme.vermilion
            )
        case .oilPainting:
            return Palette(
                rimA: theme.isDark ? Color(hex: 0xD19D66) : Color(hex: 0x7B4F2E),
                rimB: theme.isDark ? Color(hex: 0x69452D) : Color(hex: 0x3B281D),
                fill: theme.isDark ? Color(hex: 0x302219).opacity(0.88) : Color(hex: 0xECDCC4).opacity(0.88),
                inner: spine,
                accent: spine,
                plaqueBg: theme.isDark ? Color(hex: 0x3A281D) : Color(hex: 0x4C3323),
                plaqueFg: Color(hex: 0xF9EBD4),
                plaqueEdge: Color(hex: 0xD8A569)
            )
        case .artDeco:
            return Palette(
                rimA: Color(hex: 0xF5DE9A),
                rimB: Color(hex: 0x9A7430),
                fill: theme.isDark ? Color(hex: 0x1A1610).opacity(0.92) : Color(hex: 0x261F14).opacity(0.88),
                inner: spine,
                accent: Color(hex: 0xF5DE9A),
                plaqueBg: Color(hex: 0x231C11),
                plaqueFg: Color(hex: 0xF8E7B4),
                plaqueEdge: Color(hex: 0xE8C574)
            )
        case .bauhaus:
            return Palette(
                rimA: theme.isDark ? Color(hex: 0xF2EEE4) : Color(hex: 0x151515),
                rimB: theme.isDark ? Color(hex: 0xF2EEE4) : Color(hex: 0x151515),
                fill: spine,
                inner: theme.isDark ? Color(hex: 0x151515) : Color(hex: 0xF2EEE4),
                accent: DialTheme.vermilion,
                plaqueBg: theme.isDark ? Color(hex: 0xF2EEE4) : Color(hex: 0x161616),
                plaqueFg: theme.isDark ? Color(hex: 0x161616) : Color(hex: 0xF4F0E6),
                plaqueEdge: spine
            )
        }
    }

    // MARK: Pass 1 — Rear Cradle & Blade Joinery (drawn BEHIND Keeper)

    func drawRear(in ctx: inout GraphicsContext, anchor: CGPoint, size: CGFloat,
                  hourDeg: Double, swingRad: Double, hop: Double) {
        let pal = palette
        let rOuter = size * (compact ? 0.50 : 0.58)
        let seatY = size * 0.06

        // 1. Structural joinery welded along the Hour Hand blade (rotates with hourDeg).
        if !mono {
            var bc = ctx
            bc.translateBy(x: anchor.x, y: anchor.y)
            bc.rotate(by: .degrees(hourDeg))
            let yokeW = size * (compact ? 0.32 : 0.38)
            let yokeCol = form.map { $0.joineryColor(spine: spine, theme: theme) } ?? pal.rimA
            let pinCol = form != nil ? yokeCol : pal.rimB
            if form == nil && style == .artDeco {
                let bracket = CGRect(x: -yokeW * 0.65, y: -size * 0.24, width: yokeW * 1.3, height: size * 0.48)
                bc.fill(Path(bracket), with: .color(yokeCol))
                bc.stroke(Path(bracket), with: .color(Color(hex: 0x5C4318)), lineWidth: max(0.8, size * 0.025))
            } else {
                var fork = Path()
                fork.move(to: CGPoint(x: -yokeW * 0.45, y: size * 0.34))
                fork.addQuadCurve(to: CGPoint(x: -yokeW * 0.22, y: -size * 0.42),
                                  control: CGPoint(x: -yokeW * 0.55, y: 0))
                fork.move(to: CGPoint(x: yokeW * 0.45, y: size * 0.34))
                fork.addQuadCurve(to: CGPoint(x: yokeW * 0.22, y: -size * 0.42),
                                  control: CGPoint(x: yokeW * 0.55, y: 0))
                bc.stroke(fork, with: .color(yokeCol),
                          style: StrokeStyle(lineWidth: size * (form == nil && style == .inkBrush ? 0.10 : 0.075), lineCap: .round))
            }
            bc.fill(Path(ellipseIn: CGRect(x: -size * 0.11, y: -size * 0.11, width: size * 0.22, height: size * 0.22)),
                    with: .color(pinCol))
        }

        // 2. Gravity-leveled rear cradle.
        var c = ctx
        c.translateBy(x: anchor.x, y: anchor.y)
        c.rotate(by: .radians(swingRad))

        if !mono && heat > 0.08 {
            var glow = c
            glow.addFilter(.blur(radius: max(2, size * 0.12)))
            glow.fill(Path(ellipseIn: CGRect(x: -rOuter * 1.05, y: -size * 0.08 - rOuter * 1.05,
                                             width: rOuter * 2.1, height: rOuter * 2.1)),
                      with: .color(ThermalLook.copper.opacity(0.45 * heat)))
        }

        if mono {
            var arc = Path()
            arc.addArc(center: CGPoint(x: 0, y: -size * 0.08), radius: rOuter,
                       startAngle: .radians(0.05 * .pi), endAngle: .radians(0.95 * .pi), clockwise: false)
            c.stroke(arc, with: .color(.white),
                     style: StrokeStyle(lineWidth: max(1.2, size * 0.045), lineCap: .round))
            return
        }

        if let form {
            drawLivingRear(form, in: &ctx, anchor: anchor, size: size, swingRad: swingRad, hop: hop)
        } else {
        switch style {
        case .observatory:
            c.fill(Path(ellipseIn: CGRect(x: -rOuter * 0.86, y: seatY - size * 0.16,
                                          width: rOuter * 1.72, height: size * 0.44)),
                   with: .color(pal.fill))
            var ring = Path()
            ring.addArc(center: CGPoint(x: 0, y: -size * 0.14), radius: rOuter,
                        startAngle: .radians(-0.18 * .pi), endAngle: .radians(1.18 * .pi), clockwise: false)
            c.stroke(ring, with: .linearGradient(
                Gradient(colors: [pal.rimA, theme.isDark ? .white : Color(hex: 0x4C73A8), pal.rimB]),
                startPoint: CGPoint(x: -rOuter, y: -rOuter), endPoint: CGPoint(x: rOuter, y: rOuter)),
                style: StrokeStyle(lineWidth: size * 0.062, lineCap: .round))
            if !compact {
                var track = Path()
                track.addArc(center: CGPoint(x: 0, y: -size * 0.14), radius: rOuter * 0.84,
                             startAngle: .radians(-0.10 * .pi), endAngle: .radians(1.10 * .pi), clockwise: false)
                c.stroke(track, with: .color(pal.inner),
                         style: StrokeStyle(lineWidth: size * 0.022, lineCap: .round))
                for sx in [-1.0, 1.0] {
                    c.fill(Path(ellipseIn: CGRect(x: CGFloat(sx) * rOuter - size * 0.055, y: -size * 0.155,
                                                  width: size * 0.11, height: size * 0.11)),
                           with: .color(pal.rimA))
                }
            }

        case .inkBrush:
            // Soft xuan-paper cloud wash cradle.
            for (ox, oy, rx, ry) in [(-0.24, 0.04, 0.26, 0.16), (0.24, 0.05, 0.24, 0.15), (0.0, 0.08, 0.34, 0.18)] {
                c.fill(Path(ellipseIn: CGRect(x: (ox - rx) * size, y: seatY + (oy - ry) * size,
                                              width: rx * 2 * size, height: ry * 2 * size)),
                       with: .color(pal.fill))
            }
            // Upward calligraphic branch cradling the back.
            var bough = Path()
            bough.move(to: CGPoint(x: -rOuter * 1.05, y: -size * 0.22))
            bough.addCurve(to: CGPoint(x: rOuter * 1.02, y: -size * 0.16),
                           control1: CGPoint(x: -rOuter * 0.95, y: seatY + size * 0.30),
                           control2: CGPoint(x: rOuter * 0.85, y: seatY + size * 0.32))
            c.stroke(bough, with: .color(pal.rimA),
                     style: StrokeStyle(lineWidth: size * 0.075, lineCap: .round))
            if !compact {
                var twig = Path()
                twig.move(to: CGPoint(x: rOuter * 0.88, y: -size * 0.02))
                twig.addQuadCurve(to: CGPoint(x: rOuter * 1.24, y: -size * 0.36),
                                  control: CGPoint(x: rOuter * 1.18, y: -size * 0.18))
                c.stroke(twig, with: .color(pal.rimA),
                         style: StrokeStyle(lineWidth: size * 0.032, lineCap: .round))
                c.fill(Path(CGRect(x: -rOuter * 1.06, y: -size * 0.04, width: size * 0.13, height: size * 0.13)),
                       with: .color(pal.accent))
            }

        case .oilPainting:
            c.fill(Path(ellipseIn: CGRect(x: -rOuter * 0.98, y: seatY - size * 0.20,
                                          width: rOuter * 1.96, height: size * 0.52)),
                   with: .color(pal.rimB))
            var ridge = Path()
            ridge.addArc(center: CGPoint(x: 0, y: -size * 0.10), radius: rOuter * 0.96,
                         startAngle: .radians(0.02 * .pi), endAngle: .radians(0.98 * .pi), clockwise: false)
            c.stroke(ridge, with: .color(pal.rimA),
                     style: StrokeStyle(lineWidth: size * 0.095, lineCap: .round))
            if !compact {
                var fleck = Path()
                fleck.addArc(center: CGPoint(x: 0, y: -size * 0.10), radius: rOuter * 0.92,
                             startAngle: .radians(0.18 * .pi), endAngle: .radians(0.44 * .pi), clockwise: false)
                c.stroke(fleck, with: .color(Color(hex: 0xF2C98A)),
                         style: StrokeStyle(lineWidth: size * 0.036, lineCap: .round))
            }

        case .artDeco:
            var alcove = Path()
            alcove.addLines([
                CGPoint(x: -rOuter * 0.96, y: -size * 0.24),
                CGPoint(x: -rOuter * 0.80, y: -size * 0.42),
                CGPoint(x: rOuter * 0.80, y: -size * 0.42),
                CGPoint(x: rOuter * 0.96, y: -size * 0.24),
                CGPoint(x: rOuter * 0.96, y: seatY + size * 0.12),
                CGPoint(x: rOuter * 0.68, y: seatY + size * 0.28),
                CGPoint(x: -rOuter * 0.68, y: seatY + size * 0.28),
                CGPoint(x: -rOuter * 0.96, y: seatY + size * 0.12),
            ])
            alcove.closeSubpath()
            c.fill(alcove, with: .color(pal.fill))
            c.fill(alcove, with: .color(spine.opacity(0.38)))
            c.stroke(alcove, with: .color(pal.rimA),
                     style: StrokeStyle(lineWidth: size * 0.055, lineJoin: .miter))

        case .bauhaus:
            let disc = Path(ellipseIn: CGRect(x: -rOuter * 0.96, y: -size * 0.12 - rOuter * 0.96,
                                              width: rOuter * 1.92, height: rOuter * 1.92))
            c.fill(disc, with: .color(spine))
            c.stroke(disc, with: .color(pal.rimA), lineWidth: size * 0.055)
        }
        }

        // Clipped contact shadow strictly inside the Carriage seat (shrinks softly during hops).
        let hopFade = max(0.35, 1.0 - hop * 2.2)
        let sw = rOuter * 1.12 * CGFloat(hopFade)
        let sh = size * 0.22 * CGFloat(hopFade)
        c.fill(Path(ellipseIn: CGRect(x: -sw / 2, y: seatY + size * 0.06 - sh / 2, width: sw, height: sh)),
               with: .color((theme.isDark ? Color.black.opacity(0.48) : Color(hex: 0x0F1828).opacity(0.28)).opacity(hopFade)))

        // Frost rime wrapping the rear Carriage rim.
        if frost > 0.08 {
            var rime = Path()
            rime.addArc(center: CGPoint(x: 0, y: -size * 0.12), radius: rOuter * 1.01,
                        startAngle: .radians(0.05 * .pi), endAngle: .radians(0.95 * .pi), clockwise: false)
            c.stroke(rime, with: .color(Color.white.opacity(0.75 * frost)),
                     style: StrokeStyle(lineWidth: size * 0.036, lineCap: .round))
        }
    }

    // MARK: Pass 2 — Front Lip & Cast Lower Temperature Plaque (drawn OVER Keeper's feet/hem, UNDER sitSwing legs)

    func drawFront(in ctx: inout GraphicsContext, anchor: CGPoint, size: CGFloat,
                   swingRad: Double, temperature: Double?, showPlaque: Bool) {
        let pal = palette
        let rOuter = size * (compact ? 0.50 : 0.58)
        let lipY = size * 0.08

        var c = ctx
        c.translateBy(x: anchor.x, y: anchor.y)
        c.rotate(by: .radians(swingRad))

        if mono {
            var bar = Path()
            bar.move(to: CGPoint(x: -rOuter * 0.85, y: lipY))
            bar.addQuadCurve(to: CGPoint(x: rOuter * 0.85, y: lipY),
                             control: CGPoint(x: 0, y: lipY + size * 0.16))
            c.stroke(bar, with: .color(.white),
                     style: StrokeStyle(lineWidth: max(1.3, size * 0.052), lineCap: .round))
            if showPlaque && !compact {
                drawPlaque(&c, size: size, cy: lipY + size * 0.31, temperature: temperature, pal: pal)
            }
            return
        }

        if let form {
            drawLivingFront(form, in: &ctx, anchor: anchor, size: size, swingRad: swingRad)
        } else {
        switch style {
        case .observatory:
            var bar = Path()
            bar.move(to: CGPoint(x: -rOuter * 0.90, y: lipY - size * 0.03))
            bar.addQuadCurve(to: CGPoint(x: rOuter * 0.90, y: lipY - size * 0.03),
                             control: CGPoint(x: 0, y: lipY + size * 0.18))
            c.stroke(bar, with: .linearGradient(
                Gradient(colors: [pal.rimB, pal.rimA, pal.rimB]),
                startPoint: CGPoint(x: -rOuter, y: lipY), endPoint: CGPoint(x: rOuter, y: lipY)),
                style: StrokeStyle(lineWidth: size * 0.095, lineCap: .round))
            if !compact {
                var glint = Path()
                glint.move(to: CGPoint(x: -rOuter * 0.72, y: lipY - size * 0.02))
                glint.addQuadCurve(to: CGPoint(x: rOuter * 0.72, y: lipY - size * 0.02),
                                   control: CGPoint(x: 0, y: lipY + size * 0.14))
                c.stroke(glint, with: .color(Color.white.opacity(0.42)),
                         style: StrokeStyle(lineWidth: size * 0.022, lineCap: .round))
            }
            // Centered BGW9 Lume pip on the front bezel bar.
            c.fill(Path(ellipseIn: CGRect(x: -size * 0.044, y: lipY + size * 0.031,
                                          width: size * 0.088, height: size * 0.088)),
                   with: .color(pal.accent))

        case .inkBrush:
            var stroke = Path()
            stroke.move(to: CGPoint(x: -rOuter * 0.92, y: lipY - size * 0.04))
            stroke.addCurve(to: CGPoint(x: rOuter * 0.92, y: lipY - size * 0.05),
                            control1: CGPoint(x: -rOuter * 0.35, y: lipY + size * 0.18),
                            control2: CGPoint(x: rOuter * 0.35, y: lipY + size * 0.16))
            c.stroke(stroke, with: .color(pal.rimA),
                     style: StrokeStyle(lineWidth: size * 0.095, lineCap: .round))
            if !compact {
                var dry = Path()
                dry.move(to: CGPoint(x: -rOuter * 0.55, y: lipY + size * 0.04))
                dry.addQuadCurve(to: CGPoint(x: rOuter * 0.60, y: lipY + size * 0.02),
                                 control: CGPoint(x: 0, y: lipY + size * 0.13))
                c.stroke(dry, with: .color((theme.isDark ? Color.black : Color.white).opacity(0.38)),
                         style: StrokeStyle(lineWidth: size * 0.024, lineCap: .round))
            }

        case .oilPainting:
            var dab = Path()
            dab.move(to: CGPoint(x: -rOuter * 0.88, y: lipY - size * 0.02))
            dab.addQuadCurve(to: CGPoint(x: rOuter * 0.88, y: lipY - size * 0.02),
                             control: CGPoint(x: 0, y: lipY + size * 0.18))
            c.stroke(dab, with: .color(spine), style: StrokeStyle(lineWidth: size * 0.115, lineCap: .round))
            c.stroke(dab, with: .color(Color.black.opacity(0.32)), style: StrokeStyle(lineWidth: size * 0.022, lineCap: .round))
            if !compact {
                for fx in [-0.36, 0.06, 0.42] {
                    c.fill(Path(ellipseIn: CGRect(x: CGFloat(fx) * rOuter - size * 0.055, y: lipY + size * 0.024,
                                                  width: size * 0.11, height: size * 0.052)),
                           with: .color(Color.white.opacity(0.50)))
                }
            }

        case .artDeco:
            var rail = Path()
            rail.addLines([
                CGPoint(x: -rOuter * 0.92, y: lipY - size * 0.05),
                CGPoint(x: rOuter * 0.92, y: lipY - size * 0.05),
                CGPoint(x: rOuter * 0.78, y: lipY + size * 0.13),
                CGPoint(x: -rOuter * 0.78, y: lipY + size * 0.13),
            ])
            rail.closeSubpath()
            c.fill(rail, with: .linearGradient(
                Gradient(colors: [Color(hex: 0x8A6A2E), Color(hex: 0xF6E1A1), Color(hex: 0xC49B45), Color(hex: 0xF6E1A1), Color(hex: 0x8A6A2E)]),
                startPoint: CGPoint(x: -rOuter, y: lipY), endPoint: CGPoint(x: rOuter, y: lipY)))
            c.stroke(rail, with: .color(Color(hex: 0x5C4318)), lineWidth: max(0.8, size * 0.024))
            if !compact {
                var ribs = Path()
                for k in -2...2 {
                    ribs.move(to: CGPoint(x: CGFloat(k) * size * 0.10, y: lipY - size * 0.03))
                    ribs.addLine(to: CGPoint(x: CGFloat(k) * size * 0.14, y: lipY + size * 0.11))
                }
                c.stroke(ribs, with: .color(Color(hex: 0x5C4318).opacity(0.65)), lineWidth: max(0.6, size * 0.016))
            }

        case .bauhaus:
            c.fill(Path(CGRect(x: -rOuter * 0.88, y: lipY - size * 0.03, width: rOuter * 1.76, height: size * 0.12)),
                   with: .color(pal.rimA))
            c.fill(Path(CGRect(x: -rOuter * 0.30, y: lipY - size * 0.03, width: rOuter * 0.60, height: size * 0.12)),
                   with: .color(pal.accent))
        }
        }

        // Frost rim on the front lip.
        if frost > 0.08 {
            var rime = Path()
            rime.move(to: CGPoint(x: -rOuter * 0.82, y: lipY - size * 0.04))
            rime.addQuadCurve(to: CGPoint(x: rOuter * 0.82, y: lipY - size * 0.04),
                              control: CGPoint(x: 0, y: lipY + size * 0.14))
            c.stroke(rime, with: .color(Color.white.opacity(0.82 * frost)),
                     style: StrokeStyle(lineWidth: size * 0.03, lineCap: .round))
        }

        // Cast lower temperature plaque (validated at lipY + 0.31 * size so sitSwing shoes stay clear).
        if showPlaque && !compact {
            drawPlaque(&c, size: size, cy: lipY + size * 0.31, temperature: temperature, pal: pal)
        }
    }

    private func drawPlaque(_ c: inout GraphicsContext, size: CGFloat, cy: CGFloat,
                            temperature: Double?, pal: Palette) {
        let bg = (isWatch && !mono) ? Color(red: 18 / 255, green: 23 / 255, blue: 32 / 255, opacity: 0.92) : pal.plaqueBg
        let edge = (isWatch && !mono) ? DialTheme.gold.opacity(0.75) : pal.plaqueEdge
        let fg = (isWatch && !mono) ? Color(hex: 0xF6F1E8) : pal.plaqueFg

        let text = temperature.map { "\(Int($0.rounded()))°" } ?? "--°"
        let fontSize: CGFloat = isWatch ? max(7.5, min(10.5, size * 0.56)) : max(7, size * 0.23)
        let rendered = Text(text)
            .font(.system(size: fontSize, weight: isWatch ? .bold : .semibold).monospacedDigit())
            .foregroundStyle(fg)
        let resolved = c.resolve(rendered)

        let pw: CGFloat
        let ph: CGFloat
        let pillY: CGFloat
        if isWatch {
            let measured = resolved.measure(in: CGSize(width: 80, height: 30))
            pw = max(size * 0.95, measured.width + 6.5)
            ph = max(size * 0.44, measured.height + 2.5)
            pillY = cy + ph * 0.15
        } else {
            pw = size * 0.78
            ph = size * 0.30
            pillY = cy
        }
        let rect = CGRect(x: -pw / 2, y: pillY - ph / 2, width: pw, height: ph)

        let shape: Path
        if isWatch {
            shape = Path(roundedRect: rect, cornerRadius: ph * 0.5)
        } else {
            switch style {
            case .artDeco:
                let ch = size * 0.06
                var p = Path()
                p.addLines([
                    CGPoint(x: rect.minX + ch, y: rect.minY),
                    CGPoint(x: rect.maxX - ch, y: rect.minY),
                    CGPoint(x: rect.maxX, y: rect.midY),
                    CGPoint(x: rect.maxX - ch, y: rect.maxY),
                    CGPoint(x: rect.minX + ch, y: rect.maxY),
                    CGPoint(x: rect.minX, y: rect.midY),
                ])
                p.closeSubpath()
                shape = p
            case .bauhaus:
                shape = Path(rect)
            case .inkBrush:
                shape = Path(roundedRect: rect, cornerRadius: size * 0.04)
            case .observatory, .oilPainting:
                shape = Path(roundedRect: rect, cornerRadius: ph * 0.45)
            }
        }

        c.fill(shape, with: .color(bg))
        c.stroke(shape, with: .color(edge), lineWidth: max(0.85, size * 0.028))
        c.draw(resolved, at: CGPoint(x: 0, y: pillY + (isWatch ? 0.2 : size * 0.008)))
    }
}
