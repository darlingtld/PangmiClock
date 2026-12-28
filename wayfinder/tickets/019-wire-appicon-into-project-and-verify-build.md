---
id: "019"
title: "Wire winning AppIcon.icon into app/project.yml and verify Xcode build"
parent: map-002
labels:
  - wayfinder:task
status: closed
assignee: lingda_tang
blocked_by:
  - "017"
  - "018"
---

## Question

Integrate the winning Liquid Glass `AppIcon.icon` bundle chosen in [Liquid Glass Gallery Horology .icon concept prototypes](./018-liquid-glass-gallery-horology-prototypes.md) into the production app following the verified toolchain contract from [Icon Composer .icon bundle schema, ictool renditions, XcodeGen wiring, and iOS 18 compatibility](./017-icon-composer-schema-xcodegen-ios18.md):

- Place the finalized `AppIcon.icon` bundle (and any required iOS 18 fallback assets if ticket 017 identifies a need) under `app/Resources/`, along with its deterministic source generator script if applicable.
- Update `app/project.yml` (sources, `ASSETCATALOG_COMPILER_APPICON_NAME`, and Info.plist keys if required) and regenerate `app/PangmiClock.xcodeproj` via `xcodegen generate`.
- Run an `xcodebuild` verification build (iOS Simulator) and inspect the compiled `.app` bundle (`Info.plist`, `Assets.car`, and rendered icon assets) to confirm zero icon warnings/errors and full Default, Dark, Clear, Tinted, and iOS 18 coverage.

## Resolution

Integrated the locked **Variant D (Celestial Orrery)** Liquid Glass icon cleanly into the production app and verified end-to-end compilation:

1. **Production generator & `.icon` bundle**:
   - Added standalone reproducible generator [`../../app/Scripts/generate_app_icon.py`](../../app/Scripts/generate_app_icon.py).
   - Generated [`../../app/Resources/AppIcon.icon`](../../app/Resources/AppIcon.icon) (`icon.json` + 7 explicit `1024×1024` SVGs in `Assets/`), validated via `ictool --export-intermediate-representation --platform iOS` with **0 diagnostics**.
2. **XcodeGen & project wiring**:
   - Updated [`../../app/project.yml`](../../app/project.yml): added `- path: Resources/AppIcon.icon` to `PangmiClock.sources` and set `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`. Left `Resources/App-Info.plist` and `PangmiClockWidgets` untouched (no companion `.xcassets` needed).
   - Regenerated `app/PangmiClock.xcodeproj` cleanly via `xcodegen generate`.
3. **Build & compiled bundle verification**:
   - `xcodebuild -project app/PangmiClock.xcodeproj -scheme PangmiClock -destination 'generic/platform=iOS Simulator' build`: **BUILD SUCCEEDED** (both `PangmiClock` and `PangmiClockWidgets` built and validated cleanly).
   - Compiled `Info.plist`: verified auto-merged `CFBundleIcons` (`CFBundleIconName = "AppIcon"`, `AppIcon60x60`) and `CFBundleIcons~ipad` (`CFBundleIconName = "AppIcon"`, `AppIcon60x60`, `AppIcon76x76`).
   - Loose compatibility PNGs: verified `AppIcon60x60@2x.png` (`120×120`) and `AppIcon76x76@2x~ipad.png` (`152×152`).
   - `xcrun actool` (`--minimum-deployment-target 18.0 --target-device iphone --target-device ipad`) + `xcrun assetutil --info Assets.car`: verified 3 live Liquid Glass `IconImageStack` appearances (`UIAppearanceLight`, `UIAppearanceDark`, `ISAppearanceTintable`), all 4 `IconGroup` layers (`Hands`, `Bodies`, `Orbits`, `Sky`) × 3 appearances, and all 6 pre-rendered `1024×1024` iOS 18 `Icon Image` assets (`Default`, `Dark`, `Tintable` × `phone`/`pad`).
