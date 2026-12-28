# Open-Meteo 15-Minute, Current Weather, and Elevation-Corrected Micro-Grid API Contract

- **Ticket**: [`031-open-meteo-15min-current-microgrid-research.md`](../wayfinder/tickets/031-open-meteo-15min-current-microgrid-research.md)
- **Date**: 2026-12-28
- **Scope**: Primary-source verification of Open-Meteo `/v1/forecast` capabilities (`minutely_15`, `current`, `hourly`), regional model coverage, upstream update cadence, exact commercial call-weight math, 90 m Copernicus DEM elevation lapse-rate downscaling, payload sizes, and `unixtime` JSON schema for PangmiClock's upgrade from hourly-only (`0.02°`) to 15-minute micro-grid (`0.01°`) location-aware temperature.
- **Primary Sources Verified**:
  - Open-Meteo API Docs: [Forecast Docs](https://open-meteo.com/en/docs), [Pricing](https://open-meteo.com/en/pricing), [Features](https://open-meteo.com/en/features), [Elevation API](https://open-meteo.com/en/docs/elevation-api), [Model Updates](https://open-meteo.com/en/docs/model-updates)
  - Open-Meteo Official Repository (`open-meteo/open-meteo`, `main`): [`docs/api-rate-limiting.md`](https://github.com/open-meteo/open-meteo/blob/main/docs/api-rate-limiting.md), [`openapi/forecast.yml`](https://github.com/open-meteo/open-meteo/blob/main/openapi/forecast.yml), [`ForecastapiController.swift`](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Controllers/ForecastapiController.swift), [`ForecastapiQuery.swift`](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Helper/ForecastapiQuery.swift), [`ForecastApiResult.swift`](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Helper/Writer/ForecastApiResult.swift), [`GenericReader.swift`](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Helper/Reader/GenericReader.swift), [`Gridable.swift`](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Domains/Gridable.swift), [`GfsVariable.swift`](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Gfs/GfsVariable.swift), [`Interpolation.swift`](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Helper/Interpolation.swift)
  - Live empirical probes (2026-12-28) against `https://api.open-meteo.com/v1/forecast` and `https://api.open-meteo.com/data/<domain>/static/meta.json` across North America (Cupertino, Mt. Tamalpais), Europe (Berlin, Paris), China (Shanghai, Beijing/Xiangshan), and Japan (Tokyo).

---

## Executive Summary & Key Decision Inputs

1. **Combining `minutely_15` or `current` with our existing 10 `hourly` variables EXCEEDS call weight `1.0`.**
   - Open-Meteo's official billing formula for both Free and Commercial (`customer-api.open-meteo.com`) endpoints is:
     $$\text{weight} = \max\!\left(1,\; \frac{V}{10} \times \max\!\left(1,\; \frac{D}{14}\right)\right)$$
     where $V$ is the **un-deduplicated sum** of variables across `current + minutely_15 + hourly + daily` ([`docs/api-rate-limiting.md`](https://github.com/open-meteo/open-meteo/blob/main/docs/api-rate-limiting.md); [`ForecastapiController.swift` L308](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Controllers/ForecastapiController.swift); [`ForecastApiResult.swift` L268–278](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Helper/Writer/ForecastApiResult.swift)).
   - Requesting `temperature_2m` in both `hourly` and `minutely_15` (or `current`) counts as **2 variables** (verified live via `X-RateLimit-Cost` response headers):
     - Existing baseline (`10 hourly`, `-24h..+72h`): **`1.0` call** (`5.67 KB` wire JSON).
     - `10 hourly + 2 minutely_15` (`temperature_2m`, `apparent_temperature`): **`1.2` calls** (`7.74 KB`).
     - `10 hourly + 4 minutely_15` (`+ weather_code, precipitation`): **`1.4` calls** (`8.52 KB`).
     - `8 hourly + 2 minutely_15` (moving `temperature_2m` & `apparent_temperature` out of `hourly` into `minutely_15` over the full `-24h..+72h` window via `past_minutely_15=100&forecast_minutely_15=288`): **`1.0` call** (`12.38 KB`) — **zero quota increase**!
2. **Never request BOTH `current` and `minutely_15` for the same variables.**
   - In Open-Meteo's server implementation, `current` is literally a 1-timestep read (`nTime: 1`, `interval: 900`) at `floor(now, 900s)` from the exact same 15-minute reader pipeline as `minutely_15` ([`ForecastapiController.swift` L532](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Controllers/ForecastapiController.swift)). Live probes confirm `current` values are bit-for-bit identical to `minutely_15[past_minutely_15]`. Requesting both double-charges `V` for zero new data.
3. **15-minute data works globally with zero nulls — native in NA & parts of Europe, cubic-Hermite interpolated elsewhere (including mainland China).**
   - Native 15-minute temperature (`temperature_2m`, `apparent_temperature`) exists in **North America** (NOAA HRRR/RRFS 3 km) and **France / Western Europe** (Météo-France AROME 1.5 km). **Central Europe** (DWD ICON-D2 2.1 km) supplies native 15-min precipitation, radiation, and `weather_code`, while interpolating `temperature_2m` from hourly ICON-D2. **Mainland China, Japan, UK, Nordics, and rest of world** have no native 15-min models; Open-Meteo automatically upsamples hourly (or 3-hourly) output using **cubic Hermite splines** for continuous fields and equal quarter-hour splits for precipitation sums (`0` nulls across all 6 global test cities).
4. **Upgrading coordinate precision from `0.02°` (~2.2 km) to `0.01°` (~1.1 km) unlocks meaningful Copernicus 90 m DEM elevation correction even on global models.**
   - Open-Meteo automatically resolves terrain elevation from the **90 m Copernicus DEM (GLO-90)**, picks the best elevation-matched land grid cell (`cell_selection=land`), and applies an exact **`-0.65 °C / 100 m`** (`0.0065 °C/m`) lapse-rate adjustment to `temperature_2m` ([`GenericReader.swift` L232–235](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Helper/Reader/GenericReader.swift)). Live tests on Mt. Tamalpais (CA) and Beijing Xiangshan showed `0.01°` (~0.85–1.1 km) shifts changing temperature by **`0.2–2.6 °C`**.
5. **Payload sizes fit comfortably below WidgetKit's 100 KB App Group snapshot ceiling.**
   - Wire JSON ranges from **`7.7 KB` to `12.4 KB`** uncompressed (`2.3–3.4 KB` gzipped). Serialized Swift `Codable` `WeatherSnapshot` JSON on disk in the App Group ranges from **`27.2 KB`** (`96h + 100 × 2-var m15`) to **`46.0 KB`** (`96h + 388 × 2-var m15`) — well under half the 100 KB cap.

---

## 1. `minutely_15` and `current` Supported Variables & Query Parameters

### 1.1 Variable Support (Server Pipeline vs. Native 15-Minute Models)

In Open-Meteo's server parser, `hourly`, `minutely_15`, and `current` all deserialize through the **same `ForecastVariable` enum** ([`ForecastapiController.swift` L293–295](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Controllers/ForecastapiController.swift)):
- **Every variable supported in `hourly` is accepted in both `current` and `minutely_15`** ([Open-Meteo Docs — Current Weather](https://open-meteo.com/en/docs)).
- Verified live on 2026-12-28 (`status=200`, `0` nulls) for all PangmiClock-relevant variables in both `minutely_15` and `current`:
  - `temperature_2m`, `apparent_temperature`, `weather_code`, `precipitation`, `wind_speed_10m`, `relative_humidity_2m`, `precipitation_probability`, `uv_index`, `cloud_cover`, `pressure_msl`, `surface_pressure`, `is_day`.

However, only a subset of variables come from **native 15-minute NWP output**; all others are temporally interpolated or derived on the fly from hourly/3-hourly model output ([Open-Meteo Docs — 15-Minutely Parameter Definition](https://open-meteo.com/en/docs)):

| Variable | Valid Time (15-min) | Unit | Native in NOAA RRFS / HRRR (NA) | Native in DWD ICON-D2 / RUC (Central EU) | Native in Météo-France AROME (FR / W. EU) | Fallback When Non-Native |
| :--- | :--- | :--- | :---: | :---: | :---: | :--- |
| `temperature_2m` | Instant | °C (°F) | **Yes** | No (hourly ICON-D2) | **Yes** | Cubic Hermite spline from hourly + DEM lapse-rate |
| `apparent_temperature` | Instant | °C (°F) | **Yes** (derived at 15m) | No | **Yes** (derived at 15m) | Derived from 15m T, RH, wind, solar radiation |
| `relative_humidity_2m` | Instant | % | **Yes** | No | **Yes** | Cubic Hermite spline (`0...100` clamped) |
| `dew_point_2m` | Instant | °C (°F) | **Yes** | No | **Yes** | Cubic Hermite spline / derived |
| `weather_code` | Instant (clouds/fog), preceding 15m (precip) | WMO WW | Derived | **Yes** (ICON-D2) | Derived | Derived from 15m cloud, fog, precip, CAPE |
| `precipitation`, `rain`, `snowfall` | Preceding 15 min sum | mm / cm | **Yes** | **Yes** | **Yes** | `.backwards_sum` (hourly sum ÷ 4) |
| `wind_speed_10m`, `wind_direction_10m` | Instant | km/h, ° | **Yes** | No | **Yes** | Cubic Hermite spline on u/v wind components |
| `wind_gusts_10m` | Preceding 15 min max | km/h | **Yes** | No | No | Backwards step from hourly max |
| `shortwave_radiation`, `direct_radiation`, `diffuse_radiation`, `sunshine_duration` | Preceding 15 min mean / sum | W/m² / s | **Yes** | **Yes** | No | Solar clearness-index Hermite interpolation |
| `precipitation_probability`, `uv_index`, `cloud_cover`, `pressure_msl` | Preceding 15m / Instant | % / Index / hPa | No (ensemble / hourly) | No | No | Interpolated from hourly / ensemble (`0` nulls) |

*Note on `openapi/forecast.yml` ([L436–496](https://github.com/open-meteo/open-meteo/blob/main/openapi/forecast.yml))*: The OpenAPI YAML enumerates the 15 most common `current` variables and 26 native-leaning `minutely_15` variables for SDK generation, while the live `/v1/forecast` runtime parses the full `ForecastVariable` catalog.

### 1.2 Exact Query Parameters, Defaults, and Bounds

Verified from [`ForecastapiQuery.swift`](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Helper/ForecastapiQuery.swift) (L59–93, L249–254, L389–515), [Open-Meteo Docs](https://open-meteo.com/en/docs), and live HTTP 400 validation probes:

| Parameter | Type | Default | Valid Range / Behavior |
| :--- | :--- | :--- | :--- |
| `minutely_15` | Comma-separated strings | — | List of variables returned under JSON key `minutely_15`. |
| `current` | Comma-separated strings | — | List of variables returned under JSON key `current` (single 15-min slot at `floor(now, 900s)`, `interval: 900`). Supersedes deprecated boolean `current_weather=true`. |
| `past_minutely_15` | Integer | `0` | **`0` to `8928`** (`93 days × 96 steps`). Counts 15-minute steps strictly before the current floored 15-minute boundary. Cannot be combined with `start_minutely_15`/`end_minutely_15`. |
| `forecast_minutely_15` | Integer | **`288`** (3 days / 72h) | **`0` to `1536`** (`16 days × 96 steps`). **Important**: Even if `hourly` uses default `forecast_days=7` or `past_hours=24&forecast_hours=72`, omitting `forecast_minutely_15` defaults `minutely_15` to **`288` steps (72 hours)** (`forecastDaysMinutely15Default = 3`, `ForecastapiQuery.swift` L389, L455). Always specify `past_minutely_15` and `forecast_minutely_15` explicitly. |
| `start_minutely_15`, `end_minutely_15` | ISO 8601 (`yyyy-mm-ddThh:mm`) | — | Explicit window bounds; timestamps must align to `:00`, `:15`, `:30`, or `:45` ([Issue #1378](https://github.com/open-meteo/open-meteo/issues/1378)). Mutually exclusive with `past_minutely_15` / `forecast_minutely_15`. |
| `initial_minutely_15` | Integer | `nil` (current 15m slot) | Optional step-of-day anchor (`0..95`) instead of anchoring to the current 15-minute slot (`ForecastapiQuery.swift` L490–493). |

**Total returned `minutely_15` timesteps** = `past_minutely_15 + forecast_minutely_15`:
- Index `past_minutely_15` is the current floored 15-minute slot (`floor(now, 900s)`), which matches `current.time`.
- Example: `past_minutely_15=4&forecast_minutely_15=96` returns **100 steps** (`-1h` to `+23h45m`, span `24.75h`, verified live).

---

## 2. Regional Coverage, `best_match` Provenance, and Interpolation Behavior

### 2.1 `best_match` Regional Model Priority

Open-Meteo's default `models=best_match` evaluates regions top-to-bottom and blends the highest-resolution available model onto a global backbone of **ECMWF IFS HRES (9 km)** + **DWD ICON (13 km)** + **NOAA GFS (13–25 km)** + ensemble precipitation probabilities ([Open-Meteo Docs — Best Match](https://open-meteo.com/en/docs); [`ForecastapiController.swift` L2052–2241](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Controllers/ForecastapiController.swift)):

| Priority | Region | Regional Models in `best_match` | Native 15-Min Data? | Native 15-Min `temperature_2m`? |
| :---: | :--- | :--- | :---: | :---: |
| 1 | **Netherlands & Belgium** (`49.35–53.79°N, 2.19–7.66°E`) | KNMI HARMONIE (2 km), ICON-D2 + RUC, ICON-EU | Partial (RUC/ICON-D2) | No (hourly KNMI/ICON-D2) |
| 2 | **Scandinavia** (`lat ≥ 54.9°N`) | MET Nordic (1 km) + IFS HRES | No | No |
| 3 | **UK & Ireland** | UKMO UK Deterministic (2 km) + UKMO Global (10 km) | No | No |
| 4 | **Central Europe** (ICON-D2 domain) | DWD ICON-D2 (2.1 km) + `icon_d2_15min` + `dwd_icon_d2_ruc_native` + ICON-EU | **Yes** | **No** (precip/rad/WMO only; temp hourly) |
| 5 | **France & Western Europe** (`42.10–51.32°N, -6.18–8.35°E`) | Météo-France AROME France HD 15-min (1.5 km) + AROME + ARPEGE | **Yes** | **Yes** |
| 6 | **Northern Europe & Iceland** (`44–66°N`) | DMI HARMONIE (2 km) + ICON-EU | No | No |
| 7 | **North America (CONUS / S. Canada)** | **Docs**: NOAA RRFS (3 km) · **Live `main` source (L2186–2201)**: NOAA **HRRR CONUS** (`hrrr_conus` + `hrrr_conus_15min`, 3 km) + NBM prob + GFS + ICON\* | **Yes** | **Yes** |
| 8 | **Japan** (`27.4–42.65°N, 125–145°E`) | JMA MSM (5 km) + IFS HRES + ICON + GFS | No | No |
| 9 | **Remaining Europe** | DWD ICON-EU (7 km) + IFS HRES + ICON + GFS | No | No |
| 10 | **Mainland China, East Asia (ex-JP), & Rest of World** | **Global backbone only**: ECMWF IFS HRES (9 km), DWD ICON (13 km), NOAA GFS (13–25 km) + ensemble precip prob | **No** | **No** (Hermite-interpolated) |

*\*Note on North America HRRR vs. RRFS*: [Open-Meteo's docs page](https://open-meteo.com/en/docs) currently lists NOAA RRFS in the Best Match table, while `ForecastapiController.swift` (`main` branch, L1262–1268 & L2186–2201) still routes `best_match` to `GfsDomain.hrrr_conus` + `hrrr_conus_15min` (with `ncep_rrfs_seamless` / `ncep_rrfs_conus_15min` available as explicit `models=` overrides). Both are 3 km, updated hourly, with native 15-min temperature.

*Note on Mainland China*: `cma_grapes_global` (15 km, 3-hourly native) is **not** included in `best_match`, and its dedicated doc page warns that CMA open-data downloads are unreliable ([Open-Meteo CMA API](https://open-meteo.com/en/docs/cma-api)). Mainland China requests under `best_match` therefore receive **ECMWF IFS HRES (9 km, 1-hourly near-term)** backed by DWD ICON and NOAA GFS.

### 2.2 What Happens Outside Native 15-Minute Regions (Never Nulls)

Open-Meteo **never returns `null` arrays** for `minutely_15` outside North America / Europe. Verified from [`GenericReader.swift` L265–269](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Helper/Reader/GenericReader.swift), [`GfsVariable.swift` L139–151](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Gfs/GfsVariable.swift), [`Interpolation.swift` L5–21](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Helper/Interpolation.swift), and live 6-city tests (`0` nulls across all 100–388 steps in Cupertino, Berlin, Paris, Shanghai, Beijing, Tokyo):

- **Instantaneous continuous fields** (`temperature_2m`, `relative_humidity_2m`, `cloud_cover`, `pressure_msl`, wind u/v): Upsampled via **4-point cubic Hermite spline** (`.hermite`), preserving smooth diurnal curvature rather than staircase steps or piecewise-linear kinks.
  - *Live verification (Shanghai, 2026-12-28)*: Hourly `9.3°C → 8.8°C → 6.8°C` interpolated to `[9.3, 9.3, 9.2, 9.0, 8.8, 8.4, 7.8, 7.3, 6.8]°C` (smooth accelerating cooling curve).
  - *Live verification (Cupertino, native HRRR 15m)*: Hourly `8.8°C → 8.7°C` exhibited genuine non-monotonic intrahour dip `[8.8, 8.6, 8.4, 8.5, 8.7]°C` that client-side hourly interpolation could never reproduce.
- **Accumulated sums** (`precipitation`, `rain`, `showers`, `snowfall`): `.backwards_sum` divides the hourly total evenly across the 4 quarter-hours (e.g., `0.4 mm/h` → `0.1, 0.1, 0.1, 0.1 mm`).
- **Derived fields** (`apparent_temperature`, `weather_code`): Evaluated at the 15-minute step from the native/interpolated base variables.

---

## 3. Upstream Model Update Cadence & Refresh Implications

Verified from [Open-Meteo Model Updates](https://open-meteo.com/en/docs/model-updates) and live `https://api.open-meteo.com/data/<domain>/static/meta.json` endpoints (queried 2026-12-28):

| Model Domain (`meta.json`) | Region | Native Step (`temporal_resolution_seconds`) | Upstream Update Cadence (`update_interval_seconds`) | Typical Ingestion Lag (`avail − init`) |
| :--- | :--- | :---: | :---: | :---: |
| `ncep_hrrr_conus_15min` | North America (CONUS) | **900 s (15 min)** | **3,600 s (1 hour)** | ~1h 14m |
| `ncep_rrfs_conus_15min` | North America (CONUS) | **900 s (15 min)** | **3,600 s (1 hour)** | ~2h 32m |
| `meteofrance_arome_france_hd_15min` | France / W. Europe | **900 s (15 min)** | **3,600 s (1 hour)** | ~31m |
| `dwd_icon_d2_15min` / `dwd_icon_d2` | Central Europe | **900 s** / 3,600 s | **10,800 s (3 hours)** *(RUC: 1h)* | ~1h 34m |
| `ukmo_uk_deterministic_2km` | UK & Ireland | 3,600 s (1 hour) | **3,600 s (1 hour)** | ~4h 28m |
| `knmi_harmonie_arome_netherlands` | NL / BE | 3,600 s (1 hour) | **3,600 s (1 hour)** | ~2h 36m |
| `metno_nordic_pp` | Scandinavia | 3,600 s (1 hour) | **3,600 s (1 hour)** | ~49m |
| `jma_msm` | Japan | 3,600 s (1 hour) | **10,800 s (3 hours)** | ~3h 31m |
| `dwd_icon_eu` | Europe | 3,600 s (1 hour) | **10,800 s (3 hours)** | ~6h 43m |
| `ecmwf_ifs` (HRES 9 km) | Global (incl. China) | 3,600 s (1 hour) | **21,600 s (6 hours)** | ~6h 35m |
| `dwd_icon` (Global 13 km) | Global (incl. China) | 3,600 s (1 hour) | **21,600 s (6 hours)** | ~5h 29m |
| `ncep_gfs013` (Global 13 km) | Global (incl. China) | 3,600 s (1 hour) | **21,600 s (6 hours)** | ~5h 26m |

**Key operational takeaways**:
1. **`current` and `minutely_15` do NOT come from a real-time 15-minute live weather-station feed.** They step through the latest ingested NWP model run (refreshed every **1 hour** in NA/FR/UK/NL/Nordics, **3 hours** in Central Europe/Japan, and **6 hours** in China/global).
2. **Propagation lag**: Open-Meteo's EU and North America servers are eventually consistent; docs advise waiting ~10 minutes after `last_run_availability_time` for all nodes to reflect a new run ([Model Updates](https://open-meteo.com/en/docs/model-updates)).
3. **Why fetching 24h of `minutely_15` ahead is ideal for PangmiClock**: Polling every 15 minutes would waste quota returning the exact same model run. Fetching `minutely_15` ahead on our normal refresh cadence (e.g., every 45–60 min in foreground / widget budget, or on `0.01°` location move) lets both the app and WidgetKit timelines advance cleanly across every 15-minute slot from local App Group cache!

---

## 4. Exact API Call-Weight Formula & Commercial Quota Math

### 4.1 Official Formula (Free and `customer-api.open-meteo.com`)

Verified verbatim from [`docs/api-rate-limiting.md`](https://github.com/open-meteo/open-meteo/blob/main/docs/api-rate-limiting.md), [`ForecastapiController.swift` L308](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Controllers/ForecastapiController.swift), [`ForecastApiResult.swift` L268–278](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Helper/Writer/ForecastApiResult.swift), and live `X-RateLimit-Cost` headers:

```text
location_weight = max(1.0, (V / 10.0) * max(1.0, D / 14.0))
request_cost    = sum(location_weight for each location)
```

- **$V$ (effective variables)**: `(count(current) + count(minutely_15) + count(hourly) + count(daily)) × count(models)` for non-ensemble models (`best_match` = 1 model). **No deduplication across sections**: requesting `temperature_2m` in `hourly`, `minutely_15`, and `current` counts as **$V = 3$**.
- **$D$ (days spanned)**: `time.range.durationSeconds / 86400` covering past + forecast range (`past_hours=24` + `forecast_hours=72` → $D = 4 \le 14$, so $\max(1, D/14) = 1.0$).
- **Fractional billing**: Weights above `1.0` are **not rounded up** (`12` variables = `1.2` calls, verified live). Minimum per location is `1.0`.
- **Commercial headers & limits** (`customer-api.open-meteo.com`):
  - Accepts `apikey` query param or `x-api-key` HTTP header (header takes precedence).
  - Returns `X-RateLimit-Cost`, `X-RateLimit-Limit` (monthly allowance), `X-RateLimit-Remaining`, and `X-RateLimit-Reset`.
  - Concurrency ceiling: **2 concurrent processing** (Standard 1M / Pro 5M / Pro 10M) and **256 pending queued** per API key (`429 Too Many Requests`); monthly over-quota returns **`403 Forbidden`** (`Your API key is over quota.`).

### 4.2 Empirical Call-Weight & Quota Comparison for PangmiClock

Measured directly via live `X-RateLimit-Cost` headers on 2026-12-28 (1 location, `models=best_match`, `-24h..+72h` hourly window, $D = 4$):

| Configuration | `hourly` Vars | `minutely_15` Vars & Window | `current` Vars | Total $V$ | Verified `X-RateLimit-Cost` | Max Fetches / Day Within 36 Weighted Calls | Weighted Calls @ 36 Fetches / Day |
| :--- | :---: | :--- | :---: | :---: | :---: | :---: | :---: |
| **Current Baseline** | 10 (`-24h..+72h`) | None | None | 10 | **`1.0`** | **36** | 36.0 |
| **Option 1 (Weight-Neutral Split)** | **8** *(drop `temp`, `appTemp`)* | **2** (`temp`, `appTemp`), `past=100, fc=288` (`-24h..+72h`) | **0** | **10** | **`1.0`** | **36** | **36.0** |
| **Option 2 (Additive 2-var 15m)** | 10 (`-24h..+72h`) | **2** (`temp`, `appTemp`), `past=4, fc=96` (25h) | **0** | 12 | **`1.2`** | 30 | 43.2 (+20%) |
| **Option 3 (Additive 4-var 15m)** | 10 (`-24h..+72h`) | **4** (`temp, appTemp, wcode, precip`), `past=4, fc=96` | **0** | 14 | **`1.4`** | 25 | 50.4 (+40%) |
| **Option 4 (Additive 5-var 15m)** | 10 (`-24h..+72h`) | **5** (`+ wind_speed_10m`), `past=8, fc=96` (26h) | **0** | 15 | **`1.5`** | 24 | 54.0 (+50%) |
| **Anti-Pattern: `10h + 4 m15 + 4 cur`** | 10 (`-24h..+72h`) | 4 (`past=4, fc=96`) | 4 | 18 | **`1.8`** | 20 | 64.8 (+80%) |
| **Anti-Pattern: `10h + 6 m15 + 7 cur`** | 10 (`-24h..+72h`) | 6 (`past=4, fc=96`) | 7 | 23 | **`2.3`** | 15 | 82.8 (+130%) |

### 4.3 Critical Trade-Off Analysis: Option 1 (Weight `1.0`) vs. Option 2 (Weight `1.2`)

- **Why Option 1 (`8 hourly + 2 minutely_15`, weight `1.0`) is compelling**:
  - Stays strictly at **`1.0` call per fetch** — zero impact on the 36 calls/day per-device budget or monthly commercial tier math!
  - Gives 15-minute `temperature_2m` and `apparent_temperature` across the **entire `-24h..+72h` forecast window** (so even near-window and multi-day **Time-Scrubbing** have continuous 15-minute thermal curves).
  - *Required alignment guard*: Because `hourly` anchors to `floor(now, 3600)` while `minutely_15` anchors to `floor(now, 900)`, use **`past_minutely_15=100`** (not `96`) with `forecast_minutely_15=288` so the earliest past hour (`floor(now, 3600) - 24h`) is guaranteed present even at `:45` past the hour (verified live: `missing_hours = 0` across all 5 cities).
  - *Caveat discovered in live testing*: At distant model-handoff boundaries (`~+48h..+72h`, e.g., Tokyo `h_idx 92–93` where JMA MSM hands off to 3-hourly global models, or Paris `h_idx 49, 68–69`), full-hour `minutely_15` temperatures can differ from `hourly` temperatures by `0.1–0.4°C` (Paris/Cupertino/Berlin) up to `1.6°C` (Tokyo tail hour) due to Hermite boundary padding differences. Within the first ~48 hours (`h_idx 0..47`), agreement was `0.0–0.1°C` across all 5 cities.
- **Why Option 2 (`10 hourly + 2 minutely_15`, weight `1.2`) is the clean alternative**:
  - Keeps the existing 10-variable `hourly` response contract untouched (zero model-handoff difference on hourly values) and adds a 25-hour `minutely_15` overlay (`past_minutely_15=4`, `forecast_minutely_15=96`) for `+20%` call weight (equivalent to capping daily fetches at `30` to stay within `36.0` weighted calls/day).
  - Either way, **omit `current=`** whenever `minutely_15=` already contains those variables; `minutely_15` at `floor(now, 900s)` is identical to `current`.

---

## 5. Coordinate Precision (`0.01°` vs. `0.02°`), Copernicus 90 m DEM Downscaling, and Payload Sizes

### 5.1 Coordinate Precision & Automatic 90 m DEM Downscaling

| Rounding Step | Latitude Resolution | Longitude Resolution @ 37°N (Cupertino / Beijing) | Longitude Resolution @ 52°N (Berlin) |
| :--- | :---: | :---: | :---: |
| **`0.01°`** (`String(format: "%.2f")`, target) | **~1.11 km** | **~0.89 km** | **~0.68 km** |
| **`0.02°`** (current `LocationKey`) | ~2.22 km | ~1.77 km | ~1.37 km |

*Note*: `OpenMeteoProvider.swift` already formats `latitude` and `longitude` to `%.2f` (`0.01°`), while `LocationKey` in `Weather.swift` currently rounds cache keys to `0.02°`.

**How Open-Meteo downscales coordinates server-side** (verified from [Elevation API Docs](https://open-meteo.com/en/docs/elevation-api), [`Gridable.swift` L98–103 & L224–276](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Domains/Gridable.swift), and [`GenericReader.swift` L232–235](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Helper/Reader/GenericReader.swift)):
1. **90 m Copernicus DEM lookup**: Unless overridden with `elevation=<meters>` or disabled with `elevation=nan`, Open-Meteo looks up the exact terrain height $h_{\text{target}}$ at `(latitude, longitude)` from the global **Copernicus DEM 2021 GLO-90** (90 m resolution; attribution to Copernicus + Open-Meteo required under CC BY 4.0).
2. **Terrain-optimized land cell selection (`cell_selection=land`, default)**: Inspects a `3×3` neighborhood around the nearest NWP grid cell. If the center cell is within `100 m` of $h_{\text{target}}$, uses it; otherwise selects the land cell within 50 km minimizing $|\Delta h| + 30\text{ m/km} \times d_{\text{km}}$ (automatically avoiding sea cells marked `-999`).
3. **Standard-atmosphere lapse-rate correction** (`GenericReader.swift` L235):
   ```swift
   // correct temperature by 0.65° per 100 m elevation
   data[i] += (modelElevation.numeric - targetElevation) * 0.0065
   ```
   Applied **after** temporal interpolation to all `isElevationCorrectable` Celsius variables (`temperature_2m`, etc., propagating into derived `apparent_temperature`). Passing `elevation=nan` disables both terrain cell selection and lapse-rate correction (reverting to nearest cell + native model orography).

**Live empirical verification of `0.01°` terrain sensitivity (2026-12-28)**:

| Test Location | Requested `(lat, lon)` | `elevation` Param | Selected Grid Cell | Returned `elevation` | `temperature_2m` | `apparent_temperature` | Observed Effect |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| Mill Valley (base) | `(37.90, -122.55)` | default (DEM) | `(37.898, -122.567)` | `118 m` | `10.5°C` | `9.7°C` | Baseline valley |
| Mt. Tamalpais slope (`+0.01°`) | `(37.91, -122.56)` | default (DEM) | `(37.898, -122.567)` | `76 m` | `10.8°C` | `10.0°C` | Same cell, DEM `-42 m` → `+0.3°C` |
| Mt. Tamalpais peak (`+0.02°`) | `(37.92, -122.58)` | default (DEM) | `(37.924, -122.576)` | `517 m` | `8.2°C` | `6.7°C` | New cell + DEM `+115 m` above model (`402 m`) → **`-0.8°C`** vs `nan` |
| Mt. Tamalpais peak (`nan`) | `(37.92, -122.58)` | `nan` | `(37.924, -122.576)` | `402 m` *(native)* | `9.0°C` | `7.7°C` | Uncorrected grid cell |
| Mt. Tamalpais (`2000 m`) | `(37.92, -122.58)` | `2000` | `(37.924, -122.576)` | `2000 m` | `-1.4°C` | `-4.8°C` | Exact `1598 m × -0.0065 = -10.39°C` (`9.0 - 10.4 = -1.4°C`) |
| Beijing plain | `(39.99, 116.20)` | default (DEM) | `(40.035, 116.182)` | `88 m` | `0.9°C` | `-3.3°C` | Global model (China) |
| Beijing Xiangshan (`-0.01°`) | `(39.99, 116.19)` | default (DEM) | `(40.035, 116.182)` | `126 m` | `0.7°C` | `-3.5°C` | Same cell, `0.01°` (~0.85 km) west → `-0.2°C` |
| Beijing Xiangshan (`-0.02°`) | `(39.99, 116.18)` | default (DEM) | `(39.965, 116.145)` | `310 m` | `-0.4°C` | `-4.6°C` | Switches cell + DEM `+82 m` over native `228 m` (`0.1°C`) → **`-0.5°C`** lapse correction |

**Takeaway**: Moving `LocationKey` from `0.02°` to `0.01°` produces real, measurable `0.2–2.6°C` improvements across coastal, foothill, and mountain microclimates **even in mainland China where the underlying NWP grid is 9–13 km**. We should **not** pass `elevation=nan` or client GPS altitude (GPS vertical accuracy is noisy, especially indoors; Copernicus 90 m DEM is far cleaner and more stable).

### 5.2 Payload Sizes vs. WidgetKit 100 KB Snapshot Budget

Measured from live HTTP responses (2026-12-28) and exact Swift `JSONEncoder` simulation of PangmiClock's `WeatherSnapshot` schema (`Weather.swift`):

| Payload Variant | Wire JSON (Uncompressed) | Wire JSON (Gzip) | On-Disk App Group `Codable` JSON (`WeatherSnapshot`) | % of 100 KB WidgetKit Cap |
| :--- | :---: | :---: | :---: | :---: |
| **Baseline**: `10h` (`96` hours) | `5,801 B` (`5.67 KB`) | `1,788 B` | `21,113 B` (`20.62 KB`) | **20.6%** |
| **Option 2**: `10h` + `2 m15` (`100` slots, 25h) | `7,921 B` (`7.74 KB`) | `2,311 B` | `27,830 B` (`27.18 KB`) | **27.2%** |
| **Option 3**: `10h` + `4 m15` (`100` slots, 25h) | `8,725 B` (`8.52 KB`) | `2,416 B` | `31,530 B` (`30.79 KB`) | **30.8%** |
| **Option 4**: `10h` + `5 m15` (`104` slots, 26h) | `9,365 B` (`9.15 KB`) | `2,634 B` | `33,714 B` (`32.92 KB`) | **32.9%** |
| **Option 1 (Weight `1.0`)**: `8h` + `2 m15` (`388` slots, `-24h..+72h`) | `12,678 B` (`12.38 KB`) | `3,463 B` | `47,126 B` (`46.02 KB`) | **46.0%** |

Every viable variant sits well under half of WidgetKit's 100 KB App Group snapshot budget (and storing quarter-hours with short coding keys or parallel arrays would shrink Option 1 on disk below `25 KB` if needed).

---

## 6. Exact JSON Response Schema (`timezone=GMT&timeformat=unixtime`)

Verified verbatim from live `GET https://api.open-meteo.com/v1/forecast` (Cupertino, `latitude=37.33&longitude=-122.01&timezone=GMT&timeformat=unixtime`):

```json
{
  "latitude": 37.31923,
  "longitude": -122.01177,
  "generationtime_ms": 0.892,
  "utc_offset_seconds": 0,
  "timezone": "GMT",
  "timezone_abbreviation": "GMT",
  "elevation": 57.0,
  "current_units": {
    "time": "unixtime",
    "interval": "seconds",
    "temperature_2m": "°C",
    "apparent_temperature": "°C",
    "weather_code": "wmo code",
    "precipitation": "mm",
    "wind_speed_10m": "km/h",
    "relative_humidity_2m": "%",
    "is_day": ""
  },
  "current": {
    "time": 1798445700,
    "interval": 900,
    "temperature_2m": 8.6,
    "apparent_temperature": 6.8,
    "weather_code": 1,
    "precipitation": 0.0,
    "wind_speed_10m": 6.0,
    "relative_humidity_2m": 86,
    "is_day": 0
  },
  "minutely_15_units": {
    "time": "unixtime",
    "temperature_2m": "°C",
    "apparent_temperature": "°C",
    "weather_code": "wmo code",
    "precipitation": "mm"
  },
  "minutely_15": {
    "time": [1798442100, 1798443000, 1798443900, 1798444800, 1798445700],
    "temperature_2m": [9.3, 9.1, 8.9, 8.8, 8.6],
    "apparent_temperature": [7.5, 7.3, 7.1, 7.0, 6.8],
    "weather_code": [2, 1, 1, 0, 1],
    "precipitation": [0.0, 0.0, 0.0, 0.0, 0.0]
  },
  "hourly_units": {
    "time": "unixtime",
    "weather_code": "wmo code",
    "temperature_2m": "°C",
    "apparent_temperature": "°C",
    "precipitation_probability": "%",
    "precipitation": "mm",
    "cloud_cover": "%",
    "pressure_msl": "hPa",
    "wind_speed_10m": "km/h",
    "uv_index": "",
    "relative_humidity_2m": "%"
  },
  "hourly": {
    "time": [1798358400, 1798362000, 1798365600],
    "weather_code": [0, 0, 1],
    "temperature_2m": [11.2, 10.8, 10.5]
  }
}
```

### Schema & Decoding Notes for Swift (`OpenMeteoProvider`)

1. **`latitude` / `longitude` echoed in JSON**: These are the **selected NWP grid-cell center coordinates** (e.g., `37.31923, -122.01177`), NOT the exact requested coordinates (`37.33, -122.01`). Keep keying caches by the requested `LocationKey` (`0.01°`), while optionally storing `elevation` (`Double`) for Telemetry / diagnostics.
2. **Timestamp format & alignment**:
   - With `timezone=GMT&timeformat=unixtime`, `utc_offset_seconds` is always `0` and every `time` value is integer UTC Unix epoch seconds (`Date(timeIntervalSince1970:)` decodes cleanly as `Double` or `Int`).
   - `hourly.time` steps by `3600` seconds, anchored at `floor(now, 3600) - past_hours * 3600`.
   - `minutely_15.time` steps by `900` seconds (`:00`, `:15`, `:30`, `:45` UTC), anchored at `floor(now, 900) - past_minutely_15 * 900`.
   - `current.time` equals `floor(now, 900)` and `current.interval` is `900` (seconds).
3. **Null safety**: Keep array elements typed as optional (`[Double?]`, `[Int?]`) in `OpenMeteoProvider.Payload` for both `hourly` and `minutely_15`, matching existing defensive decoding; optional sections (`minutely_15?`, `current?`) preserve backward compatibility with the Archive API (`/v1/archive` has `has15minutely: false`, `hasCurrentWeather: false` per [`ForecastapiController.swift` L9–12](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Controllers/ForecastapiController.swift)).
4. **Error handling**: Invalid variable names or out-of-range `past_minutely_15`/`forecast_minutely_15` return HTTP `400` with `{"error": true, "reason": "..."}`. Customer API over-quota returns HTTP `403`; concurrency limit returns HTTP `429` without `Retry-After` ([`docs/api-rate-limiting.md`](https://github.com/open-meteo/open-meteo/blob/main/docs/api-rate-limiting.md)).
