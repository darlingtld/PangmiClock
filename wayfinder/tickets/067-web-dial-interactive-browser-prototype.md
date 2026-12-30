---
id: "067"
title: "Interactive browser prototype of Web Dial (desktop, mobile, fullscreen, and live Open-Meteo/astronomy)"
parent: map-010
labels:
  - wayfinder:prototype
status: closed
assignee: lingda_tang
blocked_by:
  - "064"
  - "065"
  - "066"
---

## Question

Build a throwaway interactive browser prototype under `prototypes/067-web-dial/` to visually and ergonomically validate the **Web Dial** design locked in [Web Dial technical architecture, parity contract, and v1 feature scope](./064-web-dial-architecture-parity-and-v1-scope.md), [Static hosting, weather caching, location onboarding, shareable URLs, and PWA offline contract](./065-hosting-weather-location-urls-and-pwa-contract.md), and [Web Dial responsive layout, desktop/mobile interaction, keyboard shortcuts, and typography](./066-web-dial-responsive-layout-interaction-and-typography.md):

1. Compare 2–3 concrete layout and chrome variants (for example, floating auto-hide corner pills vs bottom horological dock vs minimal desktop desk-clock framing) across desktop widescreen, mobile portrait, and fullscreen views.
2. Exercise real Canvas 2D dial rendering (Sky Dome, astronomy, Chinese lunisolar Dial Printing, 5 Hand Styles, Keeper Carriage, Glass Weather, Thermal Arc + Forecast Ring) plus pointer/wheel/keyboard Rehaut Time-Scrubbing and real Open-Meteo forecast loading.
3. Verify visual fidelity against iOS `DialRenderer` renders and Safari/Chrome Canvas 2D performance before freezing the production specification.

## Resolution

**Selected: Variant A — Observatory Corners** ([`prototypes/067-web-dial/index.html?variant=A`](../../prototypes/067-web-dial/index.html?variant=A)).

Validated visual, layout, and WebKit Canvas 2D findings carried forward into the **Web Dial** spec and `web/` implementation:

1. **Winning browser layout & chrome (Variant A — Observatory Corners)**:
   - Centered, unobstructed circular **Web Dial** on pure `#000000` across desktop, tablet, mobile, and Fullscreen Desk Clock mode (`0.895` `ArtisticRim` halo clearance).
   - Minimal floating corner controls: **City + live temperature pill** top-left (green live-weather indicator dot) and **5 compact circular icon buttons** top-right (Telemetry, Keep Screen On / Wake Lock, Fullscreen, Share, Settings). Auto-dim after 4 s of idle inactivity and hide completely in idle Fullscreen Desk Clock mode.
   - **Toggleable Telemetry**: opens as a floating frosted-obsidian right drawer (`300 px`, `>= 960 px`) or bottom sheet (`< 960 px`) without cluttering the default museum-timepiece view.
   - **Active Scrub pill**: floats top-center (`-1d`, `+1d`, `Live`) only while Time-Scrubbing is active.
2. **Prototype WebKit verification & visual catches locked**:
   - Verified zero console errors, live browser Open-Meteo `fetch()`, zero `ctx.filter` rendering (radial gradients + reusable scratch canvas for `destination-out` mist), HiDPI (`dpr <= 2.5`) static base-layer caching, and smooth dark/day solar-altitude polarity in WebKit.
   - **Canvas sizing**: Drive canvas sizing strictly from a `ResizeObserver` on the dial container (not one-shot `resize` timeouts) with safe top/bottom corner clearance so mobile viewports (`390×812`) never clip the circular Rehaut or outer halo.
   - **Mobile Keeper plaque legibility**: At compact mobile radii (`R ≈ 160 px`), cap the lower temperature plaque font at `0.21 × kSize` inside a `0.38 × kSize` dark pill height so lining digits retain clear vertical padding inside the gold-stroked pill.
   - **Typography**: System-first CJK serif stack (`Songti SC` / `Hiragino Mincho ProN` / `Noto Serif CJK` / `SimSun`) renders cleanly without bundling a webfont in v1; keep the ~20 KB 92-Hanzi WOFF2 Noto Serif subset as an optional post-device-check polish only if iOS/Windows hardware testing warrants it.
