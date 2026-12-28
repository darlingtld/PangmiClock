---
id: "025"
title: "Reconcile SPEC.md §2.4 and DialKit architecture contract for handoff"
parent: map-003
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "021"
  - "022"
  - "024"
---

## Question

Reconcile all settled decisions from [Randomization engine, shift-change cadence, context weighting, and transition choreography](./021-randomization-cadence-context-weighting-and-handoffs.md), [User controls, subtle re-roll interaction, and throttling/accessibility boundaries](./022-controls-accessibility-and-zero-chrome-interaction.md), and the validated design from [Interactive visual prototype of Second-Hand Actors and Rim Cameos on the Observatory Dial](./024-canvas-legibility-visual-prototype.md) into a clean, build-ready specification handoff so engineering implementation in `DialKit` can proceed without guesswork.

Specifically finalize:

- **Spec updates**: Rewrite `spec/SPEC.md` §2.4 (and any affected clauses in §6 Interaction Model, §9 Technical Architecture, and localization strings) and ensure `GLOSSARY.md` matches every finalized domain term.
- **Pure `DialKit` architecture contract**: Define the exact value-type interfaces between `ClockModel`, `DialFrame`, the randomization/cast director (`SecondHandCast` / `RimCameo`), and `Companions` drawing routines, preserving Swift 6 strict concurrency (`Sendable`), deterministic rendering for snapshot previews, and zero impact on WidgetKit timelines or memory budgets.
- **Verification plan for implementation**: Lock the `CompanionTests` invariants (deterministic seeding, non-repeating shuffle, offline fallback, cameo non-collision with minute-hand visits, Reduce Motion / throttle suppression) and the `DialPreview` visual checklist (day/night, compact/large, weather extremes).

## Resolution

Reconciled every settled decision from tickets `020`–`024` into `spec/SPEC.md` (§2.4, §6, §10, and header prototype links) and locked the build-ready `ClockCore` / `DialKit` architecture and verification contract for engineering handoff.

### 1. Specification & Glossary Updates
- **`GLOSSARY.md`**: Locked canonical domain terms **Dial Companions**, **Second-Hand Actor**, and **Rim Cameo**.
- **`spec/SPEC.md`**: Rewrote §2.4 with the full 10 resident + 3 rare **Second-Hand Actor** lineup, 6 motion archetypes, 8 **Rim Cameo** vignettes, Variant A (`Illustrated`) dual-polarity edge contrast rules, two-layer randomization & weighting rules, and disjoint `56s..6.5s` / `8s..11s` / `12s..50s` timeline. Updated §6 for the Settings toggle, live double-tap / `R` re-roll, and Telemetry localized footer line; updated §10 to record that all companions ship free with zero Observatory Pass paywall.

### 2. Pure Value `ClockCore` / `DialKit` Architecture Contract (Swift 6 `Sendable`)
- **`SharedPlaces.Settings`** (`ClockCore`):
  - Add `public var companionsEnabled: Bool = true` decoded via `decodeIfPresent` (defaults to `true` for existing installs).
- **`DialFrame`** (`DialKit`, all new parameters defaulted so WidgetKit call sites need zero edits):
  - `public var castSeed: UInt64 = 0` — minted by `ClockModel` on cold launch and foreground return after `> 30 s` backgrounded; preserves prior actor ID across seed refreshes to prevent immediate repeats.
  - `public var companionsEnabled: Bool = true`
  - `public var manualRelay: SecondHandRelay? = nil` — pure value `{ from: SecondHandActor, to: SecondHandActor, progress: Double }` driven over 3 seconds by live double-tap or iPad `R` (with 3-second debounce cooldown and `.selection` haptic).
- **Pure Cast Director & Modular Drawing (`DialKit`)**:
  - `public enum SecondHandActor: String, CaseIterable, Sendable, Equatable` (13 cases with `func name(_ language: DialLanguage) -> String` for Telemetry footer localization).
  - `public enum RimCameo: String, CaseIterable, Sendable, Equatable` (8 cases).
  - `public struct SecondHandCast: Sendable, Equatable` resolved purely from `DialFrame` via `SecondHandCast.resolve(for: DialFrame)` (replacing `SecondDriver` and `CatChase` cleanly with zero mutable renderer state).
  - Split drawing routines into `SecondHandActors.swift` and `RimCameos.swift` alongside `Companions.swift` (which keeps `BirdVisit`, `Visitor`, `KeeperPose`, and deterministic `Companions.rand`).
  - Pass storm lightning pulse intensity (`0...1`) into `SecondHandCast` / actor drawing for the `0.3 s` startled flinch during `GlassLightning` flashes without coupling to glass particle geometry.

### 3. Implementation Verification Gate
- **Deterministic `CompanionTests` invariants**:
  1. Same `(DialFrame, castSeed)` always resolves identical actor, shift length (`2...4` min), and cameo.
  2. Cold-launch / `> 30 s` wake seed refresh never immediately repeats the prior actor; resident actors obey a strict 4-shift cooldown.
  3. High wind (`>= 20 km/h`) or `.storm` weights **Puffing Wind Cloud** to ~50% (not 100%); offline (`weather.freshness == .unavailable`) falls back cleanly to astronomy/lunisolar weighting with all 13 actors reachable.
  4. Nocturnal rare tier stays within 10%–12% (full moon `>= 0.95` / Mid-Autumn boosts **Jade Rabbit** to ~25%; daytime excludes Ghost & Comet and holds Jade Rabbit at ~2%).
  5. Every **Rim Cameo** runs strictly within `12s..50s`, never overlaps `BirdVisit` (`56s..6.5s`) or shift handoff (`8s..11s`), respects `<= 1` active cameo, `<= 4` multi-piece elements, max 2 consecutive cameo minutes, and max 4 consecutive quiet minutes.
  6. `companionsEnabled == false`, `motion == .still`, `isPreview == true`, `ink == .monochrome`, and widget surfaces suppress all actors and cameos while keeping exact civil time and Temperature Keeper behavior.
- **`DialPreview` Visual Verification Checklist**:
  - Render and visually inspect all 13 **Second-Hand Actors** and representative **Rim Cameos** across warm-ivory Day (`+35°`), Civil Twilight crossover (`-3.0°`), Obsidian Night (`-15°`), iPhone compact (`R = 170`) vs iPad large (`R = 380`), and all five hand styles (`Observatory`, `Oil Painting`, `Bauhaus`, `Ink Brush`, `Art Deco`), verifying dual-polarity edge contrast and strict `0.58R..0.89R` stage clearance against **Temperature Keeper** and **Dial Printing**.
