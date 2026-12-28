---
id: "039"
title: "Five-style Keeper Carriage craftsmanship and Keeper brushwork assimilation"
parent: map-006
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "038"
---

## Question

Define the exact visual craftsmanship of the **Keeper Carriage** and the matching **Temperature Keeper** rendering treatment for each of the five `HandStyle` modes so the figure and Hour Hand read as work by the same artisan:

1. **Per-style Carriage architecture**: Specify the backplate, pivot ring/joinery into the Hour Hand blade, and front lip for each style:
   - `Observatory` (thermally blued steel / satin rhodium tourbillon-style gimbal ring with beveled chamfer and BGW9 Lume pip)
   - `Ink Brush` (organic calligraphy branch / auspicious cloud cradle flowing out of the dry-brush ink stroke with seal-red accent)
   - `Oil Painting` (thick impasto palette-knife cradle with warm umber ridge and painted specular flecks)
   - `Art Deco` (stepped polished brass / enamel alcove matching the skyscraper tiers)
   - `Bauhaus` (flat geometric primary disc socket with crisp architectural border)
2. **Keeper style assimilation without losing outfit legibility**: How should `KeeperRenderer`'s `Pen` (outlines, shading gradients, highlights, and stroke textures) adapt per `HandStyle` while keeping all 7 temperature outfits (snowman through melting straw-hat) instantly recognizable from across a room?
3. **Widget and StandBy monochrome degradation**: How does each style's Carriage simplify on `.widgetCompact` and collapse to crisp white-on-black horological outline on StandBy monochrome (`mono == true`)?

## Resolution

Locked five-style **Keeper Carriage** craftsmanship and **Temperature Keeper** brushwork assimilation contract:

1. **Style-native Carriage architecture (rear cradle, blade joinery, front lip)**:
   - **`Observatory`**: twin blued-steel / satin-rhodium fork arms branching off the Dauphine blade into a tourbillon-style double gimbal ring; beveled metallic rear arc; chamfered curved front bar centered with a twilight-activated BGW9 Lume pip.
   - **`Ink Brush`**: calligraphic ink pause at `0.38R` branching into an upward dark-ink bough + soft xuan-paper cloud wash backplate; dry-brush ink stroke front lip hugging the Keeper's hem; tiny vermilion temperature-seal accent on the side.
   - **`Oil Painting`**: palette-knife impasto paint platform built straight from the warm umber brushstroke blade; textured ochre rear ridge; short curved Thermal Spine brushstroke front lip accented with 2-3 specular paint flecks.
   - **`Art Deco`**: symmetrical stepped brass alcove expanding off the skyscraper second tier; Thermal Spine enamel backplate; stepped brass front rail with crisp sunburst engraving lines.
   - **`Bauhaus`**: moves the signature Bauhaus Thermal Spine primary disc to `0.38R` as the rear socket while the crisp rectangular tip extends cleanly to `0.56R`; sharp geometric semi-ring border + flat primary crossbar front lip.
2. **Moderate Keeper `Pen` assimilation (color-preserved temperature legibility)**:
   - All 7 temperature outfits retain their instant room-distance color recognition while `KeeperRenderer.Pen` adapts stroke/shading per `HandStyle`:
     - `Observatory`: refined enamel-automaton finish with soft edges and subtle metallic ambient sheen.
     - `Ink Brush`: slightly modulated ink-wash contour lines with gentle desaturation and subtle dry-ink edge bleed.
     - `Oil Painting`: warm umber outline with 2-3 short impasto highlight strokes across coat and head.
     - `Art Deco`: fine dark-gold rim outline with crisp faceted highlight/shadow accents.
     - `Bauhaus`: flat solid primaries (no spherical gradients) with crisp uniform geometric black/white outlines.
3. **Graceful surface degradation**:
   - **`.widgetCompact`**: retains each style's primary recognizable silhouette (ring, ink bough, impasto arc, stepped frame, primary disc) and clean front lip, omitting fine bevels, engravings, and specular flecks so small widgets stay razor-sharp.
   - **StandBy monochrome (`mono == true`)**: pure uniform white outline for the Carriage rim and front lip paired with the existing black-fill / white-outline Keeper silhouette.
