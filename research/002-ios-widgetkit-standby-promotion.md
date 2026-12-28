# Research Report 002: iOS/iPadOS WidgetKit, StandBy, and ProMotion Rendering Constraints

- **Ticket**: `wayfinder/tickets/002-ios-widgetkit-standby-promotion-constraints.md`
- **Date**: 2026-12-25
- **Scope**: Hard Apple platform constraints governing a live astronomical-meteorological analog timepiece across iPhone/iPad full-screen interactive app, iPhone StandBy, and Home Screen widgets (WidgetKit).
- **Primary Sources**: Official Apple Developer Documentation (`developer.apple.com`), Apple Human Interface Guidelines, WWDC Session Transcripts (WWDC21/10147, WWDC23/10027, WWDC23/10028, WWDC24/10144, WWDC24/10151, WWDC25/278, WWDC26/277, WWDC26/322), Apple App Review Guidelines, Apple Support / Newsroom hardware specifications, and local Apple `iPhoneOS27.3.sdk` `.swiftinterface`, `.h`, and `.tbd` files.

---

## Executive Summary & Decision Inputs

1. **Full-Screen Rendering & ProMotion**: Unlocking >60Hz on iPhone ProMotion requires `<key>CADisableMinimumFrameDurationOnPhone</key><true/>` in `Info.plist` (not required on iPad Pro). Do not pin the **Dial** continuously at 120Hz in desk mode: Apple's ProMotion guidance explicitly classifies clock motion as low-speed animation (`8–15`, `15–24`, or `30–48 Hz`) and reserves `80–120 Hz` for high-impact motion such as interactive **Time-Scrubbing**. Always drive custom loops with `CADisplayLink` or `UIUpdateLink` using `targetTimestamp`, never `Timer`, and step down cleanly on Low Power Mode (60Hz OS cap) and `.serious`/`.critical` thermal states.
2. **StandBy Mode (iPhone)**: StandBy renders **two `.systemSmall` widgets side by side**, scaled up with the background removed. Marking the background with `.containerBackground(for: .widget)` and keeping `containerBackgroundRemovable(true)` is mandatory—opting out excludes the widget from StandBy. Low-light StandBy Night Mode switches `widgetRenderingMode` to `.vibrant` and applies an automatic monochromatic **red tint**; design opaque grayscale contrast layers rather than semi-transparent white overlays. Always-On Display (LTPO 1Hz on iPhone 14 Pro+ / 17+ / Air) suppresses widget animations (`isLuminanceReduced == true`), while StandBy timeline refreshes run at a system-defined rate exempt from the daily reload budget.
3. **Home Screen WidgetKit Hard Walls**:
   - **Memory**: Hard **30 MB** Jetsam high-watermark limit (`EXC_RESOURCE ... limit=30 MB`) for the widget extension process.
   - **Reload Budget**: Dynamic **40–70 reloads per 24 hours** per active widget instance (~15–60 min cadence); Apple recommends spacing timeline entries **at least ~5 minutes apart**.
   - **No Live Analog Hands via Public API**: `TimelineView` does not tick inside archived widgets. The only live-updating public primitives are `Text` date/timer styles and `ProgressView(timerInterval:countsDown:)`. Apple's internal `_ClockHandRotationEffect` / `_clockHandRotationEffect` is verified absent from all public SDK `.swiftinterface` files and present only as private symbols in `WidgetKit.tbd`; using it violates **App Store Review Guideline 2.5.1** and is **strictly prohibited**.
   - **No `MTKView` in WidgetKit**: `MTKView` inherits from `UIView`, and `UIViewRepresentable` is explicitly unsupported in WidgetKit. SwiftUI `ShaderLibrary` effects (`.colorEffect`/`.layerEffect`) are omitted from Apple's supported WidgetKit view catalog; widgets must render the **Dial** with pure SwiftUI `Canvas` / `Path` / gradients (or tightly budgeted pre-rasterized images).
4. **iPadOS**: Support `.systemExtraLarge` (Home Screen & Today View, up to `860×412 pt` canvas). `UIRequiresFullScreen` is deprecated in iPadOS 26 (and converts to discrete resize in iOS/iPadOS 27); the app must adopt scene-based lifecycle, support all orientations, enforce a sensible minimum window size via `.windowResizability(.contentMinSize)`, inscribe the circular **Dial** to `min(width, height)` for arbitrary Stage Manager / Split View aspect ratios, and defer Metal drawable reallocation until interactive window resizing ends.
5. **Minimum Deployment Target**: **iOS 17.0 / iPadOS 17.0** is the absolute floor (StandBy + `containerBackground(for: .widget)` + SwiftUI `ShaderLibrary`). **iOS 18.0 / iPadOS 18.0** is the recommended v1 flagship target because it natively includes `WidgetAccentedRenderingMode` (essential for iOS 18 tinted and iOS 26+ Liquid Glass Home Screen widgets), `Shader.compile(as:)` async precompilation (eliminates first-frame GPU hitch), and `UIUpdateLink`.

---

## 1. Full-Screen Rendering, Metal Shaders, and ProMotion Frame Pacing

### 1.1 ProMotion Hardware Capabilities & Discrete Refresh Ladder

ProMotion displays dynamically arbitrate refresh rates through Core Animation; apps provide hints and cannot force a specific hardware refresh rate ([Optimizing iPhone and iPad apps to support ProMotion displays](https://developer.apple.com/documentation/quartzcore/optimizing-iphone-and-ipad-apps-to-support-promotion-displays)).

Supported devices and refresh ladders from Apple's official ProMotion specification:
- **iPhone ProMotion (10Hz–120Hz)**: iPhone 13 Pro / Pro Max and later, iPhone Air, iPhone 17 and later.
- **iPad Pro ProMotion (24Hz–120Hz)**: iPad Pro 10.5-inch, iPad Pro 12.9-inch (2nd gen and later), iPad Pro 11-inch, iPad Pro 13-inch.

| Refresh Rate (Interval) | iPhone ProMotion | iPad Pro ProMotion |
|---|---|---|
| 120 Hz (8 ms) | Yes | Yes |
| 80 Hz (12 ms) | Yes | No |
| 60 Hz (16 ms) | Yes | Yes |
| 48 Hz (20 ms) | Yes | No |
| 40 Hz (25 ms) | Yes | Yes |
| 30 Hz (33 ms) | Yes | Yes |
| 24 Hz (41 ms) | Yes | Yes |
| 20 Hz (50 ms) | Yes | No |
| 16 Hz (62 ms) | Yes | No |
| 15 Hz (66 ms) | Yes | No |
| 12 Hz (83 ms) | Yes | No |
| 10 Hz (100 ms) | Yes | No |

*Source*: [Optimizing iPhone and iPad apps to support ProMotion displays](https://developer.apple.com/documentation/quartzcore/optimizing-iphone-and-ipad-apps-to-support-promotion-displays).

### 1.2 Mandatory `Info.plist` Key on iPhone

On iPhone, Core Animation caps `CADisplayLink` callbacks and `CAAnimation` animations at 60Hz unless the app explicitly opts in via `Info.plist` ([CADisableMinimumFrameDurationOnPhone](https://developer.apple.com/documentation/bundleresources/information-property-list/cadisableminimumframedurationonphone)):

```xml
<key>CADisableMinimumFrameDurationOnPhone</key>
<true/>
```

iPad Pro does **not** require this key. Standard UIKit, SwiftUI, SpriteKit, and `CAAnimation` transitions receive automatic system frame pacing, whereas custom render loops (`CADisplayLink` / `UIUpdateLink`) require this key on iPhone to reach 80Hz–120Hz.

### 1.3 SwiftUI Rendering Stack (`TimelineView`, `Canvas`, `ShaderLibrary`)

- **`TimelineView`** (`@available(iOS 15.0, *)`, [TimelineView](https://developer.apple.com/documentation/swiftui/timelineview)): Container that re-evaluates its closure on a `TimelineSchedule`—`.animation(minimumInterval:paused:)` ([AnimationTimelineSchedule](https://developer.apple.com/documentation/swiftui/animationtimelineschedule)), `.periodic(from:by:)`, `.everyMinute`, or `.explicit(_:)`. Supplies `context.date` and `context.cadence` (`.live`, `.seconds`, `.minutes`) so the **Dial** can hide the sweep-second hand when system cadence drops.
- **`Canvas`** (`@available(iOS 15.0, *)`, [Canvas](https://developer.apple.com/documentation/swiftui/canvas)): Immediate-mode 2D `GraphicsContext` renderer supporting `isOpaque`, `colorMode`, `rendersAsynchronously`, and `symbols`. **Constraint**: `Canvas` provides **no built-in interactivity or VoiceOver accessibility** for drawn primitives or embedded symbols; interactive bezel gestures (**Time-Scrubbing**) and VoiceOver accessibility summaries for the **Main Hands**, **Complication Hand**, **Celestial Indicator**, and **Apertures** must be attached via SwiftUI accessibility modifiers/overlays outside the `Canvas` draw closure.
- **`ShaderLibrary`, `.colorEffect`, `.layerEffect`, `.distortionEffect`** (`@available(iOS 17.0, *)`, verified in `SwiftUICore.swiftinterface`; [ShaderLibrary](https://developer.apple.com/documentation/swiftui/shaderlibrary), [colorEffect](https://developer.apple.com/documentation/swiftui/view/coloreffect(_:isenabled:)), [layerEffect](https://developer.apple.com/documentation/swiftui/view/layereffect(_:maxsampleoffset:isenabled:)), [WWDC24/10151](https://developer.apple.com/videos/play/wwdc2024/10151), [WWDC26/322](https://developer.apple.com/videos/play/wwdc2026/322)):
  - Runs `[[ stitchable ]]` Metal Shading Language (MSL) fragment functions directly on SwiftUI views:
    - `.colorEffect`: `[[ stitchable ]] half4 name(float2 position, half4 color, args...)` — per-pixel color transform (ideal for brushed guilloché metallic lighting, **Day/Night Transformation** color grading, luminous lume glow).
    - `.layerEffect(..., maxSampleOffset:)`: `[[ stitchable ]] half4 name(float2 position, SwiftUI::Layer layer, args...)` — neighborhood sampling via `layer.sample(float2)` (ideal for sapphire crystal refraction, drop shadows, atmospheric twilight bloom).
    - `Shader` also conforms to `ShapeStyle` (`[[ stitchable ]] half4 name(float2 position, args...)`) and exposes `dithersColor: Bool` to eliminate banding on smooth twilight/sky gradients ([Shader](https://developer.apple.com/documentation/swiftui/shader)).
  - **UIKit-backed view caveat**: Apple documents that views backed by `UIKit`/`AppKit` (`UIViewRepresentable`) may fail to render into `.colorEffect`/`.layerEffect` layers, logging a warning and displaying a placeholder image. Apply SwiftUI shaders only to pure SwiftUI / `Canvas` layers.
  - **First-frame pipeline compilation hitch**: Shaders compile lazily on first draw by default. On **iOS 18.0+**, call `try await shader.compile(as: .colorEffect | .layerEffect | .shapeStyle)` asynchronously at app launch ([Shader.compile(as:)](https://developer.apple.com/documentation/swiftui/shader/compile(as:)), [WWDC24/10144](https://developer.apple.com/videos/play/wwdc2024/10144)) to eliminate startup/scrubbing stutters.

### 1.4 `MTKView`, `CADisplayLink`, and `UIUpdateLink` Frame-Rate Control

- **`MTKView` limitation** (`@available(iOS 9.0, *)`, [MTKView](https://developer.apple.com/documentation/metalkit/mtkview)): `MTKView` inherits from `UIView`, is backed by `CAMetalLayer`, and exposes only `preferredFramesPerSecond: Int`—**not** `CAFrameRateRange`. If custom Metal rendering (`MTKView` or raw `CAMetalLayer`) is used for the **Dial**, either set `mtkView.isPaused = true` and `mtkView.enableSetNeedsDisplay = false` and trigger `mtkView.draw()` from an external `CADisplayLink`/`UIUpdateLink`, or drive `CAMetalLayer` directly.
- **`CADisplayLink`** (`preferredFrameRateRange: CAFrameRateRange`, `@available(iOS 15.0, *)`, [Optimizing ProMotion](https://developer.apple.com/documentation/quartzcore/optimizing-iphone-and-ipad-apps-to-support-promotion-displays), [WWDC21/10147](https://developer.apple.com/videos/play/wwdc2021/10147/)):
  - Never drive display animation with `Timer`/`NSTimer` (phases drift against vsync and drop frames).
  - Share a **single** display link across all synchronized dial animations.
  - **Always sample hand/celestial positions at `displayLink.targetTimestamp`** (when the frame will be composited), NOT `displayLink.timestamp`. WWDC21/10147 proves that sampling `timestamp` produces visible velocity hiccups whenever ProMotion transitions between 120Hz (8ms) and 60Hz (16ms), whereas `targetTimestamp` stays strictly linear across dynamic rate changes.
  - Compute remaining work budget as `targetTimestamp - CACurrentMediaTime()`. If work exceeds `targetTimestamp`, the next vsync callback is skipped; compute absolute time or track previous `targetTimestamp` so the clock never drifts.
- **`UIUpdateLink`** (`@available(iOS 18.0, *)`, verified in `UIUpdateLink.h`; [UIUpdateLink](https://developer.apple.com/documentation/uikit/uiupdatelink)): Modern main-thread replacement for `CADisplayLink` tied to a `UIView` or `UIWindowScene`. Automatically activates/deactivates with window visibility, adapts when moving between displays, supports `preferredFrameRateRange`, `requiresContinuousUpdates`, `wantsLowLatencyEventDispatch` (useful for ultra-responsive crown/bezel **Time-Scrubbing**), and `wantsImmediatePresentation`.

### 1.5 Battery Discipline, Low Power Mode, and Thermal Throttling

- **Apple's Frame-Rate Guidance for Clocks**: Apple's official ProMotion table ([Optimizing ProMotion](https://developer.apple.com/documentation/quartzcore/optimizing-iphone-and-ipad-apps-to-support-promotion-displays)) explicitly lists **"Clock ticking"** under *Small, low-speed animations* with suggested hints of `CAFrameRateRange(minimum: 8, maximum: 15, preferred: 0)`, `(15, 24, 0)`, or `(30, 48, 0)`—while reserving `(80, 120, 120)` sparingly for high-impact motion.
  - **Architectural takeaway**: Use **adaptive tiered pacing** in the full-screen app:
    - Interactive **Time-Scrubbing** / bezel drag / sheet transitions: `80–120 Hz` (`preferred: 120`).
    - Passive desk mode with smooth mechanical sweep second hand (e.g., 8 beats/sec horological sweep or fluid sweep): `24–30 Hz` (or `48–60 Hz` only if user enables "Ultra-Smooth Sweep" while plugged in; 120Hz idle sweep burns excessive power on OLED/GPU).
    - Passive desk mode with 1Hz quartz tick or nightstand low-power mode: `10–15 Hz` (or event-driven 1Hz tick with brief transition burst), letting LTPO ProMotion settle to its lowest active tier.
- **Low Power Mode & Limit Frame Rate**:
  - Query `ProcessInfo.processInfo.isLowPowerModeEnabled` and observe `Notification.Name.NSProcessInfoPowerStateDidChange` ([isLowPowerModeEnabled](https://developer.apple.com/documentation/foundation/processinfo/islowpowermodeenabled)).
  - In Low Power Mode (and when Accessibility → *Limit Frame Rate* is enabled), iOS/iPadOS enforces a **hard 60Hz cap** on ProMotion displays ([WWDC21/10147](https://developer.apple.com/videos/play/wwdc2021/10147/)). Low Power Mode also reduces CPU/GPU performance, dims display brightness, disables Background App Refresh, and forces Auto-Lock to 30 seconds ([Apple Support 101604](https://support.apple.com/en-us/101604)).
  - **Important**: `UIScreen.maximumFramesPerSecond` still returns `120` on ProMotion hardware even while Low Power Mode caps delivery at 60Hz ([WWDC21/10147](https://developer.apple.com/videos/play/wwdc2021/10147/)). Always inspect actual `CADisplayLink` `duration` / `targetTimestamp - timestamp`.
- **Thermal States & Anti-Oscillation Rule**:
  - Query `ProcessInfo.processInfo.thermalState` (`.nominal`, `.fair`, `.serious`, `.critical`) and observe `ProcessInfo.thermalStateDidChangeNotification` ([ProcessInfo.ThermalState](https://developer.apple.com/documentation/foundation/processinfo/thermalstate-swift.enum)).
  - When a device gets hot, Core Animation restricts >60Hz automatically. Apple explicitly warns **not** to dynamically tweak shader/render quality frame-by-frame in reaction to FPS drops inside a `CADisplayLink` callback, as doing so causes GPU throttling and an oscillating thermal feedback loop ([Optimizing ProMotion](https://developer.apple.com/documentation/quartzcore/optimizing-iphone-and-ipad-apps-to-support-promotion-displays)). Instead, switch cleanly between discrete, pre-tested quality profiles on `thermalStateDidChangeNotification` (e.g., disable expensive `.layerEffect` bloom and drop to 1Hz tick at `.serious`/`.critical`), satisfying **App Review Guideline 2.4.2** (apps must not rapidly drain battery or generate excessive heat; [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)).

---

## 2. StandBy Mode on iPhone (iOS 17+)

### 2.1 Supported Family, Scaling, and CarPlay Bonus

- StandBy renders **two `WidgetFamily.systemSmall` widgets side by side** on a dark background, scaled up to fill half the horizontal Lock Screen ([Adding StandBy and CarPlay support to your widget](https://developer.apple.com/documentation/widgetkit/adding-standby-and-carplay-support-to-your-widget), [HIG: Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets)).
- **Medium/Large/Extra-Large widgets are NOT shown in StandBy.** Only `.systemSmall` appears.
- Supporting StandBy (`.systemSmall` + removable background + legible distance-readable layout) also automatically qualifies the widget for CarPlay widgets (iOS 26+, [WWDC25/278](https://developer.apple.com/videos/play/wwdc2025/278/)).
- StandBy uses tighter margins than Home Screen widgets (standard Home Screen margin is 16 pt; StandBy uses smaller margins, [HIG: Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets)). Because `.systemSmall` is scaled up significantly on StandBy, vector `Canvas`/`Path`/SF Symbols/SwiftUI text must be preferred over low-res rasters.

### 2.2 Mandatory Removable Background (`containerBackground`)

- Every widget must declare its background with `.containerBackground(for: .widget) { ... }` (`@available(iOS 17.0, *)`, verified in `SwiftUI.swiftinterface`; [Displaying the right widget background](https://developer.apple.com/documentation/widgetkit/displaying-the-right-widget-background)).
- StandBy **removes** the container background so the widget sits directly on black/dark glass.
- If a widget calls `.containerBackgroundRemovable(false)`, Apple explicitly warns: ***"Marking a background as nonremovable excludes your widget from the widget gallery in contexts that require a removable background; for example, on the iPad Lock Screen and in StandBy."*** ([Displaying the right widget background](https://developer.apple.com/documentation/widgetkit/displaying-the-right-widget-background)).
- Use `@Environment(\.showsWidgetContainerBackground)` (`@available(iOS 15.0, *)` via `@_alwaysEmitIntoClient`) to detect when the background has been stripped (e.g., StandBy, tinted/clear Home Screen) and adapt dial bezel framing/padding accordingly.

### 2.3 Rendering Modes & StandBy Night Mode Red Tint

Apple defines three `WidgetRenderingMode` values (`@available(iOS 16.0, *)`, [Preparing widgets for additional contexts and appearances](https://developer.apple.com/documentation/widgetkit/preparing-widgets-for-additional-contexts-and-appearances), [HIG: Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets)):

| Context (iPhone / iPad) | `widgetRenderingMode` | Background | System Color Treatment |
|---|---|---|---|
| Home Screen (Light / Dark) | `.fullColor` | Shown | Unmodified colors & gradients |
| Home Screen (Tinted / Clear Liquid Glass, iOS 18+ / 26+) | `.accented` | Removed → glass / tinted backdrop | Primary & `.widgetAccentable()` groups tinted white on iOS/iPadOS; opaque images become solid white unless overridden with `.widgetAccentedRenderingMode(_:)` (iOS 18+) |
| StandBy (Normal Ambient Light) | `.fullColor` | Removed | Full color on black StandBy backdrop (note: `Developing a WidgetKit strategy` notes `.vibrant` when StandBy enters Night Mode) |
| StandBy **Night Mode** (Low Ambient Light) | `.vibrant` | Removed | Desaturated to monochrome and automatically rendered with a **red tint** |
| iPad Lock Screen (`.systemSmall`) | `.vibrant` | Removed | Monochrome without custom tint |

*Sources*: [HIG: Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets), [Preparing widgets](https://developer.apple.com/documentation/widgetkit/preparing-widgets-for-additional-contexts-and-appearances), [Optimizing your widget for accented rendering mode and Liquid Glass](https://developer.apple.com/documentation/widgetkit/optimizing-your-widget-for-accented-rendering-mode-and-liquid-glass), [WWDC25/278](https://developer.apple.com/videos/play/wwdc2025/278/).

**Design constraints for our Dial in `.vibrant` (Night Mode) and `.accented` (Tinted/Liquid Glass)**:
- **In `.vibrant` (StandBy Night Mode)**: Do **not** rely on hue differences (e.g., red vs. blue weather complication arcs) to encode meaning; everything collapses into monochrome red-tinted luminance. Per HIG: *"Render content like images, numbers, and text at full opacity. Use white or light gray for the most prominent content and darker grayscale values for secondary elements... use opaque grayscale values, rather than opacities of white, to achieve the best vibrant material effect."*
- **In `.accented` (iOS 18+ Tinted & iOS 26+ Liquid Glass)**: Tag the primary time-reading elements (**Main Hands**, key numerals, or **Complication Hand**) with `.widgetAccentable()` (`@available(iOS 16.0, *)`). Because opaque `Image` views become flat solid white by default in `.accented`, any raster dial texture or moon phase bitmap **must** apply `.widgetAccentedRenderingMode(.desaturated)` or `.accentedDesaturated` (`@available(iOS 18.0, *)`, [WWDC25/278](https://developer.apple.com/videos/play/wwdc2025/278/))—or be replaced by stroked vector geometry when `renderingMode != .fullColor`.

### 2.4 Always-On Display (AOD) Low-Hz & StandBy Refresh Behavior

- **Hardware 1Hz LTPO panel**: iPhones with Always-On Display (iPhone 14 Pro / Pro Max and later Pro models, iPhone 17, iPhone Air) drop display refresh down to **1Hz** in Always-On mode ([Apple Newsroom: iPhone 14 Pro](https://www.apple.com/au/newsroom/2022/09/apple-debuts-iphone-14-pro-and-iphone-14-pro-max/), [Apple Support: Use StandBy](https://support.apple.com/guide/iphone/use-standby-iph878d77632/26/ios/26)). On non-AOD iPhones, StandBy turns off after inactivity and wakes on tap, table nudge, or Siri. Users on AOD iPhones can choose *Automatically*, *After 20 Seconds*, or *Never* under Settings → StandBy → Display.
- **Reduced luminance & suppressed animations**: Detect Always-On dimming via `@Environment(\.isLuminanceReduced)` (`@available(iOS 16.0, *)`, [isLuminanceReduced](https://developer.apple.com/documentation/swiftui/environmentvalues/isluminancereduced)). In Always-On, **WidgetKit disables all content-update animations** to conserve battery ([Animating data updates in widgets and Live Activities](https://developer.apple.com/documentation/widgetkit/animating-data-updates-in-widgets-and-live-activities)) and dims the screen; replace large filled surfaces with crisp stroked outlines when `isLuminanceReduced == true`.
- **Budget exemption in StandBy**: Apple explicitly documents that ***"In StandBy, the system refreshes your widget’s display at a system-defined rate that doesn’t count against its budget."*** ([Keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date)). However, StandBy still displays **archived WidgetKit timeline entries**—the extension is not continuously executing.

---

## 3. Home Screen WidgetKit Constraints

### 3.1 Memory Ceiling (~30 MB Hard Jetsam Limit)

- WidgetKit extensions run in a separate, tightly constrained app-extension process subject to a **30 MB high-watermark memory limit**. Exceeding it causes immediate Jetsam termination with `EXC_RESOURCE (RESOURCE_TYPE_MEMORY: high watermark memory limit exceeded) (limit=30 MB)` (documented across Apple Developer Forums reports, e.g., [thread 842805](https://developer.apple.com/forums/thread/842805), [thread 732781](https://developer.apple.com/forums/thread/732781)).
- **Implications for our widget extension**:
  - Never load full-resolution app dial textures, large SwiftData/CoreData graphs, or unscaled photos inside `getTimeline`.
  - Prefer pure vector SwiftUI `Canvas`/`Path` rendering over per-entry pre-rendered bitmaps. If any bitmap is used (e.g., cached lunar disc or dial plate), downsample to exact widget pixel bounds (`width * scale × height * scale`) and reuse a single shared asset across entries rather than embedding distinct bitmaps per `TimelineEntry`.
  - Keep the shared App Group container payload (latest cached weather + ephemeris parameters) tiny (<100 KB JSON/property list) so decoding costs negligible RAM.

### 3.2 Daily Timeline Reload Budget & Minimum Entry Cadence

From Apple's [Keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date) and [WWDC26/277: WidgetKit foundations](https://developer.apple.com/videos/play/wwdc2026/277/):

- **Daily reload budget**: Dynamic per-widget-instance 24-hour rolling window tuned to the user's viewing habits (does not reset at midnight). For a frequently viewed widget, typical budget is **40 to 70 reloads per 24 hours** (~every 15–60 minutes). Each active widget instance gets its own budget.
- **Minimum recommended entry interval**: ***"WidgetKit imposes a minimum amount of time before it reloads a widget. Your timeline provider should create timeline entries that are at least about 5 minutes apart. WidgetKit may coalesce reloads across multiple widgets, affecting the exact time a widget is reloaded."***
- **Budget exemptions**: Reloads do not count against the daily budget when:
  - The containing app is in the foreground (though WWDC26/277 cautions frequent foreground reloads may still be throttled; issue one final reload on entering background).
  - The user taps an interactive widget `Button`/`Toggle` (App Intent).
  - The widget is refreshing in StandBy (system-defined rate).
  - Locale, Dynamic Type, Accessibility, or system appearance changes.
  - Significant location changes occur for widgets with `NSWidgetWantsLocation = true` ([Accessing location information in widgets](https://developer.apple.com/documentation/widgetkit/accessing-location-information-in-widgets)).
- **Reload policies**: `.atEnd` (request new timeline after last entry), `.after(Date)` (useful for aligning to the next weather cache refresh or astronomical transition like sunrise/sunset/Solar Term boundary), and `.never` (only reloads via `WidgetCenter` or APNs push—irrelevant for a timekeeping widget).
- **Widget animations**: Supported on timeline entry transitions (iOS 17+), capped at a **maximum duration of 2 seconds**, without `Transaction` access, and suppressed in Always-On Display ([Animating data updates](https://developer.apple.com/documentation/widgetkit/animating-data-updates-in-widgets-and-live-activities)).

### 3.3 Metal (`MTKView`) and SwiftUI `ShaderLibrary` Inside WidgetKit

| Technology | Supported in WidgetKit? | Primary-Source Basis |
|---|---|---|
| `MTKView` (via `UIViewRepresentable`) | **No (hard forbidden)** | `MTKView` inherits from `UIView` ([MTKView](https://developer.apple.com/documentation/metalkit/mtkview)); Apple explicitly states *"Widgets can’t use UIKit or AppKit views wrapped with `UIViewRepresentable` or `NSViewRepresentable`"* ([SwiftUI views for widgets](https://developer.apple.com/documentation/widgetkit/swiftui-views)). |
| SwiftUI `ShaderLibrary` / `.colorEffect` / `.layerEffect` / `.distortionEffect` | **Do not rely on directly in WidgetKit `[INFERENCE]`** | Omitted from Apple's official [SwiftUI views for widgets](https://developer.apple.com/documentation/widgetkit/swiftui-views) supported-API catalog. Because WidgetKit archives widget views in the extension process and renders them out-of-process in SpringBoard/`chronod` ([WWDC26/277](https://developer.apple.com/videos/play/wwdc2026/277/), [Keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date)), custom extension MSL shaders should not be assumed archivable across processes. |
| SwiftUI `Canvas`, `Path`, `Circle`, `Shape`, `LinearGradient`, `RadialGradient`, `AngularGradient`, `Image`, `Text` | **Yes (first-class supported)** | Explicitly listed in Apple's [SwiftUI views for widgets](https://developer.apple.com/documentation/widgetkit/swiftui-views). |

**Architecture implication**: Keep the full-screen app's Metal/`ShaderLibrary` lighting & crystal-refraction layer decoupled from the core SwiftUI `Canvas`/vector **Dial** geometry so the WidgetKit target renders natively with pure SwiftUI `Canvas` + gradients (zero `UIViewRepresentable`, zero runtime shader failure risk, minimal archive/RAM footprint). If a subtle static texture (e.g., guilloché dial plate) is desired in `.fullColor` Home Screen widgets, bake a small static asset or `ImageRenderer` bitmap sized to exact widget pixels while staying strictly well below the 30 MB Jetsam ceiling.

### 3.4 Live Analog Hand Movement in WidgetKit: Public vs. Private API Audit

1. **`TimelineView` does not run continuously in WidgetKit**: WidgetKit evaluates the widget's SwiftUI `body` for each `TimelineEntry`, archives the resulting static view graph, and terminates/suspends the extension ([Keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date), [WWDC26/277](https://developer.apple.com/videos/play/wwdc2026/277/)). `TimelineView` is not listed in [SwiftUI views for widgets](https://developer.apple.com/documentation/widgetkit/swiftui-views).
2. **Only public live-updating primitives in WidgetKit**: Apple's [Displaying dynamic dates in widgets](https://developer.apple.com/documentation/widgetkit/displaying-dynamic-dates) documents the complete set of views that update live out-of-process without waking the extension:
   - `Text(date, style: .relative | .offset | .timer)`
   - `Text(timerInterval:pauseTime:countsDown:showsHours:)`
   - `ProgressView(timerInterval:countsDown:)`
   **None of these rotate custom shapes or analog clock hands.** (They *can* be used for a live countdown to next sunrise/sunset or next Solar Term inside a widget complication/aperture!)
3. **Private API `_ClockHandRotationEffect` — Verified Non-Public & Prohibited**:
   - Inspection of Apple's local `iPhoneOS27.3.sdk` confirms that `_ClockHandRotationEffect` and `View._clockHandRotationEffect(_:in:anchor:)` are **completely absent** from public `WidgetKit.swiftinterface`, `SwiftUI.swiftinterface`, and `SwiftUICore.swiftinterface`.
   - The symbols exist **only** as private mangled exports inside `WidgetKit.framework/WidgetKit.tbd` (e.g., `_$s9WidgetKit24_ClockHandRotationEffectV...`, `_$s7SwiftUI4ViewP9WidgetKitE24_clockHandRotationEffect_2in6anchorQr...`), used internally by Apple's first-party Clock widget.
   - **App Store Review Guideline 2.5.1** explicitly mandates: ***"Apps may only use public APIs and must run on the currently shipping OS."*** ([App Review Guidelines §2.5.1](https://developer.apple.com/app-store/review/guidelines/)). Guideline 2.5.19 also forbids hidden/obfuscated undocumented features.
   - **Hard Policy Decision**: **Never use `_ClockHandRotationEffect`, runtime symbol lookups, or JSON-decoding private effect hacks.**
4. **Sustainable Public Refresh Strategy for Analog Hands in WidgetKit**:
   - Because each `getTimeline` call returns an *array* of future `TimelineEntry` snapshots while consuming only **one** reload from the 40–70/day budget, discrete pre-computed timeline entries are the **only App Store-compliant public path** for moving analog **Main Hands** in WidgetKit.
   - **No second hand in widgets**: Omit the sweep-second hand entirely on Home Screen & StandBy widgets (a frozen second hand reads as a broken clock).
   - **Cadence trade-off (for Ticket 010 design)**:
     - **Conservative Apple-aligned baseline (5-minute entries)**: Aligns strictly with Apple's guidance (*"create timeline entries that are at least about 5 minutes apart"*). Generating 24–36 entries (2–3 hours ahead) per `getTimeline` requires only **8–12 reloads/day** (huge margin inside 40–70/day) and minimal archive RAM. Pair with a subtle digital time readout or clearly quantized 5-minute horological index design—or note in StandBy/widget UX that the dial shows 5-minute-stepped hands.
     - **1-minute entries (experimental upper bound)**: Generating 60 lightweight vector entries (1 hour ahead) per `getTimeline` uses ~24 reloads/day (theoretically within 40–70/day) and keeps the minute hand accurate to the minute, **but** exceeds Apple's 5-minute entry recommendation, risks OS coalescing/throttling when off-screen, and increases serialized archive memory (~60 archived SwiftUI `Canvas` trees). Must be benchmarked on physical hardware (RAM + 48-hour real-world coalescing behavior) in the prototype phase before committing; if coalescing or memory degrades reliability, fall back to 5-minute cadence or a hybrid (1-minute entries for the first 30–60 minutes + 5-minute entries thereafter as a buffer).

---

## 4. iPadOS Specifics

### 4.1 `.systemExtraLarge` Widget Family & Exact Dimensions

- `WidgetFamily.systemExtraLarge` (`@available(iOS 15.0, *)`, verified in `WidgetKit.swiftinterface`) is supported on **iPad Home Screen and Today View** (unsupported on iPhone; [HIG: Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets)).
- Note: `WidgetFamily.systemExtraLargePortrait` is `@available(iOS 27.0, visionOS 26.0, *)` (verified in `WidgetKit.swiftinterface` and [WWDC26/277](https://developer.apple.com/videos/play/wwdc2026/277/))—optional future enhancement, not required for an iOS 17/18 v1 baseline.
- **iPadOS Canvas vs. Device scaling**: Per Apple HIG, iPadOS renders widgets at a larger logical **Canvas** size and scales them down to **Device** size on standard grid layouts (1:1 on More Space / zoomed grids). Exact official dimensions ([HIG: Widgets §Specifications](https://developer.apple.com/design/human-interface-guidelines/widgets)):

| iPad Portrait Screen (pt) | Target | Small (pt) | Medium (pt) | Large (pt) | Extra Large (pt) |
|---|---|---|---|---|---|
| 768×1024 / 744×1133 (iPad mini) | Canvas / Device | 141×141 / 120×120 | 305.5×141 / 260×120 | 305.5×305.5 / 260×260 | 634.5×305.5 / 540×260 |
| 820×1180 / 834×1194 (iPad Air / 11") | Canvas / Device | 155×155 / 136×136 | 342×155 / 300×136 | 342×342 / 300×300 | 715.5×342 / 628×300 |
| 954×1373 / 970×1389 (More Space) | Canvas = Device | 162×162 | 350×162 | 350×350 | 726×350 |
| 1024×1366 (iPad Pro 12.9"/13") | Canvas / Device | 170×170 / 160×160 | 378.5×170 / 356×160 | 378.5×378.5 / 356×356 | 795×378.5 / 748×356 |
| 1192×1590 (13" More Space) | Canvas = Device | 188×188 | 412×188 | 412×412 | 860×412 |

*Architectural fit*: `.systemExtraLarge` (~2.1:1 wide landscape aspect ratio) naturally accommodates our circular **Dial** on the left half (~300–412 pt diameter) paired with a structured astronomical/meteorological/lunisolar telemetry panel (24 Solar Terms, Gan-Zhi, twilight schedule, forecast strip) on the right half.

### 4.2 iPad Lock Screen Behavior

- Even though Lock Screen widgets are out of v1 scope (`map.md`), iPadOS allows users to place any app's `.systemSmall` widget on the **iPad Lock Screen** (rendered in `.vibrant` monochrome without tint, with background removed; [HIG: Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets)). Because our `.systemSmall` widget must already support `.vibrant` + removable background for iPhone StandBy Night Mode, it will degrade gracefully on iPad Lock Screen automatically (and we can optionally mark `.lockScreen` via `disfavoredLocations(_:for:)` if we prefer not to promote it there).

### 4.3 Stage Manager, Split View, and Arbitrary Window Resizing

- **`UIRequiresFullScreen` is deprecated**: Starting in **iPadOS 26**, `UIRequiresFullScreen` is deprecated and apps can no longer opt out of multitasking and dynamic window resizing; in **iOS/iPadOS 27**, setting it triggers discrete resizing rather than opting out ([TN3192](https://developer.apple.com/documentation/technotes/tn3192-migrating-your-app-from-the-deprecated-uirequiresfullscreen-key), [Managing your Metal app window in iPadOS](https://developer.apple.com/documentation/metal/managing-your-metal-app-window-in-ipados)).
- **Mandatory app configuration**:
  - Use the **scene-based lifecycle** (SwiftUI `App`/`WindowGroup` or `UIApplicationSceneManifest` with `UIApplicationSupportsMultipleScenes` = `false` recommended for GPU-heavy Metal apps so a single dial scene retains priority GPU access, [Managing your Metal app window in iPadOS](https://developer.apple.com/documentation/metal/managing-your-metal-app-window-in-ipados)).
  - Support **all interface orientations** and include a **launch screen** (App Store requirement starting in iOS/iPadOS 27, TN3192).
- **Handling arbitrary aspect ratios & interactive resize**:
  - Set minimum window dimensions with SwiftUI `.windowResizability(.contentMinSize)` + `.frame(minWidth:minHeight:)` (or `UIWindowScene.sizeRestrictions.minimumSize`), e.g. `minWidth: 320, minHeight: 320`, while keeping layout adaptive to Split View narrow strips, landscape Stage Manager rectangles, and external displays.
  - Size the circular **Dial** from `min(geometry.size.width, geometry.size.height)` (and set `metalLayer.contentsGravity = .resizeAspect` if using `CAMetalLayer`) so arbitrary aspect ratios never squish the dial; reflow surrounding telemetry/scrubbing controls horizontally when `width > height * 1.25` and vertically when portrait.
  - **Defer Metal render-target reallocation during live drag**: Apple advises continuing to render at the existing render-target size while `UIWindowScene.Geometry.isInteractivelyResizing` is `true` (or via SwiftUI `.onInteractiveResizeChange(_:)` on iOS/iPadOS 26+), reallocating drawables/offscreen dial caches (`bounds.size * displayScale`) once resizing completes ([Managing your Metal app window in iPadOS](https://developer.apple.com/documentation/metal/managing-your-metal-app-window-in-ipados), [TN3192](https://developer.apple.com/documentation/technotes/tn3192-migrating-your-app-from-the-deprecated-uirequiresfullscreen-key)).

---

## 5. Minimum iOS/iPadOS Deployment Target Analysis

Exact SDK-verified `@available` floors from `iPhoneOS27.3.sdk` (`SwiftUICore.swiftinterface`, `SwiftUI.swiftinterface`, `WidgetKit.swiftinterface`, `UIUpdateLink.h`) and official Apple documentation:

| Capability / API | Minimum iOS/iPadOS | Required for v1? | Impact if Lowered / Guarded |
|---|---|---|---|
| `TimelineView`, `Canvas`, `CADisplayLink.preferredFrameRateRange`, `WidgetFamily.systemExtraLarge`, `showsWidgetContainerBackground` | **15.0** | Yes | Baseline across all modern targets |
| `widgetRenderingMode`, `widgetAccentable(_:)`, `isLuminanceReduced` | **16.0** | Yes | Baseline for `.vibrant`/`.accented`/AOD |
| **StandBy mode**, `.containerBackground(for: .widget)`, `ShaderLibrary`, `.colorEffect`, `.layerEffect`, `.distortionEffect`, WidgetKit interactive `Button`/`Toggle` & transitions | **17.0** | **Yes (Hard Floor)** | **Cannot deploy below iOS 17.0** without losing StandBy and SwiftUI Metal shaders |
| `WidgetAccentedRenderingMode` / `Image.widgetAccentedRenderingMode(_:)`, `Shader.compile(as:)`, `UIUpdateLink` | **18.0** | Strongly recommended | Needed for clean iOS 18 tinted & iOS 26+ Liquid Glass widget images, glitch-free async shader precompilation, and modern display sync |
| Liquid Glass Home Screen clear/tinted appearance, CarPlay widgets (auto via StandBy), `.onInteractiveResizeChange(_:)`, `UIRequiresFullScreen` deprecation | **26.0** | Adapt when running on 26+ | Handled automatically via `.accented` + `widgetAccentedRenderingMode` + responsive SwiftUI layout + `#available(iOS 26.0, *)` where needed |
| `WidgetFamily.systemExtraLargePortrait` | **27.0** | Optional (v2) | Guard with `#available(iOS 27.0, *)` if added later |

### Recommendation

- **Minimum Deployment Target: `iOS 18.0 / iPadOS 18.0`** (with `iOS 17.0` as the fallback floor only if product analytics specifically require iOS 17 support, using `#available(iOS 18.0, *)` wrappers around `Shader.compile(as:)`, `widgetAccentedRenderingMode(_:)`, and `UIUpdateLink`).
- Targeting **iOS 18.0+** cleanly unifies StandBy, SwiftUI Metal shaders with async precompilation, tinted/Liquid Glass widget rendering (`WidgetAccentedRenderingMode`), and `UIUpdateLink` without fragmented rendering paths, while naturally running on iOS 18, iOS 26, and iOS 27+ devices.

---

## Primary Sources Cited

1. Apple Developer Documentation — [Optimizing iPhone and iPad apps to support ProMotion displays](https://developer.apple.com/documentation/quartzcore/optimizing-iphone-and-ipad-apps-to-support-promotion-displays)
2. Apple Developer Documentation — [CADisableMinimumFrameDurationOnPhone](https://developer.apple.com/documentation/bundleresources/information-property-list/cadisableminimumframedurationonphone)
3. Apple WWDC21 Session 10147 — [Optimize for variable refresh rate displays](https://developer.apple.com/videos/play/wwdc2021/10147/)
4. Apple Developer Documentation — [TimelineView](https://developer.apple.com/documentation/swiftui/timelineview), [AnimationTimelineSchedule](https://developer.apple.com/documentation/swiftui/animationtimelineschedule), [Canvas](https://developer.apple.com/documentation/swiftui/canvas)
5. Apple Developer Documentation — [ShaderLibrary](https://developer.apple.com/documentation/swiftui/shaderlibrary), [Shader](https://developer.apple.com/documentation/swiftui/shader), [Shader.compile(as:)](https://developer.apple.com/documentation/swiftui/shader/compile(as:)), [colorEffect(_:isEnabled:)](https://developer.apple.com/documentation/swiftui/view/coloreffect(_:isenabled:)), [layerEffect(_:maxSampleOffset:isEnabled:)](https://developer.apple.com/documentation/swiftui/view/layereffect(_:maxsampleoffset:isenabled:)), [ImageRenderer](https://developer.apple.com/documentation/swiftui/imagerenderer)
6. Apple Developer Documentation — [MTKView](https://developer.apple.com/documentation/metalkit/mtkview), [UIUpdateLink](https://developer.apple.com/documentation/uikit/uiupdatelink)
7. Apple Developer Documentation — [ProcessInfo.isLowPowerModeEnabled](https://developer.apple.com/documentation/foundation/processinfo/islowpowermodeenabled), [ProcessInfo.ThermalState](https://developer.apple.com/documentation/foundation/processinfo/thermalstate-swift.enum)
8. Apple Support — [Use Low Power Mode to save battery life on your iPhone or iPad (101604)](https://support.apple.com/en-us/101604)
9. Apple Developer Documentation — [Keeping a widget up to date](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date)
10. Apple Developer Documentation — [Displaying dynamic dates in widgets](https://developer.apple.com/documentation/widgetkit/displaying-dynamic-dates)
11. Apple Developer Documentation — [SwiftUI views for widgets](https://developer.apple.com/documentation/widgetkit/swiftui-views)
12. Apple Developer Documentation — [Developing a WidgetKit strategy](https://developer.apple.com/documentation/widgetkit/developing-a-widgetkit-strategy)
13. Apple Developer Documentation — [Preparing widgets for additional contexts and appearances](https://developer.apple.com/documentation/widgetkit/preparing-widgets-for-additional-contexts-and-appearances)
14. Apple Developer Documentation — [Displaying the right widget background](https://developer.apple.com/documentation/widgetkit/displaying-the-right-widget-background), [containerBackground(for:alignment:content:)](https://developer.apple.com/documentation/swiftui/view/containerbackground(for:alignment:content:))
15. Apple Developer Documentation — [Adding StandBy and CarPlay support to your widget](https://developer.apple.com/documentation/widgetkit/adding-standby-and-carplay-support-to-your-widget)
16. Apple Developer Documentation — [Optimizing your widget for accented rendering mode and Liquid Glass](https://developer.apple.com/documentation/widgetkit/optimizing-your-widget-for-accented-rendering-mode-and-liquid-glass)
17. Apple Developer Documentation — [Animating data updates in widgets and Live Activities](https://developer.apple.com/documentation/widgetkit/animating-data-updates-in-widgets-and-live-activities)
18. Apple Developer Documentation — [Accessing location information in widgets](https://developer.apple.com/documentation/widgetkit/accessing-location-information-in-widgets)
19. Apple Developer Documentation — [isLuminanceReduced](https://developer.apple.com/documentation/swiftui/environmentvalues/isluminancereduced)
20. Apple Human Interface Guidelines — [Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets), [Always On](https://developer.apple.com/design/human-interface-guidelines/always-on)
21. Apple Support — [Use StandBy to view information at a distance while iPhone is charging](https://support.apple.com/guide/iphone/use-standby-iph878d77632/26/ios/26)
22. Apple Newsroom — [Apple debuts iPhone 14 Pro and iPhone 14 Pro Max](https://www.apple.com/au/newsroom/2022/09/apple-debuts-iphone-14-pro-and-iphone-14-pro-max/) (1Hz LTPO Always-On Display)
23. Apple WWDC Sessions — [WWDC24/10144](https://developer.apple.com/videos/play/wwdc2024/10144), [WWDC24/10151](https://developer.apple.com/videos/play/wwdc2024/10151), [WWDC25/278](https://developer.apple.com/videos/play/wwdc2025/278/), [WWDC26/277](https://developer.apple.com/videos/play/wwdc2026/277/), [WWDC26/322](https://developer.apple.com/videos/play/wwdc2026/322)
24. Apple Developer Documentation — [Managing your Metal app window in iPadOS](https://developer.apple.com/documentation/metal/managing-your-metal-app-window-in-ipados), [Multitasking on iPad, Mac, and Apple Vision Pro](https://developer.apple.com/documentation/uikit/multitasking-on-ipad-mac-and-apple-vision-pro), [TN3192: Migrating your app from the deprecated UIRequiresFullScreen key](https://developer.apple.com/documentation/technotes/tn3192-migrating-your-app-from-the-deprecated-uirequiresfullscreen-key)
25. Apple App Review Guidelines — [§2.4.2 Hardware Compatibility & §2.5.1 Software Requirements](https://developer.apple.com/app-store/review/guidelines/)
26. Apple iOS SDK (`iPhoneOS27.3.sdk`) — `SwiftUICore.swiftinterface`, `SwiftUI.swiftinterface`, `WidgetKit.swiftinterface`, `WidgetKit.tbd`, `UIUpdateLink.h` (direct verification of `@available` annotations and private SPI status of `_ClockHandRotationEffect`).
