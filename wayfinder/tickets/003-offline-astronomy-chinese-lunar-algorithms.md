---
id: "003"
title: "On-device offline astronomy and Chinese lunisolar calendar algorithms"
parent: map-001
labels:
  - wayfinder:research
status: closed
assignee: research-agent
blocked_by: []
---

## Question

Which primary-source offline algorithms and Apple Foundation APIs accurately compute solar/lunar ephemerides and the full Chinese lunisolar calendar on iOS/iPadOS without network access? Verify:

- Solar and lunar ephemeris: accuracy and complexity of Jean Meeus (*Astronomical Algorithms*) / NOAA solar equations / USNO algorithms (and well-vetted Swift packages if any) for sunrise, sunset, civil/nautical/astronomical twilight, solar altitude/azimuth, moon illumination fraction, lunar phase angle, and moonrise/moonset, including high-latitude polar edge cases.
- Chinese lunisolar calendar: what `Foundation.Calendar(identifier: .chinese)` natively provides (lunar year/month/day, `isLeapMonth`, 60-year sexagenary cycle / Gan-Zhi, localization in English / Simplified Chinese / Traditional Chinese) and what it omits.
- Exact 24 Solar Terms (Jieqi): how to compute exact apparent solar longitude multiples of 15 degrees offline (in CST/UTC+8 standard per Purple Mountain Observatory GB/T 33661-2017 vs user local timezone) and whether Gan-Zhi day/hour pillars and zodiac year boundary rules (Lichun vs Lunar New Year) have canonical conventions to expose in design decisions.

## Resolution

**Full report:** [`003-offline-astronomy-chinese-lunar.md`](../../research/003-offline-astronomy-chinese-lunar.md)

### Key Verified Findings

- **Offline Ephemeris Core (Recommended):** Embed **Don Cross's Astronomy Engine (`cosinekitty/astronomy` v2.1.19)** as a zero-dependency MIT C target in SwiftPM (`astronomy.c` 481 KB + `astronomy.h` 64 KB). It uses truncated VSOP87 + NOVAS C 3.1 + Montenbruck–Pfleger lunar theory + Espenak–Meeus $\Delta T$ ($\le 1'$ accuracy vs. JPL Horizons/NOVAS), natively computes sunrise/sunset, all three twilights ($-6^\circ/-12^\circ/-18^\circ$), topocentric alt/az, moon phase/illumination, moonrise/moonset, polar day/night (`ASTRO_SEARCH_FAILURE`), and arbitrary solar ecliptic longitude (`Astronomy_SearchSunLongitude` in true ecliptic of date, ECT). Add ~25 LOC pure Swift for lunar bright-limb position angle $\chi$ (USNO Taylor et al. 2011 Eq. C.4) and parallactic angle $q$ (Meeus Eq. 14.1) so lunar tilt ($\chi - q$) renders accurately in both hemispheres. (`openwatersio/almanac` is a pure-Swift 6 MIT alternative with built-in `moonOrientation`, but is pre-1.0, bounded to 1950–2100, and lacks arbitrary solar-longitude search; `SwiftAA` adds 31 MB C++ and a non-OSI AA+ license; `Solar` lacks Moon and alt/az.)
- **Apple `Foundation.Calendar(identifier: .chinese)` Limitations:** Empirically verified on Darwin (ICU4C `chnsecal.cpp` + `astro.cpp`): provides `era`, `year` (1..60 cyclic), `month`, `day`, `isLeapMonth`, with internal astronomy pinned to `UTC+8` mapped onto `cal.timeZone`'s civil date. However, it omits **24 Solar Terms**, **Gan-Zhi day/month/hour pillars**, and **12 Zodiac animals**; formats English leap months awkwardly as `"Sixth Monthbis"` / `"Mo6bis"`; drops `hanidays` (`初一`..`廿九`) when using `dateFormat` templates; and suffers from ICU low-precision ephemeris bugs (`day = 0` empirically reproduced on `2057-09-28` and `2097-08-07`, 1-day shift on `2089-09-04`).
- **24 Solar Terms & GB/T 33661-2017:** Defined by Purple Mountain Observatory as exact instants when the Sun's apparent geocentric ecliptic longitude (true equinox of date) hits multiples of $15^\circ$, evaluated in Beijing Time (UTC+8) to 1-second standard precision (1900–2100). `Astronomy_SearchSunLongitude` hits sub-minute ($\sim 1\text{–}5\text{ s}$) offline accuracy and enables a ~150-line Swift GB/T 33661-2017 Chinese calendar engine synchronized with the dial's Moon phase, paired with custom EN / zh-Hans / zh-Hant formatters.
- **Gan-Zhi & Zodiac Conventions:**
  - **Year & Zodiac:** GB/T 33661-2017 anchors `1984-02-02 00:00 CST` = 甲子年 / Rat, transitioning at **Lunar New Year (正月初一)** (mainstream default); traditional BaZi transitions at **Lichun ($\lambda_\odot = 315^\circ$)** (optional Settings toggle).
  - **Day Pillar:** Unbroken 60-day cycle anchored to `1949-10-01` = 甲子日 via `((JDN + 49) % 60 + 60) % 60`, changing at 00:00 midnight.
  - **Month / Hour Pillars:** Five Tigers (五虎遁; Jieqi-bounded System 2 avoids leap-month ambiguity) and Five Rats (五鼠遁).

### Decision Inputs for Spec

1. Adopt **Astronomy Engine (C SwiftPM target)** + ~25-LOC Swift lunar-tilt helper + ~150-LOC Swift GB/T 33661-2017 lunar/Jieqi/Gan-Zhi layer with custom EN/zh-Hans/zh-Hant formatters.
2. Decide Moon orientation mode: true local sky tilt ($\chi - q$) vs. traditional fixed horological moonphase (or Settings toggle).
3. Decide overseas timezone UX for lunar date & 24 Solar Terms (UTC+8 structural calendar mapped to local civil date vs. strict UTC+8 display) and whether to expose a Lichun vs. Lunar New Year zodiac boundary toggle.
4. Drive continuous day/night dial transform from instantaneous solar altitude $a_\odot(t)$ and handle nullable daily rise/set/twilight events for polar day/night and skipped moonrise days.
