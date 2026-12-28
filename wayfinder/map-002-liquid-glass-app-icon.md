---
id: map-002
title: "PangmiClock Liquid Glass App Icon (AppIcon.icon)"
labels:
  - wayfinder:map
status: closed
tracker: local-markdown
---

## Destination

Ship one primary Apple Liquid Glass app icon (`AppIcon.icon`) for PangmiClock on iPhone and iPad — styled in **Gallery Horology** around a frameless celestial **Dial** with a subtle **Temperature Keeper** cameo — supporting Default, Dark, Clear, and Tinted appearances, wired into `app/project.yml`, regenerated via XcodeGen, and verified in a clean Xcode build compatible with `iOS 18.0`.

## Notes

- **Domain**: iOS/iPadOS App Icon design, Apple Liquid Glass / Icon Composer (`.icon` bundle, `ictool`, `actool`), horological visual craft, XcodeGen asset integration.
- **Canonical vocabulary**: Consult `../GLOSSARY.md` for timepiece terms (`Dial`, `Sky Dome`, `Main Hands`, `Thermal Spine`, `Temperature Keeper`, `Weather Second Hand`, `Chapter Ring`, `Lume`, `Rehaut`).
- **Execution boundary override**: Execution is in scope for this map. Finish by wiring the final icon into `app/Resources/` and `app/project.yml`, regenerating `app/PangmiClock.xcodeproj`, and verifying a clean build.
- **Locked aesthetic direction**:
  - **Style**: Gallery Horology rendered as real layered Apple Liquid Glass (open edge-to-edge Sky Dome fill, floating horological layers, letting the system's live refractive rim serve as the crystal edge — no heavy baked bezel or watch lugs).
  - **Default vs Dark polarity**: Deep twilight enamel Sky Dome (indigo-to-obsidian gradient, warm gold Sun glow, silver crescent Moon, vermilion Weather Second Hand accent) for Default; deeper obsidian night with luminous BGW9 **Lume** on Main Hands and indices for Dark.
  - **Focal composition**: Frameless celestial Dial set around 10:10, with a tiny sculpted **Temperature Keeper** silhouette perched on the 10h Hour Hand tip.
  - **Toolchain available locally**: Xcode 27.3, iOS 27.3 SDK, `Icon Composer.app` (`ictool` / `icrtool`), XcodeGen 2.49.1.
- **Skills to consult**: `grilling`, `domain-modeling`, `research`, `prototype`.

## Decisions so far

<!-- One line per closed ticket: - [<closed ticket title>](link): <one-line gist of the answer> -->
- [Icon Composer .icon bundle schema, ictool renditions, XcodeGen wiring, and iOS 18 compatibility](tickets/017-icon-composer-schema-xcodegen-ios18.md): Standalone `AppIcon.icon` (front-to-back max 4 groups, mutually exclusive `<prop>` vs `<prop>-specializations`, `1024×1024` explicit SVGs, `"tinted"` governing Mono/Clear/Tinted) wires natively in XcodeGen 2.49.1 (`- path: Resources/AppIcon.icon` + `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`), previews deterministically across 6 renditions and Gen 26/27 via `ictool`, and auto-compiles iOS 18 Default/Dark/Tinted raster icons into `Assets.car` with no companion `.xcassets` needed.
- [Liquid Glass Gallery Horology .icon concept prototypes](tickets/018-liquid-glass-gallery-horology-prototypes.md): Locked **Variant D (Celestial Orrery)** with 1.4× Temperature Keeper (`156px` at 10h), cobalt Thermal Spine inlay, pearl clearance behind Moon/Keeper, and filled-path annular rings/capsules (fixing Gen 26 Dark stroke-fill flood); zero `ictool` diagnostics across all 6 Gen 27 renditions and Gen 26 Default/Dark.
- [Wire winning AppIcon.icon into app/project.yml and verify Xcode build](tickets/019-wire-appicon-into-project-and-verify-build.md): Generated production `app/Resources/AppIcon.icon` via `app/Scripts/generate_app_icon.py` (0 `ictool` diagnostics), wired `app/project.yml` + regenerated `app/PangmiClock.xcodeproj`, and verified Simulator `xcodebuild` + `Assets.car` (live Liquid Glass `IconImageStack` + 6 pre-rendered `1024×1024` iOS 18 raster icons + merged `CFBundleIcons`).

## Not yet specified

<!-- Empty: the way to the destination is clear. -->

## Out of scope

- User-selectable alternate app icons or an in-app icon picker in Settings.
- Cartoon mascot-led icons or watch-case-with-lugs illustrations.
- macOS, watchOS, or visionOS icon variants (PangmiClock targets iPhone and iPad only).
