---
id: "007"
title: "Gregorian date and Chinese lunisolar aperture layout and localization"
parent: map-001
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "003"
---

## Question

Informed by [On-device offline astronomy and Chinese lunisolar calendar algorithms](./003-offline-astronomy-chinese-lunar-algorithms.md), how should Gregorian and Chinese lunisolar calendar data appear on the dial across English, Simplified Chinese, and Traditional Chinese? Settle:

- Which fields live permanently in primary dial apertures (Gregorian day/weekday/month, lunar month/day, leap-month indicator, active or upcoming 24 Solar Term, Gan-Zhi year/day, zodiac) vs appear only on inspect/tap or secondary reveal.
- Physical horological form for each aperture (beveled date window, big-date twin wheel, pointer-date chapter ring, solar-term sector, or curved lunisolar arc).
- Boundary conventions: GB/T 33661-2017 (UTC+8) vs local timezone for Chinese lunar day and Solar Term transitions, and Lunar New Year vs Lichun for zodiac/Gan-Zhi year switches.
- Typographic rules so CJK characters (e.g., 闰六月初八 / 閏六月初八, 惊蛰 / 驚蟄) and English strings fit the same dial proportions without awkward truncation.

## Resolution

Locked the 6 o'clock calendar **Aperture** design, localization contract, and Chinese lunisolar boundary rules:

1. **Stacked Dual Recessed Aperture at 6 o'clock**:
   - Centered cleanly between the center pinion and a shortened 6 o'clock half-baton (keeping the outer railroad minute track intact), framed in stepped metallic-chamfered recesses.
   - **Upper Aperture (Gregorian)**: Weekday + Month + Day (`FRI · DEC 25` / `周五 · 12月25日` / `週五 · 12月25日`).
   - **Lower Aperture (Chinese Lunisolar + Solar Term)**: Lunar Month + Day (with leap-month prefix when active) paired with the **current active Solar Term** every day (neutral ink across its ~15-day span, shifting to muted warm gold on the exact entry day).
   - **Hand-pass authenticity**: **Main Hands** sweep solidly over the recessed **Apertures** with realistic cast shadows (never ghosting/translucent).
   - **Secondary reveal (tap/inspect & iPad telemetry margins)**: Full four Gan-Zhi pillars (Year, Jieqi-bounded Month, Day, Hour), 12 Zodiac animal, exact Solar Term entry timestamp, and countdown to the next Solar Term.

2. **Custom EN / zh-Hans / zh-Hant Formatter (Zero ICU Quirks)**:
   - Driven by the offline Astronomy Engine + ~150-line GB/T 33661-2017 Swift calendar engine (avoiding ICU's `"Sixth Monthbis"` English leap quirk, dropped `hanidays`, and 2057/2097 `day = 0` bugs).
   - **zh-Hans / zh-Hant**: Traditional horological month names (`正月`, `二月`..`十月`, `冬月`, `腊月`/`臘月`), traditional days (`初一`..`初十`, `十一`..`二十`, `廿一`..`廿九`, `三十`), leap prefix `闰`/`閏` in restrained muted warm-gold tint (e.g., `闰六月初八 · 大暑` / `閏六月初八 · 大暑`), set on a **single horizontal Songti line**.
   - **English**: Clean horological phrasing (`11th Mo · 16`, leap `Leap 6th Mo · 18` with muted warm-gold `Leap` prefix) paired with full standard English Solar Term names (e.g., `Awakening of Insects`, `Winter Solstice`) in a **balanced two-line Serif layout** so worst-case 33-character combinations fit with zero truncation or ellipsis.

3. **Timezone & Boundary Conventions**:
   - **Lunar calendar structure**: Always computed astronomically in **Beijing Time (UTC+8)** per GB/T 33661-2017, then mapped by default onto the **user's local civil calendar date** (preserving natural overseas diaspora dates), with a Settings switch for **Strict Beijing Time (UTC+8)**.
   - **Solar Term highlight**: Highlighted on the **local civil day** containing its exact UTC astronomical instant by default (synchronized with the Strict UTC+8 Settings switch).
   - **Gan-Zhi Year & Zodiac**: Transition at **Lunar New Year (`正月初一`)** by default per GB/T 33661-2017, with a Settings toggle for traditional **Lichun (`立春`, $\lambda_\odot = 315^\circ$)**. Day pillar changes at civil `00:00` midnight; Month pillar uses Jieqi-bounded System 2 (Five Tigers) to eliminate leap-month ambiguity.
