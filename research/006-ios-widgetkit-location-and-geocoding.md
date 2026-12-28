# Research Report 006: iOS 18–26+ CoreLocation When-In-Use, WidgetKit `NSWidgetWantsLocation`, and Reverse Geocoding Constraints

- **Ticket**: `wayfinder/tickets/032-ios-widgetkit-location-and-geocoding-research.md`
- **Date**: 2026-12-28
- **Scope**: Platform rules, Swift 6 concurrency ergonomics, battery discipline, reverse geocoding localization (`en`, `zh-Hans`, `zh-Hant`), and reduced-accuracy degradation for live location following in PangmiClock (iOS/iPadOS 18.0 deployment target, Swift 6.0, `WhenInUse` + `NSWidgetWantsLocation = true` only — no `Always` authorization).
- **Primary Sources**: Official Apple Developer Documentation (`developer.apple.com`), WWDC Session Transcripts (WWDC20/10660, WWDC21/10048, WWDC23/10180, WWDC24/10212, WWDC25/204, WWDC26/277), Apple Technical Note TN2408, Apple DTS/Frameworks Engineer forum clarifications, and local Apple `iPhoneOS27.3.sdk` headers and `.swiftinterface` files.

---

## Executive Summary & Decision Inputs

1. **WidgetKit Location (`NSWidgetWantsLocation = true`)**:
   - Eligibility (`CLLocationManager.isAuthorizedForWidgetUpdates == true`) does **not** guarantee a fresh location fix on every reload. Under `WhenInUse` (*"While Using the App or Widgets"*), iOS considers a widget "in use" for **up to 15 minutes after the widget was last viewed** (or while the containing app is in-use). Outside that window, location requests fail/return nothing even when `isAuthorizedForWidgetUpdates` is `true`; WidgetKit also grants a **budget-free reload after a significant location change**, deferred until the user next views the widget.
   - Inside `AppIntentTimelineProvider.timeline(for:in:)` (which runs off-main on Swift's cooperative pool), use a `@MainActor` one-shot `CLLocationManager` wrapper (active `RunLoop` required) rather than `CLLocationUpdate.liveUpdates(.default)`: check `isAuthorizedForWidgetUpdates`, reuse a fresh `manager.location` if available, request `desiredAccuracy = kCLLocationAccuracyHundredMeters` (or `kCLLocationAccuracyKilometer` in Low Power Mode) via `requestLocation()`, and enforce a strict **3–5 s** async timeout (`stopUpdatingLocation()` on cancellation) because WidgetKit's timeline execution deadline is dynamic and unannounced.
   - App Group writes via `UserDefaults(suiteName:)` (`CFPreferences`) or atomic flat-file writes (`options: .atomic`) are cross-process safe without `0xdead10cc` lock risks (TN2408). To prevent stale overwrites, the widget must write **only** `"places.current"`, gate writes on a monotonic `updatedAt` timestamp (and accuracy check), and preserve the existing place name if reverse geocoding is skipped or fails.
2. **Foreground & Always-On Desk App Location (`WhenInUse` Only)**:
   - Currently `PlaceStore.requestLocation()` fires only in `ClockScreen.onAppear` — missing `scenePhase == .active` foreground returns and always-on desk updates.
   - For a stationary desk timepiece that also follows travel when open, **one-shot `CLLocationManager.requestLocation()` (`kCLLocationAccuracyHundredMeters`) triggered on cold launch, debounced `scenePhase == .active`, and the 15–30 min foreground desk refresh loop** delivers the lowest desk battery draw (radios shut off immediately after each fix), zero `pausesLocationUpdatesAutomatically` dead-end bugs, and full Low Power Mode friendliness.
   - **`CLLocationUpdate.liveUpdates(.default)`** (iOS 17+/18+) is cleaner in Swift 6 (`Sendable` `AsyncSequence`, built-in automatic stationary pause/resume via `update.stationary`), and catches ~500 m movement immediately while open in a car/train, **but** exposes no `desiredAccuracy` or `distanceFilter` knob and spins up higher-precision positioning while moving. A clean option if sub-minute travel tracking while foregrounded is desired is running `liveUpdates(.default)` **only** while `scenePhase == .active && !isLowPowerModeEnabled` with software distance/time throttling, or sticking to the periodic one-shot model for maximum battery discipline.
3. **Reverse Geocoding Across iOS 18–26+ (`en`, `zh-Hans`, `zh-Hant`)**:
   - `CLGeocoder` and `MKMapItem.placemark` / `MKPlacemark` are **hard-deprecated in iOS 26.0** (`CLGeocoder.h`, `MKMapItem.h`); `CLPlacemark` is **soft-deprecated** (`API_TO_BE_DEPRECATED`).
   - **Critical iOS 26+ API gap**: `MKReverseGeocodingRequest` (iOS 26+) returns `MKMapItem` whose `MKAddressRepresentations` exposes **only** `cityName`, `cityWithContext` / `cityWithContext(_:)`, `regionName`, `regionCode`/`region`, and `fullAddress(includingRegion:singleLine:)` — there is **no structured `subLocality`, `neighborhood`, or `district` property** on `MKAddressRepresentations`, `MKAddress`, or `GeoToolbox.PlaceDescriptor`.
   - **Existing bug in `app/App/PlaceStore.swift:122`**: On iOS 26+, the current code reads `item?.name`, which for an address-point reverse geocode is typically a street address (e.g., `"1 Apple Park Way"`), **not** a city name — and it omits `preferredLocale`. Switching to `item?.addressRepresentations?.cityName` (fallback `cityWithContext(.short)` / `regionName` / `name`) with `request.preferredLocale` matched to `DialLanguage` (`en`, `zh-Hans`, `zh-Hant`) fixes this cleanly.
   - **Rate limits & offline fallback**: Both `CLGeocoder` (`CLError.network`) and `MKReverseGeocodingRequest` (`MKError.loadingThrottled`) are per-app rate-limited on the same underlying SPI (Apple recommends <= 1 request/min while moving, only after significant distance). Gate reverse geocoding on quantized cell change or `DialLanguage` change, cache `(cell, language) -> (name, timeZoneID)` in the App Group, and on offline/throttle errors preserve the last valid name (never overwrite with `""`).
4. **`CLAccuracyAuthorization.reducedAccuracy` (~5 km Coarse Area)**:
   - CoreLocation quantizes reduced-accuracy fixes to a region center containing the user's true position (~2 km dense urban, **~5 km typical**, 10+ km rural), recomputed only **~4 times/hour** (locations may be **up to 20 minutes old**). Widgets inherit the parent app's `accuracyAuthorization`.
   - **Never nag** for temporary full accuracy or Settings upgrades. Do **not** set `NSLocationDefaultAccuracyReduced = true` (keep standard prompt so users can opt into precise micro-location or toggle Precise off in one tap).
   - When `.reducedAccuracy` is active: quantize weather cache keys more coarsely (e.g., `0.05°` ≈ 5.5 km rather than claiming `0.01°` precision), relax staleness checks to >= 20–25 min, display city-level labels only (never district/neighborhood), and avoid pretending street-level DEM elevation precision.

---

## 1. WidgetKit Location Reads (`NSWidgetWantsLocation = true`)

### 1.1 Info.plist & Permission Model

To read location inside a WidgetKit extension without requesting `Always` authorization ([Accessing location information in widgets](https://developer.apple.com/documentation/widgetkit/accessing-location-information-in-widgets); [NSWidgetWantsLocation](https://developer.apple.com/documentation/bundleresources/information-property-list/nswidgetwantslocation)):

- **Widget extension `Info.plist`**: `<key>NSWidgetWantsLocation</key><true/>` (already configured in `app/project.yml` -> `Widget-Info.plist`). *(Note: WWDC21/10048's spoken transcript refers to `NSWidgetUsesLocation`, which is a verbal slip; the actual key enforced by iOS is `NSWidgetWantsLocation`.)*
- **Containing app `Info.plist`**: `<key>NSLocationWhenInUseUsageDescription</key>` (already configured in `App-Info.plist` and localized for `en`, `zh-Hans`, `zh-Hant`).
- **No prompts from widgets**: A widget extension cannot display location authorization prompts; authorization always derives from the parent app ([WWDC20/10660 — What's new in location](https://developer.apple.com/videos/play/wwdc2020/10660/)).
- **Widget extension prompt**: When the user adds a widget whose extension declares `NSWidgetWantsLocation = true`, iOS prompts whether to extend the app's location authorization to widgets. Once granted under `WhenInUse`, Settings > Privacy & Security > Location Services displays **"While Using the App or Widgets"** ([isAuthorizedForWidgetUpdates](https://developer.apple.com/documentation/corelocation/cllocationmanager/isauthorizedforwidgetupdates)).

### 1.2 `isAuthorizedForWidgetUpdates` & the 15-Minute In-Use Window

Verified from `iPhoneOS27.3.sdk` (`CoreLocation.framework/Headers/CLLocationManager.h:245-258`) and [WWDC21/10048 — Principles of great widgets](https://developer.apple.com/videos/play/wwdc2021/10048/):

```objc
// iPhoneOS27.3.sdk: CoreLocation.framework/Headers/CLLocationManager.h:258
@property (nonatomic, readonly, getter=isAuthorizedForWidgetUpdates) BOOL authorizedForWidgetUpdates API_AVAILABLE(ios(14.0), macos(11.0)) API_UNAVAILABLE(watchos, tvos);
```

| User Setting | `isAuthorizedForWidgetUpdates` | When Widget Can Resolve Fresh Location |
|---|---|---|
| **Never** / **Not Determined** | `false` | Never. Do not request location; use cached `SharedPlaces.currentLocation()` or saved city. |
| **While Using the App** (user declined widget extension) | `false` | Only while the containing app itself is foreground / in-use (WWDC21/10048). |
| **While Using the App or Widgets** | `true` | While the containing app is in-use **AND** for **up to 15 minutes after the widget was last viewed** (WWDC21/10048; `CLLocationManager.h:252`: *"within a few minutes of having been seen"*). |
| **Always** | `true` | Always (not requested by PangmiClock). |

**Critical operational rule**: When WidgetKit performs a background timeline reload more than ~15 minutes after the widget was last onscreen, `isAuthorizedForWidgetUpdates` remains `true`, **but CoreLocation will refuse/withhold location delivery** because the widget is no longer considered "in use" ([Accessing location information in widgets](https://developer.apple.com/documentation/widgetkit/accessing-location-information-in-widgets)). Code must treat "eligible (`isAuthorizedForWidgetUpdates == true`) but no fix returned" as a **normal fallback condition** (reuse the cached `SharedPlaces.currentLocation()`), distinct from `isAuthorizedForWidgetUpdates == false` (permission withheld).

**Budget-free significant-location-change reloads**: For widgets with `NSWidgetWantsLocation = true`, WidgetKit automatically grants a **budget-free timeline reload** after a significant location change occurs ([Keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date)). Crucially, WWDC21/10048 clarifies that this reload does **not** necessarily fire immediately at the moment of movement — it fires **the next time the user views the widget**, precisely so the widget is back inside its 15-minute in-use window and can resolve fresh coordinates.

### 1.3 `AppIntentTimelineProvider.timeline(for:in:)` Exact Flow: `requestLocation()` vs `CLLocationUpdate.liveUpdates()`

In `iPhoneOS27.3.sdk` (`WidgetKit.framework/Modules/WidgetKit.swiftmodule/arm64e-apple-ios.swiftinterface:1447-1458`), `AppIntentTimelineProvider.timeline(for:in:)` is a non-isolated `async` method:

```swift
public protocol AppIntentTimelineProvider {
    func placeholder(in context: Self.Context) -> Self.Entry
    func snapshot(for configuration: Self.Intent, in context: Self.Context) async -> Self.Entry
    func timeline(for configuration: Self.Intent, in context: Self.Context) async -> WidgetKit.Timeline<Self.Entry>
}
```

Because `timeline(for:in:)` executes on Swift's cooperative thread pool (not guaranteed to be the main thread), `CLLocationManager`'s threading contract is critical ([CLLocationManager Overview](https://developer.apple.com/documentation/corelocation/cllocationmanager)):

> *"Core Location calls the methods of your delegate object using the `RunLoop` of the thread on which you initialized the `CLLocationManager` object. That thread must itself have an active `RunLoop`, like the one found in your app's main thread."*

Allocating `CLLocationManager` on a cooperative background worker thread (which has no running `RunLoop`) or letting the manager deallocate before the delegate fires causes delegate callbacks to silently never arrive ([Apple Developer Forums 654678](https://developer.apple.com/forums/thread/654678), [658686](https://developer.apple.com/forums/thread/658686)).

#### Comparison inside `timeline(for:in:)`

| Criterion | `@MainActor` `CLLocationManager.requestLocation()` | `CLLocationUpdate.liveUpdates(.default)` |
|---|---|---|
| **Official WidgetKit guidance** | Explicitly recommended in [WWDC21/10048](https://developer.apple.com/videos/play/wwdc2021/10048/) & [Accessing location information in widgets](https://developer.apple.com/documentation/widgetkit/accessing-location-information-in-widgets) | Not specifically documented for WidgetKit extensions; designed for app foreground/background streams with session-recreation semantics ([WWDC23/10180](https://developer.apple.com/videos/play/wwdc2023/10180/), [WWDC24/10212](https://developer.apple.com/videos/play/wwdc2024/10212/)) |
| **Eligibility & accuracy check** | Direct on same instance (`isAuthorizedForWidgetUpdates`, `accuracyAuthorization`) | Still requires instantiating `CLLocationManager` to check `isAuthorizedForWidgetUpdates` and `accuracyAuthorization` |
| **Cached zero-latency fix** | `manager.location` returns OS-cached fix immediately if fresh (`CLLocationManager.h:376`) | Always starts stream; yields first update asynchronously |
| **Coarse accuracy control (speed)** | Full control: `kCLLocationAccuracyHundredMeters` or `kCLLocationAccuracyKilometer` resolves fast via Wi-Fi/cell (WWDC21/10048 explicitly advises coarse accuracy for faster widget resolution) | **No `desiredAccuracy` or `distanceFilter` knob** (`LiveConfiguration` only selects activity profile `.default`, `.fitness`, etc.) `[Inferred / To confirm]` exact fix latency of `.default` indoors in a widget |
| **In-use failure signal** | Delegate receives `didFailWithError` (`CLError.locationUnknown` / `.denied`) or times out | Delivers diagnostic `CLUpdate` with `insufficientlyInUse == true` or `locationUnavailable == true` (iOS 18+, `CLLocationUpdater.h:99-116`) — fast failure without waiting for timeout |
| **Swift 6 strict concurrency** | Needs small `@MainActor` helper class (`NSObject`, `CLLocationManagerDelegate`) bridging `withTaskCancellationHandler` + `CheckedContinuation` | Native `Sendable` `AsyncSequence`, no `RunLoop` requirement |
| **Shutdown guarantee** | One-shot (`requestLocation()` stops automatically after 1 fix or error; call `stopUpdatingLocation()` on timeout/cancel) | Stops automatically when breaking out of `for try await` / cancelling `Task` |

**Recommended WidgetKit Flow**:
1. **Only fetch for "Current Location" widgets**: If the user configured a fixed saved city via `DialWidgetIntent`, skip CoreLocation entirely. Also skip live location in `snapshot(for:in:)` when `context.isPreview == true` (widget gallery preview must return immediately from cache).
2. **Gate on `isAuthorizedForWidgetUpdates`**: Instantiate a `@MainActor` one-shot fetcher holding `CLLocationManager`. If `!manager.isAuthorizedForWidgetUpdates`, immediately fall back to `SharedPlaces.currentLocation()`.
3. **Check `manager.location` first**: Read `manager.accuracyAuthorization`. If `manager.location` is non-nil, `horizontalAccuracy >= 0`, and its `timestamp` is fresh (e.g., `< 5 min` for `.fullAccuracy`, `< 20 min` for `.reducedAccuracy`), use it immediately without activating radios!
4. **Otherwise call `requestLocation()` with coarse accuracy + strict timeout**:
   - Set `desiredAccuracy = ProcessInfo.processInfo.isLowPowerModeEnabled ? kCLLocationAccuracyKilometer : kCLLocationAccuracyHundredMeters` (ignored by OS if `.reducedAccuracy`, per [accuracyAuthorization](https://developer.apple.com/documentation/corelocation/cllocationmanager/accuracyauthorization)).
   - Race `requestLocation()` against a **3–5 second** `Task.sleep` deadline via `withTaskGroup`; on timeout or cancellation, call `manager.stopUpdatingLocation()` and fall back to cached `SharedPlaces.currentLocation()`.
5. **Conditional reverse geocode**: Only invoke reverse geocoding if the new coordinate crosses into a new micro-grid cell (or differs from the cached coordinate by e.g. >= 500 m, or the cached `name` is empty / wrong `DialLanguage`), capped at a **2–3 second** timeout. On failure, keep the previous `name` if nearby.

### 1.4 Execution Timeout, Locked State, and Low Power Mode

- **Execution timeout / deadline**: Apple does **not** publish a fixed wall-clock second limit for `timeline(for:in:)`. An Apple Frameworks Engineer explicitly confirmed on the Developer Forums: *"there's a limit depending on the device condition"* ([Apple Developer Forums 728821](https://developer.apple.com/forums/thread/728821)), and [Making network requests in a widget extension](https://developer.apple.com/documentation/widgetkit/making-network-requests-in-a-widget-extension) warns that *"widgets can only access limited resources and a request may not have enough time to complete before the system halts the widget extension."* `[Inferred / To confirm]` Typical `chronod` timeline deadlines are commonly observed around ~15–30 seconds on unlocked devices and tighter under thermal/power pressure; budgeting **<= 4–5 s for location + <= 2–3 s for conditional reverse geocoding + <= 5–8 s for Open-Meteo** keeps the entire timeline well inside safe bounds while staying far under the **30 MB Jetsam ceiling** (`research/002-ios-widgetkit-standby-promotion.md`).
- **Passcode-locked device**:
  - Standard App Group files and `UserDefaults(suiteName:)` default to `FileProtectionType.completeUntilFirstUserAuthentication`, which remains readable and writable while the device is locked after first unlock since boot ([completeUntilFirstUserAuthentication](https://developer.apple.com/documentation/foundation/fileprotectiontype/completeuntilfirstuserauthentication)). Do **not** add `NSFileProtectionComplete` to the App Group or widget target unless full placeholder redaction while locked is intended ([WWDC21/10048](https://developer.apple.com/videos/play/wwdc2021/10048/)).
  - While locked, Home Screen widgets are unseen (unless shown on Lock Screen / StandBy), so the 15-minute widget in-use window commonly expires; `requestLocation()` will time out or return `CLError.locationUnknown`. Always fall back cleanly to cached `SharedPlaces.currentLocation()`.
- **Low Power Mode (`ProcessInfo.processInfo.isLowPowerModeEnabled`)**:
  - Low Power Mode reduces CPU/GPU performance and pauses or delays discretionary background refreshes and networking ([Responding to power notifications](https://developer.apple.com/documentation/xcode/responding-to-power-notifications); [isLowPowerModeEnabled](https://developer.apple.com/documentation/foundation/processinfo/islowpowermodeenabled)). Apple explicitly advises apps to reduce network frequency and stop/curtail location updates in Low Power Mode.
  - In `DialProvider.timeline(for:in:)`: when `isLowPowerModeEnabled` is `true`, prefer `manager.location` (OS-cached fix) or cached `SharedPlaces.currentLocation()`, or use `kCLLocationAccuracyKilometer` with a shorter timeout (e.g., 2–3 s) rather than forcing GPS acquisition.

### 1.5 Safe Cross-Process App Group Persistence (`SharedPlaces.Place`)

Currently `SharedPlaces.swift` stores JSON-encoded `Place` in `UserDefaults(suiteName: "group.com.pangmiclock.shared")` under separate keys (`"places.current"`, `"places.saved"`, `"places.selected"`, `"settings"`), and `SharedStore.swift` stores weather cache files with `Data.write(to:options: .atomic)`.

Verified from [Technical Note TN2408: Accessing Shared Data from an App Extension and its Containing App](https://developer.apple.com/library/archive/technotes/tn2408/_index.html), [WWDC26/277 — WidgetKit foundations](https://developer.apple.com/videos/play/wwdc2026/277), and [EXC_CRASH (SIGKILL) — `0xdead10cc`](https://developer.apple.com/documentation/xcode/sigkill):

- **Crash safety (`0xdead10cc`)**: Apple explicitly warns that iOS suspends app extensions aggressively; holding a POSIX file lock, `NSFileCoordinator` lock, or open SQLite write transaction in a shared App Group container across suspension triggers immediate `SIGKILL` with termination reason `0xdead10cc`. Conversely, **`CFPreferences` (`UserDefaults(suiteName:)`)** and **atomic flat-file safe saves (`Data.write(to:options: .atomic)`)** are explicitly recommended by TN2408 as safe across suspension without lock-induced kills.
- **Logical consistency & race prevention when BOTH app and widget write `"places.current"`**:
  1. **Key isolation (already good)**: Widget must **only** write `"places.current"` (never `"places.saved"`, `"places.selected"`, or `"settings"`), eliminating cross-field clobbering.
  2. **Monotonic timestamp + quality guard (gap to close)**: `SharedPlaces.Place` currently lacks `updatedAt: Date` and accuracy metadata (`isReducedAccuracy: Bool` or `horizontalAccuracy: Double`). Without a timestamp check, a background widget resolving a 15-minute-old reduced-accuracy fix could overwrite a 10-second-old full-accuracy fix written by the main app. Persist only when:
     - `existing == nil`, OR
     - `newFix.timestamp > existing.updatedAt`, OR
     - `newFix.timestamp >= existing.updatedAt - 60` AND `newFix` is full-accuracy while `existing` was reduced-accuracy.
  3. **Never clobber a valid name with `""`**: If reverse geocoding times out or fails offline in the widget, carry forward `existing.name` (when within ~5–10 km of `existing`) rather than writing an empty string.
  4. **Backward-compatible `Codable`**: Make any newly added fields (`updatedAt: Date?`, `isReducedAccuracy: Bool?`, `nameLanguage: DialLanguage?`) optional with `decodeIfPresent` defaults so existing persisted payloads decode seamlessly (matching `SharedPlaces.Settings`'s existing pattern).

---

## 2. Foreground & Always-On Desk App Location Under `WhenInUse` Only

### 2.1 Current Gaps in PangmiClock

In the current codebase (`app/App/ClockScreen.swift:89-102`, `app/App/ClockModel.swift:120-137`, `app/App/PlaceStore.swift:28-66`):
- `PlaceStore.requestLocation()` is called **only once** inside `ClockScreen.onAppear`.
- `ClockModel.handleScenePhase(_:)` runs on `scenePhase == .active`, but **never refreshes location** when returning from background (e.g., after commuting to another district).
- The 30-minute foreground desk loop (`ClockScreen.swift:97-102`) only calls `model.refreshWeather()` against the *stale* `places.active`.
- `manager.desiredAccuracy` is set to `kCLLocationAccuracyKilometer`, which can deliver ~1 km jitter around `0.01°` (`~1.11 km`) micro-grid cell boundaries.
- **Confirmed non-goals**: Do **not** add `UIBackgroundModes: location`, `allowsBackgroundLocationUpdates = true`, `CLBackgroundActivitySession`, or `requestAlwaysAuthorization()`. Staying strictly `WhenInUse` prevents the intrusive blue status-bar background pill and preserves privacy/battery ([Requesting authorization to use location services](https://developer.apple.com/documentation/corelocation/requesting-authorization-to-use-location-services)).

### 2.2 Detailed Comparison of `WhenInUse` Foreground Strategies

Verified from `iPhoneOS27.3.sdk` (`CoreLocation.swiftinterface:234-312`, `CLLocationManager.h:292-323, 592-630`, `CLLocationUpdater.h:23-180`, `CLServiceSession.h`), [WWDC23/10180](https://developer.apple.com/videos/play/wwdc2023/10180/), [WWDC24/10212](https://developer.apple.com/videos/play/wwdc2024/10212/), and [Getting the current location of a device](https://developer.apple.com/documentation/corelocation/getting-the-current-location-of-a-device):

| Dimension | Option A: `CLLocationUpdate.liveUpdates(.default)` (scoped to `scenePhase == .active`) | Option B: Distance-filtered `CLLocationManager.startUpdatingLocation()` (`100m` accuracy, `500m` filter) | Option C: One-shot `CLLocationManager.requestLocation()` (`100m` accuracy) on launch + `scenePhase == .active` + 15–30 min desk timer |
|---|---|---|---|
| **Swift 6 strict concurrency** | **Best**: `CLLocationUpdate` and `CLLocationUpdate.Updates` are `Sendable` (`CoreLocation.swiftinterface:234, 297`); clean `for try await` inside a single `Task` with zero `NSObject` / delegate boilerplate. *(Note: `Updates.Iterator` is intentionally non-`Sendable`, and `CLServiceSession.Diagnostic` is non-`Sendable`, so iterate inside one actor/task.)* | **Boilerplate**: `CLLocationManager` is non-`Sendable`; requires `NSObject` + `CLLocationManagerDelegate` with `nonisolated` callbacks hopping to `@MainActor`. | **Moderate**: Same `@MainActor` `CLLocationManager` delegate pattern (already exists in `PlaceStore`), and directly reusable with the WidgetKit one-shot fetcher. |
| **Authorization prompt control** | **Implicit `CLServiceSession(.whenInUse)`**: Iterating `liveUpdates()` automatically triggers the When-In-Use prompt if `.notDetermined` unless `NSLocationRequireExplicitServiceSession = true` is set in `Info.plist` ([WWDC24/10212](https://developer.apple.com/videos/play/wwdc2024/10212/)). | Explicit: `requestWhenInUseAuthorization()` called only when desired. | Explicit: `requestWhenInUseAuthorization()` called only when desired (and never called in background). |
| **Battery on a desk (iPad open for hours)** | **Good once settled**: CoreLocation detects stationary state on a desk, emits `update.stationary == true` (iOS 18+, replacing deprecated `isStationary`), and **automatically powers down / pauses updates** until movement resumes (WWDC23/10180). However, initial settle + occasional motion jitter can wake GPS since `.default` has no coarse accuracy cap. | **Trap**: With `pausesLocationUpdatesAutomatically = true`, Apple docs explicitly warn that once paused, **it does NOT auto-resume** — your app must manually restart updates ([pausesLocationUpdatesAutomatically](https://developer.apple.com/documentation/corelocation/cllocationmanager/pauseslocationupdatesautomatically)). With `false`, radios stay active continuously on a desk. | **Best (near-zero duty cycle)**: Each `requestLocation()` wakes Wi-Fi/cell for ~1–3 seconds at `kCLLocationAccuracyHundredMeters`, delivers 1 fix, and **immediately turns location hardware completely off** (`CLLocationManager.h:611-629`). Over an 8-hour desk session at 15–30 min cadence = ~16–32 brief Wi-Fi lookups total. |
| **Detecting ~500 m–1 km movement** | **Immediate (<10–30 s)** while app is open and moving (e.g., train/car/walk); also catches movement immediately upon returning to foreground when task restarts. Must throttle updates in software (e.g. ignore < 500 m) because `.default` streams frequently while moving. | **Immediate** once distance >= `500 m` **unless** `pausesLocationUpdatesAutomatically` previously fired and silently killed updates. | **Immediate on foreground return** (`scenePhase == .active`, with e.g. 60 s debounce); **within timer period (15–30 min)** if the app stays continuously onscreen while moving. |
| **Radio power while moving with app open** | **Higher**: `.default` offers no `desiredAccuracy` ceiling; may engage full GPS while moving (`[Inferred / To confirm]` exact radio policy of `.default`). | **Lower**: Capped at `kCLLocationAccuracyHundredMeters` (Wi-Fi/cell preferred over full GPS per Apple's power-saving docs). | **Lowest**: Periodic Wi-Fi/cell bursts only; never holds continuous GPS lock. |
| **Low Power Mode compatibility** | Must cancel the `liveUpdates` task when `isLowPowerModeEnabled` turns `true` (per Apple power docs). | Must stop updates on Low Power Mode. | Naturally compatible — skip or widen desk timer (e.g., 30–60 min) and use `kCLLocationAccuracyKilometer` when `isLowPowerModeEnabled == true`. |

### 2.3 Engineering Verdict for PangmiClock

- **Avoid Option B (`startUpdatingLocation` + `pausesLocationUpdatesAutomatically`)**: Its non-auto-resuming pause behavior under `WhenInUse` creates silent stale-location bugs, and turning auto-pause off wastes battery on a desk.
- **Recommended Primary Architecture — Option C (Lifecycle-driven one-shot `requestLocation()`)**:
  - `desiredAccuracy = kCLLocationAccuracyHundredMeters` (sufficiently tighter than the `0.01°` ≈ 1.11 km micro-grid without forcing GPS cold-starts; falls back cleanly to `kCLLocationAccuracyKilometer` in Low Power Mode).
  - Trigger on:
    1. **Cold launch** (`onAppear` / initial setup, once authorized).
    2. **Foreground resume** (`scenePhase == .active`, debounced e.g. >= 60 s since last fix, or immediately if returning after > 30 s in background).
    3. **Always-on desk timer**: aligned with the 15–30 min weather refresh loop (fetch location *before* calling `refreshWeather()`, so a moved iPad fetches weather for its new cell in the same cycle!).
    4. **Manual user action** (e.g., tapping "Current Location" in Settings).
- **Optional Enhancement — Hybrid with `CLLocationUpdate.liveUpdates(.default)`**:
  - Only worth considering if PangmiClock specifically wants **real-time <1 minute movement detection while continuously open on a car dashboard / train tray**. Even then, cancel the stream whenever `scenePhase != .active` or `ProcessInfo.processInfo.isLowPowerModeEnabled == true`, ignore updates within `< 500 m` of the last accepted location, and still keep a `CLLocationManager` (or check `update.accuracyLimited`) to track `accuracyAuthorization`.
  - Note on `update.stationary`: On iOS 18+, use `update.stationary` (not `update.isStationary`, which is deprecated in `CoreLocation.swiftinterface:238-242`). On `CLLocationUpdate`, also handle the iOS 18+ diagnostic properties (`authorizationDenied`, `authorizationDeniedGlobally`, `authorizationRestricted`, `locationUnavailable`, `accuracyLimited`, `insufficientlyInUse`) rather than looping blindly on `update.location == nil` ([WWDC24/10212](https://developer.apple.com/videos/play/wwdc2024/10212/)).

---

## 3. Reverse Geocoding Across iOS 18–26+ (`en`, `zh-Hans`, `zh-Hant`)

### 3.1 Deprecation Status & Exact SDK Interfaces (`iPhoneOS27.3.sdk`)

Verified directly from local Apple SDK headers and [WWDC25/204 — Go further with MapKit](https://developer.apple.com/videos/play/wwdc2025/204/):

| API | SDK Header Path (`iPhoneOS27.3.sdk`) | Status on iOS 26+ | Notes |
|---|---|---|---|
| `CLGeocoder` | `CoreLocation.framework/Headers/CLGeocoder.h:22` | **Hard-deprecated** (`ios(5.0, 26.0)`, `"Use MapKit"`) | Required on iOS 18–25 (`#available` fallback); emits deprecation warnings if called unguarded on iOS 26+. |
| `CLPlacemark` | `CoreLocation.framework/Headers/CLPlacemark.h:27` | **Soft-deprecated** (`ios(5.0, API_TO_BE_DEPRECATED)`) | No compiler warning yet; WWDC25/204 explicitly calls it "soft-deprecating `CLPlacemark`". `NS_SWIFT_SENDABLE`. |
| `MKPlacemark` / `MKMapItem.placemark` | `MapKit.framework/Headers/MKPlacemark.h:15`, `MKMapItem.h:28` | **Hard-deprecated** (`ios(6.0, 26.0)`) | Replaced by `MKMapItem.location`, `.address`, and `.addressRepresentations`. |
| `MKReverseGeocodingRequest` | `MapKit.framework/Headers/MKReverseGeocodingRequest.h:13-29` | **Current (iOS 26.0+)** | Failable `init?(location:)` (returns `nil` for invalid coordinates); `var preferredLocale: Locale?`; async `var mapItems: [MKMapItem] { get async throws }`. |
| `MKAddressRepresentations` | `MapKit.framework/Headers/MKAddressRepresentations.h:12-52` | **Current (iOS 26.0+)** | Only populated on `MKMapItem`s returned by MapKit APIs (not user-instantiable). |
| `MKAddress` | `MapKit.framework/Headers/MKAddress.h:12-23` | **Current (iOS 26.0+)** | `fullAddress: String`, `shortAddress: String?` (e.g., street address + city). |
| `GeoToolbox.PlaceDescriptor` | `GeoToolbox.framework/Modules/GeoToolbox.swiftmodule/arm64e-apple-ios.swiftinterface` | **Current (iOS 26.0+)** | Place-reference interchange type (`commonName`, `address`, `coordinate`, `deviceLocation`); does **not** perform reverse geocoding or expose district/subLocality fields. |

### 3.2 Exact Properties Compared: Micro-Location (`district`/`subLocality`) vs City Name

Verified from `CLPlacemark.h:76-89`, `MKAddressRepresentations.h:30-50`, `MKAddress.h:20-21`, [WWDC25/204](https://developer.apple.com/videos/play/wwdc2025/204/), and Apple DTS Engineer Ed Ford ([Apple Developer Forums 795687](https://developer.apple.com/forums/thread/795687)):

| Granularity | iOS 18–25 (`CLPlacemark`) | iOS 26+ (`MKMapItem` / `MKAddressRepresentations`) |
|---|---|---|
| **City** | `locality` (e.g., `"Cupertino"`, `"北京市"`, `"台北市"`) | `addressRepresentations?.cityName` (e.g., `"Cupertino"`) |
| **City + State/Region context** | Manual formatting of `locality` + `administrativeArea` / `country` | `addressRepresentations?.cityWithContext` (default `.automatic`, e.g., `"Cupertino, CA"`, `"Paris, France"`) or `cityWithContext(.short)` (omits country) / `cityWithContext(.full)` (always includes country) |
| **District / Neighborhood** | **`subLocality`** (e.g., `"Mission District"`, `"海淀区"`, `"信義區"`) and `subAdministrativeArea` (county, e.g., `"Santa Clara"`) | **NOT EXPOSED** as a structured property on `MKAddressRepresentations`, `MKAddress`, or `MKMapItem`! Confirmed by SDK headers (`MKAddressRepresentations.h`) and Apple DTS Engineer Ed Ford (Forum 795687). |
| **State / Province** | `administrativeArea` (e.g., `"CA"`) | Embedded opaquely inside `cityWithContext` / `fullAddress`; no standalone property. |
| **Country / Region** | `country` + `isoCountryCode` | `addressRepresentations?.regionName` (e.g., `"United States"`) + `regionCode` / `region: Locale.Region?` (e.g., `"US"`). |
| **Street / Full Address** | `thoroughfare`, `subThoroughfare`, `postalAddress` | `address?.shortAddress` (street + city), `address?.fullAddress`, `addressRepresentations?.fullAddress(includingRegion:singleLine:)` |
| **Time Zone** | `placemark.timeZone` | `mapItem.timeZone` |
| **Water / Remote Point** | `inlandWater`, `ocean`, `name` | `addressRepresentations?.cityName` may be `nil`; WWDC25/204 notes `address?.shortAddress` / `fullAddress` / `regionName` / `name` may hold a brief 1-line description (e.g., ocean name). |

**Critical finding for `PlaceStore.swift` (existing bug)**:
In `app/App/PlaceStore.swift:120-126`:
```swift
if #available(iOS 26, *) {
    let item = try? await MKReverseGeocodingRequest(location: loc)?.mapItems.first
    return (item?.name ?? "", item?.timeZone)
}
```
WWDC25/204 explicitly notes that an `MKMapItem` from `MKReverseGeocodingRequest` *"only contains information about the address point"* — so `item?.name` typically returns a **street address** (e.g. `"1 Apple Park Way"` or a street name), NOT a crisp city label! It also ignores `DialLanguage` because `preferredLocale` is not set.

**Localization in `en`, `zh-Hans`, and `zh-Hant`**:
- Both APIs accept an explicit `preferredLocale: Locale?`:
  - iOS 26+: `request.preferredLocale = locale` (`MKReverseGeocodingRequest.h:20`; [preferredLocale](https://developer.apple.com/documentation/mapkit/mkreversegeocodingrequest/preferredlocale)).
  - iOS 18–25: `CLGeocoder().reverseGeocodeLocation(loc, preferredLocale: locale)` (`CLGeocoder.h:34`).
- Pass `Locale(identifier: "en")`, `Locale(identifier: "zh-Hans")`, or `Locale(identifier: "zh-Hant")` matching PangmiClock's `settings.language` (`DialLanguage`) so that when a user switches the dial language in Settings independently of iOS system language, the location label matches the dial script!
- **Design decision input for micro-location labels (`district` vs `city`)**:
  - **Apple-aligned path (recommended for iOS 26+ forward compatibility)**:
    - On **iOS 26+**: Use `item.addressRepresentations?.cityName` as the primary crisp dial/settings label (falling back to `cityWithContext(.short)` -> `regionName` -> `address?.shortAddress` -> `item.name`). Apple DTS Engineer Ed Ford explicitly warns against parsing/concatenating raw address strings manually due to international formatting subtleties ([Apple Developer Forums 795687](https://developer.apple.com/forums/thread/795687)).
    - On **iOS 18–25** (`CLPlacemark`): Prefer `subLocality` + `locality` only if a product-level district label is desired (taking care to deduplicate when `subLocality == locality` or in Chinese direct-administered municipalities like Beijing/Shanghai where `locality` and `administrativeArea` can match `[Inferred / To confirm]` exact server payload per municipality), OR use `locality ?? subAdministrativeArea ?? administrativeArea ?? country ?? name` for visual consistency across iOS 18–26+.
    - *Note*: If PangmiClock requires district-level micro-location names (e.g., `"海淀区"` / `"Mission District"`) **even on iOS 26+**, the only Apple-first-party property holding `subLocality` today is the deprecated `CLPlacemark` (`CLGeocoder` or `item.placemark.subLocality`, both hard-deprecated in iOS 26 — `[Inferred / To confirm]` whether `MKReverseGeocodingRequest`'s `MKMapItem.placemark` continues populating `subLocality` in iOS 26/27). Relying on a hard-deprecated property risks future breakage; using `MKAddressRepresentations.cityName` on iOS 26+ is the clean, supported Apple contract.

### 3.3 Swift 6 Concurrency Gotcha on `MKReverseGeocodingRequest`

Verified in `iPhoneOS27.3.sdk` (`MapKit.framework/Headers/MKReverseGeocodingRequest.h:14, 27` and `MKMapItem.h:22`):
```objc
- (void)getMapItemsWithCompletionHandler:(NS_SWIFT_UI_ACTOR void (^)(NSArray<MKMapItem *> * _Nullable mapItems, NSError * _Nullable error))completionHandler NS_SWIFT_ASYNC_NAME(getter:mapItems());
```
- `MKReverseGeocodingRequest`, `MKMapItem`, `MKAddress`, and `MKAddressRepresentations` are **NOT** marked `NS_SWIFT_SENDABLE`, while `getMapItemsWithCompletionHandler:` carries `NS_SWIFT_UI_ACTOR` (`@MainActor`).
- Under Swift 6 strict concurrency (`SWIFT_VERSION = "6.0"` in `app/project.yml`), mark the reverse-geocoding helper `@MainActor` (or isolate the request creation + `await request.mapItems` + property extraction on `@MainActor`) and return only `Sendable` value types `(name: String, timeZoneID: String?)`.

### 3.4 Rate Limits, Throttling, and Offline Fallback

- **`CLGeocoder` official rate-limit contract** ([CLGeocoder](https://developer.apple.com/documentation/corelocation/clgeocoder)):
  - Rate-limited per app; exceeding the limit returns `CLError.Code.network` (`CLError.h:21`).
  - Apple's official rules:
    1. Send at most one geocoding request per user action; reuse prior results for the same location.
    2. When updating automatically while moving, geocode **only after significant distance AND reasonable time** (*"you should not send more than one geocoding request per minute"*).
    3. Do **not** geocode when the user will not see the result immediately (inactive/background).
  - Offline capability: requires network for detailed placemark names; `CLGeocoder` caches enough locally to sometimes return localized `country` and `ISOcountryCode`.
- **`MKReverseGeocodingRequest` rate-limit contract**:
  - Confirmed by Apple DTS Engineer Kevin Elliott ([Apple Developer Forums 795522](https://developer.apple.com/forums/thread/795522)) and an Apple MapKit Frameworks Engineer ([Apple Developer Forums 786947](https://developer.apple.com/forums/thread/786947)) to use the **same underlying rate-limited geocoding SPI** (`GEOErrorDomain`, observed in iOS 26 logs at ~50 requests / 60 s burst, undocumented and subject to change).
  - Exceeding the limit returns `MKError.Code.loadingThrottled` (`MapKit.framework/Headers/MKTypes.h:26`).
- **Required Fallback & Caching Strategy for PangmiClock**:
  1. **Spatial + language cache key**: Only trigger a reverse-geocode request when the quantized location cell changes (e.g., moved >= 500 m–1 km from the last geocoded coordinate) OR `settings.language` changed since the cached label was fetched. Never re-geocode on stationary 15–30 min desk ticks or identical-cell widget reloads.
  2. **Shared App Group label cache**: Store the geocoded `(name, nameLanguage, timeZoneID)` alongside `"places.current"` (or a tiny LRU map of recent cells) so the widget and app never double-geocode the same location.
  3. **Graceful error/offline fallback**: On `CLError.network`, `CLError.geocodeFoundNoResult`, `MKError.loadingThrottled`, `MKError.serverFailure`, `MKError.placemarkNotFound`, or timeout:
     - **If within ~5–10 km of the previously cached `current` place** (and same language): **keep the existing `name` and `timeZoneID`** while still updating `latitude`/`longitude` so astronomy and weather refresh immediately!
     - **If moved far away (or first-ever fix offline)**: keep `timeZoneID = TimeZone.current.identifier` and leave `name` empty (or display a clean localized fallback like formatted coordinates / `"Current Location"` in Settings), marking the place as needing a geocode retry on the next foreground/online cycle (with exponential backoff on `loadingThrottled` / `CLError.network`).

---

## 4. `CLAccuracyAuthorization.reducedAccuracy` Behavior & Graceful Degradation

### 4.1 Verified Platform Mechanics (App & WidgetKit)

Verified directly from `iPhoneOS27.3.sdk` (`CoreLocation.framework/Headers/CLLocationManager.h:82-96, 231-243`, `CLLocationUpdater.h:118-127`), [WWDC20/10660 — What's new in location](https://developer.apple.com/videos/play/wwdc2020/10660/), [WWDC24/10212 — What's new in location authorization](https://developer.apple.com/videos/play/wwdc2024/10212/), and [accuracyAuthorization](https://developer.apple.com/documentation/corelocation/cllocationmanager/accuracyauthorization):

```objc
// iPhoneOS27.3.sdk: CoreLocation.framework/Headers/CLLocationManager.h:90-95
// Location estimates will have a horizontalAccuracy on the order of about 5km.  To achieve the
// reduction in accuracy, CoreLocation will snap location estimates to a nearby point which represents
// the region the device is in.  Furthermore, CoreLocation will reduce the rate at which location
// estimates are produced.  Applications should be prepared to receive locations that are up to 20
// minutes old.
CLAccuracyAuthorizationReducedAccuracy
```

Key verified facts:
1. **Quantized region snapping (NOT random noise)**: CoreLocation snaps the reported coordinate to the center of a quantized region that **contains the user's true position** (WWDC20/10660). Typical radius is **~5 km** (~2 km in dense urban areas, ~10+ km in rural areas). Snapping respects international borders, **but may snap into a neighboring city** when cities are close together.
2. **Throttled cadence (~4×/hour)**: Reduced-accuracy locations are recomputed roughly **4 times per hour (every 15–20 minutes)**; apps and widgets must accept `CLLocation.timestamp` values **up to 20 minutes old** without discarding them as stale (`CLLocationManager.h:93-94`).
3. **API behavior**:
   - `desiredAccuracy` settings finer than `kCLLocationAccuracyReduced` have no effect ([accuracyAuthorization](https://developer.apple.com/documentation/corelocation/cllocationmanager/accuracyauthorization)).
   - Duplicate reduced-accuracy fixes are suppressed when the snapped region has not changed (WWDC20/10660).
   - `locationManagerDidChangeAuthorization(_:)` fires whenever **either** `authorizationStatus` **or** `accuracyAuthorization` changes (`CLLocationManagerDelegate.h:168`).
   - In `CLLocationUpdate.liveUpdates()`, `update.accuracyLimited == true` signals that further updates will be suspended for ~15–20 minutes under accuracy limitation (`CLLocationUpdater.h:122-127`; WWDC24/10212).
   - Region monitoring (`CLCircularRegion` / `CLMonitor`) and beacon ranging are disabled (unused by PangmiClock).
4. **WidgetKit behavior**: Widgets inherit the containing app's `accuracyAuthorization` (WWDC20/10660). Checking `manager.accuracyAuthorization` inside the widget extension accurately reports `.reducedAccuracy`, and `requestLocation()` returns the same ~5 km snapped coordinate (up to ~20 min old).

### 4.2 `Info.plist`, Cache Quantization, and Non-Nagging UX Recommendations

1. **Do NOT set `NSLocationDefaultAccuracyReduced = true`**:
   - Setting this key removes the *"Precise: On"* toggle from the initial authorization prompt and defaults every user to ~5 km coarse location ([NSLocationDefaultAccuracyReduced](https://developer.apple.com/documentation/bundleresources/information-property-list/nslocationdefaultaccuracyreduced)). Because `map-005` specifically targets `0.01°` (~1.1 km) micro-location temperature and elevation fidelity for users who grant precise access, omit the key (default `false`) while honoring reduced accuracy whenever a user toggles Precise off.
2. **Never nag for full accuracy**:
   - Do **not** call `requestTemporaryFullAccuracyAuthorization(withPurposeKey:)` or present a Settings alert when `accuracyAuthorization == .reducedAccuracy`. WWDC20/10660 and WWDC24/10212 explicitly state that weather/ambient context apps work well with approximate location and should never pester users who intentionally chose reduced accuracy.
3. **Adapt cache quantization & elevation assumptions**:
   - When `accuracyAuthorization == .reducedAccuracy` (or `location.horizontalAccuracy > 1500`):
     - Quantize the weather cache key to a **coarse grid** (e.g., `0.05°` ≈ 5.5 km) rather than `0.01°` (~1.1 km), avoiding false micro-grid cache misses and reflecting actual spatial certainty.
     - Accept cached/returned `CLLocation` timestamps up to **20–25 minutes old** as valid.
     - Treat Open-Meteo's model DEM elevation at the snapped point as regional (~5 km) rather than exact street-level altitude (`[Inferred / To confirm]` exact interaction with Open-Meteo elevation downscaling in ticket 033).
4. **Adapt place labeling & UI subtly**:
   - Under `.reducedAccuracy`, **always use city-level naming only** (`addressRepresentations?.cityName` on iOS 26+, `locality` on iOS 18–25) — **never** display `subLocality` / neighborhood / district, because CoreLocation's ~5 km region center frequently lands in a different neighborhood than the user's true position.
   - Keep the horological **Dial** uncluttered (no warning banners); optionally show a calm, non-nagging footnote on the Settings "Current Location" row (e.g., *"Approximate (~5 km)"* / *"大致位置"* / *"大約位置"*) when `accuracyAuthorization == .reducedAccuracy`.

---

## 5. Primary Source References

### Local Apple SDK Headers & Interfaces (`Xcode 27.3`, `iPhoneOS27.3.sdk`)
- `System/Library/Frameworks/CoreLocation.framework/Headers/CLLocationManager.h` (`CLAccuracyAuthorization`, `accuracyAuthorization`, `isAuthorizedForWidgetUpdates`, `distanceFilter`, `desiredAccuracy`, `pausesLocationUpdatesAutomatically`, `allowsBackgroundLocationUpdates`, `location`, `requestLocation`, `startUpdatingLocation`)
- `System/Library/Frameworks/CoreLocation.framework/Headers/CLLocationManagerDelegate.h` (`locationManagerDidChangeAuthorization:`, `didUpdateLocations:`, `didFailWithError:`, `locationManagerDidPauseLocationUpdates:`)
- `System/Library/Frameworks/CoreLocation.framework/Headers/CLLocationUpdater.h` (`CLLiveUpdateConfiguration`, `CLUpdate` diagnostic properties, `CLLocationUpdater`)
- `System/Library/Frameworks/CoreLocation.framework/Headers/CLServiceSession.h` (`CLServiceSessionAuthorizationRequirement`, `CLServiceSessionDiagnostic`, `CLServiceSession`)
- `System/Library/Frameworks/CoreLocation.framework/Headers/CLGeocoder.h` (`API_DEPRECATED("Use MapKit", ios(5.0, 26.0))`)
- `System/Library/Frameworks/CoreLocation.framework/Headers/CLPlacemark.h` (`API_DEPRECATED(..., ios(5.0, API_TO_BE_DEPRECATED))`, `locality`, `subLocality`, `administrativeArea`, `subAdministrativeArea`, `timeZone`)
- `System/Library/Frameworks/CoreLocation.framework/Headers/CLError.h` (`kCLErrorLocationUnknown`, `kCLErrorDenied`, `kCLErrorNetwork`, `kCLErrorGeocodeFoundNoResult`)
- `System/Library/Frameworks/_LocationEssentials.framework/Headers/CLLocationEssentials.h` (`kCLLocationAccuracy*`, `kCLLocationAccuracyReduced`, `CLLocation`)
- `usr/lib/swift/CoreLocation.swiftmodule/arm64e-apple-ios.swiftinterface` (`CLLocationUpdate: Sendable`, `CLLocationUpdate.Updates: AsyncSequence, Sendable`, `CLServiceSession: Sendable`, `CLBackgroundActivitySession: Sendable`)
- `System/Library/Frameworks/MapKit.framework/Headers/MKReverseGeocodingRequest.h` (`MKReverseGeocodingRequest`, `preferredLocale`, `NS_SWIFT_UI_ACTOR` `mapItems`)
- `System/Library/Frameworks/MapKit.framework/Headers/MKAddressRepresentations.h` (`cityName`, `cityWithContext`, `cityWithContext(_:)`, `ContextStyle`, `regionName`, `regionCode`, `fullAddress(includingRegion:singleLine:)`)
- `System/Library/Frameworks/MapKit.framework/Headers/MKAddress.h` (`fullAddress`, `shortAddress`)
- `System/Library/Frameworks/MapKit.framework/Headers/MKMapItem.h` (`location`, `address`, `addressRepresentations`, `timeZone`, deprecated `placemark`)
- `System/Library/Frameworks/MapKit.framework/Headers/MKPlacemark.h` (`API_DEPRECATED(..., ios(3.0, 26.0))`)
- `System/Library/Frameworks/MapKit.framework/Headers/MKTypes.h` (`MKErrorLoadingThrottled`, `MKErrorPlacemarkNotFound`, `MKErrorServerFailure`)
- `System/Library/Frameworks/GeoToolbox.framework/Modules/GeoToolbox.swiftmodule/arm64e-apple-ios.swiftinterface` (`PlaceDescriptor`)
- `System/Library/Frameworks/WidgetKit.framework/Modules/WidgetKit.swiftmodule/arm64e-apple-ios.swiftinterface` (`AppIntentTimelineProvider`)

### Apple Developer Documentation & Technical Notes
- [Accessing location information in widgets](https://developer.apple.com/documentation/widgetkit/accessing-location-information-in-widgets)
- [NSWidgetWantsLocation](https://developer.apple.com/documentation/bundleresources/information-property-list/nswidgetwantslocation)
- [Keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date)
- [Making network requests in a widget extension](https://developer.apple.com/documentation/widgetkit/making-network-requests-in-a-widget-extension)
- [AppIntentTimelineProvider.timeline(for:in:)](https://developer.apple.com/documentation/widgetkit/appintenttimelineprovider/timeline(for:in:))
- [CLLocationManager](https://developer.apple.com/documentation/corelocation/cllocationmanager)
- [CLLocationManager.isAuthorizedForWidgetUpdates](https://developer.apple.com/documentation/corelocation/cllocationmanager/isauthorizedforwidgetupdates)
- [CLLocationManager.requestLocation()](https://developer.apple.com/documentation/corelocation/cllocationmanager/requestlocation())
- [CLLocationManager.location](https://developer.apple.com/documentation/corelocation/cllocationmanager/location)
- [CLLocationManager.accuracyAuthorization](https://developer.apple.com/documentation/corelocation/cllocationmanager/accuracyauthorization)
- [CLLocationManager.pausesLocationUpdatesAutomatically](https://developer.apple.com/documentation/corelocation/cllocationmanager/pauseslocationupdatesautomatically)
- [CLLocationManager.distanceFilter](https://developer.apple.com/documentation/corelocation/cllocationmanager/distancefilter)
- [CLAccuracyAuthorization.reducedAccuracy](https://developer.apple.com/documentation/corelocation/claccuracyauthorization/reducedaccuracy)
- [NSLocationDefaultAccuracyReduced](https://developer.apple.com/documentation/bundleresources/information-property-list/nslocationdefaultaccuracyreduced)
- [Configuring your app to use location services](https://developer.apple.com/documentation/corelocation/configuring-your-app-to-use-location-services)
- [Getting the current location of a device](https://developer.apple.com/documentation/corelocation/getting-the-current-location-of-a-device)
- [Handling location updates in the background](https://developer.apple.com/documentation/corelocation/handling-location-updates-in-the-background)
- [CLLocationUpdate](https://developer.apple.com/documentation/corelocation/cllocationupdate) & [CLLocationUpdate.liveUpdates(_:)](https://developer.apple.com/documentation/corelocation/cllocationupdate/liveupdates(_:)) & [CLLocationUpdate.LiveConfiguration](https://developer.apple.com/documentation/corelocation/cllocationupdate/liveconfiguration)
- [CLServiceSession](https://developer.apple.com/documentation/corelocation/clservicesession-pt7n)
- [CLGeocoder](https://developer.apple.com/documentation/corelocation/clgeocoder) & [Converting between coordinates and user-friendly place names](https://developer.apple.com/documentation/corelocation/converting-between-coordinates-and-user-friendly-place-names)
- [MKReverseGeocodingRequest](https://developer.apple.com/documentation/mapkit/mkreversegeocodingrequest) & [MKAddressRepresentations](https://developer.apple.com/documentation/mapkit/mkaddressrepresentations) & [MKAddress](https://developer.apple.com/documentation/mapkit/mkaddress)
- [Technical Note TN2408: Accessing Shared Data from an App Extension and its Containing App](https://developer.apple.com/library/archive/technotes/tn2408/_index.html)
- [EXC_CRASH (SIGKILL) — `0xdead10cc`](https://developer.apple.com/documentation/xcode/sigkill)
- [FileProtectionType.completeUntilFirstUserAuthentication](https://developer.apple.com/documentation/foundation/fileprotectiontype/completeuntilfirstuserauthentication)
- [Responding to power notifications](https://developer.apple.com/documentation/xcode/responding-to-power-notifications) & [ProcessInfo.isLowPowerModeEnabled](https://developer.apple.com/documentation/foundation/processinfo/islowpowermodeenabled)

### WWDC Sessions & Apple Engineer Forum Clarifications
- [WWDC20/10660 — What's new in location](https://developer.apple.com/videos/play/wwdc2020/10660/)
- [WWDC21/10048 — Principles of great widgets](https://developer.apple.com/videos/play/wwdc2021/10048/)
- [WWDC23/10180 — Discover streamlined location updates](https://developer.apple.com/videos/play/wwdc2023/10180/)
- [WWDC24/10212 — What's new in location authorization](https://developer.apple.com/videos/play/wwdc2024/10212/)
- [WWDC25/204 — Go further with MapKit](https://developer.apple.com/videos/play/wwdc2025/204/)
- [WWDC26/277 — WidgetKit foundations](https://developer.apple.com/videos/play/wwdc2026/277)
- [Apple Developer Forums 795522 — Reverse geocoding rate limit of MKReverseGeocodingRequest (DTS Kevin Elliott)](https://developer.apple.com/forums/thread/795522)
- [Apple Developer Forums 786947 — MapKit rate limits & MKError.loadingThrottled (Apple Frameworks Engineer)](https://developer.apple.com/forums/thread/786947)
- [Apple Developer Forums 795687 — MKReverseGeocodingRequest & MKAddressRepresentations (DTS Ed Ford)](https://developer.apple.com/forums/thread/795687)
- [Apple Developer Forums 728821 — WidgetKit TimelineProvider execution limit (Apple Frameworks Engineer)](https://developer.apple.com/forums/thread/728821)
