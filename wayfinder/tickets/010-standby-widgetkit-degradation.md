---
id: "010"
title: "StandBy and Home Screen WidgetKit degradation and refresh strategy"
parent: map-001
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "002"
  - "005"
---

## Question

Given [iOS/iPadOS WidgetKit, StandBy, and ProMotion rendering constraints](./002-ios-widgetkit-standby-promotion-constraints.md) and [Weather complication needle mechanics and meteorological encoding](./005-weather-complication-needle-mechanics.md), define how the signature dial degrades cleanly across every v1 widget surface:

- StandBy (normal full-color vs Night Mode red-tinted monochrome vs Always-On Display low-Hz): which complications survive, how contrast stays crisp in red Night Mode, and how time updates stay accurate.
- Home Screen families: iPhone Small, Medium, Large, and iPad Extra-Large — exact subset of weather complication hands, celestial indicator, and Gregorian/Chinese lunar apertures per size so no family becomes microscopic.
- WidgetKit rendering implementation (vector SwiftUI `Canvas`/shapes vs pre-rendered snapshots) within WidgetKit's memory cap and daily reload budget.
- Tap deep-link behavior from each widget family into the full-screen app.

## Resolution

Locked the WidgetKit and StandBy complication degradation, rendering, timeline refresh, and deep-linking specification:

1. **Single Signature Dial Widget Across 4 Families (No Sweep-Second Hand)**:
   - v1 ships one signature **Dial** widget across `.systemSmall`, `.systemMedium`, `.systemLarge`, and iPad `.systemExtraLarge` (no separate text-only Almanac companion widget in v1). Sweep-second hand is always omitted in archived widgets.
   - **Small (`.systemSmall`, Home Screen)**: Full-bleed **Dial** with Hour + Minute **Main Hands**, simplified 9h **Condition Retrograde Arc** (glyphs + vermilion hand, no sector text), simplified 3h **Temperature Retrograde Arc** (end ticks + hand + Low-High band), compact 12h Moon Phase + Day/Night dot, date **Apertures** omitted, and a tiny low-contrast Apple Weather mark tucked in the bottom-right corner outside the circular **Rehaut**.
   - **Medium (`.systemMedium`)**: Left half simplified **Dial** (matching Small); right half structured Gregorian date, Chinese lunar date + active **Solar Term**, localized weather condition + numeric temperature, and discreet Apple Weather attribution footer.
   - **Large (`.systemLarge`)**: Complete signature **Dial** (Hour + Minute hands, full labeled twin **Retrograde Arcs**, 12h **Celestial Horizon Disc**, 6h dual Gregorian + Chinese lunar **Apertures**) plus discreet corner Apple Weather mark.
   - **iPad Extra-Large (`.systemExtraLarge`)**: Complete signature **Dial** on left half paired with full **Telemetry Margin** on right half (condition, barometer + `pressureTrend`, sunrise/sunset/moonrise/moonset, four Gan-Zhi pillars, 12 Zodiac, next **Solar Term** countdown, Apple Weather attribution).

2. **StandBy Mode, Night Mode, Always-On & Tinted/Liquid Glass Modes**:
   - **StandBy (`.systemSmall` with `!showsWidgetContainerBackground` & `containerBackgroundRemovable(true)`)**: Scales up cleanly as an ultra-clean circular **Dial** adding a compact single-line 6h date (`25 · 十六`) alongside Hour/Minute hands, glyph-only 9h Condition Arc, minimal 3h Temperature Arc, and 12h Moon Phase.
   - **StandBy Night Mode (`.vibrant` red tint) & Always-On Display (`isLuminanceReduced == true`)**: Flatten gradients into crisp high-contrast opaque grayscale strokes, mark **Main Hands** and vermilion **Condition Hand** with `.widgetAccentable()`, and suppress transition animations.
   - **iOS 18+ Tinted / Liquid Glass Home Screen (`widgetRenderingMode == .accented`)**: Switch opaque dial fills to transparent-backed vector linework with selective `.widgetAccentable()` on **Main Hands**, **Condition Hand**, and sunlit lunar limb.

3. **Pure SwiftUI Vector Rendering & Public-API Hybrid Timeline**:
   - **Rendering**: 100% pure SwiftUI `Canvas` / `Path` / gradients inside WidgetKit (zero `MTKView`, zero `ShaderLibrary`, zero per-entry rasters, App Group weather snapshot `< 100 KB`) to stay safely below the hard 30 MB Jetsam cap. Strictly public APIs only (never `_ClockHandRotationEffect`).
   - **Timeline cadence**: **Hybrid 1-min (next 30m) + 5-min buffer (next 2.5h)** = 60 lightweight vector entries per `getTimeline` with `.after(30 min)` reload policy, backed by cached `HourWeather` so weather hands also advance across buffered hours. Benchmarked on physical hardware during prototyping; automatically steps back to pure 5-minute entries if OS coalescing or RAM pressure dictates.

4. **Per-Widget City Binding & Deep-Linking**:
   - Configurable via AppIntents `WidgetConfigurationIntent` to bind each widget instance to **Current GPS Location** or any of the user's saved cities.
   - Tapping any widget launches the full-screen app directly to that widget's bound city (`widgetURL`); tapping the right-hand telemetry panel on Medium / Extra-Large deep-links directly into the **Telemetry Sheet** (iPhone) or expanded **Telemetry Margin** (iPad).
