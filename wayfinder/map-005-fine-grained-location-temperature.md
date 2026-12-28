---
id: map-005
title: "Fine-Grained Location-Aware Temperature: 15-Minute Resolution, Hourly Visibility, and Live Location Following"
labels:
  - wayfinder:map
status: closed
tracker: local-markdown
---

## Destination

Produce a build-ready design specification (updating `spec/SPEC.md` and `GLOSSARY.md`) and an interactive visual prototype that upgrade PangmiClock from coarse hourly-stepped, stale-location temperature readings to 15-minute/current temperature granularity with visible hourly temperature trends across the **Dial** perimeter, **Telemetry**, and widgets, automatically following the user's location at micro-grid precision (`~0.01°`) under When-In-Use permission.

## Notes

- **Domain**: Meteorological data modeling (Open-Meteo `minutely_15` / `current` / `hourly` + DEM elevation downscaling), iOS 18+ CoreLocation When-In-Use & WidgetKit `NSWidgetWantsLocation`, horological perimeter encoding on the **Chapter Ring**, and shared App Group caching under the 36 calls/day quota.
- **Canonical vocabulary**: Consult `../GLOSSARY.md` (`Dial`, `Main Hands`, `Thermal Spine`, `Temperature Keeper`, `Chapter Ring`, `Forecast Ring`, `Time-Scrubbing`, `Almanac Scrub`). Update `GLOSSARY.md` inline as new terms crystallize (for example, the hourly temperature perimeter arc).
- **Execution boundary**: Plan, don't do. This map ends at a locked, build-ready specification, Swift 6 `ClockCore`/`DialKit` architecture contract, and throwaway visual prototype ready for implementation handoff.
- **Locked product & technical guardrails**:
  - **Temporal granularity**: Combine Open-Meteo `minutely_15` + `current` + `hourly` so live temperature reflects 15-minute/current shifts while future outlook reads cleanly hour by hour. Near-window **Time-Scrubbing** and WidgetKit timeline entries share the same `WeatherReading` resolution so app and widgets agree to the minute.
  - **Numeric precision**: Keep the **Temperature Keeper** feet label as a compact whole degree (`18°`) on the **Dial**; surface `0.1°` precision and active slot timestamp in **Telemetry**.
  - **Hourly temperature visibility**: Encode upcoming `+11h` warmth discreetly along the outer **Chapter Ring** (zero interior sub-dials) and show full hourly temperature strips in **Telemetry** plus Medium / iPad Extra-Large widgets.
  - **Location following**: Stay within `WhenInUse` + `NSWidgetWantsLocation = true` (no Always permission). Close the three existing gaps: foreground/always-on re-location in the app, active location reads inside `DialProvider` timelines, and an explicit "Current Location" row in Settings. Target `0.01°` (`~1.1 km`) micro-grid caching with localized district/city naming in English, Simplified Chinese, and Traditional Chinese.
  - **Codebase baseline verified 2026-12-28**: `OpenMeteoProvider` fetches `hourly` only; `WeatherSnapshot.hour(at:)` steps hourly; `ClockScreen` calls `places.requestLocation()` once in `onAppear` only; `DialProvider` reads cached `SharedPlaces.currentLocation()` without invoking CoreLocation; `SettingsView` omits "Current Location".
- **Skills to consult**: `grilling`, `domain-modeling`, `research`, `prototype`.
- **Build-ready handoff**: [`../spec/SPEC.md`](../spec/SPEC.md) (§4, §6, §7, §8, §9.2) and [`../GLOSSARY.md`](../GLOSSARY.md). Reference prototype: [`../prototypes/036-hourly-temperature/index.html?variant=A`](../prototypes/036-hourly-temperature/index.html?variant=A).

## Decisions so far

<!-- One line per closed ticket: - [<closed ticket title>](link): <one-line gist of the answer> -->
- [Open-Meteo 15-minute, current weather, and elevation-corrected micro-grid API contract](./tickets/031-open-meteo-15min-current-microgrid-research.md): Call weight sums un-deduplicated variables across `hourly`+`minutely_15`+`current` (omit redundant `current`; 10 hourly + 2 `minutely_15` = weight `1.2`, or moving `temperature_2m`/`apparent_temperature` stays `1.0`), 15-min works globally (native HRRR/ICON-D2/AROME or cubic Hermite interpolation, 0 nulls in China), `0.01°` unlocks Copernicus 90 m DEM `-0.65°C/100m` elevation correction, and cached JSON stays `27–46 KB` (`< 100 KB` WidgetKit cap).
- [iOS 18+ CoreLocation When-In-Use, WidgetKit NSWidgetWantsLocation, and reverse geocoding constraints](./tickets/032-ios-widgetkit-location-and-geocoding-research.md): Stay `WhenInUse` + `NSWidgetWantsLocation = true` with `@MainActor` one-shot `CLLocationManager.requestLocation()` (`100 m` accuracy, `3–5 s` widget timeout inside the 15-min widget window, monotonic `updatedAt` App Group writes); use `MKReverseGeocodingRequest` + `MKAddressRepresentations.cityName` (`preferredLocale` per `DialLanguage`, no structured `subLocality` on iOS 26+) with `CLGeocoder` on iOS 18–25 and cell/language caching; degrade `.reducedAccuracy` (~5 km, up to 20 min old) to coarse `0.05°` cache + city-only labels without nagging.
- [Fine-grained temperature data model, 15-minute resolution, fallback, and quota policy](./tickets/033-fine-grained-temperature-data-model-and-quota.md): Weight-neutral `1.0` request split (`8 hourly` + `2 minutely_15` over `-24h..+72h`, `past_minutely_15=100`, `forecast_minutely_15=288`, omit `current`); 15-min floor-step (`floor(t, 900s)`) in `WeatherReading` with `dayRange` from `quarterHours`; stateless `WeatherFace` (no hysteresis); existing 30m/60m refresh & 0–3h/3–12h freshness kept, `HTTP 403` backoff added, optional `quarterHours` preserves legacy/archive cache compatibility.
- [Location-following lifecycle, 0.01° micro-grid cache, place naming, and Settings UX](./tickets/034-location-following-lifecycle-microgrid-cache-and-ux.md): Lifecycle-driven `@MainActor` one-shot `requestLocation()` (`100 m` accuracy, 4 app triggers + WidgetKit 3–5 s timeout reusing fresh `manager.location`, monotonic `updatedAt` `"places.current"` writes); adaptive `0.01°` / `0.05°` (`.reducedAccuracy`) `LocationKey` with `>= 500 m` cell switch, 10-min fast-travel fetch cooldown, and 7-day / 16-cell cache pruning; `preferredLocale`-aligned city names via `MKAddressRepresentations.cityName` (iOS 26+, fixing street-address bug) / `CLPlacemark.locality` (iOS 18–25); pinned Settings "Current Location" row with status subtitle + Telemetry `Updated` row tap-to-refresh.
- [Hourly temperature encoding on the Dial perimeter, Telemetry panel, and Widgets](./tickets/035-hourly-temperature-dial-telemetry-and-widget-encoding.md): Coined **Thermal Arc** in `GLOSSARY.md` (`+1h..+11h` inner-Chapter-Ring `~0.880R` arc radially separate from `0.908R` **Forecast Ring** and clear of `0.928R+` Astrolabe/outer halo; omitted in monochrome/Almanac; 3 variants queued for prototype 036); whole-degree Keeper/widgets vs `0.1°` + 15-min slot in **Telemetry**; responsive 24h scrollable (sheet/landscape) & 6h fixed (portrait row) **Telemetry** strip following Weather/Almanac Scrub; progressive Medium 4h row & iPad Extra-Large 8h strip.
- [Interactive visual prototype of Dial hourly thermal ring and Telemetry/Widget hourly strips](./tickets/036-hourly-thermal-ring-and-strip-visual-prototype.md): Variant A (`Dual-Track Thermal Arc`, `0.880R`) wins ([prototype](../prototypes/036-hourly-temperature/index.html?variant=A)); verified zero rain/thermal occlusion, clean clearance from `0.928R+` Astrolabe Rehaut & outer halo, day underlay / night satin glow / StandBy omission, and crisp vector-glyph Telemetry & Medium/Extra-Large hourly strips across `zh-Hans`/`zh-Hant`/`en`.
- [Reconcile SPEC.md, GLOSSARY.md, and ClockCore/DialKit handoff contract](./tickets/037-reconcile-fine-grained-temperature-spec-and-contract.md): Reconciled all decisions into `spec/SPEC.md` (§4, §6, §7, §8, §9.2) and `GLOSSARY.md`, locking Swift 6 `Sendable` contracts (`QuarterHourTemperature`, `ThermalMark`, weight-`1.0` `8h+2m15` Open-Meteo split, `LocationFetcher`, adaptive `0.01°`/`0.05°` cache, `DialRenderer.drawThermalArc`, Settings/Telemetry/Widget strips) and `ClockCoreTests`/`DialPreview` verification gates.

## Not yet specified

<!-- Empty: all design fog resolved; visual prototype (036) and final spec reconciliation (037) remain. -->

## Out of scope

- Custom backend server or self-hosted weather proxy (continue calling Open-Meteo Commercial directly from device).
- `Always` background location permission, Lock Screen widgets, and Live Activities.
- Government severe-weather alert banners or push notifications.
- Redesigning the six feels-like `KeeperOutfit` tiers/thresholds or modifying **Dial Companions** animation mechanics.
- Production Swift implementation inside `app/` and `app/Packages/ClockCore/` (handed off once this map closes).
