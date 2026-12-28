---
id: "030"
title: "Reconcile SPEC.md §2.2/§2.4/§8 and KeeperRenderer architecture contract for handoff"
parent: map-004
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "027"
  - "028"
  - "029"
---

## Question

Reconcile all settled decisions from [Keeper Vignette pacing, castSeed randomization, cross-hand reactions, and priority preemption](./027-keeper-pacing-randomization-and-event-priority.md), [Direct Keeper tap interaction, WidgetKit snapshot poses, and suppression boundaries](./028-keeper-tap-interaction-widgets-and-suppression.md), and the validated visual design from [Interactive visual prototype of Temperature Keeper vignettes across all outfits and surfaces](./029-keeper-vignettes-interactive-prototype.md) into a build-ready specification and clean Swift 6 `DialKit` architecture contract so engineering implementation can proceed with zero ambiguity.

Specifically finalize:

- **Spec & glossary updates**: Update `spec/SPEC.md` (§2.2 Temperature Keeper, §2.4 Dial Companions, §6 Interaction Model, §8 Widgets and StandBy) and confirm `GLOSSARY.md` matches every finalized term.
- **Pure value `DialKit` architecture contract**: Define exact Swift 6 `Sendable` interfaces for `KeeperVignette`, expanded `KeeperPose` (posture, head glance, arm/leg kinematics, micro-prop overlay, circadian phase), `DialFrame` direct-tap reaction state, `KeeperRenderer` modular file split, and `ClockScreen` hit-test geometry.
- **Verification plan for implementation**: Lock the `CompanionTests` invariants (deterministic seeding, non-repeating vignette shuffle, preemption hierarchy, Snowman/umbrella compatibility, widget snapshot variation, `.still`/`companionsEnabled == false` quiet fallback) and the `DialPreview` visual checklist across all outfits, angles, and surfaces.

## Resolution

Reconciled every settled decision from tickets `026`–`029` into `spec/SPEC.md` (§2.4, §6, and header prototype links) and locked the pure Swift 6 `DialKit` architecture and verification contract for engineering handoff.

### 1. Specification & Glossary Updates
- **`GLOSSARY.md`**: Locked canonical domain term **Keeper Vignette**.
- **`spec/SPEC.md`**: Expanded §2.4 with all 12 **Keeper Vignettes** (Variant A: Expressive Automaton), angle-adaptive seated geometry (`seatDrop = size * (0.14 + 0.06 * |sin(hourDeg)|) * sit`), Snowman substitutions, umbrella/storm/fan coexistence rules, offline 8-vignette support, `8–16 s` / `5–7 s` seeded pacing (`~1.5 s` first-glance opener, 3-cycle cooldown, `1.0x`/`2.5x` weighting), cross-hand glances, 6-level preemption stack (`59.4s..60.0s` smooth stand-up), and full-color WidgetKit `.snapshot` vs clean StandBy `.monochrome` silhouettes. Updated §6.5 for direct Keeper `SpatialTapGesture` hit routing.

### 2. Pure Value `DialKit` & `ClockScreen` Architecture Contract (Swift 6 `Sendable`)
- **`DialKit/KeeperVignette.swift`**:
  - `public enum KeeperVignette: String, CaseIterable, Sendable, Equatable` (12 cases: `.sitSwing`, `.stretch`, `.dance`, `.peer`, `.warmCup`, `.snowball`, `.spyglass`, `.popsicle`, `.rainPlay`, `.doze`, `.stargaze`, `.hatTip`).
  - `public struct KeeperTapEvent: Sendable, Equatable` (`vignette: KeeperVignette`, `bounce: Double`, `elapsed: Double`), attached to `DialFrame` as `public var keeperTap: KeeperTapEvent? = nil` (default `nil`, zero WidgetKit signature impact).
  - Pure director `KeeperDirector.resolve(for frame: DialFrame, hourDeg: Double, minuteDeg: Double, secondDeg: Double, minuteNumber: Int) -> KeeperPose` driving the expanded `KeeperPose` (posture sit/stretch, independent left/right arm & leg swing, head tilt/nod/hat tilt/glanceX, vignette & envelope, lightning flinch, tap bounce, `hourDeg`, and `t`), 6-level preemption stack, `59.4s..60.0s` smooth stand-up, and deterministic `.snapshot` widget sampling.
- **`DialKit/KeeperVignetteProps.swift` & `KeeperRenderer.swift`**:
  - Split temporary micro-prop drawing (terracotta mug + 2 steam wisps, snowball, brass spyglass, two-tone popsicle, bouncing raindrops on free left hand, 2 floating `z`s) with dual-polarity edge contrast into `KeeperVignetteProps.swift`; keep `KeeperRenderer.swift` focused on outfits, seated/standing kinematics, Snowman squish/hat-slide substitutions, and weather props.
- **`DialRenderer.keeperHitTarget(in size: CGSize, hourDeg: Double, surface: DialSurface)`**:
  - Single-source-of-truth geometry helper returning `(center: CGPoint, radius: CGFloat)` (`0.47R` body center, `max(26, 0.85 * keeperSize)`) shared by `ClockScreen`'s `SpatialTapGesture` so UI hit-testing never drifts from rendered coordinates.

### 3. Implementation Verification Gate
- **Deterministic `CompanionTests` invariants**:
  1. Same `(DialFrame, castSeed)` resolves identical vignette sequence, `~1.5 s` first-glance opener, and 3-cycle non-repeating cooldown.
  2. Umbrella filters out two-handed props (`.warmCup`, `.spyglass`); `.storm` suppresses casual vignettes; `.offline` keeps all 8 non-weather vignettes reachable.
  3. 6-level preemption priority holds strictly (storm `0.3 s` lightning flinch > direct tap hop > `:00` Hat Tip > `59.4s..60.0s` smooth stand-up + `0s..0.9s` step > vignette > ambient breathing/blinking).
  4. Full-color `.snapshot` widget entries vary across `ambientPhase`; `.monochrome` StandBy, `companionsEnabled == false`, `.still`, and `isPreview == true` return calm standing poses with zero vignettes.
- **`DialPreview` Visual Verification Checklist**:
  - Render and visually inspect all 7 outfits (including Snowman squish, snowball, hat-slide doze), 12:00 / 03:00 / 06:00 / 09:00 seated angles verifying temperature-label clearance, pale Day / Twilight `-3.0°` / Night Obsidian micro-prop contrast, full-color Widget snapshot, and StandBy `.monochrome` outline.
