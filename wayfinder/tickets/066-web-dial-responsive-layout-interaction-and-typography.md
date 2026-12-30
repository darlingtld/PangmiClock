---
id: "066"
title: "Web Dial responsive layout, desktop/mobile interaction, keyboard shortcuts, and typography"
parent: map-010
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "064"
---

## Question

Decide and lock the browser UX, responsive viewport geometry, input grammar, typography, and accessibility contract for **Web Dial** (grounded in [Web Dial technical architecture, parity contract, and v1 feature scope](./064-web-dial-architecture-parity-and-v1-scope.md)):

1. **Responsive framing and unobtrusive HUD chrome**:
   - Lock canvas sizing and outer artistic-halo safe margins across desktop widescreen, tablet, mobile portrait/landscape, and Fullscreen Desk Clock mode on pure black (`#000000`).
   - Design the auto-hiding corner HUD controls (Places, Settings, Fullscreen, Screen Wake Lock, Share Link, Native App info) so the Dial stays completely uncluttered during idle viewing.
2. **Unified pointer, touch, wheel, and keyboard interaction**:
   - Lock mouse drag, touch drag, and mouse-wheel / trackpad gestures for Rehaut Time-Scrubbing (hourly forecast scrub + Almanac Scrub day stepping + snap back to live).
   - Lock direct dial interactions (Keeper tap/poke, Hour-Hand Resident swap, minute-hand mover preview, double-tap actor relay) and desktop keyboard shortcuts (`r`, `m`, `k`, `f`, `Space`, arrow keys, `Esc`).
3. **Typography, localization, and accessibility**:
   - Lock font stacks for `en`, `zh-Hans`, and `zh-Hant` Dial Printing and UI chrome (tabular numerals, serif/Songti fallbacks across OSes), `prefers-reduced-motion` (`DialMotion.still`), and screen-reader live summary matching `DialSpeech.summary`.

## Resolution

Locked the **Web Dial** responsive layout, unobtrusive HUD chrome, unified input grammar, cross-OS typography, and accessibility contract (aligned with `ClockScreen.swift` and research [063](./063-static-hosting-open-meteo-pwa-and-browser-apis-research.md)):

1. **Responsive viewport framing & toggleable Telemetry**:
   - Default to an uncluttered, centered circular **Web Dial** on pure black (`#000000`) across desktop, tablet, mobile, and Fullscreen Desk Clock mode, preserving `DialRenderer.dialRadius` (`0.895` factor for `ArtisticRim` outer halo clearance) and `env(safe-area-inset-*)`.
   - Keep the **Telemetry panel** (feels-like, wind/humidity/pressure, sun/moon rise/set, lunar Four Pillars) collapsed by default and toggleable via `t` or the HUD icon, opening as a side column on desktop (`>= 960 px`) or a bottom sheet on narrow viewports.
2. **Auto-hiding HUD chrome**:
   - Place minimal controls at the viewport corners: **City pill** top-left; **Telemetry, Wake Lock, Fullscreen, Share, Settings** icon buttons top-right; plus an active **Time-Scrubbing pill** (*"Return to Live"* + *"±1d Almanac"* steppers) shown only while scrubbed.
   - Dim/auto-hide corner chrome after **4 seconds** of pointer/touch inactivity (fully hidden while idle in Fullscreen Desk Clock mode), waking immediately on pointer movement, touch, or keyboard focus and staying visible while any drawer is open.
3. **Unified pointer, touch, wheel, and keyboard interaction**:
   - **Rehaut Time-Scrubbing**: circular mouse/touch drag on the outer bezel (`0.78R..1.05R`) at **1 full revolution = 12 hours**; mouse-wheel / trackpad scroll steps `±15 min` per detent (`Shift + wheel` = `±1 day` Almanac Scrub).
   - **Direct Dial gestures**: click/tap **Temperature Keeper / Carriage** -> hop + next vignette; long-press or right-click Carriage -> cycle **Hour-Hand Resident**; click/tap outer Minute Hand shaft -> summon **Minute-Hand Mover** preview; double-click/double-tap dial face -> trigger **Second-Hand Actor** relay.
   - **Keyboard shortcuts**: full parity with all 8 iPad bindings (`←`/`→` `±15m`, `Shift+←`/`→` `±1d`, `Esc`/`0` return live, `t` telemetry, `c` cycle city, `r` reroll actor, `m` poke minute, `k` swap resident) plus web-native `f` (Fullscreen), `w` (Wake Lock), `s` (Settings), `p` (Places), and `?` (shortcut cheat sheet).
4. **Cross-OS horological typography & Canvas 2D numerals**:
   - **Dial Printing CJK serif stack**: `"Songti SC", "Hiragino Mincho ProN", "Noto Serif CJK SC", "Source Han Serif SC", "SimSun", serif` for `zh-Hans` (and `TC` / `PMingLiU` counterparts for `zh-Hant`), with `lang="en|zh-Hans|zh-Hant"` set on `<canvas>`. Evaluate an optional ~20 KB WOFF2 Noto Serif subset of the 92 `CalendarNames.swift` Hanzi during [067](./067-web-dial-interactive-browser-prototype.md) if iOS/Windows fallback needs visual tightening.
   - **Tabular lining numerals**: draw Canvas 2D Chapter Ring numerals and Keeper temperature plaques in lining system sans (`-apple-system, BlinkMacSystemFont, "SF Pro Display", "Segoe UI", system-ui, sans-serif`, never `Georgia`) using **fixed-advance per-digit rendering** (working around WHATWG Canvas 2D ignoring `font-variant-numeric`), and apply CSS `font-variant-numeric: tabular-nums` to all Preact DOM chrome.
5. **Localization & accessibility**:
   - Auto-select initial language from `navigator.languages` (`zh-TW`/`zh-HK`/`zh-MO`/`zh-Hant` -> `zh-Hant`, other `zh*` -> `zh-Hans`, else `en`), overridable via Settings or `?lang=`.
   - Honor `prefers-reduced-motion: reduce` (`DialMotion.still` + 1 Hz tick) and publish a polite `aria-label` / `aria-live` summary matching `DialSpeech.summary(frame)`, throttled to once per minute or on scrub/city change.
