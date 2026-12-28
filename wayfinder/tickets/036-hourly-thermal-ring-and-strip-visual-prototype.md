---
id: "036"
title: "Interactive visual prototype of Dial hourly thermal ring and Telemetry/Widget hourly strips"
parent: map-005
labels:
  - wayfinder:prototype
status: closed
assignee: lingda_tang
blocked_by:
  - "035"
---

## Question

Following the design locked in [Hourly temperature encoding on the Dial perimeter, Telemetry panel, and Widgets](./035-hourly-temperature-dial-telemetry-and-widget-encoding.md), build a throwaway interactive HTML/Canvas visual prototype (`prototypes/036-hourly-temperature/index.html`) comparing 2–3 restrained visual variants so the user can pick the clearest, most horological treatment before updating `spec/SPEC.md`:

- Test the outer **Chapter Ring** `+11h` hourly temperature encoding across porcelain day, golden hour, obsidian night, and StandBy red monochrome.
- Stress-test simultaneous overlap with the precipitation **Forecast Ring** (dry day, oncoming rain, oncoming snow, sharp afternoon-to-night cold front) and verify clearance against the Rehaut, minute track, batons, and **Dial Companions**.
- Side-by-side preview of the **Telemetry** (`0.1°` + 15-min slot + hourly temperature strip) and Medium / iPad Extra-Large widget panels across English, Simplified Chinese, and Traditional Chinese.

## Resolution

**Winner: Variant A (`Dual-Track Thermal Arc`, `0.880R`)** — reference prototype: [`prototypes/036-hourly-temperature/index.html?variant=A`](../../prototypes/036-hourly-temperature/index.html?variant=A).

### Visual Verification Verdict
- **Variant A (`Dual-Track Thermal Arc`, locked)**: Placing the continuous `+1h..+11h` **Thermal Arc** at `0.880R` (`0.012R` width on full dials, `0.017R` on compact widgets) directly inside the `0.892R..0.922R` minute track keeps it radially separate from the `0.908R` precipitation **Forecast Ring** and strictly clear of both applied batons (`0.785R..0.868R`) and the `0.928R..0.985R` engraved Astrolabe **Rehaut** / outer halo.
  - Confirmed under the Cold Front + Rain stress test (`5` simultaneous precipitation hours): zero thermal hours are obscured by rain/snow arcs.
  - Confirmed across porcelain Day (dark hairline underlay keeps frost-silver and champagne legible), Golden Hour, obsidian Night (soft satin glow), Always Dark, and StandBy Red Monochrome (**Thermal Arc** cleanly omitted while monochrome **Forecast Ring** stays intact).
  - Drawing the **Thermal Arc** beneath the major 5-minute ticks cleanly segments the enamel ribbon into 1-hour divisions.
- **Why B and C lost**: Variant B (co-axial `0.908R` override) broke temperature trend continuity whenever rain/snow arrived; Variant C (baton-tip enamel jewels) proved too subtle to read warming/cooling slope at a glance, especially on compact Medium widgets.
- **Telemetry & Widget strips confirmed**: Verified crisp vector weather glyphs, `0.1°` air/feels-like + `(HH:MM)` 15-min slot row, responsive 24h scrollable / 6h fixed **Telemetry** strips (including **Almanac Scrub** archive mode), Medium 4-hour preview row, and iPad Extra-Large 8-hour strip across `zh-Hans`, `zh-Hant`, and `en`.
