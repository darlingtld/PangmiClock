---
id: "015"
title: "Clean-dial hands-and-background interactive visual prototype"
parent: map-001
labels:
  - wayfinder:prototype
status: closed
assignee: lingda_tang
blocked_by:
  - "014"
---

## Question

Build a throwaway interactive visual prototype (with 2-3 structurally distinct variants switchable via `?variant=` and a floating bottom bar) implementing the clean-dial hand and background encoding settled in [Clean-dial encoding: hinting weather, sun/moon, and calendar via hands and background](./014-clean-dial-hands-and-background-encoding.md), with zero interior sub-dials or boxed widgets.

Use the prototype to verify:

- Can a viewer read civil time instantly AND immediately infer current weather condition, temperature feel/level, approaching precipitation, day/night/sun/moon state, and Gregorian + Chinese lunar date purely from the **Main Hands** and **Dial** background?
- Which hand-hinting and background-encoding variant reads clearest across bright noon, golden hour, twilight, night, Always-Dark bedside mode, and extreme weather (clear, heavy rain, snow, storm, freezing vs heatwave)?
- Does the clean typography for Gregorian date, Chinese lunar date (including leap months), and 24 Solar Terms work cleanly across English, Simplified Chinese, and Traditional Chinese without feeling like boxed widgets?
- What exact visual parameters, contrasts, and hand proportions should freeze into `DialLayout` and the Metal shader pipeline?

## Resolution

Built [../../prototypes/015-clean-dial-prototype.html](../../prototypes/015-clean-dial-prototype.html) with four variants (`?variant=A|B|C|D`, floating switcher, arrow keys) and checked them in a real browser. Scenarios covered: noon clear, 18:55 civil-twilight rain (zh-Hans), 01:15 night snow with a leap month (zh-Hant), and 13:50 heatwave at 38°C (zh-Hans).

1. **Winner: Variant D, the Temperature Keeper.** The user chose it after rejecting the Thermal Spine alone as too plain. A small figure stands on the **tip of the hour hand** and changes with the outdoor temperature:
   - `<= 2°C`: snowman (two snowballs, carrot nose, coal eyes, top hat with vermilion band, cobalt scarf, twig arms).
   - `3..12°C`: bundled keeper (cobalt knit beanie with pom-pom, vermilion scarf, buttoned ice-blue coat).
   - `13..29°C`: content keeper (linen cap, sage vest, smiling).
   - `>= 30°C`: melting keeper (tilted straw hat, flushed cheeks, panting mouth, flying sweat beads, one hand wiping his brow, the other fanning, heat shimmer above the hat).
   - Offline or stale: muted gray keeper with a `--°` label.
   - He always stays upright, like an automaton under gravity, at every hour angle. A small horizontal temperature label sits under his feet. Size is `0.105R`, anchored at `0.47R` along the hour hand.
2. **Kept from ticket 014**: Thermal Spine inlay on the hour and minute hands (the color gives the temperature band, the Keeper adds feeling), the Weather Second Hand counterweight motif, the Sky Dome with open orbiting Sun and Moon, the +11h Forecast Ring on the Chapter Ring, and frameless Dial Printing centered at 6h (Variant A layout).
3. **Rejected variants**: B (split whisper printing, Lance hands) read thinner at arm's length. C (curved Rehaut engraving) made the leap prefix and Solar Term hard to read. Both are kept in the prototype file for reference.
4. **Fixes adopted during prototyping**:
   - Civil-twilight ink flips at `-2.2°..-3.1°` (smoothstep `0.36..0.52` of the 0° to -6° band) so text and indices never go muddy at dusk.
   - `mixHex` returns hex so alpha blending works through twilight. Production shaders take linear-RGB uniforms.
5. **Props added after ticket 016**: umbrella (rain), inside-out umbrella with wide eyes and vermilion shock lines (storm), snow piled on the hat with drifting flakes (snow), sunglasses (clear above 25°C). The status bar shows the active outfit and prop.
6. **Open item for ticket 016**: the below-horizon Moon or Sun (22% alpha) can drift under the 6h Dial Printing around 01:00 to 02:00. Ticket 016 picks the fix: hide bodies inside the printing band, or move the printing up to `CY + 0.36R`.
7. **Accessibility**: the VoiceOver summary should name the Keeper's state, e.g. "Snowman: freezing, minus 6 degrees".
