# PangmiClock · 胖咪时钟

An analog clock for iPad and iPhone that wears the weather. The dial, the hands, and a little character called the Temperature Keeper show the time, the sky, the season, and how it feels outside. It doesn't use small gauges for any of this.

## What's on the dial

- **The Keeper** rides the tip of the hour hand and dresses for the feels-like temperature (体感): snowman, down parka, wool coat, vest, T-shirt, or straw hat and fan. He carries an umbrella in the rain and wears sunglasses in hot sun. Every few seconds he waves, shivers, stamps his feet, or fans himself.
- **The hands are pushed, not driven.** A runner pushes the second hand, or the wind does on windy days. A bird lands on the minute hand at the top of each minute. A cat chases a mouse by day, and a squirrel comes out at night.
- **The dial feels the temperature.** In the cold it frosts over, with fern frost, icicles on the markers, and rime on the hands. In the heat the markers glow and drip molten metal, and heat shimmer rises up the face.
- **Weather on the glass:**
  - Rain leaves raindrops that run down the glass.
  - Fog mists the glass, with drips.
  - Wind blows leaves across.
  - Snow settles into a drift.
  - Storms bring lightning.
  - Sun glints and flares off the glass.
  - Clear nights show twinkling stars and shooting stars.
  - The Moon gives a silver glow.
  - Sunrise and sunset bring a golden-hour glow.
- **Sky and calendar:**
  - The Sun and Moon sit at their real positions, and the Moon shows its real phase. The dial shifts from day to night through twilight.
  - The date is printed in Gregorian and in the Chinese lunar calendar (农历), with the 24 solar terms (节气) marked on the day each one begins.
- **Almanac Scrub:** drag the bezel to see any hour within a year.
  - Within the 72-hour forecast you see the forecast weather.
  - Further out you see the weather actually recorded on that date (往年同期).
- **Widgets:** Small, Medium, Large, and Extra-Large on the Home Screen, plus StandBy. They use the same rendering, with bolder details so they read at a glance.
- **Languages:** English, Simplified Chinese, and Traditional Chinese.

## Build

Requirements: Xcode 16 or later, iOS 18, and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
cd app
xcodegen generate          # writes PangmiClock.xcodeproj from project.yml
open PangmiClock.xcodeproj
```

Before you build, edit `app/project.yml`:

- **Team:** set `DEVELOPMENT_TEAM` to your own Apple Team ID. A free personal team works, but its profiles expire after 7 days, so you rebuild to reinstall.
- **Bundle IDs and App Group:** these are `com.pangmiclock.*` and `group.com.pangmiclock.shared`. If your team can't register them, change them in `project.yml` and in `SharedStore.appGroup`.

Then run the shared-logic tests:

```sh
cd app/Packages/ClockCore && swift test
```

**Debug builds** include the Observatory Pass, so live weather works on your own device. Release builds don't include it.

**Debug launch options** (Debug builds only):

- `-debugClock HH:MM` fixes the time.
- `-debugScrubDays N` opens the app scrubbed N days ahead.

## Weather data

Weather comes from [Open-Meteo](https://open-meteo.com): the forecast API, and the historical archive for Almanac Scrub. The free tier needs no key. To use the commercial endpoints, set `OPEN_METEO_API_KEY` in `project.yml`. There is no backend: the app and widgets call Open-Meteo directly and share a cache through the App Group.

## Repository layout

| Path | What |
|---|---|
| `app/App` | SwiftUI app: clock screen, settings, places, Observatory Pass |
| `app/Widget` | WidgetKit extension |
| `app/Packages/ClockCore` | Swift package. `ClockCore`: weather, astronomy, lunar calendar, settings. `DialKit`: the dial renderer. `CAstronomy`: Astronomy Engine |
| `spec/SPEC.md` | Build-ready product and technical specification |
| `GLOSSARY.md` | Domain vocabulary |
| `research/` | Background research: weather providers, WidgetKit and StandBy limits, astronomy and lunar algorithms |
| `prototypes/` | Throwaway HTML dial prototypes |
| `wayfinder/` | The decision map and tickets that led to the spec |

## Credits

- Astronomy: [Astronomy Engine](https://github.com/cosinekitty/astronomy) by Don Cross, MIT License (`app/Packages/ClockCore/Sources/CAstronomy/LICENSE-AstronomyEngine.txt`).
- Weather: [Open-Meteo](https://open-meteo.com), CC BY 4.0. The app shows the attribution on screen.
