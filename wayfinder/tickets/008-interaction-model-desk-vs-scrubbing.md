---
id: "008"
title: "Interaction model: passive desk timepiece vs interactive time-scrubbing"
parent: map-001
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by: []
---

## Question

How should users interact with the full-screen timepiece on iPhone and iPad? Settle:

- Primary posture: pure passive desk/bedside clock vs interactive Time-Scrubbing (dragging the bezel/crown/dial to preview upcoming weather complication hands, twilight progression, moon phase, and lunar date shifts, with spring-back to live time).
- If Time-Scrubbing is included, what horizon it spans (e.g., next 24h/48h hourly weather + multi-month astronomical/lunar browsing) and what visual indicator clearly separates preview time from live time so the user never misreads the clock.
- Layout strategy across iPhone portrait, iPhone landscape (desk stand), and iPad portrait/landscape/Split View (centered monumental dial vs dial paired with discreet horological telemetry margins).
- Settings, location selection, and idle-screen behavior (keep-screen-awake policy, chrome auto-hide).

## Resolution

Locked the full-screen interaction model, tactile/acoustic horology, iPhone/iPad layouts, bedside ergonomics, and multi-city behavior:

1. **Zero-Chrome Idle Posture + Circular Time-Scrubbing**:
   - At rest, the app presents a pure, zero-chrome timepiece (city label, Settings button, and telemetry affordances auto-fade after **4 seconds** idle and return on tap).
   - Circular finger drag along the outer **Rehaut** / **Chapter Ring** drives live 80-120Hz **Time-Scrubbing** in lockstep across **Main Hands**, weather **Complication Hands**, **Celestial Horizon Disc**, **Day/Night Transformation**, and Gregorian/Chinese **Apertures**.
   - **Gear ratio**: 1 full 360° finger revolution = **12 hours** (30° = 1 hour) with gentle inertial coasting.

2. **Scrubbing Horizon & Preview-vs-Live Safety**:
   - **Hourly Weather Scrub**: `-24h` to `+72h` continuous scrolling backed by cached WeatherKit hourly data (zero extra API calls).
   - **Almanac Scrub**: Optional day-step offline browsing up to **+/- 1 year** for solar/lunar/twilight/Chinese calendar preview; past the forecast horizon, weather **Complication Hands** rest in their neutral parked position.
   - **Anti-misread guardrails**: In preview mode, the sweep-second hand freezes parked at **12 o'clock**, an **Observatory Vermilion** offset pill (`+6h 30m · Return to Live`) appears outside the **Rehaut**, and the dial springs smoothly back to live time on **pill tap**, **double-tap on the Dial**, or **15 seconds** of inactivity.

3. **iPhone, iPad, and Keyboard/Trackpad Layouts**:
   - **iPhone (Portrait & Landscape)**: Centered monumental **Dial** inscribed to `min(width, height)`. Tapping any complication zone (9h, 3h, 12h, 6h) or swiping up opens a translucent **Telemetry Sheet** holding full WeatherKit condition, barometer + `pressureTrend`, wind, UV, humidity, nullable `Sunrise / Sunset / Moonrise / Moonset`, all four Gan-Zhi pillars, 12 Zodiac animal, and next **Solar Term** countdown.
   - **iPad (Landscape & Wide Stage Manager)**: Monumental **Dial** paired with a discreet, toggleable **Telemetry Margin** along the side (collapsing to centered pure **Dial** in narrow Split View or via a "Pure Dial" toggle).
   - **iPad Trackpad & Keyboard**: Two-finger trackpad scroll drives `-24h..+72h` **Time-Scrubbing**; keyboard shortcuts map `←`/`→` (15-min steps), `Shift + ←/→` (1-day **Almanac Scrub**), `Esc` / `0` (Return to Live), `T` (toggle **Telemetry Margin**), and `C` (cycle saved cities).

4. **Haptics & Acoustics**:
   - **CoreHaptics (iPhone)**: Crisp crown-like micro-detents every 15 minutes during scrubbing, with a firmer tactile notch when crossing **sunrise, sunset, midnight, or a Solar Term instant** (respecting system Haptics settings).
   - **Audio**: Strictly **silent by default**; optional Settings toggle for subtle physical mechanical tick / quiet hourly observatory chime that always obeys Silent Mode and Sleep Focus.

5. **Bedside OLED Ergonomics & Multi-City World Time**:
   - **Keep-awake**: Automatically stays awake while charging; follows standard iOS auto-lock on battery (with a Settings override).
   - **OLED burn-in protection**: Subtle **1-2pt periodic pixel-shift** during extended desk/bedside sessions (paired with `#000000` night surround and Always-Dark option).
   - **Multi-city switching**: Supports **Current GPS Location plus up to 6 saved cities** via a discreet top-chrome picker, synchronously recalculating civil time, weather hands, **Celestial Horizon Disc**, **Day/Night Transformation**, and Chinese lunisolar date for the active city.
