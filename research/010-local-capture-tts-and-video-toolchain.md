# Research Report 010: Local iPad Capture, Deterministic Weather Staging, TTS Voiceover, and Vertical Video Assembly Toolchain Audit

- **Ticket**: `wayfinder/tickets/056-local-capture-tts-and-video-toolchain-research.md`
- **Parent map**: `map-009` (Xiaohongshu & Douyin Wave-1 Launch: Idle iPad Desk Clock Story, Assets, and Playbook)
- **Date**: 2026-12-29
- **Scope**: Codebase-verified staging mechanisms for PangmiClock's 4 Wave-1 hero scenes (iPad Simulator, physical iPad, and `DialPreview` / `ImageRenderer`), local Mandarin TTS voiceover tooling, and workstation media assembly, subtitle burn-in, and `3:4` HTML-to-PNG carousel export pipelines.
- **Primary sources**:
  - PangmiClock source tree under `app/App/`, `app/Packages/ClockCore/Sources/ClockCore/`, `app/Packages/ClockCore/Sources/DialKit/`, `app/Packages/ClockCore/Sources/CAstronomy/`, `app/Packages/ClockCore/Package.swift`, `app/project.yml`, and `AGENTS.md`.
  - Direct local CLI inspection on this macOS arm64 workstation (`xcodebuild`, `xcrun simctl`, `xcrun devicectl`, `tts --help`, `/usr/bin/say`, `ffmpeg`, `ffprobe`, `rsvg-convert`, `cairosvg`, `Google Chrome`, `fc-list`, `brew`, `node`, `bun`, `python3`, `sips`).
- **Notation**: Every threshold, flag, and CLI recipe below is directly observed in source code or command output unless explicitly marked `[Inferred / To confirm]`. Device identifiers and local home paths are redacted with `<SIM_UDID>`, `<DEVICE_UDID>`, and `$HOME` for public-repo hygiene.

---

## Executive Summary & Decision Inputs

1. **Full deterministic staging works on both iPad Simulator and physical iPad**: Debug builds compile with `DEBUG GRANT_PASS` (`app/project.yml:87-88`, `PassStore.swift:10-14`), auto-unlocking Observatory Pass without a purchase. Seven `#if DEBUG` launch arguments (`-debugPlace`, `-debugLanguage`, `-debugHandStyle`, `-debugHandForm`, `-debugHandCadence`, `-debugClock`, `-debugScrubDays`) work identically via `xcrun simctl launch` (Simulator) and `xcrun devicectl device process launch -- ...` (physical iPad). App Group weather cache files (`wx_<lat>_<lon>.json`) can be backed up, staged, and restored programmatically on both Simulator (`xcrun simctl get_app_container`) and physical iPad (`xcrun devicectl device copy from/to --domain-type appGroupDataContainer --domain-identifier group.com.pangmiclock.shared`).
2. **Critical `quarterHours` staging pitfall discovered in `Weather.swift:124-134`**: `WeatherReading.resolve` reads `temperature` and `apparentTemperature` from `quarterHours` **before** `hours`. Editing only `hours[]` inside an existing `wx_<lat>_<lon>.json` will **not** change the Keeper outfit, frost/heat look, or displayed temperature if `quarterHours` is still populated. Always either set `"quarterHours": null` (cleanest for staging) or overwrite both `hours[]` and `quarterHours[]`, and set `fetchedAt` to current **Apple reference-date seconds** (`unix_timestamp - 978307200`).
3. **Capture frame-rate reality & `DialPreview` advantage**: `FrameClock.swift:99-103` runs passive live mode at **24–30 Hz** (`CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30)`) and Rehaut scrubbing at **80–120 Hz** (while `FrameClock.beat` steps the second hand at 60 steps/s, `FrameClock.swift:41`). Six iPad Simulators are installed on `iOS 26.5` (including `iPad Pro 13-inch (M5)`, `iPad Pro 11-inch (M5)`, `iPad Air 13-inch (M4)`, `iPad Air 11-inch (M4)`, `iPad (A16)`, `iPad mini (A17 Pro)`). For ultra-sharp `3:4` Xiaohongshu cutouts or true 60fps sweeps without Simulator chrome, `ClockCore` declares `.macOS(.v15)` (`Package.swift:7`), allowing a temporary `DialPreview` executable using SwiftUI `ImageRenderer` (`AGENTS.md`) to export arbitrary-DPI transparent/black-surround PNGs directly on macOS.
4. **Mandarin TTS primary vs fallback**: The `tts` CLI (Gemini TTS) supports `1..15000` character inputs with inline natural-language style/delivery instructions, native `.wav` output (or `.mp3` via `ffmpeg`), multiple Gemini TTS models (`gemini-3.8-flash-tts`, `gemini-2.5-pro-tts`, `gemini-2.5-flash-tts`), and prebuilt voices (`Kore`, `Aoede`, `Achernar`, `Algieba`, `Alnilam`, `Achird`). macOS `/usr/bin/say` has 19 installed Chinese voices (`Tingting` `zh_CN`, `Meijia` `zh_TW`, `Sinji` `zh_HK`, plus novelty voices), suitable **only** for offline timing scratches (robotic prosody; note: call `/usr/bin/say` explicitly because `say` is an omp shell builtin).
5. **Critical `ffmpeg` subtitle limitation & verified zero-install solution**: The locally installed `/opt/homebrew/bin/ffmpeg` (`9.1_1`) was compiled **without `libass` or `libfreetype`** — the `subtitles`, `ass`, and `drawtext` filters are **absent**. Two verified paths solve this cleanly:
   - **Zero-install primary path (verified live)**: Render crisp transparent `1080x1920` RGBA Chinese subtitle PNG cards from SVG templates via `rsvg-convert 2.63.5` (Cairo + Pango + HarfBuzz + Fontconfig using native `PingFang SC` / `Lantinghei SC` / `Songti SC`), then composite on beat timestamps with `ffmpeg`'s verified `overlay=enable='between(t,t0,t1)'` filter.
   - **Optional 1-command `.ass` path**: `brew install ffmpeg-full` (`9.1`, verified to include both `libass` and `freetype`) for native `.ass` karaoke burn-in.
6. **Zero-install `3:4` carousel HTML→PNG export (verified live)**: `/Applications/Google Chrome.app` (`159.0.8154.113`) renders HTML/CSS slides headless via `--headless=new --window-size=1080,1440 --force-device-scale-factor=2 --screenshot=...` directly to crisp `2160x2880` (`@2x`, 3:4) PNGs using macOS native `PingFang SC`, `Lantinghei SC`, and `Songti SC`, with zero `npm`/`pip` installs required.

---

## 1. Deterministic Weather, Time, and Calendar Staging in PangmiClock

### 1.1 Debug Build Entitlement & Complete Launch Arguments

Debug builds define `SWIFT_ACTIVE_COMPILATION_CONDITIONS: DEBUG GRANT_PASS` on `PangmiClock` (`app/project.yml:87-88`). `PassStore.swift:10-14` sets `PassStore.granted = true` under `#if GRANT_PASS`, and `ClockModel.init()` (`ClockModel.swift:71`) writes `shared.hasObservatoryPass = true`, enabling full weather, archive, and glass layers with zero StoreKit purchase. Release builds never define `GRANT_PASS`.

All seven `#if DEBUG` launch arguments parsed from `UserDefaults.standard` across `app/App/`:

| Launch Argument | Value Format / Allowed Raw Values | Source Citation | Behavior & Staging Notes |
|---|---|---|---|
| `-debugPlace` | `"lat,lon,TimeZoneID,Name"` (4 comma-separated fields; splits with `maxSplits: 3`) | `app/App/PlaceStore.swift:40-48` | Pins `current` place (`id: nil`), sets `debugPinned = true` (disables GPS overwrite & reverse-geocoding), writes to App Group `places.current`, and clears `selectedID` so the pinned city is immediately active. |
| `-debugLanguage` | `en`, `zh-Hans`, `zh-Hant` | `app/App/ClockModel.swift:77`, `CalendarNames.swift:4-7` | Sets `settings.language`. Use `zh-Hans` for Wave-1 Xiaohongshu/Douyin assets. |
| `-debugHandStyle` | `auto`, `observatory`, `oilPainting`, `bauhaus`, `inkBrush`, `artDeco` | `app/App/ClockModel.swift:78`, `HandStyle.swift:5-16, 40-57` | Sets `settings.handStyle` (`HandStyleMode`). Use `observatory` (天文台) or `inkBrush` (水墨) for Wave-1 consistency. |
| `-debugHandForm` | `classic`, `ambient`, `marchingCrowd`, `livingBranch`, `windLeaves`, `starStream`, `koiStream`, `pangmiParade`, `brassExpress` | `app/App/ClockModel.swift:79`, `HandForm.swift:5-13, 55-93` | Sets `settings.handForm`. Wave-1 focuses on classic horological hands (`classic`) rather than Wave-2 Living Hands. |
| `-debugHandCadence` | `quarterHour`, `hourly`, `daily` | `app/App/ClockModel.swift:80-81`, `HandForm.swift:107-111` | Sets `settings.handRotationCadence` (only matters when `handStyle == .auto` or `handForm == .ambient`). |
| `-debugClock` | `HH:MM` (24-hour local time in `places.active.timeZone`, e.g. `06:45`, `16:58`, `21:30`) | `app/App/ClockModel.swift:83-91` | Computes `debugOffset = target.timeIntervalSince(now)` on **today's Gregorian date**; the clock continues ticking live from that offset. |
| `-debugScrubDays` | Integer `N` (clamped to `-366...366`) | `app/App/ClockModel.swift:92-96, 154-157` | Calls `almanacStep(days: N)` (`scrubOffset = N * 86_400`) and sets `lastScrubTouch = .distantFuture` so the 15 s idle auto-return (`ClockModel.swift:164-166`) never fires. |

**Important `-debugScrubDays` side effects (`isPreview == true`)**:
- Shows the vermilion bottom pill (`±Nd · 返回实时`, `ClockScreen.swift:81, 444-460`) — great for Scene 4 (Almanac Scrub), undesirable for live-dial scenes.
- Hides the second hand (`DialFrame.swift:48`), Forecast Ring, and Thermal Arc (`KeeperState.swift:136`).
- Disables live tap interactions (`pokeKeeper`, `rerollSecondHandActor`, `pokeMinuteMover`, `swapHourHandResident` all guard `!isPreview`, `ClockModel.swift:192, 220, 239, 259`).
- Switches weather lookup to `wx_<lat>_<lon>-archive.json` (`Freshness.recorded`, `desaturation = 0.15`) whenever the scrubbed date falls outside `wx_<lat>_<lon>.json`'s `hours[]` coverage (`Weather.swift:124-146`). To retain vivid `.fresh` (`desaturation = 0`) weather on a scrubbed Solar Term date, include that target date inside `wx_<lat>_<lon>.json`'s `hours[]` array.

**Chrome auto-hide timing (`ClockScreen.swift:320, 463-470`)**:
- On launch (and after any tap on the surround), the top navigation chrome (city pill, Open-Meteo attribution, Details button, Settings gear) and iPadOS status bar stay visible for **4.0 seconds**, then fade out cleanly (`.statusBarHidden(!chromeVisible)`, `.persistentSystemOverlays(.hidden)`). Wait **≥ 4.5 s** after launch before starting clean full-bleed recordings.

**Interactive keyboard shortcuts on iPad / Simulator (`ClockScreen.swift:127-146`)**:
- Useful during screen capture to trigger animations cleanly without exposing a mouse cursor or touch indicator:
  - `←` / `→`: scrub `±15 min`; `Shift + ←` / `Shift + →`: Almanac Step `±1 day`
  - `Esc` or `0`: Return to Live
  - `t`: toggle Telemetry margin panel (landscape right column `36%` width when `width > height * 1.15 && height >= 520`; portrait bottom row when `height > width * 1.15 && width >= 700`, `ClockScreen.swift:154-162`)
  - `c`: cycle saved cities
  - `r`: re-roll Second-Hand Actor (3.0 s relay animation)
  - `m`: poke Minute-Hand Mover
  - `k`: swap Hour-Hand Resident (`keeper` → `pangmiCat` → `littleBear` → `littleFox` → `littleRabbit`) + cheerful arrival hop (`ClockModel.swift:258-268`)

**Direct touch gesture on the dial (`ClockScreen.swift:212-312`)**:
- Single-tap Keeper Carriage (`keeperHitTarget`): `pokeKeeper` — 0.8 s delighted hop + 5.5 s fresh vignette (`1.5 s` cooldown, `KeeperVignette.swift:107-115`, `ClockModel.swift:219-227`).
- Long-press Keeper Carriage (`0.45 s`): swaps `HourHandResident`.
- Double-tap dial: Return to Live (if preview) or re-roll Second-Hand Actor (if live).
- Circular drag on Rehaut starting at radius `≥ 0.45 R`: 1 full revolution = 12 hours (`ClockScreen.swift:296-311`), switches `FrameClock.tier = .scrubbing` (80–120 Hz) and animates the damped Keeper Carriage pendulum (`±14°`, `KeeperCarriage.swift:32-42`).

### 1.2 App Group Container Path, `wx_<lat>_<lon>.json` Schema, and Backup/Restore

- **App Group identifier**: `group.com.pangmiclock.shared` (`SharedStore.swift:8`, `app/project.yml:50`).
- **Bundle identifier**: `com.pangmiclock.app` (`app/project.yml:82`).
- **Fallback container warning**: If built unsigned without the App Group entitlement, `SharedStore.shared()` falls back to `FileManager.default.temporaryDirectory/PangmiClockShared` (`SharedStore.swift:22-29`). Always verify `simctl get_app_container` returns a valid App Group path.
- **File naming & coordinate quantization (`Weather.swift:302-320`, `SharedStore.swift:35-37`)**:
  - `LocationKey` quantizes coordinates to `0.01°` (`fineStep`, precise — used by `-debugPlace` because `isReducedAccuracy: false`, `PlaceStore.swift:46`) or `0.05°` (`coarseStep`, reduced accuracy): `latitude = (latitude / step).rounded() * step`.
  - Forecast file: `wx_%.2f_%.2f.json` (e.g. `wx_31.23_121.47.json`).
  - Archive file: `wx_%.2f_%.2f-archive.json` (e.g. `wx_31.23_121.47-archive.json`).
- **Encoding & timestamps (`SharedStore.swift:45-48`, `Weather.swift:39-167`)**:
  - Uses default Swift `JSONEncoder()` / `JSONDecoder()` with **Apple reference-date seconds** (`Date.timeIntervalSinceReferenceDate` = `unix_seconds - 978307200`, epoch `2001-01-01T00:00:00Z`).
  - **Freshness rules (`Weather.swift:180-185`)**: `age = now - fetchedAt`. `< 10800 s` (3 h) → `.fresh` (`desaturation = 0`); `10800..<43200 s` (3–12 h) → `.aging` (`desaturation = 0.4`); `≥ 43200 s` → `.unavailable` (`.offline`).
  - **Bypassing live Open-Meteo refetch (`SharedStore.swift:208`, `ClockModel.swift:113`)**: `WeatherService.cachedFetch` returns the cached file **without** network fetch whenever `now - cached.fetchedAt < maxAge` (`maxAge = 1800 s` on launch/foreground refresh; `300 s` on manual force refresh). Setting `fetchedAt` to `now` (or `now + 60`) prevents Open-Meteo from overwriting your staged file for 30 minutes.
  - **Critical `quarterHours` precedence (`Weather.swift:124-134, 240-245, 269`)**: If `quarterHours` is non-null and has an entry within `[t, t+900s)`, `WeatherReading.resolve` uses `quarterHours[].temperature` and `quarterHours[].apparentTemperature` instead of `hours[]`. **Set `"quarterHours": null` (or omit it) in staged JSON** so every temperature, outfit, Thermal Band, frost/heat look, and daily range comes deterministically from `hours[]`.

**Exact `WeatherSnapshot` JSON schema (`Weather.swift:39-89, 152-167`)**:

```json
{
  "latitude": 31.23,
  "longitude": 121.47,
  "fetchedAt": 820220400.0,
  "elevation": 14.5,
  "quarterHours": null,
  "hours": [
    {
      "time": 820216800.0,
      "weatherCode": 63,
      "temperature": 11.0,
      "apparentTemperature": 9.0,
      "precipitationProbability": 85.0,
      "precipitation": 4.2,
      "cloudCover": 95.0,
      "pressure": 1009.0,
      "windSpeed": 22.0,
      "uvIndex": 0.5,
      "humidity": 88.0
    }
  ]
}
```

> **Coverage tip**: Generate 72–96 hourly slots spanning `target_date - 24h` through `target_date + 72h` (incrementing `time` by `3600.0`) so `forecast.hour(at:)`, `pressureTrend(at:)` (looks `-3h`), `forecastMarks(at:)` (looks `+1h..+11h` for `precipitationProbability >= 30`), `thermalMarks(at:)` (looks `+1h..+11h`), and `dayRange(at:)` all populate cleanly.

**Verified Backup, Stage, and Restore Commands**:

```bash
# --- iPad Simulator ---
APP_GROUP=$(xcrun simctl get_app_container <SIM_UDID> com.pangmiclock.app group.com.pangmiclock.shared)

# 1. Backup existing App Group weather + preferences before staging
mkdir -p /tmp/pangmi_backup
cp -a "$APP_GROUP"/wx_*.json /tmp/pangmi_backup/ 2>/dev/null || true
cp -a "$APP_GROUP/Library/Preferences/group.com.pangmiclock.shared.plist" /tmp/pangmi_backup/ 2>/dev/null || true

# 2. Write staged weather JSON (example: wx_31.23_121.47.json) and launch with debug flags
cp /tmp/staged_wx_31.23_121.47.json "$APP_GROUP/wx_31.23_121.47.json"
xcrun simctl terminate <SIM_UDID> com.pangmiclock.app 2>/dev/null || true
xcrun simctl launch <SIM_UDID> com.pangmiclock.app \
  -debugPlace "31.23,121.47,Asia/Shanghai,上海" \
  -debugLanguage zh-Hans \
  -debugHandStyle observatory \
  -debugHandForm classic \
  -debugClock 16:58

# (If also capturing Home Screen widgets, reload timelines via launch then respring:)
xcrun simctl spawn <SIM_UDID> launchctl stop com.apple.SpringBoard

# 3. Restore original cache after capture
rm -f "$APP_GROUP"/wx_*.json
cp -a /tmp/pangmi_backup/wx_*.json "$APP_GROUP/" 2>/dev/null || true
cp -a /tmp/pangmi_backup/group.com.pangmiclock.shared.plist "$APP_GROUP/Library/Preferences/" 2>/dev/null || true
```

```bash
# --- Physical iPad (iPadOS 18+, connected via USB/Wi-Fi, Debug build installed) ---
# 1. Backup App Group container
xcrun devicectl device copy from --device <DEVICE_UDID> \
  --domain-type appGroupDataContainer \
  --domain-identifier group.com.pangmiclock.shared \
  --source . --destination /tmp/pangmi_ipad_backup

# 2. Push staged wx_<lat>_<lon>.json into the physical iPad's App Group container
xcrun devicectl device copy to --device <DEVICE_UDID> \
  --domain-type appGroupDataContainer \
  --domain-identifier group.com.pangmiclock.shared \
  --source /tmp/staged_wx_31.23_121.47.json \
  --destination wx_31.23_121.47.json

# 3. Launch Debug build with flags (always place app arguments after `--`; avoid `--console` under timeout)
xcrun devicectl device process launch --device <DEVICE_UDID> com.pangmiclock.app -- \
  -debugPlace "31.23,121.47,Asia/Shanghai,上海" \
  -debugLanguage zh-Hans \
  -debugHandStyle observatory \
  -debugHandForm classic \
  -debugClock 16:58
```

### 1.3 WMO `weatherCode` Mappings & Visual Trigger Thresholds

#### WMO `weatherCode` → `WeatherCategory` (`Weather.swift:4-19`)

| `WeatherCategory` | ZH-Hans Name | Open-Meteo WMO `weatherCode` Values | Recommended Demo Code | Key Dial / Glass Layers Activated |
|---|---|---|---|---|
| `.clear` | 晴 | `0`, `1` | `0` | `GlassSun` (day), `GlassGoldenHour` (sunrise/sunset), `GlassStars` & `GlassMoonlight` (night), `KeeperProp.sunglasses` if `feelsLike > 25°C` |
| `.partlyCloudy` | 多云 | `2` | `2` | Soft clouds (`WeatherScene`), 50% `GlassSun` / `GlassStars`, 80% `GlassGoldenHour` / `GlassMoonlight` + lunar halo |
| `.overcast` | 阴 | `3` | `3` | Daylight plate cooling `0.18` (`DialTheme.swift:83-88`), muted sky (`35%` golden hour/moonlight) |
| `.mist` | 雾 | `45`, `48` | `45` | `GlassMist` milky veil + condensation drips + clear spot wiped around Keeper (`GlassMist.swift:10-33`) |
| `.rain` | 雨 | `51–55`, `61–65`, `80–82` | `63` | `GlassRain` (22 raindrops + running bead trails on app, `GlassRain.swift:22`), `KeeperProp.umbrella`, cooling `0.18` |
| `.snow` | 雪 | `56`, `57`, `66`, `67`, `71–77`, `85`, `86` | `73` | `GlassSnow` stuck flakes + lower-rim snow drift (`GlassSnow.swift:10-38`; unmelted & deepest below `-2°C`, melts across `-2..+3°C`), `KeeperProp.snowDusting` |
| `.storm` | 雷暴 | `95`, `96`, `99` | `95` | `GlassLightning` (forked bolt every `4.0 s`, `GlassLightning.swift:11-18`) + heavy `GlassRain` (32 drops) + `GlassWind` + `KeeperProp.umbrellaInsideOut` + cooling `0.30` |

#### Feels-Like (`apparentTemperature`) Thresholds (`KeeperState.swift`, `ThermalDecor.swift`)

All outfits, Thermal Spine bands, plate frost, icicles, and heat shimmer follow **`apparentTemperature` (`feelsLike`)**, never air `temperature` (which is only printed as the numeral, `AGENTS.md`). `Warmth.scale` spans `-15...38 °C` (`KeeperState.swift:9`).

| Feels-Like (`°C`) | `KeeperOutfit` (`KeeperState.swift:18-42`) | `ThermalBand` (`KeeperState.swift:66-78`) | `ThermalLook` Frost / Heat & Glass Decor (`ThermalDecor.swift:18-24, 68-73, 147-166`) |
|---|---|---|---|
| `≤ -5` | `.snowman` (雪人：礼帽 + 围巾) | `.frost` (`#DCEEFF`) | **Full frost (`1.0`)**: icy blue plate tint, maximum fern frost crystals, double baton icicles (`>0.55`), hand icicles (`>0.3`). Snowflakes stay completely unmelted (`<-2°C`). |
| `-5 ..< 0` | `.parka` (长款羽绒服 + 雷锋帽 + 连指手套 + 围巾) | `.frost` (`#DCEEFF`) | Strong frost (`0.67–1.0`): visible fern frost + baton & hand icicles. |
| `0 ..< 5` | `.parka` (长款羽绒服 + 雷锋帽 + 连指手套 + 围巾) | `.cool` (`#5D9CE6`) | Moderate frost (`0.26–0.67`): plate cooling + rim fern frost + single baton icicles (`>0.2`, onset ~`5.8°C`). |
| `5 ..< 10` | `.bundled` (毛球毛线帽 + 围巾 + 扣子大衣) | `.cool` (`#5D9CE6`) | Subtle rim frost building smoothly from `10°C` down (`frost = smoothstep(10, -5)`). |
| `10 ..< 13` | `.bundled` (毛球毛线帽 + 围巾 + 扣子大衣) | `.cool` (`#5D9CE6`) | Neutral thermal plate (`frost = 0, heat = 0`). |
| `13 ..< 15` | `.content` (鸭舌帽 + 马甲) | `.cool` (`#5D9CE6`) | Neutral thermal plate (`frost = 0, heat = 0`). |
| `15 ..< 22` | `.content` (鸭舌帽 + 马甲) | `.mild` (`#D7C49E`) | Neutral thermal plate (`frost = 0, heat = 0`). Ideal clean default morning look. |
| `22 ..< 25` | `.summer` (短袖 + 短裤 + 遮阳帽) | `.mild` (`#D7C49E`) | Subtle heat glow building smoothly from `22°C` up (`heat = smoothstep(22, 33)`). |
| `25 ..< 30` | `.summer` (短袖 + 短裤 + 遮阳帽; + 墨镜 if `.clear && >25°C`) | `.warm` (`#D48A45`) | Rising amber heat glow & shimmer waves; baton melt drips start at `heat > 0.3` (~`26°C`). |
| `30 ..< 32` | `.melting` (草帽 + 擦汗 + 摇扇子) | `.warm` (`#D48A45`) | Strong copper plate warmth + rising heat shimmer + baton melt drips (`heat = 0.81–0.98`). |
| `≥ 32` (full at `33`) | `.melting` (草帽 + 擦汗 + 摇扇子) | `.hot` (`#D94B30`) | **Full heat (`1.0` at `≥ 33°C`)**: peak sun-baked apricot plate, strong wavy heat shimmer, melt drips. |

#### Wind, Sun Altitude & Astronomical Sky Thresholds

- **Wind (`GlassWind.swift:10`, `SecondHandCast.swift:178-185`)**: `GlassWind` (gust streaks + blowing/pressed leaves) activates when `category == .storm` **or** `windSpeed >= 20.0 km/h` (`SecondHandCast.highWindThreshold = 20.0`). Set `windSpeed` to `8–12` for calm scenes, `28–38` to trigger wind gusts & leaves.
- **Day / Golden Hour / Night (`DialTheme.swift:41-75`, `GlassGoldenHour.swift:11-15`, `GlassStars.swift:12-16`, `GlassMoonlight.swift:11-15`)**:
  - `sunAltitude ≥ 12°`: full pale parchment day plate (`darkness = 0`).
  - `0° ..< 12°`: warm dawn/dusk plate tint (`GlassSun` turns golden below `25°`).
  - `-6° ..< +8°`: `GlassGoldenHour` active (peaks at `-1°..+2°`: dawn rose gold, dusk amber).
  - `-6° ..< 0°`: civil twilight transition (`darkness` flips `0 → 1`, BGW9 lume ramps on).
  - `≤ -10°`: full night plate (`darkness = 1, lume = 1`), full `GlassStars` (on `.clear`/`.partlyCloudy`) and `GlassMoonlight` (when `moonAltitude > -1°`).

### 1.4 Canonical Style, Resident, and Companion Registries

- **5 `HandStyle` names (`HandStyle.swift:5-33`)**: `observatory` (天文台), `oilPainting` (油画), `bauhaus` (包豪斯), `inkBrush` (水墨), `artDeco` (装饰艺术). Plus `HandStyleMode.auto` (定期轮换).
- **7 `LivingHand` / `HandForm` names (`HandForm.swift:5-47`)**: `classic` (经典), `ambient` (随境幻化), `marchingCrowd` (行旅人潮), `livingBranch` (四时枝桠), `windLeaves` (风卷落叶), `starStream` (星河连珠), `koiStream` (鱼群飞鸟), `pangmiParade` (胖咪猫步), `brassExpress` (铜轨列车).
- **5 `HourHandResident` names (`KeeperVignette.swift:5-22`, swapped via long-press or `k`)**: `keeper` (温守小人), `pangmiCat` (胖咪橘猫), `littleBear` (小棕熊), `littleFox` (小狐狸), `littleRabbit` (小白兔). All 5 share all 7 feels-like outfits and 16 `KeeperVignette` animations (`sitSwing`, `stretch`, `dance`, `peer`, `peekBehind`, `sing`, `boredSleep`, `readBook`, `warmCup`, `snowball`, `spyglass`, `popsicle`, `rainPlay`, `doze`, `stargaze`, `hatTip`).
- **13 `SecondHandActor` names (`SecondHandCast.swift:5-49`)**: 10 residents (`mouse` 小田鼠, `wind` 鼓腮风精灵, `firefly` 提灯萤火虫, `ants` 搬针小蚁队, `paperBoat` 折纸小帆船, `paperPlane` 纸飞机领航员, `scarab` 滚星圣甲虫, `acrobat` 走钢丝杂技人, `miniTrain` 发条小火车, `koi` 游园锦鲤) + 3 rares (`ghost` 害羞小幽灵, `comet` 微型小彗星, `jadeRabbit` 月宫玉兔).

### 1.5 Public Demo Cities & Verified 2026–2027 Solar Term Demo Dates

**City audit**: PangmiClock ships **no** hardcoded preset city list in `app/App/` — only `Place.fallback` (`latitude: 39.9, longitude: 116.4`, empty name, never fetches weather, `PlaceStore.swift:13-14`). Public city coordinates already used in unit tests (`ClockCoreTests.swift:132, 256`, `WatchSyncTests.swift:65, 105`) provide clean, privacy-safe Wave-1 demo targets (sunrise/sunset verified on `2026-12-29` via `app/Packages/ClockCore/Sources/CAstronomy/astronomy.c`):

| Public Demo City | `-debugPlace` Argument | Quantized Cache File | `2026-12-29` Sunrise / Sunset (Local) | Suggested `-debugClock` Anchors |
|---|---|---|---|---|
| **上海 Shanghai** | `"31.23,121.47,Asia/Shanghai,上海"` | `wx_31.23_121.47.json` | `06:51` / `17:00` | Day `10:09`, Golden Hour `16:58`, Starry Night `21:15` |
| **北京 Beijing** | `"39.90,116.40,Asia/Shanghai,北京"` | `wx_39.90_116.40.json` | `07:35` / `16:57` | Day `10:09`, Golden Hour `16:55`, Winter Night `20:30` |
| **东京 Tokyo** | `"35.68,139.76,Asia/Tokyo,东京"` | `wx_35.68_139.76.json` | `06:49` / `16:35` | Day `10:09`, Dusk `16:32`, Night `21:00` |
| **杭州 Hangzhou** | `"30.27,120.15,Asia/Shanghai,杭州"` | `wx_30.27_120.15.json` | ~`06:55` / `17:06` | Day `10:09`, Rainy Afternoon `15:20` |

**Solar Term entry-day rule (`CalendarNames.swift:26-48`, `LunisolarEngine.swift:175-186`)**: `DialPrinting.make` prints a Solar Term on the 6 o'clock date stack **strictly on the civil entry day** (`term.isEntryDay == true`). Computed directly with PangmiClock's `CAstronomy` engine (`Astronomy_SearchSunLongitude`, Beijing Time `UTC+8`, cross-checked against `ClockCoreTests.swift:113-118`):

| Solar Term | Index / λ☉ | Exact Entry Instant (CST) | Civil Entry Date | `-debugScrubDays` (from `2026-12-29`) | Demo Suitability |
|---|---|---|---|---|---|
| **冬至** (Winter Solstice) | 21 / `270°` | `2026-12-22 04:50` | `2026-12-22` | `-7` | Highest cultural recognition; also triggers `.winterSolstice` festival (`SecondHandCast.swift:116`) |
| **小寒** (Minor Cold) | 22 / `285°` | `2027-01-05 22:10` | `2027-01-05` | `+7` | Nearest upcoming term; natural pair for `-8°C` Snowman + frost demo |
| **大寒** (Major Cold) | 23 / `300°` | `2027-01-20 15:30` | `2027-01-20` | `+22` | Deep winter snow showcase |
| **立春** (Start of Spring) | 0 / `315°` | `2027-02-04 09:46` | `2027-02-04` | `+37` | Iconic spring milestone; ideal for Almanac Scrub "+37d" jump |
| **清明** (Pure Brightness) | 4 / `15°` | `2027-04-05 08:17` | `2027-04-05` | `+97` | Ideal for spring rain (`weatherCode: 63`, `feelsLike: 15°C`) |
| **夏至** (Summer Solstice) | 9 / `90°` | `2027-06-21 22:10` | `2027-06-21` | `+174` | High summer showcase (`feelsLike: 34°C`, `.melting` + heat shimmer) |
| **秋分** (Autumn Equinox) | 15 / `180°` | `2027-09-23 14:01` | `2027-09-23` | `+268` | Crisp autumn equinox |

### 1.6 Staging Matrix for the 4 Wave-1 Hero Scenes (`map-009`)

| Wave-1 Hero Scene | Capture Source | `-debugPlace` / `-debugClock` / `-debugScrubDays` | Staged `wx_*.json` Parameters (`quarterHours: null`) | Action to Capture |
|---|---|---|---|---|
| **1. Idle iPad Desk Makeover** | Physical iPad (real desk `9:16` video) + Simulator hero cut | Shanghai `31.23,121.47`, `-debugClock 10:09` (classic watchmaking 10:09 hands framing Keeper) | `weatherCode: 0`, `temperature: 18`, `apparentTemperature: 18`, `windSpeed: 8` (`.content` cap & vest, clean pale day plate) | Wait >4.5 s for chrome fade; smooth slow desk pan / live second-hand sweep. |
| **2. Temperature Keeper Outfits + Tap** | Simulator + Physical iPad close-up | Beijing `39.90,116.40`, `-debugClock 10:10` (3 fast cuts: Cold → Mild → Hot) | **Cold**: `code 73`, `temp -4`, `feels -8` (`.snowman` + full frost + snow drift)<br>**Rain/Cool**: `code 63`, `temp 10`, `feels 8` (`.bundled` + umbrella)<br>**Hot**: `code 0`, `temp 34`, `feels 35` (`.melting` + heat shimmer + drips) | Tap Keeper (`pokeKeeper` 0.8 s hop + 5.5 s vignette) and press `k` (or 0.45 s long-press) to cycle `pangmiCat` / `keeper`. |
| **3. Glass Rain/Snow + Day/Night Sky** | Simulator (`recordVideo` or `DialPreview` 60fps sequence) | Shanghai `31.23,121.47`:<br>• Dusk: `-debugClock 16:58`<br>• Night: `-debugClock 21:15`<br>• Storm: `-debugClock 20:30` | • Dusk: `code 0`, `feels 16` (`GlassGoldenHour`)<br>• Night: `code 0`, `feels 8` (`GlassStars` + `GlassMoonlight`)<br>• Storm: `code 95`, `temp 14`, `feels 11`, `windSpeed 28` (`GlassLightning` 4 s cycle + 32 `GlassRain` drops + `GlassWind`)<br>• Snow: `code 73`, `temp -3`, `feels -6` (`GlassSnow` + frost) | Hold 4.5–5.0 s on Storm so at least one full 4.0 s lightning double-flicker lands cleanly. |
| **4. Outer-Rehaut Almanac Scrub & Solar Terms** | Physical iPad finger drag + Simulator `-debugScrubDays` | Beijing `39.90,116.40`, `-debugClock 10:09`, `-debugScrubDays 7` (`小寒`) or `-debugScrubDays 37` (`立春`) | Span `hours[]` across target date (for `.fresh` look) or let `wx_*-archive.json` serve recorded weather | Circular finger drag on outer Rehaut (`r ≥ 0.45R`, 80–120 Hz, `±14°` Carriage pendulum tilt), or `Shift+→` day-step + press `t` to reveal iPad Telemetry column. |

### 1.7 Local Simulator Inventory, `simctl io recordVideo`, and `DialPreview` (`ImageRenderer`)

**Installed Xcode & Simulator runtimes (verified)**:
- **Xcode**: `Xcode 27.3` (`Build 27C47`).
- **Runtimes**: `iOS 26.5 (23F77)` and `iOS 27.1 (24A94425)`.
- **Available iPad Simulators (all on `iOS 26.5`)**:
  - `iPad Pro 13-inch (M5)` — best 4:3 (~1.33:1) aspect ratio for full-bleed desk clock hero framing.
  - `iPad Pro 11-inch (M5)` — slightly wider (~1.43:1), matches modern 11-inch iPads.
  - `iPad Air 13-inch (M4)`, `iPad Air 11-inch (M4)`, `iPad (A16)`, `iPad mini (A17 Pro)`.
  - *(Note: `iOS 27.1` currently only has `iPhone Duo` provisioned; no iPad simulator is created under `27.1`.)*

**`xcrun simctl io` capture verification**:
- Command: `xcrun simctl io <SIM_UDID> recordVideo --codec=hevc --mask=black --force clip.mov` (or `--codec=h264`).
- Writes `'Recording started'` to stderr once the first frame is processed; send `SIGINT` (`kill -INT $PID`) to flush and finalize the `.mov` cleanly.
- Static PNG: `xcrun simctl io <SIM_UDID> screenshot --type=png --mask=black shot.png`.
- **Frame-rate behavior (code-verified in `FrameClock.swift:99-103`)**:
  - `FrameClock.Tier.passive` requests `CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30)`. Therefore, passive Simulator screen recordings capture smooth **30 fps** motion (with the second hand advancing cleanly; `DialCanvas` runs synchronously via `Canvas(rendersAsynchronously: false)`).
  - `FrameClock.Tier.scrubbing` (while dragging the Rehaut) requests `80–120 Hz`, so `simctl io recordVideo` captures full **60 fps** fluidity during Rehaut scrubbing.
  - Avoid `Keep Screen On: Always` while unplugged on a physical iPad (`batteryThrottle` drops `FrameClock` to `.nightstand` = 1 Hz tick, `PangmiClockApp.swift:41`, `FrameClock.swift:50-56`). Keep the physical iPad plugged into power or set Keep Screen On to `While Charging`.

**High-DPI static & synthetic 60 fps captures via `DialPreview` + `ImageRenderer` (`AGENTS.md`, `Package.swift:7`, `DialCanvas.swift:5-19`)**:
- `app/Packages/ClockCore/Package.swift` targets `[.iOS(.v18), .macOS(.v15), .watchOS(.v11)]`, and `DialCanvas` is a pure SwiftUI `Canvas(rendersAsynchronously: false)` view.
- Following the temporary `DialPreview` workflow in `AGENTS.md` (add temporary executable target → render `DialCanvas(frame:)` via `SwiftUI.ImageRenderer` with `renderer.scale = 2.0` at e.g. `1080x1080` pt → `2160x2160` px PNG → delete `Sources/DialPreview` and restore `Package.swift`), we can generate:
  - Pixel-perfect, zero-artifact, transparent-or-black-surround high-DPI dial stills (`2160x2160` px) for Xiaohongshu `3:4` carousel cards (e.g., side-by-side outfit comparison grid of Snowman / Parka / Bundled / Summer / Melting).
  - Deterministic **60 fps** PNG frame sequences (stepping `date` and `ambientPhase` by `1/60 s`) piped directly into `ffmpeg` for buttery-smooth time-lapse transitions (dawn → noon → golden hour → starry night) that aren't limited by `FrameClock.Tier.passive`'s 30 Hz cap.

---

## 2. Local Mandarin TTS Voiceover Capabilities

### 2.1 Primary Engine: `tts` CLI (Gemini TTS)

Verified directly via `tts --help`:

- **Command**: `tts <text> <output_path> [OPTIONS]` (also accepts `-j '<json>'`, `@FILE`, or `-` stdin).
- **Text capacity & style control**: `1..15000` characters. **Supports natural-language style/delivery instructions inline** (e.g. instructing warm, unhurried, conversational Mandarin maker narration, natural pauses, gentle enthusiasm).
- **Models (`--model`)**: Defaults to configured `modelRoles.speech`; explicit selectors include `'gemini-3.8-flash-tts'`, `'gemini-3.8-flash-lite-tts'`, `'gemini-2.5-pro-tts'`, `'gemini-2.5-flash-tts'`.
- **Voices (`--voice-id`)**: Gemini prebuilt voice names; defaults to `'Kore'`. Documented examples: `'Kore'`, `'Aoede'`, `'Achernar'`, `'Algieba'`, `'Alnilam'`, `'Achird'`.
- **Multi-speaker (`--speakers`)**: Repeatable JSON objects `{"speaker": "Host", "voice_id": "Kore"}` for dialogue scripts (not needed for Wave-1 single-maker monologue, available if desired).
- **Output formats**:
  - `.wav`: written natively (uncompressed PCM — **always use `.wav` for editing/mixing in `ffmpeg`** to avoid double lossy compression).
  - `.mp3`: transcoded automatically via `ffmpeg` (`--bit-rate`, default `192000` bps).
- **Mandarin warm maker-voice fit** `[Inferred / To confirm]`: Gemini 2.5/3.8 TTS models natively synthesize natural Mandarin Chinese with expressive prosody controlled by prompt instructions, making them vastly more natural than macOS system voices for Douyin/Xiaohongshu narration. However, **voice selection (`Kore` vs `Achird` vs `Algieba` vs `Aoede`) and exact Chinese style prompt phrasing must be auditioned on a 10-second sample of the finalized Wave-1 script** before locking the production voice.

**Verified invocation pattern**:
```bash
tts \
  --model gemini-2.5-pro-tts \
  --voice-id Achird \
  --text "用温暖、自然、不紧不慢的独立开发者聊天语气朗读以下中文旁白：很多人家里都有一台吃灰的旧 iPad，放着可惜，卖了又不值钱。其实只要给它换上一个真正活着的桌面天气时钟……" \
  --output-path /tmp/vo_hook.wav
```
*(Fine speed adjustments of ±3–8% after synthesis can be applied cleanly without pitch shift via `ffmpeg -i vo.wav -af "atempo=1.06" vo_paced.wav`.)*

### 2.2 Offline Fallback: macOS `/usr/bin/say`

Verified via `/usr/bin/say -v '?' | grep -iE 'zh_|cmn'` (19 Chinese voices installed):
- **Primary standard voices**: `Tingting` (`zh_CN`, Mainland Mandarin), `Meijia` (`zh_TW`, Taiwan Mandarin), `Sinji` (`zh_HK`, Cantonese).
- **Compact/novelty voices (`zh_CN` & `zh_TW`)**: `Eddy`, `Flo`, `Grandma`, `Grandpa`, `Reed`, `Rocko`, `Sandy`, `Shelley`.
- **Shell gotcha**: Inside omp's bash environment, bare `say` resolves to an in-process builtin; always invoke `/usr/bin/say`.
- **Production verdict**: Useful strictly for **offline rough-cut timing validation** (`/usr/bin/say -v Tingting -r 195 -o /tmp/scratch.aiff "..."` → `afconvert` or `ffmpeg` to WAV). Too mechanical for final Douyin/Xiaohongshu publication.

### 2.3 Local Audio Post-Processing & Codecs

Verified binaries: `/opt/homebrew/bin/ffmpeg` (`9.1_1`), `/opt/homebrew/bin/ffprobe`, `/usr/bin/afconvert`.
- **Verified audio encoders**: `aac`, `aac_at` (Apple AudioToolbox — preferred on macOS for clean 192 kbps AAC), `libmp3lame`, `libopus`.
- **Verified mixing/mastering filters**: `highpass`, `lowpass`, `atempo`, `adelay`, `afade`, `volume`, `amix`, `sidechaincompress` (auto-ducking BGM under voiceover), `loudnorm` (EBU R128 loudness normalization), `dynaudnorm`, `volumedetect`.

---

## 3. Local Video Composition, Subtitle Burn-In, and Carousel Image Generation

### 3.1 Workstation Media Toolchain Audit

| Category | Tool / Component | Verified Path / Version | Status & Key Finding |
|---|---|---|---|
| **Video / Audio Core** | `ffmpeg` / `ffprobe` | `/opt/homebrew/bin/ffmpeg` (`9.1_1`, Apple clang 21) | **Installed**, with `libx264`, `libx265`, `h264_videotoolbox`, `hevc_videotoolbox`, `aac_at`, `scale`, `crop`, `pad`, `overlay`, `gblur`, `boxblur`, `xfade`, `fade`, `drawbox`, `sidechaincompress`, `loudnorm`, `amix`, `atempo`. **CRITICAL GAP: compiled without `libass` or `libfreetype` — `subtitles`, `ass`, and `drawtext` filters are MISSING.** |
| **Optional Full FFmpeg** | `ffmpeg-full` (Homebrew formula) | `ffmpeg-full 9.1` (`has libass: True`, `has freetype: True`) | **Not installed**, available via 1 command (`brew install ffmpeg-full`, keg-only) if `.ass` karaoke burn-in is ever needed. |
| **Headless Browser (HTML→PNG)** | Google Chrome | `/Applications/Google Chrome.app` (`159.0.8154.113`) | **Installed & verified live**: `--headless=new --window-size=1080,1440 --force-device-scale-factor=2 --screenshot=...` outputs `2160x2880` PNG in <1 s with native Chinese fonts. |
| **Playwright Chromium Cache** | `chrome-headless-shell` | `$HOME/Library/Caches/ms-playwright/chromium_headless_shell-1243/` | **Cached binary present**, though neither global `playwright` CLI nor Python `playwright` is installed. |
| **SVG → Transparent PNG** | `rsvg-convert` & `cairosvg` | `/opt/homebrew/bin/rsvg-convert` (`2.63.5`, Cairo 1.18.6, Pango 1.59.0, HarfBuzz 15.2.0, Fontconfig 2.18.4); `/opt/homebrew/bin/cairosvg` (`2.9.0`) | **Installed & verified live**: `rsvg-convert` renders `1080x1920` RGBA Chinese subtitle overlays with `PingFang SC` (`hasAlpha: yes`) in <0.2 s. |
| **Scripting Runtimes** | `node`, `bun`, `python3`, `uv` | `node v26.15.1`, `bun 1.3.14`, `python3 3.15.3`, `/opt/homebrew/bin/uv` | **Installed**. Note: system `python3` has **no** `PIL`/`Pillow`, `playwright`, `cairosvg` (Python import), `numpy`, or `moviepy`. Use `node`/`bun`, `rsvg-convert`, `sips`, or `uv run --with pillow` if Python imaging is needed. |
| **macOS Native Image Tools** | `sips`, `qlmanage` | `/usr/bin/sips`, `/usr/bin/qlmanage` | **Installed** (resize, format convert, metadata inspect). `magick` / `convert` (ImageMagick) is **MISSING**. |
| **Agent Video Skills** | `hyperframes`, `media-use`, `embedded-captions` | `$HOME/.agents/skills/{hyperframes,media-use,embedded-captions}` | Skill repos & Node scripts (`audio-duck.mjs`, `safe-zones.cjs`, `render-and-composite.sh`, etc.) exist locally; standalone `hyperframes` binary is **not** on `PATH` (invoked via `npx` if used). |

### 3.2 Verified Installed Chinese Fonts (for Subtitles & Carousel Slides)

Verified via `fc-list :lang=zh family style`:
- **Primary UI & Subtitle Sans**: `PingFang SC` (苹方-简 — `Ultralight`, `Thin`, `Light`, `Regular`, `Medium`, `Semibold`) — sharpest legibility on mobile feeds and matches iPadOS UI natively.
- **Bold Cover / Hook Headlines**: `Lantinghei SC` (兰亭黑-简 — `Extralight`, `Demibold`, `Heavy`) and `Hiragino Sans GB` (冬青黑体简体中文 — `W3`, `W6`).
- **Editorial / Solar Term Serif Accent**: `Songti SC` (宋体-简) and `STSong`; calligraphic accent `Kaiti SC` (楷体-简 — `Regular`, `Bold`, `Black`).
- **Not installed**: `Noto Sans CJK` / `Source Han Sans` are **absent** — do not reference them in CSS/SVG without fallback to `"PingFang SC", "Hiragino Sans GB", sans-serif`.

### 3.3 Recipe A — Framing 4:3 iPad Simulator + 9:16 Real-iPad Clips into `1080x1920` Vertical MP4

PangmiClock's full-screen surround is pure `#000000` (`DialTheme.swift:79`), so a 4:3 iPad Simulator recording (`1080px` wide → `810px` tall centered in `1080x1920`) blends seamlessly into a pure-black horological studio canvas with generous top space for a Chinese chapter header and bottom safe-zone space for rhythm subtitles:

```bash
# 1. Place 4:3 iPad Simulator capture cleanly inside 1080x1920 (dial centered slightly above midpoint at y=460
#    to clear Douyin/XHS bottom caption & right-rail UI safe zones)
ffmpeg -y -i sim_ipad_4x3.mov \
  -vf "fps=30,scale=1080:-2:flags=lanczos,pad=1080:1920:(ow-iw)/2:460:color=black,format=yuv420p" \
  -c:v libx264 -preset slow -crf 17 -pix_fmt yuv420p -movflags +faststart \
  -an clip_sim_9x16.mp4

# 2. Normalize a real physical-iPad 9:16 handheld .MOV clip (auto-rotates metadata, center-crops to exact 1080x1920)
ffmpeg -y -i real_desk_ipad.mov \
  -vf "fps=30,scale=1080:1920:force_original_aspect_ratio=increase:flags=lanczos,crop=1080:1920,format=yuv420p" \
  -c:v libx264 -preset slow -crf 17 -pix_fmt yuv420p -movflags +faststart \
  clip_real_9x16.mp4
```
*(For fast drafts, swap `-c:v libx264 -preset slow -crf 17` for Apple Silicon hardware encoding `-c:v h264_videotoolbox -b:v 10M -pix_fmt yuv420p`; use `libx264 -crf 17` for final master quality.)*

### 3.4 Recipe B — Mixing TTS Narration + Subtle Foley + Optional Ducked BGM

Uses only filters verified present in local `ffmpeg 9.1_1` (`sidechaincompress`, `loudnorm`, `amix`, `highpass`, `aac_at`):

```bash
# Inputs: 0 = narration_vo.wav, 1 = bgm_loop.wav (optional), 2 = foley_tick.wav (optional)
# Auto-ducks BGM by ~10 dB whenever narration speaks, normalizes voice to -14 LUFS / -1 dBTP
ffmpeg -y -i narration_vo.wav -i bgm_loop.wav -i foley_tick.wav \
  -filter_complex "\
    [0:a]highpass=f=80,loudnorm=I=-14:TP=-1.0:LRA=7,asplit=2[vo_mix][vo_sc]; \
    [1:a]volume=-14dB[bgm_lvl]; \
    [bgm_lvl][vo_sc]sidechaincompress=threshold=0.02:ratio=6:attack=20:release=350[bgm_ducked]; \
    [2:a]volume=-18dB[foley_lvl]; \
    [vo_mix][bgm_ducked][foley_lvl]amix=inputs=3:duration=first:dropout_transition=2,alimiter=limit=0.95[out]" \
  -map "[out]" -c:a aac_at -b:a 192k -ar 48000 master_audio.m4a
```
*(If pairing platform in-app BGM during manual Douyin/XHS upload instead of baking BGM locally, drop input `[1:a]` and export narration + subtle foley only.)*

### 3.5 Recipe C — Crisp Chinese Rhythm Subtitles Inside Safe Zones (Zero-Install Verified Path)

Because local `ffmpeg 9.1_1` omits `libass` and `drawtext`, **do not use `-vf subtitles=` or `-vf drawtext=`** unless `ffmpeg-full` is installed first. Instead, generate one transparent `1080x1920` RGBA PNG per subtitle beat with `rsvg-convert 2.63.5` (verified live above) and composite via `ffmpeg`'s native `overlay`:

**Step 1 — Generate transparent RGBA subtitle cards from SVG (`rsvg-convert`, Pango + HarfBuzz)**:
```xml
<!-- sub_01.svg: placed at y=1360..1460 inside verified safe zone, clearing Douyin bottom caption + right action rail -->
<svg xmlns="http://www.w3.org/2000/svg" width="1080" height="1920">
  <rect x="110" y="1364" width="760" height="92" rx="22" fill="rgba(12,16,26,0.78)" stroke="rgba(255,255,255,0.12)" stroke-width="1.5"/>
  <text x="490" y="1426" text-anchor="middle" font-family="PingFang SC" font-weight="600" font-size="44" fill="#F6F1E8">
    把吃灰 <tspan fill="#F2B866">iPad</tspan> 变成会换衣服的时钟
  </text>
</svg>
```
```bash
rsvg-convert -o sub_01.png sub_01.svg
```
*(Keep subtitle blocks left-biased or centered within `x: 72..900` and `y: 1280..1480` on a `1080x1920` canvas to clear Douyin/XHS right-edge icons and bottom description area; exact pixel safe zones will be locked alongside `research/009` platform specs.)*

**Step 2 — Composite timed subtitle PNGs + master audio onto the vertical video**:
```bash
ffmpeg -y -i video_9x16.mp4 -i master_audio.m4a \
  -loop 1 -i sub_01.png -loop 1 -i sub_02.png \
  -filter_complex "\
    [0:v][2:v]overlay=0:0:enable='between(t,0.20,2.80)':shortest=1[v1]; \
    [v1][3:v]overlay=0:0:enable='between(t,2.85,5.60)':shortest=1[vout]" \
  -map "[vout]" -map 1:a \
  -c:v libx264 -preset slow -crf 17 -pix_fmt yuv420p -movflags +faststart \
  -c:a copy final_douyin_9x16.mp4
```
*(Alternative if `.ass` karaoke timing is preferred later: install `brew install ffmpeg-full` and run `/opt/homebrew/opt/ffmpeg-full/bin/ffmpeg -i video_9x16.mp4 -vf "ass=subs.ass"` referencing `Fontname=PingFang SC`.)*

### 3.6 Recipe D — Exporting `3:4` High-DPI PNG Carousel Slides from HTML/CSS Templates

Verified live on this workstation with zero additional packages (`pixelWidth: 2160`, `pixelHeight: 2880`):

```bash
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"

# Render 1080x1440 CSS viewport at @2x -> crisp 2160x2880 (3:4) PNG for Xiaohongshu carousel
"$CHROME" \
  --headless=new \
  --disable-gpu \
  --hide-scrollbars \
  --window-size=1080,1440 \
  --force-device-scale-factor=2 \
  --screenshot="/abs/path/out/slide-01.png" \
  "file:///abs/path/templates/slide-01.html"
```

**Template rules verified against local workstation fonts**:
- Declare `font-family: "PingFang SC", "Hiragino Sans GB", -apple-system, sans-serif;` for body/UI copy, `"Lantinghei SC", "PingFang SC", sans-serif` (`font-weight: 700–900`) for bold cover hooks, and `"Songti SC", "STSong", serif` for Solar Term / watchmaking badges.
- Embed high-DPI `DialPreview` or Simulator PNG captures via relative `file://` `<img src="...">` paths inside the HTML template; Chrome headless composites CSS glass cards, gradients, typography, and embedded dial stills in a single pass.
- For batch export of all 7–9 slides, drive `"$CHROME"` in a short `bun` or `bash` loop (under 1 second per slide) and verify dimensions with `sips -g pixelWidth -g pixelHeight out/*.png`.

---

## Verification & Open Decisions for Downstream Tickets

- **Verified by direct code read & live execution**: All 7 `#if DEBUG` flags, App Group `wx_<lat>_<lon>.json` schema and `quarterHours` precedence, WMO/feels-like/frost/heat/sky thresholds, 2026–2027 `CAstronomy` Solar Term dates, 6 local iPad Simulators on `iOS 26.5`, `devicectl device copy` App Group support, `tts --help` schema, `/usr/bin/say` Chinese voices, `ffmpeg 9.1_1` missing `libass`/`drawtext`, `rsvg-convert` RGBA Chinese PNG render, and `Google Chrome 159` headless `2160x2880` 3:4 PNG render.
- **Remaining audition step (`[Inferred / To confirm]`)**: Audition 2–3 Gemini TTS `--voice-id` options (`Achird`, `Kore`, `Algieba`, `Aoede`) on a 10-second Mandarin sample from the finalized Wave-1 script to lock the exact voice ID, model (`gemini-2.5-pro-tts` vs `gemini-3.8-flash-tts`), and style instruction string.
