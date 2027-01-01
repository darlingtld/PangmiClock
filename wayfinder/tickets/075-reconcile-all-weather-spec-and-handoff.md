---
id: "075"
title: "Reconcile All-Weather Adaptation spec, GLOSSARY.md, golden parity vectors, and implementation handoff"
parent: map-011
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "074"
---

## Question

Reconcile every resolved decision and visual tuning from tickets [069](./069-open-meteo-air-quality-wmo-and-gust-research.md)–[074](./074-all-weather-scenario-matrix-interactive-prototype.md) into the repository's canonical sources of truth and prepare a clean implementation handoff:

1. **Specification & Glossary Reconciliation**:
   - Update `spec/SPEC.md` (§2.1a, §2.2, §2.2a, §2.3, §2.4, §3, §7, §8, §8a, §8b, §9) with exact **Atmospheric Profile** thresholds, Air Quality fetch/budget/fallback contracts, Sky Dome/DialTheme/WeatherScene/Glass/Rim optics, Keeper/Resident prop & vignette matrices, Dial Companion / Living Hand eligibility rules, and per-surface degradation tables.
   - Verify `GLOSSARY.md` stays crisp, implementation-free, and aligned with every canonical term used in `spec/SPEC.md`.
2. **Cross-Platform Parity & Verification Contract**:
   - Freeze the expanded `web/fixtures/clockcore-golden.json` test-vector set covering all 28 WMO codes, Air Quality haze/sandstorm tiers, wind tiers, day/night prop gates, and `Ambient` Living Hand resolution.
   - Define the exact post-implementation verification gates (`swift test`, `xcodebuild`, `DialPreview` 16-scenario PNG matrix inspection, `web/` Vitest + Playwright visual check).
3. **Map Closure**:
   - Confirm no contradictions remain across `spec/SPEC.md`, `GLOSSARY.md`, and `map-011`, move any deferred items cleanly to **Not yet specified** / **Out of scope**, and close `map-011` ready for implementation.

## Resolution

Reconciled all locked **All-Weather Adaptation** decisions (`069`–`074`) into the canonical project specification and closed `map-011` ready for clean 4-slice implementation handoff:

1. **Canonical Specification & Glossary (`spec/SPEC.md`, `GLOSSARY.md`)**:
   - Updated `spec/SPEC.md` across Header, `§1.2` (`ArtisticRim` 4-extreme coupling), `§2.1a` (`Ambient` Living Hand priority & weather adaptations), `§2.2` / `§2.2a` (daytime-only sunglasses, `wearsMask` with dual-polarity stroke, braced `hailShield`, `melting` heat-wave suppression, baseline wind/freeze/muggy/fog kinematics, 19 vignettes + 3 new widget-friendly climate vignettes, `max(heatMix, dustMix)` warm plate cap), `§2.3` (29 WMO codes incl. `97 -> .storm`, decade fallback, freezing rain remap, ice/sand counterweight highlights), `§2.4` (true actor exclusions keeping `>= 3–4` hardy actors, `.storm` actor umbrellas & `ripple`, climate-switched `wind` particles, Rim Cameo & Minute-Hand Mover weather gates, Minute-Hand Living Props gates incl. `gust < 50` on `windChime` + new `frostIcicles`, severe-hazard `stretch` suppression), `§3` (Sky Dome occlusion, full-altitude cooling, haze/dust tints, daytime + transmittance-gated `sunbeams`, rain/snow clouds, wind-coupled slant/drift, blizzard/hail/glaze/rimeFog/`GlassAirQuality`), `§7` (`wind_gusts_10m` at 1.1 weight, 6-var `/v1/air-quality` at 1.0 weight, decoupled `0.1°` `aq_` cache, 180-min TTL, `<= 8/day` iPhone sub-cap, isolated backoff, `<= 14d` on-demand Almanac Scrub history `>= 2022-08-04`, 6-dimension `AtmosphericProfile` + 50% wet attenuation), `§8a.3` (36 h WatchConnectivity AQ slice + unpaired `<= 2/day` 360-min cap), `§8b.3`–`§8b.4` (Web Dial direct AQ fetch + isolated `aqBackoffUntilMs` + Safari-safe optics/Keeper/companion parity), and `§9.9` (Open-Meteo commercial endpoints in Privacy Manifest).
   - Verified `GLOSSARY.md` defines **Atmospheric Profile** cleanly with zero implementation details or term drift.
   - Kept Telemetry panel / Watch Complication numeric AQI copy deferred in `Not yet specified` so the first implementation wave stays strictly focused on Dial visuals, character/companion life, and dual-endpoint data/caching.

2. **Cross-Platform Golden Parity (`web/fixtures/clockcore-golden.json`, `schemaVersion: 2`)**:
   - Upgraded the golden fixture contract to `schemaVersion: 2` by adding `atmosphericCases` (~30–35 deterministic vectors covering all 29 WMO codes + null carry-forward, freezing-rain/hail gates, local Magnus dew-point mugginess, Beaufort wind tiers, raw PM2.5/PM10/dust/AOD haze/dust + 50% wet attenuation, daylight-gated `KeeperProp`, `wearsMask`, and `Ambient` / companion eligibility).

3. **Phased Implementation Handoff & Verification Gates**:
   - **Slice 1 (Data & Quota)**: `ClockCore` `AtmosphericProfile`, WMO 29-code + null carry-forward, `OpenMeteoProvider` (`wind_gusts_10m` + `/v1/air-quality`), `SharedStore` decoupled `aq_` `0.1°` cache + isolated 429 backoff, WatchConnectivity 36 h AQ slice, and `clockcore-golden.json` `schemaVersion: 2` exporter.
   - **Slice 2 (Sky, Background & Glass Optics)**: Sky Dome occlusion & transmittance, full-altitude `DialTheme` cooling & capped haze/dust tints, `WeatherScene` clouds & wind slant, `Glass*.swift` + `GlassAirQuality` (blizzard, glaze, hail, rime fog, haze/dust), and 4-extreme `ArtisticRim` coupling.
   - **Slice 3 (Keeper, Companions & Living Hands)**: `KeeperRenderer`/`KeeperDirector` (daytime sunglasses, `wearsMask`, `hailShield`, wind/freeze/muggy/fog kinematics, `wipeGlass`/`braceHat`/`warmHands`), `SecondHandCast`/`RimCameos`/`MinuteHandMovers`/`MinuteHandProps` (`frostIcicles`), and `LivingHandDirector.ambient` priority reorder. Verify via `cd app/Packages/ClockCore && swift test`, `xcodebuild` (iOS + watchOS simulators), and temporary `DialPreview` PNG matrix inspection across all 16+ extreme/compound scenarios.
   - **Slice 4 (`Web Dial` Sync)**: Mirror `web/src/core/` and `web/src/dial/` (Safari-safe zero-`ctx.filter` optics, Keeper/companion gates, isolated `aqBackoffUntilMs`), verified via `cd web && npm run typecheck && npm test && npm run build` (`<= 90 KB` gz, zero `ctx.filter`) and Playwright Chromium matrix snapshots.
