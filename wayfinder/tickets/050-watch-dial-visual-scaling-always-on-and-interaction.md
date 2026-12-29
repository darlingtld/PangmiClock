---
id: "050"
title: "Watch Dial visual scaling, Always-On Display degradation, and Digital Crown interaction"
parent: map-008
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "048"
---

## Question

Design and lock the full-screen **Watch Dial** visual hierarchy, Always-On Display rules, and wrist interaction contract across 40mm through 49mm Apple Watch displays (grounded in findings from [watchOS 11+ Always-On Display, SwiftUI Canvas/TimelineView budgets, and ClockCore/DialKit portability](./048-watchos11-always-on-canvas-and-runtime-research.md)):

1. **Watch Dial surface (`DialSurface.watch`) and visual scaling**:
   - Define exact geometry across 40/41/42/44/45/46/49mm cases (rectangular bezel inset vs full-bleed circular Rehaut, outer halo omission or micro-trim, Chapter Ring tick/numeral reduction, Thermal Arc and Forecast Ring stroke weights and radii).
   - Decide exact proportions for Main Hands, Thermal Spine, Temperature Keeper / Hour-Hand Residents, simplified glass weather layers, and compact Dial Printing (`en`, `zh-Hans`, `zh-Hant`) so time, feels-like warmth, and lunar/Solar Term read cleanly at arm's length.
   - Decide which `HandForm` / Living Hands and Second-Hand Actor modes remain active on Watch Dial vs staying iPhone/iPad-only (Minute-Hand Living Props and Rim Cameos stay off by default).
2. **Always-On Display (`isLuminanceReduced`) and frame-rate policy**:
   - Lock exact active wrist-up refresh cadence (e.g., 30 fps vs stepped second hand vs battery toggle) and Always-On dimmed presentation (luminance ceiling, plate darken to pure black, high-contrast hands and Keeper silhouette, second-hand suspension vs LTPO3 1Hz policy, 1-minute updates).
3. **Digital Crown Time-Scrubbing, gestures, and on-Watch controls**:
   - Lock Digital Crown rotation mapping (hourly forecast scrub default, detent step size and haptics, Almanac Scrub switch, snap-back to live time via crown press / edge tap / Double Tap), plus the lightweight Watch settings sheet (city switcher, `HandStyle`, `HandForm`, Return to Clock tip) and the free offline vs Observatory Pass Watch Dial states.

## Resolution

Locked the full-screen **Watch Dial** (`DialSurface.watch`) design, Always-On Display rules, and wrist interaction contract across 40mm through 49mm Apple Watch displays:

1. **Watch Dial geometry and Chapter Ring (`DialSurface.watch`)**:
   - Full circular width (`R = min(w, h) / 2`) inside an edge-to-edge pure-black canvas (`#000000`), reclaiming the 10.5% iPad outer-halo margin for wrist legibility (`R = 81–104 pt`).
   - Omit outer artistic halo, railroad track rings, and `05..60` 5-minute numerals. Keep the 12 bold applied hour batons, 60 minute ticks, **Thermal Arc** (`0.880R`), and **Forecast Ring** (`0.908R`) widened to compact-widget stroke weights (`~1.5x`).
2. **Watch Dial Printing and Keeper scale**:
   - Cap **Dial Printing** at 2 compact lines (`en`, `zh-Hans`, `zh-Hant`): Line 1 shows short weekday + day (`Tue 29` / `周二 29`); Line 2 shows the active **Solar Term** when present, otherwise lunar month/day, falling back cleanly to system serif if `"Songti SC"` is unavailable on watchOS.
   - Scale the **Keeper Carriage** and active **Hour-Hand Resident** up `~1.35x` (`thermalScale ≈ 1.65`) with a crisp whole-degree temperature plaque (`18°`).
3. **Wrist-up motion, Dial Life, and Living Hands**:
   - Drive the Watch Dial shell from SwiftUI `TimelineView` (no `UIUpdateLink`): `.animation(minimumInterval: 1/30)` while wrist-up, rising to 60 fps during active Digital Crown scrubbing, and dropping to 1 Hz `.periodic` with `DialMotion.still` in Low Power Mode.
   - Step the second hand cleanly at 1 Hz; cut glass weather particle counts by ~50% and skip offscreen blur passes on batons/glass to protect watch GPU and battery.
   - Keep all 5 **Hour-Hand Residents** active (with single-tap poke); keep **Minute-Hand Living Props**, **Rim Cameos**, **Minute-Hand Movers**, and **Second-Hand Actors** off on Watch.
   - Default `HandForm` to **Classic** on Watch Dial, with a curated wrist-legible subset of **Living Hands** selectable once validated in [Interactive HTML prototype for Watch Dial (40-49mm, Always-On) and Watch Complication slots](./053-watch-dial-and-complications-interactive-prototype.md).
4. **Always-On Display (`isLuminanceReduced`)**:
   - Always render from `TimelineView` `context.date` (watchOS may pre-render up to 5 minutes ahead).
   - Switch to a pure-black plate (`#000000`), `DialInk.monochrome`, and `DialMotion.still`: outlined Hour/Minute hands with dimmed lume cores, hour batons, Keeper silhouette, and single-line date. Strip `WeatherScene`, all `Glass*` layers, Thermal Plate, Thermal Arc, and Forecast Ring.
   - Hide the second hand when `context.cadence == .minutes`; draw a bare stepped second hand only opportunistically if `context.cadence == .seconds` ever fires on LTPO3 hardware.
5. **Digital Crown, Double Tap, and Settings**:
   - Bind `.digitalCrownRotation(detent:)` with haptics to **1-hour forecast detents** (`-24h..+72h`), revealing a compact top-edge scrub pill (`+3h · 17:00 · 14°`) with a mode switch to **Almanac Scrub** (`+/- 1 year`, 1-day detents) and tap-to-return-live.
   - Bind watchOS 11 **Double Tap** (`.handGestureShortcut(.primaryAction)`) to snap immediately back to live time while scrubbing, or poke the active Hour-Hand Resident when already live.
   - Bind **long-press on the dial** to open a compact Watch Settings sheet: City switcher, `HandStyle`, `HandForm`, Always-On dim style, Observatory Pass status row, and a 1-line *Settings > General > Return to Clock > PangmiClock > After 1 Hour* setup reminder.
6. **Free offline Watch Dial vs. Observatory Pass**:
   - Without Observatory Pass, render a completely clean, nag-free horological Watch Dial (live hands, offline Sun/Moon Sky Dome, neutral `.offline` Keeper outfit, Gregorian + lunar/Solar Term printing, and offline Digital Crown Almanac scrubbing), with zero on-dial upsell chrome. Pass status appears only inside the Settings sheet.
