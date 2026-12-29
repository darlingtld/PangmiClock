---
id: "051"
title: "Watch Complication families, Smart Stack tile, and curated .watchface preset pack"
parent: map-008
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "049"
---

## Question

Design and lock the slot-specialized **Watch Complication** layouts, Smart Stack tile, and shareable `.watchface` preset pack (grounded in findings from [watchOS 11+ WidgetKit complications, Smart Stack, CLKWatchFaceLibrary (.watchface), and WatchConnectivity sync](./049-watchos-complications-smart-stack-watchface-and-sync-research.md)):

1. **Four slot-specialized Watch Complication families**:
   - Lock visual composition, typography, and data priority for `accessoryCircular` (e.g., Keeper + feels-like arc vs crisp mini Dial option), `accessoryCorner` (curved feels-like temp + sky/Keeper glyph), `accessoryRectangular` (mini Dial + Gregorian/lunar/Solar Term + next-hours thermal/precipitation outlook), and `accessoryInline` (single-line feels-like + Solar Term/lunar date).
   - Define exact rendering adaptation across `.fullColor` and `.accented` System Watch Face modes (note: `.vibrant` is unavailable on watchOS, confirmed in ticket 049), plus `recommendations()` city selection, free calendar-only vs Observatory Pass weather-enabled states, and 1-tap `widgetURL` deep-link into the Watch Dial.
2. **watchOS 11 Smart Stack widget & relevance triggers**:
   - Lock the Smart Stack card layout and exact relevance cues (e.g., imminent rain/snow, large feels-like swings, Solar Term transition) so PangmiClock surfaces usefully without spamming the stack.
3. **Curated `.watchface` presets and iPhone Watch onboarding**:
   - Select 2 to 3 native **System Watch Faces** (such as Infograph, Modular, and California/Meridian) pre-loaded with PangmiClock complications, define model fallbacks, and design the iPhone Settings / Watch setup section ("Add to Apple Watch" via `CLKWatchFaceLibrary` plus concise Return to Clock: After 1 Hour guidance in `en`, `zh-Hans`, `zh-Hant`).

## Resolution

Locked the slot-specialized **Watch Complication** layouts, Smart Stack relevance contract, frozen TestFlight identifiers, and 3-preset `.watchface` onboarding flow:

1. **Frozen identifiers (immutable from first TestFlight build)**:
   - Watch WidgetKit extension bundle ID: `com.pangmiclock.app.watchkitapp.widgets`.
   - Two widget kinds: **`PangmiWatchKeeper`** (`accessoryCircular`, `accessoryCorner`) and **`PangmiWatchDial`** (`accessoryCircular`, `accessoryRectangular`, `accessoryInline`).
   - Intent entity IDs: `CityEntity.id` stays `"current"` plus each saved city's stable UUID; deep-link URLs use `pangmiclock://watch/dial?city=<id>` (and `pangmiclock://watch/keeper?city=<id>` for Keeper slots).
2. **Four slot-specialized Watch Complication families**:
   - **`PangmiWatchKeeper` (`accessoryCircular` & `accessoryCorner`)**: circular slot renders the active **Hour-Hand Resident** in its feels-like outfit inside a bold Thermal Arc ring with whole-degree text (`18°`) and Infograph bezel `.widgetLabel` (active Solar Term or condition, gated on `@Environment(\.showsWidgetLabel)`); corner slot renders the Keeper bust or sky glyph with curved `.widgetLabel` (`14° · 冬至` or `14° · Rain 16:00`). Free offline tier shows Sun/Moon sky glyph + lunar day.
   - **`PangmiWatchDial` (`accessoryCircular`)**: crisp simplified mini **Dial** (Sky Dome, hour/minute hands, Thermal Arc, zero printing).
   - **`PangmiWatchDial` (`accessoryRectangular` & Smart Stack)**: **Split Horological Card** with live mini **Dial** on the left and 3 tight rows on the right: (1) bold feels-like temp + condition glyph + city, (2) weekday/date + lunar or active Solar Term, (3) 4-step upcoming hourly thermal/precipitation strip (`+2h +4h +6h +8h`). Free offline tier replaces weather rows with sunrise/sunset, moon phase, and Gregorian/lunar/Solar Term. Smart Stack wraps the card in `containerBackground(for: .widget)` using the `DialTheme.surround` sky gradient (omitted automatically on faces) with no cramped inline buttons.
   - **`PangmiWatchDial` (`accessoryInline`)**: `ViewThatFits` adaptive string (`18° Clear · Winter Solstice` / `18° 晴 · 冬至`, falling back to `18° · 冬至`, or `Tue 29 · 冬至` in the free offline tier).
3. **Rendering modes (`.fullColor` and `.accented` only)**:
   - On `.accented` System Watch Faces (`.vibrant` is unsupported on watchOS), route `DialCanvas` to `DialInk.monochrome`, tag **hands, feels-like numeral, active Solar Term text, and precipitation glyph** with `widgetAccentable()`, and keep chapter ring, lunar date, and secondary labels in the white primary group.
4. **Timeline cadence, city `recommendations()`, and Smart Stack relevance**:
   - Both providers supply `"Current Location"` plus each saved city via `recommendations()`, reading only cached watch App Group state (zero in-widget CoreLocation).
   - Emit **15-minute** `TimelineEntry` snapshots spanning 3 hours with `.after(start + 45 min)` reload policy (comfortably within ~75 reloads/day).
   - Implement `relevance()` and `RelevantIntentManager.shared.updateRelevantIntents(_:)` with `RelevantContext.date(interval:kind: .informational)` for 3 date-only triggers (zero HealthKit permission): **rain/snow onset** (`>= 50%` precip or WMO precip after a dry hour, `onset - 45 min .. onset + 30 min`), **steep feels-like swing** (`|ΔfeelsLike| >= 6°C` within 3 h, `60 min before .. midpoint`), and **Solar Term days** (local calendar day). Call `WidgetCenter.shared.invalidateRelevance(ofKind:)` on forecast or city changes.
5. **Curated `.watchface` presets and iPhone onboarding**:
   - Bundle 3 TestFlight-exported `.watchface` presets (exported with "Include without data" + preview PNGs) under `app/Resources/WatchFaces/`:
     1. **Observatory Infograph** (Infograph face: native analog hands + Keeper circular, Corner feels-like, Bezel Solar Term, mini-Dial sub-dial; Series 4+/SE/Ultra).
     2. **Almanac Modular** (Modular face: Split Horological Card center, inline Solar Term, Keeper circular; universal fallback on `CLKWatchFaceLibrary.ErrorCode.faceNotAvailable`).
     3. **Expedition Modular Ultra** (Modular Ultra face for Ultra 1/2/3; automatically falls back to **Almanac Modular** on `faceNotAvailable`).
   - Surface them in a new **"Apple Watch"** section of iPhone `SettingsView` (hidden when `WCSession.default.isPaired == false`), using Apple's official "Add Apple Watch Face" button + previews plus concise localized (`en`, `zh-Hans`, `zh-Hant`) **Return to Clock: After 1 Hour** setup guidance.
