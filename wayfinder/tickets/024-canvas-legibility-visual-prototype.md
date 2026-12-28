---
id: "024"
title: "Interactive visual prototype of Second-Hand Actors and Rim Cameos on the Observatory Dial"
parent: map-003
labels:
  - wayfinder:prototype
status: closed
assignee: lingda_tang
blocked_by:
  - "020"
  - "023"
---

## Question

Build a throwaway interactive visual prototype rendering the locked **Second-Hand Actors** from [Second-Hand Actor roster, motion archetypes, and poetic imagination bounds](./020-second-hand-actor-roster-and-motion-archetypes.md), key **Rim Cameos** from [Rim Cameo playbook, actor-specific reactions, and micro-theater pairings](./023-rim-cameo-playbook-and-actor-interactions.md), and shift transitions directly on the PangmiClock Observatory Dial so we can evaluate visual craft, motion charm, and legibility before finalizing the specification.

Specifically inspect and compare:

- **Silhouette and motion readability**: Every resident and rare **Second-Hand Actor** sweeping a full 60-second circle across both warm-ivory day porcelain and obsidian night plates (plus twilight polarity transition).
- **Scale and framing stress tests**: Compact iPhone radius (`R < 330`) vs iPad large dial, verifying crisp legibility without shrinking into unrecognizable blobs or crowding the Chapter Ring.
- **Interference check**: Full sweep clearance against all five hand styles (`Observatory`, `Oil Painting`, `Bauhaus`, `Ink Brush`, `Art Deco`), the **Temperature Keeper** (at worst-case hour angles), and **Dial Printing** (at 6h and alternate clear slots).
- **Cameo and shift feel**: Live playback of sample **Rim Cameos** and actor shift handoffs to tune speed, scale, and poetic restraint with the user.

## Resolution

Built and visually inspected the interactive prototype at [`../../prototypes/024-second-hand-actors/index.html`](../../prototypes/024-second-hand-actors/index.html) comparing three structurally distinct vector rendering treatments across all 13 **Second-Hand Actors**, 8 **Rim Cameos**, day/twilight/night plates, iPhone (`R = 170`) vs iPad (`R = 380`) scales, and all five hand styles:

- **Winner**: **Variant A (`?variant=A`, Illustrated · 绘本矢量)** — full-color layered vector illustration matching the existing Field Mouse and Puffing Wind Cloud craft, selected over Variant B (`Engraved` monoline) and Variant C (`Lume` single-tone silhouette).
- **Validated Dual-Polarity Edge Contrast Rule**: Browser testing on the warm-ivory Day Plate revealed that white/pale actors (Pond Koi, Origami Paper Boat, Paper Airplane, Shy Little Ghost, Jade Rabbit, Wind Cloud) lose silhouette punch without an edge line. Variant A locks a mandatory **dual-polarity hairline stroke**:
  - **Pale plates (`darkness < 0.5`)**: subtle dark ink hairline edge (`rgba(31, 36, 45, 0.42)`, line width `~0.045u`).
  - **Dark obsidian plates (`isDark`)**: crisp light rim stroke (`rgba(218, 228, 244, 0.68)`) plus warm self-luminous accents for nocturnal actors (Lantern Firefly, Star-Rolling Scarab orb, Mini Comet, Festival Sky Lantern).
  - **Civil twilight crossover (`-2.2°..-3.7°`)**: verified crisp legibility at `-3.0°` with zero muddy blending.
- **Scale & Clearance Verification**: Every actor stays inside the `0.58R..0.89R` outer stage band across both compact iPhone (`R = 170`, `u = 0.095R`) and large iPad (`R = 380`, `u = 0.075R`) radii and all five hand styles (`Observatory`, `Oil Painting`, `Bauhaus`, `Ink Brush`, `Art Deco`), staying completely clear of the **Temperature Keeper** (`0.47R`) and **Dial Printing**.
