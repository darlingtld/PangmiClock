---
id: "047"
title: "Reconcile SPEC.md and DialKit architecture contract for Dial Life theater"
parent: map-007
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "046"
---

## Question

Consolidate all validated decisions from the preceding tickets and HTML prototype into a single build-ready specification and `DialKit` Swift architecture contract:

1. Update `spec/SPEC.md` (§2.2 Hour-Hand Residents & Moods, §2.4 Dial-Wide Rain Umbrellas & Minute-Hand Living Props, §6.5 Long-press / `k` resident rotation, and reference prototype link) so every threshold, weight, layer order, and widget/StandBy fallback is documented as source of truth.
2. Lock the exact Swift module seams (`HourHandResident`, `KeeperRenderer`, `KeeperVignette`, `MinuteHandProps.swift`, `SecondHandActors.swift`, `DialRenderer.swift`, `ClockModel.swift`, `ClockScreen.swift`, `TelemetryPanel.swift`, and `CompanionTests.swift`) and visual verification matrix before handing off to implementation.

## Resolution

Reconciled `spec/SPEC.md` and locked the `DialKit` + `App` Swift implementation contract for **Dial Life Theater (Variant A — Storybook Horology)**:

1. **`spec/SPEC.md` reconciled**:
   - Header links updated with `wayfinder/map-007-dial-life-and-residents.md` and `prototypes/046-dial-life-theater/index.html?variant=A`.
   - §2.2 updated with the 5 **Hour-Hand Residents** (`keeper` 40%, `pangmiCat`/`littleBear`/`littleFox`/`littleRabbit` 15% each, species snow-sculptures `<= -5°C`, ear-clearing hats, hourly deterministic rotation + widget parity), 4 new personified vignettes (`peekBehind` via pre-blade pass + foreground gripping paws, `sing` with rising `♪ ♫`, daytime `boredSleep` with yawn + `z` bubbles, `readBook` with page turn), and animated rain-umbrella canopy splashes/shake-off/storm ducking.
   - §2.4 updated with bespoke `.rain` mini umbrellas for 5 terrestrial Second-Hand Actors (`.mouse`, `.ants`, `.acrobat`, `.ghost`, `.scarab`) and **Minute-Hand Living Props** (`.laundry` 3 gravity-hanging swaying garments + post-blade clothespins, `.rainBeads`, `.windChime`, `.duskLantern`; `|sin(minuteDeg)|` fade `0.55..0.68`, `7s..55s` window, `18°..28°` hour-hand crossing fade, printing-clear, full-color live app only).
   - §6.5 updated with long-press Carriage (`0.45 s`) / `k` keyboard shortcut manual resident swap + VoiceOver action.
2. **Swift module seams locked**:
   - New `MinuteHandProps.swift`: `MinuteHandProp`, `MinuteHandPropDirector`, and two-pass `drawBody` (lower tapered blade edge) + `drawPins` (post-blade wooden clothespins).
   - `KeeperVignette.swift` & `KeeperRenderer.swift`: `HourHandResident`, 16 `KeeperVignette` cases, 5 resident heads/ears/tails + snow sculptures, `drawPeekBehind` + `drawPeekPaws`, upgraded animated rain umbrella.
   - `SecondHandActors.swift`: `.rain` bespoke mini umbrellas for `.mouse`, `.ants`, `.acrobat`, `.ghost`, `.scarab`.
   - `DialFrame.swift`, `DialRenderer.swift`, `ClockModel.swift`, `ClockScreen.swift`, `TelemetryPanel.swift`, `CompanionTests.swift`: `residentOverride`, pre-blade `peekBehind` + Minute-Hand Living Props draw order, long-press / `k` swap, localized TelemetryPanel resident name, full unit tests + `DialPreview` visual check.
