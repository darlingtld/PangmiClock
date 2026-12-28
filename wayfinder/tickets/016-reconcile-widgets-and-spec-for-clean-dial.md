---
id: "016"
title: "Reconcile WidgetKit/StandBy degradation, Metal shaders, and final SPEC.md for clean dial"
parent: map-001
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "015"
---

## Question

Using the validated clean-dial design from [Clean-dial encoding: hinting weather, sun/moon, and calendar via hands and background](./014-clean-dial-hands-and-background-encoding.md) and [Clean-dial hands-and-background interactive visual prototype](./015-clean-dial-hands-background-prototype.md):

- Reconcile [StandBy and Home Screen WidgetKit degradation and refresh strategy](./010-standby-widgetkit-degradation.md) so Small, Medium, Large, Extra-Large, StandBy full-color, StandBy Night Mode (`.vibrant` red tint), Always-On, and `.accented` Tinted/Liquid Glass modes express the clean-dial hand and background cues cleanly without sub-dials (especially how hue-based or atmospheric cues stay readable in monochrome red Night Mode).
- Reconcile `DialLayout`, the full-screen Metal `ShaderLibrary` post-processing layer vs pure-SwiftUI WidgetKit `Canvas` rendering, and the VoiceOver / Increase Contrast accessibility contract in [SwiftUI + Metal rendering, battery, and App Store architecture spec](./012-swiftui-metal-architecture-spec.md).
- Decide how the **Temperature Keeper** degrades in each widget family and in StandBy Night Mode red tint (silhouette-only figure? omitted on Small?), and how the Keeper is drawn in pure SwiftUI `Canvas` (vector paths vs bundled vector assets).
- Pick the fix for the below-horizon Sun/Moon drifting under the 6h Dial Printing (hide inside the printing band, or move printing to `CY + 0.36R`).
- Reconcile **Open-Meteo licensing vs monetization** (from Tickets `009` and `013`): decide between (A) shipping 100% free with optional voluntary tip jar on Open-Meteo Free (`api.open-meteo.com`, zero API key) or (B) keeping Observatory Pass paid monetization with Open-Meteo Commercial (`customer-api.open-meteo.com`, $29/mo+, addressing API key / concurrency constraints).
- Update `spec/SPEC.md` so it reflects the final clean-dial + Open-Meteo specification end-to-end as the single build-ready handoff.

## Resolution

All seven recommendations accepted. [spec/SPEC.md](../../spec/SPEC.md) was rewritten end to end and is now the single handoff.

1. **Monetization**: keep the paid Observatory Pass on **Open-Meteo Commercial** (`customer-api.open-meteo.com`, from ~$29/mo). The key ships in the binary. Risk is limited to quota abuse, which the 36 calls/day per-device cap bounds. Rotate the key each major release. The free tier makes zero calls and shows the gray Keeper. Exact plan volumes are still to confirm on Open-Meteo's pricing page.
2. **Keeper per family**: full Keeper on Large and Extra-Large. Simplified Keeper (head, hat or snowball, one prop) on Small and Medium. StandBy draws the simplified Keeper larger. He is never omitted.
3. **Night Mode and Always-On**: single-tone outline silhouette, `.widgetAccentable()`. Silhouette shape carries the temperature band. Spine color dropped. Forecast Ring solid for rain, dashed for snow.
4. **Condition without a second hand**: Keeper props everywhere: umbrella (rain), snow dusting (snow), startled pose (storm), sunglasses (clear and above 25°C). The second hand keeps its motif in the full-screen app.
5. **Drawing method**: bundled layered vector assets (body/outfit, expression, prop, plus silhouette and simplified sets) resolved in `Canvas`. `KeeperState` in `DialGeometry` picks the layers.
6. **Sun/Moon under the printing**: a body fades to 0% while it intersects the printing band (`CY + 0.35R..0.59R`, `±0.30R`).
7. **Rendering split and VoiceOver**: ambient weather drawn in `Canvas` at the active frame-rate tier, frozen under Reduce Motion. Widgets get a static Sky Dome per entry plus faint static texture on Large and Extra-Large only. The VoiceOver summary leads with the Keeper.
