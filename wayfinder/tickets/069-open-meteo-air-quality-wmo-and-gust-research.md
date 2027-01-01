---
id: "069"
title: "Open-Meteo Air Quality API, WMO 28-code taxonomy, wind gusts, and multi-endpoint quota audit"
parent: map-011
labels:
  - wayfinder:research
status: closed
assignee: research-agent
blocked_by: []
---

## Question

Verify from official Open-Meteo documentation, WMO code specifications, and live HTTP endpoint inspection the exact data capabilities, thresholds, and quota constraints required to design PangmiClock's **Atmospheric Profile** (including PM2.5 haze and dust/sandstorm support) across iOS/watchOS (`OpenMeteoProvider.swift`) and browser **Web Dial** (`web/src/ui/openMeteo.ts`):

1. **Open-Meteo Air Quality API (`https://air-quality-api.open-meteo.com/v1/air-quality`)**:
   - Exact supported hourly/current variables relevant to visual haze and sandstorms (`pm2_5`, `pm10`, `dust`, `us_aqi`, `european_aqi`, `aerosol_optical_depth`, `alder_pollen`, etc.), units, and spatial/model resolution (CAMS Global 40 km vs CAMS Europe 11 km).
   - Forecast horizon (`forecast_days`) and historical depth (`past_days` / `start_date` / `end_date`) — specifically whether Almanac Scrub (`±1 year`) can retrieve historical AQI/dust or must degrade gracefully when Air Quality history is unavailable or limited.
   - Live HTTP check of CORS headers (`Access-Control-Allow-Origin`), payload size (KB) for a minimal 3–5 variable 4-day hourly request, and latency/reliability.
   - Quota & call-weight interaction: does `air-quality-api.open-meteo.com` share the same per-IP free-tier rate limits (600/min, 5,000/hr, 10,000/day, 300,000/mo) and concurrent-request cap with `api.open-meteo.com/v1/forecast`? What is its call weight formula? Does a single `apiKey` work on `customer-air-quality-api.open-meteo.com`?
   - Coverage & threshold calibration: standard meteorological / WHO / US EPA / China HJ 633-2012 thresholds for visible **haze/smog** (`pm2_5`, `us_aqi`, `european_aqi`, `aerosol_optical_depth`) vs **blowing dust / sandstorm** (`dust` µg/m³, `pm10`, `pm10/pm2_5` ratio, plus `wind_speed_10m`), and known model blind spots across East Asia, Middle East, Sahara, Europe, and North America.

2. **Open-Meteo Forecast & Archive (`/v1/forecast` & `/v1/archive`) WMO & Wind/Precipitation Audit**:
   - Complete official Open-Meteo WMO `weather_code` table (all 28 codes emitted: `0, 1, 2, 3, 45, 48, 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 71, 73, 75, 77, 80, 81, 82, 85, 86, 95, 96, 99`) and exact semantic distinctions (e.g., `48` depositing rime fog, `56/57` freezing drizzle, `66/67` freezing rain, `77` snow grains, `96/99` thunderstorm with slight/heavy hail). Verify whether Open-Meteo ever emits codes outside those 28.
   - Call-weight check (`V = 10` limit): our current `OpenMeteoProvider.swift` sends 8 `hourly` + 2 `minutely_15` = 10 variables (`weight = 1.0`). Check the exact Open-Meteo call-weight formula if we add `wind_gusts_10m` or `visibility` (does 11 variables bump weight to `1.1`, or stay `1.0`? Are `wind_gusts_10m` and `visibility` available on both `/v1/forecast` and `/v1/archive`?).
   - Standard meteorological intensity bands for fields we already fetch: `precipitation` (mm/h: drizzle vs light/moderate/heavy/violent), `wind_speed_10m` (km/h Beaufort scale: calm/breezy/windy/gale/storm), `cloud_cover` (%), `relative_humidity_2m` (%), and `apparent_temperature` / dew-point mugginess thresholds.

3. **Failure-isolation & App Group / Widget budget implications**:
   - Given `SharedStore` budgets (150 calls/day iOS, 40 calls/day Watch, plus Watch standalone and Web `localStorage` LRU cache), document the exact call-budget cost of adding a decoupled Air Quality fetch (e.g., coarser spatial quantization like `0.25°` / longer TTL like 60–180 min vs forecast's 30 min) and verify clean independent failure behavior when AQI returns 429/timeout/nulls.

## Resolution

Full report: [`../../research/013-open-meteo-air-quality-wmo-and-gusts.md`](../../research/013-open-meteo-air-quality-wmo-and-gusts.md). Live `curl` probes were run 2027-01-01 against Beijing, Tokyo, London, Phoenix and Riyadh.

- **Air Quality API**
  - Sends CORS `*` with exposed `x-ratelimit-*` headers, and preflight returns `200`.
  - A 3–6 variable request (`-24h..+72h`) is 2.9–4.5 KB, takes ~1 s, and costs `1.0`. Weights follow `max(1, V/10 × max(1, D/14))`: 5 variables over 30 days costs `1.07`, over 365 days `13.0`.
  - Resolution: CAMS Global 0.4° (~45 km) and CAMS Europe 0.1° (~11 km). `aerosol_optical_depth` is global only and is null under `cams_europe`.
  - Horizon: `forecast_days` accepts 0–7, but only about 109 h contain data.
  - History: `start_date` works from **2022-08-04** globally (`us_aqi` from 2022-08-05; earlier dates return `200` with all nulls). Europe has PM back to 2013, but `dust`/AOD are null there. Almanac Scrub ±1–2 years is covered. Fetch ≤14-day windows and treat all-null arrays as unavailable.
- **Quota**
  - Forecast, Air Quality and archive hosts are separate IPs, and their minute counters ran independently in the live probes. The docs still say usage is "generally shared per IP", so budget them as one pool.
  - `customer-air-quality-api` exists and answers `401` without a key and `400` with a bad key. Air Quality is in API Standard; `/v1/archive` needs Professional.
- **Live AQI samples**
  - Beijing: smog (PM2.5 310, PM10/PM2.5 ≈ 1.1, AOD 0.28).
  - Phoenix: blowing dust (PM10 130, dust 186).
  - Riyadh: sandstorm (dust 4,619, PM10 2,772, `us_aqi` extrapolated to 2,508).
  - Consequence: drive visuals from raw `pm2_5`/`pm10`/`dust`/AOD. Don't use AQI, which lags on a 24 h mean, includes gases, and goes past 500.
- **Thresholds**
  - US EPA 2024 PM2.5 breakpoints: 9/35.4/55.4/125.4/225.4.
  - China HJ 633—2026 (replaced HJ 633—2012 on 2026-03-01): PM2.5 35/60/115/150/250 and PM10 50/120/250/350/420.
  - EEA EAQI 2024 PM2.5 bands: 5/15/50/90/140.
  - AOD: 0.2/0.4/0.6/1.0.
  - Haze vs dust: haze is high PM2.5 with PM10/PM2.5 ≈ 1–1.5; dust is PM10/PM2.5 ≥ 2 and/or `dust` ≥ 50. CAMS over-predicts East Asian PM.
- **WMO `weather_code`**
  - The source (`WeatherCode.swift`) has exactly the 28 codes.
  - The docs now also list **97 "Heavy thunderstorm"** and reserve 96/99 for explicit hail models (ICON/UKMO).
  - `Weather.swift` currently maps 97 to `.overcast`. It must map to `.storm`, and unknown codes should fall back by decade.
  - The archive never emits thunder codes (max 75 over 367 days). `weather_code` can be `null`.
- **Gusts / visibility**
  - Live forecast weight: V=10 costs `1.0`; adding `wind_gusts_10m` or `visibility` costs `1.1`; adding both costs `1.2`.
  - The archive returns `wind_gusts_10m` but `visibility` is always null.
  - The native 367-day archive weighs `20.97` per fetch (`23.59` with gusts) while `claimCall` counts it as 1.
- **Intensity bands**
  - Rain (AMS): light ≤2.5, moderate 2.5–7.6, heavy >7.6 mm/h. Drizzle is <1.3, following Open-Meteo's code derivation.
  - Wind: Beaufort in km/h (Bft 3 = 12–19, Bft 5 = 29–38, Bft 7 = 50–61, Bft 8 = 62–74, Bft 10 = 89–102).
  - Cloud cover: <20 / 20–50 / 50–80 / ≥80 %, matching the WMO code derivation.
  - Mugginess uses dew point (NWS): ≤12.8 °C comfortable, 12.8–18.3 °C sticky, ≥18.3 °C oppressive. Derive it locally with Magnus; don't pay +0.1 to fetch it.
- **Budget**
  - The real caps are 36/day for iPhone + widgets and `min(8, 36 − phone)` for Watch. The ticket's 150/40 is wrong.
  - Air Quality is decoupled:
    - Cache key `aq_` at 0.1°.
    - TTL 180 min (8 calls/day, 22 % of the cap), or 360 min for Watch/widgets.
    - Watch receives Air Quality over WatchConnectivity.
    - Web adds `AQ_REFRESH_TTL_MS = 180 min`.
  - Failure isolation requires splitting the shared `backoff.until` (native) and `backoffUntilMs` (web). Air Quality failures or all-null data resolve to an `.unknown` modifier, and the Dial renders forecast-only optics.
