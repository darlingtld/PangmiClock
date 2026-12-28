---
id: "037"
title: "Reconcile SPEC.md, GLOSSARY.md, and ClockCore/DialKit handoff contract"
parent: map-005
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "034"
  - "036"
---

## Question

Reconcile every resolved decision from [Open-Meteo 15-minute, current weather, and elevation-corrected micro-grid API contract](./031-open-meteo-15min-current-microgrid-research.md) through [Interactive visual prototype of Dial hourly thermal ring and Telemetry/Widget hourly strips](./036-hourly-thermal-ring-and-strip-visual-prototype.md) into a build-ready handoff package:

- Update `spec/SPEC.md` (§2, §4, §6, §7, §8, §9) and confirm `GLOSSARY.md` accurately defines any new domain terms introduced by this map.
- Lock the Swift 6 `Sendable` architecture contract across `ClockCore` (`WeatherSnapshot`, 15-minute/current series types, `WeatherReading`, `LocationKey`, `OpenMeteoProvider`, `SharedStore`/`WeatherService`), `DialKit` (`DialFrame`, `WeatherFace`, `DialRenderer` perimeter thermal cue), `app/App` (`PlaceStore`, `ClockModel`, `ClockScreen`, `TelemetryPanel`, `SettingsView`), and `app/Widget` (`DialProvider`, `DialWidgetView`).
- Define unit test invariants (`ClockCoreTests`, `DialKitTests`) and `DialPreview` visual verification cases so implementation can execute cleanly without further product ambiguity.

## Resolution

Reconciled all settled decisions from tickets `031`–`036` into `spec/SPEC.md` and `GLOSSARY.md`, and locked the Swift 6 `Sendable` architecture contract and verification gate for engineering handoff.

### 1. Specification & Glossary Updates
- **`GLOSSARY.md`**: Confirmed canonical **Thermal Arc** definition alongside **Forecast Ring** (zero implementation details).
- **`spec/SPEC.md`**: Updated header decision trails/prototype links (`map-005`, `prototypes/036-hourly-temperature/index.html?variant=A`), §4 (**Forecast Ring and Thermal Arc**), §6 (**15-minute Weather Scrub**, **`0.1°` + `(HH:MM)` Telemetry readout**, responsive **24h / 6h hourly strip**, tap-to-refresh `Updated` row, pinned Settings **"Current Location"** row), §7 (weight-neutral `1.0` `8h + 2 m15` Open-Meteo contract, 15-minute floor-step `WeatherReading`, `HTTP 403` backoff, lifecycle-driven one-shot `WhenInUse` + WidgetKit location, adaptive `0.01°`/`0.05°` `LocationKey`, 10-min travel throttle, 7-day / 16-cell cache pruning, `preferredLocale` iOS 18–26 geocoding), §8 (**Thermal Arc** on widgets, Medium 4h row, iPad Extra-Large 8h strip, monochrome omission, bounded WidgetKit location lookup), and §9.2 (`DialLayout` **Thermal Arc** constants).

### 2. Swift 6 `Sendable` Implementation Handoff Contract

#### `ClockCore` (`Weather.swift`, `OpenMeteoProvider.swift`, `SharedPlaces.swift`, `SharedStore.swift`)
- **New value types**:
  - `public struct QuarterHourTemperature: Sendable, Codable, Equatable` (`time: Date`, `temperature: Double`, `apparentTemperature: Double`).
  - `public struct ThermalMark: Sendable, Equatable` (`hoursAhead: Int` `1...11`, `feelsLike: Double`, `band: ThermalBand`).
- **`WeatherSnapshot`**:
  - Add optional backward-compatible `public var quarterHours: [QuarterHourTemperature]? = nil` and `public var elevation: Double? = nil`.
  - Add `public func quarterHour(at date: Date) -> QuarterHourTemperature?` (`q.time <= date && date.timeIntervalSince(q.time) < 900`), `public func thermalMarks(at date: Date) -> [ThermalMark]` (`1...11`), and `public func upcomingHours(from date: Date, count: Int) -> [HourWeather]`.
  - Update `dayRange(at:calendar:)` to read `quarterHours` for the civil day when present, falling back to `hours`, guaranteeing the live 15-minute temperature never falls outside the displayed daily range.
- **`WeatherReading`**:
  - Expose resolved `temperature: Double`, `apparentTemperature: Double`, `thermalTime: Date`, and `isQuarterHour: Bool` via 15-minute floor-step precedence (`forecast.quarterHour(at:)` → `forecast.hour(at:)` → `archive.hour(at: shifted)`).
- **`OpenMeteoProvider`**:
  - Split `/v1/forecast` into 8 `hourly` variables (`past_hours=24&forecast_hours=72`) + 2 `minutely_15` variables (`temperature_2m`, `apparent_temperature`, `past_minutely_15=100&forecast_minutely_15=288`), omitting `current`, retaining `timezone=GMT&timeformat=unixtime` and default 90 m Copernicus DEM elevation downscaling (`X-RateLimit-Cost = 1.0`).
  - During `decode`, align each full-hour `HourWeather`'s `temperature` and `apparentTemperature` from the matching `minutely_15` timestamp and decode optional `minutely_15` / `elevation` cleanly so `/v1/archive` continues decoding with `quarterHours == nil`.
- **`LocationKey`**:
  - Support adaptive quantization `public init(latitude: Double, longitude: Double, step: Double = 0.01)` (`0.01°` for `.fullAccuracy`, `0.05°` for `.reducedAccuracy` / `horizontalAccuracy > 1500 m`).
- **`SharedPlaces` & `SharedStore` / `WeatherService`**:
  - Extend `SharedPlaces.Place` with optional `updatedAt: Date?`, `isReducedAccuracy: Bool?`, `nameLanguage: DialLanguage?` (`decodeIfPresent` backward compatibility) and add monotonic write guard `SharedPlaces.saveCurrentLocation(_:)` (never clobbering newer fixes or overwriting a valid `name` with `""`) plus a small `(cell, language)` geocode cache.
  - Extend `WeatherService` backoff to include `WeatherError.http(403)` alongside `429` and `>= 500`, enforce a 10-minute cross-cell GPS travel network cooldown (serving cached cells immediately), and prune unused non-saved `wx_*.json` / `-archive.json` files older than 7 days (max 16 extra cells LRU).

#### `DialKit` (`DialLayout.swift`, `KeeperState.swift`, `DialRenderer.swift`)
- **`DialLayout`**: add `thermalArcRadius: CGFloat = 0.880`, `thermalArcWidth: CGFloat = 0.012`, `thermalArcWidthCompact: CGFloat = 0.017`.
- **`WeatherFace`**: add `public var thermalArc: [ThermalMark] = []`, populated from `reading.series.thermalMarks(at: date)` when `reading.source == .forecast && freshness != .unavailable` (empty for `.unavailable` and `.recorded` **Almanac Scrub**).
- **`DialRenderer.drawThermalArc(_:)`**: invoke inside `drawChapterRing` right before `drawForecastRing` and the minute track/5-minute ticks so major ticks cleanly segment the ribbon into 1-hour divisions. Use smoothstep band interpolation across `+1h..+11h`, subtle dark hairline underlay when `theme.darkness < 0.35`, soft satin halo on dark plates, `1 - frame.weather.desaturation` fade, and early exit when `mono` or `thermalArc.isEmpty`.

#### `app/App` & `app/Widget`
- **Shared `@MainActor` one-shot `LocationFetcher`**: reusable `CLLocationManager` wrapper (`100 m` accuracy, `1 km` in Low Power Mode, fresh `manager.location` check before `requestLocation()`, strict `3–5 s` timeout calling `stopUpdatingLocation()` on cancel).
  - **Main app (`PlaceStore`, `ClockModel`, `ClockScreen`, `PangmiClockApp`)**: trigger on cold launch, `scenePhase == .active` (immediate if `> 30 s` backgrounded, else `60 s` debounce), immediately before the 30-min desk refresh tick, and on explicit Settings/Telemetry refresh. Gate cell changes on `>= 500 m` displacement into a new `LocationKey`.
  - **Widget (`DialProvider`)**: for `.currentLocation` (when `!context.isPreview && isAuthorizedForWidgetUpdates`), run `LocationFetcher` + conditional `2–3 s` reverse geocode, persist via `SharedPlaces.saveCurrentLocation(_:)`, and fall back to cached `SharedPlaces.currentLocation()`.
- **Reverse geocoding fix**: `@MainActor` helper passing `preferredLocale` matching `settings.language` (`en` / `zh-Hans` / `zh-Hant`), using `MKReverseGeocodingRequest` → `addressRepresentations?.cityName` (iOS 26+, fixing `item?.name` street-address bug) and `CLGeocoder` → `locality` (iOS 18–25), gated on cell or language change.
- **UI surfaces**:
  - `SettingsView`: pinned top "Current Location" row with checkmark + localized status subtitle (`City`, `City · Approximate`, or denied + "Open Settings").
  - `TelemetryPanel`: `0.1°` air & feels-like + `(HH:MM)` slot, embedded hourly temperature strip (`24h` scrollable for `.sheet`/`.column`, `6h` fixed for `.row`, synced with Weather/Almanac Scrub), and tap-to-refresh on `Updated` row (5-min cooldown).
  - `DialWidget`: Medium `InfoColumn` 4-hour preview row; iPad `ExtraLargePanel` 8-hour horizontal temperature strip.

### 3. Implementation Verification Gate
- **`ClockCoreTests`** (`cd app/Packages/ClockCore && swift test`):
  1. `OpenMeteoProvider.request` emits 8 `hourly` + 2 `minutely_15` (`past_minutely_15=100`, `forecast_minutely_15=288`, no `current`, total `V = 10`).
  2. `OpenMeteoProvider.decode` aligns full-hour temperatures across `:45` boundaries with zero dropped hours and decodes legacy/archive JSON without `minutely_15`.
  3. `WeatherReading.resolve` steps cleanly on `floor(t, 900s)`, falls back cleanly to `hours` then `archive`, and `dayRange` always brackets the resolved 15-minute temperature.
  4. `WeatherService` backs off on `HTTP 403` / `429` / `5xx`, enforces the 10-min GPS cross-cell fetch cooldown while serving cached cells, and prunes stale unused `wx_*.json` files (>7 days / >16 cells).
  5. Adaptive `LocationKey` (`0.01°` vs `0.05°`) and monotonic `SharedPlaces.saveCurrentLocation(_:)` reject stale timestamps and never clobber a valid name with `""`.
- **`DialKitTests` + `DialPreview` Visual Gate**:
  1. Verify `thermalMarks(at:)` generates `+1h..+11h` marks, fades with `.aging`, and clears on `.unavailable` and `.recorded` (**Almanac Scrub**).
  2. Render PNGs via temporary `DialPreview` for a Cold Front + Rain scenario across porcelain Day, obsidian Night, Always Dark, StandBy `.monochrome`, and compact Medium widget; visually confirm zero collision between `0.880R` **Thermal Arc**, `0.908R` **Forecast Ring**, `0.785R..0.872R` batons, and `0.928R..0.985R` Astrolabe Rehaut.
- **Full app + widget build**: `cd app && xcodebuild -project PangmiClock.xcodeproj -scheme PangmiClock -configuration Debug -destination 'generic/platform=iOS Simulator' build`.
