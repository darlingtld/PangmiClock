---
id: "063"
title: "Static web hosting, Open-Meteo browser CORS/rate limits, Geocoding, PWA Wake Lock, and browser geolocation audit"
parent: map-010
labels:
  - wayfinder:research
status: closed
assignee: research-agent
blocked_by: []
---

## Question

Verify from official documentation and live endpoint inspection the browser platform, hosting, and API constraints for hosting PangmiClock's **Web Dial** as a 100% static client-side PWA and public live demo:

1. **Open-Meteo direct browser access, CORS, geocoding, and rate/license limits**:
   - Verify CORS headers (`Access-Control-Allow-Origin`) and browser `fetch()` compatibility on:
     - `https://api.open-meteo.com/v1/forecast` (using the exact 8 `hourly` + 2 `minutely_15` variables from `OpenMeteoProvider.swift`)
     - `https://archive-api.open-meteo.com/v1/archive` (for Almanac Scrub historical weather)
     - `https://geocoding-api.open-meteo.com/v1/search` (for multi-language city search in `en`, `zh`, etc.)
   - Verify Open-Meteo free-tier quota rules (daily call limit, per-IP vs per-origin enforcement, call weight for our 10-variable request) and non-commercial / open-source license terms for a free public GitHub/Cloudflare-hosted open-source clock with attribution.
   - Determine whether direct browser fetches work cleanly on a public static site or under what exact traffic conditions a lightweight stateless edge cache (e.g., Cloudflare Pages Function / Worker) becomes necessary.
2. **Static host comparison (Cloudflare Pages vs GitHub Pages)**:
   - Compare build integration with a `web/` subdirectory in this GitHub repo, free bandwidth/request limits, custom domains & HTTPS, preview deployments, global CDN latency (including access reliability from Mainland China for Chinese users), and optional stateless edge caching upgrade path.
3. **Browser APIs for Web Dial (Chrome, Edge, Firefox, macOS Safari, iOS Safari 16.4+/18+)**:
   - **Screen Wake Lock API** (`navigator.wakeLock.request('screen')`): exact support matrix (including iOS Safari / standalone PWA), `visibilitychange` re-acquisition rules, and graceful degradation.
   - **PWA & Offline Service Worker**: manifest fields (`display: standalone`, icons, dark theme color), iOS "Add to Home Screen" quirks (`apple-mobile-web-app-capable`, safe-area insets), and offline caching strategy for app shell + local weather cache.
   - **Geolocation & reverse geocoding without Apple CoreLocation**: `navigator.geolocation.getCurrentPosition()` requirements (HTTPS, user gesture best practice), zero-key browser-safe reverse geocoding options (for displaying a city name from GPS coords, vs pure timezone/lat-lon fallback), and timezone-to-default-city mapping via `Intl.DateTimeFormat().resolvedOptions().timeZone`.
   - **Chinese & Latin Horological Typography on the Web**: crisp serif/tabular numeral font stacks across macOS/iOS, Windows, Android, and Linux without shipping multi-megabyte CJK font files.

## Resolution

Verified against Open-Meteo official docs and `open-meteo/open-meteo` rate-limiting docs, Cloudflare Pages/Workers/China Network docs, GitHub Pages docs, WHATWG HTML Living Standard, MDN & MDN Browser Compat Data, WebKit Blog & Bugzilla (`#254545`, `#255363`), Safari 18.4 Release Notes, BigDataCloud and OSM Nominatim official policies, Apple/Microsoft/AOSP system font catalogs, and live HTTP/CORS probes run on 2026-12-30. Full findings and primary citations: [012-web-hosting-open-meteo-pwa-and-browser-apis.md](../../research/012-web-hosting-open-meteo-pwa-and-browser-apis.md).

### Key Verified Constraints & Decision Inputs

1. **Open-Meteo direct browser access & CORS**: All three endpoints (`api.open-meteo.com/v1/forecast`, `archive-api.open-meteo.com/v1/archive`, `geocoding-api.open-meteo.com/v1/search`) return `Access-Control-Allow-Origin: *` on simple `GET` requests with zero `OPTIONS` preflight, and expose `X-RateLimit-*` + `Retry-After` headers. Our exact `OpenMeteoProvider.swift` forecast request (8 `hourly` + 2 `minutely_15`, `-24h..+72h`) weighs **`1.0` call** (`13.0 KB` JSON); Archive requests (8 `hourly`) weigh **`1.0` call** up to 17 days (30 days = `1.714`).
2. **Free-tier quotas, licensing & direct fetch vs. edge cache**:
   - Free API limits (**600/min, 5,000/hr, 10,000/day, 300,000/mo**; **1 concurrent processing, >5 queued → HTTP 429**) are enforced **per public IP** (or **per Cloudflare Worker identity** if proxied).
   - **Ship v1 with direct browser `fetch()`** (sequential queue, 15–30 min client cache, `Retry-After` backoff): every visitor gets their own IP's 10,000/day quota, whereas a Free-API Worker would collapse all users into one shared 10,000/day / 1-concurrent bottleneck. Keep the API base URL configurable for a 1-line cutover to a stateless Cloudflare Worker cache if needed later.
   - **CC BY 4.0 attribution is mandatory** (`Weather data by Open-Meteo.com` link + CC BY 4.0 + GeoNames credit). Free API allows 100% free, ad-free, no-subscription open-source clocks (tip jars permitted), but forbids *"Commercial products or promotional activities"*. If Web Dial later requires the Commercial Customer API, route it through a Worker to hide `apikey` and coalesce popular cities (note: Historical Archive requires **Professional $99/mo**, not Standard $29/mo).
3. **Open-Meteo Geocoding CJK blind spots**: Live probes show `language=zh` returns **zero results** for 2-char queries `纽约`, `首尔`, `台北`, `臺北市` (2-char exact-match rule), ranks a Jiangsu village `#1` for `东京`, ranks London, Ontario `#1` for `伦敦`, and ignores lowercase `zh-hans`/`zh-hant`. **Decision:** bundle a ~100–150 city static JSON index (<10 KB gzipped, with `en`/`zh-Hans`/`zh-Hant`/pinyin/coords/IANA TZ) searched synchronously first, falling back to Open-Meteo Geocoding for the long tail.
4. **Static hosting (Cloudflare wins decisively over GitHub Pages)**:
   - Choose **Cloudflare Workers with Static Assets** (Cloudflare's 2026 default for new static sites) or **Cloudflare Pages**: unlimited free static bandwidth & requests, native `web/` monorepo root builds, automatic PR previews (`X-Robots-Tag: noindex`), custom `_headers` (`Permissions-Policy`, CSP, `Cache-Control`), 100 free custom domains, and zero-migration Worker upgrade (`100k` free Worker req/day).
   - GitHub Pages has a 100 GB/mo soft bandwidth cap, no custom HTTP headers, no native PR previews, no native `web/` branch root (needs Actions), subpath `/<repo>/` URL friction for PWAs, and non-commercial ToS limits.
   - Neither host has free Mainland China PoPs (Cloudflare China Network requires Enterprise + ICP); shared `*.pages.dev`/`*.github.io` domains experience mixed Mainland China disruption, so attach a **custom domain** for reliable CN access.
5. **Screen Wake Lock API**: Supported on Chrome/Edge 84+, Firefox 126+, macOS Safari 16.4+, and iOS Safari 16.4+. Standalone Home Screen PWAs on **iOS 16.4–18.3** suffered `WebKit #254545` (promise resolved but screen still slept); **fixed in iOS/iPadOS 18.4**. Re-acquire on `visibilitychange` inside `try/catch` with a next-tap retry for `NotAllowedError`, and **never** use silent-video NoSleep.js hacks.
6. **PWA & iOS Safari offline storage**: Include `manifest.webmanifest` (`display: standalone`, dark `theme_color`/`background_color`, 192/512 + `maskable` icons) plus `viewport-fit=cover`, `env(safe-area-inset-*)`, `apple-touch-icon` (180×180 opaque PNG), `apple-mobile-web-app-capable`, and `apple-mobile-web-app-status-bar-style=black-translucent`. Safari 17+ gives 60% disk origin quota; ITP's **7-day script-writable storage eviction** deletes Safari tab caches/SWs after 7 idle days, **exempts Home Screen Web Apps**, and supports `navigator.storage.persist()`. Precache the app shell in a Service Worker and store `WeatherSnapshot` JSON locally so offline launches immediately render live astronomy, lunisolar calendar, and last-known weather.
7. **Geolocation & zero-key reverse geocoding**: Never prompt `navigator.geolocation` on initial load — derive the zero-prompt first-visit city from `Intl.DateTimeFormat().resolvedOptions().timeZone` mapped to the bundled city index. On explicit user *"Locate"* tap (`enableHighAccuracy: false`, `timeout: 10000`, `maximumAge: 300000`, HTTPS required), resolve city name via: (1) local bundled nearest-city (<50 km, 0 network), (2) **BigDataCloud Free Client-Side Reverse Geocode** (`api-bdc.io`, zero key, CORS `*`, verified `en`/`zh-Hans`/`zh-Hant`, client-side Fair Use only; disclose anonymous GPS+IP calibration), or (3) formatted coordinates. Do **not** use public OSM Nominatim (1 req/sec global app-wide cap).
8. **Cross-OS CJK Serif & Canvas 2D Tabular Numerals**:
   - **iOS Safari gap**: `Songti SC`, `Songti TC`, and `STSong` are preinstalled on macOS but **`iOS downloadable`** (not preinstalled on iOS); iOS preinstalls `Hiragino Mincho ProN` (`W3`/`W6`). Android AOSP maps `NotoSerifCJK-Regular.ttc` to `serif` for `zh-Hans`/`zh-Hant`; Windows 11 ships `SimSun` (SC) and FOD `PMingLiU`/`MingLiU` (TC).
   - **Canvas 2D spec trap**: WHATWG HTML §4.12.5.1.5 resets all unlisted CSS font properties to initial values — **`font-variant-numeric: tabular-nums` does NOT apply to Canvas 2D `ctx.fillText()`** (use it on DOM chrome only). For Canvas 2D Chapter Ring numerals and the **Keeper Carriage** temperature plaque, use lining system sans (avoid `Georgia`'s oldstyle figures) + fixed-advance per-digit rendering for dynamic counters, and set `lang="zh-Hans|zh-Hant|en"` on `<canvas>`.
   - **Optional 20 KB polish**: `CalendarNames.swift` uses only **92 unique Hanzi** across `zh-Hans` + `zh-Hant`, enabling an optional ~15–25 KB WOFF2 Noto Serif CJK subset if visual parity review finds iOS `Hiragino Mincho ProN` or Windows `SimSun` insufficient.
