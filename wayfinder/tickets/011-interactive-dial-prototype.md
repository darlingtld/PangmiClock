---
id: "011"
title: "Interactive dial composition and weather-needle prototype"
parent: map-001
labels:
  - wayfinder:prototype
status: closed
assignee: lingda_tang
blocked_by:
  - "004"
  - "005"
  - "006"
  - "007"
---

## Question

Build a throwaway interactive visual prototype combining the decisions from [Signature dial aesthetic and horological visual language](./004-signature-dial-aesthetic.md), [Weather complication needle mechanics and meteorological encoding](./005-weather-complication-needle-mechanics.md), [Celestial sun/moon representation and day/night dial transformation](./006-celestial-sun-moon-day-night.md), and [Gregorian date and Chinese lunisolar aperture layout and localization](./007-gregorian-chinese-lunar-apertures.md).

Use the prototype to answer:

- Does the dial stay legible at arm's length on both iPhone and iPad aspect ratios, across bright noon, golden hour, twilight, and night?
- Do the weather complication hands read unambiguously without tangling visually with the main hands across diverse weather scenarios (clear, heavy rain, snow, storm, extreme temperatures)?
- Do English, Simplified Chinese, and Traditional Chinese apertures (including leap months and Solar Terms) fit cleanly without crowding?
- Which exact layout proportions, contrast curves, or complication encodings need adjustment before freezing the spec?

## Resolution

Built a throwaway interactive dial prototype ([../../prototypes/011-dial-prototype.html](../../prototypes/011-dial-prototype.html), single self-contained HTML/Canvas file) and drove it through the full legibility matrix in a real browser. The locked composition from [004](./004-signature-dial-aesthetic.md) / [005](./005-weather-complication-needle-mechanics.md) / [006](./006-celestial-sun-moon-day-night.md) / [007](./007-gregorian-chinese-lunar-apertures.md) **holds** at arm's length across every scenario. Findings:

1. **Proportions validated (keep)**:
   - **Celestial Horizon Disc** at `cy = CY - 0.47R`, `dr = 0.175R` reads clearly as the 12h hero without colliding with the hour hand at 12:00.
   - Twin **Retrograde Arcs** at `cx = CX ± 0.44R, cy = CY + 0.02R`, `r = 0.205R` with a **240° fan opening toward the dial center** (9h: bottom→top on left face; 3h: bottom→top on right face) stay visually clear of the main hands at all hour positions.
   - Dual **Apertures** at `cy = CY + 0.46R`, `w = 0.34R, h = 0.105R` fit worst-case text with margin.
2. **Contrast curves validated (keep)**: The 5-band solar-altitude Day/Night Transformation with polarity crossover at `-3°..-4.5°` and dawn/dusk asymmetry produced smooth, legible transitions at 06:40 dawn, 18:30 dusk, and 01:30 night with no mid-state where hands or text lost contrast. BGW9 lume hand treatment reads correctly against obsidian night dial.
3. **Encoding validated (keep)**: 7-sector ordered Condition spectrum + cobalt precip rim, fixed `-20..+45°C` Temperature scale + gold Low–High band + Feels-Like hairline, and rotated arc labels all read unambiguously at arm's length in every weather state (Clear → Storm, Heavy Rain, Heavy Snow).
4. **Trilingual apertures validated (keep)**: Single-line Songti `冬月十六 · 冬至` / `閏六月初八 · 大暑` (gold 闰/閏 + Solar Term) and two-line Serif `Leap 6th Mo · 8` / `Major Heat` both fit the lower aperture with zero truncation or ellipsis.
5. **Adjustments made during prototyping (adopt into spec)**:
   - **Chapter 5-minute numerals**: Show only at `1,2,4,5,7,8,10,11`h (05,10,20,25,35,40,50,55); suppress at `12,3,6,9` where complications sit — removes collision with arcs/disc/apertures.
   - **Main-hand counterweight tail**: Shorten to `0.055R` so the minute tail clears the upper aperture when pointing down at ~6h.
   - **Celestial horizon**: Horizon line rides at `dc.y + dr * 0.55 * clamp(-sunAlt/62, -1, 1)` so the disc reads as a true 24h sky window (high sky at noon, low at night) — matches the dynamic seasonal-horizon decision in [006](./006-celestial-sun-moon-day-night.md).
   - **Solar altitude model**: Single cosine over the full 24h (peak +62° at 13:00 solar noon, trough -62° at 01:00 solar midnight) so midnight is the true polarity minimum — production uses Astronomy Engine real altitude, this is only the prototype's stand-in.
6. **Widget degradation sanity check**: The composition's reliance on pure vector `Canvas`/`Path` shapes, no rasters, and no Metal maps directly onto the pure-SwiftUI WidgetKit constraint from [010](./010-standby-widgetkit-degradation.md) — the same geometry constants port to SwiftUI `Canvas`.

**Prototype asset**: [prototypes/011-dial-prototype.html](../../prototypes/011-dial-prototype.html) (open in any browser; time slider sweeps day→night, weather presets drive the Condition Hand, locale toggle tests EN/简中/繁中, Leap Month + Always Dark toggles stress-test the aperture and OLED mode).
