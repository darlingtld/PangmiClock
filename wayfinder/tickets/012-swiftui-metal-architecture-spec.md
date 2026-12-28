---
id: "012"
title: "SwiftUI + Metal rendering, battery, and App Store architecture spec"
parent: map-001
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "002"
  - "003"
  - "008"
  - "009"
  - "010"
---

## Question

Synthesize the technical architecture for the build-ready specification, grounded in [iOS/iPadOS WidgetKit, StandBy, and ProMotion rendering constraints](./002-ios-widgetkit-standby-promotion-constraints.md), [On-device offline astronomy and Chinese lunisolar calendar algorithms](./003-offline-astronomy-chinese-lunar-algorithms.md), [Interaction model: passive desk timepiece vs interactive time-scrubbing](./008-interaction-model-desk-vs-scrubbing.md), [Weather API provider selection and offline/freshness contract](./009-weather-provider-offline-contract.md), and [StandBy and Home Screen WidgetKit degradation and refresh strategy](./010-standby-widgetkit-degradation.md). Settle:

- Shared module boundaries between the full-screen app and WidgetKit extension (ephemeris engine, Chinese calendar engine, weather cache via App Group, shared dial geometry model).
- SwiftUI + Metal layer split (which layers are static cached textures vs Metal real-time shaders vs lightweight vector overlays) and ProMotion frame-rate scaling for battery and thermal discipline.
- Minimum deployment target (iOS/iPadOS version) driven by WeatherKit, StandBy, SwiftUI ShaderLibrary, and WidgetKit APIs.
- Accessibility contract (VoiceOver spoken readout of time + weather hands + sun/moon + Gregorian/lunar date, Reduce Motion, Increase Contrast).
- App Store readiness checklist (entitlements, privacy manifest, location purpose strings, offline launch guarantee).

## Resolution

Locked the full technical architecture and produced the consolidated build-ready handoff at [../../spec/SPEC.md](../../spec/SPEC.md):

1. **Module structure**: One Swift Package **`ClockCore`** (app + WidgetKit extension) with four pure UI-free modules — `EphemerisEngine` (Astronomy Engine C + Swift solar/lunar/twilight), `LunisolarEngine` (GB/T 33661-2017 Chinese calendar / Solar Terms / Gan-Zhi), `DialGeometry` (validated prototype constants), `WeatherSnapshot` (Codable App Group cache). UI layers bind to `ClockCore`, never leak into it.
2. **Shared geometry**: Single `DialLayout(radius:)` value type consumed verbatim by app + widget (arcs `±0.44R`/`0.205R`, 240° center-facing fans; disc `-0.47R`/`0.175R`, horizon `0.55·clamp(-alt/62)`; apertures `+0.46R`; hand tail `0.055R`; numerals only 1,2,4,5,7,8,10,11h). Only per-family composition diverges.
3. **Canvas vs Metal**: Entire dial renders in pure SwiftUI `Canvas` (single source). Metal `ShaderLibrary` strictly as full-screen-only cosmetic `.colorEffect`/`.layerEffect` (hand glint, Day/Night grade, horizon/lume bloom); disabled in widgets. Day/Night grade: altitude computed once per frame on CPU at `targetTimestamp`, passed as a `Float` uniform, reused for the disc horizon — no GPU astronomy, grade and disc never disagree.
4. **ProMotion pacing**: One `UIUpdateLink`, tiered `preferredFrameRateRange` (80-120Hz scrub / 24-30Hz sweep / 10-15Hz-or-1Hz nightstand), `targetTimestamp` sampling, discrete thermal profile switching (bloom off first, never frame-by-frame), OS 60Hz Low Power cap honored, `CADisableMinimumFrameDurationOnPhone = true` on iPhone.
5. **Threading**: Per-frame altitude/phase synchronously on main (sub-ms, safe at 120Hz); per-day Solar Terms / lunar structure / Gan-Zhi on a background task cached in a `DayEphemeris` value, re-derived at local midnight. No astronomy blocks the 8ms frame budget.
6. **Widget timeline**: `TimelineProvider` generates all 60 entries through the same `ClockCore` modules (EphemerisEngine per timestamp + App Group WeatherSnapshot + DialLayout) so widget frames match the live app exactly.
7. **Deployment target**: iOS 18.0 / iPadOS 18.0, no iOS 17 fallback (native `WidgetAccentedRenderingMode`, `Shader.compile(as:)`, `UIUpdateLink`).
8. **Accessibility**: Single VoiceOver rotor summary + per-complication focusable elements at 12h/9h/3h/6h; Reduce Motion (1Hz tick, no glint/bloom/inertia); Increase Contrast (flat plate, heavier strokes); same summary on widgets.
9. **App Store readiness**: WeatherKit + App Groups + When-In-Use entitlements; minimal `PrivacyInfo.xcprivacy`; offline-first cold launch; Apple Weather mark + `legalPageURL` + ADPLA Attachment 8 EULA; age rating 4+.

**Deliverable**: [spec/SPEC.md](../../spec/SPEC.md) consolidates every locked decision from tickets 004-012 into the single build-ready handoff.
