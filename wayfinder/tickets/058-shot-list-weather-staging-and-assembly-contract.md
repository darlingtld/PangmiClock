---
id: "058"
title: "Real-iPad shot list, deterministic Simulator weather-staging matrix, and hybrid asset assembly contract"
parent: map-009
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "055"
  - "056"
  - "057"
---

## Question

Lock the exact visual capture and asset-assembly production contract (aligned with [Wave-1 story arc, dual-platform copy, Mandarin TTS narration script, and 30-45s Douyin storyboard](./057-wave1-story-copy-tts-script-and-douyin-storyboard.md), [Xiaohongshu and Douyin 2026 platform specs, open-source GitHub mention compliance, and AI voiceover disclosure rules](./055-xhs-douyin-specs-compliance-and-tts-rules-research.md), and [Local iPad capture, deterministic weather staging, TTS voiceover, and vertical video assembly toolchain audit](./056-local-capture-tts-and-video-toolchain-research.md)) so that post-map asset generation is repeatable, privacy-safe, and low-effort for the user:

1. **Minimal real-iPad shot checklist (user-recorded)**:
   - Lock the exact 3–5 short clips (3–5s each, orientation, lighting, desk composition, finger gestures such as tapping the Temperature Keeper or dragging the outer rehaut, and which public city/weather/time to stage on the physical iPad) plus a raw-clip drop folder convention.
2. **Deterministic Simulator / `DialRenderer` staging matrix**:
   - Lock the exact scene table for every carousel slide and video B-roll beat: public demo city, date / Solar Term, `-debugClock`, WMO `weatherCode`, `temperature`, `apparentTemperature`, `HandStyle`, `Hour-Hand Resident`, and capture format (still PNG vs 60fps/30fps video).
3. **Hybrid `9:16` video & `3:4` carousel assembly pipeline**:
   - Lock how 4:3 iPad recordings sit inside the `9:16` vertical frame (full-bleed desk crop vs framed dark horological backdrop), exact TTS audio loudness / foley layering (no baked commercial BGM), subtitle burn-in styling (`rsvg-convert` RGBA PNG + `ffmpeg overlay`) within verified safe zones, and the exact output directory layout for ready-to-upload Xiaohongshu and Douyin bundles.
   - Audition 2–3 short 10-second Gemini TTS voice samples (`Achird`, `Kore`, `Algieba`) on the opening line locked in [Wave-1 story arc, dual-platform copy, Mandarin TTS narration script, and 30-45s Douyin storyboard](./057-wave1-story-copy-tts-script-and-douyin-storyboard.md) and lock the production voice ID, model, and Chinese delivery prompt.

## Resolution

Locked the complete Wave-1 physical-iPad shot list, deterministic Simulator / `DialPreview` staging matrix, `9:16` framing & audio/subtitle pipeline, Gemini TTS voice configuration, and gitignored local asset directory contract:

1. **Minimal user real-iPad shot checklist (`launch-output/wave1/raw-ipad/`)**:
   - Keep physical iPad plugged into power (avoids `batteryThrottle` 1 Hz downgrade) and staged to Shanghai sunny `18°C` via Debug launch args (`-debugPlace "31.23,121.47,Asia/Shanghai,上海" -debugClock 10:09 -debugLanguage zh-Hans`). Keep personal items out of frame.
   - `01-cover-desk.jpg`: `3:4` vertical photo of iPad on desk stand showing `10:09` sunny Dial with clean top space for minimal 2-line title (XHS Slide 1 cover).
   - `02-hook-wake.mov`: `9:16` vertical `5 s` clip placing idle iPad on stand / waking Dial with sweep second hand active (Douyin `0–5 s`).
   - `03-tap-keeper.mov`: `9:16` vertical `5 s` angled close-up tapping the Temperature Keeper to trigger its hop + vignette (Douyin `5–14 s` tail).
   - `04-scrub-rehaut.mov`: `9:16` vertical `6 s` clip dragging finger around outer Rehaut to scrub hands and sky (Douyin `23–31 s` lead).
   - `05-desk-outro.mov`: `9:16` vertical `8–10 s` medium desk ambiance slow pan/hold (Douyin `31–41 s`).

2. **Deterministic Simulator & `DialPreview` staging matrix (9 scenes, all `wx_*.json` with `"quarterHours": null`, backed up & restored cleanly)**:

   | ID | Usage | Public City & Debug Args | Staged Weather (`quarterHours: null`) | Capture |
   |---|---|---|---|---|
   | `S1` | XHS Slide 2 | Shanghai `-debugClock 10:09 -debugHandStyle observatory` | `code 0`, temp `18`, feels `18`, wind `8` | `DialPreview` `2160×2160` PNG |
   | `S2` | XHS Slide 3 / Douyin `5–8s` | Beijing `-debugClock 10:10` | `code 73`, temp `-4`, feels `-8`, wind `12` (`.snowman` + full frost) | `iPad Pro 13-inch (M5)` `30fps` `.mov` + PNG |
   | `S3` | XHS Slide 3 / Douyin `8–10s` | Shanghai `-debugClock 10:10` | `code 63`, temp `10`, feels `8`, wind `14` (`.bundled` + umbrella) | Simulator `30fps` `.mov` + PNG |
   | `S4` | XHS Slide 3 / Douyin `10–12s` | Shanghai `-debugClock 10:10` | `code 0`, temp `34`, feels `35`, wind `8` (`.melting` + heat shimmer) | Simulator `30fps` `.mov` + PNG |
   | `S5` | XHS Slide 4 / Douyin `14–18s` | Shanghai `-debugClock 20:30` | `code 95`, temp `14`, feels `11`, wind `28` (hold `5 s` to capture full `4 s` lightning cycle) | Simulator `30fps` `.mov` + PNG |
   | `S6` | XHS Slide 4 / Douyin `18–20s` | Beijing `-debugClock 15:20` | `code 73`, temp `-3`, feels `-6`, wind `12` (`GlassSnow` + frost) | Simulator `30fps` `.mov` + PNG |
   | `S7` | XHS Slide 4 / Douyin `20–23s` | Shanghai `16:58` → `21:15` | `code 0`, temp `16→8`, feels `16→8` (3 s `30fps` synthetic golden-hour-to-stars sequence) | `DialPreview` sequence + PNG |
   | `S8` | XHS Slide 5 / Douyin `27–31s` | Beijing `-debugClock 10:09 -debugScrubDays 37` (`2027-02-04 立春`) | `code 1`, temp `6`, feels `5`, wind `10` | Simulator `.mov` + `2160×2160` PNG |
   | `S9` | XHS Slide 6 teaser | Shanghai `-debugClock 10:09 -debugHandStyle inkBrush` + `pangmiCat` | `code 0`, temp `18`, feels `18`, wind `8` | `DialPreview` `2160×2160` PNG |

3. **Vertical `9:16` framing, TTS voice lock, audio mix, and subtitle pipeline**:
   - **Horological showcase framing**: Deep charcoal subtle gradient canvas (`#0B0D12`, `1080×1920`, H.264 `yuv420p` `bt709`, `30 fps`, `-g 60`, CRF 16, AAC 48 kHz 192 kbps via `aac_at`). Full uncropped circular Dial sits inside a subtle metallic hairline rounded frame within `x: 96..984`, `y: 260..1240` (respecting top `240 px`, right engagement bar, and `y <= 1330 px` foreground floor), with minimal scene tag above and `rsvg-convert` transparent RGBA `PingFang SC` subtitle pill at `y: 1360..1470` (`width <= 640 px`, `bottom >= 430 px`).
   - **Verified Gemini TTS lock**: `model = gemini-3.8-flash-tts`, `voice-id = Achird` (auditioned live alongside `Algieba`, `Kore`, and `gemini-2.5-pro-tts` in `/tmp/pangmi_tts_audition/`). **Mandatory pitfall rule**: pass **plain Mandarin text only** (never prepend Chinese or English style instructions into `--text`, because `gemini-3.8-flash-tts` reads prefix instructions aloud). Synthesize beat-by-beat `.wav` (24 kHz PCM; verified 54 chars = `12.6 s`, matching ~`38–40 s` full script pacing).
   - **Audio layering**: Normalize TTS to `-15 LUFS` (`loudnorm`) + subtle original/CC0 desk/rain/tick foley at `-28 LUFS`, zero baked commercial BGM (add optional `可商用` in-app track at `10%–18%` during manual upload).
   - **XHS `3:4` export**: Render 7 HTML/CSS slides at `1080×1440` (`@2x` `2160×2880` PNG) via headless Google Chrome using `PingFang SC` and `Songti SC`.

4. **Gitignored local workspace contract (`launch-output/wave1/`)**:
   - Add `launch-output/` to `.gitignore` during production handoff so zero raw videos, desktop photos, or large MP4/PNG binaries enter the public repository:
     - `launch-output/wave1/raw-ipad/` (user's 1 photo + 4 clips)
     - `launch-output/wave1/captures/` (Simulator `.mov`, `DialPreview` PNGs, TTS `.wav`, RGBA subtitle PNGs)
     - `launch-output/wave1/upload-xhs/` (`01.png`–`07.png` + `copy.txt`)
     - `launch-output/wave1/upload-douyin/` (`pangmiclock-wave1-douyin-9x16.mp4` + `cover-3x4.png` + `copy.txt`)
