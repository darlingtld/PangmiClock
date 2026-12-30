# PangmiClock · 胖咪时钟

An analog clock for iPad, iPhone, Apple Watch, and the browser that wears the weather. The dial, the hands, the outer rim, and a small automaton called the Temperature Keeper show the time, the sky, the season, and how it feels outside without adding boxed gauges.

**[Live Web Dial · 在线预览](https://darlingtld.github.io/PangmiClock/)** — try it directly in any desktop or mobile browser (installable offline PWA, live Open-Meteo weather, Rehaut time-scrubbing, no install or account required).

## What is on the dial

- **Temperature Keeper and Keeper Carriage**: The Keeper rides inside a gravity-leveled carriage built straight into the hour hand, complete with a cast lower temperature plaque and an unobstructed pointer tip. He dresses for the feels-like temperature (体感): snowman, down parka, wool coat, vest, T-shirt, or straw hat and fan, plus an umbrella in rain or sunglasses in harsh sun. Across the day he cycles through 12 idle vignettes, from sitting on the carriage rim swinging his legs to sipping a warm cup, peering through a spyglass, or nodding off late at night. Tap him directly for a hop and a fresh vignette.
- **Second-Hand Actors and Rim Cameos**: Thirteen rotating actors push the weather second hand, reacting to wind, weather, time of day, and solar seasons, joined by occasional Rim Cameos along the dial edge. Double-tap the dial (or press `r` on a hardware keyboard) to roll a new actor immediately.
- **Minute-Hand Movers**: The minute hand jumps once a minute with a damped station-clock bounce. Thirteen rotating creatures, weather forces, and horological miniatures trigger that jump across five physical motions: swooping birds, origami crane, monarch butterfly, a rain tree frog and brass cricket leaping off the chapter ring, falling raindrops, snowballs, starlight sparks, breeze-driven dandelion seeds and seasonal leaves, and a watchmaker's brass mallet boosted on quarter hours. Tap the outer minute hand (or press `m`) to summon a live preview.
- **Five Hand Styles and Artistic Rim**: Switch between `Observatory`, `Ink Brush`, `Oil Painting`, `Art Deco`, and `Bauhaus` in Settings. Each style transforms the hands, the Keeper Carriage, the Keeper's brushwork, and the dynamic halo floating in the black surround outside the engraved astrolabe rehaut.
- **Temperature and weather on the glass**:
  - Cold weather adds fern frost, icicles on markers and hands, and white rime. Heat warms the dial with glowing copper edges and rising heat shimmer.
  - Rain streaks down the crystal, fog mists the glass with drips, snow builds a drift, storms flash lightning, sun flares glint across the plate, and clear nights scatter twinkling and shooting stars.
- **Sky, calendar, and Almanac Scrub**:
  - The Sun and Moon sit at their real astronomical positions, with accurate lunar phase and twilight shifts.
  - The plate prints both Gregorian and Chinese lunisolar dates (农历), marking each of the 24 solar terms (节气) on its entry day.
  - Drag around the outer rehaut to scrub up to a year forward or back, viewing the 72-hour forecast nearby and historical weather records (往年同期) further out.
- **Widgets, StandBy, and languages**: Small, Medium, Large, and Extra-Large Home Screen widgets plus iPhone StandBy, localized in English, Simplified Chinese, and Traditional Chinese.

## Install on iPhone or iPad

PangmiClock is not on the App Store yet. You can install the prebuilt `.ipa` from [GitHub Releases](https://github.com/darlingtld/PangmiClock/releases) without Xcode, or build from source. A **free Apple Account** is enough either way.

### Option 1: Install the prebuilt `.ipa` (no Xcode required)

You need an iPhone or iPad on **iOS 15 / iPadOS 15 or later**. Download `PangmiClock-v1.0.0.ipa` from the latest [GitHub Release](https://github.com/darlingtld/PangmiClock/releases/latest). It includes the Home Screen widgets and live weather, but not the Apple Watch app (use Option 2 for that).

An `.ipa` cannot be opened directly on the device. Pick one of these tools to sign and install it:

| Tool | Computer needed | Renewal with a free Apple Account |
|---|---|---|
| [Sideloadly](https://sideloadly.io/) | Windows or Mac, for every install | Every 7 days, from the computer |
| [AltStore](https://altstore.io/) | Windows or Mac running AltServer | Every 7 days, over Wi-Fi while AltServer is reachable |
| [SideStore](https://sidestore.io/) | Windows, Mac, or Linux, first setup only | Every 7 days, on the device |
| [TrollStore](https://github.com/opa334/TrollStore) | Depends on how you install TrollStore | Never |

**Sideloadly**

1. Install Sideloadly on your computer and connect the device by USB. Tap **Trust** on the device if asked.
2. Drag `PangmiClock-v1.0.0.ipa` into Sideloadly.
3. Enter your Apple Account and click **Start**.

**AltStore or SideStore**

1. Set up the tool once by following the [AltStore guide](https://faq.altstore.io/) or the [SideStore guide](https://docs.sidestore.io/docs/installation/prerequisites).
2. Download `PangmiClock-v1.0.0.ipa` on your iPhone or iPad.
3. Open AltStore or SideStore, go to **My Apps**, tap **+**, and choose the file. AltStore needs AltServer running on the same network. SideStore needs its VPN turned on.

**TrollStore** (only iOS 15.0 to 16.6.1, 16.7 RC, and 17.0): share the `.ipa` to TrollStore and tap **Install**. You can skip the steps below.

**Before the first launch** (Sideloadly, AltStore, SideStore):

- Open **Settings > General > VPN & Device Management**, tap your Apple Account, and tap **Trust**.
- On iOS 16 or later, turn on **Settings > Privacy & Security > Developer Mode** and restart when asked.

**Renewing and updating**: a free Apple Account signature expires after 7 days, and the app stops opening until you renew it. Renew it, or update to a newer release, by installing over the existing app with the same tool and Apple Account. Don't delete the app first, so your places and settings are kept. A free account also allows only 3 sideloaded apps per device, and AltStore or SideStore counts as one of them.

> **Building the sideload `.ipa` yourself**: run `./app/Scripts/build_sideload_ipa.sh --version v1.0.0` on a Mac with Xcode. Outputs land in `app/build-release/` (gitignored).

### Option 2: Install with Xcode (includes Apple Watch app)

Requirements: a Mac with **Xcode 16 or later**, an iPhone or iPad running **iOS 15 / iPadOS 15 or later** (and optional Apple Watch running **watchOS 11+**), a USB cable, and a free Apple Account (optional: `brew install xcodegen`).

1. **Clone the repository and open the project**:

   ```sh
   git clone https://github.com/darlingtld/PangmiClock.git
   cd PangmiClock
   open app/PangmiClock.xcodeproj
   ```

2. **Sign in to Xcode**: open **Xcode > Settings > Accounts**, click **+**, and add your Apple Account.

3. **Set your Personal Team and unique identifiers**:
   Select the **PangmiClock** project in the left navigator, then repeat these two steps for **both** the `PangmiClock` app target and the `PangmiClockWidgets` extension target under **Signing & Capabilities**:
   - Set **Team** to your own Personal Team.
   - Change **Bundle Identifier** to something unique to you (for example `com.<yourname>.pangmiclock.app` and `com.<yourname>.pangmiclock.app.widgets`).
   - If Xcode reports that `group.com.pangmiclock.shared` is unavailable on your team, replace that App Group ID on both targets with `group.com.<yourname>.pangmiclock.shared` and update `SharedStore.appGroup` in `app/Packages/ClockCore/Sources/ClockCore/SharedStore.swift` to match.

   *(Prefer editing config files? Copy `app/LocalSigning.xcconfig.example` to `app/LocalSigning.xcconfig` (gitignored) and set your `DEVELOPMENT_TEAM` there. If you also need custom bundle IDs or a custom App Group, update `app/project.yml` and `SharedStore.appGroup`, then run `cd app && xcodegen generate` before opening Xcode.)*

4. **Prepare your iPhone or iPad**:
   - Connect the device to your Mac by USB and tap **Trust** on the device prompt.
   - Turn on Developer Mode on the device under **Settings > Privacy & Security > Developer Mode** (requires a quick reboot the first time).

5. **Build and install**:
   - Choose your connected iPhone or iPad in the device picker at the top of Xcode (make sure the **PangmiClock** scheme is selected).
   - Press **Cmd + R** (Run). Xcode compiles, signs, installs, and launches the app.

6. **Trust your developer profile on first launch** (free Apple Accounts):
   - If iOS shows an "Untrusted Developer" alert, open **Settings > General > VPN & Device Management** on your iPhone or iPad, tap your Apple Account under Developer App, and tap **Trust**.
   - Launch **PangmiClock** from your Home Screen.

> **Free Apple Account renewal**: Profiles signed with a free Personal Team expire after 7 days. When the app stops opening a week later, reconnect your device and press **Cmd + R** in Xcode to renew it (your saved places and settings stay intact).

### Option 3: Install from the command line

After configuring your team and bundle IDs in `app/project.yml` (and running `cd app && xcodegen generate`):

```sh
# 1. Find your connected iPhone or iPad identifier
xcrun devicectl list devices

# 2. Build for your device (replace <DEVICE_UDID> with the identifier from step 1)
cd app
xcodebuild \
  -project PangmiClock.xcodeproj \
  -scheme PangmiClock \
  -configuration Debug \
  -destination "id=<DEVICE_UDID>" \
  -allowProvisioningUpdates \
  build

# 3. Install and launch
APP_DIR=$(xcodebuild -project PangmiClock.xcodeproj -scheme PangmiClock -configuration Debug -destination "id=<DEVICE_UDID>" -showBuildSettings | awk -F' = ' '/TARGET_BUILD_DIR =/{print $2; exit}')
xcrun devicectl device install app --device "<DEVICE_UDID>" "$APP_DIR/PangmiClock.app"
xcrun devicectl device process launch --device "<DEVICE_UDID>" com.pangmiclock.app
```

If you changed the app bundle identifier in step 3 above, replace `com.pangmiclock.app` in the final launch command with your bundle identifier.

### Try it without a device (iOS Simulator)

Open `app/PangmiClock.xcodeproj` in Xcode, pick any iPhone or iPad simulator from the device picker, and press **Cmd + R**.

### Add Home Screen widgets and StandBy

- Launch **PangmiClock** at least once so it fetches your place and writes the shared App Group cache.
- Long-press an empty spot on your Home Screen, tap **Edit > Add Widget**, and search for **PangmiClock** (Small, Medium, Large, and Extra-Large).
- On iPhone, dock the phone horizontally on a charger with **Settings > StandBy** enabled to add the monochrome or full-color StandBy widget.

## Developer workflow and tests

Run the shared logic and renderer test suite:

```sh
cd app/Packages/ClockCore && swift test
```

Verify the full app and widget extension build for iOS Simulator:

```sh
cd app && xcodebuild -project PangmiClock.xcodeproj -scheme PangmiClock -configuration Debug -destination 'generic/platform=iOS Simulator' build
```

**Debug builds** compile with `GRANT_PASS`, unlocking the Observatory Pass so live weather works immediately on your personal device. Release builds do not include `GRANT_PASS`.

**Debug launch arguments** (Debug builds only):

- `-debugClock HH:MM` fixes the displayed clock time.
- `-debugScrubDays N` opens the app scrubbed `N` days ahead or behind.

## Weather data

Weather comes from [Open-Meteo](https://open-meteo.com): the forecast API for current and 72-hour weather, and the historical archive API for Almanac Scrub. The free tier requires no API key. To use commercial endpoints, set `OPEN_METEO_API_KEY` in `app/project.yml`. There is no backend server: the app and widgets call Open-Meteo directly and share cached forecasts through the App Group.

## Repository layout

| Path | What |
|---|---|
| `app/App` | SwiftUI app: clock screen, settings, places, telemetry, Observatory Pass |
| `app/Widget` | WidgetKit extension for Home Screen and StandBy |
| `app/Packages/ClockCore` | Swift package. `ClockCore`: weather, astronomy, lunar calendar, settings. `DialKit`: the dial, hands, Keeper Carriage, artistic rim, and companions renderer. `CAstronomy`: Astronomy Engine |
| `web/` | Standalone browser **Web Dial** PWA (`TypeScript`, `astronomy-engine`, Canvas 2D, Preact), auto-deployed to GitHub Pages and Cloudflare Workers |
| `spec/SPEC.md` | Build-ready product and technical specification |
| `GLOSSARY.md` | Domain vocabulary |
| `research/` | Background research: weather providers, WidgetKit and StandBy limits, astronomy and lunar algorithms |
| `prototypes/` | Throwaway HTML dial prototypes |
| `wayfinder/` | Decision maps and tickets behind the spec |
| `assets/` | Repository media assets, including sponsor QR codes |

## Credits

- Astronomy: [Astronomy Engine](https://github.com/cosinekitty/astronomy) by Don Cross, MIT License (`app/Packages/ClockCore/Sources/CAstronomy/LICENSE-AstronomyEngine.txt`).
- Weather: [Open-Meteo](https://open-meteo.com), CC BY 4.0. The app displays the attribution on screen.

## Buy Me a Coffee

PangmiClock is free and open source, and building it burns through a lot of AI tokens. If you enjoy the clock and want to buy me a coffee, you can scan either QR code below. Thank you!

胖咪时钟完全免费开源，开发和维护消耗了不少 AI Token。如果你喜欢这个时钟，欢迎请作者喝杯咖啡，非常感谢！

| WeChat Pay · 微信支付 | Alipay · 支付宝 |
| :---: | :---: |
| <img src="assets/sponsor/wechat-pay.jpg" alt="WeChat Pay QR Code" height="300"> | <img src="assets/sponsor/alipay.jpg" alt="Alipay QR Code" height="300"> |
