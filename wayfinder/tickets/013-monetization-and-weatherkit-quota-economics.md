---
id: "013"
title: "Monetization model and WeatherKit quota economics"
parent: map-001
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by: []
---

## Question

With [Weather API provider selection and offline/freshness contract](./009-weather-provider-offline-contract.md) locking Apple WeatherKit (~480-720 calls/active user/month; 500k free calls/month per Apple Developer Team covering ~700-1,000 MAU, then flat $50 per 1M calls = ~$0.43/active user/year) and ADPLA Attachment 8 requiring monetization as a Value-Added Product:

- What App Store monetization model fits v1 (e.g., modest subscription / annual pass covering ongoing WeatherKit costs, paid-upfront with a sustainable WeatherKit call budget, or freemium where the offline astronomical + Chinese lunar timepiece is free and live weather complication hands / StandBy / multi-city / Almanac Scrub sit behind a small Pro subscription)?
- What soft quota guardrails or App Store Connect usage monitoring alerts should the spec mandate so viral growth never triggers surprise WeatherKit overages?

## Resolution

Locked the v1 monetization model, zero-backend entitlement sync, WeatherKit quota guardrails, and ADPLA Attachment 8 compliance rules:

1. **Monetization Model — Freemium + Observatory Pass**:
   - **Free tier (zero WeatherKit calls)**: Ad-free, 100% offline horological timepiece (**Dial**, **Main Hands**, solar/lunar celestial expression, **Day/Night Transformation**, Gregorian + Chinese lunisolar calendar). Unpaid viral downloads generate zero WeatherKit API cost.
   - **Observatory Pass** (~$6.99/year or $0.99/month with 7-day free trial, plus ~$24.99 Lifetime option): Unlocks the full instrument suite — live meteorological hand/background encoding, `-24h..+72h` **Time-Scrubbing**, **Almanac Scrub**, StandBy & Home Screen widgets, up to 6 saved cities, Telemetry Sheet/Margin, and optional horological acoustics. At ~$0.43/active user/year WeatherKit cost, each annual subscriber funds ~13x their own quota.

2. **Zero-Backend StoreKit 2 Entitlement Sync**:
   - Use native **StoreKit 2** (`Product`, `Transaction.currentEntitlements`, `SubscriptionStoreView`) with on-device JWS cryptographic verification.
   - Mirror active entitlement state into the shared **App Group** container so WidgetKit and StandBy verify access offline with zero custom receipt server.

3. **Client-Side Per-Device WeatherKit Quota Guardrails**:
   - Shared App Group **per-device hard cap of 36 WeatherKit calls/day** across the foreground app and all active widgets combined.
   - Deduplicate identical ~2 km (`0.02°`) city cache keys across every widget family and foreground view.
   - Enforce jittered exponential backoff (`1m -> 5m -> 15m -> 60m`) on HTTP 429 / 5xx responses.

4. **Developer Portal Monitoring & Graceful Cap Exhaustion**:
   - Configure Apple Developer Portal WeatherKit usage alerts at **50%, 75%, and 90%** of the active monthly tier with an explicit upgrade runbook (`500k free -> 1M ($50/mo) -> 5M ($250/mo) -> 10M ($500/mo)`).
   - Treat any WeatherKit quota exhaustion error identically to offline state: fall back smoothly to timestamp-valid cached `HourWeather` up to 12h, then transition weather cues cleanly to their neutral offline state with zero alarming error dialogs.

5. **ADPLA Attachment 8 & Storefront Compliance**:
   - **Value-Added SKU Framing (§1.2)**: Market all paid SKUs strictly as the **Observatory Instrument / Pro Suite** (never "WeatherKit Feed" or "Unlock Weather Data").
   - **Legal Notices (§2.2 & Attribution)**: Include verbatim real-time weather EULA disclaimer and modified-data Weather attribution notice.
   - **China Mainland Storefront**: Flag **MIIT ICP Filing** as a launch-ops prerequisite before enabling distribution on the China mainland App Store storefront.
