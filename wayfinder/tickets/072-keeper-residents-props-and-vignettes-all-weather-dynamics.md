---
id: "072"
title: "Temperature Keeper, Hour-Hand Residents, props, and Keeper Vignettes all-weather dynamics"
parent: map-011
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "070"
---

## Question

Using the locked **Atmospheric Profile** from [Atmospheric Profile data model, WMO/AQI modifier thresholds, and dual-endpoint budget contract](./070-atmospheric-profile-data-model-and-air-quality-contract.md), decide every outfit, prop, baseline kinematic, and **Keeper Vignette** rule for the **Temperature Keeper** and all 5 **Hour-Hand Residents** (Classic Keeper, Pangmi Cat, Little Bear, Little Fox, Little Rabbit):

1. **Prop & Outfit Conflict Resolution**:
   - Fix daytime-only `.sunglasses` (`!isNight` / `sunAltitude > 0`, and check UV/glare interaction vs clear hot nights).
   - Resolve `melting` (`>= 30°C`) combined with `.rain` / `.storm` (fan/sweat vs umbrella hand occupancy and visual clutter), plus `snowman` (`<= -5°C`) combined with rain/freezing rain/sandstorm/gale.
   - Define props and attire accents for newly distinguished states: **hail / freezing rain** (shielding/reinforced umbrella or braced hood), **PM2.5 haze / dust / sandstorm** (miniature mask or pulled-up scarf across all 5 residents while preserving feels-like outfit readability), **drizzle** (compact/relaxed umbrella vs heavy downpour), and **dense mist / rime fog**.
2. **Baseline Weather Kinematics & Expressions**:
   - Extend baseline posture beyond `.storm`: non-storm **high wind / gale** (leaning into wind, fluttering scarf/hat/ears, stronger carriage pendulum sway), **deep freeze** (`<= -10°C` subtle periodic shiver + tiny white breath puffs), **muggy / sweltering** heat (heavier fanning, sweat drops), and **blizzard** (huddled crouch against driving snow).
   - Verify every new posture respects `KeeperCarriage` clipping, temperature plaque legibility, `.snapshot` widget freeze-frame clarity, and `Watch Dial` scale.
3. **Complete Keeper Vignette Eligibility & Repertoire**:
   - Audit and lock the exact weather/day-night/wind/AQI eligibility and weight table for all existing vignettes (`sitSwing`, `stretch`, `dance`, `peer`, `boredSleep`, `sing`, `readBook`, `peekBehind`, `warmCup`, `snowball`, `spyglass`, `popsicle`, `rainPlay`, `doze`, `stargaze`, `hatTip`) — eliminating mismatched combinations (e.g., `readBook`/`sing`/`popsicle` in gales or dust storms, `stargaze`/`spyglass` in haze/fog/overcast).
   - Decide whether to add targeted weather vignettes (e.g., fog glass-wipe / squinting peer, gale hat-hold, deep-freeze hand-warm breath, haze/dust cough-or-adjust-mask) and ensure every extreme weather state has a natural, non-empty, lively behavior (rather than freezing static unless intentionally bracing in a severe storm).

## Resolution

Locked all outfit conflict fixes, prop extensions, baseline weather kinematics, **Keeper Vignette** eligibility gates, new weather vignettes, and cross-surface parity rules for the **Temperature Keeper** and all 5 **Hour-Hand Residents** (building on [Atmospheric Profile data model, WMO/AQI modifier thresholds, and dual-endpoint budget contract](./070-atmospheric-profile-data-model-and-air-quality-contract.md)):

1. **Prop Extensions & Outfit Conflict Resolution (all 5 Hour-Hand Residents)**:
   - Keep all 7 feels-like `KeeperOutfit` tiers intact while clearing existing conflicts:
     - `.sunglasses`: strictly daytime (`isDaylight && clear && feels > 25`), suppressed during heavy haze or dust.
     - `melting` (`>= 30°C`): suppress hat-top rising heat waves whenever holding an umbrella (keeping subtle temple sweat for humid storms) and align `melting` facial/head rendering with blink, drowsy, sing, and `hatTip`.
     - `snowman` (`<= -5°C`): holds an umbrella with a thin icy rim glint during `.freezingRain`, and tilts/ducks its top hat slightly in gale/sandstorm.
   - Add two orthogonal climate accessories that preserve feels-like outfit legibility:
     - **Haze/Dust Mask (`wearsMask`)**: rendered during `haze >= moderate` or `dust >= light` across all 5 residents (compact pale-gray/cream mask across snout/mouth leaving ears and hats clear; snowman pulls its scarf higher over the carrot nose). Coexists with umbrella/snowDusting; mutually exclusive with oral vignettes (`sing`, `warmCup`, `popsicle`).
     - **Graded Umbrella & Hail Shield**: ordinary rain/drizzle/freezingRain use `.umbrella` (gentler sway in drizzle, icy edge sheen in freezingRain); non-hail `.storm` or rain with `wind >= gale` / `gust >= 50 km/h` triggers `.umbrellaInsideOut`; **hail** (`precipitation.phase == .hail`) uses a dedicated braced low-held dark reinforced umbrella with bouncing white hail flecks on the canopy (instead of an inverted canopy).

2. **Baseline All-Weather Kinematics (`KeeperDirector`)**:
   - Extend baseline physics beyond `.storm` (sits beneath vignettes, below Priority-1 lightning flinch):
     - **Non-storm wind (`wind >= windy` 29 km/h or `gust >= 50 km/h`)**: downwind body lean (`0.08–0.16 rad`), enhanced scarf/rabbit-ear/fox-tail flutter, stronger `KeeperCarriage` pendulum amplitude, and umbrella tilt; `gale+` (`>= 50 km/h`) enters a braced hat-steady stance suppressing seated lounging.
     - **Blizzard (`snow` + `wind >= windy`) & Deep Freeze (`feelsLike <= -10°C`)**: gentle periodic cold shiver (softer than storm flinch), visible mouth breath puffs extended to all non-snowman residents at `feelsLike <= 2°C`, and a slight forward huddle during blizzards.
     - **Oppressive Mugginess (`mugginess == .oppressive && feelsLike >= 26°C`)**: heavier temple sweat and slightly deeper breath in `summer`, plus `1.3×` faster fanning in `melting`.
     - **Dense Mist / Rime Fog (`mist` / `rimeFog`)**: slightly slower blinks and subtle peering glances matching the fogged crystal.

3. **Complete `KeeperVignette` Eligibility Matrix + 3 New Climate Vignettes**:
   - **Strict weather gates**:
     - During severe hazards (`.storm`, `.hail`, `wind >= gale`, blizzard `snow + windy+`, or `dust.heavy` / `dust.blowing`), disable leisurely/outdoor vignettes (`sitSwing`, `dance`, `readBook`, `sing`, `popsicle`, `warmCup`, `spyglass`, `stargaze`, `peekBehind`, `boredSleep`, `doze`), leaving only climate-matched bracing/vignettes and direct tap reactions.
     - While `wearsMask` is active, suppress `sing`, `warmCup`, and `popsicle` (keep `peer`, `stretch`, `sitSwing`, `readBook`, `doze`).
     - Gate `spyglass` and `stargaze` to clear/partly-cloudy skies with no mist and `airQuality` better than `haze.moderate` / `dust.light`.
     - Gate `readBook` to dry, calm-to-breezy (`< windy`), dust-free weather; gate `rainPlay` strictly to mild liquid `.rain` / `.drizzle` (excluding `.freezingRain`, `.hail`, and `.storm`).
   - **3 new climate vignettes** (so severe and gray weather stay expressive rather than frozen):
     - `wipeGlass`: raised hand wiping a soft arc across the fogged crystal + inquisitive head tilt (`mist`, `rimeFog`, `overcast`).
     - `braceHat`: one hand holding down hat brim / shielding ears while leaning into a gust (`wind >= windy`, blizzard, blowing `dust`).
     - `warmHands`: rubbing gloved/bare hands near mouth with a stronger warm breath puff (or snowman patting snow off itself) when `feelsLike <= 5°C` and not holding an umbrella.

4. **Cross-Surface Alignment (Widgets, Watch, Web Dial)**:
   - **Widgets (`.snapshot`)**: render all new props (mask, hail-shield umbrella), wind lean, and cold breath in static freeze-frames; mark `wipeGlass`, `braceHat`, and `warmHands` as `isWidgetFriendly = true`.
   - **Apple Watch (`.watch`)**: retain all 7 outfits, 5 residents, new props (mask, hail-shield umbrella, daylight sunglasses), and baseline wind lean/shiver while omitting tiny breath particles and wipe trails at wrist scale.
   - **`Web Dial` (`web/src/dial/keeper.ts`)**: replace the unguarded `vignetteIndex % 3` placeholder (which drew `warmCup`/`spyglass` in storms and heat) with the shared **Atmospheric Profile** prop & vignette gate logic, adding mask, hail-shield umbrella, wind lean, cold shiver, and core climate vignettes under golden-vector verification.
