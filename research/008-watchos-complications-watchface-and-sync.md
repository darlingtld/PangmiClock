# Research Report 008: watchOS 11+ WidgetKit Complications, Smart Stack, `.watchface` Presets, and iPhone ↔ Watch Sync

- **Ticket**: `wayfinder/tickets/049-watchos-complications-smart-stack-watchface-and-sync-research.md`
- **Parent map**: `map-008` (Apple Watch: Watch Dial App, Watch Complications, Smart Stack, and Shareable `.watchface` Presets)
- **Date**: 2026-12-29
- **Scope**: Platform constraints for adding a watchOS app + watchOS WidgetKit extension to PangmiClock (currently iOS/iPadOS 18.0, Swift 6.0, XcodeGen), covering complication families and sizes, rendering modes, location, Smart Stack relevance, `CLKWatchFaceLibrary` / `.watchface` presets, `WatchConnectivity`, App Group isolation, StoreKit 2 on watchOS, and Open-Meteo quota coordination.
- **Primary sources**: Apple Developer Documentation and Human Interface Guidelines (`developer.apple.com`), WWDC20/10100, WWDC21/10003, WWDC22/10050, WWDC22/10051, WWDC23/10029, WWDC24/10205, local Xcode 27.3 (`27C47`) SDKs `WatchOS27.3.sdk` and `iPhoneOS27.3.sdk` (headers and `.swiftinterface` files), and the PangmiClock source under `app/`.
- **Notation**: `[Inferred / To confirm]` marks claims that no first-party source states outright. They need on-device verification.

SDK paths below are relative to `$(xcrun --sdk watchos --show-sdk-path)` (`WatchOS27.3.sdk`) or `$(xcrun --sdk iphoneos --show-sdk-path)` (`iPhoneOS27.3.sdk`). `WK.swiftinterface` means `System/Library/Frameworks/WidgetKit.framework/Modules/WidgetKit.swiftmodule/arm64e-apple-watchos.swiftinterface`.

---

## Executive Summary & Decision Inputs

1. **Complication families**: watchOS supports exactly four WidgetKit families: `accessoryCircular`, `accessoryCorner` (watchOS only), `accessoryRectangular`, and `accessoryInline`. `system*` families are `@available(watchOS, unavailable)` (`WK.swiftinterface:639-679`). Only `accessoryRectangular` and `accessoryCircular` appear in the Smart Stack (HIG Widgets). The HIG publishes point sizes for 40/41/44/45/49 mm; 42 mm (Series 10/11) and 46 mm are covered only by the Smart Stack table and the PDF scale factors, so the dial must be built size-adaptive (`context.displaySize`, `GeometryReader`/`Canvas` size) rather than from hard-coded tables.
2. **Rendering**: Apple Watch uses only `.fullColor` and `.accented`. **`.vibrant` is "Not supported" on Apple Watch** (HIG Widgets rendering-mode table). In `.accented`, primary content is tinted white and `widgetAccentable()` content takes the watch face color. `WidgetAccentedRenderingMode.fullColor` on `Image` is **ignored on watchOS**. The existing iOS `mono = renderingMode != .fullColor || luminanceReduced` → `DialInk.monochrome` mapping (`app/Widget/DialWidget.swift:193`) transfers directly. `containerBackground(for: .widget)` is shown **only in the Smart Stack, never on the watch face** (WWDC23/10029).
3. **Budget & cadence**: A WidgetKit complication gets **up to 75 reloads per day**. A complication on the active face counts as "always viewed", so it sits at the high end of that range (Migrating ClockKit complications to WidgetKit). Entries should be **≥ ~5 min apart** (Keeping a widget up to date). Complications do not animate, and Buttons are not interactive *on the face*: a tap launches the app. **Interactive `Button(intent:)` works only in the Smart Stack** (watchOS 11+, WWDC24/10205). `widgetURL(_:)` is available on watchOS 9+ (`WK.swiftinterface:476`) and is the tap-to-open-Watch-Dial route. Apple publishes no watchOS widget memory cap. iOS widgets are observed to hit `EXC_RESOURCE … limit=30 MB` (Apple Developer Forums). Treat ≤ 30 MB as the design ceiling `[Inferred / To confirm on device]`.
4. **Location on watchOS widgets is a hard divergence from iOS**: `CLLocationManager.isAuthorizedForWidgetUpdates` is `API_UNAVAILABLE(watchos, tvos)` (`WatchOS27.3.sdk … CLLocationManager.h:258`). The current shared `LocationFetcher.fetch(isWidget: true)` (`app/Packages/ClockCore/Sources/ClockCore/LocationFetcher.swift:42-44`) will **not compile** for a watchOS target, and its watchOS app branch wrongly requires `.authorizedAlways` (`:47-49`). **Decision input**: on watchOS, the Watch app resolves location (`WhenInUse`, `requestLocation()`), writes it to the *watch's* App Group, and the complication **reads the cached place only**. Do not depend on `NSWidgetWantsLocation` inside the watch widget extension.
5. **Smart Stack (watchOS 11+)**: Implement `AppIntentTimelineProvider.relevance() async -> WidgetRelevance<Intent>` (watchOS 11.0+) and call `RelevantIntentManager.shared.updateRelevantIntents(_:)` on each timeline/data refresh. Use `RelevantContext.date(interval:kind:)` / `date(range:kind:)` (watchOS 26+; `date(from:to:)` is deprecated in 26) for **rain onset / steep temperature-shift windows** and Solar Term (节气) days, then call `WidgetCenter.shared.invalidateRelevance(ofKind:)` when the forecast changes. On watchOS, `TimelineEntryRelevance` scores are **not** used by the Smart Stack; the `relevance()` callback is (Increasing the visibility of widgets in Smart Stacks). watchOS 26+ also offers `RelevanceConfiguration` + `RelevanceEntriesProvider`, which lets a widget appear multiple times, but people cannot pin those widgets.
6. **`.watchface` presets**: `CLKWatchFaceLibrary().addWatchFace(at:completionHandler:)` exists on **iOS 14+ and watchOS 7+** with 5 error codes (`notFileURL=1, invalidFile=2, permissionDenied=3, faceNotAvailable=4, noURL=5`; `ClockKit.framework/Headers/CLKWatchFaceLibrary.h`). `.watchface` is an **undocumented ZIP** (third-party analyses show `face.json`, `metadata.json`, `snapshot.png`, `no_borders_snapshot.png`, `Resources/`, `complicationData/`). It **must be authored by configuring a face on a watch/Watch app/watchOS simulator and emailing it** (email also yields the preview image). **Complications from development builds are rejected**: every complication on the face must come from an app with a valid App Store ID (App Store or TestFlight). This means presets can be authored only **after** the watch app ships to TestFlight/App Store. Gate the button on `WCSession.default.isPaired` (iOS). On `faceNotAvailable` (for example Modular Ultra or Wayfinder on non-Ultra models), fall back to a universally available face such as Modular or Infograph.
7. **Sync & isolation**: App Group containers are **per-device**. The iPhone's `group.com.pangmiclock.shared` and the Watch's container of the same name never auto-sync. WatchConnectivity is the bridge, and Apple calls it "an opportunistic optimization, rather than the primary means" of data. Sizing: undocumented limits (private symbols, reported) are **262,144 B application context and 65,536 B userInfo/message**. Measured PangmiClock payloads: settings + Pass + current + 10 saved places ≈ **1.5 KB**; full `WeatherSnapshot` (96 h + 388 quarter-hours) ≈ **46 KB raw JSON / ~6 KB zlib**; watch-trimmed (36 h + 96 quarter-hours) ≈ **14 KB raw / ~2 KB zlib**. **Recommendation**: `updateApplicationContext` with one latest-state dictionary (`settings`, `places.saved`, `places.selected`, `places.current`, `pass.active`, and a compressed trimmed `WeatherSnapshot` `Data`). Optionally use `transferCurrentComplicationUserInfo` (budget **50/day**) when a fresh forecast lands while a complication is active.
8. **StoreKit 2 on watchOS**: `Transaction.currentEntitlements`, `Transaction.updates`, `AppStore.sync()`, and `Product.purchase(options:)` are all available on watchOS 8+ (`StoreKit … arm64e-apple-watchos.swiftinterface:2402, 2418, 2865, 3129`). Purchases are "available to your app on all of the customer's devices" (Apple In-App Purchase overview), and universal purchase covers both platforms. **The Watch app should run the same `PassStore.refresh()` logic natively** and mirror the result into the *watch* App Group. The WC-delivered `pass.active` is only a fast-path hint and must never be the sole entitlement source.
9. **Quota**: `SharedStore.dailyCallCap = 36` is enforced per container (`SharedStore.swift:9, 112-121`), so a naive watch port **doubles** the effective daily Open-Meteo usage to 72/day per user. **Decision input**: make the iPhone the primary fetcher, push trimmed snapshots to the Watch, and give the Watch its own **small sub-cap** (for example 8/day) used only when no fresh snapshot (≤ 60–90 min) arrived via WC. Keep the shared `LocationKey` cell key so both devices dedupe on the same cell.

---

## 1. WidgetKit watchOS Complications & Rendering

### 1.1 Families (watchOS SDK)

`WK.swiftinterface:639-679` (`WatchOS27.3.sdk`):

| Family | watchOS availability | Where it appears on Apple Watch (HIG Widgets) | ClockKit families it replaces (Migrating ClockKit) |
|---|---|---|---|
| `accessoryCircular` | `watchOS 9.0` | Complications **and Smart Stack** | `graphicCircular`, `graphicBezel`, `graphicExtraLarge` (X-Large face scales it up) |
| `accessoryCorner` | `watchOS 9.0` (iOS/macOS/visionOS unavailable) | Complications only | `graphicCorner` (+ many former `utilitarianSmall` slots, WWDC22/10051) |
| `accessoryRectangular` | `watchOS 9.0` | Complications **and Smart Stack** | `graphicRectangular` |
| `accessoryInline` | `watchOS 9.0` | Complications only (one tap target) | `utilitarianSmallFlat`, `utilitarianLarge` |
| `systemSmall/Medium/Large/ExtraLarge` | `@available(watchOS, unavailable)` | — | — |

Family-specific behavior (WWDC22/10051):
- **`accessoryCorner`**: the SwiftUI content is auto-clipped to a circle. Use `.widgetLabel { Text / Gauge / ProgressView }` for the curved auxiliary content, which the *face* renders. The circular content shrinks automatically when a label is present.
- **`accessoryCircular`**: on Infograph, `.widgetLabel` text draws along the bezel. Check `@Environment(\.showsWidgetLabel)` to avoid duplicating information. On the X-Large face the same content is scaled up, and Apple says not to pack it more densely.
- **`accessoryInline`**: the face extracts only `Text` + `Image` and renders them in its own font and color, flat or curved. Use `ViewThatFits` for multiple lengths (WWDC22/10050; Creating views for widgets…).
- **Rectangular face slots never show `widgetLabel`.**

### 1.2 Point dimensions per case size

The HIG Complications page covers 40/41/44/45/49 mm. The HIG Widgets page adds Smart Stack sizes, including 42/46 mm. Supporting multiple watch sizes maps cases to devices: **40/44 = Series 4–6 & SE; 41/45 = Series 7–9; 42/46 = Series 10/11; 49 = Ultra**.

**Graphic image/safe content sizes (HIG Complications, pt):**

| Layout | 40mm | 41mm | 44mm | 45mm / 49mm |
|---|---|---|---|---|
| Circular image (`accessoryCircular`) | 42×42 | 44.5×44.5 | 47×47 | 50×50 |
| Circular closed gauge | 27×27 | 28.5×28.5 | 31×31 | 32×32 |
| Circular stack (not text) | 28×14 | 29.5×15 | 31×16 | 33.5×16.5 |
| Extra-Large circular image | 120×120 | 127×127 | 132×132 | 143×143 |
| Corner circular | 32×32 | 34×34 | 36×36 | 38×38 |
| Corner gauge / text image | 20×20 | 21×21 | 22×22 | 24×24 |
| Rectangular large image **without** title | 162×69 | 171.5×73 | 184×78 | 193×82 |
| Rectangular large image **with** title | 150×47 | 159×50 | 171×54 | 178.5×56 |
| Inline (utilitarian large flat) | 10–22×10 (40/42) | 10.5–23.5×10.5 | N/A | 12–26×12 |

Default text: circular 12/12.5/13/14.5 pt, corner 10/10.5/11/12 pt, rectangular 16.5/17.5/18/19.5 pt (40/41/44/45+49), all **SF Rounded** (Medium; Semibold for corner). The system applies a circular mask to circular and corner images, and a 4 pt corner radius to rectangular large images. Use line widths ≥ 2 pt.

**Smart Stack widget sizes (HIG Widgets, watchOS dimensions, updated 2026-10-13, pt):**

| 40mm | 41mm | 42mm | 44mm | 45mm | 46mm | 49mm (Ultra 1/2) | 49mm (Ultra 3/4) |
|---|---|---|---|---|---|---|---|
| 152×69.5 | 165×72.5 | 176×72.5 | 173×76.5 | 184×80.5 | 194×80.5 | 191×81.5 | 198×81.5 |

**42/46 mm complication sizes are not published.** The PDF auto-scaling table gives 42 mm (Series 10) = **106 %** (same as 41 mm) and 45/46/49 mm = **119 %** (Supporting multiple watch sizes). Inference: 42 mm complication slots ≈ 41 mm values and 46 mm ≈ 45 mm values `[Inferred / To confirm via Xcode previews on Series 10/11 simulators]`. **Engineering rule**: never hard-code dial radii. `TimelineProviderContext.displaySize` (`WK.swiftinterface:1299`) and the `Canvas` renderer size give the exact slot size at runtime. Safe areas do not apply: WidgetKit complications use **content margins**, `ignoresSafeArea` has no effect, and `contentMarginsDisabled()` + `widgetContentMargins` are the tools (Creating views for widgets…). PangmiClock already uses `.contentMarginsDisabled()` (`DialWidget.swift:412`).

### 1.3 `widgetRenderingMode`, `widgetAccentable()`, `containerBackground`

- `WidgetRenderingMode { fullColor, accented, vibrant }` (`WK.swiftinterface:745-748`). Per the HIG Widgets table, Apple Watch uses **full-color and accented for both Smart Stack and complications. Vibrant is "Not supported"** (vibrant is iOS/iPadOS Lock Screen and StandBy night mode).
- **Accented** on watchOS: the system splits the view tree into a primary group (tinted **white**) and an accent group (`widgetAccentable()`, tinted **in the watch face color**). It preserves only opacity, and some faces invert (WWDC22/10050; Optimizing your widget for accented rendering mode). `Image.widgetAccentedRenderingMode(_:)` (watchOS 11+, `WK.swiftinterface:172-186`) offers `.accented / .desaturated / .accentedDesaturated / .fullColor`. **`.fullColor` is ignored on watchOS** "to make sure the widget blends in with the watch face".
- Design consequence for the Dial: the Temperature Keeper's thermal colors and the gold Solar Term ink cannot carry meaning in accented mode (HIG: "Avoid using color as the only way to communicate important information"). Mark the hands, the 节气 marker, and the current-temperature numeral with `widgetAccentable()`, and keep the hour ring in the primary group. `DialWidgetView` already routes `renderingMode != .fullColor || isLuminanceReduced` to `.monochrome` ink (`DialWidget.swift:193`).
- **`containerBackground(for: .widget) { … }`** (SwiftUI watchOS 10+, `SwiftUI … arm64e-apple-watchos.swiftinterface:5070-5073`): on watchOS it is **"selectively used by the system and … will only appear in the watchOS Smart Stack and not on the watch face"** (WWDC23/10029). Without one, Smart Stack rectangular widgets get a dark material. HIG asks for "a colorful background that conveys meaning". For PangmiClock that is the existing `DialTheme(...).surround` sky gradient keyed to sun altitude, which is ideal. Use `@Environment(\.showsWidgetContainerBackground)` to branch. Mark backgrounds removable. `containerBackgroundRemovable(false)` excludes the widget from contexts that require removal (Displaying the right widget background).
- `AccessoryWidgetBackground()` (watchOS 9+, `WK.swiftinterface:481`) gives the standard translucent disc behind circular and corner content.
- **Always-On / privacy**: use `@Environment(\.isLuminanceReduced)` (SwiftUICore watchOS) to drop seconds and particle effects. **If `privacySensitive(_:)` is not used anywhere, the system shows a redacted placeholder instead of a live complication** when the wearer enables redaction (Migrating ClockKit… note). Weather and time are not sensitive, but test the redacted state.

### 1.4 SwiftUI `Canvas`, rendering limits, and memory

- `Canvas<Symbols>` (`renderer: (inout GraphicsContext, CGSize) -> Void`) is available in watchOS SwiftUICore (`SwiftUICore … arm64e-apple-watchos.swiftinterface:4403-4434`). The existing `DialCanvas` can be reused if `DialKit`/`ClockCore` gain `.watchOS(.v11)` in `Package.swift` (today only `.iOS(.v18), .macOS(.v15)`, `app/Packages/ClockCore/Package.swift:7`).
- Constraints from Apple: complications "show a snapshot of the app's data at a particular point in time, they **don't support features like animation**". Blur and gradient effects get "only **one or two frames** in which to render". "If the user touches your complication, the system launches your app instead of passing the touch event" (Migrating ClockKit complications to WidgetKit). WidgetKit renders views ahead of time in a separate process (Keeping a widget up to date).
- **Memory cap**: Apple documents **no** watchOS widget-extension memory limit. The only first-party evidence is Apple Developer Forums reports of iOS widgets crashing with `EXC_RESOURCE RESOURCE_TYPE_MEMORY (limit=30 MB)`. Treat **≤ 30 MB peak** as the watchOS ceiling and expect less headroom `[Inferred / To confirm with Instruments on Series 9/10 + SE]`. Practical rules: decode only the trimmed snapshot (≈ 14 KB JSON), never decode the 367-day archive inside the extension, and keep `Canvas` paths procedural (no large raster assets).
- **Execution time**: no fixed wall-clock limit is documented ("widgets can only access limited resources and a request may not have enough time to complete", Making network requests in a widget extension). Prefer background `URLSession` with `onBackgroundURLSessionEvents(matching:_:)` for any in-extension network work.

### 1.5 Reload budget & `TimelineEntry` cadence

- Watch complications: **"up to 75 updates per day, based on how often they're viewed. If you have a complication on the Apple Watch face, it's always considered viewed, so your budget tends towards the higher end of that range."** (Migrating ClockKit complications to WidgetKit). The general WidgetKit range of 40–70/day for a frequently viewed widget (≈ every 15–60 min) is in Keeping a widget up to date.
- Entries should be **at least about 5 minutes apart**, and WidgetKit coalesces reloads. Budget-free reloads include: containing app in foreground, an App Intent performed by the widget, locale change, Dynamic Type or Accessibility change (Keeping a widget up to date).
- **PangmiClock implication**: the iOS provider emits 1-minute entries for 30 min then 5-minute entries (60 entries, `DialWidget.swift:95-97`). On watchOS, use the system's live time rendering for the hands (`Text(date, style: .time)` or a `TimelineView`-free approach: the face itself shows time, so complications normally show *sky state, temperature, and 节气*, not a ticking second hand). Emit **5–15 min entries** spanning 2–3 h, with `.after(start + 30–60 min)` reloads. That fits comfortably within the ~75/day budget.
- Background tasks for the Watch app: "up to four background refresh tasks per hour, if you have a complication on the active watch face" (WWDC21/10003). Apps with an active complication get priority (Keeping your watchOS content up to date).

### 1.6 `widgetURL` → Watch Dial

- `View.widgetURL(_ url: URL?)` is available on `watchOS 9.0` (`WK.swiftinterface:473-476`). The existing iOS deep link `pangmiclock://place/<id|current>` (`DialWidget.swift:188`) can be reused unchanged, handled by the watch app's `.onOpenURL`.
- On the **watch face**, the whole complication is a single tap target that launches the Watch app (Migrating ClockKit…). In the **Smart Stack** (watchOS 11+), `Button(intent:)` / `Toggle(intent:)` (`_AppIntents_SwiftUI … arm64e-apple-watchos.swiftinterface:202-220`, watchOS 10+) run an intent without launching the app. Areas outside buttons launch the app (HIG Widgets → Adding interactivity). HIG: "**Define a different deep link for each complication**" so each family opens the most relevant screen (for example rectangular → Dial with the forecast ring, corner → Almanac).

### 1.7 `NSWidgetWantsLocation` / CoreLocation inside a watchOS widget extension

Verified from `WatchOS27.3.sdk/System/Library/Frameworks/CoreLocation.framework/Headers/CLLocationManager.h`:

| API | iOS | watchOS |
|---|---|---|
| `isAuthorizedForWidgetUpdates` (`:258`) | iOS 14+ | **`API_UNAVAILABLE(watchos, tvos)`** |
| `requestWhenInUseAuthorization()` (`:488`) | ✓ | ✓ (watchOS availability inherited from the class) |
| `requestLocation()` (`:630`) | ✓ | ✓ |
| `accuracyAuthorization` (`:243`) | ✓ | `watchos(7.0)` |
| `kCLAuthorizationStatusAuthorizedWhenInUse` (`:68-76`) | ✓ | ✓ ("should be used on iOS, tvOS and watchOS") |
| `CLLocationUpdate.liveUpdates`, diagnostics (`CLLocationUpdater.h:23-127`) | iOS 17/18+ | watchOS 10/11+ |
| `CLServiceSession` (`CLServiceSession.h:13`) | iOS 18+ | watchOS 11+ |
| `MKReverseGeocodingRequest` (`MapKit … MKReverseGeocodingRequest.h:13`) | iOS 26+ | **watchOS 26+** |
| `CLGeocoder.reverseGeocodeLocation(_:preferredLocale:)` (`CLGeocoder.h:34`) | deprecated 26 | `watchos(4.0, 26.0)` deprecated |

- `NSWidgetWantsLocation`'s documentation is platform-agnostic ("set the value to `true` in the widget extension's Info.plist… the containing app must request authorization", NSWidgetWantsLocation; Accessing location information in widgets). However, the **only documented eligibility check, `isAuthorizedForWidgetUpdates`, does not exist on watchOS**. The 15-minute "in use after viewed" model is documented only for iOS (WWDC21/10048, Report 006 §1.2). Apple Developer Forums threads describe watchOS complications whose `CLLocationManager` "never gets location permission … and times out" despite `NSWidgetWantsLocation = YES`.
- **Decision**: treat in-extension location on watchOS as unsupported for PangmiClock `[Inferred / To confirm on device]`:
  1. The **Watch app** requests `WhenInUse` (its own `NSLocationWhenInUseUsageDescription`) and resolves a one-shot `requestLocation()` (`kCLAccuracyHundredMeters`) on launch, `scenePhase == .active`, and in `WKApplicationRefreshBackgroundTask` while authorized. It writes `"places.current"` through the existing monotonic `SharedPlaces.saveCurrentLocation(_:)` into the **watch** App Group, then calls `WidgetCenter.shared.reloadTimelines(ofKind:)`.
  2. Alternatively, the **iPhone** forwards its `"places.current"` via WC (§4). The watch keeps whichever has the newer `updatedAt` (logic already in `SharedPlaces.saveCurrentLocation`, `SharedPlaces.swift:176-201`).
  3. The **watch widget never calls CoreLocation**. It reads `SharedPlaces.currentLocation()`.
- **Required code changes for Swift 6 builds (flag, not done here)**: `LocationFetcher.fetch` must wrap `manager.isAuthorizedForWidgetUpdates` in `#if os(iOS)`, and its `#else` branch (`status == .authorizedAlways` only, `LocationFetcher.swift:47-48`) must also accept `.authorizedWhenInUse` on watchOS. Reverse geocoding on watchOS 11–25 must use the deprecated `CLGeocoder` path, and `MKReverseGeocodingRequest` from watchOS 26 (same `#available` split as `PlaceGeocoder`, with `watchOS 26` added to the check).

---

## 2. watchOS 11+ Smart Stack & Relevance

### 2.1 What the system consults on Apple Watch

From Increasing the visibility of widgets in Smart Stacks (clue table):

| App-provided clue | iOS/iPadOS | watchOS |
|---|---|---|
| `TimelineEntry.relevance` score + duration | Yes | **No** |
| Donate `PredictableIntent` | Yes | **No** |
| Timeline provider's `relevance()` callback | No | **Yes** |
| `RelevantIntent`s via `RelevantIntentManager` | No | **Yes** |
| `RelevanceConfiguration` + `RelevanceEntriesProvider` | No | **Yes** (watchOS only) |

(WWDC23/10029 shows `TimelineEntryRelevance` in a watchOS 10 sample, but the current documentation table says watchOS does not consult it. Follow the docs and the watchOS 11 API.)

### 2.2 Exact API signatures (`WatchOS27.3.sdk`)

```swift
// WidgetKit.swiftinterface:56-60, 306-325, 151-158, 1124-1140, 452-456
@available(iOS 18.0, macOS 15.0, watchOS 11.0, visionOS 26.0, *)
public struct WidgetRelevance<Configuration> { public init(_ attributes: [WidgetRelevanceAttribute<Configuration>]) }
extension WidgetRelevanceAttribute where Configuration: WidgetConfigurationIntent {
  public init(configuration: Configuration, context: RelevanceKit.RelevantContext)
  public init(configuration: Configuration, group: WidgetRelevanceGroup)   // .named(_:), .ungrouped, .automatic
}
protocol AppIntentTimelineProvider { /* … */ func relevance() async -> WidgetRelevance<Self.Intent> } // watchOS 11.0+
extension WidgetCenter { public func invalidateRelevance(ofKind kind: String) }                    // watchOS 11.0+

// AppIntents.swiftinterface:8979-8989 (watchOS 10.0+)
final class RelevantIntentManager { static let shared; func updateRelevantIntents(_ relevantIntents: [RelevantIntent]) async throws }
struct RelevantIntent { init<I: WidgetConfigurationIntent>(_ intent: I, widgetKind: String, relevance: RelevantContext) }

// RelevanceKit.swiftinterface (moved from AppIntents in *OS 26)
RelevantContext.date(_:)                                   // watchOS 10+
RelevantContext.date(from:to:)                             // deprecated watchOS 26 → use date(interval:kind:) / date(range:kind:)
RelevantContext.date(interval: DateInterval, kind: .informational | .default | .scheduled) // watchOS 26+
RelevantContext.location(_ exact: CLRegion)                // watchOS 10+
RelevantContext.location(inferred: .home | .work | .school | .commute)
RelevantContext.sleep(.wakeup | .bedtime), .fitness(.workoutActive | .activityRingsIncomplete), .hardware(headphones: .connected)

// watchOS 26+: RelevanceConfiguration + RelevanceEntriesProvider { relevance(); entry(configuration:context:); placeholder(context:) }
```

There is **no weather-change `RelevantContext`**. Weather surfacing must be expressed as **date windows** computed from PangmiClock's own forecast.

### 2.3 Recommended weather / Solar Term relevance

Derived from `WeatherSnapshot.hours` (`precipitationProbability`, `weatherCode`, `apparentTemperature`; `app/Packages/ClockCore/Sources/ClockCore/Weather.swift`) and `LunisolarEngine` 节气 dates:

1. **Rain onset**: the first hour in the next 12 h where `precipitationProbability ≥ 50` (or WMO category `.rain/.storm/.snow`) after a dry hour. Emit `RelevantContext.date(interval: DateInterval(start: onset - 45 min, end: onset + 30 min), kind: .informational)`.
2. **Steep feels-like shift**: `|ΔapparentTemperature| ≥ 6 °C within 3 h`. Window: 60 min before the shift through its midpoint.
3. **Solar Term day** (立春, 冬至 …): `date(interval: local day of the term, kind: .informational)`, plus an **inferred `.wakeup`** sleep context only if HealthKit sleep permission exists. That requires HealthKit sleep authorization (Smart Stacks doc "Important" note), so default to **date-only**.
4. **Location**: `RelevantContext.location(inferred: .commute)` needs the person's location permission for the app *and* widget extension (Smart Stacks doc "Important"). Optional.

Flow (Smart Stacks doc, steps 1–4; WWDC23/10029; WWDC24/10205): build intents per saved city (`DialWidgetIntent` with `CityEntity`). Return them from `relevance()`. Call `RelevantIntentManager.shared.updateRelevantIntents(_:)` at the end of `timeline(for:in:)` **and** in the Watch app whenever a WC snapshot arrives. Call `WidgetCenter.shared.invalidateRelevance(ofKind: "DialWidget")` after forecast or city changes. Relevance is a suggestion only: "there's no guarantee your widget will always appear" (WWDC24/10205). For testing, enable **Settings > Developer > WidgetKit Developer Mode** to bypass rotation limits (Smart Stacks doc).

**Configurability caveat**: on watchOS, `AppIntentConfiguration` intents "aren't user configurable. Instead, they represent items that your app can dynamically configure". Supply them via `recommendations()` (Migrating ClockKit…; WWDC22/10050). The iOS `DialProvider` currently omits `recommendations()`, which defaults to configurable-on-iOS behavior. The watch provider **must** return `[AppIntentRecommendation(intent:description:)]` for "Current Location" plus each saved city.

**Interactivity** (watchOS 11+, WWDC24/10205): all watchOS widget families support `Button(intent:)` / `Toggle(intent:)` in the Smart Stack. `AccessoryWidgetGroup` (watchOS 11+, `WK.swiftinterface:1019-1121`) offers ≤ 3 circular or rounded-square tap targets in `accessoryRectangular`. Possible use: "Now · +3 h · 节气" mini-dials, each `Link`ing to a Dial mode. Use `requestConfirmation(conditions: .lowConfidenceSource)` only for destructive intents (not needed here).

---

## 3. `CLKWatchFaceLibrary` & `.watchface` Presets

### 3.1 API contract

`ClockKit.framework/Headers/CLKWatchFaceLibrary.h`, identical in `iPhoneOS27.3.sdk` and `WatchOS27.3.sdk`:

```objc
extern NSString * const CLKWatchFaceLibraryErrorDomain API_AVAILABLE(watchos(7.0), ios(14.0));
typedef NS_ENUM(NSInteger, CLKWatchFaceLibraryErrorCode) {
    CLKWatchFaceLibraryErrorCodeNotFileURL = 1,       // "No file was found at the specified URL."
    CLKWatchFaceLibraryErrorCodeInvalidFile = 2,      // "wasn't a valid watch face file"
    CLKWatchFaceLibraryErrorCodePermissionDenied = 3, // "does not have permission to read the specified file"
    CLKWatchFaceLibraryErrorCodeFaceNotAvailable = 4, // "not available on this device"
    CLKWatchFaceLibraryErrorCodeNoURL = 5,
} API_AVAILABLE(watchos(7.0), ios(14.0));
API_AVAILABLE(watchos(7.0), ios(14.0))
@interface CLKWatchFaceLibrary : NSObject
// The completionHandler will always be called on the main thread.
- (void)addWatchFaceAtURL:(NSURL *)fileURL completionHandler:(void (^)(NSError * _Nullable))handler;
@end
```

Swift: `CLKWatchFaceLibrary().addWatchFace(at: url) { (error: Error?) in … }`. Compare `(error as NSError).code` with `CLKWatchFaceLibrary.ErrorCode.faceNotAvailable.rawValue` (WWDC20/10100 sample). It is not `async`-annotated. Wrap it in `withCheckedContinuation` on `@MainActor`. ClockKit itself is otherwise deprecated for complications on watchOS 9+ ("use WidgetKit instead", `ClockKit … swiftinterface`), but `CLKWatchFaceLibrary` remains the only face-import API.

Rules from Sharing an Apple Watch face, WWDC20/10100, and HIG Watch faces:
- **Only call it in response to a tap on an official "Add Apple Watch Face" button**, displayed together with a **preview image** of the face (assets from Apple Design Resources).
- **iOS**: check `WCSession.default.isPaired` (after `activate()`) before offering any face (`WCSession.h`: `paired` is `__WATCHOS_UNAVAILABLE`). On success, the iOS Watch app opens with "Add to My Faces".
- Ship the `.watchface` file in the **iOS app bundle** (and/or the WatchKit App group for watchOS).
- Web hosting: MIME type `application/vnd.apple.watchface`. Safari then prompts installation. QR/NFC links work too.

### 3.2 `.watchface` file structure

Apple documents only the contents semantically: "configuration, color, any images it displays, and its complications … may also include `userInfo` or `userActivity` data", plus a sample entry so it previews without the app installed (Sharing an Apple Watch face; WWDC20/10100). **The binary format is private and undocumented.** Third-party reverse-engineering (`banjun/WatchFaceDumper`, `forcequitOS/FaceRead`, filext.com, and a published `Photos.watchface` listing) consistently shows a **ZIP** containing `face.json` (face bundle ID such as `com.apple.NTK…FaceBundle`, colors, slots), `metadata.json` (complication slot → app/extension identifiers and sample data), `snapshot.png`, `no_borders_snapshot.png`, `Resources/`, and `complicationData/` (non-Apple sources). **Do not hand-edit or generate `.watchface` files.** Apple expects them exported from the system, and `invalidFile = 2` is the failure mode.

### 3.3 Authoring workflow and bundle-ID binding

1. Ship the watch app + watchOS widget extension to **TestFlight or the App Store first**. "All of the complications on the watch face must come from apps that have a **valid App Store ID** … If you try to use complications from a development build, the system won't recognize the development ID" (Sharing an Apple Watch face). "The App Store Connect ID needs to be included in the watch face file" (WWDC20/10100).
2. On a physical Watch (long-press → Edit → Share), in the iOS Watch app (face gallery → share), or in the **watchOS simulator** ("You don't need an Apple Watch to share watch faces"), configure the face with PangmiClock complications in each slot and the chosen color. Use **Options → "Include without data"** to strip personal `userInfo`.
3. **Email it to yourself**. Email is the only share method that includes both the `.watchface` and the preview PNG. Drag both into the Xcode iOS app target resources (in XcodeGen, add the files under `app/Resources/WatchFaces/` with `buildPhase: resources`).
4. **WidgetKit binding**: a face slot references the complication by **app (App Store ID) + widget extension bundle identifier + widget `kind` + (for `AppIntentConfiguration`) the encoded intent** `[Inferred / To confirm by inspecting an exported file]`. The public ClockKit migration API expresses exactly this tuple: `CLKComplicationAppIntentWidgetMigrationConfiguration(kind:extensionBundleIdentifier:intent:localizedDisplayName:)` (`WatchOS27.3.sdk ClockKit … swiftinterface:29-35`). **Therefore freeze, from the first TestFlight build onward**: the watch widget extension bundle ID (convention `com.pangmiclock.app.watchkitapp.widgets`, per Apple's sample layout `<ios-id>.watchkitapp.<Widget>` in Transferring data with Watch Connectivity), the `kind` string (`"DialWidget"` or a dedicated `"WatchDial"`), and the `DialWidgetIntent`/`CityEntity` identifiers (`"current"` + saved-city IDs). Renaming any of them orphans every distributed preset. Prefer presets that use **"Current Location"** (`id: "current"`) so an incoming face never references a city the recipient lacks. WidgetKit has no equivalent of ClockKit's `handleSharedComplicationDescriptors(_:)`, so the intent must resolve gracefully to a fallback.

### 3.4 Failure modes

| Situation | Behavior | Handling |
|---|---|---|
| iPhone has no paired Watch | `WCSession.isPaired == false` (iOS only) | Hide the "Add Apple Watch Face" section (WWDC20/10100, Sharing doc) |
| Face unavailable on model (for example **Modular Ultra** and **Wayfinder** are Ultra faces; Infograph/Meridian/Modular Compact are Series 4+; Nike/Hermès need matching hardware) | Completion error `faceNotAvailable = 4` | "Check for errors … and provide a face that anyone can install". Immediately retry with a fallback (`Modular`/`Infograph`) without showing an error (HIG Watch faces; WWDC20/10100 fallback sample). Label each preview with supported devices |
| App not available in recipient's region | Complication absent from face | Expected. Document it in UI copy (WWDC20/10100) |
| PangmiClock watch app not installed | System prompts to install missing apps (Sharing doc) | Acquisition benefit |
| Bundled file missing or corrupt | `notFileURL = 1` / `invalidFile = 2` | Build-time resource check |
| Development build | Complications not recognized | Test only with TestFlight builds |

### 3.5 App Review considerations

The App Review Guidelines contain **no `.watchface`-specific rule**. The relevant clauses are **2.5.16** ("Widgets, extensions, and notifications should be related to the content and functionality of your app"), **2.3 / 2.3.1** (accurate metadata, so do not advertise faces a user's model cannot install), **2.5.18** (no display ads in watchOS apps or widgets), and the brand rules (official Add Watch Face asset and Apple bezels per Marketing Resources and Identity Guidelines, linked from Sharing an Apple Watch face). Ship with an iOS-only fallback face and the paired-watch gate so reviewers without a Watch see no broken button.

---

## 4. WatchConnectivity, App Group Isolation, StoreKit 2, and Quota

### 4.1 App Groups are per-device

- An app group "allows multiple apps developed by the same team to access one or more shared containers", and you "need to register app groups for iOS, iPadOS, tvOS, visionOS, and watchOS apps" (Configuring app groups). The container is local storage that `FileManager.containerURL(forSecurityApplicationGroupIdentifier:)` / `UserDefaults(suiteName:)` return **on that device**. No documentation describes cross-device syncing. Apple's own WatchConnectivity sample uses an App Group on the **watch** (watch app + watch widget) and moves data from iPhone → watch **only via WC**, persisting it "to the shared `UserDefaults`" and then calling `reloadTimelines(ofKind:)` (Transferring data with Watch Connectivity). WWDC21/10003 likewise lists iCloud (Keychain, CloudKit), WatchConnectivity, and URLSession as the only cross-device channels.
- **Confirmed**: iPhone `group.com.pangmiclock.shared` ≠ Watch `group.com.pangmiclock.shared`. Reusing the same identifier string is fine and lets `SharedStore`/`SharedPlaces` compile unchanged (`SharedStore.swift:8`), but each device has its own `settings`, `places.*`, `pass.active`, `quota.*`, `backoff.*`, and `wx_*.json`. New entitlements are needed in `project.yml`: watch app + watch widget extension → `com.apple.security.application-groups: [group.com.pangmiclock.shared]`.

### 4.2 Transport comparison (`WCSession.h` + docs)

| API | Delivery | Wake behavior | Size (undocumented, reported private symbols `WCPayloadSize…`) | Fit for PangmiClock |
|---|---|---|---|---|
| `updateApplicationContext(_:) throws` | Latest-only; **replaces** the previous pending dictionary. Delivered "when the opportunity arises, with the goal of having the data ready … by the time the counterpart wakes up". Readable via `receivedApplicationContext`. Callable when unreachable | Background; delegate `didReceiveApplicationContext` on next launch | **262,144 B** | **Primary**: settings, saved and selected places, current place, Pass hint, trimmed snapshot |
| `transferUserInfo(_:) -> WCSessionUserInfoTransfer` | **Guaranteed, FIFO queued**, continues after the sender exits, cancellable. **Not supported in Simulator** | Background | **65,536 B** | Event-style changes only (for example "city deleted"). Not needed if context carries full state |
| `transferCurrentComplicationUserInfo(_:)` (iOS only) | Jumps the queue when `isComplicationEnabled`. **50/day** (`remainingComplicationUserInfoTransfers`). When over budget it degrades to a normal userInfo. Only one outstanding | System **launches the watch extension in background** to update complications | 65,536 B (userInfo) | Fresh forecast while a complication is active |
| `sendMessage(_:replyHandler:errorHandler:)` / `sendMessageData` | Immediate, needs `isReachable`. Watch → iPhone **wakes the iOS app in background**. iPhone → watch does **not** wake the watch. Reply handler on a background thread | Live only | **65,536 B** | Watch-app-foreground "refresh now" request to the iPhone |
| `transferFile(_:metadata:)` | Queued. Moved into `Documents/Inbox`, deleted when the delegate returns | Background | No small cap (file) | Not needed |

Sources: `iPhoneOS27.3.sdk WatchConnectivity.framework/Headers/WCSession.h`; updateApplicationContext(_:), transferUserInfo(_:), sendMessage(_:replyHandler:errorHandler:), transferCurrentComplicationUserInfo(_:) docs; Transferring data with Watch Connectivity (50/day); WWDC21/10003. Sizes come from the private symbols `WCPayloadSizeLimitApplicationContext/UserInfo/Message` reported on Stack Overflow (answer 35076706) and later blogs. Apple documents only `WCErrorCodePayloadTooLarge = 7009` (`WCError.h`). Treat the limits as **subject to change** and keep payloads ≤ 64 KB.

Operational rules:
- Activate `WCSession.default` with a delegate **at launch** on both sides. Delegate callbacks arrive on a **non-main serial queue**, so hop to `@MainActor`. `activationState` must be `.activated` before calls ("programmer error" otherwise). Handle `sessionDidBecomeInactive`/`sessionDidDeactivate` on iOS (watch switching) by reactivating.
- Values must be **property-list types**. Send JSON-encoded `Data` (`Codable` models already exist) rather than nested dictionaries.
- watchOS: complete every `WKWatchConnectivityRefreshBackgroundTask` (`WatchKit … WKBackgroundTask.h:93`) once `hasContentPending == false`. Uncompleted tasks burn budget and crash (Transferring data with Watch Connectivity).
- Errors to handle: `deviceNotPaired 7005`, `watchAppNotInstalled 7006`, `notReachable 7007`, `payloadTooLarge 7009`, `sessionInactive 7016`, `companionAppNotInstalled 7018` (`WCError.h`).
- Apple: WC "isn't always available … use the WatchConnectivity framework as an **opportunistic optimization**, rather than the primary means of supplying fresh data" (Keeping your watchOS content up to date). WC is also unusable under **Family Setup** (WWDC21/10003).

### 4.3 Payload sizing for PangmiClock (measured)

Encoded with the same field layout as `WeatherSnapshot`/`HourWeather`/`QuarterHourTemperature` (`Weather.swift`), using Swift `JSONEncoder`'s default `Date` encoding (Double). Random realistic values. Python `json` compact + `zlib` level 6:

| Payload | Raw JSON | zlib |
|---|---|---|
| Full forecast snapshot: 96 hourly (`past_hours=24` + `forecast_hours=72`) + 388 quarter-hours (`past_minutely_15=100` + `forecast_minutely_15=288`, `OpenMeteoProvider.swift:78-86`) | **≈ 46.0 KiB** | **≈ 6.0 KiB** |
| Hourly-only, 96 h | ≈ 20.6 KiB | ≈ 3.1 KiB |
| **Watch-trimmed**: next 36 h hourly + 96 quarter-hours (24 h) | **≈ 14.1 KiB** | **≈ 2.1 KiB** |
| `Settings` + `pass.active` + `places.current` + 10 saved `Place`s + `places.selected` | ≈ 1.4 KiB | ≈ 0.5 KiB |
| 367-day archive (`/v1/archive`, ~8,800 hours) | ≈ 1.9 MiB `[Inferred, scaling of hourly row ≈ 220 B]` | — |

**Recommendation**: one `updateApplicationContext` dictionary `{ "v": 1, "state": Data(JSON of settings+places+pass), "wx": Data(zlib(JSON of trimmed snapshot)), "wxKey": LocationKey.storageName, "sentAt": Date }`, ≈ 3–17 KB, well under 64 KB and 256 KB. Sync **at most 2 snapshots** (current location + selected city). Never sync the archive over WC. The Almanac Scrub past the forecast on the watch should either be omitted or fetched by the watch on demand.

### 4.4 StoreKit 2 on watchOS 11+

`WatchOS27.3.sdk StoreKit.framework/Modules/StoreKit.swiftmodule/arm64e-apple-watchos.swiftinterface`:
- `struct Transaction` (watchOS 8.0+, `:1887-1888`). `static var currentEntitlements` (`:2402`; `currentEntitlements(for:)` deprecated watchOS 11.4 in favor of `currentEntitlements(for productID:)` (`:2405-2426`) and `Product.currentEntitlements` (back-deployed)). `static var updates` (`:2418`). `AppStore.sync()` (watchOS 8.0+, `:2864-2865`). `Product.purchase(options:)` `@MainActor` (watchOS 8.0+, `:3127-3129`).
- Apple In-App Purchase overview: StoreKit "notifies your app, making the transactions … **available to your app on all of the customer's devices**". Universal purchase lets one purchase span platforms ("Add platforms", App Store Connect Help). `currentEntitlements` excludes refunded or revoked items (currentEntitlements doc), matching the existing `t.revocationDate == nil` filter (`app/App/PassStore.swift:32`).
- **Standalone behavior**: the watch reaches the App Store directly over known Wi-Fi or cellular when the iPhone isn't nearby ("Proxy through iPhone → known network → cellular", Keeping your watchOS content up to date). `currentEntitlements` serves cached signed transactions offline `[Inferred / To confirm on device in Airplane-mode-with-Wi-Fi and phone-off scenarios]`.
- **Decision input**: compile `PassStore` into the Watch app as-is. Run `refresh()` at launch and on `Transaction.updates`, and mirror the result into the **watch** App Group's `pass.active` so the watch widget's `WeatherService` gate (`SharedStore.swift:184`) works. Treat the iPhone's WC `pass.active` as a **hint only**: apply `true` immediately for snappy UX, but let a verified watch-side `refresh()` override it. Never down-grade on a WC `false` without a local check. Product IDs and subscription group (`PassStore.swift:8-9`) must be enabled for the watchOS platform in App Store Connect (watch app shares the iOS app record as a companion) `[To confirm in App Store Connect]`. `#if GRANT_PASS` must also be set in the watch Debug config.

### 4.5 Combined Open-Meteo quota (36 calls/day)

- `SharedStore.claimCall` counts `quota.count` per calendar day **in the local container** (`SharedStore.swift:112-121`). The iOS app and iOS widget already share one counter. A watch app + watch widget would get a **second, independent 36**, so a user with both devices could make up to **72 calls/day** against an allowance designed for 36.
- Watch-side network is constrained anyway: background refresh ≤ 4/hour with an active complication (WWDC21/10003), and requests may proxy through the phone.
- **Recommended coordination**:
  1. **iPhone is the primary fetcher** (existing `WeatherService` + 15–30 min desk loop + hourly widget). After each successful fetch for the current or selected cell, push the trimmed snapshot via `updateApplicationContext` (and `transferCurrentComplicationUserInfo` if `isComplicationEnabled`, ≤ 50/day).
  2. The **watch stores received snapshots** with `SharedStore.save(_:for:)` keyed by the same `LocationKey` (0.01° / 0.05° reduced cells), so the watch `WeatherService` cache check (`now - fetchedAt < maxAge`) is satisfied with zero network calls.
  3. Give the **watch its own sub-cap** (for example `dailyCallCap = 8` via a platform-conditional constant or init parameter). It fetches directly only when no snapshot newer than ~60–90 min exists for its cell (phone absent, Family Setup, or phone app never opened). Apply the same `backoffUntil()` / travel cooldown.
  4. Optionally include the iPhone's `quota.count` and `quota.day` in the context so the watch can **subtract** them (`watchAllowance = min(8, 36 - phoneCount)`), keeping the per-user total ≤ 36 when both are active `[Design choice; no platform constraint]`.

---

## 5. Repo-Specific Gaps Surfaced

| # | Gap | Evidence |
|---|---|---|
| 1 | `ClockCore`/`DialKit` declare no watchOS platform | `app/Packages/ClockCore/Package.swift:7` (`[.iOS(.v18), .macOS(.v15)]`) |
| 2 | `LocationFetcher` uses `isAuthorizedForWidgetUpdates` unguarded (watchOS-unavailable) and requires `.authorizedAlways` on non-iOS | `LocationFetcher.swift:42-50`; `WatchOS27.3.sdk CLLocationManager.h:258` |
| 3 | `PlaceGeocoder` `#available(iOS 26, macOS 26, *)` lacks `watchOS 26` | `LocationFetcher.swift:151` |
| 4 | Quota cap is per container, not per user | `SharedStore.swift:9, 112-121` |
| 5 | `DialProvider` has no `recommendations()`, which watchOS needs for preconfigured intents | `DialWidget.swift:60-160`; Migrating ClockKit… |
| 6 | No `relevance()` implementation | `DialWidget.swift`; Smart Stacks doc |
| 7 | `project.yml` has only an iOS deployment target and no watch targets or entitlements | `app/project.yml:4-5, 21-112` |
| 8 | 1-minute timeline entries would waste the watch budget | `DialWidget.swift:95-97`; Keeping a widget up to date (≥ ~5 min) |

---

## 6. Primary Source References

### Local Apple SDKs (Xcode 27.3, build 27C47)
- `WatchOS27.3.sdk/System/Library/Frameworks/WidgetKit.framework/Modules/WidgetKit.swiftmodule/arm64e-apple-watchos.swiftinterface`: `WidgetFamily` (639-679), `WidgetRenderingMode` (745-760), `widgetAccentable` (765), `WidgetAccentedRenderingMode` (172-186), `WidgetRelevance`/`WidgetRelevanceAttribute`/`WidgetRelevanceGroup` (56-60, 151-158, 306-325), `RelevanceEntriesProvider` (watchOS 26, 284-305), `WidgetCenter` + `invalidateRelevance(ofKind:)` (434-456), `widgetURL` (473-476), `AccessoryWidgetBackground` (481), `contentMarginsDisabled` (511), `containerBackgroundRemovable` (697), `showsWidgetContainerBackground` (733), `widgetLabel`/`showsWidgetLabel` (793-814), `AccessoryWidgetGroup` (1019-1121), `AppIntentTimelineProvider` (1124-1140), `TimelineProviderContext.displaySize` (1287-1300)
- `WatchOS27.3.sdk/.../RelevanceKit.framework/Modules/RelevanceKit.swiftmodule/arm64e-apple-watchos.swiftinterface`: `RelevantContext` (all cases, `DateKind`)
- `WatchOS27.3.sdk/.../AppIntents.framework/.../arm64e-apple-watchos.swiftinterface:8979-8989`: `RelevantIntentManager`, `RelevantIntent`
- `WatchOS27.3.sdk/.../_AppIntents_SwiftUI.framework/.../arm64e-apple-watchos.swiftinterface:202-220`: `Button(…, intent:)`
- `WatchOS27.3.sdk/.../SwiftUI.framework/.../arm64e-apple-watchos.swiftinterface:5070-5073` (`containerBackground`). `SwiftUICore … :4403-4434` (`Canvas`), `:14098` (`isLuminanceReduced`)
- `WatchOS27.3.sdk/.../CoreLocation.framework/Headers/CLLocationManager.h` (44-76, 243, 246-258, 488, 630). `CLLocationUpdater.h` (23-155). `CLServiceSession.h` (13-207). `CLGeocoder.h` (23-42)
- `WatchOS27.3.sdk/.../MapKit.framework/Headers/MKReverseGeocodingRequest.h:13` (watchOS 26)
- `iPhoneOS27.3.sdk` and `WatchOS27.3.sdk` `.../ClockKit.framework/Headers/CLKWatchFaceLibrary.h`. `WatchOS27.3.sdk .../ClockKit.swiftmodule/arm64e-apple-watchos.swiftinterface:29-35` (`CLKComplicationAppIntentWidgetMigrationConfiguration`)
- `iPhoneOS27.3.sdk/.../WatchConnectivity.framework/Headers/WCSession.h`, `WCError.h`. `WatchOS27.3.sdk/.../WatchKit.framework/Headers/WKBackgroundTask.h:93`
- `WatchOS27.3.sdk/.../StoreKit.framework/Modules/StoreKit.swiftmodule/arm64e-apple-watchos.swiftinterface` (1419-1435, 1887-1888, 2399-2426, 2864-2865, 3127-3129)

### Apple Developer Documentation & HIG
- [HIG: Complications](https://developer.apple.com/design/human-interface-guidelines/complications)
- [HIG: Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets) (accessory contexts, rendering-mode table, watchOS Smart Stack dimensions)
- [HIG: Watch faces](https://developer.apple.com/design/human-interface-guidelines/watch-faces)
- [Supporting multiple watch sizes](https://developer.apple.com/documentation/watchos-apps/supporting-multiple-watch-sizes)
- [Creating accessory widgets and watch complications](https://developer.apple.com/documentation/widgetkit/creating-accessory-widgets-and-watch-complications)
- [Migrating ClockKit complications to WidgetKit](https://developer.apple.com/documentation/widgetkit/converting-a-clockkit-app) (75 updates/day, no animation or interaction on the face, intents not user-configurable, family mapping)
- [Creating views for widgets, Live Activities, and watch complications](https://developer.apple.com/documentation/widgetkit/creating-views-for-widgets-live-activities-and-watch-complications)
- [Keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date)
- [Increasing the visibility of widgets in Smart Stacks](https://developer.apple.com/documentation/widgetkit/widget-suggestions-in-smart-stacks)
- [WidgetRenderingMode](https://developer.apple.com/documentation/widgetkit/widgetrenderingmode). [Optimizing your widget for accented rendering mode and Liquid Glass](https://developer.apple.com/documentation/widgetkit/optimizing-your-widget-for-accented-rendering-mode-and-liquid-glass). [Displaying the right widget background](https://developer.apple.com/documentation/widgetkit/displaying-the-right-widget-background)
- [TimelineProviderContext](https://developer.apple.com/documentation/widgetkit/timelineprovidercontext). [WidgetCenter](https://developer.apple.com/documentation/widgetkit/widgetcenter). [Making network requests in a widget extension](https://developer.apple.com/documentation/widgetkit/making-network-requests-in-a-widget-extension)
- [Accessing location information in widgets](https://developer.apple.com/documentation/widgetkit/accessing-location-information-in-widgets). [NSWidgetWantsLocation](https://developer.apple.com/documentation/bundleresources/information-property-list/nswidgetwantslocation)
- [RelevantIntentManager](https://developer.apple.com/documentation/appintents/relevantintentmanager)
- [Sharing an Apple Watch face](https://developer.apple.com/documentation/clockkit/sharing-an-apple-watch-face). [CLKWatchFaceLibrary](https://developer.apple.com/documentation/clockkit/clkwatchfacelibrary). [addWatchFace(at:completionHandler:)](https://developer.apple.com/documentation/clockkit/clkwatchfacelibrary/addwatchface(at:completionhandler:)). [CLKWatchFaceLibrary.ErrorCode](https://developer.apple.com/documentation/clockkit/clkwatchfacelibrary/errorcode)
- [Transferring data with Watch Connectivity](https://developer.apple.com/documentation/watchconnectivity/transferring-data-with-watch-connectivity). [updateApplicationContext(_:)](https://developer.apple.com/documentation/watchconnectivity/wcsession/updateapplicationcontext(_:)). [transferUserInfo(_:)](https://developer.apple.com/documentation/watchconnectivity/wcsession/transferuserinfo(_:)). [sendMessage(_:replyHandler:errorHandler:)](https://developer.apple.com/documentation/watchconnectivity/wcsession/sendmessage(_:replyhandler:errorhandler:)). [transferCurrentComplicationUserInfo(_:)](https://developer.apple.com/documentation/watchconnectivity/wcsession/transfercurrentcomplicationuserinfo(_:)). [WCError.Code.payloadTooLarge](https://developer.apple.com/documentation/watchconnectivity/wcerror/code/payloadtoolarge)
- [Keeping your watchOS content up to date](https://developer.apple.com/documentation/watchos-apps/keeping-your-watchos-app-s-content-up-to-date)
- [Configuring app groups](https://developer.apple.com/documentation/xcode/configuring-app-groups)
- [Apple In-App Purchase](https://developer.apple.com/documentation/storekit/in-app-purchase). [Transaction.currentEntitlements](https://developer.apple.com/documentation/storekit/transaction/currententitlements)
- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (2.3, 2.5.16, 2.5.18)
- [Apple Watch User Guide: Faces and features](https://support.apple.com/guide/watch/faces-and-features-apde9218b440/watchos) (Modular Ultra, Wayfinder, Infograph, Modular)

### WWDC Sessions
- [WWDC20/10100: Meet Watch Face Sharing](https://developer.apple.com/videos/play/wwdc2020/10100/)
- [WWDC21/10003: There and back again: Data transfer on Apple Watch](https://developer.apple.com/videos/play/wwdc2021/10003/)
- [WWDC22/10050: Complications and widgets: Reloaded](https://developer.apple.com/videos/play/wwdc2022/10050/)
- [WWDC22/10051: Go further with Complications in WidgetKit](https://developer.apple.com/videos/play/wwdc2022/10051/)
- [WWDC23/10029: Build widgets for the Smart Stack on Apple Watch](https://developer.apple.com/videos/play/wwdc2023/10029/)
- [WWDC24/10205: What's new in watchOS 11](https://developer.apple.com/videos/play/wwdc2024/10205/)

### Secondary / Reverse-Engineering (non-authoritative, used only where Apple is silent)
- Stack Overflow answer 35076706 (private `WCPayloadSizeLimit*` symbols: 262,144 / 65,536 / 65,536 B)
- `banjun/WatchFaceDumper`, `forcequitOS/FaceRead`, filext.com `.watchface` entry (ZIP with `face.json`, `metadata.json`, snapshots)
- Apple Developer Forums WidgetKit threads (iOS widget `EXC_RESOURCE … limit=30 MB`; watchOS widget CoreLocation time-outs)

### PangmiClock Repository
- `app/Widget/DialWidget.swift` (provider 60-160, view 163-220, `widgetURL` 188, configuration 403-413)
- `app/App/PassStore.swift` (StoreKit 2 refresh/listen)
- `app/Packages/ClockCore/Sources/ClockCore/SharedStore.swift` (App Group, `dailyCallCap = 36`, quota, `WeatherService`)
- `app/Packages/ClockCore/Sources/ClockCore/SharedPlaces.swift` (`Place`, monotonic `saveCurrentLocation`, label cache)
- `app/Packages/ClockCore/Sources/ClockCore/LocationFetcher.swift`, `Weather.swift`, `OpenMeteoProvider.swift`
- `app/Packages/ClockCore/Package.swift`, `app/project.yml`
