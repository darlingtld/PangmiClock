---
id: "041"
title: "Interactive HTML prototype for Keeper Carriage fusion across 5 styles and 360 degrees"
parent: map-006
labels:
  - wayfinder:prototype
status: closed
assignee: lingda_tang
blocked_by:
  - "038"
  - "039"
  - "040"
---

## Question

Build a throwaway, zero-build interactive HTML Canvas prototype under `prototypes/041-keeper-carriage/` to visually test and compare the **Keeper Carriage** fusion before writing Swift code:

1. Compare at least two or three concrete structural variants side by side (e.g., open gimbal ring vs recessed gallery alcove vs tight minimal cradle) across all 5 `HandStyle` modes (`Observatory`, `Ink Brush`, `Oil Painting`, `Art Deco`, `Bauhaus`).
2. Provide live interactive controls for: 360-degree hour-hand rotation & bezel scrub pendulum damping, Minute Hand crossing occlusion check, Day/Dawn/Night sky lighting, all 7 temperature outfits + umbrella prop, active Keeper Vignettes (`sitSwing`, `warmCup`, `doze`, `tapBounce`), and iPhone vs iPad vs Compact Widget vs StandBy Mono preview scales.
3. Inspect the rendered screenshots and live browser interaction with the user to lock the winning structural variant, proportions, and brushwork level.

## Resolution

**Selected: Variant A — Tourbillon Gimbal & Style-Native Ring** (`prototypes/041-keeper-carriage/index.html?variant=A`).

Validated findings carried forward into `DialKit` implementation:
1. **Winning structure (Variant A)**: Open upper arc keeps hats, umbrellas, warm cups, and spyglasses breathing freely while the lower sculpted cradle + front lip (`0.58 * size` outer radius) delivers unmistakable horological fusion across all 5 `HandStyle` modes (`Observatory`, `Ink Brush`, `Oil Painting`, `Art Deco`, `Bauhaus`).
2. **Watchmaker-loupe geometry refinement caught during prototyping**: Seated `sitSwing` shoes initially dipped onto the upper rim of the lower temperature plaque; positioning the plaque center at `lipY + 0.31 * size` and lifting seated knees slightly (`sitDrop = 0.09`, `fy = 0.55`) keeps swinging shoes cleanly above the plaque digits across every outfit and style.
3. **True physical watch stack verified**: Minute Hand crossings in the prototype confirmed that drawing the Hour Hand + Carriage + Keeper beneath the solid Minute Hand (with subtle cast shadow) immediately eliminates the "pasted sticker" illusion.
