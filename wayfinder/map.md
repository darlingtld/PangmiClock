---
id: map-001
title: "PangmiClock (胖咪时钟): Astronomical-Meteorological Analog Clock (iPhone & iPad)"
labels:
  - wayfinder:map
status: closed
tracker: local-markdown
---

## Destination

Produce a build-ready product and technical specification (backed by throwaway visual prototypes where needed) for an App Store-grade analog clock app on iPhone and iPad, including StandBy and Home Screen widgets, featuring one signature clean dial (weather carried by the hands and the Temperature Keeper, sun and moon in the Sky Dome), offline astronomy, continuous day/night transformation, and frameless Gregorian plus Chinese lunisolar date printing.

## Notes

- **Domain**: Horological mobile app engineering (iOS/iPadOS, WidgetKit, StandBy, Metal/CoreAnimation, meteorology, positional astronomy, Chinese lunisolar calendar).
- **Canonical vocabulary**: Consult `../GLOSSARY.md` before naming dial components; update it inline as new domain terms crystallize.
- **Standing constraints**:
  - Target bar: App Store-grade flagship (offline resilience, battery discipline, 120Hz ProMotion craft, accessibility).
  - Surfaces for v1: Full-screen interactive iPhone/iPad app, StandBy, and Home Screen widgets (WidgetKit).
  - Architecture: Native Swift/SwiftUI + Metal/CoreAnimation; zero custom backend server.
  - Localization: English, Simplified Chinese, and Traditional Chinese in v1.
  - Astronomy & calendar: Full on-device offline solar/lunar ephemeris (sunrise, sunset, civil/nautical/astronomical twilight, solar altitude, moon phase, moonrise/moonset) and full Chinese lunisolar calendar (lunar month/day, leap months, 24 Solar Terms, Gan-Zhi, zodiac).
  - Clean dial composition (user pivot 2026-12-27): **No interior sub-dials or small widgets embedded inside the clock face.** Express weather, celestial state, and calendar cues directly via the clock hands (hour, minute, second) and the full dial background / perimeter.
- **Skills to consult**: `grilling`, `domain-modeling`, `research`, `prototype`.
- **Execution boundary**: Plan, don't do. Resolve decisions and throwaway visual prototypes only; hand off production app coding after this map closes.
- **Build-ready handoff**: [`../spec/SPEC.md`](../spec/SPEC.md), final. Reference prototype: [`../prototypes/015-clean-dial-prototype.html?variant=D`](../prototypes/015-clean-dial-prototype.html).

## Decisions so far

<!-- One line per closed ticket: - [<closed ticket title>](link): <one-line gist of the answer> -->
- [Weather API provider comparison for zero-backend iOS/iPadOS](./tickets/001-weather-api-provider-comparison.md): *(Provider choice overridden to Open-Meteo in 009)* Apple WeatherKit Swift SDK fits zero-backend best (native pressureTrend, zero embedded secrets, 500k free + $50/1M); requires attribution, EULA notice, and China minute-precip gating.
- [iOS/iPadOS WidgetKit, StandBy, and ProMotion rendering constraints](./tickets/002-ios-widgetkit-standby-promotion-constraints.md): Target iOS/iPadOS 18+; tiered ProMotion (120Hz scrubbing, 15-30Hz desk); pure-SwiftUI widgets (30MB cap, no MTKView/private clock SPI, discrete timelines).
- [On-device offline astronomy and Chinese lunisolar calendar algorithms](./tickets/003-offline-astronomy-chinese-lunar-algorithms.md): Embed MIT C Astronomy Engine (<=1' VSOP87/Moon/24 Solar Terms) + thin Swift lunar-tilt & GB/T 33661-2017 Chinese calendar/Gan-Zhi layer; avoid ICU quirks.
- [Signature dial aesthetic and horological visual language](./tickets/004-signature-dial-aesthetic.md): Frameless Contemporary Observatory Instrument dial (porcelain-to-obsidian polarity + Always-Dark option), applied batons, faceted 8Hz hi-beat hands, BGW9 lume, vermilion weather accent, Serif/Songti apertures.
- [Weather complication needle mechanics and meteorological encoding](./tickets/005-weather-complication-needle-mechanics.md): *(Sub-dial layout superseded by 014; 34-case WeatherKit mapping, precipitation threshold, and damped motion retained)* Twin mirrored ~120° recessed Retrograde Arcs at 9h and 3h.
- [Celestial sun/moon representation and day/night dial transformation](./tickets/006-celestial-sun-moon-day-night.md): *(12h sub-disc superseded by 014; true local chi-q Moon orientation and 5-band solar-altitude curve retained)* Unified 12h Celestial Horizon Disc + 5-band solar-altitude curve.
- [Gregorian date and Chinese lunisolar aperture layout and localization](./tickets/007-gregorian-chinese-lunar-apertures.md): *(Boxed 6h window framing superseded by 014; custom EN/zh-Hans/zh-Hant formatting and GB/T 33661-2017 timezone/boundary rules retained)* Dual chamfered 6h Apertures + GB/T 33661-2017 conventions.
- [Interaction model: passive desk timepiece vs interactive time-scrubbing](./tickets/008-interaction-model-desk-vs-scrubbing.md): Zero-chrome idle (4s fade) + 12h/rev Rehaut Time-Scrubbing (-24..+72h weather, +/-1y Almanac Scrub, parked 12h sec, 15s snap-back, CoreHaptics); iPhone Telemetry Sheet & iPad Telemetry Margin + keyboard/trackpad; silent default; charging keep-awake + 1-2pt OLED shift; GPS + 6 cities.
- [Weather API provider selection and offline/freshness contract](./tickets/009-weather-provider-offline-contract.md): Open-Meteo (`/v1/forecast`, 10 hourly vars, -24h..+72h, 29 WMO codes, local 3h pressure trend, no severe alerts, CC BY 4.0 attribution) behind `WeatherDataProvider`; When-In-Use + NSWidgetWantsLocation + MapKit cities; 30m fg / 60m jittered widget App Group cache; 3-tier analog freshness.
- [StandBy and Home Screen WidgetKit degradation and refresh strategy](./tickets/010-standby-widgetkit-degradation.md): 4-family progressive pure-SwiftUI vector Dial widget (no sec hand, StandBy compact date + red Night Mode grayscale + .accented linework); hybrid 1m(30m)+5m(2.5h) public timeline; per-widget city intent & telemetry deep-links.
- [Interactive dial composition and weather-needle prototype](./tickets/011-interactive-dial-prototype.md): *(Superseded by 015 after user rejected embedded sub-dials)* Browser prototype of the earlier sub-dial layout.
- [SwiftUI + Metal rendering, battery, and App Store architecture spec](./tickets/012-swiftui-metal-architecture-spec.md): ClockCore package (4 pure modules) + single DialLayout (constants finalized in 016); pure Canvas + full-screen-only ShaderLibrary; UIUpdateLink tiered ProMotion; iOS 18 target; full a11y + App Store checklist.
- [Monetization model and WeatherKit quota economics](./tickets/013-monetization-and-weatherkit-quota-economics.md): *(Provider reconciled in 016: Pass now funds Open-Meteo Commercial)* Freemium + Observatory Pass + StoreKit 2 + 36 calls/day per-device cap.
- [Clean-dial encoding: hinting weather, sun/moon, and calendar via hands and background](./tickets/014-clean-dial-hands-and-background-encoding.md): Zero sub-dials; metallic Main Hands with central Thermal Spine (temp) + Weather Second Hand counterweight motif (7 WMO sky states); full-dial Sky Dome (9h-3h hairline horizon, open ~0.58R Sun/Moon, <=15% ambient weather); +11h clockwise Chapter Ring Forecast Ring; frameless 6h Dial Printing; neutral offline fade.
- [Clean-dial hands-and-background interactive visual prototype](./tickets/015-clean-dial-hands-background-prototype.md): Variant D wins: the Temperature Keeper automaton on the hour-hand tip (snowman <=2°C, bundled 3-12, content 13-29, melting >=30, gray offline), always upright, 0.105R, plus Thermal Spine, Sky Dome, Forecast Ring, centered 6h printing; twilight ink flip -2.2..-3.1°.
- [Reconcile WidgetKit/StandBy degradation, Metal shaders, and final SPEC.md for clean dial](./tickets/016-reconcile-widgets-and-spec-for-clean-dial.md): Paid Pass on Open-Meteo Commercial (key in binary, 36/day cap); full Keeper on Large/XL, simplified on Small/Medium/StandBy, outline silhouette in red Night Mode; Keeper props carry condition (umbrella, snow, startled, sunglasses); layered vector assets; bodies fade inside printing band; SPEC.md rewritten as final handoff.

## Not yet specified

<!-- Empty: the way to the destination is clear. -->

## Out of scope

- Lock Screen widgets, Live Activities, watchOS, and macOS apps (excluded from v1 surfaces).
- Multi-skin watch-face collections or user-customizable theme marketplaces (v1 commits to one signature dial).
- Custom backend server or weather proxy infrastructure (zero-backend client constraint).
- Full production iOS/iPadOS app implementation (map ends at a build-ready specification and throwaway prototypes).
- Separate text-only Chinese Almanac / Telemetry companion StandBy widget (deferred past v1; v1 ships the single signature Dial widget across Small, Medium, Large, and iPad Extra-Large).
- Severe government weather alerts (Open-Meteo does not offer them).
