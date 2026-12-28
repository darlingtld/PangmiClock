---
id: "031"
title: "Open-Meteo 15-minute, current weather, and elevation-corrected micro-grid API contract"
parent: map-005
labels:
  - wayfinder:research
status: closed
assignee: research-agent
blocked_by: []
---

## Question

Verify from primary Open-Meteo documentation and commercial API specifications the exact capabilities, billing weights, regional coverage, and payload contracts needed to upgrade PangmiClock from hourly-only forecasts to 15-minute/current micro-grid temperature data:

- **15-minute (`minutely_15`) and `current` availability**: Which temperature and weather variables (`temperature_2m`, `apparent_temperature`, `weather_code`, `precipitation`, `wind_speed_10m`, etc.) are supported in `minutely_15` and `current`? What is the real regional coverage across North America, Europe, China/East Asia, and the rest of the world (which models supply native 15-minute steps vs interpolated hourly values, and what does the API return when a region lacks native 15-minute data)?
- **Forecast window & refresh cadence**: How often do Open-Meteo `minutely_15`, `current`, and `hourly` endpoints update upstream, and what are the default/configurable `past_minutely_15` and `forecast_minutely_15` ranges?
- **Call-weight and commercial quota math**: How does Open-Meteo calculate API call weight when a single `/v1/forecast` GET combines `current` + `minutely_15` (e.g., 24h) + `hourly` (10 variables, `-24h..+72h`)? Does combining them keep the request at weight `1.0` or multiply call consumption against our 36 calls/day per-device budget?
- **Spatial precision & elevation downscaling**: How does Open-Meteo handle `0.01°` (~1.1 km) vs `0.02°` (~2.2 km) coordinates, including automatic 90 m Copernicus DEM elevation temperature lapse-rate correction? What payload size should we expect for `-24h..+72h` hourly + 24h `minutely_15` + `current` (must stay well below WidgetKit's 100 KB App Group snapshot budget)?
- **Exact JSON schema**: Confirm exact response keys and `timeformat=unixtime` / `timezone=GMT` behavior for `current` and `minutely_15` alongside `hourly`.

## Resolution

Verified against primary Open-Meteo documentation (`open-meteo.com/en/docs`, `/en/pricing`, `/en/features`, `/en/docs/elevation-api`, `/en/docs/model-updates`), the official `open-meteo/open-meteo` server source code (`docs/api-rate-limiting.md`, `ForecastapiController.swift`, `ForecastapiQuery.swift`, `ForecastApiResult.swift`, `GenericReader.swift`, `Gridable.swift`, `Interpolation.swift`), and live empirical probes against `api.open-meteo.com/v1/forecast` and model `meta.json` endpoints across 6 global cities. Full findings and citations: [005-open-meteo-15min-current-microgrid.md](../../research/005-open-meteo-15min-current-microgrid.md).

### Key Verified Facts & Decision Inputs

1. **Call-Weight Formula & Commercial Quota Impact**:
   - Formula (identical on Free and `customer-api.open-meteo.com`): $\text{weight} = \max(1,\; (V / 10) \times \max(1, D / 14))$, where $V$ is the **un-deduplicated sum** of variables across `current + minutely_15 + hourly + daily` (fractional weights above `1.0` are not rounded up; reported in `X-RateLimit-Cost`).
   - Adding `minutely_15` or `current` on top of our existing 10 `hourly` variables **exceeds `1.0`**: `10h + 2 m15` = **`1.2`**, `10h + 4 m15` = **`1.4`**, `10h + 4 m15 + 4 current` = **`1.8`**.
   - **Never request both `current` and `minutely_15` for overlapping variables**: `current` is literally a 1-step read (`interval: 900`) at `floor(now, 900s)` from the exact same `minutely_15` reader (`ForecastapiController.swift` L532), returning identical values while double-counting `V`.
   - **Weight-neutral `1.0` option verified**: Moving `temperature_2m` and `apparent_temperature` out of `hourly` (leaving 8 hourly vars) into `minutely_15` with `past_minutely_15=100&forecast_minutely_15=288` (`-24h..+72h`, 388 slots) keeps $V = 10$ and **`X-RateLimit-Cost = 1.0`** (`12.4 KB` wire / `46.0 KB` App Group Codable JSON), preserving all 36 calls/day (minor `0.1–1.6°C` full-hour divergence can occur at distant `+48h..+72h` model-handoff boundaries; alternatively, keeping all 10 `hourly` + 2 `minutely_15` for 25h costs `1.2` calls/fetch = 30 fetches/day within 36 weighted calls).
2. **Variable Support, Defaults, and Global Coverage**:
   - Every hourly `ForecastVariable` is accepted in both `minutely_15` and `current` (`0` nulls globally).
   - `past_minutely_15` allows `0..8928` (93 days, default `0`); `forecast_minutely_15` allows `0..1536` (16 days, **default `288` = 3 days / 72h** even when `hourly` uses `forecast_hours=72`, so always pass explicitly).
   - **Native 15-min `temperature_2m`**: North America (NOAA HRRR/RRFS 3 km, updated hourly) and France / Western Europe (Météo-France AROME 1.5 km, updated hourly). Central Europe (DWD ICON-D2 2.1 km, updated 3h / RUC 1h) supplies native 15-min precipitation/radiation/`weather_code`, interpolating temperature from hourly ICON-D2. **Mainland China, Japan, UK, Nordics, and RoW** have no native 15-min models (China uses global ECMWF IFS HRES 9 km + ICON + GFS, updated every 6h); Open-Meteo automatically upsamples via **cubic Hermite splines** (`.hermite`) for continuous fields and equal quarter-hour splits (`.backwards_sum`) for precipitation sums.
3. **Upstream Cadence**:
   - `current`/`minutely_15` step along the latest NWP model run (updated every **1h** NA/FR/UK/NL/Nordics, **3h** Central EU/JP, **6h** China/global; allow ~10m propagation across EU/NA servers). Fetching 24h+ of `minutely_15` ahead lets app & widgets advance every 15 minutes from local cache without increasing polling frequency.
4. **Coordinate Precision (`0.01°`), 90 m Copernicus DEM Downscaling, and Payload Budget**:
   - Open-Meteo automatically queries the **90 m Copernicus DEM (GLO-90)**, selects the best elevation-matched land cell in a `3×3` neighborhood (`cell_selection=land`), and applies **`-0.65 °C / 100 m`** (`0.0065 °C/m`) lapse-rate adjustment to `temperature_2m` (`GenericReader.swift` L235). Live tests (Mt. Tamalpais CA & Beijing Xiangshan) confirm `0.01°` (~1.1 km) shifts produce `0.2–2.6°C` real terrain adjustments even on global models in China. Keep default DEM downscaling (do not pass `elevation=nan` or noisy GPS altitude).
   - **Payload sizes**: Wire JSON is **`7.7–12.4 KB`** (`2.3–3.4 KB` gzip); serialized Swift `WeatherSnapshot` JSON in the App Group is **`27.2–46.0 KB`** — well below WidgetKit's 100 KB snapshot ceiling.
5. **JSON Schema (`timezone=GMT&timeformat=unixtime`)**:
   - Top-level adds `elevation` (m), `minutely_15_units`, `minutely_15` (`time: [Double]` at `:00/:15/:30/:45` UTC, stride `900s`), and optionally `current_units` / `current` (`time`, `interval: 900`, scalars). Note `/v1/archive` has `has15minutely: false` and `hasCurrentWeather: false`, so decode `minutely_15` as optional.
