# AGENTS.md

PangmiClock (胖咪时钟) is an analog clock for iPad and iPhone. Weather, sky, and calendar show through the dial, the hands, and the Temperature Keeper, never through small gauges. The README covers features and setup. Read this file before changing code.

## Sources of truth

- `spec/SPEC.md` is the product spec. When behavior a user can see changes, update the spec section that describes it in the same change. That covers thresholds, counts, colors, timings, and what each widget size shows.
- `GLOSSARY.md` defines the domain words: Keeper, Thermal Spine, Almanac Scrub, Observatory Pass, Solar Term, and the rest. Use those words in code, comments, and docs.
- `app/project.yml` defines the Xcode project. After editing it, run `cd app && xcodegen generate` and commit the regenerated `PangmiClock.xcodeproj` with it. Never hand-edit `project.pbxproj`.

## Where code lives

- `app/Packages/ClockCore` is the Swift package where nearly all logic lives:
  - `ClockCore`: weather (`Weather.swift`, `OpenMeteoProvider.swift`), the App Group cache and call budget (`SharedStore.swift`), sun and moon (`EphemerisEngine.swift` over `CAstronomy`), the lunar calendar and solar terms (`LunisolarEngine.swift`), and the Keeper outfit, prop, and warmth (`KeeperState.swift`).
  - `DialKit`: the renderer.
- `app/App` holds the SwiftUI screen, settings, places, and Pass store. `app/Widget` holds the WidgetKit extension. Both stay thin: build a `DialFrame` and draw it with `DialCanvas`.
- The app and the widgets share state only through the App Group `group.com.pangmiclock.shared`. If you rename it, change it in `project.yml`, both entitlements files, and `SharedStore.appGroup` together.

## Dial rendering rules

- **One renderer for every surface.** The app, every widget size, and StandBy all draw through `DialRenderer`. Surface differences come from `frame.surface` (`.app`, `.widgetFull`, `.widgetCompact`), `frame.motion` (`.live`, `.still`, `.snapshot`), and `mono` (StandBy night: red on black, no decoration).
- **Draw order is the stacking order**, set in `DialRenderer.draw`: plate, sky, `WeatherScene`, thermal plate, chapter ring, printed date, hands, then the glass layers (`Glass*.swift`). Glass layers sit in front of the hands as if on the crystal. Rain stays above lightning.
- **Every glass layer follows the same pattern**, so copy an existing one:
  - Exit early when `mono` or `frame.weather.freshness == .unavailable`.
  - Fade by `1 - frame.weather.desaturation`.
  - Scale detail with `thermalScale` (1×, 1.6×, 2.4×) and draw fewer, larger pieces on widgets.
  - Keep clear of the Keeper with `keeperGeometry(hourDeg:)` and of the date with `overlapsPrinting`.
- **Light on a pale plate.** Added light is invisible on a near-white day plate. When `theme.darkness < 0.35`, paint the color on, with darker edges. On darker plates use `.plusLighter`.
- **Widgets cannot animate.** A `.snapshot` frame must read as a single still image, so freeze each effect at a telling moment (mid-flash, mid-streak). Use `frame.ambientPhase` to vary the image between timeline entries.
- **Clothes and colors follow feels-like.** Outfit, Spine band, frost, and heat read `feelsLike` (体感) through `WeatherFace.warmth` and `ThermalLook`. The air temperature appears only as the printed number.
- **Randomness stays deterministic.** Use `Companions.rand(seed, salt)`, with a fresh salt per new use, so the same frame always draws the same way.

## Checks

Run these after your last edit:

1. `cd app/Packages/ClockCore && swift test` covers the logic and the renderer.
2. `cd app && xcodebuild -project PangmiClock.xcodeproj -scheme PangmiClock -configuration Debug -destination 'generic/platform=iOS Simulator' build` covers the app and widget targets.

If you change how the dial looks, look at it rendered; reading the drawing code is not enough. Render a temporary preview:

1. Add `package.targets.append(.executableTarget(name: "DialPreview", dependencies: ["ClockCore", "DialKit"]))` to the end of `Package.swift`.
2. Write `Sources/DialPreview/main.swift`. It builds `DialFrame`s for the cases that matter: day and night, each surface, the weather and temperature extremes. Write each one to PNG through `ImageRenderer`.
3. Run `swift run DialPreview`, then look at the images.
4. Delete `Sources/DialPreview` and restore `Package.swift`. Never commit either.

Delete the old PNGs before every run. If the files didn't change, you were looking at an old binary or an old image.

## Simulator and device

- Debug builds compile with `GRANT_PASS`, which unlocks the Observatory Pass. Release builds never do.
- Debug launch arguments are `-debugClock HH:MM` and `-debugScrubDays N`. With `xcrun devicectl device process launch`, put them after `--`.
- To force weather, edit the cached forecast in the App Group container: `wx_<lat>_<lon>.json`. Change `weatherCode`, `temperature`, `apparentTemperature`, or `windSpeed`, and set `fetchedAt` to now in Apple reference-date seconds. Back the file up first and restore it afterwards.
- Widgets keep their old timeline until the app reloads it. Launch the app once, then respring with `xcrun simctl spawn <sim> launchctl stop com.apple.SpringBoard` before taking a screenshot.
- Running a long `--console` launch under `timeout` kills the app when the timeout fires. Take screenshots from a normal launch.

## Conventions

- Swift 6 with strict concurrency, iOS 15+ (watchOS 11+). The app has no backend: the app and the widgets call Open-Meteo directly and respect the call budget in `SharedStore`.
- Any text the user sees has English, Simplified Chinese, and Traditional Chinese versions.
- This repository is public. Never commit device IDs, personal coordinates, API keys, or anything Apple-internal.
