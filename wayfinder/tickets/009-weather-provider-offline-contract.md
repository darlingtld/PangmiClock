---
id: "009"
title: "Weather API provider selection and offline/freshness contract"
parent: map-001
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "001"
---

## Question

Given [Weather API provider comparison for zero-backend iOS/iPadOS](./001-weather-api-provider-comparison.md), lock the weather data contract:

- Chosen primary weather API provider (and whether a secondary fallback provider is warranted under the zero-backend constraint).
- Location strategy: GPS "When In Use" vs "Always" (for widget updates), manual city search/pinning when permission is denied, and privacy posture.
- Refresh cadence for active foreground app vs WidgetKit background timelines.
- Analog staleness and offline semantics: how complication hands indicate cached/aging weather, completely offline state, or unconfigured location (e.g., parked rest position, dimmed hand, subtle mechanical flag) without ugly digital error banners.
- Legal attribution placement (e.g., Apple Weather mark or provider credit) that respects horological aesthetics while satisfying App Store Review.

## Resolution

*Amended 2026-12-27 per explicit user decision to use **Open-Meteo** instead of Apple WeatherKit.*

Locked the zero-backend weather data, location privacy, caching, offline freshness, and attribution contract:

1. **Primary Provider — Open-Meteo (`/v1/forecast`)**:
   - Use **Open-Meteo** behind a clean `WeatherDataProvider` protocol for testability and future provider swaps.
   - **Zero API key on Free API (`api.open-meteo.com`)** (~10,000 calls/day per IP; strictly non-commercial / free app + optional voluntary tip jar only). If commercial paid monetization is retained later, switch the base URL to `customer-api.open-meteo.com` (paid commercial tier).
   - **Condition schema**: Map Open-Meteo's **29 WMO Weather Interpretation (`weather_code` 0–99)** codes deterministically across the 7 weather categories (`0,1` Clear; `2` Partly Cloudy; `3` Overcast; `45,48` Mist/Haze; `51..55,61..65,80..82` Rain; `56,57,66,67,71..77,85,86` Snow/Ice; `95,96,99` Storm) with client-bundled English, Simplified Chinese, and Traditional Chinese descriptions.
   - **Derived fields**: Compute 3-hour barometric **pressure trend** locally from `pressure_msl` delta (`>= +1.5 hPa` rising, `<= -1.5 hPa` falling, else steady). Compute today's Low-High band from the fetched hourly series.
   - **No severe weather alerts endpoint**: Open-Meteo does not provide government severe weather alerts; omit alert pips in v1.

2. **Location Strategy & Manual City Search**:
   - Request **When In Use** location authorization only, paired with `NSWidgetWantsLocation = true` for WidgetKit background current-location refreshes (no "Always" prompt).
   - Quantize GPS coordinates to **~2 km (`0.02°`)** for App Group cache key reuse.
   - Use **Apple MapKit (`MKLocalSearchCompleter`)** for zero-cost manual city search/pinning when GPS is denied or when configuring the up to 6 saved cities.

3. **Single-Request Payload ($V \le 10$), App Group Cache & Refresh Cadence**:
   - Every refresh issues a single GET request to `/v1/forecast` with `past_hours=24&forecast_hours=72&timezone=auto` and 10 hourly variables (`weather_code,temperature_2m,apparent_temperature,precipitation_probability,precipitation,cloud_cover,pressure_msl,wind_speed_10m,uv_index,relative_humidity_2m`), keeping weighted call cost at `1.0x` and feeding both live readings and `-24h..+72h` **Time-Scrubbing** in one call, cached in a shared **App Group** store.
   - **Active foreground app**: Refresh at most every **30 minutes** (or on city switch / manual refresh with 5-minute cooldown), lazily fetching only the currently viewed city.
   - **WidgetKit background**: Refresh every **60 minutes** with 0-5 minute random jitter (critical to avoid top-of-hour traffic spikes), pre-populating multi-hour WidgetKit timelines from the cached hourly array.

4. **Analog Freshness & Offline Semantics**:
   - **Zero error banners on the Dial.**
   - **Fresh (`0 - 3h` past fetch)**: Full-contrast live / interpolated hourly weather cues.
   - **Aging (`3h - 12h` offline on timestamp-valid cached hourly data)**: Weather cues continue tracking cached hourly data with a subtle aging cue (exact fetch age shown in **Telemetry Sheet** / **Telemetry Margin**).
   - **Unavailable (`> 12h` offline, never fetched, location unconfigured, or outside forecast window during **Almanac Scrub**)**: Weather cues transition cleanly to neutral offline horological styling (exact clean-dial expression settled in Ticket 014); the timepiece continues working 100% offline for civil time, solar/lunar astronomy, and Chinese calendar.

5. **CC BY 4.0 Attribution & Licensing**:
   - Display discreet `Weather data by Open-Meteo.com` attribution with a link to `https://open-meteo.com/` and the CC BY 4.0 license (plus notice of client-derived transformations such as 3h pressure trend) in the 4-second launch/tap chrome, **Telemetry Sheet**, **Telemetry Margin**, Settings, and weather-bearing WidgetKit footers.
   - **License reconciliation with Ticket 013**: Open-Meteo's free tier forbids commercial subscriptions, paid upfront pricing, and ads (voluntary tip jar / donations are allowed). Commercial monetization requires Open-Meteo's paid commercial plan (`customer-api.open-meteo.com`), reconciled in Ticket 016.
