---
id: map-004
title: "Temperature Keeper Vignettes: Living Automaton Routines, Micro-Props, and Direct Playful Presence"
labels:
  - wayfinder:map
status: closed
tracker: local-markdown
---

## Destination

Produce a build-ready design specification (updating `spec/SPEC.md` §2.2, §2.4, §6, §8 and `GLOSSARY.md`) backed by an interactive visual prototype that transforms the hour-hand **Temperature Keeper** from a repetitive single-motion shiver/wave into a charming, randomized automaton performing context-aware **Keeper Vignettes** across live full-screen playback and Home Screen widget snapshots, while preserving instant temperature and weather legibility.

## Notes

- **Domain**: Horological automaton micro-animation, SwiftUI `Canvas` procedural character illustration, circadian/meteorological storytelling, direct dial hit-testing, and WidgetKit snapshot choreography.
- **Canonical vocabulary**: Consult `../GLOSSARY.md` (`Dial`, `Main Hands`, `Temperature Keeper`, `Keeper Vignette`, `Dial Companions`, `Second-Hand Actor`, `Rim Cameo`, `Dial Printing`). Update `GLOSSARY.md` inline as new terms crystallize.
- **Execution boundary**: Plan, don't do. This map ends at a locked, unambiguous specification and interactive visual prototype ready for `DialKit` and `app/App` implementation handoff.
- **Locked creative and technical guardrails**:
  - **Instant legibility preserved**: Keep all 6 feels-like outfits (`.snowman`, `.parka`, `.bundled`, `.content`, `.summer`, `.melting`) + `.offline`, all weather props (umbrella, storm inside-out umbrella, snow dusting, sunglasses), and the air-temperature label under the Keeper's feet unmistakable at a glance.
  - **Four-dimensional repertoire**: Organize **Keeper Vignettes** across (1) posture shifts (seated leg-swing, big stretch/yawn, cheerful hop/sway, leaning look-around), (2) feels-like & weather micro-props (warm cup, mini snowball, spyglass, popsicle, raindrop umbrella play), (3) solar circadian & top-of-hour rituals (morning stretch, late-night nodding off / stargazing, `:00` hat-tip), and (4) subtle cross-hand glances toward passing **Second-Hand Actors** and landing minute-hand birds.
  - **Pacing & randomness**: Gentle breathing/blinking baseline + `8–18 s` randomized intervals triggering `4–8 s` complete vignettes (ease-in, sustain, ease-out), tied to `DialFrame.castSeed` with non-repeating shuffle so every app launch opens on a fresh routine. Minute-hand step and thunderstorm lightning startle preempt cleanly.
  - **Spatial clearance & switch boundaries**: Every vignette and temporary micro-prop stays strictly inside the existing `PrintingPlacement` Keeper obstacle radius (`0.75 * keeperSize`), never overlapping **Dial Printing** or the temperature label. When Settings **Dial Companions** is toggled off, Reduce Motion / 1 Hz throttle (`.still`), or Time-Scrubbing (`isPreview`), the Keeper stays on the hour hand in a calm standing pose.
  - **WidgetKit alignment**: Map compatible vignettes onto Home Screen widget `.snapshot` timeline entries (Small, Medium, Large, iPad Extra-Large) while keeping StandBy Night Mode / monochrome silhouettes clean and uncluttered.
- **Skills to consult**: `grilling`, `domain-modeling`, `prototype`.
- **Build-ready handoff**: [`../spec/SPEC.md`](../spec/SPEC.md) (§2.4, §6.5) and [`../GLOSSARY.md`](../GLOSSARY.md). Reference prototype: [`../prototypes/029-keeper-vignettes/index.html?variant=A`](../prototypes/029-keeper-vignettes/index.html?variant=A).

## Decisions so far

<!-- One line per closed ticket: - [<closed ticket title>](link): <one-line gist of the answer> -->
- [Keeper Vignette repertoire, posture transformations, and outfit-aware micro-props](./tickets/026-keeper-vignette-repertoire-and-micro-props.md): Locked 12 Keeper Vignettes across 4 dimensions (4 postures, 5 outfit/weather micro-props, 2 circadian routines, `:00` hat-tip), Snowman squish/hat-slide substitutions, umbrella/storm/fan coexistence rules, full 8-vignette offline support, and `0.75 * keeperSize` clearance bounds.
- [Keeper Vignette pacing, castSeed randomization, cross-hand reactions, and priority preemption](./tickets/027-keeper-pacing-randomization-and-event-priority.md): Locked seeded `8–16 s` quiet / `5–7 s` vignette envelope (`0.7 s` ease-in/out, `~1.5 s` first-glance opener), `castSeed` 3-cycle cooldown with `1.0x`/`2.5x` gentle context weighting, subtle bird/second-hand glances (~35% pass-by), and 6-level preemption stack with `59.4s..60.0s` smooth stand-up before minute steps.
- [Direct Keeper tap interaction, WidgetKit snapshot poses, and suppression boundaries](./tickets/028-keeper-tap-interaction-widgets-and-suppression.md): Locked `SpatialTapGesture` Keeper hit target (`max(26pt, 0.85 * keeperSize)`, `.impact(.light)`, 1.5 s cooldown, no chrome wake), full-color WidgetKit `.snapshot` vignette rotation vs clean StandBy/monochrome standing silhouettes, and calm standing fallback for `companionsEnabled == false` / `.still` / `isPreview`.
- [Interactive visual prototype of Temperature Keeper vignettes across all outfits and surfaces](./tickets/029-keeper-vignettes-interactive-prototype.md): Variant A (`Expressive Automaton`) wins ([prototype](../prototypes/029-keeper-vignettes/index.html?variant=A)); locked angle-adaptive seated drop (`(0.14 + 0.06*|sin(hourDeg)|)*size`), Snowman squish (`0.08*size`), dual-polarity micro-prop edge strokes, and verified `0.75 * keeperSize` clearance across all 7 outfits and 4 surfaces.
- [Reconcile SPEC.md §2.2/§2.4/§8 and KeeperRenderer architecture contract for handoff](./tickets/030-reconcile-keeper-spec-and-dialkit-contract.md): Reconciled all decisions into `spec/SPEC.md` (§2.4, §6.5) and locked Swift 6 `Sendable` contracts (`KeeperVignette`, `KeeperTapEvent`, `KeeperDirector.resolve`, `KeeperVignetteProps.swift`, `DialRenderer.keeperHitTarget`, `CompanionTests` invariants, and `DialPreview` visual gate).

## Not yet specified

<!-- Empty: all design fog resolved; ready for final spec & KeeperRenderer contract reconciliation. -->

## Out of scope

- Redesigning the 6 core feels-like outfit tiers, feels-like temperature thresholds, or replacing the **Temperature Keeper** character with other species/mascots.
- Adding new **Second-Hand Actors** or **Rim Cameos** (already shipped under `map-003`).
- Sound effects, voice clips, or text speech bubbles on the Dial (all expression stays silent, horological, and visual).
- Production Swift implementation inside `app/Packages/ClockCore/Sources/DialKit/` and `app/App/` (handed off after this map closes).
