---
id: "053"
title: "Interactive HTML prototype for Watch Dial (40-49mm, Always-On) and Watch Complication slots"
parent: map-008
labels:
  - wayfinder:prototype
status: closed
assignee: lingda_tang
blocked_by:
  - "050"
  - "051"
---

## Question

Build a throwaway, zero-build interactive HTML Canvas prototype under `prototypes/053-apple-watch/` to visually inspect and lock wrist-scale legibility before touching Xcode or Swift code:

1. **True-to-scale Watch Dial simulator (40mm, 45/46mm, 49mm Ultra)**:
   - Render side-by-side watch case bezels with a live toggle between **wrist-up active** and **Always-On (`isLuminanceReduced`)** dimmed states, plus day/twilight/night, weather extremes (clear, rain, snow, storm, wind), and feels-like extremes (`-10°C` to `38°C`).
   - Interactive Digital Crown scrubber (hourly forecast scrub + Almanac Scrub toggle + live snap-back) and 2 to 3 visual density variants (`?variant=A|B|C`) testing Chapter Ring tick density, Thermal Arc + Forecast Ring readability, Keeper Carriage size, and compact `en`/`zh-Hans`/`zh-Hant` Dial Printing.
2. **Watch Complications & System Watch Face gallery**:
   - Render `accessoryCircular`, `accessoryCorner`, `accessoryRectangular`, and `accessoryInline` mounted inside mock **System Watch Faces** (Infograph, Modular, California/Meridian) plus a watchOS 11 Smart Stack card, with a live toggle across `.fullColor` and `.accented` rendering modes (watchOS does not support `.vibrant`) and free vs Observatory Pass states.
3. Review with the user, tune proportions, and lock the winning variant.

## Resolution

**Selected: Variant A — Balanced Wrist Horology** ([`prototypes/053-apple-watch/index.html?variant=A`](../../prototypes/053-apple-watch/index.html?variant=A)).

Validated visual and geometry findings carried forward into `DialKit` and `PangmiClockWatch`:

1. **Winning wrist-scale hierarchy (Variant A)**:
   - Full circular radius (`R = min(w, h) / 2`) across 40mm (`R = 81 pt`), 46mm (`R = 104 pt`), and 49mm Ultra (`R = 102.5 pt`) with 12 applied hour batons + 60 minute ticks, `1.5x` Thermal Arc (`0.880R`) & Forecast Ring (`0.908R`), `1.35x` Keeper Carriage + Resident, 2-line compact Dial Printing (`en`, `zh-Hans`, `zh-Hant`), Keeper-bust circular complication (`PangmiWatchKeeper`), and pure-black monochrome Always-On (`isLuminanceReduced`).
2. **Prototype visual catches fixed & locked**:
   - **Daylight Keeper temperature plaque contrast**: Plain white temperature numerals washed out over pale porcelain day plates at 40mm; locking a dark rounded pill backing (`rgba(18,23,32,0.92)` with a hairline gold stroke) directly beneath the Carriage keeps whole-degree readings crisp on every plate luminance.
   - **Split Horological Card row 3 layout**: Inline `+2h 23°` labels collided across 4 columns inside `accessoryRectangular` (`162–198 pt`); locking stacked columns (bold temperature `23°` over smaller `+2h` offset beneath each thermal/rain color bar) eliminates horizontal overlap across all watch sizes and Smart Stack cards.
3. **Curated Living Hands subset on Watch Dial (fog cleared)**:
   - Watch Dial defaults `HandForm` to **Classic** and exposes only the **4 wrist-legible Living Hands** in Watch Settings: `starStream`, `livingBranch`, `koiStream`, and `brassExpress`. Dense tiny-character forms (`marchingCrowd`, `pangmiParade`, `windLeaves`) remain iPhone/iPad-only and fall back cleanly to `.classic` on Watch.
