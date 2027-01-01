---
id: "070"
title: "Atmospheric Profile data model, WMO/AQI modifier thresholds, and dual-endpoint budget contract"
parent: map-011
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "069"
---

## Question

Grounded in [Open-Meteo Air Quality API, WMO 28-code taxonomy, wind gusts, and multi-endpoint quota audit](./069-open-meteo-air-quality-wmo-and-gust-research.md), decide and lock PangmiClock's **Atmospheric Profile** data contract across Swift `ClockCore` and browser `Web Dial`:

1. **Atmospheric Profile schema on `WeatherFace`**:
   - Keep the 7 primary `WeatherCategory` values (`clear`, `partlyCloudy`, `overcast`, `mist`, `rain`, `snow`, `storm`) intact, and define the exact structured modifier fields carried by `WeatherFace` (e.g., precipitation intensity & phase: drizzle / steady / heavy / freezing rain / sleet-grains / hail; wind tier: calm / breezy / windy / gale; cloud density; humidity/mugginess; Air Quality state: clean / hazy / smoggy / dusty / sandstorm; plus solar day/twilight/night context).
   - Lock exact deterministic mapping rules from all 28 WMO codes + `precipitation`, `cloudCover`, `windSpeed` (and `wind_gusts_10m` if adopted), `humidity`, `feelsLike`, and Air Quality (`pm2_5`, `pm10`, `dust`, `us_aqi`) so there are zero ambiguous overlaps (e.g., rain washing out dust, snow vs freezing rain, rime fog `48`, hailstorm `96/99`).
2. **Air Quality dual-endpoint fetch, caching, and failure isolation**:
   - Define the `OpenMeteoProvider` + `SharedStore` (App Group, Watch, Web `localStorage`) fetch cadence, spatial cell quantization, TTL, and daily call-budget split so adding Air Quality never starves core Forecast refreshes.
   - Define exact fallback behavior when Air Quality is stale, unavailable, rate-limited, or outside Archive historical range during **Almanac Scrub** (core weather must remain `.fresh` while AQI modifier gracefully degrades to neutral).
3. **Cross-platform parity & golden vectors**:
   - Define the expanded `ClockCore` -> `web/fixtures/clockcore-golden.json` schema and deterministic debug overrides (`-debugWeather`, URL query params) so every extreme & compound **Atmospheric Profile** state can be reproduced identically in Swift and Web.

## Resolution

Locked the **Atmospheric Profile** data model, WMO 29-code and Air Quality modifier thresholds, dual-endpoint budget/isolation contract, and cross-platform parity rules (grounded in [Open-Meteo Air Quality API, WMO 28-code taxonomy, wind gusts, and multi-endpoint quota audit](./069-open-meteo-air-quality-wmo-and-gust-research.md)):

1. **`AtmosphericProfile` on `WeatherFace` + daylight-aware `KeeperProp`**:
   - Retain the 7 primary `WeatherCategory` cases (`clear`, `partlyCloudy`, `overcast`, `mist`, `rain`, `snow`, `storm`) and attach a 6-dimension `atmosphere: AtmosphericProfile` value to `WeatherFace`:
     - `precipitation`: `phase` (`none`, `drizzle`, `rain`, `freezingRain`, `sleet`, `snow`, `hail`) + `intensity` (`none`, `light`, `moderate`, `heavy`, aligned with AMS / Open-Meteo bands: drizzle `< 1.3`, light `1.3–2.5`, moderate `2.5–7.6`, heavy `>= 7.6` mm/h).
     - `wind`: `tier` (`calm < 12`, `breezy 12–28`, `windy 29–49`, `gale 50–74`, `storm >= 75` km/h, Beaufort 10 m mean) + `gustKmh: Double?` (`wind_gusts_10m`, used for sudden brace/flap/umbrella-flip cues at `>= 50` km/h).
     - `cloudDensity`: `clear < 20%`, `scattered 20–50%`, `broken 50–80%`, `overcast >= 80%`.
     - `fogKind`: `none`, `mist` (WMO `45`), `rimeFog` (WMO `48`).
     - `mugginess`: `comfortable <= 12.8°C`, `sticky 12.8–18.3°C`, `oppressive >= 18.3°C` derived locally via the Magnus dew-point formula (`a = 17.62, b = 243.12°C`) from temperature + `relative_humidity_2m` (zero extra API variables).
     - `airQuality`: `unknown`, `clean`, `haze(tier: light|moderate|heavy)`, `dust(tier: light|moderate|heavy, blowing: Bool)`.
   - Pass `isDaylight` (`sunAltitude > -0.833°`) into `KeeperProp.init` so `.sunglasses` is strictly daytime-only at the data layer.

2. **WMO 29-code mapping, null carry-forward, and Air Quality thresholds**:
   - Map `95, 96, 97, 99 -> .storm`; map unknown future codes by decade (`9x -> .storm`, `8x/6x/5x -> .rain`, `7x -> .snow`, `4x -> .mist`, else `.overcast`). Carry forward the previous valid hour's `weather_code` when Open-Meteo emits `null` (unified across Swift and Web).
   - Remap freezing drizzle/rain (`56, 57, 66, 67`) from `.snow` to `category = .rain` + `precipitation.phase = .freezingRain` (keeping Forecast Ring's ice/snow alert mark).
   - Map `99 -> .hail(.heavy)`; gate `96 -> .hail(.light)` behind `precipitation >= 2.5 mm/h` (else `.rain(.heavy)`) to prevent non-hail model false positives.
   - Drive haze/dust visuals strictly from raw concentrations (never lagged gas-mixed AQI):
     - `haze`: light `pm2_5 35–75` or `AOD 0.4–0.6`, moderate `75–150` or `0.6–1.0`, heavy `>= 150` or `>= 1.0`.
     - `dust`: light `dust 50–200` (or `pm10 >= 150` with `pm10/pm2_5 >= 2`), moderate `200–1000` (or `pm10 >= 350` with ratio `>= 2`), heavy/sandstorm `dust >= 1000` (or `pm10 >= 600`); set `blowing = true` when `windSpeed >= 29 km/h` or `gustKmh >= 50 km/h`.
     - When both haze and dust fire, dust leads with haze underneath; when `precipitation >= 2.5 mm/h`, apply a **50% wet-deposition visual attenuation** to haze/dust; clamp extreme values (e.g., Riyadh `dust > 4000` / East Asia CAMS bias) so hands and Dial Printing always stay legible.

3. **Dual-endpoint fetch variables, cache/quota split, failure isolation, and Almanac Scrub**:
   - Add `wind_gusts_10m` to `/v1/forecast` and `/v1/archive` (accepting `1.1` forecast call weight; omit `visibility` since Archive always returns null).
   - Fetch 6 hourly variables from `/v1/air-quality` (`pm2_5, pm10, dust, aerosol_optical_depth, us_aqi, european_aqi`, `past_hours=24&forecast_hours=72`, weight `1.0`); use only the first 4 for visuals while retaining the 2 AQI indices at zero extra call weight for potential future Telemetry/Complication copy.
   - Decouple Air Quality caching & quotas: `0.1°` key (`aq_%.1f_%.1f.json` added to `SharedStore.pruneCache`; Web `pangmi.web.aq.<0.1°>`), **180-minute TTL**, iPhone Air Quality sub-cap `<= 8/day` inside the `36/day` combined cap (preserving `>= 28/day` for Forecast); Widgets read shared cache (or 360-min fallback); paired Watch receives a trimmed 36 h Air Quality slice via WatchConnectivity (unpaired `<= 2/day` at 360-min TTL).
   - Isolate failure and staleness: split `aq.backoff.*` (native) and `aqBackoffUntilMs` (Web, forecast prioritized ahead of AQ in the sequential queue). Decode AQ arrays as optional `[Double?]`; on 429/timeout/all-null or `> 24 h` staleness (aging `> 12 h`), degrade only `airQuality` to `.unknown` while keeping core Forecast `.fresh`.
   - **Almanac Scrub history**: never fetch 367-day Air Quality batches; fetch on-demand `<= 14-day` windows (`weight 1.0`, cached permanently per cell+window) when scrubbing dates `>= 2022-08-04`, degrading silently to `.unknown` for earlier dates or offline/capped sessions.

4. **Cross-platform parity & debug overrides**:
   - Expand `web/fixtures/clockcore-golden.json` to assert all 29 WMO codes, null carry-forward, Magnus dew-point mugginess, Beaufort wind tiers, haze/dust classification + 50% wet attenuation, and daylight-gated `KeeperProp` identically across Swift `ClockCore` and `web/src/core/`.
   - Extend native launch flags and Web URL debug overrides to accept full **Atmospheric Profile** presets (WMO code, precipitation, wind/gust, humidity, PM2.5/PM10/dust/AOD, and solar time) so every compound scenario is deterministically reproducible.
