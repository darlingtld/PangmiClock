# Weather API Provider Comparison for Zero-Backend iOS/iPadOS

- **Ticket**: [`001-weather-api-provider-comparison.md`](../wayfinder/tickets/001-weather-api-provider-comparison.md)
- **Date**: 2026-12-25
- **Scope**: Zero-backend weather API evaluation for an App Store flagship analog clock (iPhone, iPad, StandBy, Home Screen WidgetKit) targeting global and mainland China locations with English, Simplified Chinese, and Traditional Chinese localization.
- **Candidates Evaluated**:
  1. **Apple WeatherKit** (native Swift SDK; iOS 16+ / iPadOS 16+)
  2. **Open-Meteo** (Free Non-Commercial & Commercial Customer API)
  3. **QWeather / 和风天气** (Pay-as-you-go & Premium REST API)
  4. **OpenWeatherMap** (One Call API v4.0 & Fixed Monthly Subscriptions)

---

## Executive Recommendation

**Primary provider for v1: Apple WeatherKit (Native Swift SDK)** — paired with a clean provider-abstraction protocol (`WeatherDataProvider`) for offline resilience and future contingency.

Why WeatherKit wins decisively under the **zero-backend constraint**:
1. **Only true zero-secret client authentication**: Native `WeatherKit.WeatherService` authenticates via signed App ID entitlements and Apple OS-managed credentials — zero API keys or private signing keys ever touch the IPA binary. Every commercial REST alternative (Open-Meteo Commercial, QWeather, OpenWeatherMap) requires embedding a billable API key or private signing key in the client binary if no backend proxy exists, exposing the developer to credential extraction, quota theft, and (for pay-as-you-go plans like QWeather and OpenWeatherMap One Call) uncapped billing abuse.
2. **Best-in-class horological meteorological model**: Only provider exposing a native **`pressureTrend`** enum (`.rising`, `.falling`, `.steady`) alongside sea-level barometric pressure for an analog barometer Complication Hand, plus 34 strongly typed `WeatherCondition` cases with built-in SF Symbol names and Apple-localized descriptions, UV Index with exposure categories, 10-day (~240-hour) hourly forecasts for Time-Scrubbing, and Foundation `Measurement` units.
3. **Most predictable commercial economics at scale for single-request multi-dataset fetches**: 500,000 calls/month included in the Apple Developer Program membership, then a flat **$50 per 1M calls** ($49.99/1M up to $9,999.99/200M) with no per-key concurrency queue cliff (unlike Open-Meteo's 2-concurrent-processing / 256-queued per-key ceiling).
4. **Global + mainland China viability**: Apple Weather operates globally and in mainland China (leveraging CMA Public Meteorological Service Centre and QWeather for China mainland severe alerts/AQI), though **next-hour minute precipitation is unavailable in mainland China** and **two critical legal/compliance items must be designed in from day one**:
   - **App Store Review Guideline 5.2.5** strictly enforces visible Apple Weather mark + legal attribution link (`WeatherService.shared.attribution`).
   - **ADPLA Attachment 8 §1.2 & §2.2**: Monetization must be framed as a Value-Added Product (horological timepiece, offline astronomy, lunisolar calendar, dial craft — not selling raw Apple Weather data pass-through), and the app's EULA must include Apple's mandatory real-time weather guidance disclaimer.
   - **China mainland App Store distribution**: Independent of weather provider, MIIT ICP Filing requirements enforced via App Store Connect apply to applicable networked apps distributed on the China mainland storefront.

**Key contingency note**: If the app were ever shipped **100% free with optional tip jar only** (no paid upfront price, no subscription, no ads), Open-Meteo's Free API qualifies as non-commercial under its Terms and requires no API key — but carries shared-IP rate limits (10,000 calls/day per IP), no SLA, EU/US-only servers (higher mainland China latency), no native pressure trend, and no China mesoscale radar. For a commercial flagship App Store app with zero backend, WeatherKit Swift SDK is the only architecturally sound choice.

---

## Side-by-Side Comparison Matrix

| Dimension | Apple WeatherKit (Swift SDK) | Open-Meteo (Customer Commercial) | QWeather / 和风天气 (v1 API) | OpenWeatherMap (One Call v4.0 / Fixed) |
| :--- | :--- | :--- | :--- | :--- |
| **Zero-Backend Client Auth Security** | **Strong (No Secrets)** — Signed App ID entitlement + OS-managed auth; zero keys in binary | **Weak** — Static `apikey` / `x-api-key` embedded in IPA (extractable) | **Weak** — API key or Ed25519 signing private key in IPA; `X-QW-iOS-Bundle-Id` header is spoofable | **Weak** — Static `appid` embedded in IPA (extractable) |
| **Condition Granularity** | **34** `WeatherCondition` cases + localized text + `symbolName` | **29** WMO WW numeric codes (client must localize text) | **54** `condition.code` values + localized `text` (30+ languages) | **55** `weather.id` codes + localized `description` |
| **Temperature & Feels-Like** | `temperature`, `apparentTemperature`, `dewPoint` | `temperature_2m`, `apparent_temperature`, `dew_point_2m` | `temperature`, `feelsLike`, `dewPoint` | `temp`, `feels_like`, `dew_point` |
| **Precipitation Prob & Intensity** | Current: `precipitationIntensity`; Hourly: `precipitationChance`, `precipitationAmount`, `snowfallAmount`, `precipitation` type | Current/Hourly: `precipitation`, `rain`, `showers`, `snowfall`; Hourly: `precipitation_probability` (ensemble-derived) | Current: `amount`, `intensity`, `type`; Hourly adds `probability` | Current/Hourly: `rain.1h`, `snow.1h` (mm/h); Hourly/15m/Daily: `pop` (0–1) |
| **Barometric Pressure & Trend** | Sea-level `pressure` (mbar/hPa) + **native `pressureTrend`** (`.rising`/`.falling`/`.steady`) | `pressure_msl` + `surface_pressure` (hPa); **no native trend** (derive via `past_hours=3`) | Sea-level `pressure` (hPa); **no native trend** (client-derived) | Sea-level `pressure` (hPa); **no native trend** (client-derived) |
| **Wind & UV Index** | `wind` (`speed`, `direction`, `compassDirection`, `gust`); `uvIndex` (`value`, `category`) | `wind_speed_10m`, `wind_direction_10m`, `wind_gusts_10m`; `uv_index`, `uv_index_clear_sky` | `wind` (`speed`, `direction.degree/compass`, `scale`), `windGust`; `uvIndex` | `wind_speed`, `wind_deg`, `wind_gust`; `uvi` |
| **Hourly Forecast Horizon** | Default `.hourly`: 25h; `.hourly(startDate:endDate:)`: **up to 10 days (~240h)** + historical back to Aug 1, 2021 | Default 7d (168h); up to **16 days (384h)** | 1 to **240 hours** (default 24h) | **48 hours** ahead (paginated at max 20 records/call) |
| **Minute-by-Minute Precip** | Next 60 min (`MinuteWeather`), **AU/IE/JP/UK/US only** (not China) | 15-min (`minutely_15`) native in NA/parts of EU, interpolated elsewhere; no 1-min radar | 5-min step for next 2h at 1 km grid — **China only** | 1-min step next 60m (`/timeline/1min`) + 15-min next 48h (`/timeline/15min`) |
| **Free Commercial Quota** | **500,000 calls/month** included in ADP ($99/yr); shared across Team ID | **0** (Free API is strictly non-commercial; tip jar allowed, paid/sub/ads forbidden) | **50,000 requests/month** (pay-as-you-go free tier) | One Call: **1,000 calls/day** (~30k/mo); Basic Free: 1M/mo (no hourly, 3h only) |
| **Commercial Pricing @ 1M / 10M calls/mo** | **1M: $49.99/mo** (replaces 500k base)<br>**10M: $499.99/mo** ($50/1M flat) | **1M: ~$29/mo** (Standard)<br>**5M: ~$99/mo** (Pro)<br>*(weighted calls; $V>10$ multiplies cost)* | **1M: ¥665 (~$92/mo)**<br>**10M: ¥4,415 (~$613/mo)**<br>*(Current+Hourly = 2 calls/fetch; Savings Plans 40–70% off)* | One Call: **1M = ~$1,455/mo** ($0.0015/call)<br>Fixed Developer (with hourly): **$180/mo** (100M/mo) |
| **Rate Limit / Concurrency** | Monthly quota cap; no documented QPS limit (transient 502s reported under burst) | Customer API: **2 concurrent processing** (Standard / 5M Pro), max **256 queued** per API key → HTTP 429 | Pay-as-you-go: **3,000 QPM** (50 req/s), 5,000 max conn; Premium: 50,000+ QPM | Fixed Startup: 600/min; Developer: 3,000/min; One Call: daily cap (default 2,000, configurable) |
| **Attribution & License** | Apple Weather mark + `legalPageURL` (App Review **5.2.5**); ADPLA **Attachment 8** (Value-Added Product rule + EULA warning) | **CC BY 4.0** — visible link next to data (`Weather data by Open-Meteo.com`) + license link | Visible `QWeather` + verbatim `metadata.attributions` on displaying views; Chinese law compliance | **ODbL** — visible `Weather data © OpenWeather` + license notice (Enterprise removes attribution) |
| **Mainland China Performance & Data** | Apple Weather operates in mainland China (CMA/QWeather data sources); no minute precip; test live latency on CN carriers | EU & North America servers only; `best_match` uses global models in China; CMA GRAPES open-data ingestion flagged overloaded | **Best in China**: domestic data centers/CDN, 1 km grid, 2h China precip radar; Alipay/bank transfer billing (CNY) | Global model (OWHL™); overseas API endpoints; no China-specific domestic CDN documented |

---

## 1. Meteorological Fields Exposed

### 1.1 Apple WeatherKit (Swift SDK)

WeatherKit exposes strongly typed Foundation `Measurement` structs via `WeatherService.shared.weather(for:including:)` ([WeatherService](https://developer.apple.com/documentation/weatherkit/weatherservice), [WeatherQuery](https://developer.apple.com/documentation/weatherkit/weatherquery)):

- **Condition Granularity**: `WeatherCondition` enum defines **34 discrete cases** across 7 categories ([WeatherCondition](https://developer.apple.com/documentation/weatherkit/weathercondition)):
  - *Visibility (9)*: `blowingDust`, `clear`, `cloudy`, `foggy`, `haze`, `mostlyClear`, `mostlyCloudy`, `partlyCloudy`, `smoky`
  - *Wind (2)*: `breezy`, `windy`
  - *Precipitation (8)*: `drizzle`, `heavyRain`, `isolatedThunderstorms`, `rain`, `sunShowers`, `scatteredThunderstorms`, `strongStorms`, `thunderstorms`
  - *Hazardous (3)*: `frigid`, `hail`, `hot`
  - *Winter precipitation (5)*: `flurries`, `sleet`, `snow`, `sunFlurries`, `wintryMix`
  - *Hazardous winter (5)*: `blizzard`, `blowingSnow`, `freezingDrizzle`, `freezingRain`, `heavySnow`
  - *Tropical hazard (2)*: `hurricane`, `tropicalStorm`
  - Includes localized `description`, `accessibilityDescription`, and `symbolName` (day/night-aware SF Symbol string).
- **`CurrentWeather`** ([CurrentWeather](https://developer.apple.com/documentation/weatherkit/currentweather)):
  - Temperature: `temperature`, `apparentTemperature` (feels-like), `dewPoint`, `humidity` (`Double`, 0–1)
  - Pressure: `pressure` (`Measurement<UnitPressure>`, sea-level millibars/hPa) and **`pressureTrend: PressureTrend`** (`.rising`, `.falling`, `.steady` with localized `description` and `accessibilityDescription`) ([PressureTrend](https://developer.apple.com/documentation/weatherkit/pressuretrend))
  - Wind: `wind: Wind` containing `speed`, `direction` (`Measurement<UnitAngle>`), `compassDirection` (`Wind.CompassDirection`), and optional `gust` ([Wind](https://developer.apple.com/documentation/weatherkit/wind))
  - UV & Sky: `uvIndex: UVIndex` (`value: Int`, `category: UVIndex.ExposureCategory`) ([UVIndex](https://developer.apple.com/documentation/weatherkit/uvindex)), `cloudCover`, `cloudCoverByAltitude` (low/mid/high, iOS 18+), `visibility`, `isDaylight`
  - Precipitation: `precipitationIntensity: Measurement<UnitSpeed>` (note: `CurrentWeather` does not include `precipitationChance`; pull current-hour probability from `hourlyForecast[0].precipitationChance`)
  - Validity: `metadata: WeatherMetadata` (`date`, `expirationDate`, `location`) ([WeatherMetadata](https://developer.apple.com/documentation/weatherkit/weathermetadata))
- **`HourWeather` & Hourly Horizon** ([HourWeather](https://developer.apple.com/documentation/weatherkit/hourweather), [hourly(startDate:endDate:)](https://developer.apple.com/documentation/weatherkit/weatherquery/hourly(startdate:enddate:))):
  - Default `.hourly` query returns **25 contiguous hours** starting at the current hour.
  - `.hourly(startDate:endDate:)` returns up to **10 days (~240 hours)** forward per request, plus historical hourly data back to **August 1, 2021**.
  - Fields per hour: `temperature`, `apparentTemperature`, `dewPoint`, `humidity`, `pressure`, **`pressureTrend`**, `wind`, `uvIndex`, `cloudCover`, `cloudCoverByAltitude`, `visibility`, `isDaylight`, `condition`, `symbolName`, `precipitation` (type), `precipitationChance` (`0–1`), `precipitationAmount` (`Measurement<UnitLength>`), `snowfallAmount`.
- **`DayWeather`** ([DayWeather](https://developer.apple.com/documentation/weatherkit/dayweather)):
  - Default `.daily` returns **10 contiguous days** including `highTemperature`, `lowTemperature`, `highTemperatureTime`, `lowTemperatureTime`, `precipitationChance`, `precipitationAmount`, `rainfallAmount`, `snowfallAmount`, `precipitationAmountByType`, `daytimeForecast` (7AM–7PM), `overnightForecast` (7PM–7AM), `restOfDayForecast`, `wind`, `highWindSpeed`, `uvIndex`, `sun`, `moon`.
- **`MinuteWeather`** ([MinuteWeather](https://developer.apple.com/documentation/weatherkit/minuteweather), [WeatherAvailability](https://developer.apple.com/documentation/weatherkit/weatheravailability)):
  - Next-hour minute-by-minute `precipitation` (type), `precipitationChance`, and `precipitationIntensity`.
  - **Regional restriction**: Available only in **Australia, Ireland, Japan, the United Kingdom, and the United States** ([Apple Support 105038](https://support.apple.com/en-us/105038)). Unavailable in mainland China; check `WeatherAvailability.minuteAvailability` before rendering a next-hour rain Complication Hand.

### 1.2 Open-Meteo (`/v1/forecast`)

Open-Meteo returns customizable JSON arrays stitched from 30+ national meteorological NWP models ([Open-Meteo Docs](https://open-meteo.com/en/docs)):

- **Condition Granularity**: `weather_code` returns **29 WMO Weather Interpretation (WW) numeric codes** (`0, 1, 2, 3, 45, 48, 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 71, 73, 75, 77, 80, 81, 82, 85, 86, 95, 96, 97, 99`). No localized text strings are returned; the client must maintain English, Simplified Chinese, and Traditional Chinese code-to-string and icon tables. Codes `96`/`99` (hail) are only emitted by models with explicit hail forecasts (e.g., DWD ICON, UKMO).
- **Current & Hourly Fields**: Every hourly variable can also be requested under `current=` (derived from 15-minute model output): `temperature_2m`, `apparent_temperature` (incorporating wind chill, humidity, and solar radiation), `relative_humidity_2m`, `dew_point_2m`, `precipitation`, `rain`, `showers`, `snowfall`, `precipitation_probability` (hourly; derived from 0.25° / ~27 km 30-member ensemble models for $>0.1\text{ mm}$), `pressure_msl`, `surface_pressure`, `wind_speed_10m`, `wind_direction_10m`, `wind_gusts_10m`, `cloud_cover` (total/low/mid/high), `visibility`, `uv_index`, `uv_index_clear_sky`, `is_day`.
- **Barometric Pressure Trend**: **Not natively provided.** Client must request `past_hours=3` with `pressure_msl` and compute a 3-hour tendency ($\Delta P$) locally.
- **Hourly Forecast Horizon**: Default **7 days (168 hours)**; configurable up to **16 days (384 hours)** via `forecast_days=16` or exact `forecast_hours`.
- **Sub-Hourly / Minute Precipitation**: No 1-minute radar nowcast. Offers `minutely_15` (15-minute intervals) natively only for North America (NOAA RRFS) and parts of Europe (DWD ICON-D2 / Météo-France AROME); all other regions including mainland China are linearly interpolated from hourly model output.
- **Mainland China Model Caveat**: Under `best_match`, mainland China falls into *"Everywhere else: Global models only"* (DWD ICON, NOAA GFS, ECMWF IFS). Open-Meteo's dedicated CMA GFS GRAPES endpoint (`models=cma_grapes_global`, 15 km, 3-hourly native) carries an official status banner stating CMA's open-data services have been heavily overloaded, making reliable downloads nearly impossible ([Open-Meteo CMA API](https://open-meteo.com/en/docs/cma-api)).

### 1.3 QWeather / 和风天气 (Weather API v1)

QWeather v1 coordinate-based endpoints deliver 1 km grid data globally with minute-level observation updates ([QWeather Weather API](https://dev.qweather.com/en/docs/api/weather/)):

- **Condition Granularity**: **54 discrete `condition.code` values** (`100–104`, `300–318`, `399`, `400–410`, `499`, `500–504`, `507–515`, `900`, `901`, `999`) with localized `condition.text` in 30+ languages (including Simplified Chinese, Traditional Chinese, English) and an open-source SVG icon catalog ([QWeather Conditions](https://dev.qweather.com/en/docs/api/weather/weather-conditions/)).
- **Current Weather** (`GET /weather/v1/current/{lat}/{lon}`, [Current Weather Docs](https://dev.qweather.com/en/docs/api/weather/weather-current/)): `condition` (`text`, `code`), `temperature`, `feelsLike`, `humidity` (`0–1`), `dewPoint`, `wind` (`direction.degree`, `direction.compass`, `speed`, Beaufort `scale`), `windGust`, `precipitation` (`amount`, `intensity` mm/h, `type`), `pressure` (sea-level hPa), `visibility`, `cloudCover`, `uvIndex`. **No `pressureTrend`** and no `precipitation.probability` on current.
- **Hourly Forecast** (`GET /weather/v1/hourly/{lat}/{lon}`, [Hourly Forecast Docs](https://dev.qweather.com/en/docs/api/weather/weather-hourly-forecast/)): 1 to **240 hours** (`hours` query param, default 24). Includes all Current fields **plus** `precipitation.probability` (`0–1`). **No native `pressureTrend`** (client must compute from consecutive hours or cached observations).
- **Minute-by-Minute Precipitation** ([QWeather Minutely Docs](https://dev.qweather.com/en/docs/api/minutely/)): 5-minute intervals for the next **2 hours** at 1 km resolution — **mainland China only**.
- **Separate Endpoints**: Current, Hourly, Daily (up to 30 days), Minutely, and Alerts are **separate HTTP requests**, multiplying billable call counts per refresh cycle.

### 1.4 OpenWeatherMap (One Call API v4.0)

OpenWeatherMap recommends **One Call API v4.0** for all new integrations (One Call v3.0 is slated for deprecation; [One Call v4.0 Docs](https://openweathermap.org/api/one-call-4)):

- **Condition Granularity**: **55 `weather.id` codes** across groups `2xx`–`8xx` with `main`, localized `description`, and icon ID ([Weather Conditions](https://openweathermap.org/weather-conditions)).
- **Fields**: `temp`, `feels_like`, `pressure` (sea-level hPa — **no native `pressureTrend`**), `humidity`, `dew_point`, `uvi`, `clouds`, `visibility` (capped at 10 km), `wind_speed`, `wind_deg`, `wind_gust`, `rain.1h` / `snow.1h` (mm/h where available), `pop` (0–1 probability on 15-min, hourly, and daily timelines).
- **Hourly Horizon & Pagination Trap**: `/data/4.0/onecall/timeline/1h` covers **48 hours ahead** (plus 47+ years history), **capped at 20 records per HTTP response**. Fetching 48 hours requires **3 paginated API calls** (each `next` page counts as a separate billable API call).
- **Minute-by-Minute & 15-Minutely**: Separate `/timeline/1min` endpoint (up to 60 records = next 60 min precipitation) and `/timeline/15min` endpoint (up to 50 records per call = 12.5h/call across 48h).

---

## 2. Pricing, Free Quotas, and App Store Scale Math

### 2.1 Published Tier Schedules (Primary Sources)

#### Apple WeatherKit ([developer.apple.com/weatherkit](https://developer.apple.com/weatherkit/) & [ADPLA Attachment 9](https://developer.apple.com/support/terms/apple-developer-program-license-agreement))
- **Base allowance**: **500,000 API calls/month** included with the $99/year Apple Developer Program membership. Quota is shared across the entire **Developer Team ID** (all apps, development, TestFlight, and production; unused calls do not roll over).
- **Paid subscriptions** (purchased by Account Holder in the Apple Developer app; **replaces** rather than stacks on top of the 500k base per ADPLA Attachment 9):
  - 1M calls/mo: **$49.99** | 2M: **$99.99** | 5M: **$249.99** | 10M: **$499.99** | 20M: **$999.99** | 50M: **$2,499.99** | 100M: **$4,999.99** | 150M: **$7,499.99** | 200M: **$9,999.99**.
  - Effective unit price across every paid tier is **flat at $0.00005/call ($50.00 per 1M calls)**.
- **Per-call definition nuance**: `WeatherService.shared.weather(for:including:)` bundles multiple `WeatherQuery` datasets (`.current`, `.hourly`, `.daily`, `.minute`, `.alerts`) into a single variadic request (mirroring REST `?dataSets=...`), treating one bundled fetch as 1 API call; however, Apple's public documentation does not publish an explicit contractual formula for per-dataset vs. per-request metering, so billed call increments per query shape **must be verified in Certificates, Identifiers & Profiles usage analytics during TestFlight** before shipping v1.

#### Open-Meteo ([Pricing](https://open-meteo.com/en/pricing), [Terms](https://open-meteo.com/en/terms), [Rate Limiting](https://github.com/open-meteo/open-meteo/blob/main/docs/api-rate-limiting.md), [Commercial Announcement](https://openmeteo.substack.com/p/api-subscriptions-for-commercial))
- **Free API (`api.open-meteo.com`)**: Strictly **non-commercial only** (600/min, 5,000/hr, 10,000/day, ~300k/mo). Open-Meteo Terms explicitly classify apps with **subscriptions, advertisements, or commercial product sales** as commercial use; only free apps with voluntary tip jars/donations qualify as non-commercial.
- **Commercial Plans (`customer-api.open-meteo.com`)**: Live checkout prices are rendered dynamically via Stripe on `open-meteo.com/en/pricing` (announced at **$29/mo for API Standard — 1M weighted calls/mo** and **$99/mo for API Professional — 5M weighted calls/mo**; Enterprise 50M+ custom; Professional 10M+ scales by billing quantity).
- **Weighted Call Formula** ([api-rate-limiting.md](https://github.com/open-meteo/open-meteo/blob/main/docs/api-rate-limiting.md)):
  $$\text{weight per location} = \max\!\left(1,\; \frac{V}{10} \times \max\!\left(1,\; \frac{D}{14}\right)\right)$$
  where $V$ = total requested variables across `current`, `minutely_15`, `hourly`, `daily` multiplied by number of models (**a variable requested in both `current` and `hourly` counts twice**), and $D$ = total days (past + forecast).
  - *Clock impact*: Requesting 10 current vars + 10 hourly vars over 2 days gives $V = 20, D = 2 \implies \mathbf{2.0}$ **weighted calls per HTTP request** (halving effective user capacity unless the app strips `current` and derives current readings from `hourly` / `minutely_15` within $V \le 10$ to stay at $1.0$ call/request).

#### QWeather ([Pricing](https://dev.qweather.com/en/docs/finance/pricing/), [FAQ](https://dev.qweather.com/en/help/))
- **Unit**: 1 successful (`2xx`) HTTP request = 1 billed request. Because Current, Hourly, and Minutely are separate endpoints, a standard refresh (Current + Hourly) = **2 requests/fetch** (3 if adding China Minutely Precip).
- **Monthly Tiered Pay-as-you-go (CNY, VAT-inclusive in China)**:
  - `0–50,000`: **CNY 0**
  - Next `950,000` (to 1M): CNY 0.0007/req → 1M requests = **CNY 665 (~US$92)**
  - Next `4,000,000` (1M–5M): CNY 0.0005/req → 5M requests = **CNY 2,665 (~US$370)**
  - Next `5,000,000` (5M–10M): CNY 0.00035/req → 10M requests = **CNY 4,415 (~US$613)**
  - Next `40,000,000` (10M–50M): CNY 0.00015/req → 50M requests = **CNY 10,415 (~US$1,446)**
  - Next `50,000,000` (50M–100M): CNY 0.00010/req → 100M requests = **CNY 15,415 (~US$2,141)**
  - Annual **Savings Plans** discount pay-as-you-go by 40%–70%. Payment methods: Alipay (all users) or bank transfer (Organization Developers). *(USD equivalents approximate at ~7.2 CNY/USD.)*

#### OpenWeatherMap ([Price](https://openweathermap.org/price), [Full Price](https://openweathermap.org/full-price))
- **One Call v4.0**: **1,000 free calls/day** (~30,000/mo), then **US$0.0015 (£0.0012) per call** ($1,500 per 1M calls). Separate endpoints for Current + Hourly (20h/page) = **2–3 calls/fetch**.
- **Fixed Monthly Plans** (do *not* include One Call or 1-min precip):
  - Startup (**$40/mo**, 10M calls/mo, 600/min): **No hourly forecast** (3-hour forecast only — unsuitable for hourly Complication Hands / Time-Scrubbing).
  - Developer (**$180/mo**, 100M calls/mo, 3,000/min): Includes Current + 4-day Hourly Forecast (2 separate calls/fetch).

### 2.2 App Store Scale Cost Modeling (24/7 StandBy + Home Screen + App)

**Baseline refresh assumptions** (derived in Section 5 below):
- **Disciplined 60-min refresh** (24 fetches/day via shared App Group cache, 30 days) = **720 fetches / active user / month** *(daytime-only 16h usage = 480 fetches/user/mo)*.
- **Aggressive 30-min refresh** (48 fetches/day) = **1,440 fetches / active user / month**.

| Active Users (MAU) | Monthly Fetches (@ 720 / user) | Apple WeatherKit (1 call/fetch) | Open-Meteo Commercial (1.0× opt. / 2.0× rich)* | QWeather Pay-as-you-go (2 calls/fetch: Cur+Hr) | OpenWeatherMap One Call v4 (2 calls/fetch) | OpenWeatherMap Fixed Developer (2 calls/fetch) |
| ---: | ---: | :--- | :--- | :--- | :--- | :--- |
| **500** | 360k | **$0** (within 500k base) | ~$29/mo (1M Std) | ¥469 (~$65) | $1,035/mo | $180/mo |
| **1,000** | 720k | **$49.99/mo** (1M tier) | ~$29/mo / ~$99/mo | ¥885 (~$123) | $2,115/mo | $180/mo |
| **5,000** | 3.6M | **$249.99/mo** (5M tier) | ~$99/mo / ~$198/mo | ¥3,435 (~$477) | $10,755/mo | $180/mo |
| **10,000** | 7.2M | **$499.99/mo** (10M tier) | ~$198/mo / ~$297/mo | ¥5,075 (~$705) | $21,555/mo | $180/mo |
| **50,000** | 36.0M | **$2,499.99/mo** (50M tier) | Enterprise / 40M+ | ¥12,615 (~$1,752) | $107,955/mo | $180/mo *(hits 3k/min if bursty)* |
| **100,000** | 72.0M | **$4,999.99/mo** (100M tier) | Enterprise (50M+) | Contact sales (>100M req) | $215,955/mo | $470/mo (Pro 1B/mo) |

*\*Open-Meteo commercial tiers above 5M scale via Professional (10M) billing quantities; exact current Stripe pricing must be verified at checkout. At 30-min refresh (1,440 fetches/user/mo), double every fetch column — WeatherKit's 500k included tier supports ~347 24/7 users at 30-min refresh vs. ~694 users at 60-min refresh (~1,041 users at 16h/day hourly).*

**Monetization takeaway for `map.md`**: At **720 fetches/user/month**, WeatherKit costs **$0.036/active user/month** (~**$0.43/active user/year**). A **purely free app** with zero monetization hits WeatherKit's 500k ceiling at just ~700–1,000 active users and becomes cash-flow negative. A **paid upfront** app ($4.99–$9.99) funds ~8–16 years of a single user's WeatherKit quota after Apple's 15% Small Business cut (if kept to 1 location and 60-min refreshes), whereas multi-location support or 15–30 min polling strongly favors an **annual subscription** or **paid-upfront + live-weather pro pass** (subject to ADPLA Attachment 8 §1.2 framing below).

---

## 3. Attribution, Legal, and App Store Review Requirements

### 3.1 Apple WeatherKit: App Review & ADPLA Attachment 8

1. **App Store Review Guideline 5.2.5** ([App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)):
   > *"If your app displays Apple Weather data, it should follow the attribution requirements provided in the WeatherKit documentation."*
   - **Mandatory UI elements** ([Get Started with WeatherKit](https://developer.apple.com/weatherkit/), [WeatherAttribution](https://developer.apple.com/documentation/weatherkit/weatherattribution)):
     - Clearly display the **Apple Weather trademark** (`WeatherAttribution.combinedMarkLightURL` / `combinedMarkDarkURL` or `squareMarkURL` fetched from `WeatherService.shared.attribution`).
     - Clearly display a **clickable legal link** to `WeatherAttribution.legalPageURL` (points to `https://developer.apple.com/weatherkit/data-source-attribution/`). Where an interactive Safari view cannot open, display `WeatherAttribution.legalAttributionText`.
   - **Severe Weather Alerts**: Must embed the Apple-provided alert details URL (`detailsURL`), display the **full name of the issuing meteorological agency**, and **never modify, alter, or obscure** alert text.
   - **Design implication for our horological Dial**: Do not hide attribution exclusively in a buried About screen if WeatherKit data is displayed prominently; place a discreet, legible ` Weather` mark + legal link in the weather detail / inspection drawer and footer of views showing WeatherKit data, and confirm widget visibility expectations during App Review.

2. **ADPLA Attachment 8 — Additional Terms for Use of WeatherKit APIs** ([Apple Developer Program License Agreement](https://developer.apple.com/support/terms/apple-developer-program-license-agreement)):
   - **§1.2 Monetization / Value-Added Products (Critical)**:
     > *"You may not charge any fees to end users for access to or use of the Apple Weather Data presented in its original form through Your Application or Corresponding Product; provided, however, You may charge fees to end users for Value-Added Services or Products – i.e., data, products, and/or services, including but not limited to, Your Applications or Corresponding Products, that You develop that are derived from Apple Weather Data, and are transformed so that it is not possible for any end user or other third party to discover, access, reverse engineer, or otherwise ascertain or use Apple Weather Data in the form originally supplied by Apple (whether in whole or in part)."*
     - Also note `developer.apple.com/weatherkit`: *"When displaying value-added services or products, you agree to attribute the source of the data to 'Weather', along with a notice that the data provided by Apple has been modified."*
     - **Architectural consequence**: Never sell a standalone "Unlock WeatherKit Raw Feed" SKU. Frame any paid price or Pro tier around the **horological timepiece, Metal Dial rendering, Time-Scrubbing instrument, offline astronomical ephemeris, Chinese lunisolar calendar, and multi-surface StandBy/WidgetKit craft**.
   - **§1.3 Safety**: App may not be designed or marketed for emergency or life-saving purposes.
   - **§1.5 & §1.6 Caching**: Prohibits bulk downloads, scraping, or secondary derived databases. Permits caching/storing Apple Weather Data **only on a temporary and limited basis solely to improve the performance of the WeatherKit APIs with the app** (align local App Group cache TTL to `WeatherMetadata.expirationDate`, typically 15–60 min, and discard stale raw responses rather than building a historical weather archive).
   - **§2.1 & §5 Territorial Compliance & Indemnification**: Apple makes no warranty that WeatherKit is appropriate or compliant in any particular territory; the developer bears compliance and indemnification responsibility for local laws.
   - **§2.2 Mandatory EULA Disclaimer**: For apps providing real-time weather guidance, the app's EULA **must** include verbatim:
     > `YOUR USE OF THIS REAL TIME WEATHER GUIDANCE APPLICATION OR WEBSITE IS AT YOUR SOLE RISK. WEATHER DATA MAY NOT BE ACCURATE.`

### 3.2 Mainland China Weather Data & App Store Compliance

- **Apple Weather Data Sources in Mainland China** ([Apple Support EN 105038](https://support.apple.com/en-us/105038), [Apple Support ZH-CN 105038](https://support.apple.com/zh-cn/105038)):
  - 10-day / hourly / current forecasts: Provided by **Apple Weather** (with **CMA Public Meteorological Service Centre / 中国气象局公共气象服务中心** listed among official data sources).
  - **Severe Weather Alerts & Air Quality in mainland China**: Provided by **QWeather (和风天气)**.
  - **Next-hour minute-by-minute precipitation**: **Not available in mainland China** (limited to AU, IE, JP, UK, US).
  - *Verification gap*: Apple's developer-facing WeatherKit data-source page (`developer.apple.com/weatherkit/data-source-attribution/`) lists NOAA, ECCC, DWD, Met Office/ECMWF, JMA, and Météo-France without listing CMA/QWeather explicitly. Developers must test live `WeatherService` responses, `WeatherAvailability`, and `WeatherAttribution` on mainland China carrier networks during TestFlight.
- **China Mainland App Store MIIT ICP Filing** ([App Store Connect Help — Compliance Information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-and-compliance-information)):
  - China's Ministry of Industry and Information Technology (MIIT) requires applicable networked apps distributed on the **China mainland App Store** to submit a valid **ICP Filing Number** matching the app's Simplified Chinese metadata. This regulatory gate applies regardless of weather API provider if the app is listed on the mainland China storefront.

### 3.3 Non-Apple API Legal & Attribution Terms

- **Open-Meteo** ([Licence](https://open-meteo.com/en/licence), [Terms](https://open-meteo.com/en/terms)): All API data is licensed under **CC BY 4.0**. Requires a visible link next to displayed data (e.g., `Weather data by Open-Meteo.com` → `https://open-meteo.com/`), a link to the CC BY 4.0 license, and disclosure of modifications. Free tier strictly forbids commercial monetization (except voluntary tip jars). Governed by Swiss law.
- **QWeather** ([Attribution](https://dev.qweather.com/en/docs/terms/attribution/), [Usage Restriction](https://dev.qweather.com/en/docs/terms/restriction/)): Must clearly display `QWeather` **and** every unmodified entry in `metadata.attributions` on the view showing the data. All products using QWeather must comply with **Chinese laws and regulations** (account suspension on violation). GeoAPI data cannot be bulk-cached or indexed.
- **OpenWeatherMap** ([Guide — Licensing](https://openweathermap.org/guide)): All self-service plans (Free, One Call, Startup–Expert) are licensed under the **Open Database License (ODbL)**. Commercial use is allowed, and displaying weather in an app UI ("Produced Work") does not require open-sourcing app code, but visible attribution (`Weather data © OpenWeather`) + license notice is mandatory; creating public derivative databases triggers ODbL share-alike obligations. Removing attribution requires OpenWeather Enterprise.

---

## 4. Zero-Backend Client Authentication Security

Under the project's **zero custom backend server** standing constraint, client-to-API authentication separates Apple WeatherKit from every third-party REST provider:

| Provider | Auth Mechanism Without a Backend | Credential Exposure Risk | Abuse Blast Radius |
| :--- | :--- | :--- | :--- |
| **Apple WeatherKit (Swift SDK)** | Signed App ID capability (`WeatherKit`) + provisioning profile + OS-managed authentication ([Configure WeatherKit](https://developer.apple.com/help/account/services/weatherkit/)) | **None** — Zero API keys, zero `.p8` private keys, zero secrets in the IPA binary | Requests are cryptographically bound to Apple-signed app builds; cannot be replayed by scrapers using a stolen header |
| **Apple WeatherKit (REST API)** | ES256 JWT signed with `.p8` private key ([WeatherKit REST Auth](https://developer.apple.com/documentation/WeatherKitRESTAPI/request-authentication-for-weatherkit-rest-api)) | **Prohibited on client** — Apple explicitly states: *"Never distribute your private key. If you need to create tokens for apps or websites, create an authenticated service..."* | Full team WeatherKit quota hijacking *(Do NOT use REST API from iOS; use Swift SDK)* |
| **Open-Meteo (Commercial)** | Static `apikey` query param or `x-api-key` header on `customer-api.open-meteo.com` ([api-rate-limiting.md](https://github.com/open-meteo/open-meteo/blob/main/docs/api-rate-limiting.md)) | **High** — Static secret must be bundled in IPA; trivially extracted via binary strings, Frida, or TLS proxy | Quota exhaustion (`403 Over Quota`) + concurrency queue DoS (256 pending limit), breaking weather for all users until app update rotates key |
| **QWeather** | Static API key OR Ed25519 JWT signed with private key ([Authentication](https://dev.qweather.com/en/docs/configuration/authentication/), [Security Guidelines](https://dev.qweather.com/en/docs/best-practices/security-guidelines/)) | **High** — Without an auth/proxy server, the API key or Ed25519 private key lives in the IPA. QWeather's own Security Guidelines advise an auth/proxy server. iOS App Restriction only checks a plaintext header (`X-QW-iOS-Bundle-Id`), which an attacker spoofs trivially | **Severe financial risk**: Pay-as-you-go billing has no automatic zero-overage wall; extracted credential can run up unbounded CNY charges |
| **OpenWeatherMap** | Static `appid` query parameter ([Guide](https://openweathermap.org/guide)) | **High** — Static secret bundled in IPA | On One Call v4.0: **Direct financial risk** ($0.0015/call up to daily account cap) + denial of service once daily cap trips |

**Conclusion**: Any non-WeatherKit commercial provider requires introducing at least a lightweight serverless token/proxy backend (e.g., Cloudflare Worker + Apple App Attest) to avoid shipping extractable billable credentials — directly violating the project's zero-backend constraint.

---

## 5. Rate Limits & WidgetKit Background Timeline Refresh Compatibility

### 5.1 Apple WidgetKit Refresh Mechanics ([Keeping a Widget Up to Date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date))

- **Daily Home Screen Budget**: Typically **40 to 70 reloads per 24 hours** per active widget instance for frequently viewed widgets (~15–60 min intervals, dynamically adjusted by iOS visibility heuristics).
- **Budget Exemptions**:
  - **StandBy**: *"In StandBy, the system refreshes your widget's display at a system-defined rate that doesn't count against its budget."*
  - **Foreground App**: Reloads while the containing app is active do not count against the widget budget.
  - **Location Services**: Significant location changes can trigger system widget reloads.
- **Timeline Entry Spacing**: Minimum ~5 minutes between entries; Apple explicitly advises generating timelines covering as many future predictable points as possible so WidgetKit renders future states **without invoking the network on every visual update**.
- **Thundering-Herd Warning**: Apple warns that scheduling `TimelineReloadPolicy.after(_:)` on synchronized wall-clock timestamps (e.g., `:00` top of the hour) causes simultaneous request spikes across all installed devices.

### 5.2 Provider Rate Limits vs. WidgetKit Behavior

| Provider | Rate Limit / Concurrency Behavior | WidgetKit Compatibility Verdict |
| :--- | :--- | :--- |
| **Apple WeatherKit** | No published per-second/per-minute limit; hard monthly quota cap per Developer Team ID. Responses include `WeatherMetadata.expirationDate`. (Developers report occasional latency spikes / 502s during burst traffic, so exponential backoff + cached fallback is mandatory.) | **High** — Designed natively for iOS/WidgetKit; use jittered 45–60 min reload policies and pre-populate hourly timeline entries from `HourWeather`. |
| **Open-Meteo (Customer API)** | **2 HTTP requests processing simultaneously** on API Standard (1M) & Professional (5M) (+2 per 10M tier); **max 256 pending/queued requests per API key** before returning `HTTP 429 Too Many Requests` with no `Retry-After` ([api-rate-limiting.md](https://github.com/open-meteo/open-meteo/blob/main/docs/api-rate-limiting.md)). | **Poor at scale without jitter/backend** — A fleet of 10k+ WidgetKit devices waking near `:00` on a shared API key can easily exceed 256 concurrent requests and trigger 429 storms. |
| **QWeather** | Pay-as-you-go: **3,000 QPM** (50 req/s), 5,000 max connections; Premium: 50,000+ QPM ([Performance](https://dev.qweather.com/en/docs/features/performance/)). Non-`2xx` floods risk account suspension ([Usage Restriction](https://dev.qweather.com/en/docs/terms/restriction/)). | **Moderate** — 50 req/s handles ~3k–10k users if well-jittered, but requires 2× calls/fetch (Current + Hourly) and strict error-rate discipline to avoid suspension. |
| **OpenWeatherMap** | Fixed Developer ($180/mo): **3,000 calls/min** (50 req/s); Startup: 600 calls/min; One Call v4.0 enforces account daily cap (default 2,000/day). | **Moderate** — Adequate QPM on Developer+, but expensive on One Call v4.0 and lacks `pressureTrend`. |

### 5.3 Recommended Zero-Backend Refresh Architecture (for Ticket 009 & Ticket 010)

To minimize API quota burn while keeping the Dial's Complication Hands crisp across foreground app, StandBy, and Home Screen widgets:

1. **Single Bundled WeatherKit Query**: Call `WeatherService.shared.weather(for: location, including: .current, .hourly, .daily, .alerts)` (adding `.minute` only when `WeatherAvailability.minuteAvailability == .available`, skipping it automatically in mainland China).
2. **Pre-Populate Multi-Hour WidgetKit Timelines**: From a single fetch returning `currentWeather` + 25 `HourWeather` entries, emit **6–12 `TimelineEntry` snapshots** spaced every 30–60 minutes (interpolating or stepping temperature, condition, precipitation chance, pressure, and `pressureTrend` from `HourWeather`), and set `TimelineReloadPolicy.after(nextRefreshDate)` to **45–60 minutes + per-device deterministic jitter (0–10 min)** to eliminate top-of-hour thundering herds.
3. **App Group Shared Ephemeral Cache**: Store the latest serialized weather snapshot + `WeatherMetadata.expirationDate` + location coordinate (rounded/thresholded by e.g. 1–2 km movement) in an App Group shared container so the main app, StandBy widget, and Home Screen widgets **deduplicate fetches** within the same freshness window (e.g., 30–45 min), strictly adhering to ADPLA Attachment 8 §1.6 (temporary performance caching only; no archival database).
4. **Realistic Per-User Quota Budget**:
   - **Target design point**: **~480–720 calls / active user / month** (60-min cadence; ~16h daytime active to 24h bedside StandBy).
   - **Upper bound (30-min cadence)**: **~1,440 calls / active user / month**.
   - **Offline resilience**: Because each fetch already includes 25+ hours of `HourWeather` (or up to 240h when explicitly requested for multi-day Time-Scrubbing), the Dial and its Complication Hands continue advancing seamlessly offline for up to 24+ hours if a refresh fails, showing a subtle stale-data indicator after the cached forecast horizon expires.

---

## Primary Sources Cited

1. Apple Developer — *Get Started with WeatherKit* (Pricing, Quotas, Attribution): https://developer.apple.com/weatherkit/
2. Apple Developer — *WeatherKit - Data Sources*: https://developer.apple.com/weatherkit/data-source-attribution/
3. Apple Developer Documentation — *WeatherKit Framework* (`CurrentWeather`, `WeatherCondition`, `PressureTrend`, `HourWeather`, `DayWeather`, `MinuteWeather`, `Wind`, `UVIndex`, `WeatherService`, `WeatherQuery`, `WeatherAvailability`, `WeatherAttribution`, `WeatherMetadata`): https://developer.apple.com/documentation/weatherkit
4. Apple Developer Documentation — *Request authentication for WeatherKit REST API*: https://developer.apple.com/documentation/WeatherKitRESTAPI/request-authentication-for-weatherkit-rest-api
5. Apple Developer Help — *Enable WeatherKit for an App ID*: https://developer.apple.com/help/account/services/weatherkit/
6. Apple Developer — *Apple Developer Program License Agreement* (Section 3.3.8(B), Attachment 8: WeatherKit APIs, Attachment 9: Developer App Subscriptions): https://developer.apple.com/support/terms/apple-developer-program-license-agreement/
7. Apple Developer — *App Review Guidelines* (Section 5.2.5): https://developer.apple.com/app-store/review/guidelines/
8. Apple Developer — *WWDC22 Session 10003: Meet WeatherKit*: https://developer.apple.com/videos/play/wwdc2022/10003/
9. Apple Support — *Feature availability and data sources in the Weather app* (EN & ZH-CN): https://support.apple.com/en-us/105038 and https://support.apple.com/zh-cn/105038
10. Apple Developer Documentation — *WidgetKit: Keeping a widget up to date*: https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date
11. Apple Developer Help — *App Store Connect: App and compliance information* (China mainland MIIT ICP Filing): https://developer.apple.com/help/app-store-connect/reference/app-information/app-and-compliance-information/
12. Open-Meteo — *Weather Forecast API Documentation*: https://open-meteo.com/en/docs
13. Open-Meteo — *CMA Forecast API*: https://open-meteo.com/en/docs/cma-api
14. Open-Meteo — *Pricing*, *Terms & Privacy*, and *Licence*: https://open-meteo.com/en/pricing, https://open-meteo.com/en/terms, https://open-meteo.com/en/licence
15. Open-Meteo GitHub — *API Rate Limiting & Weighted Call Formula*: https://github.com/open-meteo/open-meteo/blob/main/docs/api-rate-limiting.md
16. Open-Meteo Substack — *API Subscriptions for Commercial Use*: https://openmeteo.substack.com/p/api-subscriptions-for-commercial
17. QWeather Developers — *Weather API (Current, Hourly, Conditions, Minutely)*: https://dev.qweather.com/en/docs/api/weather/, https://dev.qweather.com/en/docs/api/weather/weather-current/, https://dev.qweather.com/en/docs/api/weather/weather-hourly-forecast/, https://dev.qweather.com/en/docs/api/weather/weather-conditions/, https://dev.qweather.com/en/docs/api/minutely/
18. QWeather Developers — *Pricing*, *Authentication*, *Security Guidelines*, *Attribution*, *Usage Restriction*, *Performance*, *Global Deployment*, *FAQ*: https://dev.qweather.com/en/docs/finance/pricing/, https://dev.qweather.com/en/docs/configuration/authentication/, https://dev.qweather.com/en/docs/best-practices/security-guidelines/, https://dev.qweather.com/en/docs/terms/attribution/, https://dev.qweather.com/en/docs/terms/restriction/, https://dev.qweather.com/en/docs/features/performance/, https://dev.qweather.com/en/docs/features/global-deployment/, https://dev.qweather.com/en/help/
19. OpenWeatherMap — *One Call API v4.0*, *Pricing*, *Detailed Self-Service Pricing*, *API Guide (ODbL Licensing)*, *Weather Conditions*: https://openweathermap.org/api/one-call-4, https://openweathermap.org/price, https://openweathermap.org/full-price, https://openweathermap.org/guide, https://openweathermap.org/weather-conditions
