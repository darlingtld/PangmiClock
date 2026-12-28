---
id: map-003
title: "Second-Hand Actors and Rim Cameos: Imaginative, Randomized Micro-Theater on the Weather Second Hand"
labels:
  - wayfinder:map
status: closed
tracker: local-markdown
---

## Destination

Produce a build-ready design specification (updating `spec/SPEC.md` §2.4 and `GLOSSARY.md`) backed by an interactive visual prototype for a rich, highly randomized cast of **Second-Hand Actors** and **Rim Cameos** animating PangmiClock's **Weather Second Hand**, so every glance at the full-screen clock feels fresh and imaginative while preserving the Observatory Instrument aesthetic.

## Notes

- **Domain**: Horological micro-animation design, SwiftUI `Canvas` procedural vector illustration, randomized delight systems, and celestial/meteorological context choreography for iPhone and iPad.
- **Canonical vocabulary**: Consult `../GLOSSARY.md` (`Dial`, `Weather Second Hand`, `Temperature Keeper`, `Dial Printing`, `Dial Companions`, `Second-Hand Actor`, `Rim Cameo`). Update `GLOSSARY.md` inline as new terms crystallize.
- **Execution boundary**: Plan, don't do. This map ends at a locked, unambiguous specification and interactive visual prototype ready for `DialKit` implementation handoff.
- **Locked creative and technical guardrails**:
  - **Stage scope**: Strictly the **Weather Second Hand** 60-second sweep and accompanying **Rim Cameos**. Minute-hand visitors (sparrow, owl, flying squirrel) and the hour-hand **Temperature Keeper** remain unchanged.
  - **Worldview and aesthetic**: Natural creatures paired with restrained, poetic whimsical miniatures (paper airplanes, miniature vessels, lantern sprites, shooting stars, cooperative tiny crews), rendered in the clean vector craft of a Contemporary Observatory Instrument.
  - **Action diversity**: Break out of "push from behind" monotony across 8-12 resident **Second-Hand Actors** plus rare surprises, using distinct motion archetypes (rim running, hand riding/balancing, front towing/pulling, gliding/sailing, miniature team choreography, poetic natural forces).
  - **Two-layer randomness**: (1) Session/wake-fresh primary **Second-Hand Actor** rotation on a relaxed non-repeating shuffle cadence with time-of-day, weather, feels-like, moon-phase, 24 Solar Term, and lunar-holiday weighting (with clean offline fallback); (2) Mid-minute **Rim Cameos** and rare surprises with varied probabilities.
  - **Rendering and readability hard constraints**: Pure SwiftUI `Canvas` procedural vector drawing (zero raster assets), crisp readability across day porcelain and night obsidian plates, iPhone small dial radii, all five hand styles (`Observatory`, `Oil Painting`, `Bauhaus`, `Ink Brush`, `Art Deco`), and zero visual clashing with the **Temperature Keeper** or **Dial Printing**.
  - **Access and monetization**: All **Second-Hand Actors** and **Rim Cameos** ship free for every user (no Observatory Pass paywall; weather-weighted entries fall back gracefully to the offline pool when weather is unavailable).
- **Skills to consult**: `grilling`, `domain-modeling`, `prototype`.
- **Build-ready handoff**: [`../spec/SPEC.md`](../spec/SPEC.md) (§2.4, §6, §10) and [`../GLOSSARY.md`](../GLOSSARY.md). Reference prototype: [`../prototypes/024-second-hand-actors/index.html?variant=A`](../prototypes/024-second-hand-actors/index.html?variant=A).

## Decisions so far

<!-- One line per closed ticket: - [<closed ticket title>](link): <one-line gist of the answer> -->
- [Second-Hand Actor roster, motion archetypes, and poetic imagination bounds](./tickets/020-second-hand-actor-roster-and-motion-archetypes.md): Locked 6 motion archetypes, 10 resident actors (Field Mouse, Wind Cloud, Lantern Firefly, Ant Relay Crew, Origami Paper Boat, Paper Airplane, Star-Rolling Scarab, Tightrope Acrobat, Clockwork Mini Train, Pond Koi), 3 rare actors (Shy Little Ghost, Mini Comet, Jade Rabbit), 3 physical orientation rules, and the `0.58R..0.89R` stage band.
- [Randomization engine, shift-change cadence, context weighting, and transition choreography](./tickets/021-randomization-cadence-context-weighting-and-handoffs.md): Locked `DialFrame.castSeed` (fresh on cold launch + >30s background return), 2-4 min variable shifts with 4-shift cooldown, 1.0x/2.5-3.0x gentle context weighting (~50% wind/storm share, full offline fallback), 10-12% night rare tier (25% full moon Jade Rabbit), ~40% cameo cadence (max 2 consecutive / max 4 quiet), and disjoint `56-6.5s` / `8-11s` / `12-50s` minute timeline.
- [User controls, subtle re-roll interaction, and throttling/accessibility boundaries](./tickets/022-controls-accessibility-and-zero-chrome-interaction.md): Locked single Settings toggle (`Dial Companions`, default on), discreet live double-tap (and iPad `R`) re-roll with 3s cooldown and `.selection` haptic, quiet localized footnote in Telemetry footer, and strict suppression under `.still` / `isPreview` / widgets / mono while keeping solar-night rules under Always Dark.
- [Rim Cameo playbook, actor-specific reactions, and micro-theater pairings](./tickets/023-rim-cameo-playbook-and-actor-interactions.md): Locked 8 Rim Cameo vignettes (Stalking Cat for Mouse/Koi, Dragonfly/Butterfly, Shooting Star/Fireflies, 24-Solar-Term Seasonal Drift, Origami Crane, Baton Hitchhiker, Raindrop Ripple, Lunar Festival Lantern), true-time anchor invariant, 12s..50s window (10-28s duration, max 1 active, max 4 elements), and loose glass-layer coupling (0.3s flinch on `GlassLightning` flash only).
- [Interactive visual prototype of Second-Hand Actors and Rim Cameos on the Observatory Dial](./tickets/024-canvas-legibility-visual-prototype.md): Variant A (`Illustrated`) wins ([prototype](../prototypes/024-second-hand-actors/index.html?variant=A)); locked dual-polarity hairline edge strokes (subtle dark edge on pale day plates, light rim stroke / self-glow on night obsidian) and verified `0.58R..0.89R` stage clearance across iPhone/iPad radii and all 5 hand styles.
- [Reconcile SPEC.md §2.4 and DialKit architecture contract for handoff](./tickets/025-reconcile-spec-and-dialkit-architecture-contract.md): Reconciled all decisions into `spec/SPEC.md` (§2.4, §6, §10) and locked Swift 6 `Sendable` `ClockCore`/`DialKit` contracts (`SharedPlaces.Settings.companionsEnabled`, `DialFrame.castSeed`/`manualRelay`, `SecondHandActor`/`RimCameo`/`SecondHandCast`, `CompanionTests` invariants, and `DialPreview` visual gate).

## Not yet specified

<!-- Empty: all design fog resolved; ready for final spec & DialKit contract reconciliation. -->

## Out of scope

- Redesigning or expanding minute-hand visitors (sparrow, owl, flying squirrel) or the hour-hand **Temperature Keeper**.
- Bringing **Second-Hand Actors** or **Rim Cameos** to Home Screen or StandBy widgets (widgets omit the second hand per `spec/SPEC.md` §8).
- A character collection codex, unlockable cosmetics, skin marketplace, or Observatory Pass paywall gating for actors.
- Production Swift implementation inside `app/Packages/ClockCore/Sources/DialKit/` (handed off after this map closes).
