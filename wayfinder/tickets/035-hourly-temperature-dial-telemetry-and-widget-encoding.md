---
id: "035"
title: "Hourly temperature encoding on the Dial perimeter, Telemetry panel, and Widgets"
parent: map-005
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "033"
---

## Question

Informed by [Fine-grained temperature data model, 15-minute resolution, fallback, and quota policy](./033-fine-grained-temperature-data-model-and-quota.md), lock how current fine-grained temperature and upcoming hourly temperature trends appear on every surface without breaking the clean, sub-dial-free **Dial**:

- **Dial perimeter hourly thermal cue**: Define how the outer **Chapter Ring** encodes `+11h` upcoming temperature changes alongside the precipitation **Forecast Ring** (geometry, width, color scale, overlap/priority when rain or snow is also forecast, pale porcelain day vs obsidian night contrast, Always Dark, and StandBy `.vibrant`/`.accented` degradation), and coin the canonical glossary term in `GLOSSARY.md`.
- **Precision & freshness formatting**: Lock whole-degree display on the **Temperature Keeper** (`18°`) vs `0.1°` + active 15-minute slot / relative freshness formatting in **Telemetry** (localized across English, Simplified Chinese, and Traditional Chinese).
- **Hourly temperature strip in Telemetry and Widgets**: Define the exact hourly temperature strip/row layout (hour count, spacing, air vs feels-like, condition icon/motif, high/low anchor) across iPhone Telemetry Sheet, iPad Landscape Column, iPad Portrait Row, Medium Widget, and iPad Extra-Large Widget—while keeping Small and StandBy widgets pure and uncluttered.

## Resolution

Locked the visual encoding, numeric precision rules, canonical terminology (`Thermal Arc` added to `GLOSSARY.md`), and cross-surface hourly temperature layouts across the **Dial**, **Telemetry**, and WidgetKit families:

### 1. Dial Perimeter Hourly Warmth: **Thermal Arc** (Baseline for Prototype 036)
- **Radial separation & clearance**: Draw a fine continuous **Thermal Arc** just inside the minute track (`~0.880R`, width `~0.012R`, tapered start/end) running clockwise `+1h..+11h` ahead of the settled hour hand, using smoothstep transitions across the five **Thermal Spine** feels-like color bands.
  - Stays radially separate from the precipitation **Forecast Ring** (`0.908R`), so rain/snow arcs never hide temperature shifts.
  - Stays strictly inside the minute track (`< 0.892R`), guaranteeing zero collision with the **Rehaut** / engraved Astrolabe ticks & Solar Terms (`0.928R..0.985R`) and the 5-Style outer artistic halo (`> 0.985R`).
  - Stays strictly outside the applied hour batons (`0.785R..0.872R`).
- **Light/dark, aging, and StandBy rules**:
  - Pale porcelain day plate (`theme.darkness < 0.35`): paint opaque band colors with a subtle dark hairline underlay so frost-silver and champagne remain crisp.
  - Dark obsidian / Always Dark plate: luminous satin stroke with subtle soft halo.
  - Aging/recorded freshness fades by `1 - frame.weather.desaturation`; hidden completely when `.unavailable`, during **Almanac Scrub**, and in StandBy Night Mode / `.monochrome` (`.vibrant` / `.accented`) where only the monochrome **Forecast Ring** survives.
- **Prototype 036 comparison**: Prototype Variant A (dual-track separated **Thermal Arc** at `0.880R` — recommended baseline), Variant B (co-axial overlay inside `0.908R` with precipitation overriding), and Variant C (11 subtle hourly thermal pips at baton tips) side by side before final lock.

### 2. Temperature Precision & Active 15-Minute Slot Readout
- **Dial & Widget big numerals**: Keep whole-degree rounding (`18°`) under the **Temperature Keeper**'s feet and for primary widget temperatures so horological typography stays compact and scannable.
- **Telemetry detail readout**: Format the temperature row to `0.1°` precision for both air and feels-like temperatures with the active 15-minute slot timestamp (or full-hour timestamp for legacy/archive fallback):
  - `en`: `18.4°  Feels 16.8° (14:15)`
  - `zh-Hans`: `18.4°  体感 16.8° (14:15)`
  - `zh-Hant`: `18.4°  體感 16.8° (14:15)`

### 3. Telemetry Hourly Temperature Strip (Live, Weather Scrub & Almanac Scrub)
- **Placement**: Embedded inside the `Weather` card right below the daily low–high (`Today` / `今天` / `今天`) row.
- **Cell anatomy**: Localized hour label (`15时` / `15時` / `3 PM`), compact SF Symbol sky-condition glyph, whole-degree air temperature (`18°`), and a slim vertical or dot thermal bar normalized across the visible window's min–max range tinted by the hour's feels-like band; adds a subtle cobalt precipitation-chance label only when `precipitationProbability >= 30%`.
- **Responsive layout**:
  - iPhone **Telemetry Sheet** & iPad **Landscape Column**: horizontally scrollable strip covering up to the next **24 hours** starting from the displayed hour (6–7 columns visible at a glance).
  - iPad **Portrait 3-Card Row**: fixed compact **6-hour** strip so all three side-by-side cards maintain balanced height.
- **Scrubbing & Almanac alignment**:
  - During `-24h..+72h` **Time-Scrubbing**, the strip anchors cleanly at the scrubbed hour and shows upcoming hours available in the forecast window.
  - During **Almanac Scrub**, the strip displays recorded / prior-year hourly temperatures from the archive starting at the scrubbed hour (omitting precipitation probability).

### 4. WidgetKit Progressive Disclosure
- **Small & StandBy**: Pure **Dial** with enlarged **Temperature Keeper** and clean **Thermal Arc** (omitted in monochrome/Night Mode); zero extra text.
- **Large**: Pure full-size **Dial** with **Thermal Arc** and **Dial Printing**; no embedded text strip.
- **Medium**: Adds a compact **4-hour preview row** beneath current temperature/condition in the right-hand `InfoColumn` (next 4 whole hours with thermal color dot + whole-degree temp, e.g., `15时 18° · 16时 19° · 17时 17° · 18时 15°`).
- **iPad Extra-Large**: Adds an **8-hour horizontal temperature strip** inside `ExtraLargePanel` between the large temperature header and the telemetry grid, sharing the same visual grammar (hour, condition glyph, whole-degree temp, relative thermal bar) as **Telemetry**.
