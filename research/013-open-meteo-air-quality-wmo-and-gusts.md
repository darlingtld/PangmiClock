# Research Report 013: Open-Meteo Air Quality API, WMO `weather_code` Taxonomy, Wind Gusts/Visibility, and Multi-Endpoint Quota Audit

- **Ticket**: `wayfinder/tickets/069-open-meteo-air-quality-wmo-and-gust-research.md` (map `map-011`)
- **Date**: 2027-01-01
- **Scope**: Primary-source verification of the data, thresholds, and quota constraints behind PangmiClock's **Atmospheric Profile** (PM2.5 haze/smog, dust/sandstorm, precipitation phase/intensity, wind tier, cloud density, humidity) for `ClockCore` (`OpenMeteoProvider.swift`, `SharedStore.swift`) and **Web Dial** (`web/src/ui/openMeteo.ts`, `web/src/ui/storage.ts`).
- **Primary sources**: Open-Meteo docs ([Air Quality API](https://open-meteo.com/en/docs/air-quality-api), [Forecast API](https://open-meteo.com/en/docs), [Historical Weather API](https://open-meteo.com/en/docs/historical-weather-api), [Pricing](https://open-meteo.com/en/pricing)); `open-meteo/open-meteo` source on `main` ([`docs/api-rate-limiting.md`](https://github.com/open-meteo/open-meteo/blob/main/docs/api-rate-limiting.md), [`Sources/App/Helper/WeatherCode.swift`](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Helper/WeatherCode.swift), [`Sources/App/Helper/AirQuality.swift`](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Helper/AirQuality.swift), [`Sources/App/Cams/CamsDomain.swift`](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Cams/CamsDomain.swift), [PR #2063](https://github.com/open-meteo/open-meteo/pull/2063), [Issue #2003](https://github.com/open-meteo/open-meteo/issues/2003), [Issue #1307](https://github.com/open-meteo/open-meteo/issues/1307)); Copernicus ADS [CAMS global forecast variables](https://ads.atmosphere.copernicus.eu/datasets/cams-global-atmospheric-composition-forecasts?tab=overview) and [CAMS EAC4 validation report 2003–2025](https://atmosphere.copernicus.eu/sites/default/files/publications/CAMS2_82_bis_2025SC1_D82_bis.4.1.1-2026.pdf); US EPA ([AQS AQI breakpoints](https://aqs.epa.gov/aqsweb/documents/codetables/aqi_breakpoints.html), [40 CFR 58 App. G](https://www.ecfr.gov/current/title-40/chapter-I/subchapter-C/part-58/appendix-Appendix%20G%20to%20Part%2058), [2024 PM AQI fact sheet](https://www.epa.gov/system/files/documents/2024-02/pm-naaqs-air-quality-index-fact-sheet.pdf)); China MEE ([HJ 633—2026 PDF](https://www.mee.gov.cn/ywgz/fgbz/bz/bzwb/jcffbz/202602/W020260225366493492011.pdf), [GB 3095—2026 Q&A](https://www.mee.gov.cn/ywdt/zbft/202602/t20260225_1144479.shtml)); CMA ([GB/T 20480—2025 sand-dust levels notice](https://www.cma.gov.cn/2011xwzx/2011xqxxw/2011xqxyw/202605/t20260515_7793495.html), [SAMR GB/T 20480—2025 record](https://openstd.samr.gov.cn/bzgk/std/newGbInfo?hcno=9C56880C91E8EB63FFECBC3C3715DDF1)); [WHO AQG 2021](https://iris.who.int/bitstream/handle/10665/345329/9789240034228-eng.pdf); EEA ([European AQI](https://airindex.eea.europa.eu/), [ETC HE 2024/17 band revision](https://www.eionet.europa.eu/etcs/etc-he/products/etc-he-products/etc-he-reports/etc-he-report-2024-17-eeas-revision-of-the-european-air-quality-index-bands)); NOAA ([VIIRS AOD Quick Guide](https://www.star.nesdis.noaa.gov/atmospheric-composition-training/documents/VIIRS_Aerosol_Optical_Depth_Quick_Guide.pdf), [NWS dew point comfort](https://www.weather.gov/arx/why_dewpoint_vs_humidity)); [Met Office Beaufort scale](https://www.metoffice.gov.uk/weather/guides/coast-and-sea/beaufort-scale); [AMS Glossary: rain](https://glossary.ametsoc.org/wiki/Rain).
- **Live verification run for this report (2027-01-01 00:09–00:20 UTC)**: ~60 `curl` probes (`Origin: https://example.com`) against `air-quality-api.open-meteo.com/v1/air-quality` (Beijing 39.90/116.41, Tokyo 35.68/139.65, London 51.51/−0.13, Phoenix 33.45/−112.07, Riyadh 24.71/46.68), `api.open-meteo.com/v1/forecast`, `archive-api.open-meteo.com/v1/archive`, and `customer-air-quality-api.open-meteo.com`, recording status, CORS, `X-RateLimit-*`, wire bytes, latency, and per-variable non-null counts.

Tags: **[Live]** = HTTP probe run 2027-01-01; **[Doc]** = official vendor/standards doc; **[Src]** = `open-meteo/open-meteo` source on `main`; **[Repo]** = this repository; **[Inferred]** = engineering derivation.

---

## Executive Summary & Decision Inputs

1. **The Air Quality API can be fetched from the browser like the forecast.** `GET` returns `Access-Control-Allow-Origin: *`, exposes `x-ratelimit-*`/`retry-after`, and a real preflight (`OPTIONS` + `Access-Control-Request-Method`) returns `200` **[Live]**. A 6-variable (`pm2_5,pm10,dust,us_aqi,european_aqi,aerosol_optical_depth`) `past_hours=24&forecast_hours=72` request is **3.7–4.5 KB**, **~0.9–1.1 s**, and costs **`X-RateLimit-Cost: 1.0`** in all 5 cities **[Live]**.
2. **Resolution is coarse, and the live horizon is about 4.5 days.** Global data is CAMS 0.4° (~45 km; Open-Meteo's grid is `dx=0.4`), and Europe is CAMS 0.1° (~11 km) **[Doc][Src]**. `forecast_days` accepts 0–7, and 8 returns `400` **[Live]**. With `forecast_days=7`, only **109 of 168 hours are non-null**, so real data ends about 109 h after 00:00 UTC today **[Live]**. Cache air quality on a coarse key (`0.1°` is plenty; `0.25°` loses nothing outside Europe) **[Inferred]**.
3. **Almanac Scrub ±1 year works. The hard floor is 2022-08-04.** `start_date`/`end_date` history is served back to **2022-08-04 00:00 UTC** for CAMS Global. `us_aqi` starts on **2022-08-05** because it needs a 24 h mean. Before that date every value is `null`, still with HTTP `200` **[Live]**. In Europe, `pm2_5`/`pm10` go back to 2013 (CAMS Europe reanalysis), but `dust` is null in 2013 and `aerosol_optical_depth` is null before 2022-08 **[Live][Src]**. `past_days` accepts 93, beyond the documented 92 **[Live]**. **Degrade on all-null, not on HTTP errors.**
4. **Air quality is its own quota line, and the minute counters are separate per host.** Probe order forecast → air-quality → forecast gave `X-RateLimit-Remaining` **599 → 599 → 598**, with different `X-RateLimit-Reset` values. The forecast, air-quality and archive hosts resolve to different IPs **[Live]**. Open-Meteo's own docs only promise that usage is "generally shared by requests from the same public IP" **[Doc]**. **Budget as if shared**; the headroom is huge (see §3). The call-weight formula applies unchanged: 5 vars × 30 d = `1.0714`, 3 vars × 365 d = `7.82`, 5 vars × 365 d = `13.04` **[Live]**.
5. **`customer-air-quality-api.open-meteo.com` exists and uses the same key scheme.** It returns `401 "API key required"` without a key and `400 "The supplied API key is invalid."` with a bad key **[Live]**. Air Quality is included in **API Standard**. Historical Weather (`/v1/archive`) needs **Professional** **[Doc]**.
6. **The source code has 28 WMO codes, but the docs now list a 29th.** `WeatherCode.swift` on `main` has exactly the 28 codes in the ticket **[Src]**. The Forecast docs table additionally lists **`97` "Heavy thunderstorm"** and says *"Codes 96 and 99 are only reported by models with an explicit hail forecast, such as DWD ICON or UKMO. All other models derive thunderstorms … and report codes 95 and 97."* **[Doc]**. PR #2063, which added 97, is closed and unmerged **[Src]**. `weather_code` can also be `null` (Issue #1307). **Treat `97` as `.storm`.** Today `WeatherCategory(wmoCode:)` would file 97 under `.overcast` via `default:` **[Repo]**.
7. **Adding a variable costs +0.1 each, there is no free 11th variable, and archive visibility is always null.** Forecast V=10 → `1.0`, +`wind_gusts_10m` → **`1.1`**, +`visibility` → **`1.1`**, +both → **`1.2`** (`max(1, V/10 × max(1, D/14))`) **[Live][Doc]**. `/v1/archive` returns `wind_gusts_10m` (72/72 non-null, also in 2020) but **`visibility` 0/72 (all null)**. The Historical docs do not list visibility **[Live][Doc]**.
8. **The native archive costs about 21 weighted calls per fetch.** `WeatherService.archive` fetches **367 days × 8 vars**, live cost **`20.97`** (394 KB); adding gusts raises it to **`23.59`** (437 KB) **[Live][Repo]**. `SharedStore.claimCall` counts it as **1**. Web Dial's 14-day window costs `1.0` **[Repo]**. This matters for commercial monthly allowances and for any air-quality history done the same way.
9. **Budget numbers in the ticket are stale.** The repo enforces **36 calls/day** (iPhone app + widgets) and **`min(8, 36 − phoneCount)`** for Watch, not 150/40 **[Repo]**. Backoff (`backoff.until`) and queue (`backoffUntilMs`) are **shared across endpoints** on both native and web. As written, an air-quality 429 would also stall forecast fetches **[Repo]**. This must be split for clean failure isolation (§3.3).

---

## 1. Open-Meteo Air Quality API

### 1.1 Variables, units, semantics

From the [Air Quality docs](https://open-meteo.com/en/docs/air-quality-api) **[Doc]**, `CamsDomain.swift` and `AirQuality.swift` **[Src]**:

| Variable | Unit (live `hourly_units`) | Semantics | Source detail |
| :--- | :--- | :--- | :--- |
| `pm2_5`, `pm10` | `μg/m³` | Instant, ~10 m above ground | Global: CAMS `pm2p5`/`pm10` single-level. PM10 is stored in a wider codec because *"PM10 exceeds 3276.6 µg/m³ in dust storms"* **[Src]** |
| `dust` | `μg/m³` | *"Saharan dust particles close to surface"* (the name is misleading; it is global) | Global: CAMS `aermr06`, the **0.9–20 µm** dust bin mixing ratio × surface air density (1.2238 kg/m³) **[Src][Doc ADS]**. Coarse dust only |
| `aerosol_optical_depth` | dimensionless | Column AOD at 550 nm, *"to indicate haze"* | Global only (`aod550`). **`cams_europe` returns it all-null** **[Live]** |
| `us_aqi` (+ `us_aqi_pm2_5`, `_pm10`, `_ozone`, …) | `USAQI` | Max of sub-indices. **PM sub-indices use a 24 h rolling mean** (Issue #2003) | 2024 EPA PM2.5 breakpoints `[0, 9, 35.5, 55.5, 125.5, 225.5, 325.5]`. **Extrapolates past 500**: live Riyadh `2508` **[Src][Live]** |
| `european_aqi` (+ sub-indices) | `EAQI` | Max of sub-indices using **hourly** concentrations, 20 points per band | EEA 2024 bands: PM2.5 `[0,5,15,50,90,140]`, PM10 `[0,15,45,120,195,270]`, extrapolated above 100 (live Riyadh `767`) **[Src][Live]** |
| `alder_pollen` … `ragweed_pollen` | `Grains/m³` | Europe only, in season, 4-day horizon | Null outside Europe (Beijing 0/48) **[Live]** |
| `uv_index`, `carbon_monoxide`, `nitrogen_dioxide`, `ozone`, `sulphur_dioxide`, `ammonia`, … | — | Not needed for Atmospheric Profile | — |

`current=` is supported (for example `current=pm2_5,dust`) and returns an hourly (`interval: 3600`) slot **[Live]**. Requesting the same variable in `current` and `hourly` is counted twice under V **[Doc]**, so only use `hourly`.

### 1.2 Spatial/temporal resolution & domains

| Domain (`domains=`) | Grid | Temporal | Horizon | Updates | History |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `cams_global` | 0.4° (~45 km), `RegularGrid(nx: 900, ny: 451, dx: 0.4)` | Docs say "3-Hourly" upstream, served hourly (Hermite interpolation) | 121 h source (`forecastHours`) | Every 12 h (00z/12z, ~8 h delay) | From **2022-08** |
| `cams_europe` | 0.1° (~11 km), 30–72°N, −25–45°E | Hourly | 97 h (4 days) | Every 24 h | Forecast archive Oct 2023+, reanalysis 2013+ |
| `auto` (default) | Combines both (Europe inside its box, global elsewhere) | | | | |

**[Doc][Src]**. Live behavior:
- London `auto` equals `cams_europe` for PM, while `aerosol_optical_depth` is filled from global. Beijing `cams_europe` returns `400 "No data is available for this location"` **[Live]**.
- Beijing at 39.90, 39.95, 40.00 and 40.10 °N all returned **identical** PM2.5 series; 40.20 °N differed **[Live]**. The effective cell is ≈0.4°. A `0.01°` cache key for air quality only adds cache misses **[Inferred]**.
- Open-Meteo issue [#2331](https://github.com/open-meteo/open-meteo/issues/2331) (2026-11) documents a multi-week `cams_europe` stall. Plan for stale-but-200 data **[Src]**.

### 1.3 Horizon, history, and Almanac Scrub

| Probe (Beijing unless noted) | Result **[Live]** |
| :--- | :--- |
| `forecast_days=5` | `200`, 120 h, **109/120 non-null** |
| `forecast_days=7` | `200`, 168 h, **109/168 non-null** (the tail is nulls) |
| `forecast_days=8` | `400 "Forecast days is invalid. Allowed range 0 to 7. Given 8."` (still charged `1.0`) |
| `past_days=92` / `93` | `200`, 2232 / 2256 h, fully non-null (93 accepted despite docs "0-92") |
| `2025-12-25..2026-01-05` (±1 y) | `200`, 288/288 non-null for all 5 vars, 10.6 KB, `1.0` |
| `2022-07-28..2022-08-05` | First non-null **2022-08-04T00:00Z** (`pm2_5`, `pm10`, `dust`, `european_aqi`, `aerosol_optical_depth`); `us_aqi` from **2022-08-05T00:00Z** |
| `2022-07-01..05`, `2013-01-01..03` | `200`, **all null** |
| London `2013-01-01..03` | `pm2_5`/`pm10` 72/72, `us_aqi` 48/72, `dust` 0/72, AOD 0/72 |
| London 2018–2022 (June) | `pm2_5` and `dust` 48/48 each year |

**Almanac Scrub implication**: `WeatherReading.resolve` steps back up to **2 years** **[Repo]**. From 2027 that stays after 2022-08-04 everywhere, so ±1 year (even ±2 years) of air-quality history exists globally.
- Use `start_date/end_date` windows of ≤14 days (3–5 vars ⇒ `1.0`), the same as Web Dial's archive window.
- Treat **all-null arrays** as "air quality unavailable", not as zeros.
- Do not copy the native 367-day archive pattern: 5 vars × 367 d = **13.1** weighted calls **[Live-derived]**.

### 1.4 CORS, payload, latency

| Request **[Live]** | Status | ACAO | Bytes | Cost | Latency |
| :--- | :---: | :---: | ---: | :---: | ---: |
| 3 vars `pm2_5,pm10,dust`, 96 h | 200 | `*` | 2,883 | 1.0 | 1.05 s |
| 4 vars `+us_aqi` | 200 | `*` | 3,283 | 1.0 | 1.10 s |
| 5 vars `+aerosol_optical_depth` | 200 | `*` | 3,817 | 1.0 | 0.92 s |
| 6 vars `+european_aqi` (Beijing/Tokyo/London/Phoenix/Riyadh) | 200 | `*` | 4,178 / 3,895 / 3,726 / 3,899 / 4,530 | 1.0 | 0.96–1.11 s |
| 5 vars, 14 d history | 200 | `*` | 12,228 | 1.0 | 1.27 s |
| `OPTIONS` + `Access-Control-Request-Method: GET` | 200 | `*` | 0 | — | 0.93 s |

- Headers on every response: `access-control-allow-methods: GET, POST, OPTIONS`, `access-control-max-age: 600`, and `access-control-expose-headers: x-ratelimit-cost, x-ratelimit-limit, x-ratelimit-remaining, x-ratelimit-reset, x-ratelimit-window, retry-after` **[Live]**.
- Plain `fetch(url)` stays a simple request, so no preflight is sent.
- An `OPTIONS` without `Access-Control-Request-Method` returns `404` but still carries ACAO. That is harmless.

### 1.5 Quota & call weight

- **Formula** (identical for all weather-data endpoints, free and customer) **[Doc]**: `location weight = max(1, (V/10) × max(1, D/14))`, fractional and not rounded. Rejected-for-quota requests are not re-charged. A free request that starts processing and then fails (for example a `400`) **is charged 1.0**, as confirmed live on `forecast_days=8`.
- **Live weights** **[Live]**: 3 v/14 d `1.0`; 5 v/14 d `1.0`; 5 v/30 d **`1.0714285`** (= 0.5 × 30/14); 3 v/365 d **`7.821429`**; 5 v/365 d **`13.035714`**.
- **Free tier limits**: 600/min, 5,000/h, 10,000/day (plus 300,000/month on the Pricing page). 1 request processed at a time; more than 5 pending gives `429 Too many concurrent requests` without `Retry-After` **[Doc]**.
- **Sharing across hosts**:
  - Docs: quotas and queue are *"generally shared by requests from the same public IP address"* **[Doc]**.
  - Live: the minute windows of `api.` (`remaining 599→598`, reset `…179`), `air-quality-api.` (`599`, reset `…237`) and `archive-api.` (`599` after two forecast calls) counted independently. The hosts resolve to `94.130.142.35`, `152.53.84.73` and `144.76.198.166` **[Live]**.
  - **Design rule**: do not rely on separation; sum all endpoints against one per-IP budget **[Inferred]**.
- **Customer endpoint**:
  - `customer-air-quality-api.open-meteo.com` resolves to the same IP as the free air-quality host. It rejects missing or invalid keys with `401`/`400` and JSON reasons **[Live]**.
  - The key goes in `&apikey=` or the `x-api-key` header (the header makes browser requests non-simple, so keep it in the query string).
  - Over-quota returns `403 "Your API key is over quota."`. Concurrency is 2 processing / 256 pending per key **[Doc]**.
  - **API Standard includes the Air Quality API; Historical Weather requires Professional** **[Doc Pricing]**. The existing native `customer-archive-api` path therefore already implies a Professional plan.

### 1.6 Live sample values (2027-01-01, `-24h..+72h`) **[Live]**

| City | `pm2_5` max | `pm10` max | `dust` max | `us_aqi` range | `european_aqi` max | AOD max | Reading |
| :--- | ---: | ---: | ---: | :---: | ---: | ---: | :--- |
| Beijing | 310.1 | 342.7 | 122 | 65–287 | 168 | 0.28 | Winter **surface smog**: very high PM2.5 with a PM10/PM2.5 ratio ≈1.1 and low AOD |
| Tokyo | 88.9 | 90.6 | 1 | 61–134 | 79 | 0.32 | Moderate urban haze |
| London | 13.2 | 21.9 | 0 | 20–42 | 52 | 0.15 | Clean |
| Phoenix | 22.9 | 130.4 | 186 | 30–62 | 65 | 0.17 | **Blowing dust**: PM10 ≫ PM2.5, dust > 100 |
| Riyadh | 313.9 | **2,771.6** | **4,619** | 426–**2,508** | **767** | 0.91 | **Sandstorm**: dust in the thousands of µg/m³, AQIs extrapolated far past scale |

Beijing shows that **AOD alone misses shallow winter inversions**: PM2.5 was 310 while column AOD peaked at 0.28. Riyadh shows that **`us_aqi` > 500 happens**, so clients must clamp to their display scale **[Live][Inferred]**.

### 1.7 Threshold calibration: haze/smog vs. dust/sandstorm

**Health/regulatory anchors** (the Atmospheric Profile is visual, but bands should align with what users see on official indices):

| Standard | PM2.5 breakpoints (µg/m³) | PM10 breakpoints (µg/m³) | Averaging | Source |
| :--- | :--- | :--- | :--- | :--- |
| **US EPA AQI (2024)** | 0–9.0 Good · 9.1–35.4 Moderate · 35.5–55.4 USG · 55.5–125.4 Unhealthy · 125.5–225.4 Very Unhealthy · ≥225.5 Hazardous | 0–54 · 55–154 · 155–254 · 255–354 · 355–424 · ≥425 | 24 h | [AQS](https://aqs.epa.gov/aqsweb/documents/codetables/aqi_breakpoints.html), [eCFR](https://www.ecfr.gov/current/title-40/chapter-I/subchapter-C/part-58/appendix-Appendix%20G%20to%20Part%2058) **[Doc]** |
| **China HJ 633—2026** (replaces HJ 633—2012 from 2026-03-01) | IAQI 50/100/150/200/300/400/500 at **35/60/115/150/250/350/500** | **50/120/250/350/420/500/600** | 24 h table; hourly real-time reports use the same 24 h limits for PM (Table 3, §4.2.4) | [HJ 633—2026 PDF, Table 3](https://www.mee.gov.cn/ywgz/fgbz/bz/bzwb/jcffbz/202602/W020260225366493492011.pdf) **[Doc]** |
| China HJ 633—2012 (superseded) | 35/**75**/115/150/250/350/500 | 50/**150**/250/350/420/500/600 | 24 h | Superseded; the change is in the 100 breakpoint only [MEE Q&A](https://www.mee.gov.cn/ywdt/zbft/202602/t20260225_1144479.shtml) **[Doc]** |
| China AQI levels | 1–50 优 · 51–100 良 · 101–150 轻度污染 · 151–200 中度 · 201–300 重度 · >300 严重 | | | HJ 633—2026 Table 1 **[Doc]** |
| **EEA EAQI (2024 bands, Open-Meteo)** | 0–5 good · 5–15 fair · 15–50 moderate · 50–90 poor · 90–140 very poor · >140 extremely poor | 0–15 · 15–45 · 45–120 · 120–195 · 195–270 · >270 | Hourly | [`AirQuality.swift`](https://github.com/open-meteo/open-meteo/blob/main/Sources/App/Helper/AirQuality.swift) citing ETC HE 2024/17 **[Src]** |
| **WHO AQG 2021** | 24 h AQG 15 (IT-1..4: 75/50/37.5/25) | 24 h AQG 45 (IT: 150/100/75/50) | 24 h | [WHO AQG](https://iris.who.int/bitstream/handle/10665/345329/9789240034228-eng.pdf) **[Doc]** |

> Note: Open-Meteo's doc prose still describes EAQI as "0-20 good, 20-40 fair …", while the code maps each band to 20 index points. Either way `european_aqi` 0–20 = good, and > 100 = extremely poor **[Doc][Src]**.

**Visibility-based sand-dust classes (China, CMA)**: [GB/T 20480—2025 *沙尘天气等级*](https://openstd.samr.gov.cn/bzgk/std/newGbInfo?hcno=9C56880C91E8EB63FFECBC3C3715DDF1) (in force since 2025-12-01) defines **浮尘, 扬沙, 沙尘暴, 强沙尘暴, 特强沙尘暴** and classifies *"mainly by horizontal visibility, with reference to wind force and atmospheric composition concentration"* ([CMA notice](https://www.cma.gov.cn/2011xwzx/2011xqxxw/2011xqxyw/202605/t20260515_7793495.html), [SAMR plan](https://std.samr.gov.cn/gb/search/gbDetailedCNF?id=B134549FF1356B80E05397BE0A0AAF20)) **[Doc]**. The customary visibility limits are: floating dust < 10 km (light wind), blowing sand 1–10 km, sandstorm < 1 km, severe < 500 m, extreme < 50 m. They come from the earlier GB/T 20480 editions; the full 2025 text was not machine-readable here **[Doc-summary]**. Open-Meteo **has no usable visibility in the archive** and only modeled visibility in the forecast, so the classes map onto `dust`/`pm10` plus wind, not visibility **[Live][Inferred]**.

**Aerosol optical depth** (NOAA [VIIRS AOD Quick Guide](https://www.star.nesdis.noaa.gov/atmospheric-composition-training/documents/VIIRS_Aerosol_Optical_Depth_Quick_Guide.pdf)) **[Doc]**: ≤0.2 clean · 0.2–0.4 thin aerosols · 0.4–0.6 moderately thick · 0.6–1.0 thick · >1.0 very thick.

**Recommended Atmospheric Profile classifier** **[Inferred from the above + live samples]**:

| Tier | Haze / smog (`hazeLevel`) | Dust (`dustLevel`) |
| :--- | :--- | :--- |
| none | `pm2_5 < 35` **and** AOD `< 0.4` | `dust < 50` **and** `pm10 < 150` |
| light | `pm2_5 35–75` **or** AOD `0.4–0.6` (HJ 良/轻度 boundary; US USG starts at 35.5) | `dust 50–200` **or** (`pm10 ≥ 150` **and** `pm10/pm2_5 ≥ 2`) — Phoenix-type |
| moderate | `pm2_5 75–150` **or** AOD `0.6–1.0` | `dust 200–1000` **or** `pm10 ≥ 350` with ratio ≥ 2 |
| heavy | `pm2_5 ≥ 150` **or** AOD `≥ 1.0` (HJ 重度 / US Very Unhealthy) | `dust ≥ 1000` **or** `pm10 ≥ 600` — Riyadh-type (sandstorm). Add a "blowing" flag when `wind_speed_10m ≥ 29 km/h` (Beaufort 5) or gusts `≥ 50 km/h` |

- **Discriminator**: a PM10/PM2.5 ratio ≥ 2 (or `dust/pm10 ≥ 0.5`) means coarse mineral dust. A ratio ≈ 1–1.5 with high PM2.5 means fine-mode smog or haze (Beijing) **[Live][Inferred]**. When both fire, render dust (dominant optics: ochre tint) with the haze veil underneath.
- **Use raw concentrations, not `us_aqi`/`european_aqi`, for visuals.** `us_aqi` lags by its 24 h mean (Issue #2003); `european_aqi` mixes in O₃/NO₂, which are invisible. Both extrapolate past their scales **[Src][Live]**. Keep AQI only for optional Telemetry copy (the region-appropriate index: HJ 633 `zh-Hans`, EPA `en-US`, EAQI Europe).

**Known model blind spots (CAMS)**:
- **East Asia**: the CAMS EAC4 validation report says *"over East Asia the bias of NO2, PM2.5 and PM10 has been increasing since 2018 … decreasing trends in measured concentration are not reproduced well … attributed to the outdated emissions"* ([CAMS2_82 2026](https://atmosphere.copernicus.eu/sites/default/files/publications/CAMS2_82_bis_2025SC1_D82_bis.4.1.1-2026.pdf)) **[Doc]**. Expect **over-prediction of Chinese urban PM2.5**. The live Beijing value of 310 µg/m³ is plausible for a winter episode but should be gated to the "heavy" tier only with hysteresis.
- **Dust regions** (North Africa, Arabia, Central Asia, Australia): mineral dust dominates PM10 ([CAMS EQA SON-2025](https://atmosphere.copernicus.eu/sites/default/files/publications/44_CAMS2_82_bis_2025SC1_D82_bis.1.1.1-SON2025%201.pdf)); dust-size calibration swung between over- and under-estimation across cycle upgrades ([Cy49R1 evaluation](https://atmosphere.copernicus.eu/sites/default/files/publications/CAMS2_82_2023SC2_D82.3.2.1-2024Q3_Cy49R1_upgrade_evaluation.pdf)) **[Doc]**. Riyadh-scale values can be real sandstorms or over-prediction, so cap the visuals.
- **Resolution**: the 45 km global cells smear local sources (valleys, coastal cities, wildfire plumes). Europe is better at 11 km **[Doc]**.
- **Europe domain**: no AOD and stall risk (§1.2). North America uses global 45 km only, with no regional model **[Doc][Live]**.

---

## 2. Forecast & Archive: WMO Codes, Gusts, Visibility, Intensity Bands

### 2.1 WMO `weather_code` table

**Source** (`WeatherCode.swift`, `main`, last changed 2026-07-03 in commit `3a64572`) **[Src]**: exactly **28** cases: `0, 1, 2, 3, 45, 48, 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 71, 73, 75, 77, 80, 81, 82, 85, 86, 95, 96, 99`.

**Docs** ([Forecast API, "WMO Weather interpretation codes"](https://open-meteo.com/en/docs#weather_variable_documentation)) **[Doc]**, reproduced exactly:

| Code | Open-Meteo description | Source enum name | PangmiClock today (`Weather.swift`) | Atmospheric Profile modifier |
| :---: | :--- | :--- | :--- | :--- |
| 0 | Clear sky | `clearSky` | `.clear` | — |
| 1 | Mainly clear | `mainlyClear` | `.clear` | — |
| 2 | Partly cloudy | `partlyCloudy` | `.partlyCloudy` | — |
| 3 | Overcast | `overcast` | `.overcast` | — |
| 45 | Fog | `fog` | `.mist` | fog |
| 48 | Depositing rime fog | `depositingRimeFog` | `.mist` | freezing fog / rime |
| 51 / 53 / 55 | Light / Moderate / Dense drizzle | `light/moderate/denseDrizzle` | `.rain` | drizzle ×3 |
| 56 / 57 | Light / Dense freezing drizzle | `lightFreezingDrizzle` / `moderateOrDenseFreezingDrizzle` | `.snow` | **freezing drizzle** (liquid, glaze) |
| 61 / 63 / 65 | Slight / Moderate / Heavy rain | `light/moderate/heavyRain` | `.rain` | rain ×3 |
| 66 / 67 | Light / Heavy freezing rain | `lightFreezingRain` / `moderateOrHeavyFreezingRain` | `.snow` | **freezing rain** (glaze ice) |
| 71 / 73 / 75 | Slight / Moderate / Heavy snowfall | `slight/moderate/heavySnowfall` | `.snow` | snow ×3 |
| 77 | Snow grains | `snowGrains` | `.snow` | ice grains / sleet-like |
| 80 / 81 / 82 | Slight / Moderate / Violent rain showers | `slight/moderate/heavyRainShowers` | `.rain` | showers ×3 (convective) |
| 85 / 86 | Slight / Heavy snow showers | `slight/heavySnowShowers` | `.snow` | snow showers ×2 |
| 95 | Thunderstorm | `thunderstormSlightOrModerate` | `.storm` | thunder |
| 96 | Thunderstorm with slight hail * | `thunderstormStrong` | `.storm` | **hail (slight)** |
| **97** | **Heavy thunderstorm** (docs only) | *(absent in source)* | **`.overcast` via `default:`** ⚠️ | heavy thunder |
| 99 | Thunderstorm with heavy hail * | `thunderstormHeavy` | `.storm` | **hail (heavy)** |

\* *"Codes 96 and 99 are only reported by models with an explicit hail forecast, such as DWD ICON or UKMO. All other models derive thunderstorms from instability parameters and report codes 95 and 97."* **[Doc]**

**Findings**:
- **Source vs. docs disagree on 97.** On `main`, the derived-code path returns `.thunderstormStrong` (**96**) for thunderstorm probability > 85 and **95** for > 60 **[Src]**. So on non-hail models, **96 currently means "strong thunderstorm", not hail.**
- PR #2063 (closed, unmerged) would have moved that to 97 and made 96/99 hail-only **[Src]**. The docs already describe that state, which suggests a deployment outside `main` or a pending change.
- **Contract**:
  - Map `95, 96, 97, 99` → `.storm`.
  - Only show hail visuals for `96/99` when the code is trusted (ICON/UKMO regions: Central Europe/UK), or gate it behind precipitation intensity.
  - Map any unknown code to the nearest category by decade (`9x` → storm), not `.overcast`.
  - `weather_code` can be `null` for some hours (Issue #1307); native `decode` drops the hour, while web `parseSnapshot` defaults to `0` (clear). Both should keep the last-known code instead **[Repo][Src]**.
- **The archive never emits thunder**: *"As barely no information about atmospheric stability is available, estimation about thunderstorms is not possible"* (Historical docs). The live 367-day Beijing archive `weather_code` max was **75** **[Doc][Live]**. Almanac Scrub storm visuals must come from forecast only.
- **Derivation thresholds** (useful for consistent intensity bands; per hour of model step) **[Src]**:
  - Drizzle `0.01–0.5 / 0.5–1.0 / 1.0–1.3` mm/h → 51/53/55.
  - Rain `1.3–2.5 / 2.5–7.6 / ≥7.6` mm/h → 61/63/65 (showers 80/81/82 when convective).
  - Snowfall `0.01–0.2 / 0.2–0.8 / ≥0.8` cm/h → 71/73/75.
  - Freezing uses the same precipitation bands → 56/57/66/67.
  - Fog when visibility `≤ 1000 m` → 45.
  - Cloud cover `<20 / 20–50 / 50–80 / ≥80` % → 0/1/2/3.
  - Native model codes (ICON) override these where available.

### 2.2 Call weight when adding `wind_gusts_10m` / `visibility`

Live, Beijing, the exact `OpenMeteoProvider.request` plus extra hourly vars (`D = 4`) **[Live]**:

| Variables | V | `X-RateLimit-Cost` | Bytes |
| :--- | :---: | :---: | ---: |
| current 8 hourly + 2 `minutely_15` | 10 | **1.0** | 13,052 |
| + `wind_gusts_10m` | 11 | **1.1** | 13,546 |
| + `visibility` | 11 | **1.1** | 13,948 |
| + both | 12 | **1.2** | 14,443 |

- Each extra variable adds 0.1 once V > 10; there is no rounding **[Doc][Live]**.
- To add gusts at `1.0`, drop one variable. Candidates:
  - `pressure_msl`: used only for the 3 h trend.
  - `precipitation_probability`: could instead be derived from `precipitation > 0`, but that loses the Forecast Ring.
  - Or the `apparent_temperature` 15-minute series, computed locally from T/RH/wind as hourly.

  Otherwise accept **1.1** (+10 % weighted usage; the free tier has ample headroom; commercial allowance +10 %) **[Inferred]**.
- **Semantics** **[Doc]**:
  - Forecast `wind_gusts_10m` is the *"maximum of the preceding hour"* (15-minute data: preceding 15-minute max; RRFS only).
  - Archive `wind_gusts_10m` is instant for IFS and the preceding-hour max for CERRA. It is available in ERA5-Land/CERRA/IFS, not in ERA5.
  - `visibility` (forecast only) is *"Influenced by low clouds, humidity and aerosols"*, in meters.

### 2.3 Archive availability **[Live]**

| Archive request (Beijing) | Cost | Result |
| :--- | :---: | :--- |
| 3 d, 8 vars + `wind_gusts_10m` | 1.0 | gusts 72/72 (2.9–45.4 km/h); 2020-06 also 48/48 |
| 3 d, 8 vars + `visibility` | 1.0 | `200` but **visibility 0/72 (null)**; 2020-06 also 0/48 |
| 367 d, 8 vars (current native `WeatherService.archive`) | **20.971428** | 394,396 B, 8,808 h |
| 367 d, 9 vars (+gusts) | **23.592855** | 436,846 B |

Conclusion: **`wind_gusts_10m` is safe on both endpoints. `visibility` is forecast-only.** Fog and dust visibility during Almanac Scrub must be inferred from codes 45/48 and air-quality concentrations.

### 2.4 Standard intensity bands for fields already fetched

**Precipitation (`precipitation`, mm/h, preceding-hour sum)**:
- AMS Glossary *rain*: **light ≤ 2.5 mm/h**, **moderate 2.6–7.6 mm/h**, **heavy > 7.6 mm/h** ([AMS](https://glossary.ametsoc.org/wiki/Rain)) **[Doc]**. These match Open-Meteo's own code thresholds (1.3/2.5/7.6) **[Src]**.
- Proposed bands: drizzle `< 1.3`; light `1.3–2.5`; moderate `2.5–7.6`; heavy `7.6–25`; violent/downpour `≥ 25` (Open-Meteo's commented-out strong-storm threshold was 25 mm/h **[Src]**; [Inferred] for the top band).
- Snow: convert `precipitation` water-equivalent with Open-Meteo's *"7 cm snow = 10 mm"* ratio, or use the code 71/73/75 tiers **[Doc]**.

**Wind (`wind_speed_10m`, km/h, 10-minute mean at 10 m)**: Met Office Beaufort limits in knots, converted (1 kn = 1.852 km/h) ([Met Office](https://www.metoffice.gov.uk/weather/guides/coast-and-sea/beaufort-scale)) **[Doc]**:

| Bft | Term | km/h | Proposed PangmiClock wind tier |
| :---: | :--- | :--- | :--- |
| 0 | Calm | < 2 | calm |
| 1–2 | Light air / Light breeze | 2–11 | calm |
| 3 | Gentle breeze | 12–19 | breezy |
| 4 | Moderate breeze | 20–28 | breezy ("raises dust and loose paper" — RMetS) |
| 5 | Fresh breeze | 29–38 | windy |
| 6 | Strong breeze | 39–49 | windy |
| 7 | Near gale | 50–61 | gale |
| 8 | Gale | 62–74 | gale |
| 9 | Strong (severe) gale | 75–88 | storm |
| 10 | Storm | 89–102 | storm |
| 11 | Violent storm | 103–117 | storm |
| 12 | Hurricane force | ≥ 118 | storm |

RMetS notes that these are 10 m means and that 2 m speeds are 50–70 % of them ([RMetS](https://www.rmets.org/metmatters/beaufort-wind-scale)) **[Doc]**. Use **gusts** for the *brace/flap* accents (gust ≥ 50 km/h ≈ Bft 7) and the **mean** for the tier **[Inferred]**. `LivingHandDirector.ambient` already uses `wind >= 20` (Bft 4) **[Repo per map-011]**.

**Cloud cover (`cloud_cover`, %)**: WMO observation uses oktas, where 0 = clear and 8 = overcast ([Met Office cloud measurement](https://www.metoffice.gov.uk/weather/guides/observations/how-we-measure-cloud)) **[Doc]**. For consistency with `weather_code`, use Open-Meteo's own derivation bands **[Src]**: `<20` clear · `20–50` mainly clear · `50–80` partly cloudy · `≥80` overcast. Proposed density: thin `<50`, broken `50–80`, dense `80–95`, solid `≥95` **[Inferred]**.

**Humidity and mugginess**:
- NWS: *"look at the dew point instead of the RH"*. ≤ 55 °F (**≤ 12.8 °C**) dry and comfortable; 55–65 °F (**12.8–18.3 °C**) "sticky", muggy evenings; ≥ 65 °F (**≥ 18.3 °C**) oppressive ([NWS La Crosse](https://www.weather.gov/arx/why_dewpoint_vs_humidity)) **[Doc]**. Proposed extra band: ≥ 21 °C (70 °F) very oppressive **[Inferred]**.
- **Derive the dew point locally** from `temperature_2m` (15-minute) and `relative_humidity_2m` using Magnus (`a = 17.62, b = 243.12 °C`). This avoids `dew_point_2m` (+0.1 weight). RH alone has no standard comfort bands; use it only for "damp/dry air" cues such as RH ≥ 90 % and fog-prone or ≤ 20 % arid **[Inferred]**.
- `apparent_temperature` is Open-Meteo's feels-like, combining wind chill, humidity and solar radiation **[Doc]**. Keep the existing `ThermalBand` on it.

---

## 3. App Group / Watch / Web Budget Implications

### 3.1 Current repo constraints **[Repo]**

| Item | Value (code) |
| :--- | :--- |
| iPhone app + widgets daily cap | `SharedStore.dailyCallCap = 36` (HTTP requests via `claimCall`, not weighted) |
| Watch cap | `min(watchDailyCallCap = 8, max(0, 36 − syncedPhoneCount))`; 8 when unpaired |
| Forecast cache key | `LocationKey` `0.01°` (`0.05°` reduced accuracy), `wx_%.2f_%.2f.json` |
| Archive | 367 d window, weekly (`archiveMaxAge = 7 d`), same cap, **weighted cost ≈ 21** |
| Backoff | single `backoff.until` / `backoff.failures` (403/429/5xx/malformed) shared by forecast and archive |
| Prune | `pruneCache` keeps `wx_*` stems only; 16 extra cells / 7 days |
| Web | `FORECAST_REFRESH_TTL_MS = 30 min`, `ARCHIVE_REFRESH_TTL_MS = 7 d`, 14-day archive window (`1.0`); single `enqueue` queue and a single `backoffUntilMs` across all endpoints; `localStorage` LRU (16 extra cells / 7 d, keys `pangmi.web.wx.*`) |

> The ticket's "150/day iOS, 40/day Watch" do not match the code (36 / 8). This report uses the code values.

### 3.2 Cost of a decoupled Air Quality fetch

- One request: 3–6 hourly vars, `past_hours=24&forecast_hours=72` (or `forecast_days=5`), which is **1.0** weighted and **3–4.5 KB**.
- Upstream freshness: CAMS Global updates **every 12 h** and Europe **every 24 h** **[Src]**. Any TTL shorter than ~3 h re-downloads identical model output **[Inferred]**.

| Policy | Air-quality requests/day (1 place) | Share of 36/day iPhone cap | Weighted/day | Verdict |
| :--- | :---: | :---: | :---: | :--- |
| TTL 30 min (same as forecast) | 48 | 133 % ❌ | 48 | Wasteful; breaks cap |
| TTL 60 min | 24 | 67 % ❌ | 24 | Too expensive |
| **TTL 180 min** | **8** | **22 %** | 8 | ✅ Native default |
| TTL 360 min (aligned to CAMS 12 h runs, refetch at ~02/14 UTC + 8 h) | 4 | 11 % | 4 | ✅ Widget / Watch / low-power |
| Almanac Scrub history window (≤14 d, 3–5 vars), cached per `(cell, window)` indefinitely | ~0–2 per scrub session | — | 1.0 each | ✅ Immutable past |

**Recommended contract** **[Inferred]**:
1. **Separate key and file**: `aq_%.1f_%.1f.json` at `0.1°` quantization. The effective global cell is 0.4°, so 0.1° keeps Europe's 11 km detail and collapses city-wide GPS jitter into one cell. `pruneCache` must learn the `aq_` prefix; today it only handles `wx_`.
2. **Separate sub-cap** inside the 36: reserve e.g. **≤ 8/day** for air quality on iPhone (forecast keeps ≥ 28). The Watch **never fetches air quality on its own when paired**: it receives a trimmed air-quality series (e.g. 36 h × 3 vars ≈ 1 KB) inside the existing WatchConnectivity envelope. Unpaired, cap it at **≤ 2/day** (TTL 360 min).
3. **Widgets** read the App Group air-quality file and never fetch air quality themselves, or only at the 360 min TTL.
4. **Web Dial**:
   - Add `AQ_REFRESH_TTL_MS = 180 * 60_000` and key it `pangmi.web.aq.<0.1° key>`, tracked in the same LRU index.
   - Per-visitor cost ≈ 8 weighted/day against 10,000/day per IP, which is negligible.
   - Almanac Scrub history: reuse `fetchArchiveWindow`'s 14-day window logic against `air-quality-api` with `start_date/end_date`; no archive host needed.
5. **Variables**:
   - Minimum: `pm2_5,pm10,dust` (2.9 KB).
   - Add `aerosol_optical_depth` for haze optics: it catches wildfire smoke aloft, though not inversions.
   - Only add `us_aqi`/`european_aqi` if Telemetry/Complication copy needs an official index (still `1.0` at ≤ 10 vars).

### 3.3 Failure isolation (429 / timeout / nulls)

Observed and documented behaviors to design against **[Live][Doc]**:
- **`429`**:
  - Quota exhaustion carries `Retry-After`.
  - Concurrency rejection (> 5 pending per IP) has **no** `Retry-After`.
  - Free requests that start and then fail are still charged 1.0.
- **`400`** for bad params (`forecast_days > 7`, `cams_europe` outside Europe). Do not retry.
- **`200` with nulls**:
  - The tail beyond ~109 h.
  - All-null before 2022-08-04 (global).
  - Pollen, AOD or dust null depending on domain or era.
  - A stalled `cams_europe` run still returns 200.
- **`401`/`400`/`403`** on `customer-air-quality-api` for missing, invalid or over-quota keys.

Required changes (for the implementation handoff, not made here):
- **Native**:
  - Give air quality its own backoff keys (`aq.backoff.until`, `aq.backoff.failures`) and its own `cachedFetch` path. Today `recordFailure()` writes the shared `backoff.until`, so an air-quality 429 would block forecast refreshes for 1–60 min **[Repo]**.
  - Decode air-quality arrays as `[Double?]` and never default to 0.
  - On failure or all-null, the Atmospheric Profile's air-quality modifier resolves to `.unknown`. The Dial then renders forecast-only optics, with no haze and no dust, rather than guessing.
- **Web**:
  - Use a separate `aqBackoffUntilMs`.
  - Keep a single sequential `enqueue` queue (free-tier concurrency is per IP), but let air-quality jobs be **dropped** rather than delay forecast: enqueue forecast first, then air quality only if the queue is idle.
  - `parseSnapshot`'s `?? 0` defaults must not be reused for air quality.
- **Staleness**: treat air-quality data older than 12 h (global) / 24 h (Europe) past its `fetchedAt` as aging, and fade the haze/dust modifiers to none after ~24 h, mirroring `WeatherSnapshot.freshness` **[Inferred]**.

---

## 4. Open Risks & Follow-Up

1. **WMO 97 drift**: monitor the docs/source mismatch. Ship `97 → .storm` now, plus golden vectors for 95/96/97/99 in `web/fixtures/clockcore-golden.json`.
2. **Native archive weight**: the 367-day archive at ~21 weighted calls/fetch (~3 weighted/day amortized weekly per place) is fine on the free tier. It should be re-checked against the commercial monthly allowance sizing in `spec/SPEC.md` §10, and it would favor moving native to ≤14-day windows like Web Dial.
3. **CAMS East Asia over-prediction**: validate the haze-tier thresholds against CNEMC station data for a few Beijing/Shanghai winter episodes during prototype review before locking "heavy" visuals.
4. **Sand-dust visibility classes**: if exact GB/T 20480—2025 class limits are needed for `zh-Hans` copy, obtain the full standard text (the SAMR online preview was not machine-readable in this session).
