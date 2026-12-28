---
id: "017"
title: "Icon Composer .icon bundle schema, ictool renditions, XcodeGen wiring, and iOS 18 compatibility"
parent: map-002
labels:
  - wayfinder:research
status: closed
assignee: research-agent
blocked_by: []
---

## Question

What are the exact technical contracts for authoring, rendering, and shipping a native Apple Liquid Glass `AppIcon.icon` bundle in this repo (`Xcode 27.3`, `iOS 27.3 SDK`, `xcodegen 2.49.1`, `deploymentTarget: iOS 18.0`)? Verify from primary local toolchain evidence (`Icon Composer.app`, `ictool`, `actool`, `xcodegen`, and Apple developer docs):

- **`.icon` bundle structure and `icon.json` schema**: Exact directory layout (`icon.json`, `Assets/`), supported layer asset formats (SVG vs PNG, vector constraints, artboard size / coordinate system, clipping), group-level and layer-level properties (`glass`, `specular`, `translucency`, `blur-material`, `shadow`, `lighting`, `fill`, `fill-specializations`, `hidden` / appearance specializations for Default, Dark, Tinted, Clear).
- **`ictool` CLI usage**: Exact supported values for `--platform`, `--rendition` (Default, Dark, ClearLight, ClearDark, TintedLight, TintedDark, etc.), `--design-generation` (`26` vs `27`), and how to render crisp verification previews deterministically from the CLI.
- **XcodeGen 2.49.1 wiring**: How `app/project.yml` should declare `AppIcon.icon` (source entry, build phase, `ASSETCATALOG_COMPILER_APPICON_NAME`, whether `CFBundleIconName` or anything else is needed in `App-Info.plist`).
- **iOS 18.0 backward compatibility**: When building with `deploymentTarget: iOS 18.0` and Xcode 27.3 `actool`, does a standalone `AppIcon.icon` bundle automatically compile backward-compatible raster `AppIcon` assets into `Assets.car` / `.app` for iOS 18 devices (including Default, Dark, and Tinted), or is a companion `Assets.xcassets/AppIcon.appiconset` required?

## Resolution

Verified against Apple Developer Documentation, Apple HIG (Oct 2026), XcodeGen PR #1600, `IconComposerFoundation.framework` / `IconComposerKit.framework` (Xcode 27.3), and empirical runs of `ictool 27.3`, `actool`, `assetutil`, `xcodegen 2.49.1`, and `xcodebuild`. Full findings, complete schema reference, CoreSVG matrix, and CLI templates: [004-icon-composer-liquid-glass.md](../../research/004-icon-composer-liquid-glass.md).

### Key Verified Contracts

1. **`.icon` Bundle & `icon.json` Schema**:
   - Layout: `AppIcon.icon/icon.json` + `AppIcon.icon/Assets/<file>` (SVG, PNG, HEIC, JPEG).
   - **Front-to-back Z-order**: `groups[0]` and `layers[0]` render on top; max **4** visible groups (`too-many-visible-groups` is a hard `error`).
   - **Specialization rule**: `<prop>` and `<prop>-specializations` are **mutually exclusive** (if both are present, `<prop>` silently wins). Valid `"appearance"` values are strictly `"light"`, `"dark"`, and `"tinted"` (`"tinted"` corresponds to Icon Composer's **Mono** tab and governs `ClearLight`, `ClearDark`, `TintedLight`, and `TintedDark`); root background `fill-specializations` only distinguishes Default/Light vs Dark.
   - **Gen 27 features**: `specular` accepts `"off" | "automatic" | "inside" | "outside"` (legacy bool accepted), and `refractivity` accepts `{"enabled", "strength", "depth"}`. Both gracefully degrade on iOS < 27 / `--design-generation 26`.
   - **SVG rules**: Always set explicit `viewBox="0 0 1024 1024" width="1024" height="1024"` (CoreSVG centers smaller viewBoxes at 1:1 without auto-scaling). `<linearGradient>`, `<radialGradient>`, `<clipPath>`, `<mask>`, `<filter><feGaussianBlur>`, `stroke-dasharray`, `<style>`, and `<use href>` work; `feDropShadow` and CSS `mix-blend-mode` are silently dropped; `<text>` warns and must be converted to paths.
2. **`ictool` CLI**:
   - `--platform`: `iOS`, `macOS`, or `watchOS` (`iPadOS` is invalid; use `iOS`).
   - `--rendition`: `Default`, `Dark`, `ClearLight`, `ClearDark`, `TintedLight`, `TintedDark` (aliases: `Light` = `Default`, `Mono` = `ClearLight`).
   - `--width` / `--height` are in points multiplied by `--scale` (`--width 512 --height 512 --scale 2` → `1024×1024` 16-bit RGBA PNG).
   - `--design-generation`: `26` or `27` (default `27`). `--export-intermediate-representation` validates `icon.json` and emits structured `{"diagnostics": [...]}` JSON.
3. **XcodeGen 2.49.1 Wiring**:
   - Native `.icon` support is built into XcodeGen 2.49.1 (PR #1600): add `- path: Resources/AppIcon.icon` to `PangmiClock.sources` (emits `lastKnownFileType = wrapper.icon` in `PBXResourcesBuildPhase`) and set `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`. No manual `CFBundleIconName` / `CFBundleIcons` entry in `App-Info.plist` and no icon entry on `PangmiClockWidgets`.
4. **iOS 18.0 Backward Compatibility**:
   - **No companion `Assets.xcassets/AppIcon.appiconset` is required (or recommended).** With `deploymentTarget: iOS 18.0`, Xcode 27.3 `actool` automatically compiles both the live `IconImageStack` Liquid Glass assets and six pre-rendered `1024×1024` raster `Icon Image` assets (`UIAppearanceAny`, `UIAppearanceDark`, `ISAppearanceTintable` × `phone`/`pad`) into `Assets.car`, plus loose `AppIcon60x60@2x.png` / `AppIcon76x76@2x~ipad.png` and merged `CFBundleIcons` / `CFBundleIcons~ipad` in `Info.plist`.
