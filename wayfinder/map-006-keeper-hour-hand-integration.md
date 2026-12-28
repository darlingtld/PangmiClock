---
id: map-006
title: "Keeper Carriage: Seamless Horological Fusion of the Temperature Keeper and the Hour Hand"
labels:
  - wayfinder:map
status: closed
tracker: local-markdown
---

## Destination

Produce a build-ready design specification (updating `spec/SPEC.md` and `GLOSSARY.md`) and an interactive HTML visual prototype that fuse the **Temperature Keeper** into the Hour Hand via a style-native **Keeper Carriage** (front-and-back occlusion, exposed pointer tip, unified hour-hand layer, 5-style craft assimilation, gravity self-leveling, and integrated temperature plaque), ready for immediate `DialKit` Swift implementation and iPad verification.

## Notes

- Domain: `PangmiClock` (`DialKit` rendering inside `app/Packages/ClockCore/Sources/DialKit/HandPainter.swift`, `KeeperRenderer.swift`, `DialRenderer.swift`, `DialLayout.swift`, `KeeperVignette.swift`).
- Skills every session should consult: `grilling`, `domain-modeling`, `prototype` (for prototype ticket), and `humanize`.
- Standing preferences locked in charting:
  - **Paradigm**: Hybrid Sculpted Style-Native Carriage + Angle-Aware Pose + 5-Style Craft Assimilation (Option C).
  - **Readability**: The Hour Hand tip must remain unobstructed and unmistakably legible at every angle; the air-temperature reading integrates into the Carriage's lower plaque on full dials (omitted on compact widgets).
  - **Preservation**: All 7 Temperature Keeper outfits, 4 weather props, 9 Keeper Vignettes, and direct tap interaction remain intact.
  - **Unified renderer**: All surfaces (`.app`, `.widgetFull`, `.widgetCompact`, and StandBy monochrome) draw through `DialRenderer` with graceful progressive simplification.
  - **No code changes** until the map closes; charting creates decisions only.

## Decisions so far

<!-- the index: one line per closed ticket, enough to judge relevance, then zoom the link for the detail the ticket holds -->

- [Keeper Carriage geometry, hour-hand pointer tip, and physical layer ordering](tickets/038-keeper-carriage-geometry-tip-and-layering.md): Carriage centered at `0.38R` (compact `0.34R`) with exposed tip to `0.56R` (`0.60R` compact); two-pass rear/front occlusion with legs dangling over front lip in `sitSwing`; true watch-stack ordering under solid Minute Hand; unified frost/heat finish and single-source obstacle/hit geometry.
- [Five-style Keeper Carriage craftsmanship and Keeper brushwork assimilation](tickets/039-five-style-carriage-craft-and-keeper-assimilation.md): Style-native Carriages (Observatory gimbal + Lume pip, Ink Brush bough/cloud + vermilion seal, Oil Painting impasto tray, Art Deco brass/enamel alcove, Bauhaus disc socket) paired with moderate outfit-preserving `Pen` brushwork assimilation; clean silhouette simplification on compact widgets and pure white outline on StandBy mono.
- [360-degree gravity self-leveling, pose coupling, and integrated temperature plaque](tickets/040-gravity-self-leveling-pose-and-temperature-plaque.md): Gravity-leveled pivot with calm ±0.8° live sway, ±14° damped scrub pendulum, and 2–3% tap dip; over-lip foreground leg layer for `sitSwing`; style-matched micro temperature plaque cast below the front lip (hidden on `.widgetCompact`).
- [Interactive HTML prototype for Keeper Carriage fusion across 5 styles and 360 degrees](tickets/041-keeper-carriage-interactive-prototype.md): Locked **Variant A (Tourbillon Gimbal & Style-Native Ring)** via `prototypes/041-keeper-carriage/index.html?variant=A`; validated minute-hand crossing depth and tuned `sitSwing` leg height + plaque offset (`lipY + 0.31 * size`) so dangling shoes never overlap temperature digits.
- [Reconcile SPEC.md and DialKit architecture contract for Keeper Carriage](tickets/042-reconcile-keeper-carriage-spec-and-dialkit-contract.md): Reconciled `spec/SPEC.md` (§2.1, §2.2, §2.4, §6.5, §9.2) and locked the `DialKit` Swift module split (`KeeperCarriage.swift`, `HandPainter.swift`, `KeeperRenderer.swift`, `DialLayout.swift`, `DialRenderer.swift`, `CompanionTests.swift`) ready for coding handoff.

## Not yet specified

<!-- All fog cleared; remaining work is visual validation via interactive prototype and final spec/contract reconciliation. -->

## Out of scope

- Redesigning the Minute Hand, Weather Second Hand, Second-Hand Actors, or Rim Cameos.
- Changing the 7 Temperature Keeper outfits' temperature thresholds or replacing the existing 9 Keeper Vignette repertoire.
- Adding a user-facing toggle to disable the Keeper Carriage or switch carriage styles independently of `HandStyle`.
- Production Swift code edits inside `app/Packages/ClockCore/Sources/DialKit/` (handed off immediately after this map closes).
