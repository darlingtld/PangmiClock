---
id: "068"
title: "Reconcile Web Dial spec, GLOSSARY.md, parity fixture contract, and implementation handoff"
parent: map-010
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "064"
  - "065"
  - "066"
  - "067"
---

## Question

Consolidate all locked decisions from tickets `062`–`067` into a single build-ready handoff for implementing **Web Dial** in `web/`:

1. Update `spec/SPEC.md` with the complete **Web Dial** section (runtime architecture, Canvas 2D rendering parity rules, v1 feature boundary, static hosting/caching/location/URL/PWA contract, responsive layout, interactions, and verification gates) and verify `GLOSSARY.md` has zero terminology drift.
2. Freeze the `ClockCore` golden JSON test-vector schema and export command so `web/` automated tests verify 100% parity on astronomy, GB/T 33661-2017 lunar/Solar Terms, `KeeperState`, and `ThermalLook`.
3. Verify zero contradictions with existing iOS/iPadOS/watchOS sections of `spec/SPEC.md` and `AGENTS.md`, then close `map-010` ready for clean implementation handoff.

## Resolution

Reconciled all locked **Web Dial** decisions (`062`–`067`) into the canonical project documents and closed `map-010` for clean implementation handoff:

1. **Canonical specification (`spec/SPEC.md` & `GLOSSARY.md`)**:
   - Added **`## 8b. Browser: Web Dial (Standalone PWA & Public Live Demo)`** (`§8b.1`–`§8b.4`) covering the self-contained `web/` 3-layer TypeScript + `astronomy-engine@2.1.19` + HTML5 Canvas 2D + Preact + Vite 8 + Vitest architecture, Safari-safe zero-`ctx.filter` + scratch-canvas + HiDPI static-cache invariants, exact v1 Core Dial + curated Dial Life wave (5 Hour-Hand Residents, 4 Living Hands, 4 Second-Hand Actors, 3 Minute-Hand Movers), **Variant A (Observatory Corners)** responsive framing & auto-hiding HUD chrome, unified Rehaut/wheel/keyboard input grammar, cross-OS system-first CJK serif + fixed-advance lining Canvas 2D numerals, Cloudflare Workers with Static Assets deployment (`web/wrangler.jsonc`), direct per-IP Open-Meteo caching, bundled ~120-city zero-prompt onboarding + BigDataCloud opt-in GPS, session-scoped shareable URLs with `0.1°` GPS privacy guard, and offline PWA + `navigator.wakeLock`.
   - Updated `spec/SPEC.md` header (`map-010`, `prototypes/067-web-dial/index.html?variant=A`, browser deployment target), `§9.1 Modules`, `§9.5 Frame pacing`, `§10` (Web Dial free-tier boundary), and `§11 Out of Scope` (SwiftWasm, web accounts/paywalls, stateful backend servers).
   - Verified `GLOSSARY.md` defines **Web Dial** cleanly alongside **Dial** and **Watch Dial** with zero terminology conflicts.
2. **Cross-platform parity fixture & verification contract (`§8b.4`)**:
   - Froze `web/fixtures/clockcore-golden.json` schema (`schemaVersion: 1`, `ephemerisCases`, `lunisolarCases`, `keeperCases`, `themeCases`, ~50 deterministic vectors exported from an opt-in `ClockCoreTests` test, asserted by Vitest with zero production Swift changes).
   - Locked automated implementation gates: `cd web && npm run typecheck && npm test && npm run build` (`<= 90 KB` gzipped first load, zero `ctx.filter`), Playwright Chromium deterministic snapshot matrix (`web/scripts/snapshot.ts`) compared against iOS `DialPreview` PNGs, and live Safari/WebKit + iOS Safari standalone PWA verification.
