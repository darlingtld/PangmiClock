---
id: "052"
title: "Watch standalone weather, WatchConnectivity sync, quota coordination, and Observatory Pass mirroring"
parent: map-008
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "048"
  - "049"
---

## Question

Design and lock the cross-device data architecture between iPhone and Apple Watch (grounded in findings from [watchOS 11+ Always-On Display, SwiftUI Canvas/TimelineView budgets, and ClockCore/DialKit portability](./048-watchos11-always-on-canvas-and-runtime-research.md) and [watchOS 11+ WidgetKit complications, Smart Stack, CLKWatchFaceLibrary (.watchface), and WatchConnectivity sync](./049-watchos-complications-smart-stack-watchface-and-sync-research.md)):

1. **`WatchConnectivity` sync schema and per-device App Group isolation**:
   - Define the exact `updateApplicationContext` payload pushed from iPhone to Watch (language, `HandStyle`, `HandForm`, saved cities, current location cell, Observatory Pass entitlement snapshot, and latest active `WeatherSnapshot` summary/JSON) and Watch-to-iPhone preference conflict rules.
   - Define how Watch App and Watch WidgetKit extension share state inside watchOS's local `group.com.pangmiclock.shared` container and trigger `WidgetCenter.shared.reloadAllTimelines()`.
2. **Standalone Watch weather fetching & shared 36 calls/day quota discipline**:
   - Lock when the Watch fetches Open-Meteo directly (unpaired / iPhone unreachable / cache older than threshold) vs reusing the iPhone-synced snapshot so paired devices never double-fetch and stay comfortably within the 36 calls/day Open-Meteo budget.
   - Lock Watch GPS (`WhenInUse`, `100 m` accuracy, travel cooldown, `.reducedAccuracy` fallback) and Watch complication timeline refresh cadence (`<= 40/day` reload budget).
3. **Observatory Pass entitlement on watchOS**:
   - Lock how StoreKit 2 universal entitlement (`Transaction.currentEntitlements`) works standalone on Watch, how it reconciles with the iPhone-mirrored Pass flag and Debug `GRANT_PASS`, and the exact free-tier offline fallback when unentitled or offline.

## Resolution

Locked the cross-device `WatchConnectivity` sync schema, per-device App Group coordination, shared 36 calls/day quota discipline, Watch GPS lifecycle, and StoreKit 2 **Observatory Pass** contract:

1. **`WatchConnectivity` v1 payload schema & transport routing**:
   - iPhone pushes one versioned `updateApplicationContext` envelope (`v: 1`) containing:
     - `state` (JSON `Data`): iPhone `Settings`, saved cities, `selectedID`, `places.current`, `pass.active` hint, plus iPhone's `quota.day` and `quota.count`.
     - `snapshots` (zlib-compressed JSON `Data`): watch-trimmed `WeatherSnapshot` payloads (**36 hours hourly + 96 quarter-hours**) for at most 2 cells (current location + active selected city, `~2–5 KB` total).
     - `sentAt` (`Date`).
   - When `WCSession.default.isComplicationEnabled` and a fresh forecast lands on iPhone, iPhone also calls `transferCurrentComplicationUserInfo` (within Apple's 50/day cap) to wake the watch in background.
   - Watch activates `WCSession` at launch, hops delegate callbacks to `@MainActor`, writes state/snapshots into the watch's local `group.com.pangmiclock.shared` container, updates `RelevantIntentManager`, triggers `WidgetCenter.shared.reloadAllTimelines()`, and completes every `WKWatchConnectivityRefreshBackgroundTask` once `hasContentPending == false`.
   - Never transfer or fetch the 367-day `/v1/archive` (`~1.9 MB`) on Watch. Watch Digital Crown forecast scrubbing bounds itself to the active snapshot's window (`+36h` when WC-synced, up to `+72h` after a direct Watch Open-Meteo fetch); Watch Almanac Scrub is purely offline astronomy + Gregorian/Chinese lunisolar calendar.
2. **Settings ownership boundary (iPhone-authoritative vs Watch-local)**:
   - **iPhone-authoritative (one-way iPhone → Watch)**: `saved` cities, `language`, `strictBeijingTime`, and `lichunYearBoundary`.
   - **Watch-local overrides (never pushed back to overwrite iPhone/iPad)**: Watch `selectedPlaceID`, `handStyle`, `handForm` (defaulting to `.classic` per ticket 050), and `alwaysDark`.
3. **Shared 36 calls/day Open-Meteo quota & standalone Watch fetching**:
   - **iPhone stays the primary fetcher.** Watch persists WC-delivered snapshots under the exact same `LocationKey` (`0.01°` / `0.05°`) so Watch `WeatherService` satisfies cache checks with zero network calls while paired.
   - Watch fetches Open-Meteo directly **only** when iPhone is unreachable/unpaired or the local snapshot is older than **90 minutes**, bounded by a dynamic Watch daily sub-cap of `min(8, max(0, 36 - syncedPhoneCountForToday))` (flat `8/day` when unpaired or no same-day iPhone count exists), respecting the shared 10-minute travel cooldown and HTTP 403/429/5xx backoff.
4. **Watch GPS (`WhenInUse`) and monotonic `"places.current"` merge**:
   - Watch WidgetKit extension never invokes CoreLocation (reads Watch App Group only).
   - Watch app runs one-shot `CLLocationManager.requestLocation()` (`100 m` accuracy, `WhenInUse`) on foreground launch, debounced `scenePhase == .active`, and `WKApplicationRefreshBackgroundTask` only when away from iPhone or when the cached fix is older than **15 minutes**.
   - Watch fixes and iPhone WC `"places.current"` merge strictly by monotonic `updatedAt` in `SharedPlaces.saveCurrentLocation`, degrading `.reducedAccuracy` to `0.05°` cells with city-only labels (`CLGeocoder` on watchOS 11–25, `MKReverseGeocodingRequest` on watchOS 26+).
5. **StoreKit 2 Observatory Pass verification on watchOS**:
   - Compile `PassStore` directly into `PangmiClockWatch` (`Transaction.currentEntitlements`, `Transaction.updates`, Debug `GRANT_PASS`), mirroring verified state into the watch App Group's `pass.active`.
   - Treat iPhone's WC `pass.active` strictly as an **optimistic unlock hint**: `true` unlocks weather immediately while StoreKit syncs, whereas a WC `false` never downgrades a locally verified watch entitlement.
   - Keep subscription purchase checkout (`SubscriptionStoreView`) on iPhone; expose only a quiet **"Restore Purchases"** (`AppStore.sync()`) action inside Watch Settings.
