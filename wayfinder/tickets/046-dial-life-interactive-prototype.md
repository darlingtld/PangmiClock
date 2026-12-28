---
id: "046"
title: "Interactive HTML prototype for Dial Life theater (residents, moods, rain umbrellas, minute-hand laundry)"
parent: map-007
labels:
  - wayfinder:prototype
status: closed
assignee: lingda_tang
blocked_by:
  - "043"
  - "044"
  - "045"
---

## Question

Build a throwaway, zero-build interactive HTML Canvas prototype under `prototypes/046-dial-life-theater/` to visually test and tune all new Dial Life elements before writing Swift code:

1. Interactive showcase of all 5 **Hour-Hand Residents** (Keeper, Pangmi Cat, Little Bear, Little Fox, Little Rabbit) across multiple feels-like outfits (including snow variants, parka, summer, and rain umbrella) and 2.5× macro close-up loupe.
2. Live triggers for all 4 new moods (`peekBehind` testing real behind-the-blade occlusion across 360°, `sing` with rising musical notes, `boredSleep` daytime nap + tap wake-up, `readBook`) plus upgraded rainy-day umbrella splashes & mini umbrellas on terrestrial Second-Hand Actors.
3. Live 360° Minute-Hand slider demonstrating **Minute-Hand Living Props**: sunny-day gravity-hanging laundry fading in smoothly on non-vertical angles (`|sin(minuteDeg)| >= 0.65`) and swaying with a `windSpeed` slider, breeze pinwheel/wind-chime, dusk lantern, and rain beads — plus visual verification of Hour-Hand crossing fade and Dial Printing clearance.
4. Compare 2–3 styling/density variants (`?variant=A|B|C`) and lock the winning proportion and visual balance with the user.

## Resolution

**Selected: Variant A — Storybook Horology** (`prototypes/046-dial-life-theater/index.html?variant=A`).

Validated findings carried forward into `DialKit` implementation:
1. **Winning proportion & visual balance (Variant A)**: `0.068R` laundry garment scale on `0.27R / 0.40R / 0.53R`, `1.0x` animal ear clearance around hats, and crisp `0.92` opacity musical notes / `z` bubbles stay cleanly clear of Dial Printing across all angles.
2. **Watchmaker-loupe geometry refinement caught during prototyping**: Anchoring hanging props strictly to the **lower tapered edge** of the Minute Hand (`localHalfW(frac) * |sin(minuteDeg)| + 0.004R`) and rendering the wooden clothespins in a post-blade overlay pass prevents the wide mid-section of the Minute Hand from clipping the collar of the inner garment.
3. **True behind-the-blade `peekBehind` verified**: Splitting the Hour Hand assembly into `pre-blade peek pass -> Hour blade -> Carriage rear -> cradled resident -> Carriage front & plaque -> foreground gripping paws` creates an unmistakable physical hide-and-peek illusion across 360°.
