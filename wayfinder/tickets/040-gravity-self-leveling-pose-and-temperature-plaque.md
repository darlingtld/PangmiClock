---
id: "040"
title: "360-degree gravity self-leveling, pose coupling, and integrated temperature plaque"
parent: map-006
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "038"
---

## Question

Specify how the **Keeper Carriage**, the **Temperature Keeper**'s poses, and the printed air-temperature reading behave physically around the full 12-hour clock face and during user interaction:

1. **Gravity self-leveling and mechanical motion**: How does the Carriage stay upright under gravity across 12h/3h/6h/9h and oblique angles, and what subtle damped pendulum swing or spring response should trigger during fast bezel Time-Scrubbing, direct Keeper taps (`tapBounce`), and minute-boundary micro-settlement?
2. **Pose and vignette coupling to the Carriage**: How do standing, seated leg-swing (`sitSwing` — legs dangling cleanly over the front lip!), peering, warming up with cocoa, dozing, and umbrella holding anchor inside the Carriage so feet, coat hem, and props never clip awkwardly through the front rim or hour-hand blade?
3. **Integrated temperature plaque**: Where and how is the air temperature (`22°` / `--°`) inscribed onto the Carriage's lower cartouche/arc (typography, contrast across light porcelain and dark obsidian, daytime vs Lume night legibility, and zero overlap with the pinion cap or Chapter Ring at 6h/12h), and when is it hidden (e.g., `.widgetCompact`)?

## Resolution

Locked 360-degree gravity self-leveling, vignette pose coupling, and integrated temperature plaque contract:

1. **Gravity self-leveling and damped pendulum response**:
   - The **Keeper Carriage** hangs from a center pivot at `0.38R` (`0.34R` compact), remaining strictly upright under gravity (`0°` baseline) at every hour around the dial.
   - **Live steady ticking (`.live`)**: calm horological stillness with at most subtle ±0.8° breathing sway.
   - **Active Time-Scrubbing (`scrubPulse > 0`)**: damped pendulum swing coupled to bezel scrub motion, capped at ±14° and settling smoothly back to `0°` over 0.65 s on release.
   - **Direct Keeper tap (`tapBounce`)**: crisp downward seat dip (`2%..3%` of Keeper size) plus a rapidly damped ±4° oscillation on landing.
   - **`.still` / `.snapshot` / `mono`**: pendulum angle locked strictly to `0°`.
2. **Two-layer vignette & prop coupling**:
   - Split Keeper rendering around the Carriage front lip into a **cradled body layer** (behind front lip) and a **foreground over-lip layer** (in front of front lip).
   - Standing, hopping, stretching, dancing, umbrella-holding, warm-cup sipping, snowball tossing, spyglass peering, and dozing nest cleanly inside the Carriage with the front lip overlapping the bottom `15%..20%` of shoes/hem and contact shadow shrinking smoothly during hops.
   - During `sitSwing`, the Keeper perches on the front lip upper edge while both swinging shins and shoes render in the foreground over-lip layer, dangling naturally outside the Carriage rim.
   - `snowman` bottom sphere seats naturally inside the curved cradle; `melting` fan and `popsicle` clear the front lip cleanly.
3. **Integrated lower temperature plaque**:
   - Replaces the old floating text label with a horizontal micro-plaque cast directly onto the underside of the Carriage front lip (`0.76 * size` wide × `0.30 * size` tall, monospaced semibold digits at `size * 0.23`).
   - Plaque trim and fill follow all 5 `HandStyle` modes (Observatory curved metallic cartouche, Ink Brush xuan-paper tag, Oil Painting warm-umber impasto plaque, Art Deco chamfered brass plate, Bauhaus crisp geometric bar).
   - High-contrast dark ink by day and silver / subtle BGW9 Lume by twilight/night; safely clears the `0.042R` center pinion cap and `0.735R` numeral ring across all 360°; hidden on `.widgetCompact`.
