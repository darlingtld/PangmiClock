---
id: "038"
title: "Keeper Carriage geometry, hour-hand pointer tip, and physical layer ordering"
parent: map-006
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by: []
---

## Question

Lock the exact structural geometry and draw-order contract that physically welds the **Keeper Carriage** and **Temperature Keeper** into the Hour Hand across all 360 degrees:

1. **Radial placement and pointer tip**: Where along the Hour Hand radius (`R`) should the Carriage pivot live (replacing the current `0.47R` tip overhang), how far should the unobstructed Hour Hand pointer tip extend beyond the Carriage, and how should the Carriage diameter scale across iPhone (`.app`), iPad large dial (`R >= 330`), Large widgets (`.widgetFull`), and Small/Medium/StandBy widgets (`.widgetCompact`)?
2. **Backplate and front-lip occlusion**: How is the Carriage split into a rear cradle (drawn behind the Keeper) and a foreground bezel/lip/clasp (drawn in front of the Keeper's lower hem/feet/legs), and how should contact shadows clip strictly onto the Hour Hand and Carriage surfaces instead of floating in open dial space?
3. **Physical layer ordering with the Minute Hand**: Now that the Hour Hand + Carriage + Keeper form one physical assembly, should they render together on the Hour Hand layer (allowing the Minute Hand to sweep cleanly over the Keeper during crossings, with optional gentle translucency or micro-ducking), and how should `PrintingPlacement` obstacles and `keeperHitTarget` reflect the new geometry?
4. **Thermal continuity**: How do frost rime, ice crust, and heat aura (`HandPainter` / `ThermalDecor`) carry across the Carriage so cold and hot days treat the hand and Carriage as one physical piece?

## Resolution

Locked structural geometry and draw-order contract for the **Keeper Carriage**:

1. **Radial placement and exposed pointer tip**:
   - Move the Carriage center inward from the old `0.47R` overhang to the thick load-bearing mid-section of the Hour Hand: `0.38R` on full dials (`.app` iPhone/iPad and `.widgetFull`), and `0.34R` on compact widgets (`.widgetCompact`).
   - Extend the unobstructed Hour Hand pointer tip beyond the Carriage to `0.56R` on full dials and `0.60R` on compact widgets (still leaving generous clearance inside the `0.735R` numeral ring and `0.76R` Minute Hand).
2. **Two-pass occlusion and surface-clipped contact shadow**:
   - Draw the Carriage in two passes sandwiching the Temperature Keeper: **rear cradle / backplate** welded to the Hour Hand blade → **Temperature Keeper** (with contact shadow strictly clipped onto the Carriage seat and Hour Hand blade rather than floating in open dial space) → **front lip / clasp** overlapping the lower `15%..20%` of the Keeper's feet/hem.
   - Exception for seated `sitSwing` vignette: the Keeper's swinging legs render in front of the front lip so the figure convincingly dangles its legs over the Carriage rim.
3. **True physical watch stack**:
   - Render the entire Hour Hand assembly (`Hour Hand blade → Carriage rear → Keeper → Carriage front`) together on the Hour Hand layer, beneath the Minute Hand and Weather Second Hand.
   - **Option A (Physical Watch Stack)**: the Minute Hand sweeps solidly across the top with its subtle cast shadow during hourly crossings, establishing genuine horological depth.
4. **Thermal continuity and single-source-of-truth geometry**:
   - Frost rime, ice glints, and high-heat copper aura (`HandPainter` / `ThermalDecor`) apply across both the Hour Hand blade and the Carriage rear/front structure so they read as one physical material.
   - `keeperGeometry(hourDeg:)` remains the single source of truth feeding `PrintingPlacement` obstacles (expanded to cover Carriage + lower plaque), all `Glass*.swift` exclusion zones, and `keeperHitTarget`.
