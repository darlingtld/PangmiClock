---
id: "056"
title: "Local iPad capture, deterministic weather staging, TTS voiceover, and vertical video assembly toolchain audit"
parent: map-009
labels:
  - wayfinder:research
status: closed
assignee: research-agent
blocked_by: []
---

## Question

Inspect the PangmiClock repository and this macOS workstation's installed tools to verify the exact, reproducible production pipeline we can run locally once `map-009` closes:

1. **Deterministic weather, time, and calendar staging in PangmiClock**:
   - Audit `app/App/`, `app/Packages/ClockCore`, `DialKit`, and `AGENTS.md` to confirm every exact mechanism available for staging the 4 Wave-1 hero scenes on both **iPad Simulator** and a **physical iPad** (Debug launch arguments `-debugClock`, `-debugScrubDays`; App Group `wx_<lat>_<lon>.json` weather cache fields, valid Open-Meteo WMO `weatherCode` values, `temperature` vs `apparentTemperature` thresholds for Keeper outfits/frost/heat; public demo city coordinates; how to cleanly back up and restore cached state).
   - Confirm whether `xcrun simctl io <udid> recordVideo` and `ImageRenderer` (`DialPreview`) produce sharp, 60fps / high-DPI iPad renders and what iPad Simulator device runtimes are currently installed locally.
2. **Local Mandarin TTS voiceover capabilities**:
   - Inspect the available `tts` CLI tool (`tts --help`), installed macOS/local TTS engines, and audio codecs to document available Mandarin Chinese voices, style/speed/prosody controls, output format (WAV/MP3), and whether natural warm maker-style Chinese narration can be generated cleanly (offline or via the Gemini TTS service).
3. **Local video composition, subtitle burn-in, and carousel image generation**:
   - Audit locally installed media tools (`ffmpeg`, `ffprobe`, Chromium/Playwright or HyperFrames, ImageMagick/PIL/Node canvas) to confirm the cleanest deterministic way to:
     - Frame 4:3 iPad screen recordings + 9:16 real-iPad `.MOV` clips inside a `1080x1920` vertical canvas;
     - Mix TTS narration + subtle foley + optional BGM with audio ducking;
     - Render crisp Chinese rhythm subtitles inside verified platform safe zones;
     - Export `3:4` high-DPI PNG carousel slides from HTML/CSS templates.

## Resolution

Audited `app/App/`, `app/Packages/ClockCore`, `DialKit`, `AGENTS.md`, and local macOS CLI tools (`xcrun simctl`, `tts`, `ffmpeg`, `rsvg-convert`, Google Chrome, system fonts). Full evidence, code references, and CLI recipes: [`010-local-capture-tts-and-video-toolchain.md`](../../research/010-local-capture-tts-and-video-toolchain.md).

### Key Verified Constraints & Decision Inputs

1. **Deterministic scene staging (iPad Simulator & physical iPad)**:
   - Debug builds auto-define `DEBUG GRANT_PASS` (`app/project.yml:87-88`), unlocking Observatory Pass weather, archive, and glass effects immediately.
   - Seven `#if DEBUG` launch arguments work on both `xcrun simctl launch` and `xcrun devicectl device process launch -- ...`: `-debugPlace "lat,lon,TimeZoneID,Name"` (disables GPS overwrite), `-debugLanguage <en|zh-Hans|zh-Hant>`, `-debugHandStyle`, `-debugHandForm`, `-debugHandCadence`, `-debugClock HH:MM`, and `-debugScrubDays N` (`-366...366`, holds preview open via `.distantFuture`).
   - **Critical `wx_<lat>_<lon>.json` staging rule (`Weather.swift:124-134`)**: `WeatherReading.resolve` reads `quarterHours` before `hours`, so staged App Group (`group.com.pangmiclock.shared`) JSON files must set `"quarterHours": null` (or overwrite both) and write `fetchedAt` in Apple reference-date seconds (`unix - 978307200`, `<1800s` suppresses refetch). Both Simulator (`simctl get_app_container`) and physical iPad (`devicectl device copy from/to --domain-type appGroupDataContainer`) support clean backup/stage/restore.
   - **Verified visual thresholds**: `KeeperOutfit` (`apparentTemperature`: `<= -5°` snowman, `-5..<5°` parka, `5..<13°` bundled, `13..<22°` content, `22..<30°` summer, `>= 30°` melting); `ThermalLook` frost `10° → -5°` / heat `22° → 33°`; `GlassSnow` unmelted `< -2°C`, `GlassWind >= 20 km/h`, `GlassLightning` every `4.0 s`; Solar Term prints only on the civil entry day (verified `CAstronomy` dates: `冬至` 2026-12-22, `小寒` 2027-01-05, `立春` 2027-02-04, `清明` 2027-04-05, `夏至` 2027-06-21).
   - Six iPad Simulators on `iOS 26.5` are installed (`iPad Pro 13-inch (M5)` recommended for 4:3 framing); chrome auto-hides after `4.0 s`; passive `FrameClock` runs `24–30 Hz` and Rehaut scrub runs `80–120 Hz`. Temporary macOS `DialPreview` + `ImageRenderer` can also render arbitrary-DPI (`2160x2160+`) stills or synthetic 60 fps frames.
2. **Mandarin TTS voiceover**:
   - Primary: local `tts` CLI (Gemini TTS) supports `1..15000` chars with inline natural-language Mandarin style/delivery prompts, native `.wav` output (preferred for `ffmpeg` mixing), and prebuilt voices (`Kore`, `Aoede`, `Achernar`, `Algieba`, `Alnilam`, `Achird`). Needs a 10 s voice audition on the locked script.
   - Scratch offline timing fallback: `/usr/bin/say` (full path required to bypass shell builtin) with `Tingting` (`zh_CN`).
3. **Video assembly, subtitles, and `3:4` carousel export**:
   - Local `/opt/homebrew/bin/ffmpeg` (`9.1_1`) supports `libx264`, `h264_videotoolbox`, `aac_at`, `overlay`, `scale`, `pad`, `sidechaincompress`, and `loudnorm`, **but lacks `libass` and `libfreetype`** (no `subtitles`/`drawtext` filters).
   - Zero-install subtitle burn-in: render transparent `1080x1920` RGBA Chinese subtitle PNGs from SVG via installed `rsvg-convert 2.63.5` (Pango/HarfBuzz + `PingFang SC` / `Lantinghei SC` / `Songti SC`) and composite via `ffmpeg` `overlay=enable='between(t,t0,t1)'`.
   - Zero-install `3:4` carousel PNG export: `/Applications/Google Chrome.app` `--headless=new --window-size=1080,1440 --force-device-scale-factor=2 --screenshot=...` produces `2160x2880` (`@2x`) PNGs in `<1 s` using native `PingFang SC` and `Songti SC` (`Noto Sans CJK` is not installed).
