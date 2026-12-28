---
id: "004"
title: "Signature dial aesthetic and horological visual language"
parent: map-001
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by: []
---

## Question

What horological design language defines the app's single signature dial? Settle:

- Physical horological inspiration and materiality (e.g., classical observatory regulator, haute horlogerie astronomical enamel/guilloche, modern Bauhaus meteorological instrument, or brushed metallic architectural timepiece).
- Main hand geometry, counterweights, sweep-second motion (mechanical 8Hz beat vs silky 120Hz continuous sweep vs deadbeat 1Hz), and physical lighting/shadow direction.
- Typography system that pairs cleanly across English, Simplified Chinese, and Traditional Chinese markings on the dial without visual friction.
- How the dial's Day/Night Transformation shifts surface finish, indices, shadows, and luminous lume across daylight, golden hour, civil/nautical/astronomical twilight, and night.

## Resolution

Locked the visual and material specification for the single signature **Dial**:

1. **Archetype & Materiality**: **Contemporary Observatory Instrument** — matte porcelain/warm-ivory surface in bright daylight shifting seamlessly to deep obsidian-midnight at night, engineered for multi-complication legibility and clean down-scaling to pure-SwiftUI WidgetKit/StandBy.
2. **Framing**: Frameless circular **Dial** bounded by a narrow, angled metallic **Rehaut** (no watch case, lugs, or straps). Outside the **Rehaut**, a quiet solar-synced ambient vignette shifts from warm stone-gray in daylight to muted twilight slate and pure `#000000` OLED black at night and in Always-Dark mode.
3. **Chapter Ring & Indices**: Applied metallic baton hour indices (double baton at 12, cleanly interrupted where complications sit) inside a fine railroad minute track with discreet 5-minute tabular numerals (`05..60`). No oversized 1-12 Arabic numerals so the interior remains open for complications and CJK/English apertures.
4. **Main Hands & Motion**: Faceted two-tone Dauphine/Lance hour and minute hands plus a slim counterbalanced sweep-second hand with an **8Hz hi-beat mechanical sweep** (fits inside the 15-30Hz passive desk thermal budget; automatically steps down to 1Hz deadbeat in Low Power Mode).
5. **Color Discipline & Lume**:
   - **Main Hands**: Thermally blued steel in daylight, transitioning to satin rhodium with ice-blue BGW9 **Lume** across twilight and night.
   - **Primary Accent**: **Observatory Vermilion** reserved strictly for primary meteorological **Complication Hand** pointers and the sweep-second tip.
   - **Celestial Accent**: Muted warm gold reserved for solar elements inside the **Celestial Indicator**.
6. **Typography (EN / zh-Hans / zh-Hant)**: Precision tabular numerals for time indices and weather scales; crisp sans/PingFang for micro-labels and gauge markings; refined Serif (Latin) / Songti (CJK) for Gregorian date, Chinese lunar date, and Solar Term **Apertures**.
7. **Physical Lighting & Day/Night Transformation**:
   - Continuous polarity shift driven by real-time solar altitude (warm ivory daylight -> amber-warmed golden hour -> cool slate-indigo twilight -> deep obsidian midnight with BGW9 **Lume**), plus an optional **"Always Dark"** lock in Settings for bedside OLED use.
   - Fixed horological studio key light at ~10:30 elevation whose color temperature and shadow softness track solar altitude, enhanced in full-screen Metal mode with subtle CoreMotion device-tilt specular glint on faceted hand bevels (disabled under Reduce Motion).
