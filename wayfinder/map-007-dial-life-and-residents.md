---
id: map-007
title: "Dial Life Theater: Rotating Hour-Hand Residents, Personified Moods, Rain Umbrellas, and Minute-Hand Living Props"
labels:
  - wayfinder:map
status: closed
tracker: local-markdown
---

## Destination

Produce a build-ready design specification (updating `spec/SPEC.md` and `GLOSSARY.md`) and a validated interactive HTML visual prototype that bring rich personified everyday life to the dial — rotating **Hour-Hand Residents** (classic Keeper + Pangmi Cat, Little Bear, Little Fox, Little Rabbit wearing full feels-like outfits), expressive emotional vignettes (`peekBehind` behind the Hour Hand blade, `sing` with floating notes, `boredSleep` daytime naps, `readBook`), dial-wide rainy-day umbrellas (animated Keeper rain shelter + mini umbrellas for terrestrial Second-Hand Actors), and **Minute-Hand Living Props** (sunny-day gravity-hanging laundry on non-vertical minute hands, breeze pinwheel/chime, dusk lantern, and rain beads) — ready for immediate `DialKit` Swift implementation.

## Notes

- Domain: `PangmiClock` (`DialKit` rendering inside `app/Packages/ClockCore/Sources/DialKit/KeeperRenderer.swift`, `KeeperVignette.swift`, `KeeperCarriage.swift`, `SecondHandActors.swift`, `DialRenderer.swift`, and `app/App/ClockModel.swift`, `ClockScreen.swift`, `TelemetryPanel.swift`).
- Skills every session should consult: `grilling`, `domain-modeling`, `prototype` (for prototype ticket), and `humanize`.
- Standing preferences locked in charting:
  - **Hour-Hand Residents**: 5 residents (classic Temperature Keeper ~40%, Pangmi Cat / Little Bear / Little Fox / Little Rabbit ~15% each), ALL wearing the full 7 feels-like temperature outfits and 4 weather props. Auto-rotates hourly + on >5 min foreground return, plus long-press on the Keeper Carriage (or `k` key) for instant swap.
  - **Minute-Hand Living Props**: Sunny laundry is the centerpiece, joined by breeze pinwheel/wind-chime, dusk/night mini lantern, and rain edge beads (at most one active at a time). Triggers only on near-horizontal minute angles (`|sin(minuteDeg)| >= 0.65`), hangs strictly vertically under gravity swaying with `windSpeed`, and stays strictly inside `8s..54s` with hand-crossing (`< 28°`) and printing avoidance.
  - **Dial-wide Rain Sheltering**: Enhanced animated Keeper umbrella (wind-tilted canopy, splash glints, shake-off, storm duck) + automatic mini leaf/mushroom/cloth umbrellas for terrestrial Second-Hand Actors during `.rain`.
  - **New Personified Moods**: `peekBehind` (ducking behind the Hour Hand blade & Carriage rear layer), `sing` (floating `♪ ♫`), `boredSleep` (daytime yawn + nap with `z z Z`), and `readBook`.
  - **No production Swift code edits** until this map closes; charting creates decisions only.

## Decisions so far

<!-- the index: one line per closed ticket, enough to judge relevance, then zoom the link for the detail the ticket holds -->

- [Hour-Hand Resident cast, feels-like outfit compatibility, and shift rotation](tickets/043-hour-hand-resident-cast-and-rotation.md): 5 residents (`keeper` 40%, `pangmiCat`/`littleBear`/`littleFox`/`littleRabbit` 15% each) wearing all 7 feels-like outfits (with species snow-sculptures `<= -5°C` and ear-clearing hats); deterministic hourly rotation + long-press Carriage (`0.45 s`) / `k` key manual swap; zero-storage hourly widget parity and localized TelemetryPanel label.
- [Personified Keeper moods (peek-behind, singing, daytime nap, reading) and dial-wide rain umbrellas](tickets/044-personified-moods-and-rain-umbrellas.md): Added 4 moods (`peekBehind` via true pre-blade occlusion pass with foreground gripping paws, `sing` with rising `♪ ♫`, daytime `boredSleep` with yawn + `z` bubbles, `readBook`), excluded `peekBehind` on `.snowman`/umbrella; upgraded animated Keeper rain umbrella + bespoke mini umbrellas for 5 terrestrial Second-Hand Actors (`.mouse`, `.ants`, `.acrobat`, `.ghost`, `.scarab`).
- [Minute-Hand Living Props (sunny laundry, breeze pinwheel, dusk lantern, rain beads) geometry and avoidance](tickets/045-minute-hand-living-props-geometry-and-avoidance.md): 4 weather-gated props (sunny `.laundry` 3 gravity-hanging swaying garments at `0.26R..0.52R`, `.rainBeads`, `.windChime`, `.duskLantern`, suppressed in storm/snow); non-vertical `|sin(minuteDeg)|` fade `0.55..0.68`, disjoint `7s..55s` window, `18°..28°` hour-hand crossing fade, printing-clear, full-color live app only.
- [Interactive HTML prototype for Dial Life theater (residents, moods, rain umbrellas, minute-hand laundry)](tickets/046-dial-life-interactive-prototype.md): Locked **Variant A (Storybook Horology)** via `prototypes/046-dial-life-theater/index.html?variant=A`; refined Minute-Hand Living Prop pins to hug the tapered lower blade edge (`localHalfW * |sin| + 0.004R`) with post-blade clothespins, and verified pre-blade `peekBehind` + Dial Printing clearance.
- [Reconcile SPEC.md and DialKit architecture contract for Dial Life theater](tickets/047-reconcile-dial-life-spec-and-contract.md): Reconciled `spec/SPEC.md` (§2.2, §2.4, §6.5) and locked the `DialKit` + `App` Swift module seams (`MinuteHandProps.swift`, `HourHandResident`, 16 vignettes, 5 rainy actor umbrellas, long-press/`k` resident rotation) ready for implementation.

## Not yet specified

<!-- All fog cleared; ready for final SPEC.md and DialKit contract reconciliation. -->

## Out of scope

- Changing the 7 feels-like temperature outfit thresholds or replacing the Keeper Carriage (Variant A) structure.
- Adding sound effects or audio playback for `sing` or rain (the clock stays purely visual and silent).
- Adding user-facing store/unlock mechanics or Observatory Pass gating for specific residents or laundry items.
- Production Swift implementation inside `app/Packages/ClockCore/Sources/DialKit/` (handed off immediately after this map closes).
