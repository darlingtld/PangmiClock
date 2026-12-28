---
id: "033"
title: "Fine-grained temperature data model, 15-minute resolution, fallback, and quota policy"
parent: map-005
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "031"
---

## Question

Informed by [Open-Meteo 15-minute, current weather, and elevation-corrected micro-grid API contract](./031-open-meteo-15min-current-microgrid-research.md), lock the `ClockCore` weather data contract, temporal resolution rules, and quota policy:

- **Request composition & horizon**: Decide the exact set of `current`, `minutely_15` (past/future hours), and `hourly` variables fetched in one Open-Meteo call so call weight stays economical and cached JSON stays comfortably under the 100 KB widget App Group ceiling.
- **Unified temporal resolution (`WeatherReading`)**: Decide exact precedence between `current`, `minutely_15`, `hourly`, and `archive` across live time, near-window **Time-Scrubbing**, outer `-24h..+72h` scrub, **Almanac Scrub**, and WidgetKit timeline entries—including clean fallback when a region lacks native 15-minute coverage.
- **Step vs smooth interpolation & outfit hysteresis**: Decide whether temperature and feels-like step cleanly on 15-minute boundaries or linearly interpolate between adjacent 15-minute samples, and whether feels-like `KeeperOutfit` / `ThermalBand` boundaries need dead-band hysteresis to avoid flickering when temperature hovers near a threshold.
- **Refresh cadence, freshness tiers, and cache migration**: Revisit foreground (30 min) and widget (60 min) refresh intervals, `fresh`/`aging`/`unavailable` cutoffs, and backward-compatible decoding of existing cached `wx_*.json` snapshots under the 36 calls/day cap.

## Resolution

Locked the `ClockCore` fine-grained temperature data contract, unified 15-minute resolution, stateless face invariant, and quota/compatibility rules (grounded in [005-open-meteo-15min-current-microgrid.md](../../research/005-open-meteo-15min-current-microgrid.md)):

### 1. Request Composition & Weight-Neutral Quota (`1.0`)
- **Single `/v1/forecast` GET (`V = 10`, `X-RateLimit-Cost = 1.0`, preserving 36 calls/day)**:
  - `hourly` (8 variables, `past_hours=24&forecast_hours=72`): `weather_code`, `precipitation_probability`, `precipitation`, `cloud_cover`, `pressure_msl`, `wind_speed_10m`, `uv_index`, `relative_humidity_2m`.
  - `minutely_15` (2 variables, `past_minutely_15=100&forecast_minutely_15=288`, 388 slots covering `-24h..+72h` safely across `:45` boundaries): `temperature_2m`, `apparent_temperature`.
  - `current`: **omitted** (bit-for-bit duplicate of `minutely_15` at `floor(now, 900s)`; requesting it would double-count `V`).
- **Elevation downscaling**: Keep Open-Meteo's default 90 m Copernicus DEM terrain selection and `-0.65°C / 100m` lapse-rate correction (never pass `elevation=nan` or noisy client GPS altitude). Optionally store echoed `elevation: Double?` on `WeatherSnapshot`.
- **Decode alignment**: When decoding a forecast payload, populate each `HourWeather`'s `temperature` and `apparentTemperature` from the matching full-hour `minutely_15` timestamp (dropping hours missing code or matching temperature). Persist all 388 quarter-hour pairs in `WeatherSnapshot.quarterHours: [QuarterHourTemperature]?` (~46 KB on disk, well under WidgetKit's 100 KB snapshot cap).

### 2. Unified Temporal Resolution (`WeatherReading`)
- **15-minute floor-step (no client-side linear interpolation)**: For any displayed `date`, thermal values resolve cleanly to the slot at `floor(date, 900s)` (`q.time <= date` and `date - q.time < 900`).
- **Resolution precedence**:
  1. Forecast `quarterHours` slot at `date` (live time, `-24h..+72h` **Time-Scrubbing**, and all WidgetKit timeline entries).
  2. Fallback to forecast `hour(at: date)` when `quarterHours` is absent (seamless upgrade over legacy on-disk `wx_*.json` caches until next refresh).
  3. Past the forecast window (**Almanac Scrub**): `/v1/archive` hourly series (`yearsBack: 0...2`), exposing `thermalTime = hour.time` and hourly resolution.
- **Range consistency invariant**: `dayRange(at:calendar:)` reads `quarterHours` for the civil day when present (falling back to `hours`), guaranteeing the displayed current 15-minute temperature never falls outside the shown daily low–high range.
- **Spec terminology note**: In `spec/SPEC.md` §6.2, `-24h..+72h` scrubbing evolves from "Hourly Weather Scrub" to 15-minute-temperature **Weather Scrub** (to be reconciled in ticket 037).

### 3. Stateless `WeatherFace` (No Hysteresis)
- Keep `WeatherFace` and `DialFrame.make(at:)` 100% pure and stateless with zero client-side hysteresis around feels-like outfit or `ThermalBand` thresholds.
- Transitions happen at most once per 15-minute boundary and soften via the existing `0.6s` cross-fade (`spec/SPEC.md` §2.5), preserving strict frame-for-frame parity across the full-screen app, **Time-Scrubbing**, and WidgetKit timelines.

### 4. Refresh Cadence, Freshness, Backoff, and Backward Compatibility
- **Cadence unchanged**: Foreground max every 30 min (5 min manual/city-switch cooldown); widgets every 60 min + 0–5 min jitter. Both advance through pre-fetched 15-minute slots from local App Group cache without increasing network polling.
- **Freshness tiers unchanged**: Fresh `0–3h`, Aging `3–12h` (40% desaturation), Unavailable `> 12h`.
- **Quota error backoff**: Treat Open-Meteo Commercial `HTTP 403` (over monthly quota) alongside `429` / `5xx` for exponential backoff and offline degradation.
- **Backward-compatible cache decode**: `quarterHours` and `elevation` decode as optional (`nil` default), so legacy `wx_*.json` and `/v1/archive` files remain readable with zero destructive migration.
