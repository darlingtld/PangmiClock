---
id: "034"
title: "Location-following lifecycle, 0.01° micro-grid cache, place naming, and Settings UX"
parent: map-005
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "032"
  - "033"
---

## Question

Informed by [iOS 18+ CoreLocation When-In-Use, WidgetKit NSWidgetWantsLocation, and reverse geocoding constraints](./032-ios-widgetkit-location-and-geocoding-research.md) and [Fine-grained temperature data model, 15-minute resolution, fallback, and quota policy](./033-fine-grained-temperature-data-model-and-quota.md), lock how PangmiClock follows the user's location and updates weather across all surfaces:

- **App & widget location trigger matrix**: Define exact re-location triggers for cold launch, foreground resume (`scenePhase == .active`), always-on desk sessions, and WidgetKit `DialProvider` timeline refreshes under `WhenInUse` + `NSWidgetWantsLocation = true` (including reduced-accuracy handling).
- **Spatial quantization & travel quota guardrails**: Lock the `LocationKey` grid size (`0.01°` ~1.1 km vs adaptive), minimum displacement threshold before refetching, fast-travel throttling (car/train/flight) so a commute never burns the 36 calls/day cap, and cache cleanup for old visited cells.
- **Localized micro-place naming**: Lock what the top-bar chrome and widget/Telemetry header display (e.g., district + city vs district only in `en` / `zh-Hans` / `zh-Hant`, fallback when geocoding fails or is offline).
- **Settings & City Switcher UX**: Define the explicit "Current Location" selector in Settings, active checkmark, permission/denied status feedback, and one-tap return from a saved city to live GPS tracking.

## Resolution

Locked the `WhenInUse` + `NSWidgetWantsLocation = true` location-following lifecycle, adaptive micro-grid caching, localized reverse geocoding across iOS 18–26+, and Settings/Telemetry UX (grounded in [006-ios-widgetkit-location-and-geocoding.md](../../research/006-ios-widgetkit-location-and-geocoding.md)):

### 1. App & Widget Location Trigger Matrix (One-Shot `requestLocation()`)
- **Main app (`PlaceStore`)**: `@MainActor` one-shot `CLLocationManager.requestLocation()` at `kCLLocationAccuracyHundredMeters` (`kCLLocationAccuracyKilometer` when `isLowPowerModeEnabled == true`) on four triggers—turning location hardware off immediately after each fix for optimal desk battery life:
  1. Cold launch (`ClockScreen.onAppear` once authorized).
  2. Foreground resume (`scenePhase == .active`: immediately if backgrounded `> 30 s`, otherwise debounced `>= 60 s` since last accepted fix).
  3. Always-on desk refresh loop: runs immediately before the 30-minute `refreshWeather()` tick so a moved iPad fetches weather for its new cell in the same cycle.
  4. Explicit user action: selecting "Current Location" in Settings or tapping manual refresh in **Telemetry**.
- **WidgetKit (`DialProvider.timeline`)**: Only when configured for `.currentLocation` (skipped for fixed saved cities and `context.isPreview == true`) and `manager.isAuthorizedForWidgetUpdates == true`:
  - First reuse fresh OS-cached `manager.location` (`< 5 min` for `.fullAccuracy`, `< 20 min` for `.reducedAccuracy`) with zero radio wake.
  - Otherwise execute a `@MainActor` one-shot `requestLocation()` (`100 m` accuracy; in Low Power Mode prefer cached `SharedPlaces.currentLocation()` or `1 km` with a shorter timeout) under a strict **3–5 s** async timeout calling `stopUpdatingLocation()` on cancellation.
  - Outside the 15-minute widget in-use window or on timeout/error, fall back silently to cached `SharedPlaces.currentLocation()`.
- **Cross-process App Group write guard**:
  - Widget writes **only** `"places.current"` (never saved cities, selection, or settings).
  - Extend `SharedPlaces.Place` with backward-compatible optional fields (`updatedAt: Date?`, `isReducedAccuracy: Bool?`, `nameLanguage: DialLanguage?`).
  - Persist only when `existing == nil`, `newFix.timestamp > existing.updatedAt`, or within `60 s` while upgrading `.reducedAccuracy` → `.fullAccuracy`. Never overwrite a valid `name` with `""`.

### 2. Adaptive Spatial Quantization, Fast-Travel Quota Guardrails & Cache Hygiene
- **Adaptive `LocationKey`**:
  - `.fullAccuracy` (`horizontalAccuracy <= 1500 m`): quantize to **`0.01°` (~1.11 km)**, unlocking Open-Meteo's 90 m Copernicus DEM terrain lapse-rate downscaling.
  - `.reducedAccuracy` (or `horizontalAccuracy > 1500 m`): automatically quantize to **`0.05°` (~5.5 km)**, accept OS fixes up to `25 min` old, and never prompt or nag for full accuracy (`NSLocationDefaultAccuracyReduced` stays omitted/false).
- **Displacement & fast-travel throttling**:
  - Accept a cell change only when real displacement is **`>= 500 m`** and crosses into a new quantized `LocationKey` cell.
  - For GPS "Current Location" cross-cell moves, enforce a **10-minute minimum network fetch cooldown** across cells (if the destination cell already has a fresh on-disk cache, serve it immediately at zero quota cost), preventing car/train/flight commutes from exhausting the 36 calls/day cap.
- **Travel cache pruning**:
  - Automatically prune `wx_*.json` (and `-archive.json`) files that belong to neither `places.current` nor any saved city when unused for **> 7 days**, keeping at most **16** recent extra cells (LRU by modification date).

### 3. Localized Place Naming (`en` / `zh-Hans` / `zh-Hant`) & iOS 26 Fix
- **Consistent city-level naming across iOS 18–26+** (while underlying weather retains `0.01°` + 90 m DEM microclimate precision):
  - **iOS 26+**: `@MainActor` `MKReverseGeocodingRequest(location:)` with `preferredLocale` set from `settings.language` (`en`, `zh-Hans`, `zh-Hant`); read `item.addressRepresentations?.cityName` (fallback `cityWithContext(.short)` → `regionName` → `address?.shortAddress` → `item.name`), fixing the existing `PlaceStore.swift:122` street-address bug.
  - **iOS 18–25**: `CLGeocoder().reverseGeocodeLocation(loc, preferredLocale:)` reading `locality` (fallback `subAdministrativeArea` → `administrativeArea` → `country` → `name`).
- **Rate-limit & offline resilience**:
  - Geocode only when the quantized cell changes or `settings.language` differs from the cached `nameLanguage` (capped at `2–3 s` timeout inside widgets). Cache `(cell, language) → (name, timeZoneID)` in the App Group.
  - On `MKError.loadingThrottled`, `CLError.network`, offline, or timeout: preserve the previous valid `name` when within `10 km` and matching language; otherwise keep coordinates + local timezone, display localized `"Current Location"` fallback, and retry on the next online foreground cycle with backoff.

### 4. Settings & Telemetry UX
- **Pinned "Current Location" row in `SettingsView`**: Top row of `Cities` always shows **"Current Location" / "当前位置" / "目前位置"** with a shared active checkmark alongside the up to 6 saved cities, giving one-tap return to live GPS tracking.
- **Calm authorization subtitle**:
  - Precise authorized: localized city name.
  - Reduced accuracy: `City · Approximate` / `地名 · 大致位置` / `地名 · 大約位置`.
  - Denied / restricted: localized disabled note plus a calm "Open Settings" action (`UIApplication.openSettingsURLString`).
- **Telemetry manual refresh**: Tapping the `Updated` (`更新时间` / `更新時間`) row in **Telemetry** triggers a one-shot location re-check + `refreshWeather(force: true)` obeying the existing 5-minute cooldown, keeping the **Dial** strictly zero-chrome.
