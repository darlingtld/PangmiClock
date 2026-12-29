# Research Report 007: watchOS 11+ Always On, SwiftUI `Canvas`/`TimelineView` Budgets, and `ClockCore`/`DialKit` Portability

- **Ticket**: `wayfinder/tickets/048-watchos11-always-on-canvas-and-runtime-research.md`
- **Date**: 2026-12-29
- **Scope**: What it takes to run PangmiClock's Watch Dial on watchOS 11+: Always On rendering and update cadence, LTPO3 1 Hz behavior, Return to Clock, Swift 6 portability of the `ClockCore`/`DialKit` packages, Canvas frame-rate and battery tradeoffs, Digital Crown, Double Tap, and the XcodeGen target layout.
- **Primary sources**: Apple Developer Documentation (`developer.apple.com`), Apple HIG, Apple Support and Newsroom, WWDC21/10002, WWDC21/10021, WWDC22/10083, WWDC24/10205, WWDC25/334, TN3157, the local **Xcode 27.3 (27C47)** `WatchOS27.3.sdk` headers and `.swiftinterface` files, Xcode 27.3 project templates, **XcodeGen 2.49.1** (run locally), and this repo's source.
- **Local verification run for this report**: `swiftc -swift-version 6 -typecheck` of `ClockCore` and `DialKit` against `arm64-apple-watchos11.0`, `arm64_32-apple-watchos11.0`, and `arm64-apple-watchos26.0`. `clang` compile of `CAstronomy/astronomy.c` for `arm64` and `arm64_32`. Scratch `xcodegen generate` plus `xcodebuild build` of an iOS app → watchOS app → watchOS widget extension. All scratch files were deleted. No repo Swift or `project.yml` was edited.

Tags: **[SDK]** = local SDK header or `.swiftinterface`; **[Doc]** = Apple documentation; **[Local]** = command run on this machine; **[Inferred]** = reasoning not stated by Apple; **[Secondary]** = non-Apple source, used only where Apple says nothing.

---

## Executive Summary & Decision Inputs

1. **Always On is a minute-cadence world for a frontmost app.** An inactive frontmost app gets `TimelineView` updates "generally at the `.minutes` frequency". It gets `.seconds` only in short bursts "if possible", or while it holds background runtime (workout or audio session, background refresh task). The system throttles any schedule faster than the current cadence and may batch-render frames up to **5 minutes ahead** ([Updating watchOS apps with timelines](https://developer.apple.com/documentation/watchos-apps/updating-watchos-apps-with-timelines)). `isLuminanceReduced` is a styling signal only. It does not change the schedule.
2. **LTPO3 1 Hz (Series 10+, Ultra 3+) is not a documented third-party API.** Apple's materials describe 1 Hz Always On for "select watch faces", Stopwatch, Timer, and "over 20 watch faces" ([Series 10 newsroom](https://www.apple.com/newsroom/2024/09/introducing-apple-watch-series-10/), [Ultra 3 newsroom](https://www.apple.com/newsroom/2025/09/introducing-apple-watch-ultra-3/)). The support note says information "updates more often" on those models ([HT 105074](https://support.apple.com/en-us/105074)). No API, Info.plist key, or `TimelineView` mode in `WatchOS27.3.sdk` opts an app into 1 Hz **[SDK]**. **Decision:** design the Always On Watch Dial for `.minutes` (hide or park the second hand). If a context reports `.seconds`, render a stepped second hand opportunistically.
3. **Return to Clock** offers *Always*, *After 2 minutes*, or *After 1 hour*, plus per-app custom values. The default is 2 minutes and the maximum is 1 hour ([Support guide](https://support.apple.com/guide/watch/adjust-the-display-settings-apd127ec93ac/watchos), [Taking advantage of frontmost app state](https://developer.apple.com/documentation/watchkit/taking-advantage-of-frontmost-app-state)). **No public API can read the setting or deep-link to it.** `UIApplicationOpenSettingsURLString` is `API_UNAVAILABLE(watchos)`, and `WKApplication.openSystemURL(_:)` accepts only `tel:`/`sms:` **[SDK][Doc]**. Onboarding text is the only option.
4. **Portability: one file blocks the whole package.** `DialKit` (32 files) and `ClockCore` minus `LocationFetcher.swift` typecheck **cleanly** in Swift 6 for `arm64` and `arm64_32` watchOS 11. `CAstronomy` compiles for both architectures **[Local]**. Two blockers remain:
   - **`Package.swift` must add `.watchOS(.v11)`.** `LunisolarEngine.swift:2,101` uses `Synchronization.Mutex`, which is `watchOS 11.0+`. Below 11 it fails with 4 availability errors **[Local][SDK]**.
   - **`LocationFetcher.swift` has 4 compile errors.** `isAuthorizedForWidgetUpdates` (`:42`) is `API_UNAVAILABLE(watchos)`. `MKReverseGeocodingRequest`, `addressRepresentations`, and `address` (`:151-159`) are watchOS 26+, but the `#available(iOS 26, macOS 26, *)` check omits watchOS **[Local]**. Its `#else` branch also requires `.authorizedAlways` on watchOS (`:47`), a logic bug. A scratch patch (wrap `:42` in `#if os(iOS)`, accept `WhenInUse` on watchOS, add `watchOS 26` to the `#available` and a `@available(watchOS, deprecated: 26.0)` to the legacy path) typechecked clean on watchOS 11 and 26 **[Local]**.
5. **App-layer gap.** `app/App/FrameClock.swift` drives frames with `UIUpdateLink`, which is `API_UNAVAILABLE(watchos)`. `CADisplayLink` is also `API_UNAVAILABLE(watchos)` **[SDK]**. The Watch Dial must use `TimelineView` with `.animation(minimumInterval:)`, `.periodic`, or `.everyMinute` as its only clock.
6. **Canvas budget (recommendation).** While the wrist is up, use `TimelineView(.animation(minimumInterval: 1/30))` for ambient weather and Living Hands, and step the second hand at 1 Hz (or a short 8 Hz sweep). Drop to `.periodic(by: 1)` with motion stilled in Low Power Mode. In Always On, use `.everyMinute` with a parked second hand, no particles, and a mono plate. WWDC22/10083 measured that dropping secondary animation from 60 to 30 fps saved "up to 20%" of battery on iPhone. On OLED, dark content cuts display power by up to 70% ([WWDC22/10083](https://developer.apple.com/videos/play/wwdc2022/10083/)). Watch-specific fps or mW figures are **not published** by Apple and need an on-device Instruments run (fog).
7. **Crown and Double Tap are verified in the SDK.** `digitalCrownRotation(detent:from:through:by:sensitivity:isContinuous:isHapticFeedbackEnabled:onChange:onIdle:)` (watchOS 9+) gives detents with per-detent haptics. The continuous `digitalCrownRotation(_:from:through:…)` variant scrubs smoothly. Both need `.focusable()`. `handGestureShortcut(.primaryAction)` (watchOS 11+) binds Double Tap to one button-like control per scene **[SDK][Doc]**.
8. **XcodeGen schema verified with a local build.** A single-target `type: application, platform: watchOS` with `WKCompanionAppBundleIdentifier` and `WKRunsIndependentlyOfCompanionApp`, embedded in the iOS app, plus a `type: app-extension, platform: watchOS` widget extension embedded in the watch app, generated and **built successfully** with XcodeGen 2.49.1 and Xcode 27.3. The resulting layout is `PangmiClock.app/Watch/PangmiClockWatch.app/PlugIns/PangmiClockWatchWidgets.appex` **[Local]**. Open risk: XcodeGen [#1613](https://github.com/yonaskolb/XcodeGen/issues/1613) reports that Xcode 26+ *device install* rejects watch apps embedded in `Watch/` and expects `PlugIns/`. The maintainer doubts the report ([PR #1614](https://github.com/yonaskolb/XcodeGen/pull/1614)). I verified only the build, not a device install.

---

## 1. Always On, `isLuminanceReduced`, and `TimelineView`

### 1.1 States and what keeps the dial on screen

- From watchOS 8, Always On shows your app's UI (dimmed) "as long as it's either the frontmost app or running a background session". Apps built for watchOS 8+ have Always On enabled by default. `WKSupportsAlwaysOnDisplay = false` opts out ([Designing your app for the Always On state](https://developer.apple.com/documentation/watchos-apps/designing-your-app-for-the-always-on-state); [WKSupportsAlwaysOnDisplay](https://developer.apple.com/documentation/bundleresources/information-property-list/wksupportsalwaysondisplay)).
- Always On is unavailable on Apple Watch SE (1st and 2nd gen) and Series 4 or earlier; on those the screen turns off. Series 5+, SE 3, and Ultra+ support it. Low Power Mode and Theater Mode disable Always On ([HT 105074](https://support.apple.com/en-us/105074); Always On doc).
- Users can disable Always On per app under *Settings › Display & Brightness › Always On › Show Apps* ([Support guide](https://support.apple.com/guide/watch/adjust-the-display-settings-apd127ec93ac/watchos)).

### 1.2 `isLuminanceReduced`

- `EnvironmentValues.isLuminanceReduced: Bool` is `@_originallyDefinedIn(module: "SwiftUI", watchOS 11.0)` in SwiftUICore and available from watchOS 8 (`SwiftUICore … arm64e-apple-watchos.swiftinterface:14096-14102`) **[SDK]**; see also [isLuminanceReduced](https://developer.apple.com/documentation/swiftui/environmentvalues/isluminancereduced).
- The system "determines the screen's overall luminance by comparing the ratio of lit pixels to dark pixels" and then dims overall brightness. Apple gives **no numeric pixel-on cap** (unlike the old ClockKit guidance). It recommends stroked outlines and dimmed fills for large bright areas, plus dimming nonessential content (Always On doc; [HIG Always On](https://developer.apple.com/design/human-interface-guidelines/always-on)).
- Motion guidance: "reset [animations] to the first frame of their loop or resolve them to a rested state" ([WWDC21/10002](https://developer.apple.com/videos/play/wwdc2021/10002/)). Also: "Gracefully transition motion to a resting state; don't stop it instantly" (HIG).
- Use `privacySensitive()` / `redactionReasons.contains(.privacy)` for private data. PangmiClock shows none, but saved-place names could count **[Inferred]**.

**PangmiClock mapping**: `DialInk.monochrome` already exists for Always On in widgets (`DialKit/DialFrame.swift:16-20`). Under `isLuminanceReduced` the Watch Dial should use `.monochrome` ink and `DialMotion.still`, and skip `WeatherScene` and the Glass* layers. Each of those is already gated on `!mono` or `surface` (`DialRenderer.swift:38`). Skipping them also removes every `.plusLighter` and `.blur` pass.

### 1.3 `TimelineView` schedules and cadence

From [Updating watchOS apps with timelines](https://developer.apple.com/documentation/watchos-apps/updating-watchos-apps-with-timelines), [TimelineScheduleMode](https://developer.apple.com/documentation/swiftui/timelineschedulemode), and the SDK:

| Item | Exact behavior | Source |
|---|---|---|
| `TimelineScheduleMode` | `.normal` (foreground) / `.lowFrequency` (Always On). Passed to `entries(from:mode:)`. | `SwiftUICore…swiftinterface:22857-22859` **[SDK]** |
| `Context.cadence` | `.live` (animation rate), `.seconds` (≤ 1/s), `.minutes` (≤ 1/min). It "can change from update to update". | `SwiftUI…swiftinterface:26920-26923` **[SDK]**; Doc |
| Throttling | "if the schedule is more frequent than the current cadence, the system throttles the updates to the cadence" | Doc |
| Future rendering | "When in Always On, the system may request views up to 5 minutes in the future". Always use `context.date`, never `Date()`. | Doc |
| Inactive frontmost app | "generally at the `.minutes` frequency". Short `.seconds` bursts are honored "if possible" and "not guaranteed". | Doc; WWDC21/10002 |
| Background runtime (workout/audio session, background refresh task) | `.seconds` | Doc |
| `.everyMinute` | Aligned to the wall-clock minute (1:01, 1:02, …) | Doc; `EveryMinuteTimelineSchedule` `:22917` **[SDK]** |
| `.periodic(from:by:)` | Fixed interval, **not** aligned to the clock | Doc; `:22901-22910` **[SDK]** |
| `.animation(minimumInterval:paused:)` | High-frequency. The system picks the interval if `nil`. No updates while `paused: true`. | `SwiftUI…swiftinterface:2164-2174` **[SDK]** |
| `.explicit(_:)` | Given dates | `:22892` **[SDK]** |

**What this means for each schedule when `isLuminanceReduced == true`**:
- `TimelineView(.animation)` drops to the current cadence: `.minutes` normally, `.seconds` at best. The system does not animate it. Pause it explicitly with `.animation(paused: isLuminanceReduced)` and wrap a separate low-frequency view **[Doc + Inferred]**.
- `TimelineView(.everyMinute)` is the native fit and lands on minute boundaries.
- `TimelineView(.periodic(from:by: 1.0))` is throttled to `.minutes` on an inactive frontmost app. It may deliver `.seconds` only if the system allows it.
- A custom `TimelineSchedule` can return different entries for `mode == .lowFrequency`, such as minute boundaries plus an explicit per-second burst near the 59th second. The system still caps it at the cadence.

### 1.4 LTPO3 1 Hz (Series 10/11, Ultra 3) vs 1-minute on earlier models

- Series 10: the wide-angle OLED is "more power efficient, enabling a faster refresh rate when Apple Watch is in always-on mode, going from once a minute to once a second … see a ticking seconds hand without raising their wrist **on select watch faces**" ([Series 10 newsroom](https://www.apple.com/newsroom/2024/09/introducing-apple-watch-series-10/)).
- Ultra 3: "LTPO3 … always-on mode, going from once a minute to once a second … **Stopwatch, Timer, and over 20 watch faces** are updated with support" ([Ultra 3 newsroom](https://www.apple.com/newsroom/2025/09/introducing-apple-watch-ultra-3/)). The Ultra 3 tech specs list "LTPO3, 1Hz refresh" ([Ultra 3 tech specs](https://support.apple.com/en-us/125095)).
- Complications: "While your wrist is down … update once a minute … If you have Apple Watch Series 10 or later, or Apple Watch Ultra 3 or later, information … updates more often when your wrist is down" ([HT 105074](https://support.apple.com/en-us/105074)).
- **SDK check**: `WatchOS27.3.sdk` has no 1 Hz, `alwaysOn`, or refresh-rate opt-in symbol in SwiftUI/SwiftUICore/WatchKit. `CADisplayLink` and `UIUpdateLink` are `API_UNAVAILABLE(watchos)` (`QuartzCore/CADisplayLink.h:17`, `UIKit/UIUpdateLink.h:21`) **[SDK]**. The third-party `TimelineView` docs still describe inactive frontmost apps as `.minutes`.
- **Conclusion**: Apple does not document or promise 1 Hz Always On for third-party app UIs. It may surface as more frequent `.seconds` cadence on LTPO3 hardware, but that is **unverified** **[Inferred]**. Secondary reports say that even Apple's own faces adopted 1 Hz gradually ([9to5Mac, 2025-12-17](https://9to5mac.com/2025/12/17/these-faces-and-apps-support-1hz-display-on-apple-watch-ultra-3-and-series-11/)) **[Secondary]**. A battery "violation" model is not documented either. The system simply throttles. **Do not** start a `WKExtendedRuntimeSession` or a fake workout to force `.seconds`. Those session types are restricted, and their invalidation reasons include `SuppressedBySystem` and `ExceededResourceLimits` (`WatchKit/WKExtendedRuntimeSession.h:29-62`) **[SDK]**.
- **Recommended design**: in Always On, branch on `context.cadence`. With `.minutes`, hide the second hand (or park it at 12) and draw no sub-minute motion. With `.seconds`, draw a stepped second hand without the Glass*/weather layers. This degrades gracefully across S6–S9/SE 3 (minute only) and S10+/Ultra 3 (possible seconds).

### 1.5 Return to Clock (*After 1 Hour*)

- Options: *Always*, *After 2 minutes*, *After 1 hour*, plus a per-app *Custom* value ([Support guide](https://support.apple.com/guide/watch/adjust-the-display-settings-apd127ec93ac/watchos)). The default frontmost duration is **2 minutes**. "In watchOS 8 and later, apps can remain in the frontmost app state for a maximum of 1 hour" (Always On doc). `frontmostTimeoutExtended` is deprecated and "No longer supported" since watchOS 7 (`WatchKit/WKExtension.h:56-57`) **[SDK]**; "the user controls the duration" ([Frontmost app state](https://developer.apple.com/documentation/watchkit/taking-advantage-of-frontmost-app-state)).
- **Wrist raise**: "When a person raises their wrist, the system automatically activates and displays the frontmost app" (Frontmost doc). The docs do not say whether a wrist raise *restarts* the 1-hour timer. **[Inferred]**: the timer measures inactivity since last interaction, so each activation restarts it. Needs a device check (fog).
- **Notifications**: while the app is frontmost, the system calls `userNotificationCenter(_:willPresent:…)` on the app's delegate "rather than displaying the notification alert" for **its own** notifications (Frontmost doc). Nothing is documented for other apps' notifications. **[Inferred]**: tapping another app's notification makes that app frontmost and ends PangmiClock's frontmost state.
- **Explicit dismissal**: pressing the Digital Crown or covering the screen sends the app straight to the background, and it does not stay frontmost (Frontmost doc).
- **Frontmost privileges**: haptics, notifications, immediate WatchConnectivity/background-transfer completions, and up to 4 background app refresh tasks per hour (Frontmost doc).
- **API to read or deep-link the setting: none.** There is no getter in WatchKit or SwiftUI. `UIApplicationOpenSettingsURLString` is `API_UNAVAILABLE(watchos)` (`UIKit/UIApplication.h:641`) **[SDK]**. `WKApplication.openSystemURL(_:)` accepts only `tel:`/`sms:` ([openSystemURL](https://developer.apple.com/documentation/watchkit/wkapplication/opensystemurl(_:))). Onboarding copy should say *"Settings › General › Return to Clock › PangmiClock › Custom › After 1 hour"*. You can also point users to the iPhone Watch app: *My Watch › General › Return to Clock* (Support guide).

---

## 2. `ClockCore` / `DialKit` Swift 6 Portability to `.watchOS(.v11)`

### 2.1 Method

I copied the sources to a temp dir, generated a `CAstronomy` modulemap, and ran `xcrun --sdk watchos swiftc -swift-version 6 -target <triple> -typecheck` against `WatchOS27.3.sdk`. I typechecked `ClockCore` on its own, then `DialKit` against the emitted `ClockCore` module. I compiled `CAstronomy` with `clang -arch {arm64,arm64_32} -mwatchos-version-min=11.0 -w` **[Local]**. Apple notes that Series 9+ and Ultra 2 run arm64 on watchOS 26, and that "Standard Architectures" builds every Watch arch ([WWDC25/334](https://developer.apple.com/videos/play/wwdc2025/334/)). The SDK lists `arm64, arm64e, arm64_32, arm64e.x1` (`SDKSettings.json`) **[SDK]**.

### 2.2 Results

| Unit | watchOS 11 `arm64` | watchOS 11 `arm64_32` | Notes |
|---|---|---|---|
| `CAstronomy/astronomy.c` | ✅ compiles | ✅ compiles | Its `__APPLE__ && __MACH__` path uses POSIX time (`astronomy.c:34-43`), which is fine on watchOS. Keep `-w`. |
| `ClockCore` (minus `LocationFetcher.swift`) | ✅ clean | ✅ clean | Requires deployment target ≥ 11 (`Mutex`) |
| `ClockCore/LocationFetcher.swift` | ❌ 4 errors | ❌ | See §2.4 |
| `DialKit` (all 32 files) | ✅ clean | ✅ clean | No `#if` needed |
| `ClockCore` at watchOS **10** | ❌ `Mutex`/`withLock` × 4 | — | `LunisolarEngine.swift:101-106` |

### 2.3 File-by-file table

**`ClockCore`** (`app/Packages/ClockCore/Sources/ClockCore/`)

| File | Platform-relevant imports / APIs | watchOS 11+ status | Action |
|---|---|---|---|
| `CalendarNames.swift` | Foundation | ✅ | — |
| `EphemerisEngine.swift` | `CAstronomy`, Foundation | ✅ (C compiles on both archs) | — |
| `HandForm.swift`, `HandStyle.swift`, `KeeperState.swift`, `Weather.swift` | Foundation | ✅ | — |
| `KeepAwake.swift` | Foundation (pure policy) | ✅ compiles; **semantically iPad-only** | Do not surface it on the watch. The watch has no idle-timer API, and Return to Clock is user-controlled (§1.5). |
| `LunisolarEngine.swift` | `Synchronization.Mutex` (`:2, :101`) | ✅ only at watchOS ≥ 11 (`@available(... watchOS 11.0 …)`, `Synchronization.swiftinterface:8`) **[SDK]** | **Add `.watchOS(.v11)` to `Package.swift` `platforms`** |
| `OpenMeteoProvider.swift` | `URLSession` | ✅ | Watch networking goes through the phone, Wi-Fi, or cellular. Covered by quota and sync research (Report 008 §4). |
| `SharedPlaces.swift`, `SharedStore.swift` | `UserDefaults(suiteName:)`, `os.Logger`, file I/O | ✅ | App Group is **per-device** (Report 008 §4.1) |
| `LocationFetcher.swift` | CoreLocation, MapKit | ❌ | See §2.4 |

**`DialKit`** (`app/Packages/ClockCore/Sources/DialKit/`). Every file imports only `ClockCore`, `SwiftUI`, `Foundation`, `CoreGraphics`, or `os`, and every file typechecks clean.

| API used | Files (examples) | watchOS availability |
|---|---|---|
| `Canvas(rendersAsynchronously:)`, `GraphicsContext` | `DialCanvas.swift:13`, `DialRenderer.swift:29` | `Canvas` `@_originallyDefinedIn … watchOS 11.0`, watchOS 8+ (`SwiftUICore…:4403-4429`) **[SDK]**; Canvas came to watchOS 8 ([WWDC21/10002](https://developer.apple.com/videos/play/wwdc2021/10002/)) |
| `GraphicsContext.BlendMode.plusLighter` | `GlassSun.swift:42`, `GlassMoonlight.swift:45`, `GlassGoldenHour.swift:46`, `GlassLightning.swift:64`, `LivingHands.swift:218` | ✅ (`SwiftUICore…:10208`) **[SDK]** |
| `.destinationOut`, `.sourceAtop` | `GlassMist.swift:55,63`, `LivingHands.swift:271` | ✅ (`:3816`) |
| `Filter.blur`, `Filter.shadow` | ~20 call sites (`HandPainter.swift:63,82`, `ArtisticRim.swift:49-241`, `WeatherScene.swift:168`, …) | ✅ (`:10257, :10273`). Note that `colorShader`/`layerShader` are `@available(watchOS, unavailable)` (`:10275-10279`), and DialKit uses no shaders ✅ |
| `ctx.resolve(Text)`, `ctx.draw(Text…)` | `DialRenderer.swift:416`, `ArtisticRim.swift:228` | ✅ |
| `Font.custom("Songti SC", …)` | `DialRenderer.swift:401`, `ArtisticRim.swift:226` | Compiles. **Whether watchOS ships "Songti SC" is unverified** (no watch simulator runtime installed). SwiftUI silently falls back to the system font if it's missing. Fog → test on device, or bundle a subset font. |
| `Synchronization`-free; no UIKit/AppKit | — | ✅ |

**App layer (outside the packages, still on the critical path)**:

| File | Blocker on watchOS |
|---|---|
| `app/App/FrameClock.swift:3,30,59-100` | `import UIKit`, `UIUpdateLink`, `UIViewRepresentable` are unavailable on watchOS (`UIUpdateLink.h:21 API_UNAVAILABLE(watchos)`) **[SDK]**. Rebuild the Watch clock on `TimelineView` (§2.6). |
| `app/App/ClockScreen.swift:4` and others | iPad-specific layout, `UIKit`. The Watch Dial needs its own SwiftUI shell. |

### 2.4 `LocationFetcher.swift` errors (exact, from the watchOS 11 typecheck)

1. `:42` `'isAuthorizedForWidgetUpdates' is unavailable in watchOS` (`CoreLocation/CLLocationManager.h:258 … API_UNAVAILABLE(watchos, tvos)`).
2. `:152` `'MKReverseGeocodingRequest' is only available in watchOS 26.0 or newer` (`MapKit/MKReverseGeocodingRequest.h:13 … watchos(26.0)`).
3. `:155` `'addressRepresentations' … watchOS 26.0` (`MKMapItem.h:34`).
4. `:159` `'address' … watchOS 26.0`.

Logic bug that compiles but misbehaves: the `#else` branch (`:47`) allows only `.authorizedAlways`. On watchOS `kCLAuthorizationStatusAuthorizedWhenInUse` is available, because its annotation is `API_UNAVAILABLE(macos)` only (`CLLocationManager.h:73`). So a watchOS user who grants *While Using* would never get a fix.

Other CoreLocation/MapKit availability on watchOS: `authorizationStatus` / `accuracyAuthorization` are watchOS 7+ (`CLLocationManager.h:222,243`). `requestLocation()` is declared `API_AVAILABLE(ios(9.0), macos(10.14))` (`:630`) and typechecks for watchOS (no unavailability). `CLGeocoder.reverseGeocodeLocation(_:preferredLocale:)` is `watchos(4.0, 26.0)`, deprecated from 26 (`CLGeocoder.h:34`). `isLowPowerModeEnabled` is watchOS 2+ (`NSProcessInfo.h:495`) **[SDK]**.

**Verified fix (scratch, typechecks clean on watchOS 11 `arm64`/`arm64_32` and 26; one expected deprecation warning on 26)**:
- Wrap `guard manager.isAuthorizedForWidgetUpdates` in `#if os(iOS)`. On watchOS the widget path must not request location; it reads the App Group instead (Report 008 §1.7).
- Change `#if os(iOS)` → `#if os(iOS) || os(watchOS)` for the `WhenInUse || Always` guard.
- `if #available(iOS 26, macOS 26, watchOS 26, *)`, plus `@available(watchOS, deprecated: 26.0)` on `performLegacyGeocode`.

### 2.5 `WidgetCenter`

`WidgetCenter` is `@available(iOS 14.0, macOS 11.0, watchOS 9.0, …)`. `reloadTimelines(ofKind:)` and `reloadAllTimelines()` are available, and `currentConfigurations()` async is watchOS 11+ (`WidgetKit…arm64e-apple-watchos.swiftinterface:432-449`) **[SDK]**. Neither package currently calls `WidgetCenter`, so there is no gap.

### 2.6 Canvas frame-rate and battery recommendations (wrist-up)

Apple publishes no per-model Canvas fps or mW figures for Apple Watch. The guidance below combines documented principles with repo facts:
- **Principles**: the display's refresh is set by "the animation with the highest frame rate", and halving a secondary animation from 60 to 30 fps saved "up to 20%" battery; dark OLED content saves "up to 70%" display power ([WWDC22/10083](https://developer.apple.com/videos/play/wwdc2022/10083/)). Canvas exists for "a high enough number of elements" where per-view overhead is too much ([WWDC21/10021](https://developer.apple.com/videos/play/wwdc2021/10021/)).
- **Repo facts**: the iPad tiers are 30 fps passive / 120 Hz scrub / 1 Hz nightstand (`FrameClock.swift:93-97`). Each frame stacks ~20 offscreen `blur`/`shadow` filter passes plus particle loops (70 snowflakes, 60–100 raindrops; `WeatherScene.swift:66,99`).
- **Recommended Watch tiers [Inferred]**:

| State | Schedule | Content |
|---|---|---|
| Wrist up, active | `TimelineView(.animation(minimumInterval: 1/30, paused: !active))` | `surface: .widgetFull`-like density (fewer particles: reuse the `compact` paths), Living Hands motion, second hand stepped per second, or an 8 Hz sweep as on iPad (`DialFrame` `beat`). Avoid 60 fps. |
| Crown scrubbing | `.animation(minimumInterval: 1/60)` only while `onChange` fires; return to 30 on `onIdle` | Scrub preview |
| Low Power / thermal serious / Reduce Motion | `.periodic(from: .now, by: 1)` | `DialMotion.still`; mirrors the iPad `.nightstand` tier |
| Always On (`isLuminanceReduced`) | `.everyMinute` (handle `.seconds` if it arrives) | `.monochrome` ink, no Glass*/weather/blur, second hand hidden or parked, dark plate |

- **Validate on device**: Instruments *SwiftUI* + *Hitches* + *Energy Log* on S9 (arm64_32/arm64) and S10/Ultra 3. If 30 fps hitches, the first cuts are the blur passes (`ArtisticRim`, `GlassStars` `blur(R*0.08)`) **[Inferred]**.

---

## 3. Digital Crown, Double Tap, and XcodeGen

### 3.1 `.digitalCrownRotation`

SDK signatures (`SwiftUI…arm64e-apple-watchos.swiftinterface:6863-6893`) **[SDK]**; docs: [detent variant](https://developer.apple.com/documentation/swiftui/view/digitalcrownrotation(detent:from:through:by:sensitivity:iscontinuous:ishapticfeedbackenabled:onchange:onidle:)), [continuous variant](https://developer.apple.com/documentation/swiftui/view/digitalcrownrotation(_:from:through:sensitivity:iscontinuous:ishapticfeedbackenabled:onchange:onidle:)), [DigitalCrownEvent](https://developer.apple.com/documentation/swiftui/digitalcrownevent):

```swift
// watchOS 9+: detents (value "settles on multiples of stride"), haptic per detent
func digitalCrownRotation<V: BinaryFloatingPoint>(detent: Binding<V>, from: V, through: V, by stride: V.Stride,
    sensitivity: DigitalCrownRotationalSensitivity = .high, isContinuous: Bool = false,
    isHapticFeedbackEnabled: Bool = true,
    onChange: @escaping (DigitalCrownEvent) -> Void = { _ in }, onIdle: @escaping () -> Void = { })
// (also a BinaryInteger overload)
// watchOS 9+: continuous value with onChange(offset, velocity) / onIdle
func digitalCrownRotation<V: BinaryFloatingPoint>(_ binding: Binding<V>, from: V, through: V, sensitivity: …,
    isContinuous: Bool = false, isHapticFeedbackEnabled: Bool = true, onChange: …, onIdle: …)
```

- `isContinuous: true` wraps past min/max (use it for a 24 h scrub ring). `isHapticFeedbackEnabled` toggles haptic clicks. `onIdle` fires when the Crown settles, which is the place to snap back to "now" and drop the fps tier.
- The view must be `.focusable()` (doc examples; `focusable(_:)` `:9670`). Crown input goes to the focused view instead of scrolling, so put the dial in a plain non-scrolling container and the Crown won't be hijacked. `digitalCrownAccessory(_:)` (`:6833-6835`) can hide or show the system Crown indicator **[SDK]**.
- **Recommendation**: `detent:` with `by: 1.0/12` h (5-minute steps), `sensitivity: .low`, haptics on, so each detent feels like a ratchet. Map onto the existing `bezelRotation` / Time-Scrubbing preview (`DialFrame.swift:69-72`).

### 3.2 Double Tap — `handGestureShortcut(.primaryAction)`

- `func handGestureShortcut(_ shortcut: HandGestureShortcut, isEnabled: Bool = true)`; `HandGestureShortcut.primaryAction` is `@available(iOS 18, macOS 15, tvOS 18, watchOS 11)` (`SwiftUI…:9073-9081`) **[SDK]**.
- It works on Series 9+ and Ultra 2+. You assign it to a button-like control (Button, Toggle, NavigationLink, TextField), **one per scene**. The system highlights the control. Priority is primary action > scroll view > vertical tab pagination. It fires only if the control is on screen ([Enabling double tap](https://developer.apple.com/documentation/watchos-apps/enabling-double-tap); [WWDC24/10205](https://developer.apple.com/videos/play/wwdc2024/10205/)). Widgets and Live Activities in the Smart Stack can carry a primary action too.
- `scrollInputBehavior(_:for: .handGestureShortcut)` (watchOS 11+, `:19784-19808`) can disable Double Tap scrolling when the dial is inside a scroll container **[SDK]**.
- **Recommendation**: make the dial's existing "manual relay / summon companion" action (`DialFrame.manualRelay`, which iPad calls "live double-tap") a zero-chrome `Button` with `.buttonStyle(.plain)` and `.handGestureShortcut(.primaryAction)`. Keep the dial out of a `ScrollView`.

### 3.3 XcodeGen `project.yml` for single-target watchOS app + watchOS widget

Apple references: single-target watchOS apps need only the app target. Widgets and app intents live in extra targets. A watchOS 9.2+ deployment target refuses dual-target builds ([Migrating to a single-target watchOS app](https://developer.apple.com/documentation/watchos-apps/migrating-to-a-single-target-watchos-app)). The iOS bundle ID must prefix the watch bundle ID (`<ios>.watchkitapp`). Set `WKCompanionAppBundleIdentifier` to the iOS `CFBundleIdentifier`. `WKRunsIndependentlyOfCompanionApp = YES` lets users install either app ([TN3157](https://developer.apple.com/documentation/technotes/tn3157-updating-your-watchos-project-for-swiftui-and-widgetkit); [WKCompanionAppBundleIdentifier](https://developer.apple.com/documentation/bundleresources/information-property-list/wkcompanionappbundleidentifier); [WKRunsIndependentlyOfCompanionApp](https://developer.apple.com/documentation/bundleresources/information-property-list/wkrunsindependentlyofcompanionapp)). The Xcode 27.3 "watchOS App Base" template sets `PRODUCT_BUNDLE_IDENTIFIER = <ios>.watchkitapp`, `SKIP_INSTALL = YES`, `INFOPLIST_KEY_WKCompanionAppBundleIdentifier`, and `TARGETED_DEVICE_FAMILY = 4`. The Widget Extension template uses `TargetIdentifier com.apple.dt.widgetExtension.watchOS` with WidgetKit + SwiftUI **[Local, Xcode templates]**.

Verified layout (locally generated and **`** BUILD SUCCEEDED **`** with Xcode 27.3) **[Local]**. Merge into the existing `app/project.yml`:

```yaml
options:
  deploymentTarget:
    iOS: "18.0"
    watchOS: "11.0"
targets:
  PangmiClock:                       # existing iOS target: add one dependency
    dependencies:
      - target: PangmiClockWatch
        embed: true
  PangmiClockWatch:
    type: application
    platform: watchOS
    sources: [Watch]
    dependencies:
      - package: ClockCore
        product: ClockCore
      - package: ClockCore
        product: DialKit
      - target: PangmiClockWatchWidgets
        embed: true
    entitlements:
      path: Resources/PangmiClockWatch.entitlements
      properties:
        com.apple.security.application-groups: [group.com.pangmiclock.shared]
    info:
      path: Resources/Watch-Info.plist
      properties:
        CFBundleDisplayName: PangmiClock
        CFBundleLocalizations: [en, zh-Hans, zh-Hant]
        WKCompanionAppBundleIdentifier: com.pangmiclock.app
        WKRunsIndependentlyOfCompanionApp: true
        NSLocationWhenInUseUsageDescription: To place the sun, moon, and weather on your dial for where you are.
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.pangmiclock.app.watchkitapp
        TARGETED_DEVICE_FAMILY: "4"
        SKIP_INSTALL: YES
  PangmiClockWatchWidgets:
    type: app-extension
    platform: watchOS
    sources: [WatchWidget]
    dependencies:
      - package: ClockCore
        product: ClockCore
      - package: ClockCore
        product: DialKit
      - sdk: WidgetKit.framework
      - sdk: SwiftUI.framework
    entitlements:
      path: Resources/PangmiClockWatchWidgets.entitlements
      properties:
        com.apple.security.application-groups: [group.com.pangmiclock.shared]
    info:
      path: Resources/WatchWidget-Info.plist
      properties:
        CFBundleDisplayName: PangmiClock
        NSExtension:
          NSExtensionPointIdentifier: com.apple.widgetkit-extension
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.pangmiclock.app.watchkitapp.widgets
        TARGETED_DEVICE_FAMILY: "4"
        SKIP_INSTALL: YES
```

Generated result (XcodeGen 2.49.1):
- The iOS target gets **"Embed Watch Content"** with `dstSubfolderSpec = 16`, `dstPath = "$(CONTENTS_FOLDER_PATH)/Watch"`.
- The watch target gets **"Embed Foundation Extensions"** with `dstSubfolderSpec = 13` (PlugIns).
- `productType` is `com.apple.product-type.application` for the watch app and `…app-extension` for the widget. `SDKROOT = watchos`, `WATCHOS_DEPLOYMENT_TARGET = 11.0`.
- Built bundle: `PangmiClock.app/Watch/PangmiClockWatch.app/PlugIns/PangmiClockWatchWidgets.appex`. Xcode's `ValidateEmbeddedBinary` passed.

Notes:
- Do **not** use `application.watchapp2` / `watchkit2-extension`. Those are the legacy dual-target types.
- Do **not** put `NSWidgetWantsLocation` on the watch widget. Its eligibility API doesn't exist on watchOS (Report 008 §1.7).
- I did not verify the bare `WKApplication = YES` Info.plist key. Apple's doc page has no body and Xcode's templates don't set it. Omit it unless a device install asks for it.
- **Open risk**: [XcodeGen #1613](https://github.com/yonaskolb/XcodeGen/issues/1613) / [PR #1614](https://github.com/yonaskolb/XcodeGen/pull/1614) report that Xcode 26 device installs reject `Watch/` embedding ("must be embedded in the parent app bundle's PlugIns directory"). The maintainer suspects a stray `NSExtension` key instead. The workaround is a `postGenCommand` `sed` to `dstSubfolderSpec = 13; dstPath = ""`. Verify with a real device install before you adopt the workaround.

---

## 4. New Fog / Risks

1. **1 Hz Always On for third-party apps**: undocumented. Needs an S10/S11/Ultra 3 device test that logs `context.cadence` under `isLuminanceReduced`.
2. **Return to Clock timer semantics**: does a wrist raise or interaction restart the 1 h window, and do other apps' notifications end frontmost? Undocumented; needs a device test.
3. **"Songti SC" on watchOS**: availability unverified, and no watchOS simulator runtime is installed. It may fall back silently. Consider bundling a subset CJK serif.
4. **Watch Canvas performance**: ~20 blur/shadow passes per frame. Needs Instruments numbers on S9 (arm64_32) vs S10+ before you lock in the 30 fps tier.
5. **XcodeGen `Watch/` vs `PlugIns/` embedding** on Xcode 26+ device install (§3.3).
6. **App-layer rewrite**: `FrameClock` (`UIUpdateLink`) and `ClockScreen` (UIKit) can't be shared. The Watch Dial needs a `TimelineView`-driven shell. Only `DialKit`/`ClockCore` port unchanged.

---

## 5. Primary Source References

### Local (Xcode 27.3, 27C47; `WatchOS27.3.sdk`; XcodeGen 2.49.1)
- `SwiftUICore.framework/Modules/SwiftUICore.swiftmodule/arm64e-apple-watchos.swiftinterface`: `Canvas` 4403–4435; `BlendMode` 3816–3818, `.plusLighter` 10208; `Filter.shadow/blur/colorShader` 10257–10279; `isLuminanceReduced` 14096–14102; `TimelineSchedule` / `TimelineScheduleMode` / `Periodic` / `EveryMinute` / `Explicit` 22847–22944.
- `SwiftUI.framework/Modules/SwiftUI.swiftmodule/arm64e-apple-watchos.swiftinterface`: `AnimationTimelineSchedule` 2164–2183; `digitalCrownAccessory` 6833–6835; `digitalCrownRotation` 6863–6893; `handGestureShortcut` / `HandGestureShortcut` 9073–9081; `focusable` 9670; `ScrollInputKind.handGestureShortcut` 19778–19808; `TimelineView.Context.Cadence` 26918–26949.
- `CoreLocation.framework/Headers/CLLocationManager.h:73, 222, 243, 258, 630`; `CLGeocoder.h:23-52`.
- `MapKit.framework/Headers/MKReverseGeocodingRequest.h:13`; `MKMapItem.h:34`; `MKAddressRepresentations.h:21`; `MKPlacemark.h:16`.
- `Synchronization.swiftmodule/arm64e-apple-watchos.swiftinterface:8` (Mutex, watchOS 11).
- `WidgetKit…arm64e-apple-watchos.swiftinterface:432-449` (`WidgetCenter`).
- `UIKit.framework/Headers/UIUpdateLink.h:21`; `UIApplication.h:641`; `QuartzCore.framework/Headers/CADisplayLink.h:17`.
- `WatchKit.framework/Headers/WKApplication.h:33`; `WKExtension.h:56-57`; `WKExtendedRuntimeSession.h:29-62`.
- `Foundation.framework/Headers/NSProcessInfo.h:495`; `SDKSettings.json` (archs, valid deployment targets).
- Xcode templates: `Platforms/WatchOS.platform/Developer/Library/Xcode/Templates/Project Templates/watchOS/{Application/App, Application/watchOS App Base, Application Extension/Widget Extension}.xctemplate/TemplateInfo.plist`.

### Apple Developer Documentation, HIG, Support, Newsroom
- [Designing your app for the Always On state](https://developer.apple.com/documentation/watchos-apps/designing-your-app-for-the-always-on-state)
- [Updating watchOS apps with timelines](https://developer.apple.com/documentation/watchos-apps/updating-watchos-apps-with-timelines)
- [TimelineScheduleMode](https://developer.apple.com/documentation/swiftui/timelineschedulemode) · [AnimationTimelineSchedule](https://developer.apple.com/documentation/swiftui/animationtimelineschedule) · [isLuminanceReduced](https://developer.apple.com/documentation/swiftui/environmentvalues/isluminancereduced)
- [Taking advantage of frontmost app state](https://developer.apple.com/documentation/watchkit/taking-advantage-of-frontmost-app-state) · [WKApplication.openSystemURL(_:)](https://developer.apple.com/documentation/watchkit/wkapplication/opensystemurl(_:))
- [WKSupportsAlwaysOnDisplay](https://developer.apple.com/documentation/bundleresources/information-property-list/wksupportsalwaysondisplay) · [WKCompanionAppBundleIdentifier](https://developer.apple.com/documentation/bundleresources/information-property-list/wkcompanionappbundleidentifier) · [WKRunsIndependentlyOfCompanionApp](https://developer.apple.com/documentation/bundleresources/information-property-list/wkrunsindependentlyofcompanionapp)
- [digitalCrownRotation (detent)](https://developer.apple.com/documentation/swiftui/view/digitalcrownrotation(detent:from:through:by:sensitivity:iscontinuous:ishapticfeedbackenabled:onchange:onidle:)) · [digitalCrownRotation (continuous)](https://developer.apple.com/documentation/swiftui/view/digitalcrownrotation(_:from:through:sensitivity:iscontinuous:ishapticfeedbackenabled:onchange:onidle:))
- [Enabling the double-tap gesture on Apple Watch](https://developer.apple.com/documentation/watchos-apps/enabling-double-tap) · [handGestureShortcut(_:isEnabled:)](https://developer.apple.com/documentation/swiftui/view/handgestureshortcut(_:isenabled:))
- [Migrating to a single-target watchOS app](https://developer.apple.com/documentation/watchos-apps/migrating-to-a-single-target-watchos-app) · [TN3157](https://developer.apple.com/documentation/technotes/tn3157-updating-your-watchos-project-for-swiftui-and-widgetkit)
- [HIG: Always On](https://developer.apple.com/design/human-interface-guidelines/always-on)
- [Apple Support: Adjust the display settings on Apple Watch](https://support.apple.com/guide/watch/adjust-the-display-settings-apd127ec93ac/watchos) · [HT 105074: Use the Always On feature](https://support.apple.com/en-us/105074) · [Ultra 3 Tech Specs](https://support.apple.com/en-us/125095)
- [Newsroom: Introducing Apple Watch Series 10](https://www.apple.com/newsroom/2024/09/introducing-apple-watch-series-10/) · [Introducing Apple Watch Ultra 3](https://www.apple.com/newsroom/2025/09/introducing-apple-watch-ultra-3/)

### WWDC
- [WWDC21/10002 What's new in watchOS 8](https://developer.apple.com/videos/play/wwdc2021/10002/) (Always On, `isLuminanceReduced`, TimelineView cadences, Canvas on watchOS)
- [WWDC21/10021 Add rich graphics to your SwiftUI app](https://developer.apple.com/videos/play/wwdc2021/10021/) (Canvas, TimelineView)
- [WWDC22/10083 Power down: Improve battery consumption](https://developer.apple.com/videos/play/wwdc2022/10083/) (frame rate and dark-OLED savings)
- [WWDC24/10205 What's new in watchOS 11](https://developer.apple.com/videos/play/wwdc2024/10205/) (Double Tap primary action)
- [WWDC25/334 What's new in watchOS 26](https://developer.apple.com/videos/play/wwdc2025/334/) (arm64 on S9+/Ultra 2, Standard Architectures)

### Tooling / secondary
- [XcodeGen ProjectSpec](https://github.com/yonaskolb/XcodeGen/blob/master/Docs/ProjectSpec.md) · [Issue #1613](https://github.com/yonaskolb/XcodeGen/issues/1613) · [PR #1614](https://github.com/yonaskolb/XcodeGen/pull/1614)
- [9to5Mac: faces and apps supporting 1Hz (2025-12-17)](https://9to5mac.com/2025/12/17/these-faces-and-apps-support-1hz-display-on-apple-watch-ultra-3-and-series-11/) **[Secondary]**

### Repository
- `app/Packages/ClockCore/Package.swift`; `Sources/ClockCore/{LocationFetcher,LunisolarEngine,KeepAwake,SharedStore,SharedPlaces}.swift`; `Sources/DialKit/{DialCanvas,DialRenderer,DialFrame,ArtisticRim,WeatherScene,Glass*,LivingHands,HandPainter}.swift`; `Sources/CAstronomy/astronomy.c`
- `app/App/FrameClock.swift`, `app/App/ClockScreen.swift`, `app/project.yml`
- Related: [Report 006](006-ios-widgetkit-location-and-geocoding.md), [Report 008](008-watchos-complications-watchface-and-sync.md)
