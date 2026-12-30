---
id: "064"
title: "Web Dial technical architecture, parity contract, and v1 feature scope"
parent: map-010
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "062"
  - "063"
---

## Question

Decide and lock the core technical architecture, cross-platform parity verification contract, and exact v1 feature boundary for **Web Dial** in `web/` (grounded in [Browser architecture options: TypeScript + Canvas 2D vs SwiftWasm (ClockCore/DialKit), astronomy-engine, and runtime audit](./062-browser-architecture-ts-vs-swiftwasm-research.md) and [Static web hosting, Open-Meteo browser CORS/rate limits, Geocoding, PWA Wake Lock, and browser geolocation audit](./063-static-hosting-open-meteo-pwa-and-browser-apis-research.md)):

1. **Runtime, rendering stack, and `web/` module layout**:
   - Choose between TypeScript + `astronomy-engine` + Canvas 2D vs SwiftWasm hybrid (`ClockCore` in Wasm + Canvas 2D), and lock the bundler/UI shell stack (zero-framework vs lightweight component library for Settings/Places drawers).
   - Define the Canvas 2D rendering architecture (layer caching for static plate/rehaut/chapter ring, HiDPI scaling, Safari-safe glow/blur substitutes for `.plusLighter`, 60 fps vs throttled/background frame clock, `prefers-reduced-motion`).
2. **Cross-platform `ClockCore` parity contract**:
   - Define how `web/` stays mathematically identical to Swift `ClockCore` (golden JSON test vectors exported from `ClockCoreTests` covering `EphemerisEngine`, GB/T 33661-2017 `LunisolarEngine` & 24 Solar Terms, `KeeperState` feels-like outfit/prop thresholds, `ThermalLook`, and `WeatherFace` mapping).
3. **Exact v1 feature scope vs `DialKit`**:
   - Lock every v1 capability (Sky Dome, astronomy, Chinese lunisolar & Solar Terms, 5 Hand Styles, Artistic Rim, Keeper + Carriage + Hour-Hand Residents, Glass Weather, Thermal Arc + Forecast Ring, Almanac Scrub, 3 languages) and select the exact curated first wave of Living Hands, Second-Hand Actors, and Minute-Hand Movers vs what defers cleanly to Phase 2.

## Resolution

Locked the **Web Dial** runtime architecture, Canvas 2D invariants, cross-platform parity verification contract, and exact v1 feature boundary (grounded in [062](./062-browser-architecture-ts-vs-swiftwasm-research.md) and [063](./063-static-hosting-open-meteo-pwa-and-browser-apis-research.md)):

1. **Runtime, UI shell, and `web/` 3-layer architecture**:
   - **Stack**: Self-contained `web/` workspace (`web/package.json`) using **TypeScript (strict + `noUncheckedIndexedAccess`) + `astronomy-engine@2.1.19` + HTML5 Canvas 2D + Vite 8 + Vitest**, targeting ~61–85 KB gzipped total first load. **SwiftWasm is permanently ruled out** (~17.7–18.5 MB gzipped Foundation/ICU tax, zero `DialKit` sharing, 5 WASI-blocked `ClockCore` files, no Swift on Cloudflare Pages).
   - **UI overlay**: **Preact + TypeScript** (`+6.15 KB` gzipped) strictly for thin non-canvas DOM chrome (Settings, Places, Share, Native App info). The Canvas 2D renderer stays 100% pure imperative TypeScript outside Preact's render loop.
   - **Three decoupled layers**:
     - `web/src/core/` — pure TS port of `ClockCore` (`ephemeris`, `lunisolar`, `weather`, `keeper`, `theme`, `calendarNames`, `handRotation`, `deterministicRng`) with **zero DOM or Canvas imports** so Vitest executes directly in Node.
     - `web/src/dial/` — pure imperative Canvas 2D renderer matching `DialRenderer` stacking order, structured around clean registry tables for `HandStyle`, `LivingHand`, `SecondHandActor`, and `MinuteHandMover` so Phase 2 appends cleanly without core edits.
     - `web/src/ui/` — Preact drawers/HUD, Open-Meteo/location stores, URL state sync, PWA Service Worker registration, and Screen Wake Lock hooks.
2. **Canvas 2D rendering invariants and adaptive frame clock**:
   - **Ban `ctx.filter`** (disabled by default across Safari 18–27 and iOS Safari). Replace all 18 `DialKit` `.blur` sites with multi-stop radial gradients, layered alpha strokes, or quarter-scale offscreen canvas upscaling.
   - **Scratch-layer isolation**: Use one reusable offscreen scratch `<canvas>` to isolate `globalCompositeOperation = 'destination-out'` (`GlassMist`) and `'source-atop'` (frost) without punching through the underlying Dial plate.
   - **Static base-layer caching**: Rasterize the static plate, Rehaut, chapter ticks, batons, and numerals onto a HiDPI (`dpr` capped at `2.5`) offscreen `<canvas>`, invalidated only on resize, style change, or noticeable solar-altitude shift.
   - **Adaptive frame clock & first-visit defaults**: Match iOS `SharedPlaces.swift` and `FrameClock.swift` defaults (`handStyle: auto` on `hourly` cadence, `handForm: ambient` across Classic + the 4 v1 Living Hands, `companionsEnabled: true`, smooth 60-step/sec sweep). Run `requestAnimationFrame` capped at **30 fps passive** to protect laptop/mobile battery, rising to native **60 fps** during active scrubbing or Minute-Hand Mover bounces, dropping to **1 Hz + `DialMotion.still`** under `prefers-reduced-motion: reduce`, and pausing completely when `document.hidden` is true.
3. **Cross-platform `ClockCore` parity & visual regression gates**:
   - **Golden JSON fixture**: Maintain a checked-in `web/fixtures/clockcore-golden.json` exported from an opt-in `ClockCoreTests` test (~50 deterministic cases spanning both hemispheres, polar latitudes, lunar leap months, all 24 Solar Terms, `KeeperOutfit`/`KeeperProp`/`ThermalBand` boundary values, `WeatherFace` desaturation/freshness, and `DialTheme` darkness), asserted by Vitest on every run with zero production Swift changes to `ClockCore` or `DialKit`.
   - **Visual snapshot harness**: Provide deterministic dev/CI query overrides (timestamp, place, weather code, feels-like temp, `HandStyle`, `HandForm`) plus a Playwright headless Chromium snapshot script (`web/scripts/`) rendering the core visual matrix (clear day, clear night, rain storm, freezing snowman, hot melting, all 5 `HandStyle`s) for side-by-side comparison against iOS `DialPreview` PNGs.
4. **Exact v1 feature boundary vs. Phase 2**:
   - **In v1 (100% Core Dial + curated Dial Life wave)**: Full Sky Dome, offline astronomy, GB/T 33661-2017 Chinese lunisolar calendar & 24 Solar Terms, all 5 `HandStyle`s (`observatory`, `oilPainting`, `bauhaus`, `inkBrush`, `artDeco`) + `ArtisticRim` halos, `KeeperCarriage`, all `Glass*` weather layers, `ThermalArc` + `ForecastRing`, `Almanac Scrub`, 3 languages (`en`, `zh-Hans`, `zh-Hant`); all 5 **Hour-Hand Residents** (Temperature Keeper, Pangmi Cat, Little Bear, Little Fox, Little Rabbit) + idle `KeeperVignette`s + tap poke; **4 Living Hands** (`starStream`, `livingBranch`, `koiStream`, `brassExpress`, plus `Classic` and `Ambient`); **4 Second-Hand Actors** (`mouse`, `wind`, `firefly`, `paperBoat`); and **3 Minute-Hand Movers** (`sparrow`, `raindropPlop`, `watchmakerMallet`).
   - **Deferred to Phase 2 (via registries)**: Remaining 3 Living Hands (`marchingCrowd`, `windLeaves`, `pangmiParade`), remaining 9 Second-Hand Actors + `RimCameos`, and remaining 10 Minute-Hand Movers + `MinuteHandLivingProps`.
