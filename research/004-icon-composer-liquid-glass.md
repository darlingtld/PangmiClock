# Research Report 004: Icon Composer `.icon` Bundle Schema, `ictool` Renditions, XcodeGen Wiring, and iOS 18 Compatibility

- **Ticket**: `wayfinder/tickets/017-icon-composer-schema-xcodegen-ios18.md`
- **Date**: 2026-12-28
- **Scope**: Authoritative technical contracts for authoring, previewing, wiring, and compiling a native Apple Liquid Glass `AppIcon.icon` bundle for PangmiClock (iPhone & iPad) with the local toolchain (`Xcode 27.3` / `27C47`, `iOS 27.3 SDK`, `Icon Composer.app 27.3` build `151`, `xcodegen 2.49.1`, `deploymentTarget: iOS 18.0`).
- **Primary Sources**:
  - [Creating your app icon using Icon Composer](https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer) (Apple Developer Documentation, 2026)
  - [Human Interface Guidelines — App icons](https://developer.apple.com/design/human-interface-guidelines/app-icons) (Apple Developer Documentation, updated Oct 28, 2026)
  - [XcodeGen PR #1600 — Add `.icon` folder support for IconComposer](https://github.com/yonaskolb/XcodeGen/pull/1600)
  - Local Apple toolchain inspection and empirical execution:
    - `/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Frameworks/IconComposerFoundation.framework` (Swift reflection strings, symbols, CodingKeys)
    - `/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Frameworks/IconComposerKit.framework`
    - `/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool` (`short-bundle-version: 27.3`, `bundle-version: 151`)
    - `/Applications/Xcode.app/Contents/Developer/usr/bin/actool` and `xcrun assetutil`
    - `/opt/homebrew/bin/xcodegen` (`2.49.1`) + `xcodebuild` (`Xcode 27.3`)

---

## Executive Summary & Decision Inputs

1. **Bundle Layout & Critical Schema Gotchas**:
   - An `.icon` bundle is a directory containing `icon.json` and `Assets/<file>`.
   - **Z-order is front-to-back**: Empirical pixel verification proved `groups[0]` and `layers[0]` render **on top** (frontmost, matching the top of Icon Composer's sidebar), and the last element renders closest to the root background `fill`.
   - **Hard 4-group limit**: Exceeding 4 visible groups triggers a hard `severity: "error"` diagnostic (`too-many-visible-groups`).
   - **Mutually exclusive `<prop>` vs `<prop>-specializations`**: If both a base key (e.g., `"fill"`) and its specialization array (`"fill-specializations"`) are present on the same object, the base key **silently overrides** the specialization array. To vary any property by appearance or idiom, omit the base key and put the default entry (`{"value": ...}`) first inside `<prop>-specializations`.
   - **Appearances**: Valid `"appearance"` values in `icon.json` are strictly `"light"`, `"dark"`, and `"tinted"` (omitted = base). `"tinted"` is the JSON key for Icon Composer's **Mono** tab and drives all four monochrome/glass renditions (`ClearLight`, `ClearDark`, `TintedLight`, `TintedDark`). `"mono"`, `"clear"`, and `"default"` fail JSON decoding. Root background `fill-specializations` only distinguishes Default/Light vs Dark (Mono/Clear/Tinted uses the system glass plate).
2. **SVG vs PNG Assets (CoreSVG Matrix)**:
   - Every SVG asset **must declare explicit `viewBox="0 0 1024 1024" width="1024" height="1024"`** (for iOS/iPadOS). An SVG with `viewBox="0 0 512 512"` and no `width`/`height` does **not** scale to fill the artboard; it is centered at `512×512` (`origin: (256, 256)`).
   - `CoreSVG` inside `ictool` 27.3 **renders** `<linearGradient>`, `<radialGradient>`, `<clipPath>`, `<mask>`, `<filter><feGaussianBlur>`, `stroke-dasharray`, `fill-opacity`, `<style>` CSS classes, and `<use href>` / `<use xlink:href>`.
   - `CoreSVG` **silently drops** `feDropShadow` and CSS `mix-blend-mode` (use `icon.json` `"blend-mode"` instead). `<text>` emits a `svg-contains-text` warning and must be converted to paths. Mesh gradients or complex raster shading should use lossless 1024×1024 PNGs.
3. **`ictool` CLI Determinism**:
   - Canonical `--rendition` values: `Default`, `Dark`, `ClearLight`, `ClearDark`, `TintedLight`, `TintedDark` (aliases: `Light` = `Default`, `Mono` = `ClearLight`).
   - Canonical `--platform` values: `iOS`, `macOS`, `watchOS` (`iPadOS` is invalid; iPhone and iPad both use `iOS`).
   - `--width` and `--height` are in **points** multiplied by `--scale` (e.g., `--width 512 --height 512 --scale 2` outputs a `1024×1024` 16-bit RGBA PNG).
   - `--design-generation` accepts `26` or `27` (omitting it defaults to `27`, which adds `refractivity` and `specular: "inside" | "outside"`).
   - `--export-intermediate-representation` validates `icon.json` and emits structured `{"diagnostics": [...]}` JSON.
4. **XcodeGen 2.49.1 Wiring**:
   - XcodeGen 2.49.1 natively supports `.icon` packages (PR #1600). Adding `- path: Resources/AppIcon.icon` under `PangmiClock.sources` automatically generates `lastKnownFileType = wrapper.icon` and adds it to `PBXResourcesBuildPhase`. Set `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` in `PangmiClock.settings.base`. No manual `CFBundleIconName` or `CFBundleIcons` entry is needed in `Resources/App-Info.plist`.
5. **iOS 18.0 Backward Compatibility Verdict — NO Companion `.xcassets` Needed**:
   - Empirically verified via `xcodebuild` and direct `xcrun actool` with `--minimum-deployment-target 18.0 --platform iphoneos --target-device iphone --target-device ipad --app-icon AppIcon`: a standalone `AppIcon.icon` compiles **both** live `IconImageStack` / `IconGroup` / `Vector` Liquid Glass runtime assets (iOS 26/27+) **and** six pre-rendered `1024×1024` backward-compatible raster `Icon Image` assets into `Assets.car` (`UIAppearanceAny`, `UIAppearanceDark`, and `ISAppearanceTintable` for both `phone` and `pad`), plus loose `AppIcon60x60@2x.png` (`120×120`) and `AppIcon76x76@2x~ipad.png` (`152×152`) and auto-merged `CFBundleIcons` / `CFBundleIcons~ipad` in `Info.plist`. Do **not** add a companion `Assets.xcassets/AppIcon.appiconset` (Apple explicitly documents that `.icon` replaces any existing icon asset catalog).

---

## 1. `.icon` Bundle Structure & `icon.json` Schema (Xcode 27.3)

### 1.1 Directory Layout

```text
AppIcon.icon/
├── icon.json
└── Assets/
    ├── sky_dome_details.svg
    ├── chapter_ring.svg
    ├── main_hands.svg
    └── ... (SVG, PNG, JPEG, or HEIC assets)
```

- Verified in `IconComposerFoundation` (`IconComposition.AssetStore`): `Assets/` must be a directory; supported `UTType` image formats are `.svg`, `.png`, `.heic`, and `.jpeg` (HIG recommends SVG for vector shapes and lossless PNG for mesh gradients or raster artwork).
- Canvas size is `1024×1024` pt for iOS, iPadOS, and macOS (`1088×1088` pt for watchOS). Never bake the rounded-rectangle squircle mask into layers; the system masks the square artboard dynamically ([HIG — App icons](https://developer.apple.com/design/human-interface-guidelines/app-icons)).

### 1.2 Z-Order, Group Limits, and Diagnostics

- **Front-to-back array order** (empirically verified via pixel sampling in `ictool`):
  - `groups[0]` is **frontmost** (rendered on top); `groups[N-1]` is **backmost** (just above root background `fill`).
  - Within each group, `layers[0]` is **frontmost** and `layers[M-1]` is **backmost**.
- **Built-in diagnostics** (verified via `ictool --export-intermediate-representation`):
  - `too-many-visible-groups` (`severity: "error"`): *"This icon exceeds the maximum group limit of four."* Keep total visible groups `<= 4`.
  - `svg-contains-text` (`severity: "warning"`): *"Text should be converted to paths before use in icons."*
  - `localized-asset-size-mis-match` and `unknown-locale-id` (for localized icon variants).

### 1.3 Root-Level `icon.json` Properties

Derived from `IconComposerFoundation.IconComposition.Snapshot` reflection metadata and verified via `ictool`:

| Key | Type / Values | Notes |
|---|---|---|
| `fill` / `fill-specializations` | `Fill` (see §1.6) | Full-bleed background plate behind all groups. If no `dark` specialization is supplied, `ictool` substitutes `system-dark` (`gray-gamma-22` gradient `0.192 -> 0.078`). Root `fill-specializations` ignores `"appearance": "tinted"` (Mono/Clear/Tinted uses the system glass plate). |
| `groups` | `[Group]` | Ordered front-to-back. Max **4** visible groups. |
| `supported-platforms` | `{"squares": "shared" \| ["iOS", "macOS"], "circles": ["watchOS"]}` | For PangmiClock (iPhone & iPad only): `{"squares": ["iOS"]}`. |
| `color-space-for-untagged-svg-colors` | `"srgb"` \| `"display-p3"` | Optional; propagates to generated `.imageset/Contents.json` so untagged `#RRGGBB` SVG hex colors are interpreted in Display P3 or sRGB. |
| `implicit-asset-mirroring` | `Bool` | Optional RTL asset mirroring default. |

### 1.4 Group-Level Properties

Every visual property below supports either `<key>` (unspecialized) **or** `<key>-specializations` (specialized array) — **never both on the same object**, because the unspecialized key silently wins if both exist.

| Key | Type / Valid Values | Design Gen & Semantics |
|---|---|---|
| `name` | `String` | Group label (maps to `<name>.iconstackgroup`). |
| `layers` | `[Layer]` | Ordered front-to-back inside the group. |
| `hidden` | `Bool` | Default `false`. |
| `opacity` | `Double` (`0.0–1.0`) | Default `1.0`. |
| `blend-mode` | `"normal"`, `"plus-lighter"`, `"plus-darker"`, `"overlay"`, `"multiply"`, `"soft-light"`, `"hard-light"`, `"darken"`, `"lighten"`, `"screen"` | Compositing blend mode. |
| `lighting` | `"individual"` \| `"combined"` | Maps to Icon Composer's Group Mode (**Individual** applies Liquid Glass per layer; **Combined** merges group layers into one glass object). |
| `specular` | `"off"` \| `"automatic"` \| `"inside"` \| `"outside"` (legacy `Bool` `true`/`false` also accepted) | **Gen 27** adds `"inside"` and `"outside"`. On iOS < 27 / `--design-generation 26`, `"inside"` and `"outside"` degrade to `"automatic"` (`true`) ([Apple Icon Composer docs](https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer)). |
| `translucency` | `{"enabled": Bool, "value": Double}` (`0.0–1.0`) | Controls glass translucency through the group. |
| `blur-material` | `Double` (`0.0–1.0`, compiles to `material-strength`) | Controls backdrop blur strength behind glass layers (`0.0` = disabled). |
| `refractivity` | `{"enabled": Bool, "strength": Double, "depth": Double}` (`0.0–1.0`) | **Gen 27** Liquid Glass refraction. Ignored (no visible effect) on iOS < 27 / `--design-generation 26` ([Apple Icon Composer docs](https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer)). |
| `shadow` | `{"kind": "automatic" \| "neutral" \| "layer-color" \| "none", "opacity": Double}` | Dynamic system shadow cast by the group. |
| `position` | `{"scale": Double, "translation-in-points": [dx, dy]}` | Group-wide transform around canvas center `(512, 512)`; Y-axis points **down** (negative `dy` moves up). |
| `asset-mirroring` | `{"mirrorable": Bool}` | Optional RTL mirroring override. |

### 1.5 Layer-Level Properties

All properties below (except `name`) support `<key>` or mutually exclusive `<key>-specializations`:

| Key | Type / Valid Values | Notes |
|---|---|---|
| `name` | `String` | Layer label (maps to `<name>.iconstacklayer`). |
| `image-name` | `String` | Filename inside `Assets/` (e.g., `"main_hands.svg"`). Can be specialized per appearance via `image-name-specializations` to swap distinct Dark or Mono/Tinted artwork. |
| `glass` | `Bool` | `true` applies Liquid Glass material to the layer; `false` renders flat artwork (useful for subtle background accents or crisp fine details that shouldn't catch heavy specular rims). |
| `fill` | `"automatic"` \| `"none"` \| `Fill` object | `"automatic"` preserves the SVG/PNG's own colors; supplying `{"solid": ...}` or `{"linear-gradient": [...]}` overrides the layer silhouette's fill (ideal for Dark Lume or Tinted monochrome luminance overrides). |
| `opacity` | `Double` (`0.0–1.0`) | Layer opacity. |
| `blend-mode` | Same 10 strings as Group | Layer blend mode. |
| `hidden` | `Bool` | Hide/show per appearance (e.g., hide color-only layers in `"tinted"`). |
| `position` | `{"scale": Double, "translation-in-points": [dx, dy]}` | Centered at `(512, 512)`. Verified formula for a `W×H` asset: `origin.x = (1024 - W*scale)/2 + dx`, `origin.y = (1024 - H*scale)/2 + dy`. |
| `asset-mirroring` | `{"mirrorable": Bool}` | Optional RTL mirroring override. |

### 1.6 Color, Fill, and Specialization Syntax

**Color strings** (verified in `IconComposerFoundation.IconComposition.Color`):
- 4-component RGBA: `"display-p3:R,G,B,A"`, `"srgb:R,G,B,A"`, `"extended-srgb:R,G,B,A"` (floats `0.0–1.0`).
- 2-component grayscale: `"gray:W,A"`, `"extended-gray:W,A"`.
- System colors: `"system-red"`, `"system-green"`, `"system-blue"`, `"system-orange"`, `"system-yellow"`, `"system-brown"`, `"system-pink"`, `"system-purple"`, `"system-gray"`, `"system-teal"`, `"system-indigo"`, `"system-mint"`, `"system-cyan"`.

**Fill objects** (verified in `IconComposerFoundation.IconComposition.Fill`):
- `"automatic"` (layer only: keep asset colors) or `"none"`
- `{"solid": "<color>"}`
- `{"automatic-gradient": "<color>"}` (system-generated tonal gradient from one color)
- `{"linear-gradient": ["<start-color>", "<stop-color>"], "orientation": {"start": {"x": 0.5, "y": 0.0}, "stop": {"x": 0.5, "y": 1.0}}}` (`orientation` optional; requires exactly 2 colors; coordinates normalized `0.0–1.0`)
- `"system-light"` / `"system-dark"`

**Specialization array entries**:
- Omit the base key and supply `<key>-specializations`:
  ```json
  "fill-specializations": [
    { "value": "automatic" },
    { "appearance": "dark", "value": { "solid": "display-p3:0.55,0.94,1.0,1.0" } },
    { "appearance": "tinted", "value": { "solid": "extended-gray:0.90,1.0" } }
  ]
  ```
- Valid `"appearance"` values: `"light"`, `"dark"`, `"tinted"` (omitted = base default).
- Valid `"idiom"` values: `"square"`, `"iOS"`, `"macOS"`, `"watchOS"` (omitted = all idioms).

### 1.7 Working Minimal `icon.json` Example (Verified with `ictool` 27.3 & `actool`)

```json
{
  "color-space-for-untagged-svg-colors": "display-p3",
  "fill-specializations": [
    {
      "value": {
        "linear-gradient": [
          "display-p3:0.08,0.10,0.28,1.0",
          "display-p3:0.02,0.03,0.08,1.0"
        ],
        "orientation": {
          "start": { "x": 0.5, "y": 0.0 },
          "stop": { "x": 0.5, "y": 1.0 }
        }
      }
    },
    {
      "appearance": "dark",
      "value": {
        "solid": "display-p3:0.02,0.02,0.05,1.0"
      }
    }
  ],
  "groups": [
    {
      "name": "Hands",
      "lighting": "individual",
      "blur-material": 0.15,
      "refractivity": {
        "enabled": true,
        "strength": 0.35,
        "depth": 0.25
      },
      "shadow": {
        "kind": "neutral",
        "opacity": 0.45
      },
      "specular-specializations": [
        { "value": "automatic" },
        { "appearance": "dark", "value": "inside" }
      ],
      "translucency-specializations": [
        { "value": { "enabled": true, "value": 0.25 } },
        { "appearance": "tinted", "value": { "enabled": true, "value": 0.5 } }
      ],
      "layers": [
        {
          "name": "MainHands",
          "image-name": "main_hands.svg",
          "glass": true,
          "fill-specializations": [
            { "value": "automatic" },
            { "appearance": "dark", "value": { "solid": "display-p3:0.55,0.94,1.0,1.0" } },
            { "appearance": "tinted", "value": { "solid": "extended-gray:0.92,1.0" } }
          ]
        }
      ]
    },
    {
      "name": "DialMarkings",
      "lighting": "combined",
      "shadow": {
        "kind": "layer-color",
        "opacity": 0.35
      },
      "specular": "automatic",
      "translucency": { "enabled": true, "value": 0.4 },
      "layers": [
        {
          "name": "ChapterRing",
          "image-name": "chapter_ring.svg",
          "glass": true
        }
      ]
    }
  ],
  "supported-platforms": {
    "squares": ["iOS"]
  }
}
```

---

## 2. SVG vs PNG Asset Constraints (Empirical CoreSVG Matrix)

Tested directly through `ictool 27.3` (`CoreSVG.framework`) by rendering 128×128 PNGs and sampling output RGBA pixels:

| SVG Feature | `ictool` / `CoreSVG` Result | Authoring Guidance for PangmiClock |
|---|---|---|
| `<linearGradient>` | **Supported** | Safe for metallic hand facets, sky glows, crescent shading. |
| `<radialGradient>` | **Supported** | Safe for Sun corona / twilight glow layers (prefer `glass: false` on soft glows so the system doesn't trace a hard specular rim around faint alpha edges). |
| `<clipPath>` | **Supported** | Safe for crescent Moon cutouts or bounded dial tracks. |
| `<mask>` | **Supported** | Safe for crisp alpha masks. |
| `<filter><feGaussianBlur>` | **Supported** | Renders even with `glass: true`, but **avoid on foreground glass shapes** per HIG (feathered edges degrade dynamic specular highlights and shadows). |
| `<filter><feDropShadow>` | **NOT supported** (silently dropped) | Never use in SVG; let Icon Composer's group `shadow` render dynamic shadows, or rasterize to PNG if a baked shadow is unavoidable. |
| CSS `<style>` classes | **Supported** | Works cleanly (`<style>.a{fill:...}</style>`). |
| CSS `mix-blend-mode` | **NOT supported** (silently dropped) | Split into separate layers and use `icon.json` `"blend-mode"`. |
| `stroke`, `stroke-dasharray`, `fill-opacity` | **Supported** | Safe for minute ticks / Chapter Ring geometry (or outline strokes to filled paths for maximum specular predictability). |
| `<defs><use href="#id">` & `xlink:href` + `transform` | **Supported** | Both SVG2 `href` and SVG1.1 `xlink:href` work with `translate`/`rotate`. |
| `<text>` | **Warning** (`svg-contains-text`) | Always convert text/numerals to `<path>` outlines before export. |
| `viewBox` without `width`/`height` | **Centered 1:1 (NO auto-fit)** | Always set `viewBox="0 0 1024 1024" width="1024" height="1024"` on every full-artboard SVG asset. |
| PNG layer (`Assets/*.png`) | **Supported** (`glass: true` or `false`) | Use lossless 1024×1024 PNGs only for mesh gradients or multi-stop effects that SVG cannot express cleanly. |

---

## 3. `ictool` CLI Reference & Deterministic Verification Commands

Executable path:
```bash
ICTOOL="/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"
```
*(Do not invoke `icrtool` directly; `IconComposerFoundation` marks it internal via `icrtool-should-not-be-invoked-directly`.)*

### 3.1 Verified Flags & Exact Enum Values

- `--export-image`: Render a single preview PNG.
  - `--output-file <path>`: Destination PNG (outputs 16-bit/color RGBA PNG).
  - `--platform`: Strictly `iOS`, `macOS`, or `watchOS` (case-sensitive; `iPadOS` fails).
  - `--rendition`: Strictly `Default`, `Dark`, `ClearLight`, `ClearDark`, `TintedLight`, or `TintedDark`. Accepted aliases verified by SHA-1: `Light` = `Default`, `Mono` = `ClearLight`.
  - `--width <pt> --height <pt> --scale <n>`: Pixel output is `(width * scale) × (height * scale)`. For a `1024×1024 px` preview use `--width 512 --height 512 --scale 2` (or `--width 1024 --height 1024 --scale 1`). For small-size legibility checks (Home Screen / Spotlight / Settings):
    - Home Screen (`@3x` 60pt): `--width 60 --height 60 --scale 3` (`180×180 px`)
    - Spotlight (`@3x` 40pt): `--width 40 --height 40 --scale 3` (`120×120 px`)
    - Settings (`@3x` 29pt): `--width 29 --height 29 --scale 3` (`87×87 px`)
  - `--design-generation`: `26` or `27`. Omitting it **defaults to `27`** (verified by SHA-1). Rendering differs between `26` and `27` even on icons without Gen 27 properties, so verify both generations during prototyping.
  - `--tint-color <0.0–1.0>` & `--tint-strength <0.0–1.0>`: Optional hue spectrum position & intensity for `TintedLight` / `TintedDark`.
  - `--mitigated true`: Optional accessibility/mitigated rendering variant (produces distinct output).
  - `--light-angle`: Deprecated (`Warning: "--light-angle" is no longer supported and will be ignored.`).
- `--export-intermediate-representation --output-directory <dir> --platform iOS`:
  - Validates `icon.json` and writes `<Name>.icon.xcassets/<Name>.iconstack` plus stdout JSON `{"diagnostics": [...]}` — ideal for automated lint/schema validation (assert `diagnostics == []`).

### 3.2 Deterministic 6-Rendition + Dual-Generation Preview Script Template

```bash
ICTOOL="/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool"
ICON="app/Resources/AppIcon.icon"
OUT="/tmp/pangmiclock-icon-previews"
mkdir -p "$OUT"

# 1. Schema & diagnostics gate (must return "diagnostics": [])
"$ICTOOL" "$ICON" --export-intermediate-representation --output-directory "$OUT/ir" --platform iOS

# 2. All 6 canonical iOS renditions at 1024x1024 (Gen 27 default)
for rend in Default Dark ClearLight ClearDark TintedLight TintedDark; do
  extra=()
  if [[ "$rend" == Tinted* ]]; then
    extra=(--tint-color 0.58 --tint-strength 0.75)
  fi
  "$ICTOOL" "$ICON" --export-image \
    --output-file "$OUT/gen27_${rend}_1024.png" \
    --platform iOS --rendition "$rend" \
    --width 512 --height 512 --scale 2 \
    --design-generation 27 "${extra[@]}"
done

# 3. Gen 26 comparison (Default + Dark) & small-scale legibility (Home 60pt@3x, Settings 29pt@3x)
for rend in Default Dark; do
  "$ICTOOL" "$ICON" --export-image \
    --output-file "$OUT/gen26_${rend}_1024.png" \
    --platform iOS --rendition "$rend" \
    --width 512 --height 512 --scale 2 --design-generation 26
done
"$ICTOOL" "$ICON" --export-image --output-file "$OUT/gen27_Default_home60@3x.png" \
  --platform iOS --rendition Default --width 60 --height 60 --scale 3 --design-generation 27
"$ICTOOL" "$ICON" --export-image --output-file "$OUT/gen27_Default_settings29@3x.png" \
  --platform iOS --rendition Default --width 29 --height 29 --scale 3 --design-generation 27
```

---

## 4. XcodeGen 2.49.1 Wiring for `app/project.yml`

Verified empirically with `xcodegen 2.49.1` (includes [PR #1600](https://github.com/yonaskolb/XcodeGen/pull/1600)) and a full `xcodebuild` build:

- **Native `.icon` support**: Declaring `- path: Resources/AppIcon.icon` (no `type:` or `buildPhase:` override needed) causes XcodeGen to emit:
  - `PBXFileReference`: `lastKnownFileType = wrapper.icon; path = AppIcon.icon; sourceTree = "<group>";`
  - `PBXBuildFile` inside `PBXResourcesBuildPhase`: `AppIcon.icon in Resources`
- **Target build setting**: Change `ASSETCATALOG_COMPILER_APPICON_NAME: ""` → `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` (must match the `.icon` filename stem without `.icon`).
- **`Resources/App-Info.plist`**: **No manual changes required.** Xcode passes `AppIcon.icon` directly to `actool --app-icon AppIcon --output-partial-info-plist ...`, which auto-generates and merges `CFBundleIcons` and `CFBundleIcons~ipad` (`CFBundleIconName = "AppIcon"`, `CFBundleIconFiles = ["AppIcon60x60"]` / `["AppIcon60x60", "AppIcon76x76"]`).
- **`PangmiClockWidgets`**: Do **not** add `AppIcon.icon` to the widget extension target; iOS widget extensions inherit their host app's icon automatically.

### Verified `app/project.yml` Diff / Snippet

```yaml
targets:
  PangmiClock:
    type: application
    platform: iOS
    sources:
      - App
      - path: Resources/AppIcon.icon
      - path: Resources/PrivacyInfo.xcprivacy
        buildPhase: resources
      - path: Resources/Localized
        type: group
        buildPhase: resources
    # ... (info/properties unchanged — no CFBundleIconName needed)
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.pangmiclock.app
        OPEN_METEO_API_KEY: ""
        ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon
```

---

## 5. iOS 18.0 Backward Compatibility Verdict

**Verdict: A standalone `AppIcon.icon` bundle is 100% sufficient for `deploymentTarget: iOS 18.0`. Do NOT add a companion `Assets.xcassets/AppIcon.appiconset`.**

### Primary Evidence

1. **Apple Official Documentation** ([Creating your app icon using Icon Composer](https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer)):
   > *"If your app supports previous releases (in the Minimum Deployments settings in the target’s General pane) that don’t have the same icon and widget style appearances and Liquid Glass material, Xcode automatically generates app icon images at build time for those releases from the Icon Composer file."*
   > *"Important: If you add an Icon Composer file to your Xcode project, it replaces any existing icon asset catalog that you previously used to represent your app icon."*
2. **Local Empirical Build Proof (`Xcode 27.3` + `actool`, `IPHONEOS_DEPLOYMENT_TARGET = 18.0`, `TARGETED_DEVICE_FAMILY = "1,2"`)**:
   - Inspecting the built `.app/Assets.car` with `xcrun assetutil --info` confirmed `PlatformVersion: 18.0` and all of the following compiled from **solely** `Resources/AppIcon.icon`:
     - **Live Liquid Glass runtime stack (iOS 26 / iOS 27+)**:
       - `IconImageStack` (`AppIcon.iconstack`) × 3 appearances (`UIAppearanceLight`, `UIAppearanceDark`, `ISAppearanceTintable`)
       - `IconGroup` × 3 appearances, `Vector` (`image.svg`), `Color`, `Named Gradient`
     - **Pre-rendered iOS 18 backward-compatible raster icons (`1024×1024` PNGs in `Assets.car`)**:
       - `Icon Image` (`AppIcon`, `phone` & `pad`, `1024×1024`) for **Default** (`UIAppearanceAny`)
       - `Icon Image` (`AppIcon`, `phone` & `pad`, `1024×1024`) for **Dark** (`UIAppearanceDark`)
       - `Icon Image` (`AppIcon`, `phone` & `pad`, `1024×1024`) for **Tinted** (`ISAppearanceTintable`)
       - `MultiSized Image` (`AppIcon`, `phone` & `pad`)
     - **Loose compatibility PNGs in `.app` root**:
       - `AppIcon60x60@2x.png` (`120×120`, 8-bit RGBA)
       - `AppIcon76x76@2x~ipad.png` (`152×152`, 8-bit RGBA)
     - **Merged `Info.plist`**:
       - `CFBundleIcons.CFBundlePrimaryIcon.CFBundleIconName = "AppIcon"` (`CFBundleIconFiles = ["AppIcon60x60"]`)
       - `CFBundleIcons~ipad.CFBundlePrimaryIcon.CFBundleIconName = "AppIcon"` (`CFBundleIconFiles = ["AppIcon60x60", "AppIcon76x76"]`)
   - Running `xcrun actool` directly with `--platform iphoneos --minimum-deployment-target 18.0` produced the exact same complete `Assets.car`, loose PNGs, and partial Info.plist.

### Design Implication for `map-002`

Because iOS 18 devices receive the pre-rendered Default, Dark, and Tinted raster renditions generated from `AppIcon.icon`, and iOS 26 devices ignore Gen 27 `refractivity` and map `specular: "inside" | "outside"` to `"automatic"`, prototyping in Ticket 018 should inspect **both** `--design-generation 27` (all 6 renditions) **and** `--design-generation 26` (Default + Dark) so the **Dial** and **Temperature Keeper** silhouette read cleanly across iOS 18, 26, and 27.
