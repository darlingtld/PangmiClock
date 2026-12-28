---
id: "032"
title: "iOS 18+ CoreLocation When-In-Use, WidgetKit NSWidgetWantsLocation, and reverse geocoding constraints"
parent: map-005
labels:
  - wayfinder:research
status: closed
assignee: research-agent
blocked_by: []
---

## Question

Verify from official Apple Developer Documentation, WWDC sessions, and iOS 18–26 SDK headers the exact platform rules and best practices for live location following without requesting `Always` authorization:

- **WidgetKit location reads (`NSWidgetWantsLocation = true`)**: How does a WidgetKit extension safely fetch fresh coordinates inside `AppIntentTimelineProvider.timeline(for:in:)`? Verify `isAuthorizedForWidgetUpdates`, `CLLocationManager.requestLocation()` vs `CLLocationUpdate.liveUpdates()`, execution timeout limits, failure modes when locked/low-power, and safe persistence back to the shared App Group container.
- **Foreground & always-on desk app location**: Under `WhenInUse` authorization only, compare `CLLocationUpdate.liveUpdates(.default)` vs distance-filtered `CLLocationManager` vs periodic one-shot `requestLocation()` (on foreground resume and desk timer). Which APIs work cleanly in Swift 6 strict concurrency, detect ~500 m–1 km movement reliably, and minimize battery draw while the app stays open on a desk or returns from background?
- **Reverse geocoding across iOS 18–26**: Verify `CLGeocoder` vs iOS 26 `MKReverseGeocodingRequest` / `MKAddressRepresentations` for turning coordinates into crisp, localized micro-location labels (district / subLocality / city) in English, Simplified Chinese (`zh-Hans`), and Traditional Chinese (`zh-Hant`), including offline/rate-limit fallback behavior when reverse geocoding fails or is throttled.
- **Permission states & Reduced Accuracy**: Confirm how iOS `CLAccuracyAuthorization.reducedAccuracy` behaves for both the main app and widgets (~5 km coarse area), and how the app/widget should degrade gracefully without nagging prompts.

## Resolution

Verified against official Apple Developer Documentation, WWDC20–26 sessions (10660, 10048, 10180, 10212, 204, 277), Technical Note TN2408, Apple DTS/Frameworks Engineer clarifications, and `iPhoneOS27.3.sdk` headers and `.swiftinterface` files. Full findings and citations: [006-ios-widgetkit-location-and-geocoding.md](../../research/006-ios-widgetkit-location-and-geocoding.md).

### Key Verified Constraints & Decision Inputs

1. **WidgetKit Location (`NSWidgetWantsLocation = true`)**:
   - Under `WhenInUse` (*"While Using the App or Widgets"*), `CLLocationManager.isAuthorizedForWidgetUpdates == true` grants location access only while the parent app is in-use or **within up to 15 minutes of the widget last being viewed** (WWDC21/10048); outside that window, no fix is delivered and the widget must fall back to cached `SharedPlaces.currentLocation()`. WidgetKit grants a **budget-free reload after a significant location change** when the widget is next viewed.
   - Inside `AppIntentTimelineProvider.timeline(for:in:)` (non-`@MainActor` async), use a `@MainActor` one-shot `CLLocationManager` wrapper (requires active `RunLoop`): gate on `isAuthorizedForWidgetUpdates`, reuse a fresh `manager.location` if valid, otherwise call `requestLocation()` at `kCLLocationAccuracyHundredMeters` (`kCLLocationAccuracyKilometer` in Low Power Mode) under a strict **3–5 s** async timeout (`stopUpdatingLocation()` on cancellation). `CLLocationUpdate.liveUpdates(.default)` lacks `desiredAccuracy` control and still needs `CLLocationManager` for widget eligibility/accuracy checks.
   - App Group writes via `UserDefaults(suiteName:)` (`CFPreferences`) and atomic file writes are safe from `0xdead10cc` suspension kills (TN2408). Have the widget write **only** `"places.current"`, guard writes with a monotonic `updatedAt` timestamp + accuracy check, and preserve the previous place `name` if reverse geocoding is skipped or fails.
2. **Foreground & Always-On Desk App Location (`WhenInUse` Only)**:
   - Avoid `CLLocationManager.startUpdatingLocation()` with `pausesLocationUpdatesAutomatically = true` (it does **not** auto-resume after pausing under `WhenInUse`).
   - **Recommended baseline**: One-shot `CLLocationManager.requestLocation()` (`kCLLocationAccuracyHundredMeters`) on cold launch, debounced `scenePhase == .active`, and aligned with the 15–30 min foreground desk refresh loop — lowest desk battery draw (hardware turns off immediately after each fix), naturally Low Power Mode friendly, and shares the WidgetKit helper pattern.
   - **`CLLocationUpdate.liveUpdates(.default)`** (Swift 6 `Sendable` `AsyncSequence`, auto-pauses/resumes via iOS 18+ `update.stationary`) is a viable optional hybrid if sub-minute travel tracking while continuously open is desired, provided it is cancelled outside `scenePhase == .active` and in Low Power Mode, and throttled in software (no `desiredAccuracy`/`distanceFilter` knob).
3. **Reverse Geocoding (iOS 18–26+, `en` / `zh-Hans` / `zh-Hant`)**:
   - `CLGeocoder` and `MKMapItem.placemark` / `MKPlacemark` are **hard-deprecated in iOS 26.0**; `CLPlacemark` is soft-deprecated (`API_TO_BE_DEPRECATED`).
   - **iOS 26+ micro-location gap**: `MKReverseGeocodingRequest` + `MKAddressRepresentations` exposes only `cityName`, `cityWithContext(_:)`, `regionName`, `regionCode`/`region`, and `fullAddress(includingRegion:singleLine:)` — **no structured `subLocality`/district/neighborhood property exists** (confirmed in `MKAddressRepresentations.h` and by Apple DTS).
   - **Fix existing iOS 26 bug in `PlaceStore.swift`**: Replace `item?.name` (which returns street addresses for address-point geocodes) with `item?.addressRepresentations?.cityName` (fallback `cityWithContext(.short)` / `regionName` / `name`), pass `preferredLocale` matching `DialLanguage` (`en`, `zh-Hans`, `zh-Hant`), and isolate `MKReverseGeocodingRequest.mapItems` (`NS_SWIFT_UI_ACTOR`, non-`Sendable` `MKMapItem`) on `@MainActor`.
   - Both `CLGeocoder` (`CLError.network`) and `MKReverseGeocodingRequest` (`MKError.loadingThrottled`) share rate-limited Apple geocoding SPI (<= 1 req/min while moving). Gate requests on quantized cell or language change, cache labels in the App Group, and preserve last valid name on offline/throttle errors.
4. **Reduced Accuracy (`CLAccuracyAuthorization.reducedAccuracy`)**:
   - Snaps coordinates to a ~5 km quantized region center containing the user's true position (~2 km urban, ~5 km typical, 10+ km rural), recomputed only **~4×/hour** (timestamps **up to 20 min old**), inherited identically by WidgetKit.
   - Do **not** set `NSLocationDefaultAccuracyReduced = true` and **never nag** for temporary full accuracy or Settings upgrades. Under `.reducedAccuracy`: use coarser weather cache quantization (e.g., `0.05°` ≈ 5.5 km), accept fixes up to 20–25 min old, display city-level names only (never `subLocality`), and reflect approximate status only subtly in Settings.
