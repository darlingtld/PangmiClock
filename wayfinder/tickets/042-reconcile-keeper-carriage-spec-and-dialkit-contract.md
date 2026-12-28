---
id: "042"
title: "Reconcile SPEC.md and DialKit architecture contract for Keeper Carriage"
parent: map-006
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "041"
---

## Question

Consolidate all locked decisions from the preceding tickets and the validated HTML prototype into a single build-ready specification and `DialKit` contract:

1. Update `spec/SPEC.md` (§2.1 Main Hands, §2.2 Temperature Keeper & Keeper Carriage, §6.5 Tap interaction, §9.2 DialLayout constants, and reference prototype link) so every dimension, layer rule, style detail, and widget/StandBy fallback is documented as source of truth.
2. Lock the exact Swift module seams (`HandPainter`, `KeeperCarriage`, `KeeperRenderer`, `DialLayout`, `DialRenderer`, `PrintingPlacement`, and `CompanionTests`) and deterministic test/preview verification matrix before handing off to implementation.

## Resolution

Reconciled `spec/SPEC.md` and locked the `DialKit` implementation contract for **Keeper Carriage (Variant A — Tourbillon Gimbal & Style-Native Ring)**:

1. **`spec/SPEC.md` reconciled**:
   - Header links updated with `wayfinder/map-006-keeper-hour-hand-integration.md` and `prototypes/041-keeper-carriage/index.html?variant=A`.
   - §2.1 & §9.2 updated with exposed Hour Hand tip lengths (`0.56R` full dial, `0.60R` compact widget) and Carriage center anchor (`0.38R` full dial, `0.34R` compact widget).
   - §2.2, §2.4, and §6.5 updated with two-pass rear/front Carriage occlusion, over-lip `sitSwing` leg rendering above the `lipY + 0.31 * size` lower temperature plaque, 5-style Carriage + Keeper brushwork assimilation, true physical watch-stack layering beneath the solid Minute Hand, gravity self-leveling damped pendulum response (±0.8° live, ±14° scrub, 2–3% tap dip, 0° `.still`/`.snapshot`/`mono`), frost/heat continuity, and aligned `keeperHitTarget`.
2. **Swift `DialKit` module seams**:
   - New `KeeperCarriage.swift`: Variant A 5-style rear cradle, blade joinery, front lip, cast lower temperature plaque, frost/heat wrap, and deterministic damped pendulum resolver (`pendulumAngle`).
   - `DialLayout.swift` & `HandPainter.swift`: updated anchor/length constants (`0.38R`/`0.34R`, `0.56R`/`0.60R`) and Bauhaus disc relocation into the Carriage socket with exposed primary tip bar.
   - `KeeperRenderer.swift`: `handStyle`-aware `Pen` assimilation, removed floating oval shadow and floating temperature text, split `drawOverLipLegs` for `sitSwing`.
   - `DialRenderer.swift`: true physical watch stack (`Hour blade → Carriage rear → Keeper → Carriage front & plaque → over-lip sitSwing legs → Minute hand → Second hand`), updated `printingObstacles` and `keeperHitTarget`.
   - Verification: `CompanionTests` unit coverage + `swift test` + iOS Simulator `xcodebuild` + temporary `DialPreview` PNG visual inspection across all 5 styles, Day/Night, `sitSwing`, Minute crossing, Compact Widget, and StandBy Mono.
