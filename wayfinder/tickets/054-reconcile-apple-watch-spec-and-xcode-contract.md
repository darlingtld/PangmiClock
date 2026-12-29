---
id: "054"
title: "Reconcile SPEC.md, GLOSSARY.md, and XcodeGen/ClockCore watchOS handoff contract"
parent: map-008
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "052"
  - "053"
---

## Question

Reconcile all settled decisions from `map-008` into the canonical project documents and lock the build-ready implementation handoff contract:

1. **Canonical docs (`spec/SPEC.md` and `GLOSSARY.md`)**:
   - Add a dedicated Apple Watch specification section in `spec/SPEC.md` covering **Watch Dial** (`DialSurface.watch`, Always-On rules, Digital Crown scrubbing, Return to Clock behavior), **Watch Complications** (all 4 families + rendering modes), Smart Stack, curated `.watchface` presets, `WatchConnectivity` + standalone weather/quota rules, and Observatory Pass parity.
   - Verify `GLOSSARY.md` has zero conflicts or stale `_Avoid_` entries across iPhone, iPad, and Apple Watch terms.
2. **XcodeGen & Swift 6 package architecture contract**:
   - Lock the exact `app/Packages/ClockCore/Package.swift` platform additions (`.watchOS(.v11)`), conditional compilation seams inside `ClockCore`/`DialKit`, and `app/project.yml` target graph (`PangmiClockWatch`, `PangmiClockWatchWidgets`, App Groups, Info.plist keys, Watch bundle embedding).
   - Lock the post-implementation verification gates (`swift test`, `xcodebuild` for iOS + watchOS Simulator destinations, `DialPreview` PNG checks at 40mm/45mm/49mm active + Always-On, and physical-watch `.watchface` capture checklist).

## Resolution

Reconciled `spec/SPEC.md` and `GLOSSARY.md` and finalized the build-ready Swift 6 / XcodeGen watchOS implementation handoff contract for `map-008`:

1. **Canonical specification (`spec/SPEC.md` & `GLOSSARY.md`)**:
   - Added **`## 8a. Apple Watch: Watch Dial, Watch Complications, and .watchface Presets`** covering `DialSurface.watch` (Variant A — Balanced Wrist Horology), Always-On (`isLuminanceReduced`) monochrome rules, Digital Crown scrubbing + Double Tap + Settings sheet, frozen complication bundle/kind IDs (`com.pangmiclock.app.watchkitapp.widgets`, `PangmiWatchKeeper`, `PangmiWatchDial`), Split Horological Card + `.fullColor`/`.accented` tint rules, Smart Stack `relevance()` date windows, 3 curated `.watchface` presets with automatic `faceNotAvailable` fallback, `WatchConnectivity` v1 envelope + Watch-local override boundary, dynamic `<= 8/day` Watch quota sub-cap, and native StoreKit 2 `PassStore`.
   - Updated `spec/SPEC.md` header (`map-008` + `prototypes/053-apple-watch/index.html?variant=A`, deployment target `iOS 18.0 / iPadOS 18.0 / watchOS 11.0`), §9.1 Modules, §9.5 Frame pacing, §10.3 combined 36 calls/day quota, and §11 Out of Scope (replacing `watchOS` with explicit watchOS non-goals).
   - Verified `GLOSSARY.md` defines **Watch Dial**, **System Watch Face**, and **Watch Complication** without conflicting with **Dial**.
2. **Locked Swift 6 & XcodeGen (`app/project.yml`) module contract**:
   - `app/Packages/ClockCore/Package.swift`: add `.watchOS(.v11)` to `platforms`.
   - `ClockCore`: patch `LocationFetcher.swift` (`#if os(iOS)` on `isAuthorizedForWidgetUpdates`, `#if os(iOS) || os(watchOS)` for `WhenInUse`, `#available(iOS 26, macOS 26, watchOS 26, *)` for `MKReverseGeocodingRequest`); add `WatchSyncEnvelope`, `WeatherSnapshot.trimmedForWatch()` (36h/96q), dynamic Watch `dailyCallCap` override in `SharedStore.swift`, and Watch-local override keys in `SharedPlaces.swift`.
   - `DialKit`: add `DialSurface.watch`, `HandForm.isWatchLegible` (`starStream`, `livingBranch`, `koiStream`, `brassExpress`, `.classic` default/fallback), dark-pill Keeper plaque backing (`rgba(18,23,32,0.92)` + hairline gold stroke), 2-line compact Dial Printing with system-serif fallback, and 50% glass particle / no-blur watch path.
   - `app/project.yml`: add `PangmiClockWatch` (`type: application`, `platform: watchOS`, `com.pangmiclock.app.watchkitapp`, `Watch/`, Debug `GRANT_PASS`, `WKCompanionAppBundleIdentifier: com.pangmiclock.app`, `WKRunsIndependentlyOfCompanionApp: true`) embedded in `PangmiClock`, plus `PangmiClockWatchWidgets` (`type: app-extension`, `platform: watchOS`, `com.pangmiclock.app.watchkitapp.widgets`, `WatchWidget/`, no `NSWidgetWantsLocation`) embedded in `PangmiClockWatch`, both sharing `group.com.pangmiclock.shared`.
3. **Verification gates & physical-watch pre-release checklist**:
   - Automated gates: `cd app/Packages/ClockCore && swift test`, `cd app && xcodegen generate`, `xcodebuild` for `generic/platform=iOS Simulator` and `generic/platform=watchOS Simulator`, plus `DialPreview` PNG inspection at 40mm (`162×197`), 46mm (`208×248`), and 49mm (`205×251`) in wrist-up and Always-On monochrome.
   - Physical-watch checklist (pre-TestFlight / App Store): confirm `"Songti SC"` on watchOS, Instruments 30 fps GPU profile on S9/S10+, Xcode 26+ real-device install of `Watch/` vs `PlugIns/`, LTPO3 `context.cadence` check under `isLuminanceReduced`, Return-to-Clock 1h wrist-raise/notification test, and TestFlight export ("Include without data") of the 3 `.watchface` presets into `app/Resources/WatchFaces/`.
