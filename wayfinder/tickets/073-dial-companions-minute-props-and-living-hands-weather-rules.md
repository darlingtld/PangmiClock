---
id: "073"
title: "Dial Companions, Minute-Hand Living Props, Weather Second Hand, and Living Hands all-weather rules"
parent: map-011
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "070"
---

## Question

Using the locked **Atmospheric Profile** from [Atmospheric Profile data model, WMO/AQI modifier thresholds, and dual-endpoint budget contract](./070-atmospheric-profile-data-model-and-air-quality-contract.md), decide the complete weather-eligibility, visual reaction, and selection-priority rules for all secondary moving elements on the Dial:

1. **Second-Hand Actors (13) & Rim Cameos (8)**:
   - Replace the unconditional `1.0` minimum weight floor in `SecondHandCast.residentWeights` with true meteorological eligibility gates so fragile or fair-weather actors (`firefly`, `paperPlane`, `acrobat`, `ants`, `jadeRabbit`, etc.) do not appear during storms, blizzards, heavy downpours, or sandstorms, while guaranteeing every weather state retains a rich, varied cast (no degenerate 1-actor loops).
   - Fix `DialRenderer.swift:664` so actor mini rain umbrellas & rain reactions trigger in `.storm` as well as `.rain` (plus drizzle/sleet adaptation), and define how actors react to snow/blizzard, gale, haze, and sandstorm.
   - Audit all 8 **Rim Cameos** (`cat`, `escort`, `nightSpark`, `seasonal`, `crane`, `hitchhiker`, `ripple`, `lantern`) for weather gates (e.g., no `nightSpark` or `lantern` in heavy storms/sandstorms; `ripple` in `.storm` too; snow/wind drift in `seasonal`).
2. **Minute-Hand Movers (13) & Minute-Hand Living Props**:
   - Fix weather leaks in `MinuteMoverDirector.eligibleWeights`: gate `monarchButterfly` out of `.rain`, `.mist`, cold (`feelsLike < 12°C`), gales, and sandstorms; gate `dandelionSeed` out of `.storm` and wet weather; gate `starSpark` out of `.overcast`, `.mist`, `.storm`, and heavy haze/dust; gate `treeFrog` out of `.storm`, freezing, and sandstorms; tune `snowballPlop`, `raindropPlop`, `seasonalSwirl`, and `watchmakerMallet` for severe weather.
   - Upgrade `MinuteHandPropDirector`: suppress `laundry` under high wind, high humidity/muggy mist, and haze/dust/sandstorm; suppress or sway-cap `duskLantern` in storms/gales; decide whether `.snow` / freezing states gain a restrained prop (e.g., frost/snow tuft or tiny icicles) or deliberately stay clear.
3. **Hand Form (`Ambient`), Living Hands (7), and Weather Second Hand**:
   - Fix `LivingHandDirector.ambient` priority ordering so `wind >= 20` never overrides `.snow` (eliminating `windLeaves` in a blizzard) or starves `.storm` (`brassExpress`), and add explicit priority rules for hail, freezing rain, haze, and sandstorm.
   - Fix `LivingHandPainter.wet` to include `.storm` (and freezing rain/sleet), ensure `windLeaves` switches particles or avoids green leaves in snow/sandstorms, and align **Weather Second Hand** counterweight & tip cues with the 7 primary categories + subtle **Atmospheric Profile** accents (and `Web Dial` v1 registry parity).

## Resolution

Locked the complete meteorological eligibility, visual reaction, and selection-priority contract for all **Dial Companions**, **Minute-Hand Living Props**, **Weather Second Hand**, **Living Hands**, and `Web Dial` companion registries (building on [Atmospheric Profile data model, WMO/AQI modifier thresholds, and dual-endpoint budget contract](./070-atmospheric-profile-data-model-and-air-quality-contract.md)):

1. **Second-Hand Actors (13) & Rim Cameos (8)**:
   - **True weather exclusions (replacing the `1.0` minimum floor)** while guaranteeing `>= 3–4` varied actors in every weather state:
     - Severe hazards (`.storm`, `.hail`, `wind >= gale`, blizzard `snow + windy+`, heavy/blowing `dust`): exclude `firefly`, `paperPlane`, `acrobat`, `ants`, `scarab`, `jadeRabbit`, and `comet`; keep weather-hardy actors (`wind`, `miniTrain`, `mouse`, `koi`, `paperBoat`, `ghost`; in snow/blizzard also exclude `paperBoat` and `koi`, retaining `wind`, `miniTrain`, `mouse`, `ghost`).
     - Any precipitation (including drizzle & freezing rain): exclude `firefly`, `paperPlane`, and `comet`.
     - Heavy haze or heavy dust: exclude `comet` and `jadeRabbit` for sky-visibility coherence.
   - **Actor umbrellas & wind-cloud particulates**:
     - Extend the 5 terrestrial actor mini rain umbrellas (`mouse`, `ants`, `acrobat`, `ghost`, `scarab`) to `category == .rain || category == .storm` (adding a subtle icy rim glint for `.freezingRain` and a low wind-braced tilt in storms/hail).
     - Switch Puffing Wind Cloud (`wind`) particulates strictly by climate: seasonal leaves in dry wind, snowflakes in snow/blizzard, fine sand grains in dust/sandstorms, and clean wind streaks (no dry leaves) in rain/storms.
   - **8 Rim Cameos**:
     - Extend `ripple` to `.rain` and `.storm`.
     - Suppress `escort`, `crane`, `hitchhiker`, and `lantern` during storms, hail, `gale+`, blizzards, and severe dust.
     - Gate `nightSpark` strictly to clear/partly-cloudy nights with no mist and air quality better than `haze.moderate`/`dust.light`.
     - Match `seasonal` drift particles to snow in snow/blizzard and sand grains in dust.

2. **Minute-Hand Movers (13)**:
   - Fix all weather leaks in `MinuteMoverDirector.eligibleWeights`:
     - `monarchButterfly`: daytime + `clear`/`partlyCloudy` + dry + `feelsLike >= 12°C` + `wind < windy` + dust-free.
     - `dandelionSeed`: exclude `.rain`, `.snow`, `.storm`, `.freezingRain`, and heavy `dust`.
     - `sparrow`, `owl`, `flyingSquirrel`: exclude `.storm`, `.hail`, blizzard, `gale+`, and heavy/blowing `dust`.
     - `treeFrog`: exclude `.snow`, `.storm`, `.hail`, heavy `dust`, and `feelsLike < 4°C`.
     - `starSpark`: strictly nighttime + `clear`/`partlyCloudy` + no mist + no moderate/heavy haze or dust.
   - Guarantee `>= 3` coherent movers in every severe state (e.g., storm -> `raindropPlop`, `seasonalSwirl`, `watchmakerMallet`, `clockworkCricket`; blizzard -> `snowballPlop`, `seasonalSwirl`, `watchmakerMallet`; sandstorm/gale -> `seasonalSwirl`, `watchmakerMallet`, `clockworkCricket`; mist -> `raindropPlop`, `watchmakerMallet`, `origamiCrane`, `clockworkCricket`).

3. **Minute-Hand Living Props (4 gated + 1 new snow/frost prop)**:
   - Tighten existing 4 prop gates:
     - `laundry`: clear/partly-cloudy daytime + `feelsLike >= 8°C` + `wind < windy` (`< 29 km/h` and `gust < 45 km/h`) + `mugginess != .oppressive` + no moderate/heavy haze or dust.
     - `windChime`: dry daytime `12 km/h <= wind < gale` (suppressed in `gale+` and severe dust).
     - `duskLantern`: dry dusk/night + `wind < windy` + no sandstorm.
     - `rainBeads`: `.rain` (including drizzle and `.freezingRain` with subtle ice glint) + `.mist` / `.rimeFog`; kept clear in `.storm` and `.hail`.
   - **New 5th prop — `frostIcicles`**: restrained top-edge soft snow dusting + 3 tiny translucent hanging icicles along the near-horizontal Minute Hand during calm/breezy `.snow` (`wind < windy`) or dry sub-freezing frost (`feelsLike <= 0°C`), obeying the same `7s..55s`, angle, crossing, and printing-clearance gates; blizzards and storms keep the Minute Hand clear.

4. **Hand Form (`Ambient`), Living Hands (7), Weather Second Hand, and `Web Dial` Parity**:
   - **New `LivingHandDirector.ambient` priority order**:
     1. `.storm` / `.hail` / severe or blowing `dust` -> **`brassExpress`**
     2. `.snow` / `.rimeFog` (including blizzards) -> **`livingBranch`**
     3. `.rain` (including drizzle & freezing rain) / `.mist` -> **`koiStream`**
     4. Dry high wind (`wind >= windy` 29 km/h or `gust >= 50 km/h`, non-snow, non-severe-dust) -> **`windLeaves`**
     5. `DialFestival` -> **`marchingCrowd`**
     6. Clear/partly-cloudy night without heavy haze/dust -> **`starStream`** (overcast/hazy nights rotate `[brassExpress, pangmiParade, marchingCrowd]`)
     7. Remaining daytime -> periodic 5-form rotation.
   - **`LivingHandPainter` weather adaptations**:
     - Extend `wet` to `.rain || .storm || .mist` (ensuring `koiStream` renders koi rather than swallows in storms).
     - Fixed manual `windLeaves` adds frosty snow-edged leaves during `.snow` and muted ochre/dry tones during heavy `dust`.
     - `marchingCrowd` gives its tiny marching silhouettes miniature umbrellas in `.rain`/`.storm` and snow caps in `.snow`.
   - **Weather Second Hand counterweight**: retain the 7 classic horological tail motifs unchanged, adding only an icy-silver inner highlight for `.freezingRain`/`.hail` and a subtle matte sand-gold tint on clear/cloudy heavy `dust`.
   - **`Web Dial` (`web/src/core/handRotation.ts`, `web/src/dial/companions.ts`)**: mirror the new `Ambient` priority (severe/wet weather precedes nighttime `starStream`), gate v1 Second-Hand Actors and Minute-Hand Movers (`firefly` out of storms/blizzards, `mouse` umbrella in `.storm`, `sparrow` out of storms/blizzards/sandstorms), and verify via `clockcore-golden.json`.
