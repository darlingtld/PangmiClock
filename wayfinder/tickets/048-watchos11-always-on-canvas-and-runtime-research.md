---
id: "048"
title: "watchOS 11+ Always-On Display, SwiftUI Canvas/TimelineView budgets, and ClockCore/DialKit portability"
parent: map-008
labels:
  - wayfinder:research
status: closed
assignee: research-agent
blocked_by: []
---

## Question

Verify from official Apple Developer Documentation, WWDC21-26 sessions, and the locally installed watchOS SDK headers / `.swiftinterface` files the exact platform rules and portability gaps for running PangmiClock's **Watch Dial** on watchOS 11+:

1. **Always-On Display (`isLuminanceReduced`) and `TimelineView` budgets**:
   - Exact behavior of SwiftUI `TimelineView(.animation)` vs `TimelineView(.everyMinute)` vs custom `TimelineSchedule` when `isLuminanceReduced == true`.
   - What luminance / pixel-on / frame-rate limits watchOS enforces during Always-On, and whether LTPO3 displays (Series 10/11, Ultra 3) support 1Hz `TimelineView(.periodic(from:by:1.0))` in SwiftUI `Canvas` during Always-On without system throttling or battery violations.
   - Exact behavior of *Settings > General > Return to Clock: After 1 Hour* (reset on wrist raise, behavior on incoming notifications, and whether any public API can read or deep-link to the user's Return to Clock setting).
2. **`ClockCore` and `DialKit` Swift 6 portability to `.watchOS(.v11)`**:
   - Inspect `app/Packages/ClockCore/Sources/ClockCore` and `Sources/DialKit` against the watchOS 11+ SDK to list every API gap or conditional needed (e.g., `SwiftUI.Canvas` `blendMode(.plusLighter)`, `GraphicsContext`, `CoreLocation` `WhenInUse` / `requestLocation` / `CLAccuracyAuthorization`, `MKReverseGeocodingRequest` vs `CLGeocoder` availability on watchOS 11-26, `CAstronomy` C compilation on `arm64`/`arm64_32`).
   - Confirm practical SwiftUI `Canvas` frame-rate and battery tradeoffs on Apple Watch S9/S10/S11/Ultra hardware (60 fps vs 30 fps vs stepped second hand while wrist-up).
3. **Digital Crown, watchOS 11 Double Tap, and XcodeGen watchOS targets**:
   - Verify SwiftUI `.digitalCrownRotation` (detents, haptic feedback, continuous scrubbing without scroll hijacking) and watchOS 11 `.handGestureShortcut(.primaryAction)` for Double Tap.
   - Verify the exact XcodeGen `app/project.yml` configuration for adding a modern single-target SwiftUI watchOS app (`type: application`, `platform: watchOS`, `WKCompanionAppBundleIdentifier`, `WKRunsIndependentlyOfCompanionApp`) plus a watchOS WidgetKit extension embedded into the existing iOS `PangmiClock` app target.

## Resolution

Checked against Apple Developer Documentation, HIG, Support and Newsroom, WWDC21/10002, 10021, WWDC22/10083, WWDC24/10205, WWDC25/334, TN3157, and the local `WatchOS27.3.sdk` (Xcode 27.3). I also ran local Swift 6 typechecks, `clang` compiles, and an XcodeGen 2.49.1 + `xcodebuild` build. Full findings and citations: [007-watchos11-always-on-canvas-and-portability.md](../../research/007-watchos11-always-on-canvas-and-portability.md).

### Key Verified Constraints & Decision Inputs

1. **Always On**: an inactive frontmost app gets `TimelineView` updates at `.minutes` cadence. It gets `.seconds` only in best-effort bursts, or with background runtime. Faster schedules are throttled, and the system may render up to 5 min ahead, so always use `context.date`. `isLuminanceReduced` is styling only. Apple gives no numeric pixel-on cap; dimming is based on the lit-pixel ratio.
2. **LTPO3 1 Hz** (Series 10+, Ultra 3+): Apple documents it only for select Apple faces, Stopwatch, and Timer. The SDK has no third-party opt-in, and `CADisplayLink`/`UIUpdateLink` are unavailable on watchOS. Design Always On for `.minutes` (park the second hand) and render `.seconds` only if the cadence reports it.
3. **Return to Clock**: options are Always, 2 min (default), 1 h (max), or a per-app custom value. Crown press or palm cover ends the frontmost state immediately. **No public API can read it or deep-link to it** (`openSettingsURLString` is unavailable; `openSystemURL` is tel/sms only). Use onboarding copy only.
4. **Portability**: `DialKit` (all 32 files) and `ClockCore` minus `LocationFetcher` typecheck clean in Swift 6 on watchOS 11 `arm64`/`arm64_32`, and `CAstronomy` compiles on both. Required changes:
   - Add `.watchOS(.v11)` to `Package.swift` (`Synchronization.Mutex` in `LunisolarEngine` needs watchOS 11).
   - Fix 4 errors in `LocationFetcher.swift`: `isAuthorizedForWidgetUpdates` is unavailable on watchOS; `MKReverseGeocodingRequest`, `addressRepresentations`, and `address` are watchOS 26+.
   - Fix the logic bug where the non-iOS branch accepts only `.authorizedAlways`.
   - A scratch patch with `#if os(iOS)` guards, `watchOS 26` added to the `#available` check, and `WhenInUse` accepted on watchOS typechecked clean.
   - The app-layer `FrameClock` (`UIUpdateLink`) can't be shared, so the Watch Dial needs a `TimelineView` shell.
5. **Canvas budget**:

   | State | Schedule | Dial behavior |
   |---|---|---|
   | Wrist up | ≤ 30 fps `.animation(minimumInterval: 1/30)` | Stepped second hand |
   | Crown scrub | 60 fps | — |
   | Low Power | 1 Hz `.periodic` | Motion stilled |
   | Always On | `.everyMinute` | Monochrome, no Glass*/weather/blur |

   Apple publishes no Watch-specific fps or battery numbers, so this needs an Instruments run on a device.
6. **Input**: `digitalCrownRotation(detent:…by:…isHapticFeedbackEnabled:onIdle:)` (watchOS 9+) on a `.focusable()` non-scrolling dial provides detent haptics without scroll hijacking. `handGestureShortcut(.primaryAction)` (watchOS 11+, one per scene) binds Double Tap to a plain `Button` for the companion relay.
7. **XcodeGen**: the watch app is `type: application, platform: watchOS`, with bundle ID `com.pangmiclock.app.watchkitapp`, `WKCompanionAppBundleIdentifier`, `WKRunsIndependentlyOfCompanionApp`, `TARGETED_DEVICE_FAMILY: 4`, and `SKIP_INSTALL`. It is embedded in iOS `PangmiClock`, and `type: app-extension, platform: watchOS` widgets are embedded in the watch app. This **built successfully** as `PangmiClock.app/Watch/PangmiClockWatch.app/PlugIns/*.appex`. Open risk: XcodeGen #1613 reports that Xcode 26+ device installs require `PlugIns/` instead of `Watch/`. Verify on a device before adopting the `postGenCommand` workaround.
