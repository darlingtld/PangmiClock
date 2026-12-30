---
id: "065"
title: "Static hosting, weather caching, location onboarding, shareable URLs, and PWA offline contract"
parent: map-010
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "063"
---

## Question

Decide and lock the static hosting, data lifecycle, location UX, shareable link schema, and PWA offline contract for **Web Dial** (grounded in [Static web hosting, Open-Meteo browser CORS/rate limits, Geocoding, PWA Wake Lock, and browser geolocation audit](./063-static-hosting-open-meteo-pwa-and-browser-apis-research.md)):

1. **Hosting, deployment, and Open-Meteo weather budget**:
   - Pick the primary static host (Cloudflare Pages vs GitHub Pages), CI deploy workflow from `web/`, and client-side weather caching + call-budget policy (`localStorage` / `IndexedDB`, forecast & archive TTLs, stale/offline desaturation parity with `WeatherFace.freshness`, error fallback, and Open-Meteo attribution).
   - Decide whether any stateless edge cache is included in v1 or explicitly deferred behind a traffic trigger.
2. **Zero-prompt first paint, geolocation, and city management**:
   - Lock the timezone-to-showcase-city fallback table so first load renders a live dial immediately with zero browser GPS permission prompts.
   - Lock explicit "Use my location" flow (browser geolocation + reverse-geocoding strategy), Open-Meteo city search, and saved places persistence in `localStorage`.
3. **Shareable URLs and privacy**:
   - Lock the URL query-parameter schema (city/coordinates, `HandStyle`, `HandForm`, `alwaysDark`, scrubbed timestamp/day offset, language) and ensure personal GPS coordinates are never leaked into shared links by default.
4. **PWA offline behavior, Wake Lock, and native app bridge**:
   - Lock PWA manifest/icons, offline Service Worker caching scope (full offline astronomy + lunisolar calendar + cached weather), Screen Wake Lock UX/fallback, and the quiet info/download entry for the native iOS/iPadOS/watchOS app.

## Resolution

Locked the static hosting, Open-Meteo data lifecycle, location onboarding, shareable URL schema, and offline PWA contract for **Web Dial** (grounded in [063](./063-static-hosting-open-meteo-pwa-and-browser-apis-research.md)):

1. **Primary static host & deployment**:
   - Deploy `web/` to **Cloudflare Workers with Static Assets** (`web/wrangler.jsonc`), providing unlimited free static bandwidth, native `web/` monorepo root builds, automatic PR previews, custom `_headers` (`Cache-Control: immutable` for hashed assets, `no-cache` for `index.html`/`sw.js`, `Permissions-Policy: geolocation=(self), screen-wake-lock=(self)`), and a zero-migration Worker upgrade path.
   - Start on the free Cloudflare URL; treat a custom domain (also improving Mainland China access over shared `*.pages.dev`/`*.workers.dev`) as a zero-code DNS add-on.
2. **Direct Open-Meteo fetches, client cache, and attribution**:
   - Use **direct browser `fetch()`** to Open-Meteo with **zero edge proxy in v1**, so each visitor uses their own per-IP free quota (`10,000` calls/day) instead of colliding on one shared Worker IP. Queue requests sequentially with `Retry-After` backoff on HTTP 429, and keep the API base URL configurable for a 1-line cutover if a commercial Customer API Worker is ever needed.
   - Cache snapshots in `localStorage` keyed by `LocationKey` (`0.01°` quantized, LRU-pruned at 16 extra cells / 7 days matching `SharedStore.pruneCache`): **30-minute forecast refresh TTL** (reusing 15-minute `minutely_15` slots locally between fetches) and **7-day archive cache** fetched lazily on Almanac Scrub in 14-day windows (`1.0` call weight). Preserve exact `WeatherFace.freshness` aging and desaturation behavior offline.
   - Display mandatory **CC BY 4.0** attribution (`Weather data by Open-Meteo.com` + GeoNames credit) in the Places / About drawer.
3. **Zero-prompt first paint, bundled city index, and opt-in Geolocation**:
   - **Frame-1 live render**: Map `Intl.DateTimeFormat().resolvedOptions().timeZone` synchronously to a **bundled ~120-city static JSON index** (`<10 KB` gzipped with `en`, `zh-Hans`, `zh-Hant`, pinyin, coordinates, and IANA timezone), falling back by UTC offset (Shanghai / Tokyo / London / New York) if unrecognized — zero browser GPS prompts on load.
   - **Search & saved places**: Search the bundled ~120-city index synchronously first (avoiding Open-Meteo Geocoding's verified 2-character CJK failures on `纽约`, `首尔`, `台北`, `东京`, `伦敦`), falling back to Open-Meteo Geocoding (`language=zh` / `en`) for long-tail queries. Persist up to **10 saved places** in `localStorage`.
   - **Opt-in *"Use my location"***: Trigger `navigator.geolocation.getCurrentPosition()` (`enableHighAccuracy: false`, `timeout: 10000`, `maximumAge: 300000`) only on explicit tap, resolving city labels in order: (1) nearest bundled city within `50 km` (zero network), (2) **BigDataCloud Free Client-Side Reverse Geocode** (`api-bdc.io`, zero key, CORS `*`, with a 1-line privacy disclosure), or (3) formatted coordinates.
4. **Shareable URL schema & GPS privacy guard**:
   - Query parameters override the **current session view** without clobbering the visitor's saved `localStorage` home city or preferences (unless explicitly saved):
     - Location: `?city=<slug>` or `?lat=<deg>&lon=<deg>&name=<label>&tz=<iana>`
     - Appearance & time: `?style=<observatory|oilPainting|bauhaus|inkBrush|artDeco|auto>`, `?form=<classic|ambient|starStream|livingBranch|koiStream|brassExpress>`, `?dark=1`, `?lang=<en|zh-Hans|zh-Hant>`, `?at=<ISO-8601>`, `?scrubDays=<N>`
   - **GPS privacy guard**: *"Share"* while viewing *"Current Location"* exports the matched public city slug (or `0.1°` / ~11 km rounded coordinates when >50 km from a bundled city), never leaking street-level GPS coordinates.
5. **Offline PWA, Screen Wake Lock, and native Apple app entry**:
   - Ship `manifest.webmanifest` (`display: standalone`, `#000000` background/theme, `192`/`512` + `maskable` + `180×180` opaque `apple-touch-icon`), `viewport-fit=cover`, `env(safe-area-inset-*)`, and a Service Worker precaching the app shell so offline launches immediately render live astronomy, Chinese lunisolar calendar, and cached weather; request `navigator.storage.persist()` on user interaction/install.
   - Provide an explicit *"Keep Screen On"* toggle backed by `navigator.wakeLock` (re-acquiring on `visibilitychange` inside `try/catch` with next-tap retry; cleanly hidden or noted when unsupported; zero silent-video hacks).
   - Include one quiet *"Get the iOS / iPadOS / Apple Watch App"* link inside Settings/About pointing to GitHub Releases / App Store, with zero on-dial banners or nags.
