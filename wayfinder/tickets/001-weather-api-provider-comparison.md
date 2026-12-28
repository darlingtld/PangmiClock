---
id: "001"
title: "Weather API provider comparison for zero-backend iOS/iPadOS"
parent: map-001
labels:
  - wayfinder:research
status: closed
assignee: research-agent
blocked_by: []
---

## Question

Which zero-backend weather API (Apple WeatherKit, Open-Meteo, or another direct-from-device candidate) best fits an App Store flagship clock on iPhone and iPad across global and mainland China locations? Compare primary-source facts on:

- Available meteorological fields (current condition granularity, temperature, feels-like, precipitation probability/intensity, barometric pressure and pressure trend, wind, UV, hourly forecast horizon).
- Pricing, free tier, and App Store scale quota mechanics (especially WeatherKit's Apple Developer Program call allowance and overage tiers, vs Open-Meteo commercial licensing).
- Attribution, legal, and App Store Review requirements (including China WeatherKit / QWeather / CMA data behavior and non-Apple API attribution rules).
- Client authentication without a custom backend (WeatherKit native Swift SDK vs API-key exposure risks on direct REST APIs).
- Rate limits and compatibility with WidgetKit background timeline refresh patterns.

## Resolution

**Recommended v1 provider: Apple WeatherKit (native Swift SDK)** behind a `WeatherDataProvider` abstraction.

### Key Verified Facts & Decision Inputs

- **Zero-backend security (decisive differentiator)**: WeatherKit's native Swift SDK is the **only** candidate with true zero-secret client authentication (signed App ID entitlement + OS-managed auth; zero keys in the IPA). Open-Meteo Commercial (`apikey`), QWeather (API key or Ed25519 signing private key; spoofable `X-QW-iOS-Bundle-Id` header), and OpenWeatherMap (`appid`) all require shipping extractable credentials in the client binary if no backend proxy exists — creating quota DoS and (on pay-as-you-go plans) uncapped financial exposure.
- **Horological meteorological completeness**: WeatherKit is the **only** provider exposing native **`pressureTrend`** (`.rising`/`.falling`/`.steady`) alongside sea-level barometric pressure, plus 34 strongly typed `WeatherCondition` cases with SF Symbols and Apple localization, UV Index categories, precipitation probability/intensity, and 10-day (~240-hour) hourly forecasts for Time-Scrubbing.
- **Quota & App Store scale economics**: Apple Developer Program includes **500,000 calls/month** per Team ID; paid tiers **replace** the 500k base at a flat **$50 per 1M calls** ($49.99/1M up to $9,999.99/200M). With App Group cache deduplication and 60-min jittered WidgetKit refreshes (pre-populating multi-hour timelines from `HourWeather`), realistic usage is **~480–720 calls/user/month** (~$0.036/active user/mo = ~$0.43/user/yr; 500k base supports ~694–1,041 MAU). This directly informs `map.md`'s monetization choice: a purely free app goes cash-negative past ~700–1,000 MAU.
- **Attribution, legal & China mainland requirements**:
  - **App Review Guideline 5.2.5**: Mandatory visible Apple Weather mark + `legalPageURL` (`WeatherService.shared.attribution`); alerts must embed `detailsURL`, show full agency name, and remain unaltered.
  - **ADPLA Attachment 8**: Monetize as a broader **Value-Added Product** (§1.2, not raw weather pass-through); cache only temporarily for performance respecting `WeatherMetadata.expirationDate` (§1.6); include the mandatory verbatim EULA real-time weather risk notice (§2.2).
  - **Mainland China**: Apple Weather operates in mainland China (CMA Public Meteorological Service Centre & QWeather for China severe alerts/AQI), but **next-hour minute precipitation is unavailable in mainland China** (gate via `WeatherAvailability.minuteAvailability`). Test live latency on mainland China carriers in TestFlight; China mainland App Store distribution also triggers MIIT ICP Filing requirements via App Store Connect.
- **Alternatives summary**: Open-Meteo Free is strictly non-commercial (tip jar only) and Commercial has a per-key 2-concurrent / 256-queued concurrency cliff that collides with WidgetKit bursts; QWeather excels in China (1 km grid, 2h radar) but costs 2 calls/fetch (Current + Hourly) and leaks billable keys without a proxy; OpenWeatherMap One Call v4.0 costs $0.0015/call (30× WeatherKit) with 20h hourly pagination.

Full primary-source analysis and comparison tables: [`001-weather-api-providers.md`](../../research/001-weather-api-providers.md).
