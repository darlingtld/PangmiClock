---
id: "002"
title: "iOS/iPadOS WidgetKit, StandBy, and ProMotion rendering constraints"
parent: map-001
labels:
  - wayfinder:research
status: closed
assignee: research-agent
blocked_by: []
---

## Question

What hard Apple platform constraints govern rendering a live analog horological clock across iPhone/iPad full-screen, StandBy, and Home Screen widgets? Verify from official Apple documentation and primary sources:

- Full-screen rendering: SwiftUI `TimelineView` + `Canvas` + Metal (`MTKView` / SwiftUI `ShaderLibrary` shaders) frame pacing on 120Hz ProMotion vs 60Hz displays, thermal/Low Power Mode throttling, and battery discipline.
- StandBy mode: `containerBackground`, `widgetRenderingMode` (`.fullColor`, `.accented`, `.vibrant`), Night Mode automatic red tinting, Always-On Display low-Hz behavior, and widget family sizing on iPhone StandBy.
- Home Screen WidgetKit: memory ceiling (~30MB), daily timeline reload budgets, whether Metal shaders or custom `MTKView` work in WidgetKit, and whether iOS offers any supported mechanism for live-updating analog hands inside WidgetKit (vs discrete timeline snapshots and what refresh cadence is sustainable).
- iPadOS specifics: Home Screen Extra-Large widget family, Stage Manager / Split View / multitasking aspect ratios, and adaptive layout behaviors.

## Resolution

Verified against official Apple Developer Documentation, HIG, WWDC21–26 sessions, App Review Guidelines, and `iPhoneOS27.3.sdk` interfaces. Full findings and citations: [002-ios-widgetkit-standby-promotion.md](../../research/002-ios-widgetkit-standby-promotion.md).

### Key Verified Constraints & Decision Inputs

1. **Full-Screen ProMotion & Thermal Discipline**:
   - Add `CADisableMinimumFrameDurationOnPhone = true` in `Info.plist` to unlock >60Hz on iPhone ProMotion (10–120Hz; iPad Pro 24–120Hz needs no key).
   - Drive custom Metal/dial render loops via `CADisplayLink` or `UIUpdateLink` (iOS 18+) using `targetTimestamp` (never `Timer`); `MTKView` only exposes `preferredFramesPerSecond: Int`, so use `CAMetalLayer` or `isPaused = true` + external display link for `CAFrameRateRange`.
   - Use tiered frame pacing: `80–120 Hz` only during active **Time-Scrubbing**/gestures; `15–30 Hz` (or event-driven 1Hz tick) in passive desk mode per Apple's clock guidance. Step down cleanly on Low Power Mode (OS caps ProMotion at 60Hz) and `ProcessInfo.ThermalState` `.serious`/`.critical` without per-frame quality oscillation.
   - Apply SwiftUI `ShaderLibrary` (`.colorEffect`/`.layerEffect`, iOS 17+) only to pure SwiftUI/`Canvas` layers, and asynchronously precompile via `Shader.compile(as:)` (iOS 18+) to avoid first-frame stalls.
2. **StandBy Mode (iPhone, iOS 17+)**:
   - Displays **two `.systemSmall` widgets side by side**, scaled up with background removed. Must use `.containerBackground(for: .widget)` with `containerBackgroundRemovable(true)` (opting out excludes the widget from StandBy).
   - Low-light **Night Mode** renders in `.vibrant` with an automatic monochromatic **red tint**; design opaque grayscale hierarchy for contrast. Always-On Display (1Hz LTPO on iPhone 14 Pro+/17+/Air) sets `isLuminanceReduced = true` and suppresses widget animations. StandBy refreshes at a system-defined rate exempt from the daily reload budget.
3. **Home Screen WidgetKit Hard Limits**:
   - **Memory**: Hard **30 MB** Jetsam limit (`EXC_RESOURCE ... limit=30 MB`)—favor vector SwiftUI `Canvas`/`Path` over per-entry rasters.
   - **Budget**: **40–70 reloads/24h** per widget instance (~15–60 min cadence); Apple advises timeline entries **>= 5 minutes apart**.
   - **Rendering**: `MTKView` (`UIViewRepresentable`) is forbidden in WidgetKit, and `ShaderLibrary` effects are omitted from Apple's supported widget view catalog (archived out-of-process rendering). Use pure SwiftUI `Canvas`/`Path`/gradients in widgets.
   - **Live Hands**: `TimelineView` does not tick in archived widgets; only `Text` date/timer styles and `ProgressView(timerInterval:)` update live. `_ClockHandRotationEffect` is verified private SPI (`WidgetKit.tbd` only) and strictly banned under App Review Guideline 2.5.1. Omit the second hand in widgets and use discrete pre-generated `TimelineEntry` snapshots (5-minute Apple-aligned baseline, or device-benchmarked 1-minute hybrid).
4. **iPadOS**:
   - Support `.systemExtraLarge` (up to `860×412 pt` canvas, ~2.1:1 ratio: circular **Dial** + telemetry panel).
   - `UIRequiresFullScreen` is deprecated in iPadOS 26 (TN3192); adopt scene-based lifecycle, all orientations, `.windowResizability(.contentMinSize)`, `min(width, height)` dial inscribing for arbitrary Stage Manager/Split View ratios, and defer Metal drawable reallocation until interactive resizing finishes.
5. **Minimum Deployment Target**: **iOS 17.0 / iPadOS 17.0** is the hard floor (StandBy + `ShaderLibrary`); **iOS 18.0 / iPadOS 18.0** is the recommended v1 flagship baseline (`WidgetAccentedRenderingMode` for tinted & iOS 26+ Liquid Glass Home Screen widgets, `Shader.compile(as:)`, and `UIUpdateLink`).
