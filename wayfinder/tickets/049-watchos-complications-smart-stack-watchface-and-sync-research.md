---
id: "049"
title: "watchOS 11+ WidgetKit complications, Smart Stack, CLKWatchFaceLibrary (.watchface), and WatchConnectivity sync"
parent: map-008
labels:
  - wayfinder:research
status: closed
assignee: research-agent
blocked_by: []
---

## Question

Verify from official Apple Developer Documentation, WWDC22-26 sessions, and locally installed iOS/watchOS SDK headers the exact platform constraints for **Watch Complications**, Smart Stack, `.watchface` sharing, and iPhone-Watch sync on watchOS 11+:

1. **WidgetKit watchOS complications & rendering modes**:
   - Exact supported families (`accessoryCircular`, `accessoryCorner`, `accessoryRectangular`, `accessoryInline`), physical point dimensions and safe insets across 40/41/42/44/45/46/49mm watch cases.
   - Exact behavior of `widgetRenderingMode` (`.fullColor`, `.accented`, `.vibrant`), `widgetAccentable()`, `containerBackground`, and SwiftUI `Canvas` inside watchOS WidgetKit extensions (memory cap `~30 MB`, daily reload budget `40-70/day`, `TimelineEntry` cadence, and `widgetURL` tap launch straight into the Watch Dial app).
   - How `NSWidgetWantsLocation` and `CLLocationManager` behave inside a watchOS WidgetKit extension compared to iOS.
2. **watchOS 11 Smart Stack & relevance**:
   - How a watchOS WidgetKit widget participates in the watchOS 11 Smart Stack (`WidgetRelevance` / `RelevantIntentManager` / interactive button vs tap launch) to surface when weather changes (e.g., rain onset or steep temperature shifts).
3. **`CLKWatchFaceLibrary.addWatchFace(at:)` and `.watchface` presets**:
   - Exact API contract on iOS (`CLKWatchFaceLibrary.addWatchFace(at:)`) and watchOS, `.watchface` ZIP/plist internal structure, how complication bundle identifiers and `AppIntent` configurations bind to our watchOS WidgetKit extension, and how `.watchface` files must be authored/exported from a physical Apple Watch.
   - Behavior when the user has no paired Apple Watch, or when a bundled System Watch Face (such as Modular Ultra) is unavailable on the user's watch model, plus App Review guidelines for bundling `.watchface` files.
4. **`WatchConnectivity`, App Group isolation, StoreKit 2, and quota coordination**:
   - Confirm that iOS and watchOS App Groups (`group.com.pangmiclock.shared`) are separate per-device containers that do NOT auto-sync, and verify `WCSession` (`updateApplicationContext` vs `transferUserInfo` vs `sendMessage`) limits, wake behavior, and payload sizing for syncing settings, saved cities, Observatory Pass flag, and cached `WeatherSnapshot` JSON.
   - Verify StoreKit 2 `Transaction.currentEntitlements` behavior directly on watchOS 11+ (standalone purchase/entitlement check without iPhone nearby) alongside iPhone mirroring.

## Resolution

Verified against Apple Developer Documentation and HIG (Complications, Widgets, Watch faces, Smart Stacks, Migrating ClockKit to WidgetKit, Sharing an Apple Watch face, Watch Connectivity, StoreKit), WWDC20/10100, WWDC21/10003, WWDC22/10050 + 10051, WWDC23/10029, WWDC24/10205, and the local `WatchOS27.3.sdk` / `iPhoneOS27.3.sdk` headers and `.swiftinterface` files. Full findings and citations: [008-watchos-complications-watchface-and-sync.md](../../research/008-watchos-complications-watchface-and-sync.md).

### Key Verified Constraints & Decision Inputs

1. **Complications & rendering**:
   - watchOS supports only `accessoryCircular`, `accessoryCorner` (watch-only), `accessoryRectangular`, and `accessoryInline`. `system*` families are unavailable. Only circular and rectangular appear in the Smart Stack.
   - The HIG publishes slot sizes for 40/41/44/45/49 mm (for example circular 42/44.5/47/50 pt, rectangular 162×69 to 193×82 pt). 42/46 mm appear only in the Smart Stack table (176×72.5 / 194×80.5 pt), so the dial must size itself from `context.displaySize` / `Canvas` size.
   - Apple Watch uses `.fullColor` and `.accented` only. **`.vibrant` is not supported.** In accented mode, `widgetAccentable()` takes the face color and image `.fullColor` is ignored. `containerBackground(for: .widget)` shows only in the Smart Stack, never on the face.
   - Budget: up to **75 reloads/day**, with an active complication at the high end. Entries should be ≥ ~5 min apart. No animation, and a tap on the face launches the app via `widgetURL`. `Button(intent:)` works only in the Smart Stack (watchOS 11+).
   - No published watchOS memory cap. Treat ~30 MB (iOS-observed) as the ceiling.
2. **Location**: `CLLocationManager.isAuthorizedForWidgetUpdates` is **`API_UNAVAILABLE(watchos)`**. The Watch app must resolve `WhenInUse` location and write it to the watch App Group. The watch complication reads only the cached `SharedPlaces.currentLocation()`. `LocationFetcher` needs `#if os(iOS)` guarding and a watchOS `.authorizedWhenInUse` branch. `MKReverseGeocodingRequest` exists only on watchOS 26+.
3. **Smart Stack**: watchOS ignores `TimelineEntryRelevance`. Implement `relevance() -> WidgetRelevance<DialWidgetIntent>` + `RelevantIntentManager.shared.updateRelevantIntents(_:)` with `RelevantContext.date(interval:kind:)` windows for rain onset, ≥ 6 °C feels-like swings, and Solar Term days, and call `WidgetCenter.invalidateRelevance(ofKind:)` when the forecast changes. Watch intents are app-supplied via `recommendations()`, not user-configured.
4. **`.watchface` presets**: `CLKWatchFaceLibrary().addWatchFace(at:completionHandler:)` (iOS 14+/watchOS 7+, main-thread completion, errors `notFileURL 1 / invalidFile 2 / permissionDenied 3 / faceNotAvailable 4 / noURL 5`). The file is an undocumented ZIP, so export it by email from a Watch, the Watch app, or the simulator. Complications must come from an **App Store/TestFlight build** (development IDs are rejected). Freeze the watch widget extension bundle ID, `kind`, and intent IDs before authoring. Gate the button on `WCSession.isPaired`, and fall back to Modular/Infograph on `faceNotAvailable` (for example Modular Ultra on non-Ultra). There is no `.watchface`-specific App Review rule; 2.3, 2.5.16, and 2.5.18 plus the official Add Watch Face asset apply.
5. **Sync, entitlement, quota**:
   - iOS and watchOS App Group containers are **separate per device** and never auto-sync. WC is the bridge and Apple calls it "opportunistic".
   - Use one `updateApplicationContext` (latest-only, ~256 KB undocumented cap) carrying settings + places + Pass hint (~1.5 KB) and a zlib-compressed watch-trimmed `WeatherSnapshot` (36 h + 96 quarter-hours: ~14 KB raw / ~2 KB zlib; full 96 h + 388 q is ~46 KB raw / ~6 KB). Add `transferCurrentComplicationUserInfo` (50/day) for fresh forecasts. `sendMessage`/`transferUserInfo` are capped at ~64 KB.
   - StoreKit 2 (`currentEntitlements`, `updates`, `AppStore.sync`, `purchase`) is fully available on watchOS 8+. Run `PassStore.refresh()` natively on the watch and treat WC `pass.active` as a hint only.
   - `dailyCallCap = 36` is per container, so a naive port doubles usage to 72/day. Make the iPhone the primary fetcher and give the watch a small sub-cap (for example 8/day, or `36 − phoneCount`) used only when no WC snapshot is fresher than ~60–90 min.
