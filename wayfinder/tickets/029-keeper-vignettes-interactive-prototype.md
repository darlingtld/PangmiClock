---
id: "029"
title: "Interactive visual prototype of Temperature Keeper vignettes across all outfits and surfaces"
parent: map-004
labels:
  - wayfinder:prototype
status: closed
assignee: lingda_tang
blocked_by:
  - "026"
  - "027"
---

## Question

Build a throwaway interactive visual prototype rendering the locked **Temperature Keeper** vignettes from [Keeper Vignette repertoire, posture transformations, and outfit-aware micro-props](./026-keeper-vignette-repertoire-and-micro-props.md) and pacing/reactions from [Keeper Vignette pacing, castSeed randomization, cross-hand reactions, and priority preemption](./027-keeper-pacing-randomization-and-event-priority.md) on the PangmiClock Observatory Dial so we can evaluate animation charm, silhouette readability, and spatial clearance before finalizing the specification.

Specifically inspect and test:

- **All 6 outfits + offline across every vignette**: Verify `.snowman`, `.parka`, `.bundled`, `.content`, `.summer`, `.melting`, and `.offline`, including **Snowman** substitutions and coexistence with weather props (umbrella, inside-out storm umbrella, snow dusting, sunglasses).
- **12-hour angle stress test**: Sweep the hour hand through 12h, 3h, 6h, and 9h to confirm seated postures, stretching arms, and temporary props always look physically anchored, stay within `0.75 * keeperSize`, and never cover the air-temperature label or **Dial Printing**.
- **Surface & polarity check**: Compare warm-ivory Day Porcelain, Civil Twilight (`-3.0°`), Obsidian Night, compact iPhone (`R = 170`) vs iPad (`R = 380`), and Home Screen widget `.snapshot` / StandBy monochrome outline readability, plus live click-on-Keeper playful reaction feel.

## Resolution

Built and visually inspected the interactive prototype at [`../../prototypes/029-keeper-vignettes/index.html`](../../prototypes/029-keeper-vignettes/index.html) comparing three motion/prop treatments across all 6 feels-like outfits + offline, all 5 weather props, all 12 **Keeper Vignettes**, 12-hour angles (`12:00`, `03:00`, `06:00`, `09:00`), Day/Twilight/Night plates, iPhone/iPad/Widget/StandBy surfaces, and live click-on-Keeper hit-testing:

- **Winner**: **Variant A (`?variant=A`, Expressive Automaton · 灵动自动偶)** — full natural posture amplitude (`1.0x`), standard prop scale (`1.0x`), zero comic star cues, balancing living charm with Observatory Instrument restraint over Variant B (`Horological Restraint`) and Variant C (`Theatrical Vignette`).
- **Validated 12-Hour Seated Anchor Geometry**: Human seated drop smoothly scales with hour-hand horizontalness: `seatDrop = size * (0.14 + 0.06 * |sin(hourDeg)|) * sit` (deeper relaxed seat on horizontal 3h/9h hands, slightly tucked on vertical 12h/6h hands so swinging feet never clip the fixed temperature label below the anchor); **Snowman** squishes downward `0.08 * size * sit` with soft horizontal widening (`+14%`) and top-hat tilt.
- **Validated Dual-Polarity Micro-Prop Contrast & Clearance**: Every temporary micro-prop (terracotta mug + 2 steam wisps, snowball, brass spyglass, two-tone popsicle, bouncing raindrops, 2 faint floating `z`s) uses the dual-polarity hairline edge (`rgba(31, 36, 45, 0.42)` on pale plates, `rgba(218, 228, 244, 0.68)` on dark obsidian, clean at `-3.0°` twilight), stays inside the `0.75 * keeperSize` PrintingPlacement clearance circle, and renders cleanly on Widget full-color snapshots while StandBy `.monochrome` stays a crisp standing outline.
