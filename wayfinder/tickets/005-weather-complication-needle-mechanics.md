---
id: "005"
title: "Weather complication needle mechanics and meteorological encoding"
parent: map-001
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "001"
---

## Question

Informed by [Weather API provider comparison for zero-backend iOS/iPadOS](./001-weather-api-provider-comparison.md), how do the complication hands encode live weather so the dial remains immediately legible at arm's length? Settle:

- Which meteorological quantities earn a physical complication hand on the primary dial (e.g., weather condition sector pointer, temperature hand, precipitation probability / rain-on-the-way arc, barometric pressure / trend hand, wind or UV) vs stay secondary or omitted.
- Horological mechanism for each hand (dedicated sub-dials, retrograde fan arcs, coaxial central pointer hand, or peripheral chapter-ring indicator) and how they avoid colliding visually with the main hands.
- How discrete condition states (clear, partly cloudy, rain, snow, storm, fog, haze) map onto an analog scale cleanly in English, Simplified Chinese, and Traditional Chinese.
- Motion choreography when weather updates arrive (damped mechanical needle settle vs instant jump).

## Resolution

Locked the meteorological needle architecture and encoding for the signature **Dial**:

1. **Two Primary Complication Hands (Mirrored Twin Retrograde Arcs)**:
   - Center pinion stays strictly reserved for **Main Hands** (Hour, Minute, Sweep Second). Both weather hands sit on recessed ~120° **Retrograde Arcs** below the **Main Hands** plane to prevent visual tangling:
     - **9 o'clock (Left) — Condition Retrograde Arc**: Sweeps bottom-to-top from fair to severe, driven by the primary **Observatory Vermilion** Condition Hand.
     - **3 o'clock (Right) — Temperature Retrograde Arc**: Sweeps bottom-to-top from cold to hot, driven by a rhodium/blued Temperature Hand with a tonal band along the scale marking today's forecast Low-to-High range.
   - This horizontal symmetry leaves **12 o'clock** open for the **Celestial Indicator** and **6 o'clock** open for Gregorian and Chinese lunisolar **Apertures**.
   - Secondary meteorological readings (`pressure`, `pressureTrend`, humidity, wind, UV) stay off the primary hand count and belong to inspect views or iPad telemetry margins.

2. **7-Sector Ordered Condition Spectrum & Markings**:
   - Identical angular geometry across all locales, sweeping bottom-to-top across 7 ordered sectors with intra-sector angular positioning encoding intensity:
     1. **Clear** (`CLR` / `晴` / `晴`)
     2. **Partly Cloudy** (`CLD` / `多云` / `多雲`)
     3. **Overcast** (`OVC` / `阴` / `陰`)
     4. **Mist/Haze** (`FOG` / `雾` / `霧`)
     5. **Rain** (`RAIN` / `雨` / `雨`)
     6. **Snow/Ice** (`SNOW` / `雪` / `雪`)
     7. **Storm** (`STRM` / `暴` / `暴`)
   - **Dual-Layer Marking**: Minimal engraved meteorological glyphs along the inner track (retained on StandBy and Small widgets) paired with compact localized abbreviations on the outer track in the full-screen app. Full localized WeatherKit condition names appear on inspect or in iPad telemetry margins.

3. **Deterministic 34-Case `WeatherCondition` Mapping**:
   - **Sky-cover-resolved conditions** (`breezy`, `windy`, `hot`, `frigid`): Placed into **Clear** (`cloudCover < 0.25`), **Partly Cloudy** (`0.25..0.75`), or **Overcast** (`> 0.75`) so wind or temperature extremes on a clear sky never falsely read as cloudy.
   - **Clear**: `clear` (low), `mostlyClear` (mid-high).
   - **Partly Cloudy**: `partlyCloudy` (center).
   - **Overcast**: `mostlyCloudy` (low), `cloudy` (high).
   - **Mist/Haze**: `haze` (low), `foggy` (mid), `smoky` / `blowingDust` (high).
   - **Rain**: `sunShowers` (leading edge), `drizzle` (low), `rain` (mid), `heavyRain` (high).
   - **Snow/Ice**: `sunFlurries` / `flurries` (low), `freezingDrizzle` / `sleet` / `wintryMix` (mid-low), `snow` / `freezingRain` (mid), `blowingSnow` / `heavySnow` / `blizzard` (high).
   - **Storm**: `isolatedThunderstorms` (low), `scatteredThunderstorms` (mid-low), `thunderstorms` (mid), `strongStorms` / `hail` (high), `tropicalStorm` / `hurricane` (upper stop).

4. **Approaching Precipitation Hint**:
   - When current-hour or next-3-hour `precipitationChance >= 30%`, illuminate a subtle **cobalt outer-rim probability bar** along the Rain/Snow sector proportional to chance so approaching precipitation is visible even while the Condition Hand points to `Partly Cloudy` or `Overcast`.

5. **Fixed Temperature Scale & Feels-Like Marker**:
   - Fixed observatory bounds for muscle-memory reading: **`-20°C` to `+45°C`** (metric) / **`-10°F` to `115°F`** (imperial), defaulting to system locale with a Settings unit override, engraved 10-degree major ticks, and soft mechanical end-stops for extreme out-of-range values.
   - Today's forecast Low-to-High span renders as a subtle tonal band along the scale.
   - Hand tracks actual air `temperature` by default; draws a discreet hairline **Apparent-Temp Marker** on the scale whenever `|apparentTemperature - temperature| >= 4°C (7°F)`, plus a Settings toggle to let the hand track Feels-Like directly.

6. **Motion Choreography**:
   - Live updates settle via a **critically damped mechanical sweep** (~0.6-0.9s with subtle inertia, zero bounce; ~0.35s flyback on retrograde reset).
   - Active **Time-Scrubbing** drives direct 80-120Hz finger-coupled needle tracking.
   - Under iOS **Reduce Motion**, hands step/cross-fade cleanly without sweeping animation.
