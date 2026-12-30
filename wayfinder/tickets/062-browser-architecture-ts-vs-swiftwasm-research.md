---
id: "062"
title: "Browser architecture options: TypeScript + Canvas 2D vs SwiftWasm (ClockCore/DialKit), astronomy-engine, and runtime audit"
parent: map-010
labels:
  - wayfinder:research
status: closed
assignee: research-agent
blocked_by: []
---

## Question

Investigate and verify from primary documentation, toolchains, and this repository's source files the concrete technical tradeoffs for running PangmiClock's **Web Dial** in modern desktop and mobile browsers (Safari/iOS Safari, Chrome, Firefox, Edge):

1. **SwiftWasm (`ClockCore` + `CAstronomy` / `DialKit`) feasibility and cost**:
   - Current state of Swift 6 WebAssembly compilation (official Swift Wasm SDK / SwiftWasm, WASI, `JavaScriptKit`).
   - Audit `app/Packages/ClockCore/Sources/ClockCore/` (2,331 LOC) and `Sources/CAstronomy/` (13,061 LOC) for Wasm blockers (`Foundation`, `TimeZone`, `Calendar`, `Synchronization.Mutex`, `CoreLocation`, `URLSession`).
   - Verify realistic gzipped `.wasm` payload size, JS glue overhead, cold-start latency, and CI build requirements (GitHub Actions / Cloudflare Pages builds).
   - Confirm whether `DialKit` (10,126 LOC across 32 files of SwiftUI `GraphicsContext`) can meaningfully share drawing code to the browser without invasive Swift refactors, or if the browser inevitably needs a Canvas 2D renderer.
2. **TypeScript + official `astronomy-engine` + HTML5 Canvas 2D path**:
   - Verify Don Cross's official JS/TS `astronomy-engine` npm package API parity against `app/Packages/ClockCore/Sources/ClockCore/EphemerisEngine.swift` and `LunisolarEngine.swift` (GB/T 33661-2017 Beijing-time new moons, 15-degree apparent solar longitude for 24 Solar Terms, moon phase/tilt, twilight/solar altitude).
   - Check Canvas 2D feature and performance parity against `DialKit` (`app/Packages/ClockCore/Sources/DialKit/DialRenderer.swift` and `Glass*.swift`): `.plusLighter` (`globalCompositeOperation = 'lighter'`), radial/conic gradients, clipping paths, Safari/iOS Safari `ctx.filter` / blur performance traps, HiDPI `devicePixelRatio` scaling, and offscreen static-layer caching at 60 fps.
   - Check lightweight static bundler options (e.g., Vite + TypeScript, zero-framework vs Preact/minimal DOM for settings/places sheets) and expected total gzipped bundle size.
3. **Existing repository HTML prototypes inventory**:
   - Inspect `prototypes/015-clean-dial-prototype.html`, `prototypes/046-dial-life-theater/`, and `prototypes/053-apple-watch/` to document what visual techniques and Canvas 2D drawing idioms are already validated vs what remains throwaway or missing compared to current `DialKit`.

## Resolution

Verified from official Swift.org WebAssembly documentation and case studies (Swift 6.2–6.4.4, Goodnotes 2026), SwiftWasm / JavaScriptKit 0.65.0 docs, Cloudflare Pages Build Image v3 docs, `cosinekitty/astronomy` (`astronomy-engine@2.1.19`), MDN `browser-compat-data`, Vite 8 / Preact 11.3 npm packages, full source audits of `ClockCore` / `CAstronomy` / `DialKit` / `prototypes/`, and local numerical parity & gzip size benchmarks (`clang` + `bun`). Full findings and citations: [011-browser-architecture-ts-vs-swiftwasm.md](../../research/011-browser-architecture-ts-vs-swiftwasm.md).

### Key Verified Constraints & Decision Inputs

1. **Verdict — TypeScript + `astronomy-engine` + HTML5 Canvas 2D decisively beats SwiftWasm**:
   - SwiftWasm **cannot share `DialKit`** (28 of 32 files / ~9.2K of 10.1K LOC draw directly with `SwiftUI.GraphicsContext`, `Path`, `Color`, `Text`), so the browser inevitably requires a Canvas 2D renderer.
   - Sharing `ClockCore` via Full Swift 6 Wasm (`swift-6.4.4-RELEASE_wasm`) incurs **~44–47 MB raw (~17.7–18.5 MB gzipped)** because `Foundation` + `Calendar`/`TimeZone` drags in `swift-foundation` + static ICU data (~41.6 MB raw tax; even Foundation-free Full Swift is 1.6–1.9 MB gzipped). Embedded Swift (`wasm-embedded`, ~48–147 KB raw) omits `Foundation`, `Codable`, and existentials and cannot compile `ClockCore`.
   - **CI blocker**: Cloudflare Pages Build Image v3 (Ubuntu 22.04.2) preinstalls Node 22 / Bun 1.4 / Go / Python / Ruby, with **no Swift toolchain** (v1's Swift 5.2.5 was retired in Sept 2026). SwiftWasm would force external GitHub Actions builds installing `swiftly` + Swift 6.4.4 + Wasm SDK + `binaryen`.
2. **Concrete `ClockCore` Wasm blockers (14 files, 2,331 LOC)**:
   - `LunisolarEngine.swift` now uses `LockedBox` (`NSLock`), not `Synchronization.Mutex`, but **1,041 LOC (45%) across 5 files** hit hard WASI blockers: `OpenMeteoProvider.swift` (`URLSession` / `FoundationNetworking` unavailable on WASI + `Date.ISO8601FormatStyle` 32-bit `Int` trap on `wasm32`), `SharedStore.swift` & `SharedPlaces.swift` (Apple-only `import os` `Logger`, App Group `UserDefaults`/container FS), `WatchSyncEnvelope.swift` (Darwin-only `NSData.compressed(using: .zlib)`), and `LocationFetcher.swift` (`CoreLocation`/`MapKit`, empty under `#if canImport`). Only ~1,290 LOC is pure domain logic.
3. **1:1 `astronomy-engine@2.1.19` parity & size**:
   - Every one of the 13 `CAstronomy` C calls in `EphemerisEngine.swift` maps 1:1 to Don Cross's official MIT zero-dep JS/TS `astronomy-engine@2.1.19` (same upstream model). Local head-to-head execution against repo `CAstronomy/astronomy.c` matched to **$\le 10^{-12}\text{ deg}$** on solar/lunar positions and **$\le 3\text{ }\mu\text{s}$** on solstice/new-moon instants.
   - Measured gzipped size: **24.2 KB gzipped** (59.6 KB min) when tree-shaken to PangmiClock's 13 symbols (`"sideEffects": false`), or 42.8 KB gzipped full ESM. Browser `Intl.DateTimeFormat` provides IANA time zones at 0 KB cost.
4. **Canvas 2D parity vs `DialKit` & Safari traps**:
   - `DialKit` uses **0 `Image(...)`** and **0 `.conicGradient`** calls — 100% vector `Path`, linear/radial gradients, clips, 3 `blendMode`s (`.plusLighter` ×5 → `'lighter'`, `.destinationOut` ×2, `.sourceAtop` ×1), 5 `drawLayer` passes, and 26 `addFilter` calls (18 `.blur`, 8 `.shadow`).
   - **Critical Safari/iOS Safari trap**: MDN BCD confirms `CanvasRenderingContext2D.filter` is **disabled by default through Safari 18–27.x and iOS Safari** (Not Baseline; already broken in `prototypes/046-dial-life-theater/scene.js:161`). Ban `ctx.filter`; replace the 18 blurs with multi-stop radial gradients, layered translucent strokes, or 1/4-scale offscreen canvas upscaling.
   - **Isolated layers & 60 fps**: Render `GlassMist` (`destination-out`) and `LivingHands` frost (`source-atop`) in a reusable offscreen scratch `<canvas>` (Canvas 2D equivalent of `drawLayer`). Cache the static Dial base (plate, Rehaut, ticks, batons, numerals) into a HiDPI (`dpr <= 2–2.5`) offscreen `<canvas>` and avoid per-frame `shadowBlur` on dense strokes.
5. **Bundler, UI shell, and bundle budget**:
   - **Vite 8 (`vite@8.4.6`) + TypeScript** builds natively on Cloudflare Pages v3 / GitHub Pages.
   - Total first-load transfer lands at **~55–79 KB gzipped** with zero-framework DOM chrome, or **~61–85 KB gzipped** with `preact@11.3.0` + hooks (+6.15 KB gzipped measured locally) — ~200–300× smaller than Full SwiftWasm + Foundation. Enforce `ClockCore` parity via exported Swift golden JSON test vectors rather than binary sharing.
6. **Prototypes (`015`, `046`, `053` — 4,653 LOC total)**:
   - Validated Canvas 2D HiDPI setup, Rehaut pointer-drag scrubbing, 8 Hz sweep, 5 Hour-Hand Residents + Carriage Z-stack, Minute-Hand Living Props, and dual-track Thermal Arc + Forecast Ring.
   - All three are throwaway: hardcoded scenes/astronomy/calendar strings, no `PrintingPlacement` collision avoidance, no 5 `HandStyle` blades, no `ArtisticRim` halos, no `Glass*` overlays, no static-layer caching, and `046` relies on Safari-broken `ctx.filter`. Build `web/` cleanly from `DialLayout.swift` fractions and `ClockCore` golden vectors.
