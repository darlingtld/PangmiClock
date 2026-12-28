---
id: "018"
title: "Liquid Glass Gallery Horology .icon concept prototypes"
parent: map-002
labels:
  - wayfinder:prototype
status: closed
assignee: lingda_tang
blocked_by:
  - "017"
---

## Question

Build 3–4 structurally distinct **Gallery Horology** Liquid Glass `.icon` concept variants (using the verified `.icon` schema from [Icon Composer .icon bundle schema, ictool renditions, XcodeGen wiring, and iOS 18 compatibility](./017-icon-composer-schema-xcodegen-ios18.md)), render every variant through Apple's real `ictool` across **Default**, **Dark**, **Clear**, and **Tinted** renditions plus a Home Screen scale comparison sheet (large showcase, 60pt Home Screen, 40pt Spotlight, 29pt Settings), and review with the user to lock the winning design and optical tuning.

Specifically test and compare:

- Layer stack composition: how open floating layers (twilight Sky Dome gradient fill, Sun/Moon & hairline horizon, Chapter Ring indices, faceted Main Hands + subtle **Temperature Keeper** silhouette on the 10h Hour Hand tip, vermilion Weather Second Hand & center pinion) catch live Liquid Glass refraction, depth, and specular rim lighting.
- Distinct artistic directions within Gallery Horology (e.g. deep observatory enamel with gilded horizon arc vs luminous smoked-glass chapter ring with jewel-like Sun/Moon discs vs sculptural relief hands with atmospheric twilight crescent sweep).
- Default (deep twilight enamel) vs Dark (deeper obsidian night with BGW9 **Lume**) polarity, plus Clear and Tinted legibility without muddy edges or crushed contrast.
- Whether the **Temperature Keeper** silhouette reads cleanly as an unmistakable cameo at full size and dissolves cleanly into a refined finial at small icon sizes.

## Resolution

Built four structurally distinct Gallery Horology Liquid Glass `.icon` bundles via [`../../prototypes/018-icon/generate.py`](../../prototypes/018-icon/generate.py) and inspected all 14 real `ictool` renders per variant (Gen 27 × 6 renditions, Gen 26 Default/Dark, and 60pt/40pt/29pt Home Screen sizes on three wallpapers) in [`../../prototypes/018-liquid-glass-icon-prototype.html`](../../prototypes/018-liquid-glass-icon-prototype.html).

1. **Winner: Variant D (Celestial Orrery)** — concentric floating glass orbit rings with the jewel Sun on the outer gilded ecliptic ring (`r=423`, `128°`), silver crescent Moon on the pearl lunar orbit (`r=308`, `232°`), inner astrolabe ring (`r=186`), faceted gold Dauphine **Main Hands** at `10:10` with a cobalt **Thermal Spine** inlay, vermilion **Weather Second Hand** at `168°`, and subtle starfield + soft warm Sun corona (`glass: false`) over the twilight-enamel **Sky Dome** gradient.
2. **Temperature Keeper scale**: Enlarged ~1.4× (`156px` on the `1024×1024` artboard, perched at `0.96 × hour_len` on the 10h Hour Hand tip) with pearl-track clearance behind both the Moon (`218°..246°`) and Keeper (`295°..326°`) so he reads clearly as a figure even at 60pt and 40pt Home Screen sizes.
3. **Critical Gen 26 Dark fix discovered during prototyping**: Applying `fill-specializations: {solid: LUME}` to stroked `<circle fill="none" stroke="..."/>` rings flooded the interior of the outer orbit into a solid pale disc under `--design-generation 26`. Converting every ring, hour tick, and Thermal Spine to filled geometry (`fill-rule="evenodd"` annular paths, individual pearl `<circle>` dots, and rotated `<rect rx>` capsules) eliminated the flood completely across both Gen 26 and Gen 27.
4. **Locked Liquid Glass material stack** (4 groups front-to-back, zero `ictool --export-intermediate-representation` diagnostics):
   - `Hands` (`individual`, `specular: automatic` / Dark `inside`, `translucency: 0.14`, `refractivity: 0.35/0.30`, `shadow: neutral 0.55`): `Second` (vermilion, Tinted `0.96`) + `Hands` (gold + cobalt Thermal Spine + Keeper, Dark BGW9 Lume `0.84,0.95,1.0`, Tinted `0.96`).
   - `Bodies` (`individual`, `specular: outside`, `translucency: 0.12`, `refractivity: 0.55/0.50`, `shadow: layer-color 0.50`): `Sun` (Tinted `0.96`) + `Moon` (Tinted `0.72`).
   - `Orbits` (`combined`, `specular: automatic`, `translucency: 0.32`, `refractivity: 0.40/0.38`, `shadow: neutral 0.35`): `Orbits` (Dark BGW9 Lume, Tinted `0.48`).
   - `Sky` (`specular: off`, `shadow: none`, `glass: false`, hidden in Tinted): `Stars` + `Halo`.
   - Root `fill-specializations`: Default indigo-to-obsidian twilight (`0.13,0.17,0.39` → `0.02,0.03,0.08`); Dark deep obsidian (`0.035,0.04,0.10` → `0.0,0.0,0.02`).
5. **Rejected variants** (retained in `prototypes/018-icon/` for primary-source reference): A (Observatory Enamel — busier at 29pt), B (Smoked Crystal Ring — heavy torus), C (Sculptural Relief — poster-like sweep).
