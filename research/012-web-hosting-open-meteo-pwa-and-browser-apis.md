# Research Report 012: Static Web Hosting, Open-Meteo Browser CORS/Rate Limits, Geocoding, PWA Wake Lock, and Browser APIs

- **Ticket**: `wayfinder/tickets/063-static-hosting-open-meteo-pwa-and-browser-apis-research.md`
- **Date**: 2026-12-30
- **Scope**: Primary-source verification of the hosting, weather/geocoding API, PWA/offline, Wake Lock, geolocation, and horological typography constraints for shipping PangmiClock's **Web Dial** as a 100% static client-side PWA and public live demo.
- **Primary sources**: Open-Meteo official docs ([Terms](https://open-meteo.com/en/terms), [Pricing](https://open-meteo.com/en/pricing), [Licence](https://open-meteo.com/en/licence), [Geocoding API](https://open-meteo.com/en/docs/geocoding-api), [`open-meteo/open-meteo` `docs/api-rate-limiting.md`](https://github.com/open-meteo/open-meteo/blob/main/docs/api-rate-limiting.md)); Cloudflare Docs ([Pages](https://developers.cloudflare.com/pages/), [Pages Limits](https://developers.cloudflare.com/pages/platform/limits/), [Build Config](https://developers.cloudflare.com/pages/configuration/build-configuration/), [Custom Domains](https://developers.cloudflare.com/pages/configuration/custom-domains/), [Preview Deployments](https://developers.cloudflare.com/pages/configuration/preview-deployments/), [Workers Pricing](https://developers.cloudflare.com/workers/platform/pricing/), [Workers Limits](https://developers.cloudflare.com/workers/platform/limits/), [Workers Static Assets](https://developers.cloudflare.com/workers/static-assets/billing-and-limitations/), [Workers Builds](https://developers.cloudflare.com/workers/ci-cd/builds/configuration/), [China Network](https://developers.cloudflare.com/china-network/)); GitHub Docs ([GitHub Pages Limits](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits), [Publishing Sources](https://docs.github.com/en/pages/getting-started-with-github-pages/configuring-a-publishing-source-for-your-github-pages-site), [HTTPS](https://docs.github.com/en/pages/getting-started-with-github-pages/securing-your-github-pages-site-with-https)); WHATWG HTML Living Standard ([Canvas 2D Text Styles](https://html.spec.whatwg.org/multipage/canvas.html#text-styles)); MDN & MDN Browser Compat Data (`mdn/browser-compat-data`); WebKit Blog ([Storage Policy](https://webkit.org/blog/14403/updates-to-storage-policy/), [ITP 7-Day Cap](https://webkit.org/blog/10218/full-third-party-cookie-blocking-and-more/), [Safe Area Insets](https://webkit.org/blog/7929/designing-websites-for-iphone-x/)), WebKit Bugzilla ([254545](https://bugs.webkit.org/show_bug.cgi?id=254545), [255363](https://bugs.webkit.org/show_bug.cgi?id=255363)), [Safari 18.4 Release Notes](https://developer.apple.com/documentation/safari-release-notes/safari-18_4-release-notes); [BigDataCloud Free Client Reverse Geocode Docs](https://www.bigdatacloud.com/docs/free-api/free-reverse-geocode-to-city-api); [OSM Nominatim Usage Policy](https://operations.osmfoundation.org/policies/nominatim/); [Apple Developer System Fonts](https://developer.apple.com/fonts/system-fonts/), [Microsoft Windows 11 Font List](https://learn.microsoft.com/en-us/typography/fonts/windows_11_font_list), and [AOSP `fonts.xml`](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/data/fonts/fonts.xml); plus this repo's `OpenMeteoProvider.swift`, `CalendarNames.swift`, and `DialKit` font usages.
- **Live verification run for this report (2026-12-30)**: `curl` CORS (`Origin: https://example.com`), `OPTIONS` preflight, payload size, and `X-RateLimit-*` probes against Open-Meteo `/v1/forecast`, `/v1/archive` (1d/14d/30d), and `/v1/search` (16 CJK city queries + 5 locale variants); live CORS & CJK probes against BigDataCloud (`api.bigdatacloud.net` / `api-bdc.io`) and OSM Nominatim; local macOS `/System/Library/Fonts` inspection and exact Hanzi vocabulary count on `CalendarNames.swift`.

Tags: **[Live]** = HTTP probe run 2026-12-30; **[Doc]** = official vendor/standards doc; **[Repo]** = this repository's source; **[Local]** = local machine/filesystem check; **[Inferred]** = engineering derivation; **[Secondary]** = third-party measurement (used only for Mainland China reachability).

---

## Executive Summary & Decision Inputs

1. **Open-Meteo works directly from the browser with zero proxy and zero CORS preflight.** All three endpoints (`api.open-meteo.com/v1/forecast`, `archive-api.open-meteo.com/v1/archive`, `geocoding-api.open-meteo.com/v1/search`) return `Access-Control-Allow-Origin: *` on plain `GET` requests **[Live]**. Our exact `OpenMeteoProvider.swift` forecast request (8 `hourly` + 2 `minutely_15`, `-24h..+72h`) weighs **`1.0` API call** (`13.0 KB` wire JSON), and Almanac Scrub archive windows up to 17 days (8 `hourly` variables) also weigh **`1.0` API call** (`3.8 KB` for 3 days) **[Live][Doc]**.
2. **Direct browser fetches beat a free-tier edge proxy on quota math.** Open-Meteo enforces Free API limits (**600/min, 5,000/hr, 10,000/day, 300,000/mo**; **1 concurrent processing, >5 queued → HTTP 429**) **per public IP address** (not per `Origin`) — or **per Cloudflare Worker identity** if routed through a Worker **[Doc]**. Calling Open-Meteo directly gives *each visitor's IP* its own 10,000 calls/day (~50–96 calls/day used by one clock tab), whereas funneling all visitors through a single Free API Worker collapses everyone into one 10,000/day / 1-concurrent bottleneck **[Inferred]**. Add a stateless Cloudflare Worker cache *only* if: (a) traffic warrants the paid **Commercial Customer API** (to hide `apikey` and coalesce popular cities onto a 15-min edge cache — note that **Archive/Historical requires the Professional $99/mo plan, not Standard $29/mo**), or (b) corporate NAT / Mainland China relay needs arise.
3. **CC BY 4.0 attribution is mandatory, and non-commercial boundaries matter.** Open-Meteo requires a visible link next to displayed data (`Weather data by Open-Meteo.com` + CC BY 4.0 credit) and GeoNames credit for geocoding **[Doc]**. A 100% free, ad-free, no-subscription open-source **Web Dial** qualifies as non-commercial; however, Open-Meteo's Terms list *"Commercial products or promotional activities"* as commercial **[Doc]**. Keep Web Dial positioned as a free open-source standalone web clock (with only a quiet info link to native builds), and switch to the Commercial API via a Worker if a paid App Store marketing push makes Web Dial a promotional product funnel.
4. **Open-Meteo Geocoding has critical CJK search blind spots — pair it with a bundled curated city index.** Live probes show `geocoding-api.open-meteo.com/v1/search?language=zh` returns **zero results** for 2-character queries `纽约`, `首尔`, `台北`, and `臺北市` (2-char queries require exact match), ranks a Jiangsu village `#1` for `东京`, ranks London, Ontario `#1` for `伦敦`, and ignores lowercase `zh-hans`/`zh-hant` **[Live]**. **Decision:** ship a tiny bundled JSON index (~100–150 major world & CJK cities with `en`/`zh-Hans`/`zh-Hant`/pinyin/coords/IANA TZ, <10 KB gzipped) searched client-side first (0 ms, works offline, fixes all 2-char CJK cities), falling back to Open-Meteo Geocoding for the long tail.
5. **Choose Cloudflare (Workers Static Assets or Cloudflare Pages) over GitHub Pages.** Cloudflare offers **unlimited free static bandwidth & requests**, native `web/` monorepo root directory builds, automatic PR preview URLs with `X-Robots-Tag: noindex`, custom `_headers` (for `Permissions-Policy`, CSP, and Service Worker `Cache-Control`), 100 free custom domains, and a zero-migration path to an optional edge cache Worker (`100k` free Worker req/day) **[Doc]**. GitHub Pages caps soft bandwidth at 100 GB/mo, lacks custom HTTP headers, lacks native PR previews, restricts branch sources to `/` or `/docs` (requiring Actions for `web/`), serves project sites from a `/<repo>/` subpath, and forbids commercial SaaS/business hosting in ToS **[Doc]**. Note: Cloudflare's own Pages docs now steer new projects to **Cloudflare Workers with Static Assets** (`workers/static-assets/`) over legacy Pages **[Doc]**. Neither host has free Mainland China PoPs; attaching a **custom domain** avoids shared `*.pages.dev` / `*.github.io` domain disruption in Mainland China **[Doc][Secondary]**.
6. **Screen Wake Lock is now broadly supported — including iOS 18.4+ Home Screen PWAs.** Chrome/Edge 84+, Firefox 126+, macOS Safari 16.4+, and iOS/iPadOS Safari 16.4+ support `navigator.wakeLock.request('screen')`. Standalone Home Screen PWAs on **iOS 16.4–18.3** suffered a silent bug where the lock resolved but the screen still slept (`WebKit bug 254545`); Apple fixed this in **iOS/iPadOS 18.4** (March 31, 2025) **[Doc]**. Always re-acquire on `document.visibilitychange`, wrap in `try/catch` with a next-tap retry for `NotAllowedError`, and **never** ship silent-video NoSleep.js hacks (they pollute iOS Lock Screen media controls and break on iPadOS 18).
7. **Instant zero-prompt location onboarding + zero-key GPS reverse geocoding.** Never call `navigator.geolocation.getCurrentPosition()` on page load. On first visit, resolve `Intl.DateTimeFormat().resolvedOptions().timeZone` against the bundled city table for instant live sky & weather with zero prompt. On an explicit *"Use My Location"* tap (HTTPS required, `enableHighAccuracy: false`, `timeout: 10000`, `maximumAge: 300000`), resolve the city name via: (1) local nearest-city match (<50 km, 0 network, fully private), (2) **BigDataCloud Free Client-Side Reverse Geocode** (`api-bdc.io`, zero key, CORS `*`, verified `en`/`zh-Hans`/`zh-Hant`, 1 ms response — disclose its anonymous GPS+IP calibration tradeoff), or (3) formatted coordinates. Do **not** call public OSM Nominatim directly from browsers (hard 1 req/sec limit across *all* users combined).
8. **Two critical web typography traps verified in primary specs.**
   - **iOS Safari does NOT preinstall `Songti SC` / `STSong`:** Apple's System Fonts list marks `Songti SC`, `Songti TC`, and `STSong` as `macOS system font` but **`iOS downloadable`**; iOS preinstalls `Hiragino Mincho ProN` (`W3`/`W6`) instead **[Doc]**.
   - **HTML5 Canvas 2D ignores `font-variant-numeric: tabular-nums`:** WHATWG HTML §4.12.5.1.5 explicitly resets all CSS font properties except `font`, `fontKerning`, `fontStretch`, `fontVariantCaps`, `letterSpacing`, and `wordSpacing` to initial values **[Doc]**. Use CSS `font-variant-numeric: tabular-nums` on DOM chrome, and use fixed-advance per-digit rendering (or lining-figure system sans) for Canvas 2D Chapter Ring numerals and the **Keeper Carriage** temperature plaque. If identical Songti/Mingti `Dial Printing` is desired on iOS Safari/Windows/Linux, `CalendarNames.swift` uses **only 92 unique Hanzi** across `zh-Hans` + `zh-Hant` **[Repo][Local]**, enabling an optional ~15–20 KB WOFF2 subset instead of a 15–25 MB CJK font.

---

## 1. Open-Meteo Direct Browser Access, CORS, Geocoding, and Quotas

### 1.1 Exact Request Contract from `OpenMeteoProvider.swift`

From `app/Packages/ClockCore/Sources/ClockCore/OpenMeteoProvider.swift` (`:16-89`) **[Repo]**:

| Request | Endpoint | Variables & Window | Coordinate Format |
| :--- | :--- | :--- | :--- |
| **Live Forecast** | `https://api.open-meteo.com/v1/forecast` | `hourly` (**8**): `weather_code`, `precipitation_probability`, `precipitation`, `cloud_cover`, `pressure_msl`, `wind_speed_10m`, `uv_index`, `relative_humidity_2m` (`past_hours=24`, `forecast_hours=72`)<br>`minutely_15` (**2**): `temperature_2m`, `apparent_temperature` (`past_minutely_15=100`, `forecast_minutely_15=288`)<br>`timezone=GMT&timeformat=unixtime` | `%.2f` (~1.1 km grid) |
| **Almanac Scrub Archive** | `https://archive-api.open-meteo.com/v1/archive` | `hourly` (**8**): `weather_code`, `temperature_2m`, `apparent_temperature`, `precipitation`, `cloud_cover`, `pressure_msl`, `wind_speed_10m`, `relative_humidity_2m`<br>`start_date`, `end_date` (UTC `YYYY-MM-DD`), `timezone=GMT&timeformat=unixtime` | `%.2f` |
| **City Search** | `https://geocoding-api.open-meteo.com/v1/search` | `name`, `count`, `language`, `format=json` (optional `countryCode`) | Returns WGS84 `latitude`, `longitude`, `timezone` |

### 1.2 Live CORS & Payload Verification (2026-12-30)

Probed via `curl` with `Origin: https://example.com` **[Live]**:

| Endpoint | Status | `Access-Control-Allow-Origin` | Exposed / Cache Headers | Wire Size | `X-RateLimit-Cost` | Preflight Needed? |
| :--- | :---: | :---: | :--- | :---: | :---: | :---: |
| `/v1/forecast` (exact 8+2 params, Beijing) | `200 OK` | `*` | `access-control-expose-headers: x-ratelimit-cost, x-ratelimit-limit, x-ratelimit-remaining, x-ratelimit-reset, x-ratelimit-window, retry-after`<br>`access-control-max-age: 600` | `13,035 B` (`96` hourly + `388` m15) | **`1.0`** (`Limit: 600.0`, `Window: 60`) | **No** (simple `GET`, no custom headers); `OPTIONS` also returns `200 OK` |
| `/v1/archive` (3 days, 8 vars) | `200 OK` | `*` | Same `access-control-expose-headers` & `max-age: 600` | `3,791 B` (`72` hourly) | **`1.0`** (`1–14d`: `1.0`; `30d`: **`1.714`**) | **No** |
| `/v1/search` (`name=Beijing&count=3&language=zh`) | `200 OK` | `*` | `Cache-Control: public, max-age=86400`<br>`Vary: Accept-Encoding` | `902 B` | No `X-RateLimit-*` headers returned | **No** |

**Browser `fetch()` takeaway**: Plain `fetch(url)` (without `Authorization`, custom `User-Agent`, or `Content-Type` headers) is a CORS-safelisted simple request — browsers execute a single round-trip `GET` with zero `OPTIONS` preflight, and client JavaScript can directly read `X-RateLimit-Remaining` and `Retry-After` because Open-Meteo explicitly lists them in `access-control-expose-headers` **[Live]**.

### 1.3 Open-Meteo Geocoding Multi-Language & CJK Audit

From [Open-Meteo Geocoding API Docs](https://open-meteo.com/en/docs/geocoding-api) **[Doc]** and live probes **[Live]**:

- **Matching rules**: *"Two characters match an exact name. Three or more use normalized prefix matching."* Single-character queries return empty. Comma qualifiers (`Paris, France`) require exact country/admin1 match **[Doc]**.
- **Critical CJK search failures observed live (`language=zh`, `format=json`)** **[Live]**:

| Query | Top Returned Result (`language=zh`) | Root Cause / UX Impact |
| :--- | :--- | :--- |
| `上海`, `北京`, `广州`, `深圳`, `香港`, `成都`, `杭州`, `巴黎`, `新加坡` | Correct major city | Exact 2-char (or 3-char) GeoNames alias matches high-population city |
| `台北`, `臺北市`, `纽约`, `首尔` | **`NONE` (empty)** | 2-char exact-match rule misses GeoNames' 3-char names (`台北市`, `纽约市`, `首尔市`) or unindexed Traditional variants |
| `台北市` | `台北市 (台湾, 臺灣省 or 台灣省)` | 3-char prefix matches, though `admin1` string is raw GeoNames (`臺灣省 or 台灣省`) |
| `东京` | **`东京 (中国, 江苏, pop=0)`** & `浙江` (no Tokyo, Japan in top 5!) | Exact 2-char Chinese match hits tiny villages named 东京 while missing Japan's `东京都`/`東京` |
| `伦敦` | **`伦敦 (加拿大, 安大略, pop=422324)`** & Kentucky (no London, UK!) | GeoNames `zh` alternate name mismatch drops London, UK |
| `San Francisco` + `language=zh` | `旧金山 / 美国 / 加州` | Works cleanly for Latin input |
| `Taipei` + `language=zh-hans` / `zh-hant` / `zh-cn` / `zh-tw` | Falls back to English `Taipei / Taiwan` | Open-Meteo only recognizes `zh` (Simplified) reliably; uppercase `zh-TW` partially worked on `San Francisco` (`舊金山`) but `zh-tw`/`zh-hant` fell back |

**Recommendation**: Do **not** rely solely on Open-Meteo Geocoding for city search. Bundle a curated static JSON dataset of ~100–150 major global + Greater China/East Asia cities (each carrying `en`, `zh-Hans`, `zh-Hant`, `pinyin`, `lat`, `lon`, `timeZoneID` — under ~10 KB gzipped). Search the local bundle synchronously on every keystroke (handling 1- and 2-character Chinese queries like `北`, `台北`, `纽约`, `东京`, `伦敦` instantly and offline), and query `geocoding-api.open-meteo.com/v1/search` (debounced ≥300 ms, `language=zh` for Chinese or `en` for English, `count=10`) for long-tail cities when query length ≥ 2.

### 1.4 Rate Limits, Call Weight, and Licensing / Attribution

From [Open-Meteo Terms](https://open-meteo.com/en/terms), [Pricing](https://open-meteo.com/en/pricing), [Licence](https://open-meteo.com/en/licence), and [`docs/api-rate-limiting.md`](https://github.com/open-meteo/open-meteo/blob/main/docs/api-rate-limiting.md) **[Doc]**:

| Dimension | Free / Open-Access API | Commercial Standard ($29/mo) | Commercial Professional ($99/mo) |
| :--- | :--- | :--- | :--- |
| **Commercial Use** | ❌ Non-commercial only | ✅ | ✅ |
| **Weighted Quotas** | **600 / min**, **5,000 / hr**, **10,000 / day**, **300,000 / mo** (all enforced simultaneously) | **1M / mo** (no min/hr/day caps) | **5M / mo** (10M+ scalable) |
| **Concurrency** | **1 processing at a time**; **>5 concurrent** (processing + queued) → HTTP `429` (`Too many concurrent requests`, no `Retry-After`) | **2 processing at a time**; **>256 concurrent** → HTTP `429` | **2 processing** (5M/10M; +2 per extra 10M); **>256 concurrent** → HTTP `429` |
| **Quota Scope / Grouping** | **Per public IP address** for direct clients; **per Cloudflare Worker identity** for CF Workers; shared outgoing IPs on Vercel/Netlify/Render risk cross-tenant throttling | Per API key (`customer-api.open-meteo.com`) | Per API key (`customer-api.open-meteo.com`) |
| **Archive / Historical API** | ✅ Included | ❌ **Not included** | ✅ Included |

- **Exact Call Weight Formula**:
  $$\text{weight} = \max\!\left(1,\; \frac{V}{10} \times \max\!\left(1,\; \frac{D}{14}\right)\right)$$
  - **Forecast (`OpenMeteoProvider.swift`)**: $V = 8\text{ hourly} + 2\text{ minutely\_15} = 10$, $D = 4\text{ days}$ → **`1.0` call** (confirmed live via `X-RateLimit-Cost: 1.0`, matching Report 005) **[Live][Doc]**.
  - **Archive (Almanac Scrub)**: $V = 8\text{ hourly}$, so any window up to $D \le 17\text{ days}$ costs **`1.0` call** ($(8/10)\times(17/14) = 0.971 \to 1.0$); a 30-day window costs **`1.714` calls** (confirmed live: `1.7142857`) **[Live]**. Keep Almanac Scrub archive fetches chunked to ≤14 days (e.g., 3–7 day window around the scrubbed date) so every fetch stays at `1.0` call.
  - **Sequential requests**: Because the Free API processes 1 request at a time and rejects >5 concurrent requests per IP, the Web Dial client should fetch weather sequentially (never fire parallel refreshes for 6 saved places at once) and respect `Retry-After` + jitter on `429` / `503` **[Doc]**.
- **License & Non-Commercial Compliance**:
  - **CC BY 4.0 Attribution (mandatory on both Free and Paid tiers)**: Open-Meteo's [Licence](https://open-meteo.com/en/licence) states: *"You must include a link next to any location Open-Meteo data are displayed, for example: `<a href="https://open-meteo.com/">Weather data by Open-Meteo.com</a>`"* plus a link to CC BY 4.0, and [Geocoding API](https://open-meteo.com/en/docs/geocoding-api) requires attributing [GeoNames](https://www.geonames.org/) (CC BY 4.0). Place a crisp, quiet attribution footer inside the Web Dial's info/place drawer and bottom-corner credit link.
  - **Non-Commercial Boundary**: Open-Meteo's [Terms](https://open-meteo.com/en/terms) explicitly allow *"Private or non-profit websites or apps that do not have subscriptions or advertising"* and *"Voluntary donations, including contributions through a tip jar"*, while classifying *"Websites or apps that have subscriptions or display advertisements"* and *"Commercial products or promotional activities"* as commercial.
  - **Implication for PangmiClock**: As long as **Web Dial** is a 100% free, ad-free, open-source standalone web clock with no subscription/paywall, direct Free API use fits Open-Meteo's non-commercial profile. If PangmiClock ships a paid/subscription App Store product and uses Web Dial as a commercial marketing demo, upgrade to Open-Meteo's Commercial API behind a stateless Worker proxy (Professional plan if keeping Archive API enabled; Standard plan if disabling historical weather on commercial web demo) **[Doc][Inferred]**.

### 1.5 Direct Browser Fetch vs. Stateless Edge Cache (Decision Thresholds)

| Traffic / Operational Condition | Direct Browser Fetch (Free API) | Stateless Cloudflare Worker Cache |
| :--- | :--- | :--- |
| **Normal public open-source usage (1 to 100,000+ daily users across distinct IPs)** | **Best.** Every user draws from *their own* IP's 10,000 calls/day & 5-concurrent queue. At 1 refresh / 30 min, one active 24h desk clock uses only **48 calls/day** (0.48% of its IP quota). | **Worse on Free API!** All users collapse into *one* Worker identity sharing 10,000 calls/day and 1 concurrent processing slot (max 5 queued) → breaks under modest multi-city load! |
| **Shared corporate / university / CGNAT IP (>150 concurrent tabs behind 1 NAT IP)** | Could hit 600/min or 5-concurrent queue on simultaneous page loads; mitigated by client `localStorage` caching (15–30 min TTL) + jittered refresh. | Helps *only* if backed by Commercial API or if most users view the same few cities (15-min edge cache deduplicates identical `%.2f` coordinates). |
| **Commercial Customer API required** | **Impossible** — cannot embed billable `apikey` in static client JS. | **Required.** Worker holds `apikey` as a secret, normalizes `lat`/`lon` to `0.02°` (or `0.01°`), caches responses in Cloudflare Cache API (`Cache-Control: public, s-maxage=900`), keeping well below the 2-concurrent / 256-queued API key ceiling. |
| **Mainland China carrier routing issues to `api.open-meteo.com`** | Browser connects directly to Open-Meteo's EU/US origin servers; occasional carrier packet loss or IP blocks reported `[Secondary]`. | Optional Worker on a custom domain proxies `/api/weather` over Cloudflare's backbone (only if field telemetry shows CN failures). |

**Decision for v1**: Ship **100% direct browser fetches** (`fetch()` to Open-Meteo) with aggressive client-side caching (`localStorage`/`IndexedDB`, 15-min freshness TTL for live forecast, indefinite local cache for immutable past archive dates, sequential queue, `Retry-After` backoff). Keep the `WeatherDataProvider` URL configurable via a single build-time env var (`VITE_WEATHER_API_BASE`) so enabling a stateless Cloudflare Worker cache later is a one-line cutover with zero app rewrite **[Inferred]**.

---

## 2. Static Hosting Comparison: Cloudflare (Pages / Workers Static Assets) vs. GitHub Pages

> **Platform evolution note (2026)**: Cloudflare's official [Pages overview](https://developers.cloudflare.com/pages/) now displays a banner: *"For new static sites and full-stack applications, start with Cloudflare Workers."* Cloudflare Workers with [Static Assets](https://developers.cloudflare.com/workers/static-assets/billing-and-limitations/) and [Workers Builds](https://developers.cloudflare.com/workers/ci-cd/builds/configuration/) provides the same free unlimited static serving, Git-connected monorepo builds, and PR previews as Cloudflare Pages, while unifying edge Functions into a first-class Worker. Both Cloudflare options are compared alongside GitHub Pages below **[Doc]**.

| Criterion | Cloudflare Workers Static Assets *(Cloudflare's 2026 default)* | Cloudflare Pages | GitHub Pages |
| :--- | :--- | :--- | :--- |
| **Monorepo `web/` subdirectory build** | **Native.** Dashboard **Root directory = `web`** + **Build watch paths** (only rebuild when `web/` changes) + `npm run build` + `npx wrangler deploy`. | **Native.** Dashboard **Root directory = `web`**, Build command `npm run build`, Output `dist`. | **Actions required.** Branch deploy only allows `/` or `/docs`. Needs custom `.github/workflows/pages.yml` (`actions/upload-pages-artifact` + `actions/deploy-pages`). |
| **Free Bandwidth & Static Requests** | **Unlimited & free** (static asset requests do not consume Worker request quota unless `run_worker_first` matches). | **Unlimited & free** static requests and egress bandwidth. | **100 GB/month soft bandwidth limit**; unspecified rate limits (`429`) on bursts. |
| **Free Build & Size Limits** | 20,000 files / version; 25 MiB max file size; 100 Workers/account; 30-day version retention. | **500 builds/month** (1 concurrent, 20-min timeout); 20,000 files; 25 MiB/file; 100 projects/account. | **1 GB** published site max (1 GB repo rec.); 10-min deploy timeout; 10 builds/hr soft limit (waived for custom Actions). |
| **Custom Domains & Automatic HTTPS** | Custom Domains via Cloudflare zone (automatic TLS, apex + subdomain, full zone TLS/WAF control). | Up to **100 free custom domains/project**, automatic TLS; apex requires Cloudflare DNS zone, subdomain works via CNAME on any DNS. | **1 custom domain/repo**, automatic Let's Encrypt TLS (`<64` char CN limit); apex via 4 `A`/`AAAA` records, subdomain via `CNAME`. |
| **Default URL & Subpath Gotcha** | Root origin (`<worker>.<subd>.workers.dev`). | Root origin (`<project>.pages.dev`). | **Subpath** (`<user>.github.io/<repo>/`) unless using an org/user root repo or custom domain — requires Vite `base` + relative PWA `start_url`/`scope` & Service Worker paths! |
| **PR Preview Deployments** | **Native** (`npx wrangler preview` / Preview URLs per branch). | **Native** (`<hash>.<project>.pages.dev` + `<branch>.<project>.pages.dev`, auto `X-Robots-Tag: noindex`, keeps 100 most recent / 30 days). | **None natively** (one live site per repository; PR previews need third-party branch/artifact workarounds). |
| **Custom HTTP Headers (`Cache-Control`, `Permissions-Policy`, CSP)** | **Full support** via `_headers` file or Worker response headers. | **Full support** via `_headers` (up to 100 rules, 2,000 chars/line) and `_redirects` (2,100 rules). | **Unsupported.** Fixed GitHub/Fastly defaults (10-min `max-age`, no custom `Permissions-Policy` or immutable asset caching). |
| **Terms / Commercial Restrictions** | Commercial & open-source allowed on Free tier. | Commercial & open-source allowed on Free tier. | **Restricted:** ToS forbids hosting an online business, e-commerce, or commercial SaaS. |
| **Mainland China Access** | **No free Mainland PoPs** (Cloudflare China Network via JD Cloud requires Enterprise + ICP filing). Routes via nearby offshore PoPs (HKG/SIN/NRT/LAX). Shared `*.workers.dev` / `*.pages.dev` have mixed reachability in CN **[Secondary]**; **custom domain strongly recommended**. | Same global offshore edge as Workers Static Assets; GreatFire reports `pages.dev` as *"Mixed"* in Mainland China (DNS/packet disruption on shared subdomain) **[Secondary]**. | **No Mainland PoPs** (offshore Fastly CDN). GreatFire reports `github.io` as *"Mixed"* (150 blocked / 802 intermittently disrupted of 1,193 tested URLs) **[Secondary]**. |
| **Optional Edge Cache Upgrade Path** | **Zero migration** — add a `fetch()` handler in the same Worker (`100,000` free req/day, `10 ms` CPU; Paid `$5/mo` = `10M` req/mo). | **Zero migration** — drop `functions/api/*.ts` (Pages Functions share Workers Free `100,000` req/day & `$5/mo` Paid pricing). | **None** — must stand up a separate edge proxy/CDN. |

**Recommendation**: Host `web/` on **Cloudflare** (prefer **Cloudflare Workers with Static Assets** for greenfield alignment with Cloudflare's 2026 guidance, or **Cloudflare Pages** if wanting zero `wrangler.jsonc` boilerplate — both give identical unlimited free static hosting, `_headers` control, `web/` root builds, PR previews, and instant `$0` Worker upgrade path). Attach a dedicated **custom domain** (e.g., `clock.<domain>` or `pangmiclock.<domain>`) before public launch in Mainland China so users avoid shared `*.pages.dev` / `*.workers.dev` domain interference. Keep GitHub Pages only as a trivial zero-account mirror fallback if needed.

---

## 3. Browser APIs for Web Dial

### 3.1 Screen Wake Lock API (`navigator.wakeLock`)

Verified from [MDN Screen Wake Lock API](https://developer.mozilla.org/en-US/docs/Web/API/Screen_Wake_Lock_API), [MDN BCD `api/WakeLock.json`](https://github.com/mdn/browser-compat-data/blob/main/api/WakeLock.json), [WebKit Bug 254545](https://bugs.webkit.org/show_bug.cgi?id=254545), [WebKit Bug 255363](https://bugs.webkit.org/show_bug.cgi?id=255363), and [Safari 18.4 Release Notes](https://developer.apple.com/documentation/safari-release-notes/safari-18_4-release-notes) **[Doc]**:

| Browser / Context | Support Version | Notes & Verified Quirks |
| :--- | :---: | :--- |
| **Chrome / Edge (Desktop & Android)** | **84+** | Full support in secure contexts (HTTPS / `localhost`). |
| **Firefox (Desktop & Android)** | **126+** | Full support in secure contexts. |
| **macOS Safari** | **16.4+** | Works in browser tabs and macOS Dock Web Apps. |
| **iOS / iPadOS Safari (Browser Tab)** | **16.4+** | Works in Safari tabs. iOS 16.4 had a transient-activation bug rejecting `visibilitychange` re-acquire (`WebKit #255363`, fixed in `263382@main` / Safari 16.5+). |
| **iOS / iPadOS Home Screen PWA (Standalone)** | **18.4+** *(broken 16.4–18.3)* | **Critical quirk:** On iOS 16.4–18.3, `navigator.wakeLock.request('screen')` resolves with a `WakeLockSentinel` in standalone PWAs, yet the screen **still dims and locks** (`WebKit #254545` / `rdar://108573133`, because Home Screen Web Apps ran as ViewServices where `UIApplication.idleTimerDisabled` was ignored). **Fixed in iOS/iPadOS 18.4** (2025-03-31). |

**Implementation Contract**:
1. **Requirements**: HTTPS secure context + visible active document (`document.visibilityState === 'visible'`). Default `Permissions-Policy` allowlist is `screen-wake-lock=(self)` — if a future `?embed=1` iframe mode wants Wake Lock across origins, the embedder must pass `allow="screen-wake-lock"` and the host must allow the origin **[Doc]**.
2. **Automatic Release & `visibilitychange` Re-Acquisition**: The browser automatically releases the `WakeLockSentinel` whenever the tab/app becomes hidden, minimized, or the OS enters Low Power / Battery Saver mode; once released, a sentinel cannot be reused **[Doc]**. Track user intent (`keepAwakeEnabled`), listen to `sentinel.addEventListener('release', ...)`, and on `document.addEventListener('visibilitychange', ...)` when `document.visibilityState === 'visible' && keepAwakeEnabled`, call `navigator.wakeLock.request('screen')` inside `try/catch`. If `NotAllowedError` fires (e.g., older iOS 16.4 or transient policy), arm a one-shot `pointerdown`/`keydown` listener to retry cleanly on the user's next tap **[Doc][Inferred]**.
3. **Graceful Degradation (No Video Hack)**: Do **not** fall back to hidden looping `<video>` hacks (NoSleep.js). WebKit Bug 254545 reports confirm silent video playback displays unwanted Now Playing media controls on the iOS Lock Screen and fails to keep iPadOS 18 awake **[Doc]**. Instead:
   - Hide or disable the Keep Awake toggle when `!('wakeLock' in navigator)`.
   - When running in standalone iOS (`window.navigator.standalone === true` or `matchMedia('(display-mode: standalone)')`) on iOS < 18.4 (detectable via UA `OS 1[67]_` / `OS 18_[0-3]`), show a subtle tooltip explaining that Keep Awake in Home Screen mode requires iOS 18.4+ (or opening in Safari / installing the native iOS app).

### 3.2 PWA Manifest, iOS "Add to Home Screen" Quirks, and Offline Service Worker

Verified from [MDN Web App Manifest](https://developer.mozilla.org/en-US/docs/Web/Progressive_web_apps/Manifest), [Apple Safari Web Content Guide](https://developer.apple.com/library/archive/documentation/AppleApplications/Reference/SafariWebContent/ConfiguringWebApplications/ConfiguringWebApplications.html), [WebKit Safe Area Insets](https://webkit.org/blog/7929/designing-websites-for-iphone-x/), [WebKit Storage Policy (2023)](https://webkit.org/blog/14403/updates-to-storage-policy/), and [WebKit ITP 7-Day Storage Cap](https://webkit.org/blog/10218/full-third-party-cookie-blocking-and-more/) **[Doc]**:

#### Manifest & HTML `<head>` Requirements
- **`manifest.webmanifest`** (`Content-Type: application/manifest+json`):
  - `id: "/"`, `start_url: "/"` (or `"."` if ever mirrored to a subpath), `scope: "/"`
  - `display: "standalone"` (optional `display_override: ["window-controls-overlay", "standalone"]` for desktop desk-clock framing)
  - `background_color: "#0A0C10"`, `theme_color: "#0A0C10"` (dark horological void prevents white flash on launch; update `<meta name="theme-color">` dynamically across **Day/Night Transformation** so mobile browser chrome matches the **Sky Dome**)
  - `icons`: `192x192` and `512x512` PNG (`purpose: "any"`) plus a dedicated `512x512` `purpose: "maskable"` icon with safe-zone padding for Android adaptive icons.
- **iOS Safari Home Screen `<head>` Quirks**:
  - `<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">` — required so the **Web Dial** background fills edge-to-edge behind Dynamic Island, notch, and Home indicator; pad interactive HUD controls with `max(16px, env(safe-area-inset-*))` **[Doc]**.
  - `<link rel="apple-touch-icon" sizes="180x180" href="/apple-touch-icon.png">` — iOS still prefers explicit `apple-touch-icon` PNG (no transparency; opaque dark background avoids black halo artifacts).
  - `<meta name="apple-mobile-web-app-capable" content="yes">` + `<meta name="mobile-web-app-capable" content="yes">`, `<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">`, and `<meta name="apple-mobile-web-app-title" content="PangmiClock">` — ensures standalone full-bleed status bar on older and current iOS versions **[Doc]**.
  - Note: Safari iOS does **not** fire `beforeinstallprompt` (Chromium-only); show a quiet, dismissible *"Share → Add to Home Screen"* hint only when iOS Safari is detected and not already standalone (`!navigator.standalone`).

#### Safari Storage Quota & 7-Day Eviction Rules
- **Quota (Safari 17+ / iOS 17+)**: Origin quota is up to **60% of total disk space** (overall 80%), applying identically to both Safari tabs and Home Screen Web Apps — more than enough for PangmiClock's <1 MB app shell + <100 KB weather snapshots **[Doc]**.
- **ITP 7-Day Eviction**: In Safari browser tabs, WebKit's Intelligent Tracking Prevention deletes **all script-writable storage** (`localStorage`, `IndexedDB`, `Cache API`, and **Service Worker registrations**) after **7 days of Safari use without user interaction on the site** **[Doc]**.
- **Home Screen PWA Exemption + Persistence API**: WebKit explicitly exempts Home Screen Web Apps from Safari's 7-day counter (*"Web applications added to the home screen are not part of Safari and thus have their own counter of days of use"*) **[Doc]**. In addition, call `navigator.storage?.persist?.()` once after launch/install — WebKit (Safari 17+) grants persistent mode heuristically for Home Screen Web Apps **[Doc]**.

#### Offline Caching Strategy
- **App Shell (Service Worker Cache API)**: Precache hashed JS/CSS/WASM/icon bundles (`cache-first`, immutable long `Cache-Control` via Cloudflare `_headers`), and serve `index.html` with `stale-while-revalidate` (or `network-first` with immediate offline cache fallback) while serving `sw.js` with `Cache-Control: no-cache` so updates propagate cleanly.
- **Offline Astronomy + Weather State (`localStorage` / `IndexedDB`)**:
  - Offline solar/lunar ephemeris (`astronomy-engine`) and Chinese lunisolar calendar + 24 **Solar Terms** run 100% locally with zero network.
  - Persist the latest `WeatherSnapshot` JSON (~13 KB per saved place) and cached archive windows (~4 KB each) in `localStorage` (or `IndexedDB`) keyed by `%.2f` coordinates + `fetchedAt`. On offline launch, the **Web Dial** immediately renders live civil time, exact **Sky Dome** Day/Night Transformation, **Dial Printing**, and last-known weather (fading weather hints smoothly to neutral horological finish once snapshot age exceeds the staleness window, matching native iOS behavior).

### 3.3 Geolocation & Zero-Key Reverse Geocoding

Verified from [MDN Geolocation `getCurrentPosition()`](https://developer.mozilla.org/en-US/docs/Web/API/Geolocation/getCurrentPosition), [MDN BCD `api/Geolocation.json`](https://github.com/mdn/browser-compat-data/blob/main/api/Geolocation.json), [BigDataCloud Free Reverse Geocode Docs](https://www.bigdatacloud.com/docs/free-api/free-reverse-geocode-to-city-api), and [OSM Nominatim Usage Policy](https://operations.osmfoundation.org/policies/nominatim/) **[Doc]**.

#### Browser Geolocation Rules
- Universally supported across Chrome 5+, Edge 12+, Firefox 3.5+, Safari 5+, iOS Safari ≤3+, and strictly requires a **Secure Context (HTTPS / `localhost`)** (enforced since Chrome 50, Firefox 55, Safari 10) **[Doc]**.
- **Never call on initial page load**: Auto-prompting breaks the zero-friction live demo feel and causes high denial rates (Safari/Chrome remember denials). Trigger `navigator.geolocation.getCurrentPosition()` **only on an explicit user gesture** (e.g., tapping the *"Locate"* button in the place picker).
- **Recommended options**: `{ enableHighAccuracy: false, timeout: 10_000, maximumAge: 300_000 }` — coarse Wi-Fi/cell location resolves fast and preserves mobile battery, which is ideal for 1 km Open-Meteo weather grids (default `timeout` is `Infinity`, which can hang forever if omitted) **[Doc]**.
- **Instant zero-prompt default location**: Read `Intl.DateTimeFormat().resolvedOptions().timeZone` (e.g., `Asia/Shanghai`, `Asia/Taipei`, `America/Los_Angeles`, `Europe/London`) on first load and map it (including legacy IANA aliases like `Asia/Chongqing` → Shanghai/Beijing or `US/Pacific` → San Francisco) to the bundled curated city table. Fallback default if unmapped: Cupertino or Beijing based on `navigator.language` **[Inferred]**.

#### Zero-Key Browser-Safe Reverse Geocoding Options

| Option | Auth / Key | Live CORS | `en` / `zh-Hans` / `zh-Hant` Quality | Policy / Rate Limit / Privacy Tradeoffs | Verdict |
| :--- | :---: | :---: | :--- | :--- | :---: |
| **1. Bundled Nearest-City Lookup (<50 km Haversine)** | None (local) | N/A | Exact curated names in all 3 languages | **Zero network, 100% private, works offline.** Covers ~80%+ of urban users instantly; misses rural/smaller towns. | **Primary Tier 1** |
| **2. BigDataCloud Free Client-Side Reverse Geocode** (`api.bigdatacloud.net` → 307 to `api-bdc.io/data/reverse-geocode-client`) | None | `*` **[Live]** | Verified live **[Live]**: `en` (`Beijing`), `zh-Hans` (`北京市`), `zh-Hant` (`臺北市`, `舊金山`, `東京都`) in ~1.1 ms! | Free under Fair Use Policy: **must** be called client-side directly from browser using live HTML5 Geolocation coords (no server-side/batch/stored coords → HTTP `402`). **Privacy disclosure:** BigDataCloud pairs the request's GPS + IP anonymously to improve its IP geolocation database **[Doc]**. | **Recommended Tier 2** (only when user taps GPS & outside bundled city radius; note in privacy info) |
| **3. OSM Nominatim** (`nominatim.openstreetmap.org/reverse`) | None | `*` **[Live]** | Good multilingual OSM names | **Disqualified for direct browser app:** hard **1 req/sec MAX across the entire website/all users combined**, requires app-identifying `Referer`/`User-Agent`, ODbL attribution, forbids autocomplete & periodic requests, asks apps to proxy/cache **[Doc]**. | **Do NOT use** |
| **4. Coordinate Label Fallback** (`39.90°N, 116.41°E`) | None (local) | N/A | Language-neutral | Zero dependencies, always succeeds offline or if BigDataCloud is unreachable. | **Tier 3 Fallback** |

### 3.4 Cross-OS CJK Serif & Tabular Numeral Typography

#### How Native `DialKit` Uses Fonts (`app/Packages/ClockCore/Sources/DialKit/`) **[Repo]**
- **Chinese `Dial Printing` & Artistic Rim** (`DialRenderer.swift:419,436`, `ArtisticRim.swift:226`): `Font.custom("Songti SC", …).weight(.medium)`.
- **English `Dial Printing`** (`DialRenderer.swift:416,440,444`): `.system(size: …, weight: .medium, design: .serif)` (Apple **New York**; italic for English **Solar Term**).
- **Chapter Ring 5-minute numerals & Keeper temperature plaque** (`DialRenderer.swift:244`, `KeeperCarriage.swift:445`, `KeeperRenderer.swift:782`): `.system(size: …, weight: .medium/.semibold).monospacedDigit()` (lining tabular sans numerals).

#### Primary-Source OS Preinstalled Font Availability Matrix

| Platform | CJK Serif (Songti / Mingti) | CJK Sans Fallback | Latin Horological Serif | Lining Sans (Numerals) | Primary Source |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **macOS** | **`Songti SC`**, **`Songti TC`**, **`STSong`** (`Songti.ttc`, preinstalled) | `PingFang SC`/`TC`, `Hiragino Sans GB` | `ui-serif` (`NewYork.ttf`), `Georgia` | `-apple-system`, `Helvetica Neue` | [Apple System Fonts](https://developer.apple.com/fonts/system-fonts/) + local `/System/Library/Fonts` **[Doc][Local]** |
| **iOS / iPadOS (Safari)** | ⚠️ **`Songti SC` / `Songti TC` / `STSong` are NOT preinstalled** (`iOS downloadable`!). Preinstalled serif: **`Hiragino Mincho ProN`** (`W3`, `W6`) | `PingFang SC`/`TC` (system UI), `Heiti SC`/`TC` | `ui-serif` (New York), `Georgia` | `-apple-system` (SF Pro) | [Apple System Fonts](https://developer.apple.com/fonts/system-fonts/) **[Doc]** |
| **Windows 11** | **`SimSun`** (SC, base OS); **`PMingLiU`** / `MingLiU` (TC, Chinese FOD); `FangSong` (SC FOD) | **`Microsoft YaHei`** (SC, base), **`Microsoft JhengHei`** (TC, base) | `Sitka Display` / `Sitka Text`, `Palatino Linotype`, `Georgia` | `Segoe UI Variable`, `Segoe UI` | [Windows 11 Font List](https://learn.microsoft.com/en-us/typography/fonts/windows_11_font_list) **[Doc]** |
| **Android (AOSP)** | **`Noto Serif CJK`** (`NotoSerifCJK-Regular.ttc` is mapped as `fallbackFor="serif"` for both `lang="zh-Hans"` & `lang="zh-Hant"`) | `Noto Sans CJK` (`NotoSansCJK-Regular.ttc`) | `Noto Serif` (`serif`) | `Roboto` (`sans-serif`) | [AOSP `fonts.xml` L1411–1490](https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/data/fonts/fonts.xml) **[Doc]** |
| **Linux (Desktop)** | `Noto Serif CJK SC`/`TC`, `Source Han Serif SC`/`TC` (distro-dependent) | `Noto Sans CJK SC`/`TC` | `Liberation Serif`, `DejaVu Serif`, `serif` | `Noto Sans`, `Ubuntu`, `sans-serif` | Standard fontconfig / Noto packages |

#### Critical Canvas 2D `tabular-nums` Spec Trap
- **DOM / HTML UI chrome**: `font-variant-numeric: tabular-nums` is universally supported across Chrome/Edge 52+, Firefox 34+, and Safari/iOS Safari 9.1+ ([MDN BCD `font-variant-numeric.json`](https://github.com/mdn/browser-compat-data/blob/main/css/properties/font-variant-numeric.json)) **[Doc]**.
- **HTML5 Canvas 2D (`ctx.fillText`)**: Per [WHATWG HTML §4.12.5.1.5 Text Styles](https://html.spec.whatwg.org/multipage/canvas.html#text-styles), Canvas 2D renders text inside a hypothetical inline box with **only** `direction`, `font`, `font-kerning`, `font-stretch`, `font-variant-caps`, `letter-spacing`, `text-rendering`, `white-space: pre`, and `word-spacing` populated — ***"and with all other properties set to their initial values"*** **[Doc]**.
  - Consequently, **`font-variant-numeric: tabular-nums` and `font-feature-settings: "tnum"` do NOT apply to Canvas 2D `ctx.fillText()`**, even if set via CSS on the `<canvas>` element!
  - Furthermore, `CanvasRenderingContext2D.lang` is only in Chrome 136+, Firefox 151+, and Safari Preview ([MDN BCD `CanvasRenderingContext2D.json`](https://github.com/mdn/browser-compat-data/blob/main/api/CanvasRenderingContext2D.json)) — set the HTML `lang="zh-Hans"` / `"zh-Hant"` / `"en"` attribute directly on `<canvas>` (since `ctx.lang` defaults to `"inherit"` per spec) so CJK serif fallbacks resolve Simplified vs. Traditional glyphs correctly **[Doc]**.
  - **Mitigation for Canvas 2D numerals**:
    1. Avoid `Georgia` for numerals (its default figures are proportional oldstyle). Use system lining sans (`-apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", sans-serif`) for Chapter Ring `05..60` and the **Keeper Carriage** temperature plaque.
    2. For dynamic numeric readouts drawn on Canvas (temperature plaque `-12°`..`38°`, scrub indicators), draw digits in fixed-advance cells using `digitAdvance = Math.max(...'0123456789'.split('').map(d => ctx.measureText(d).width))` so changing digits never jitter horizontally **[Inferred]**.

#### Recommended Zero-KB System Font Stacks (and Optional 20 KB Subset)
- **`Dial Printing` — Simplified Chinese (`zh-Hans`)**:
  ```css
  "Songti SC", "STSong", "Noto Serif CJK SC", "Source Han Serif SC", "SimSun", "Hiragino Mincho ProN", serif
  ```
- **`Dial Printing` — Traditional Chinese (`zh-Hant`)**:
  ```css
  "Songti TC", "Noto Serif CJK TC", "Source Han Serif TC", "PMingLiU", "MingLiU", "Hiragino Mincho ProN", serif
  ```
- **`Dial Printing` — English (`en`)**:
  ```css
  ui-serif, "New York", "Sitka Display", "Palatino Linotype", Georgia, "Noto Serif", serif
  ```
- **Chapter Ring Numerals & Keeper Plaque (Lining Sans)**:
  ```css
  -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", "PingFang SC", "Microsoft YaHei", sans-serif
  ```
- **Optional horological polish (tiny subset, zero multi-MB bloat)**: An exact scan of `app/Packages/ClockCore/Sources/ClockCore/CalendarNames.swift` shows that **all** Gregorian weekdays/months, Chinese lunar months/days, leap prefixes, 24 **Solar Terms**, 10 Stems, 12 Branches, and 12 Zodiac names across **both `zh-Hans` and `zh-Hant` use only 92 unique Hanzi** **[Repo][Local]**. If side-by-side visual review finds iOS Safari's `Hiragino Mincho ProN` (Japanese Kanji glyph forms on characters like `冬`/`春`/`腊`) or Windows `SimSun` too harsh compared to macOS `Songti SC`, a self-hosted WOFF2 subset of SIL OFL **Noto Serif SC/TC** containing those exact 92 Hanzi + ASCII digits/punctuation costs **~15–25 KB** (vs. 15–25 MB full CJK font) and caches permanently in the Service Worker **[Inferred]**.

---

## 4. Open Risks & Follow-Up Verification

1. **Mainland China live carrier test**: GreatFire reports mixed reachability on shared `pages.dev` and `github.io` subdomains `[Secondary]`, and Open-Meteo's origin servers sit in EU/NA `[Doc]`. Test the deployed **custom domain** + live `api.open-meteo.com` fetch from Mainland China mobile/broadband carriers (China Telecom, Unicom, Mobile) before public launch; if `api.open-meteo.com` exhibits packet loss, flip `VITE_WEATHER_API_BASE` to the optional Cloudflare Worker cache.
2. **Commercial transition trigger**: Confirm with product positioning whether Web Dial's native-app link constitutes *"promotional activities"* under Open-Meteo's Terms if/when the iOS app monetizes. If yes, budget for Open-Meteo Professional ($99/mo, required for Historical Archive) behind a 50-line Cloudflare Worker cache, or gate Almanac Scrub historical weather to live-only on the $29/mo Standard plan.
3. **iOS Safari CJK glyph check**: Test `Dial Printing` on a real iPhone in Safari (where `Songti SC` is absent unless previously downloaded) to decide during prototype review whether `Hiragino Mincho ProN` / `serif` suffices or the ~20 KB 92-Hanzi Noto Serif WOFF2 subset is worth bundling.
