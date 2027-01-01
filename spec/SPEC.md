# PangmiClock (胖咪时钟): Build-Ready Specification

An App Store-grade analog timepiece for iPhone, iPad, Apple Watch, and modern browsers. The Dial carries no sub-dials or boxed widgets. Weather lives in the Main Hands and the **Temperature Keeper** standing on the hour hand, sun and moon live in the full-dial **Sky Dome**, upcoming precipitation and hourly warmth live on the **Forecast Ring** and **Thermal Arc**, and the Gregorian plus Chinese lunisolar date is printed straight onto the plate. PangmiClock ships the full-screen iOS/iPadOS app, iPhone StandBy, Home Screen widgets, the watchOS **Watch Dial** app + **Watch Complications** + Smart Stack + shareable `.watchface` presets, and the static-hosted **Web Dial** standalone PWA & public live demo.

Vocabulary: [`../GLOSSARY.md`](../GLOSSARY.md). Decision trails: [`../wayfinder/map.md`](../wayfinder/map.md), [`../wayfinder/map-003-second-hand-actors-and-rim-cameos.md`](../wayfinder/map-003-second-hand-actors-and-rim-cameos.md), [`../wayfinder/map-004-temperature-keeper-vignettes.md`](../wayfinder/map-004-temperature-keeper-vignettes.md), [`../wayfinder/map-005-fine-grained-location-temperature.md`](../wayfinder/map-005-fine-grained-location-temperature.md), [`../wayfinder/map-006-keeper-hour-hand-integration.md`](../wayfinder/map-006-keeper-hour-hand-integration.md), [`../wayfinder/map-007-dial-life-and-residents.md`](../wayfinder/map-007-dial-life-and-residents.md), [`../wayfinder/map-008-apple-watch-watch-dial-and-complications.md`](../wayfinder/map-008-apple-watch-watch-dial-and-complications.md), [`../wayfinder/map-010-web-dial-browser-hosting.md`](../wayfinder/map-010-web-dial-browser-hosting.md), [`../wayfinder/map-011-all-weather-adaptation.md`](../wayfinder/map-011-all-weather-adaptation.md). Each section cites the ticket that owns its decision. Reference prototypes: [`../prototypes/015-clean-dial-prototype.html?variant=D`](../prototypes/015-clean-dial-prototype.html) (clean dial), [`../prototypes/024-second-hand-actors/index.html?variant=A`](../prototypes/024-second-hand-actors/index.html?variant=A) (Second-Hand Actors and Rim Cameos), [`../prototypes/029-keeper-vignettes/index.html?variant=A`](../prototypes/029-keeper-vignettes/index.html?variant=A) (Temperature Keeper Vignettes), [`../prototypes/031-artistic-dial-rim/index.html?variant=A`](../prototypes/031-artistic-dial-rim/index.html?variant=A) (Astrolabe & 5-Style Artistic Rim), [`../prototypes/036-hourly-temperature/index.html?variant=A`](../prototypes/036-hourly-temperature/index.html?variant=A) (Thermal Arc & Hourly Temperature Strips), [`../prototypes/041-keeper-carriage/index.html?variant=A`](../prototypes/041-keeper-carriage/index.html?variant=A) (Keeper Carriage Hour-Hand Fusion), [`../prototypes/046-dial-life-theater/index.html?variant=A`](../prototypes/046-dial-life-theater/index.html?variant=A) (Dial Life Theater), [`../prototypes/053-apple-watch/index.html?variant=A`](../prototypes/053-apple-watch/index.html?variant=A) (Apple Watch Dial & Complications), [`../prototypes/067-web-dial/index.html?variant=A`](../prototypes/067-web-dial/index.html?variant=A) (Web Dial Browser PWA), [`../prototypes/074-all-weather-matrix/index.html`](../prototypes/074-all-weather-matrix/index.html) (All-Weather Scenario Matrix).

- **Deployment target**: iOS 15.0 / iPadOS 15.0 / watchOS 11.0 (no watchOS 10 fallback), plus evergreen desktop & mobile browsers for **Web Dial** (Chrome/Edge, Firefox, macOS Safari 16.4+, iOS Safari 16.4+ / iOS 18.4+ PWA Wake Lock).
- **Architecture**: Native Swift / SwiftUI (`ClockCore` + `DialKit` SwiftUI `Canvas` for Apple platforms) and a self-contained static TypeScript + `astronomy-engine` + HTML5 Canvas 2D + Preact workspace in `web/` for **Web Dial** verified against `ClockCore` golden JSON test vectors (§8b). No custom backend.
- **Localization**: English, Simplified Chinese (zh-Hans), Traditional Chinese (zh-Hant).
- **Offline core**: civil time, sun, moon, twilight, and the Chinese calendar need no network.

---

## 1. Dial Aesthetic
*Sources: [ticket 004](../wayfinder/tickets/004-signature-dial-aesthetic.md), [ticket 014](../wayfinder/tickets/014-clean-dial-hands-and-background-encoding.md)*

1. **Archetype**: Contemporary Observatory Instrument. Matte warm-ivory porcelain by day, obsidian at night.
2. **Framing & Artistic Rim**: frameless circular Dial inside a narrow angled metallic **Rehaut** (`0.928R..0.985R`) engraved with 72 astrolabe ticks, 8 cardinal Solar Terms (`冬至`–`立冬` / `WS`–`LD`), and a luminous golden second-hand vernier jewel that rotates live during Time-Scrubbing (`1 revolution = 12 hours`). No case, lugs, or straps. Outside the Rehaut, the surround is pure black (`#000000`) at every hour; in the full-screen color app, a dynamic **Style-Matched Outer Halo** (`0.985R..1.11R`) floats in that black surround without encroaching on the inner Dial:
   - **Observatory**: breathing solar-locked corona / nocturnal aurora ribbons + fine astrolabe orbit with 12 starlight nodes brightening near the sweeping second hand.
   - **Ink Brush**: flowing celadon-indigo shan-shui ink wash arcs + a vermilion chop-seal square tracking the second hand.
   - **Oil Painting**: swirling Starry-Night impasto brushstroke dashes shifting from warm daytime ochre to nocturnal ultramarine.
   - **Art Deco**: rotating stepped brass sunburst rays shimmering around the sweeping second hand.
   - **Bauhaus**: orbiting primary-color architectural arcs (cobalt, vermilion, ochre) + ivory orbital dot.
   - **Restrained severe-weather outer-halo coupling ([ticket 071](../wayfinder/tickets/071-sky-dome-weather-scene-glass-and-rim-all-weather-optics.md))**: all 5 `HandStyle` geometries stay intact; only 4 high-signal extremes subtly modulate the halo: `.storm` dims steady brightness to `0.72×` with a cool violet-white side pulse synced to `GlassLightning`, blizzard / `rimeFog` shifts gently toward icy-silver with slightly brisker flow, severe/blowing `dust` shifts toward muted amber-ochre with softer highlights, and non-storm `gale+` accelerates flow phase `1.4×`. Mild/ordinary weather leaves all 5 styles untouched.
   Widgets, Watch, and StandBy monochrome omit the outer halo so compact surfaces remain edge-to-edge and StandBy stays pure outline.
3. **Chapter Ring and indices**: railroad minute track, applied metallic batons at all 12 hours (double baton at 12), discreet tabular 5-minute numerals `05..60` at all 12 positions. No 1-12 Arabic numerals. Batons carry a BGW9 **Lume** core that activates through twilight.
4. **Color discipline**:
   - Hand bevels: thermally blued steel (day), satin rhodium with BGW9 Lume (night).
   - **Observatory Vermilion**: storm cues, the Return-to-Live pill, the heatwave Thermal Spine band.
   - Muted warm gold: the Sun, the horizon hairline, leap-month prefixes, Solar Term entry days.
5. **Typography**: tabular sans numerals for indices; sans/PingFang for the Gregorian line; Serif (Latin) and Songti (CJK) for the lunar line and Solar Term.
6. **Lighting**: fixed studio key light at ~10:30 elevation casting hand and Keeper shadows. Full-screen only: CoreMotion device-tilt specular glint on hand bevels, off under Reduce Motion.

---

## 2. Main Hands and the Temperature Keeper
*Sources: [ticket 014](../wayfinder/tickets/014-clean-dial-hands-and-background-encoding.md), [ticket 015](../wayfinder/tickets/015-clean-dial-hands-background-prototype.md), [ticket 016](../wayfinder/tickets/016-reconcile-widgets-and-spec-for-clean-dial.md)*

There is no fourth hand. Temperature and condition ride on the three Main Hands and the Keeper.

### 2.1 Hand styles and the Thermal Spine
Hands are bold: hour `0.56R` long (`0.60R` on compact widgets so the pointer tip stays unobstructed past the enlarged Carriage) and `0.064..0.084R` half-width, minute `0.76R` and `0.048..0.064R`, depending on style. The user picks one of five styles in Settings, shared with widgets:

| Style | Look | Where the temperature color sits |
|---|---|---|
| Observatory (default) | Faceted blued-steel Dauphine | Central spine inlay |
| Oil Painting | Impasto umber brushstroke, bristle ridges, painted highlights | Thick painted dab along the stroke |
| Bauhaus | Flat bars, black or cream, square ends | Center bar plus the hour disc and minute end block |
| Ink Brush | Calligraphy stroke with dry-brush gaps | Square red-style seal near the pinion |
| Art Deco | Stepped gold tiers with sunburst engraving | Enamel inlay in the middle tier |

Every style keeps the same information. The temperature band color is:

| Air temperature | Spine color |
|---|---|
| `< 0°C` | glacial frost-silver `#DCEEFF` |
| `0..15°C` | cool ice-blue `#5D9CE6` |
| `15..25°C` | champagne `#D7C49E` |
| `25..32°C` | warm bronze `#D48A45` |
| `> 32°C` | heated vermilion `#D94B30` |

At night a thin BGW9 lume filament runs inside the spine.

In Settings, **Hand Style** offers `Auto Rotate` (default — rotates across all five styles with zero consecutive repeats) or any one fixed `HandStyle`. **Hand Form** offers `Ambient` (default, 随境幻化 — picks a Living Hand form from weather, night, wind, festival, and the active rotation slot), `Classic` (the five `HandStyle` hands above), or any one of the seven **Living Hands** fixed. When either is automatic, **Auto-switch every** (`HandRotationCadence`, shared with widgets) selects the local wall-clock cadence: `Every 15 min`, `Hourly` (default), or `Daily`. `HandStyle` stays independent and continues to dress the Temperature Keeper's pen styling, outer halo, and lower temperature plaque.

### 2.1a Living Hands
Each Living Hand replaces the solid metal or painted blade with many small moving pieces arranged around one continuous **reading line** from the pinion (`0.06R`) to the exact tip (`0.56R` hour / `0.60R` compact, `0.76R` minute), plus a tip marker centered at `len`, so civil time stays legible at a glance. The reading line carries the Thermal Spine color.

- **Orientation & motion**: Outward-walking elements drift along `0.16..0.88 len` with smooth end fades (hour speed is half of minute speed). Upright figures (walkers, cats, branch blossoms) stay upright in world space and mirror horizontally when pointing left (`sin(deg) < 0`); along-axis figures (koi, swallows, train, leaves) align with the hand and flip vertically on the left half (`cos(deg - 90°) < 0`) so roofs and fins never invert.
- **Scale & frost/heat**: Element unit `u = R * 0.050 * (R < 330 ? 1.15 : 1) * k` (`k = 1.0` app, `1.15` widgetFull, `1.35` widgetCompact), with compact widgets drawing 60% as many pieces (`min 2`). Frost rime coats drawn pixels (`sourceAtop`) and adds 5 ice glints; heat casts a blurred copper aura behind the hand envelope. Glowing elements (stars, lanterns, train lamps) use painted gold `#F4D282` with `#6B5021` edges on pale day plates (`darkness < 0.35`) and `.plusLighter` glow on darker plates.
- **Second hand & cap**: Living forms keep the `0.82R` sweep geometry, `0.22R` tail, and §2.3 weather counterweight, matching the shaft, tip ornament (`0.86 len`, `0.022R`), and center cap (`0.050R` + Thermal Spine center disc) to the active form.

| Form | Half-width (h / m) | Reading line | Moving elements (m / h, `v`) | Tip marker | Cap | Keeper seat | Second hand | Minute props |
|---|---|---|---|---|---|---|---|---|
| Marching Crowd (`marchingCrowd`) | `0.070 / 0.060R` | Dashed footpath | 7 / 5 upright walkers (`0.05`); night lanterns, frost hats, heat fans | Leader with pennant at `len` | Round plaza drum | Red lacquer palanquin (`#B2342B`) with carry poles | Flag pole, pennant | No |
| Living Branch (`livingBranch`) | `0.075 / 0.062R` | Tapered bark bough + spine ribbon at `0.30 len` | 3 twigs, 8 seasonal leaves/blossoms swaying with wind; snow pads in snow | Seasonal bud/flower | Tree-stump rings | Woven twig bird's nest | Thin twig, leaf | Yes |
| Wind-Blown Leaves (`windLeaves`) | `0.080 / 0.064R` | Airflow spiral | 12 / 9 spinning seasonal leaves (`0.08`) | Lead leaf | Wind-eye swirl | Curled big-leaf cup | Airflow ribbon, leaf | No |
| Star Stream (`starStream`) | `0.060 / 0.052R` | Constellation polyline | 8 / 6 twinkling stars + 6 drifting stardust motes (`0.06`) | Bright 5-point star (`0.045R`) | Astrolabe disc | Nebula cloud disc ring | Star thread, comet | No |
| Koi & Swallows (`koiStream`) | `0.065 / 0.058R` | Sinuous water ribbon | Wet/night: 4 / 3 koi (`0.04`) + ripples; dry day: 5 / 4 swallows (`0.06`) | Lead koi / swallow | Lily pad | Lotus-leaf boat | Ripple line, fish | No |
| Pangmi Cat Parade (`pangmiParade`) | `0.072 / 0.062R` | Wavy yarn strand | 3 / 2 upright cats (`0.03`) + paw dots | Brass bell | Yarn ball | Woven yarn basket | Yarn strand, feather | Yes |
| Brass Express (`brassExpress`) | `0.064 / 0.054R` | Twin rails + sleepers | Locomotive at `len` + 4 / 3 cars, turning wheels, smoke (`0.25`), night lamps | Locomotive lamp | Turntable | Open observation car with brass railings | Thin rail, signal lamp | Yes |

**Ambient selection (`HandForm.ambient`, first match wins · [ticket 073](../wayfinder/tickets/073-dial-companions-minute-props-and-living-hands-weather-rules.md)):**
1. `.storm`, `.hail`, or severe/blowing `dust` → `brassExpress`
2. `.snow` or `rimeFog` (including blizzards) → `livingBranch`
3. `.rain` (including drizzle & `.freezingRain`) or `.mist` → `koiStream`
4. Dry high wind (`wind >= 29 km/h` or `gust >= 50 km/h`, non-snow, non-severe-dust) → `windLeaves`
5. Lunar/Solar-Term festival (`DialFestival`) → `marchingCrowd`
6. Real night (`sunAltitude < -3°`): clear or partly cloudy without heavy haze/dust (or offline) → `starStream`; otherwise periodic deterministic pick from `[brassExpress, pangmiParade, marchingCrowd]`
7. Day: periodic deterministic pick from `[livingBranch, marchingCrowd, pangmiParade, koiStream, brassExpress]`

**Living Hand weather adaptations ([ticket 073](../wayfinder/tickets/073-dial-companions-minute-props-and-living-hands-weather-rules.md))**: `LivingHandPainter.wet` covers `.rain || .storm || .mist` so `koiStream` stays aquatic in storms; manually pinned `windLeaves` adds frosty snow edges during `.snow` and muted dry ochre tones in heavy `dust`; `marchingCrowd` walkers carry tiny umbrellas in `.rain`/`.storm` and snow caps in `.snow`. The slot pick keys on `HandRotationCadence.slot(for:timeZone:)` (`Every 15 min`, `Hourly` default, or `Daily` in local time) without `castSeed`, using a per-cycle permutation that never repeats back-to-back slots so the app and widgets always show the same form and style within each slot. Minute-Hand Living Props appear only on forms with a physical line/branch/rail (`livingBranch`, `pangmiParade`, `brassExpress`).

### 2.2 Temperature Keeper & Keeper Carriage (hour hand)
A small automaton figure rides inside a style-native **Keeper Carriage** (**Variant A: Tourbillon Gimbal**) welded into the Hour Hand's load-bearing mid-section at `0.38R` (`0.34R` on compact widgets), leaving the sharpened Hour Hand tip cleanly exposed out to `0.56R` (`0.60R` compact).

- **Two-pass depth & physical watch stack**: Rendered together on the Hour Hand layer (beneath the solid Minute Hand and Weather Second Hand so hourly crossings cast authentic physical depth): `Hour Hand blade → Carriage rear cradle & blade joinery → Temperature Keeper (with contact shadow strictly inside the Carriage seat) → Carriage front lip (overlapping bottom 15%..20% of shoes/hem) & integrated lower temperature plaque (at lipY + 0.31 * size) → over-lip sitSwing swinging legs`.
- **5-style craft assimilation**: Each `HandStyle` builds its own Carriage geometry (Observatory tourbillon gimbal + BGW9 Lume pip, Ink Brush calligraphic bough/cloud + vermilion seal, Oil Painting impasto tray, Art Deco stepped brass/enamel alcove, Bauhaus geometric disc socket at `0.38R`) and adapts `KeeperRenderer.Pen` outlines/shading while preserving instant 7-outfit color legibility. Frost rime and heat aura wrap continuously across both blade and Carriage.
- **Gravity self-leveling & integrated plaque**: Hangs upright under gravity (`0°` baseline) with calm ±0.8° live sway, ±14° damped pendulum tilt during bezel Time-Scrubbing (settling over 0.65 s), and a crisp 2–3% seat dip + ±4° damped rebound on direct Keeper taps (`0°` static on `.still`, `.snapshot`, and `mono`). Air temperature (`-6°` / `--°`) sits inside a horizontal micro-plaque cast beneath the front lip (`0.76 * size × 0.30 * size`, hidden on `.widgetCompact`). StandBy `mono` renders crisp white-on-black outlines only.
- **Rotating Hour-Hand Residents**: Five residents share the Carriage and all 7 feels-like temperature outfits (hats perch with ear clearance; `<= -5°C` switches to species snow-sculptures): **Temperature Keeper** (`40%`), **Pangmi Cat** (`15%`), **Little Bear** (`15%`), **Little Fox** (`15%`), and **Little Rabbit** (`15%`). Shifts rotate deterministically every hour by `castSeed ^ epochHour` (never repeating the same animal back-to-back, shared automatically with widgets via `epochHour`), and long-pressing the Carriage (`0.45 s`) or pressing `k` swaps residents immediately in live app mode.
- **Expanded Personified Moods (19 Vignettes), Climate Accessories & All-Weather Baseline Kinematics ([ticket 072](../wayfinder/tickets/072-keeper-residents-props-and-vignettes-all-weather-dynamics.md), [ticket 074](../wayfinder/tickets/074-all-weather-scenario-matrix-interactive-prototype.md))**: Extends the 16-vignette repertoire (`peekBehind`, `sing`, `boredSleep`, `readBook`, plus the original 12) with 3 widget-friendly climate vignettes: **`wipeGlass`** (wiping a soft arc across a fogged/overcast crystal), **`braceHat`** (holding hat brim/ears into `wind >= windy`, blizzard, or blowing dust), and **`warmHands`** (rubbing hands with warm breath puffs at `feelsLike <= 5°C`, or snowman snow-pat). Baseline posture extends beyond `.storm`: non-storm high wind (`wind >= 29 km/h` or `gust >= 50 km/h`) adds downwind lean (`0.08–0.16 rad`), fluttering scarf/rabbit-ears/fox-tail, and wider Carriage swing (`gale+` enters braced hat-steady stance); blizzards and deep freeze (`<= -10°C`) add gentle cold shiver, with mouth breath puffs extended to all non-snowman residents at `feelsLike <= 2°C`; oppressive mugginess (`dewPoint >= 18.3°C`, `feelsLike >= 26°C`) deepens `summer` sweat and speeds `melting` fanning `1.3×`; dense mist/rime fog adds curious peering. During `.rain`/`.storm`, the held umbrella tilts with wind, pops canopy splash glints, shakes off periodically, and ducks on lightning; `.melting` hides hat-top heat waves whenever holding an umbrella and supports blink, drowsy, sing, and `hatTip`.

**Outfit and figure, from feels-like temperature (体感).** People dress for how cold it feels, so wind chill and humidity decide the outfit. The label under his feet still shows the air temperature.

| Feels like | Keeper |
|---|---|
| `<= -5°C` | Snowman: two snowballs, carrot nose, top hat with vermilion band, cobalt scarf, twig arms |
| `-5..5°C` | Parka: knee-length red quilted down parka, fur-trimmed trapper hat with ear flaps, thick striped scarf, white mittens, red cheeks, gritted frown, breath fog; stamps his feet and shivers hard |
| `5..13°C` | Bundled: knit beanie with pom-pom, vermilion scarf, buttoned blue coat with full sleeves and mittens, rosy cheeks; shivers |
| `13..22°C` | Content: linen cap, sage vest, bare arms, smiling |
| `22..30°C` | Summer: yellow T-shirt with short sleeves, blue shorts, red sun cap, one sweat bead |
| `>= 30°C` | Melting: tilted straw hat, flushed cheeks, panting, flying sweat beads, wiping brow, folding fan, heat shimmer |
| Offline / stale | Content Keeper with coat, cap, and label in muted gray, label `--°` |

### 2.2a The whole dial feels the temperature
Beyond the Keeper, the plate, the hour markers, and the hands all follow the same feels-like value. Two intensities drive them: frost builds from 10°C to full at -5°C, and heat builds from 22°C to full at 33°C. Stale data fades both, like the spine.

| Element | Cold | Hot |
|---|---|---|
| Plate | Tinted ice blue (navy at night); white rime at the rim; fern frost crystals growing inward, longer the colder it is | Tinted apricot (ember brown at night); copper glow at the rim; wavy heat-shimmer columns rising up the dial |
| Hour markers | Steel cooled toward ice blue, a snow cap along each baton, icicles hanging from the lower end (a second, shorter one below -2°C) | Steel heated toward copper with an orange glow; a bead of molten metal swells and drips off each baton every ~3 s |
| Hour and minute hands | Rime coating, white frosted edges, ice glints, two icicles hanging straight down under gravity | Orange heat aura behind each hand |

Spine color bands (§2.1) also use feels-like. Monochrome (StandBy night) draws none of this.

Widgets draw the same effects, bolder so they read at a glance: frost crystals, icicles, and hand rime are 1.6x on Large / Extra-Large and 2.4x on Small / Medium, with fewer, longer crystals (30 and 18 instead of 44), one icicle per marker, and a 35% stronger plate tint.

**Props & climate accessories, from condition + Atmospheric Profile ([ticket 070](../wayfinder/tickets/070-atmospheric-profile-data-model-and-air-quality-contract.md), [ticket 072](../wayfinder/tickets/072-keeper-residents-props-and-vignettes-all-weather-dynamics.md), [ticket 074](../wayfinder/tickets/074-all-weather-scenario-matrix-interactive-prototype.md))** (layered on any outfit across all 5 Hour-Hand Residents):

| Condition / Atmospheric Profile | Prop / Accessory |
|---|---|
| Rain / Drizzle / Freezing Rain (`wind < gale` & `gust < 50`) | `.umbrella` (gentler sway in drizzle; thin icy rim highlight in `.freezingRain`, including `.snowman`) |
| Hail (`precipitation.phase == .hail`) | `.hailShield` — braced low-held dark reinforced umbrella with bouncing white hail flecks on the canopy |
| Non-hail Storm, or Rain with `wind >= gale` / `gust >= 50 km/h` | `.umbrellaInsideOut` — startled pose with inverted canopy and vermilion shock lines |
| Snow / Sleet | `.snowDusting` on hat/head (`.snowman` tilts top hat slightly in gale/sandstorm) |
| Clear, **daytime** (`sunAltitude > -0.833°`), `feelsLike > 25°C`, no heavy haze/dust | `.sunglasses` (strictly never worn at night) |
| Moderate/Heavy Haze (`haze >= moderate`) or any Dust (`dust >= light`) | Orthogonal **`wearsMask`** accessory across all 5 residents (compact pale-gray/cream mask with dual-polarity hairline edge stroke so `littleRabbit`/`.snowman` stay crisp on Widgets & Watch; snowman pulls scarf over carrot nose). Coexists with umbrella/snowDusting; suppresses `sing`, `warmCup`, `popsicle` |
| Partly Cloudy, Overcast, Mist (clean air) | `none` |

When rain meets the `.melting` outfit, the umbrella replaces the folding fan and hides hat-top heat waves (retaining subtle temple sweat). When `.dust` and thermal heat tint coincide on the Dial plate, their warm plate tint caps via `max(heatMix, dustMix)` instead of stacking additively.

Z-order: the Keeper draws above the Dial Printing. Between roughly 5 and 7 o'clock he passes over the printed date, the same way the hands do, with a cast shadow.

### 2.3 Weather Second Hand (full-screen app only)
Slim second hand that sweeps smoothly while something pushes it (§2.4), and ticks once a second when the clock is throttled (Low Power Mode, Reduce Motion, serious thermal state, or always-on on battery). Its sculpted counterweight and tip encode the condition:

| Category | WMO `weather_code` (29 codes + decade fallback) | Counterweight / tip ([ticket 070](../wayfinder/tickets/070-atmospheric-profile-data-model-and-air-quality-contract.md), [ticket 073](../wayfinder/tickets/073-dial-companions-minute-props-and-living-hands-weather-rules.md)) |
|---|---|---|
| Clear | `0, 1` | warm-gold solar disc (subtle matte sand-gold tint on heavy `dust`) |
| Partly Cloudy | `2` | brushed silver ring |
| Overcast | `3` (and unrecognized non-decade codes) | silver ring with filled core |
| Mist / Fog | `45, 48` (`4x` fallback) | three fine mist bars, frosted fading tip |
| Rain (incl. Freezing Rain) | `51..57, 61..67, 80..82` (`5x/6x/8x` fallback) | cobalt droplet, cobalt tip bead (icy-silver inner highlight for `.freezingRain`) |
| Snow / Sleet | `71..77, 85, 86` (`7x` fallback) | six-point frost crystal |
| Storm (incl. Hail & `97`) | `95, 96, 97, 99` (`9x` fallback) | vermilion split bolt, vermilion tip bead (icy-silver inner highlight for `.hail`) |
| Offline | none | neutral round balance |

### 2.4 Who moves the hands (**Dial Companions**)
*Sources: [ticket 020](../wayfinder/tickets/020-second-hand-actor-roster-and-motion-archetypes.md), [ticket 021](../wayfinder/tickets/021-randomization-cadence-context-weighting-and-handoffs.md), [ticket 022](../wayfinder/tickets/022-controls-accessibility-and-zero-chrome-interaction.md), [ticket 023](../wayfinder/tickets/023-rim-cameo-playbook-and-actor-interactions.md), [ticket 024](../wayfinder/tickets/024-canvas-legibility-visual-prototype.md), [ticket 025](../wayfinder/tickets/025-reconcile-spec-and-dialkit-architecture-contract.md)*

The hands never move on their own. In the full-screen app (when the **Dial Companions** toggle in Settings is enabled, default On):

| Hand | Moved by |
|---|---|
| Second | A rotating cast of **Second-Hand Actors** (10 resident + 3 rare) spanning 6 distinct motion archetypes: **Rim Runner**, **Hand Rider**, **Front Tower**, **Track Glider**, **Tiny Crew**, and **Elemental Force**. Every actor is rendered in pure SwiftUI `Canvas` procedural vectors (**Variant A: Illustrated**) strictly inside the `0.58R..0.89R` outer stage band, keeping clear of the **Temperature Keeper** (`0.47R`) and **Dial Printing**. |
| Minute | Jumps once a minute instead of creeping. One of 13 **Minute-Hand Movers** triggers the `:00` jump (~28% damped bounce settling in `0.9 s`) inside the `56s..6.5s` exclusive window via five physical archetypes (**Sky Swoop**, **Baton Leap**, **Sky Drop**, **Breeze Push**, and **Horological Strike**), rotated every minute with a 3-minute cooldown and solar/weather/seasonal/quarter-hour weighting. |
| Hour | **The Keeper** walks it along: he takes a step (hop, lean, lifted shoe) each time the minute hand jumps. |

#### Second-Hand Actor Roster
- **10 Resident Actors**:
  - **Field Mouse** (*Rim Runner*, rim-grounded): classic wheel-running mouse pushing the hand from behind.
  - **Puffing Wind Cloud** (*Elemental Force*, gravity-upright): puffed-cheek cloud blowing dashed gusts and tumbling leaves (no leaves in rain or snow).
  - **Lantern Firefly** (*Front Tower*, tangent-aligned, dusk/night affinity): flies ahead pulling the hand tip via a warm luminous thread.
  - **Ant Relay Crew** (*Tiny Crew*, rim-grounded, daytime affinity): 3-4 tiny ants marching in sync along the inner rim hoisting the outer shaft.
  - **Origami Paper Boat** (*Track Glider*, tangent-aligned, rain/overcast affinity): folded white paper boat sailing at the leading edge with subtle wake ripples.
  - **Paper Airplane** (*Front Tower*, tangent-aligned, clear/breezy affinity): gently banking paper dart ahead of the tip towing a dashed slipstream.
  - **Star-Rolling Scarab** (*Rim Runner*, rim-grounded, dusk/night affinity): indigo-black beetle walking backward to roll a glowing golden orb against the hand.
  - **Tightrope Acrobat** (*Hand Rider*, gravity-upright, all-weather): top-hatted miniature automaton balancing atop the hand with a flexing pole.
  - **Clockwork Mini Train** (*Track Glider*, rim-grounded, all-weather): brass-and-blued-steel micro locomotive plus one carriage puffing fading white smoke rings.
  - **Pond Koi** (*Track Glider*, tangent-aligned, day and night): vermilion-and-ivory koi gliding along the outer ring with delicate water ripples.
- **3 Rare Surprise Actors**:
  - **Shy Little Ghost** (*Elemental Force*, gravity-upright, nocturnal rare): translucent milk-white ghost floating behind the hand, occasionally tilting its head or peeking shyly.
  - **Mini Comet** (*Elemental Force*, tangent-aligned, nocturnal rare): warm-gold comet core leading the hand with a fine stardust arc and twinkling motes.
  - **Jade Rabbit** (*Rim Runner*, rim-grounded, full moon / Mid-Autumn / nocturnal rare, ~2% daytime ultra-rare): white rabbit bounding along the inner rim, nudging the hand forward.

#### Visual Contrast, Orientation, and Three-Zone Minute Timeline
- **Dual-polarity edge contrast**: pale plates (`darkness < 0.5`) apply a subtle dark ink hairline edge (`rgba(31, 36, 45, 0.42)`) so light figures never melt into warm-ivory porcelain; obsidian night plates (`isDark`) apply a light rim stroke (`rgba(218, 228, 244, 0.68)`) or warm self-glow. Compact iPhone dials (`R < 330`) retain the optical scale boost (`u = 0.095R` vs `0.075R`).
- **Orientation rules**: Rim-grounded actors plant feet toward the inner rim (inverting across 12 o'clock); tangent-aligned flyers/swimmers face clockwise travel; gravity-upright figures remain vertically upright like the Keeper.
- **Disjoint three-zone timeline**:
  - `56s..6.5s`: **Minute-Hand Mover** exclusive (`MinuteMoverDirector`; `57.2s..5.0s` for `watchmakerMallet`).
  - `8s..11s` *(shift-change minutes only)*: 3-second **Second-Hand Actor** relay handoff (1.5s outgoing fade/exit, 1.5s incoming smooth entry; second hand never pauses).
  - `12s..50s`: **Rim Cameo** exclusive window.

#### Randomization, Weighting, and Rim Cameos
- **Freshness & determinism**: `DialFrame.castSeed: UInt64` keeps `DialRenderer` 100% deterministic for any frame. `ClockModel` mints a fresh seed on cold launch and whenever returning from background after `> 30 s`, remembering the prior actor so consecutive looks never immediately repeat.
- **Desk cadence, true weather exclusions & weighting ([ticket 073](../wayfinder/tickets/073-dial-companions-minute-props-and-living-hands-weather-rules.md))**: each shift lasts a seeded `2...4` whole minutes with a **minimum 4-shift cooldown** per resident actor. Replace the old unconditional `1.0x` floor with strict weather gates while always keeping `>= 3–4` hardy actors eligible: severe hazards (`.storm`, `.hail`, `wind >= gale`, blizzard `snow + windy+`, severe/blowing `dust`) exclude `firefly`, `paperPlane`, `acrobat`, `ants`, `scarab`, `jadeRabbit`, and `comet` (snow/blizzard also excludes `paperBoat` and `koi`, retaining `wind`, `miniTrain`, `mouse`, `ghost`); any precipitation excludes `firefly`, `paperPlane`, `comet`; heavy haze/dust excludes `comet` and `jadeRabbit`. Puffing Wind Cloud switches particulates by climate (leaves in dry wind, snowflakes in snow/blizzard, sand grains in dust, clean streaks in rain/storm). Eligible residents start at `1.0x` and boost to `2.5x–3.0x` on context matches; wind `>= 20 km/h` or storm boosts **Puffing Wind Cloud** to **~50% draw share**. Offline weather drops weather gates cleanly. Nocturnal rare pool holds **10%–12%** per shift (`~25%` **Jade Rabbit** on full moon / Mid-Autumn when sky is clear).
- **8 Rim Cameo vignettes** (`12s..50s`, duration `10s..28s`, seeded **~40% per minute**, guarded to **max 2 consecutive cameo minutes** and **max 4 consecutive quiet minutes**, strictly **<= 1 active cameo** and **<= 4 multi-piece elements**):
  1. **Stalking Cat** (day ginger tabby / night glowing-eye black cat): chases **Field Mouse** (pounce, miss, retreat) or crouches along the rim swatting once at **Pond Koi** ripples and shaking its wet paw.
  2. **Dragonfly / Butterfly Escort** (daytime): glides in from the rim, paces the actor, dips near the hand, and arcs away.
  3. **Rim Shooting Star / Companion Fireflies** (nighttime): hairline warm-gold shooting star or up to 3-4 drifting fireflies.
  4. **Seasonal Drift** (offline 24 Solar Terms): up to 4 spring blossoms, summer dandelion puffs, autumn maple/ginkgo leaves, or winter frost stars.
  5. **Origami Crane Companion**: tiny white paper crane briefly pacing origami/miniature actors.
  6. **Baton Hitchhiker**: miniature ladybug or snail resting on an upcoming hour baton as rim-grounded actors hop, puff smoke, or step past.
  7. **Raindrop Ripple**: 1-2 concentric water ripples ahead of the sweeping hand during rain or with aquatic actors.
  8. **Festival Sky Lantern** (offline lunar calendar: Lunar New Year, Lantern Festival, Mid-Autumn, Winter Solstice): single warm miniature sky lantern drifting gently along the outer rim.
- **Rim Cameo weather gates & actor coupling ([ticket 073](../wayfinder/tickets/073-dial-companions-minute-props-and-living-hands-weather-rules.md))**: `ripple` covers both `.rain` and `.storm`; `escort`, `crane`, `hitchhiker`, and `lantern` suppress in storms, hail, `gale+`, blizzards, and severe dust; `nightSpark` requires clear/partly-cloudy nights without mist, moderate/heavy haze, or dust; `seasonal` drifts snowflakes in snow/blizzard and sand grains in dust. Actors display compact micro-reactions while anchored to true civil second-hand angle, with a brief `0.3 s` startled flinch during `GlassLightning`.

#### Minute-Hand Mover Ensemble (13 Movers, 5 Archetypes · weather-gated [ticket 073](../wayfinder/tickets/073-dial-companions-minute-props-and-living-hands-weather-rules.md))
- **Sky Swoop** (`56s..60s` rim flight -> `0.68R` perch `0s..3.5s` -> `3.5s..6.5s` exit): **Tree Sparrow** (day), **Little Owl** (night), **Flying Squirrel** (night) — all 3 excluded in `.storm`, `.hail`, blizzard, `gale+`, and severe/blowing `dust`; **Origami Crane** (all hours, festival boost, excluded in severe hazards); **Monarch Butterfly** (daytime `clear`/`partlyCloudy` dry `feelsLike >= 12°C`, `wind < windy`, dust-free).
- **Baton Leap** (`56s..59.4s` coil on previous minute mark `0.84R` -> `59.4s..60s` leap onto `0.68R` -> `3.5s..6.5s` hop off): **Rain Tree Frog** (rain/mist/summer boost, excluded in `.snow`, `.storm`, `.hail`, heavy `dust`, and `feelsLike < 4°C`); **Brass Cricket** (all hours, autumn / Observatory / Art Deco boost).
- **Sky Drop** (`56s..60s` vertical gravity drop from `+0.24R` above tip -> `:00` impact/splash/spark on `0.70R` -> `3.5s..6.5s` fade): **Heavy Raindrop** (rain/storm/mist boost + rare offline dew, excluded in `.snow`), **Puff Snowball** (snow/frost/winter boost), **Falling Starlight** (strictly clear/partly-cloudy nights with no mist, moderate/heavy haze, or dust).
- **Breeze Push** (`56s..60s` counter-clockwise tangent sweep `tipDeg - 38° -> tipDeg` -> `0s..3.5s` tip swirl -> `3.5s..6.5s` curl away): **Dandelion Parachute** (day/dusk dry weather, excluded in `.rain`, `.snow`, `.storm`, `.freezingRain`, and heavy `dust`), **Seasonal Leaf Gust** (all hours, 24 Solar Terms botanicals, wind/storm boost).
- **Horological Strike** (`57.2s..59.6s` appear at `0.73R, tipDeg - 14°` -> cock & strike `:00` with golden acoustic ring -> `3.2s..5.0s` fade): **Watchmaker's Mallet** (all hours, `4.5x` weight on quarter hours `:00`, `:15`, `:30`, `:45`).
- Every severe state retains `>= 3` coherent movers. Deterministic every-minute selection via `DialFrame.castSeed` with a **3-minute anti-repeat cooldown**. Tapping the live Minute Hand outer shaft (`0.48R..0.78R`) or pressing `m` summons an immediate `4.2 s` preview visit (`2.0 s` debounce) with a `1.35°` damped micro-nudge at `1.4 s` impact (Keeper Carriage hit target retains priority when hands overlap).

#### Dial-Wide Rain Sheltering & Minute-Hand Living Props
- **Rain & Storm Second-Hand Actor Mini Umbrellas ([ticket 073](../wayfinder/tickets/073-dial-companions-minute-props-and-living-hands-weather-rules.md))**: During `.rain` **and `.storm`** (including `.freezingRain` with a subtle ice rim highlight and wind-braced tilt in storms/hail), five character/terrestrial Second-Hand Actors carry bespoke mini umbrellas while sweeping — `.mouse` (emerald lotus-leaf umbrella), `.ants` (clover rain canopy), `.acrobat` (red-and-white miniature parasol), `.ghost` (translucent sky-blue mini umbrella), and `.scarab` (red mushroom umbrella). Aquatic, vehicle, and elemental actors stay bare.
- **Minute-Hand Living Props** (**Variant A: Storybook Horology**, full-color live app only, at most 1 active · [ticket 073](../wayfinder/tickets/073-dial-companions-minute-props-and-living-hands-weather-rules.md), [ticket 074](../wayfinder/tickets/074-all-weather-scenario-matrix-interactive-prototype.md)):
  - **Sunny Laundry (`.laundry`)**: On `.clear`/`.partlyCloudy` days (`sunAltitude > 8°`, `feelsLike >= 8°C`, `wind < 29 km/h` and `gust < 45 km/h`, `mugginess != .oppressive`, no moderate/heavy haze or dust), 3 miniature wooden clothespins (post-blade pass) clip 3 gravity-vertical swaying garments (`0.068R` scale, chosen per hour from tee, striped sock, checkered towel, overalls shorts, floral handkerchief) along the lower tapered edge of the Minute Hand at `0.27R`, `0.40R`, `0.53R`, swaying with `windSpeed`.
  - **Complementary Props**: `.rainBeads` (`.rain` incl. drizzle & `.freezingRain` ice glint, plus `.mist`/`rimeFog`), `.frostIcicles` (calm/breezy `.snow` with `wind < windy` or dry sub-freezing frost `feelsLike <= 0°C`: thin top-edge snow tuft + 3 tiny translucent hanging icicles), `.windChime` (dry daytime `12 km/h <= wind < gale` and `gust < 50 km/h`, no severe dust; celadon glass `fūrin` at `0.42R`), and `.duskLantern` (`sunAltitude < 4°` dry dusk/night, `wind < windy`, no severe dust; warm paper lantern at `0.44R`). Suppressed in `.storm`, `.hail`, and blizzards.
  - **Avoidance**: Visible only on **Classic**, **Living Branch**, **Pangmi Cat Parade**, and **Brass Express** hand forms (forms with a physical blade, bough, yarn strand, or rail to hang from), on near-horizontal minute angles (`|sin(minuteDeg)|` fades across `0.55..0.68`, full on `8..22` & `38..52` min), strictly inside `7s..55s` (disjoint from Minute-Hand Movers), fading across `18°..28°` Hour-Hand crossings and whenever intersecting the Dial Printing rect.

Night means the Sun is more than 3° below the horizon, so nocturnal actors and movers keep real solar hours even with Always Dark on.

#### Temperature Keeper Vignettes
*Sources: [ticket 026](../wayfinder/tickets/026-keeper-vignette-repertoire-and-micro-props.md), [ticket 027](../wayfinder/tickets/027-keeper-pacing-randomization-and-event-priority.md), [ticket 028](../wayfinder/tickets/028-keeper-tap-interaction-widgets-and-suppression.md), [ticket 029](../wayfinder/tickets/029-keeper-vignettes-interactive-prototype.md), [ticket 030](../wayfinder/tickets/030-reconcile-keeper-spec-and-dialkit-contract.md)*

Between minute-hand steps, the **Temperature Keeper** breathes, blinks naturally, and performs a randomized repertoire of 12 context-aware **Keeper Vignettes** (**Variant A: Expressive Automaton**) strictly inside the `0.75 * keeperSize` PrintingPlacement clearance circle without ever obscuring his feels-like outfit or air-temperature number:

- **Posture transformations (universal)**: **Sit & Swing Legs** (sits directly on the hour hand with angle-adaptive drop `size * (0.14 + 0.06 * |sin(hourDeg)|) * sit` so 3h/9h sits deeply while 12h/6h stays clear of the temperature number), **Big Stretch & Yawn**, **Cheerful Sway Dance**, and **Lean & Peer**.
- **Outfit- and weather-aware micro-props** (dual-polarity hairline strokes matching pale porcelain day and dark obsidian night): **Warm Cup Sip** (`.parka`, `.bundled`, chilly mornings; terracotta mug + 2 steam wisps), **Snowball Juggle** (`.snowman`, snowy weather), **Brass Spyglass** (`.content`, `.bundled`, `.offline`, clear day/night), **Popsicle & Mop Brow** (`.summer`, `.melting`), and **Umbrella Rain Play** (rain `.umbrella` held on the right `cx = +0.18`, tilting right while extending the free left hand to catch 2 bouncing droplets).
- **Circadian & top-of-hour rituals**: **Late-Night Doze** (`sunAltitude < -3°`; drowsy nods + 2 faint floating `z`s + startled wake), **Stargaze** (clear night), and **Top-of-Hour Hat Tip** (`:00`, `2.5 s` celebratory hop and hat tip; hatless outfits wave both arms).
- **Snowman substitutions, prop coexistence & all-weather vignette gates ([ticket 072](../wayfinder/tickets/072-keeper-residents-props-and-vignettes-all-weather-dynamics.md), [ticket 074](../wayfinder/tickets/074-all-weather-scenario-matrix-interactive-prototype.md))**: Snowman replaces leg postures with a cozy downward squish (`0.08 * size * sit`) + gentle side rock & hat tilt, upper-snowball twist-hop dance, and hat-sliding-over-eye doze. During severe hazards (`.storm`, `.hail`, `wind >= gale`, blizzard, severe/blowing `dust`), disable leisurely/outdoor vignettes (`sitSwing`, `stretch`, `dance`, `readBook`, `sing`, `popsicle`, `warmCup`, `spyglass`, `stargaze`, `peekBehind`, `boredSleep`, `doze`), leaving climate-matched bracing/vignettes (`braceHat`, `peer`, `warmHands`, `snowball`) and direct tap reactions. While `wearsMask` is active, suppress `sing`, `warmCup`, and `popsicle`. Gate `spyglass`/`stargaze` to clear/partly-cloudy fog-free skies with air quality better than `haze.moderate`/`dust.light`; gate `readBook` to dry, `< windy`, dust-free weather; gate `rainPlay` strictly to mild liquid `.rain`/`.drizzle` (excluding `.freezingRain`, `.hail`, `.storm`). All 3 new climate vignettes (`wipeGlass`, `braceHat`, `warmHands`) are `isWidgetFriendly = true`. Rain `.umbrella` filters out two-handed props (Warm Cup, Brass Spyglass); `.melting` tucks its folding fan away during Popsicle / Mop Brow; `.offline` retains non-weather vignettes.
- **Pacing, randomization, cross-hand glances & 6-level preemption**: Driven deterministically by `DialFrame.castSeed` with `8–16 s` quiet intervals (`~1.5 s` first-glance opener on cold launch or `>30 s` background return), `5–7 s` vignette envelopes (`0.7 s` smoothstep ease-in/out), 3-cycle anti-repeat cooldown, and `1.0x` / `2.5x` context affinity weighting. Subtle glances follow landing minute-hand birds (`0s..1.2s`) and ~35% of passing **Second-Hand Actors** (`< 18°`). Preemption priority: (1) storm `GlassLightning` `0.3 s` startle > (2) direct Keeper tap hop & vignette advance > (3) `:00` Hat Tip > (4) every-minute step (`0s..0.9s`, with `59.4s..60.0s` smooth stand-up before stepping) > (5) scheduled **Keeper Vignette** > (6) ambient breathing/blinking.

Full-color Home Screen widgets (`.snapshot`) deterministically sample context-eligible static **Keeper Vignettes** per timeline entry (no Second-Hand Actors, Rim Cameos, or minute-hand visitors); StandBy Night Mode (`.monochrome`) and tinted `.vibrant` / `.accented` widgets render a clean standing outline only. Toggling **Dial Companions** off in Settings hides all second-hand actors, cameos, and minute-hand visitors while returning the Temperature Keeper to a calm standing pose. Reduce Motion, Low Power, thermal throttling, unplugged 1 Hz battery throttle (`.still`), and Time-Scrubbing preview (`isPreview`) similarly keep the Keeper standing calmly while the hands keep exact time. Always Dark never alters real solar night hours (`sunAltitude < -3°`). The date placement uses the settled hand angles, so it never hops during a bounce.

### 2.5 Motion
- Weather changes cross-fade the Keeper outfit and prop over ~0.6s. Spine color tweens over the same window.
- Reduce Motion: instant swaps, no heat shimmer, no glint.

---

## 3. Sky Dome: Sun, Moon, Day/Night
*Sources: [ticket 006](../wayfinder/tickets/006-celestial-sun-moon-day-night.md), [ticket 014](../wayfinder/tickets/014-clean-dial-hands-and-background-encoding.md), [ticket 015](../wayfinder/tickets/015-clean-dial-hands-background-prototype.md), [ticket 016](../wayfinder/tickets/016-reconcile-widgets-and-spec-for-clean-dial.md)*

1. **Day/Night Transformation**: the whole Dial follows instantaneous solar altitude $a_\odot(t)$ from the ephemeris engine.
   - `>= +12°`: warm-ivory porcelain.
   - `+12° → 0°`: golden hour. Dawn (`da/dt > 0`) leans pale rose-gold, dusk leans warm amber.
   - `0° → -6°` (civil twilight): ink flips light at `-2.2°..-3.1°` (smoothstep `0.36..0.52` of the band), plate polarity crosses at `-2.3°..-3.7°`, Lume fades in. Ink always flips before the plate goes dark, so text never turns muddy.
   - `-6° → -12°` (nautical): slate-indigo, full Lume.
   - `<= -12°`: obsidian plate, `#000000` surround.
   - **Full-altitude weather cooling & air-quality plate tints ([ticket 071](../wayfinder/tickets/071-sky-dome-weather-scene-glass-and-rim-all-weather-optics.md), [ticket 074](../wayfinder/tickets/074-all-weather-scenario-matrix-interactive-prototype.md))**: weather cooling extends smoothly beyond `>= +12°` into golden hour (`0°..12°` at `0.75×`) and civil twilight (`-6°..0°` at `0.50×`) without crossing into night polarity: overcast/rain/mist `0.18`, snow `0.16` (blizzard `0.26`), storm `0.30`. Restrained `1 - desaturation`-scaled atmospheric shifts apply on top (clamped to protect hand and Dial Printing contrast): `haze` mixes day plates toward slate-taupe `0xD5D0C5` (`<= 0.28`; night floor `0x161A22`); `dust` mixes day plates toward matte ochre `0xDFC396` (`<= 0.34`; night `0x221A12`), capped with `ThermalDecor` heat via `max(heatMix, dustMix)`.
2. **Horizon, orbit & atmospheric occlusion ([ticket 071](../wayfinder/tickets/071-sky-dome-weather-scene-glass-and-rim-all-weather-optics.md))**: a gold hairline horizon spans 9h (East) to 3h (West) at `CY`, `±0.72R`. Sun and Moon glide on an open `0.58R` orbit: rising left, culminating toward 12, setting right. Bodies below the horizon dim to 22% of their weather-attenuated alpha. Rather than erasing astronomy in severe weather, celestial discs attenuate smoothly: `0.95` in `clear`/`partlyCloudy`, `0.40–0.55` in `overcast`/`mist`/`rain`/`snow`/`haze.moderate`, and `0.22–0.28` in `storm`/`heavy` precip/`rimeFog`/`haze.heavy`/`dust.heavy`. `GlassSun`, `GlassGoldenHour`, `GlassStars`, and `GlassMoonlight` multiply by atmospheric transmittance (`0–0.2` in heavy haze/sandstorms).
3. **Sun**: muted-gold disc `0.042R` with a soft corona (warmed slightly in light haze/dust).
4. **Moon**: same size, true observer-local orientation $\theta_{\text{zenith}} = \chi - q$, dark-slate earthshine on the unlit limb. Settings toggle for traditional upright orientation.
5. **Printing rule**: any Sun or Moon whose disc overlaps the date printing, wherever it currently sits (§5.1), fades to 0% while there.
6. **Visible weather (All-Weather Optics · [ticket 071](../wayfinder/tickets/071-sky-dome-weather-scene-glass-and-rim-all-weather-optics.md), [ticket 074](../wayfinder/tickets/074-all-weather-scenario-matrix-interactive-prototype.md))**: the current condition and **Atmospheric Profile** draw across the dial on the app and every widget. `WeatherScene` adds cloud decks during `.rain` and `.snow` (scaled by `cloudDensity` & intensity), scales rain/snow density and stroke across `light`/`moderate`/`heavy` (finer drizzle vs heavy downpour), couples precipitation slant, snow drift, and cloud speed to `wind.tier`/`gustKmh`, and strictly gates clear `sunbeams` to daytime (`sunAltitude > -0.833°`) with atmospheric transmittance `> 0.2` (never on clear nights or heavy sandstorms). Compound & special-phase glass layers: **blizzard** (`snow + windy+`) switches `GlassWind` from leaves to icy-white horizontal driving-snow streaks; **hail** draws angled faceted white hailstones + bottom-rim bounce flecks between lightning and rain while skipping leaves in `GlassWind`; **freezing rain / sleet** adds specular ice pellets and a thin crystal-rim glaze sheen; **rime fog** (`WMO 48`) layers delicate crystalline rim frost over `GlassMist`; **`GlassAirQuality`** (at the `GlassMist`/`GlassWind` tier) renders a soft low-contrast veil cleared gently around the Keeper for `haze`, and warm ochre drifting particles plus horizontal crystal sand-streaks (`blowing == true`) for `dust`, strictly clearing Keeper face and Dial Printing. Base per-category layer craft: Snow: six-armed flakes drifting and swaying behind the hands, and snow settling on the crystal in front of everything: a lumpy drift piled inside the lower rim, deepest at six o'clock and tapering out 70° either side, with sparkle on its crust (9% of the radius deep on the app, 12% on Large / Extra-Large, 16% on Small / Medium); and flat six-armed crystals stuck to the glass, denser toward the rim (30 / 18 / 12, drawn at the widget scale), white with a blue under-stroke on light dials. Between −2° and +3° feels-like the drift shrinks by up to 60% and the stuck flakes turn, one by one, into slushy water beads. Nothing lands on the Keeper. Rain: slanted teardrops and splash rings on the bottom rim behind the hands, plus raindrops stuck to the crystal in front of everything. Each drop is a small lens (dark top, bright bottom, white glint, light pooled at its lower edge) with a soft shadow on the dial; the biggest run down slowly, leaving a wet streak and tiny beads. Drops never cover the Keeper. Count: 22 on the app, 14 on Large / Extra-Large, 9 on Small / Medium, with 10 / 10 / 5 more in a storm; widget drops are drawn 1.6x / 2.4x larger. Glass drops read in a still widget snapshot, so they carry rain where the falling streaks can't move. Storm: dark clouds and heavy rain behind the hands, and lightning striking in front of them: a zigzag bolt from the top rim with two forks, a wide violet glow and a white-hot core (with a deep violet edge on light dials so it reads by day), a white-violet wash lighting the whole dial brightest near the bolt, a faint diagonal sheen across the crystal, and a bright arc of glare on the rim near the strike. It always strikes down the half of the dial away from the Keeper. In the app it strikes every 4 seconds with a double flicker (a full flash, then a fainter one 0.28 s later), a new bolt each time. A widget can't flash, so every widget entry holds a strike at 85% brightness, a different bolt per entry. Raindrops on the glass stay in front of the lightning. Partly cloudy and overcast: puffy clouds drifting across. Fog: blurred banks rolling slowly behind the hands, and the crystal itself misted over in front of everything: a milky veil thickest at the rim (50% white by day, 26% gray-blue at night) and thin in the middle (20% / 8%) so the hands stay readable, uneven soft blotches like breath on glass, fine condensation beads (90 on the app, 40 on Large / Extra-Large, 26 on Small / Medium, drawn at the widget scale), and 3 to 5 drips that have run down, each clearing a line through the mist and ending in a bead. A soft patch is wiped clear around the Keeper. Widgets draw the veil 10 to 15% thicker. Wind (a storm, or 10 m wind of at least 20 km/h, the same threshold that hands the second hand to the wind cloud): dashed gust streaks sweep the glass left to right, some ending in a curl, bolder and more numerous as the wind rises; leaves blow across in front of everything, a few pressed flat against the glass with a shadow on the dial, the rest tumbling past edge-on with a motion trail (8 on the app, 6 on Large / Extra-Large, 4 on Small / Medium). Leaves are autumn orange and brown in the cold, green when feels-like warmth is high, glossy and beaded in the rain, and absent in snow. None lands on the Keeper. Widgets have no second hand, so this layer is how they show wind. Clear: warm rays fanning out from the Sun, fainter and cooler at night; and by day, sunlight caught on the crystal in front of everything: a warm glare over the Sun's spot on the dial, a bright reflection crescent along the 96° of rim facing the Sun, star glints on the bezel there (3 on the app and Large / Extra-Large, 2 on Small / Medium; twinkling in turn in the app), and five lens-flare ghosts, hexagons and rings in gold, blue, green, and pink, strung from the Sun through the center to the far side. Near-white day plates get it painted in saturated gold with amber edges, since added light wouldn't show; darker plates get it as added light. Golden when the Sun is below 25°, near white at noon; it fades in over the first 3° after sunrise, out by sunset, and never draws at night. Partly cloudy skies get it at half strength. Flare ghosts skip the Keeper and the printed date. By night, the sky reflected in the crystal: stars of several magnitudes (48 on the app, 26 on Large / Extra-Large, 16 on Small / Medium, drawn at the widget scale), mostly faint with a few bright ones carrying four-point diffraction spikes, in blue-white, white, and warm tints; each twinkles on its own beat in the app, and widget entries vary their brightness. The field turns once per sidereal day, so the stars wheel slowly through the night. A faint Milky Way band crosses the app and Large widgets on moonless nights. A bright Moon washes out the faint stars. A shooting star streaks across about every 12 s in the app (0.9 s long) and in about a third of widget entries. Stars come out from −4° sun altitude and are full by −10°; partly cloudy skies get half. Nothing lands on the Keeper or the printed date. Moonlight, whenever the Moon is up at night: a silver wash across the glass from the Moon's side, a soft corona around the Moon (wider through cloud), the 90° of rim facing it shining silver (with a slate under-edge on light plates), and cold cross-shaped glints on the bezel there (3 on the app and Large / Extra-Large, 2 on Small / Medium; pulsing slowly in the app). Partly cloudy and misty skies add a 22°-style halo ring around the Moon with a faint warm inner edge. Brightness follows the phase (illumination to the power 0.7, so a half Moon is already bright and a new Moon shows nothing) and the sky: clear 100%, partly cloudy 80%, mist 60%, overcast 35%, rain, snow, and storm 20%. It fades in as the Moon clears the horizon and out as the Sun rises past −4°. Golden hour, in any weather but muted by cloud (clear 100%, partly cloudy 80%, overcast and mist 35%, rain, snow, and storm 20%): around sunrise and sunset the crystal glows from the side the Sun sits on. A warm wash floods the glass from that rim and fades across the dial, a soft glowing band runs along the 9–3 horizon line, long shafts of low light reach across from the Sun's rim (5 on the app and Large / Extra-Large, 3 on Small / Medium; drifting slowly in the app), and the 120° of rim facing the Sun burns gold. Dawn is rose gold, dusk amber, both deepening while the Sun is just below the horizon. It builds from −6° sun altitude, is full from −1° to +2°, and is gone by +8°. Light day plates get it painted on, darker plates as added light. Unlike the other layers it is off entirely under Always Dark, since the plate there never shows dawn. Widgets use fewer, larger particles. The layer fades with stale data, is 60% strength under Always Dark, freezes under Reduce Motion, and is omitted in monochrome rendering modes.
7. **Always Dark**: plate locked to obsidian, Lume on, `#000000` surround. The Sun, Moon, and horizon keep moving so outdoor day vs night stays readable.

---

## 4. Forecast Ring and Thermal Arc
*Sources: [ticket 014](../wayfinder/tickets/014-clean-dial-hands-and-background-encoding.md), [ticket 035](../wayfinder/tickets/035-hourly-temperature-dial-telemetry-and-widget-encoding.md), [ticket 036](../wayfinder/tickets/036-hourly-thermal-ring-and-strip-visual-prototype.md), [ticket 037](../wayfinder/tickets/037-reconcile-fine-grained-temperature-spec-and-contract.md)*

- **Forecast Ring** (precipitation): a thin arc inside the minute track at `0.908R`, width `0.024R`, covering up to **+11 hours clockwise from the hour hand**, so it never overlaps "now".
  - Tints every upcoming hour with `precipitation_probability >= 30%`: cobalt for rain, frost-silver for snow or ice. Opacity scales from 30% to 100% probability.
  - Hidden when the next 11 hours are dry, during **Almanac Scrub**, and when weather is offline.
- **Thermal Arc** (upcoming hourly warmth, **Variant A: Dual-Track**): a fine continuous ribbon along the inner edge of the **Chapter Ring** at `0.880R` (width `0.012R` on full dials, `0.017R` on compact widgets), spanning **+1h..+11h clockwise from the settled hour hand** and smoothly blending across the five **Thermal Spine** feels-like color bands (§2.1).
  - **Radial separation & clearance**: sits strictly inside the minute track (`< 0.892R`) and outside applied hour batons (`> 0.872R`), staying radially separate from the `0.908R` **Forecast Ring** (rain/snow never obscures the temperature curve) and clear of the `0.928R..0.985R` Astrolabe **Rehaut** and outer artistic halo. Drawn beneath the major 5-minute ticks so ticks naturally divide the ribbon into 1-hour increments.
  - **Contrast & suppression**: pale porcelain day plates (`theme.darkness < 0.35`) add a subtle dark hairline underlay (`rgba(26,32,44,0.22)`) so frost-silver and champagne remain crisp; obsidian / Always Dark plates add a soft satin halo. Fades by `1 - frame.weather.desaturation` when aging; omitted entirely when `.unavailable`, during **Almanac Scrub**, and in monochrome / StandBy Night Mode (`.vibrant` / `.accented`).

---

## 5. Dial Printing and Calendar Engine
*Sources: [ticket 007](../wayfinder/tickets/007-gregorian-chinese-lunar-apertures.md), [ticket 014](../wayfinder/tickets/014-clean-dial-hands-and-background-encoding.md)*

### 5.1 Layout (frameless, centered below the pinion)
| Line | Position | EN | zh-Hans | zh-Hant |
|---|---|---|---|---|
| Gregorian (sans, `0.036R`) | `CY + 0.39R` | `SUN · DEC 27` | `周日 · 12月27日` | `週日 · 12月27日` |
| Gold divider dot | `CY + 0.445R` | | | |
| Lunar + Solar Term | `CY + 0.505R` (CJK, Songti `0.045R`, one line) | `11th Mo · 18` at `CY + 0.495R` (Serif `0.038R`), Solar Term on its own italic line at `CY + 0.555R` (`0.035R`) | `冬月十八 · 冬至` | `冬月十八 · 冬至` |

Leap months: `闰` / `閏` / `Leap ` prefix in gold (`闰六月初八 · 大暑`, `Leap 6th Mo · 8` / `Major Heat`). A Solar Term is printed, in gold, only on the civil day it begins, the way a paper calendar marks it; on the other days of its ~15-day span the lunar line stands alone (`冬月二十`). The next term and its exact time are always in Telemetry. Worst-case English strings fit with no truncation.

**Moving out of the hands' way**: the block's home is the bottom of the dial. When the hour hand, the minute hand, or the Keeper would come within `0.025R` of it, it moves to the first clear spot in this order: top (`0.44R` toward 12), then the four diagonals (`0.50R` toward 4:30, 7:30, 1:30, 10:30). If no spot is fully clear it takes the least covered one. Tested every minute of a 12-hour cycle, for all five hand styles, in English and Chinese.

### 5.2 Calendar engine rules
- Custom EN / zh-Hans / zh-Hant formatter on the offline Astronomy Engine plus a GB/T 33661-2017 Swift calendar layer. ICU's `Calendar(.chinese)` is not used for display (leap-month `"bis"` quirk, missing traditional day names, 2057/2097 `day = 0` bugs).
- Traditional month names `正月 … 十月, 冬月, 腊月 / 臘月`; days `初一 … 三十`.
- Lunar structure is computed in Beijing Time (UTC+8) per GB/T 33661-2017 and mapped onto the user's local civil date by default. Settings switch: Strict Beijing Time.
- Solar Term highlights on the local civil day containing its exact UTC instant, following the same switch.
- Gan-Zhi year and Zodiac change at Lunar New Year (`正月初一`) by default, with a Settings toggle for Lichun (`立春`, $\lambda_\odot = 315°$). Day pillar changes at civil `00:00`. Month pillar is Jieqi-bounded (Five Tigers).
- Four Gan-Zhi pillars, Zodiac, exact Solar Term instant, and next Solar Term countdown live in the Telemetry Sheet / Margin, never on the Dial.

---

## 6. Interaction Model
*Source: [ticket 008](../wayfinder/tickets/008-interaction-model-desk-vs-scrubbing.md)*

1. **Zero-chrome idle**: city label, Details button, Settings, and attribution fade out after 4s and return on tapping anywhere on the screen.
2. **Time-Scrubbing**: circular drag on the Rehaut / Chapter Ring, 1 revolution = 12 hours, inertial coasting, 80-120Hz finger-coupled. Hands, Keeper, Spine, Sky Dome, Forecast Ring, Thermal Arc, Dial Printing, and the Telemetry hourly strip all move in lockstep.
   - **Weather Scrub (15-minute thermal)**: `-24h..+72h` from the cached `minutely_15` temperature series plus `hourly` sky/atmospheric series, zero extra calls.
   - **Almanac Scrub**: day steps up to ±1 year. Past the forecast window the dial dresses for **recorded weather** at the same date and hour: that day's own record for past dates, last year's for future ones (two years back as a fallback). Keeper, Spine, plate, markers, hands, and ambient weather all follow it, slightly muted (15%). Both the **Forecast Ring** and **Thermal Arc** are hidden. Telemetry labels it 实测天气 / 往年同期 · 2026, drops UV and chance of rain, and populates the hourly strip from that day's recorded hourly temperatures. Without the record (first launch offline, no Pass) the Keeper goes gray as before.
   - Forecast age is judged at the real time, not the scrubbed time, so scrubbing 70 hours ahead through a fresh forecast stays in full color.
   - **Preview guardrails**: second hand parks at 12, a vermilion pill (`+6h 30m · Return to Live`) appears outside the Rehaut, and the Dial springs back on pill tap, double-tap, or 15s idle.
3. **Telemetry**: every launch opens dial-only. Tap anywhere to wake the top bar and use the **Details** (`详情` / `詳情`) button (or press `T` on an iPad keyboard) to show or hide extra information: full condition, **`0.1°`-precision air and feels-like temperature tagged with the active 15-minute slot** (`18.4°  Feels 16.8° (14:15)` / `18.4°  体感 16.8° (14:15)` / `18.4°  體感 16.8° (14:15)`), daily low–high, an **embedded hourly temperature strip** (localized hour label, vector sky glyph, whole-degree temperature, normalized feels-like thermal bar, and cobalt chance of rain when `>= 30%`; **24-hour horizontally scrollable** in the iPhone sheet and iPad landscape column, **6-hour fixed** in the iPad portrait three-card row, anchored to the live or scrubbed hour), barometer with 3h trend, wind, UV, humidity, tap-to-refresh `Updated` row (one-shot re-location + weather refresh obeying the 5-minute cooldown), sunrise/sunset/moonrise/moonset, Gan-Zhi pillars, Zodiac, next Solar Term, plus a single quiet localized footer line naming the active **Second-Hand Actor** (`On the second hand: …` / `此刻推针：…` / `此刻推針：…`) when live **Dial Companions** are enabled. On wide iPad layouts this toggles the **Telemetry Margin** (trailing column in landscape, bottom three-card row in wide portrait); on iPhone and narrow Split View or near-square Stage Manager windows it opens the **Telemetry Sheet**. Tapping the dial itself only reveals chrome.
4. **iPad keyboard and trackpad**: two-finger scroll scrubs; `←`/`→` 15 minutes, `Shift+←/→` one day, `Esc`/`0` Return to Live, `T` Telemetry Margin, `C` cycle cities, `R` invite the next **Second-Hand Actor** while live.
5. **Discreet live re-roll, direct Keeper tap & Settings toggle**: while live (`!isPreview`) with **Dial Companions** enabled:
   - Single-tapping directly on the **Temperature Keeper** (hit circle centered on the `0.38R` **Keeper Carriage** anchor, radius `max(26pt, 0.85 * keeperSize)`) fires a light `.impact(weight: .light)` haptic, triggers an immediate `0.8 s` delighted hop with a subtle Carriage seat dip (waking him if napping), and advances to a fresh non-repeating **Keeper Vignette** (`1.5 s` debounce cooldown, without waking top chrome). Long-pressing the Carriage (`0.45 s`) or pressing `k` fires `.impact(weight: .medium)` and swaps to the next **Hour-Hand Resident**. Tapping elsewhere on the Dial reveals chrome as usual.
   - Double-tapping the Dial triggers a quiet `.selection` haptic and a 3-second relay handoff to the next **Second-Hand Actor** (3-second debounce cooldown, zero banners; double-tap during preview keeps `Return to Live`).
   - Settings exposes a single localized **Dial Companions** toggle under `Dial` (default On), with no character picker or skin menu.
6. **Haptics and sound**: CoreHaptics detents every 15 minutes while scrubbing, firmer at sunrise, sunset, midnight, and Solar Term instants. Silent by default. Optional tick / hourly chime obeys Silent Mode and Sleep Focus.
7. **Bedside and desk**: a **Keep Screen On** setting with three choices: Off, While charging (default), and Always. Always keeps an iPad on a desk lit even on battery; while unplugged it drops the clock to a 1 Hz tick and lets the screen sleep below 15% charge. Also 1-2pt periodic pixel shift and Always Dark.
8. **Cities**: current GPS plus up to 6 saved cities, all Dial state recomputed per city. Settings `Cities` pins a top **"Current Location" / "当前位置" / "目前位置"** row sharing the active checkmark with saved cities, showing a calm subtitle (localized city name, `City · Approximate` under `.reducedAccuracy`, or unavailable notice with an "Open Settings" action when denied) for one-tap return to live GPS tracking.

---

## 7. Weather Data Contract
*Sources: [ticket 009](../wayfinder/tickets/009-weather-provider-offline-contract.md), [ticket 016](../wayfinder/tickets/016-reconcile-widgets-and-spec-for-clean-dial.md), [ticket 031](../wayfinder/tickets/031-open-meteo-15min-current-microgrid-research.md), [ticket 032](../wayfinder/tickets/032-ios-widgetkit-location-and-geocoding-research.md), [ticket 033](../wayfinder/tickets/033-fine-grained-temperature-data-model-and-quota.md), [ticket 034](../wayfinder/tickets/034-location-following-lifecycle-microgrid-cache-and-ux.md), [ticket 037](../wayfinder/tickets/037-reconcile-fine-grained-temperature-spec-and-contract.md)*

1. **Provider**: **Open-Meteo Commercial**, `https://customer-api.open-meteo.com/v1/forecast?apikey=…`, behind a `WeatherDataProvider` protocol. The free endpoint is not used because the app is monetized (§10).
   - The API key ships in the app binary. Exposure risk is limited to quota abuse, which §10.3 caps. Rotate the key on every major release.
2. **Dual-endpoint Requests ([ticket 069](../wayfinder/tickets/069-open-meteo-air-quality-wmo-and-gust-research.md), [ticket 070](../wayfinder/tickets/070-atmospheric-profile-data-model-and-air-quality-contract.md))**: all requests use `timezone=GMT&timeformat=unixtime`:
   - **Forecast** (`/v1/forecast`, `X-RateLimit-Cost = 1.1`, $V = 11$):
     - `hourly` (**9 variables**, `past_hours=24&forecast_hours=72`): `weather_code, precipitation_probability, precipitation, cloud_cover, pressure_msl, wind_speed_10m, wind_gusts_10m, uv_index, relative_humidity_2m` (`visibility` is omitted because Archive always returns null).
     - `minutely_15` (**2 variables**, `past_minutely_15=100&forecast_minutely_15=288`, 388 slots covering `-24h..+72h` safely across `:45` boundaries): `temperature_2m, apparent_temperature`.
     - `current` is omitted (Open-Meteo serves `current` from the exact same `floor(now, 900s)` `minutely_15` slot). Default 90 m Copernicus DEM terrain selection and `-0.65°C / 100 m` elevation lapse-rate downscaling remain enabled (never pass `elevation=nan` or client GPS altitude). Cached App Group JSON stays well under the `100 KB` WidgetKit ceiling, preserving optional fields for legacy cache compatibility.
   - **Air Quality** (`/v1/air-quality`, commercial `customer-air-quality-api.open-meteo.com`, `X-RateLimit-Cost = 1.0`, ~3.8–4.5 KB):
     - `hourly` (**6 variables**, `past_hours=24&forecast_hours=72`): `pm2_5, pm10, dust, aerosol_optical_depth, us_aqi, european_aqi`. Visuals read strictly the first 4 raw concentrations (never lagged gas-mixed AQI); `us_aqi`/`european_aqi` ride along at zero extra weight for future Telemetry use.
     - Decoupled cache & failure isolation: stored under `aq_%.1f_%.1f.json` (`0.1°` quantization, included in `SharedStore.pruneCache`), **180-minute TTL**, iPhone sub-cap **`<= 8 calls/day`** inside the shared `36/day` cap (reserving `>= 28/day` for Forecast), and isolated backoff (`aq.backoff.until`/`aq.backoff.failures`) so an Air Quality 429 never stalls Forecast refreshes. Widgets read the shared cache (or 360-min fallback). Decode arrays as `[Double?]` (never coerce `null` to `0`); on failure, all-null, or `> 24 h` staleness (aging `> 12 h`), degrade only `airQuality` to `.unknown` while keeping core Forecast `.fresh`.
   - **Archive** for the Almanac Scrub: `/v1/archive` (commercial `customer-archive-api`), hourly `weather_code, temperature_2m, apparent_temperature, precipitation, cloud_cover, pressure_msl, wind_speed_10m, wind_gusts_10m, relative_humidity_2m` (no `minutely_15`, UV, or precipitation probability). For historical Air Quality during **Almanac Scrub**, never fetch 367-day batches; fetch on-demand `<= 14-day` windows (`weight 1.0`, cached permanently per cell+window) from `/v1/air-quality` for dates `>= 2022-08-04`, degrading silently to `.unknown` for earlier dates or offline/capped sessions.
3. **Derived fields, 15-minute resolution & Atmospheric Profile ([ticket 070](../wayfinder/tickets/070-atmospheric-profile-data-model-and-air-quality-contract.md))**:
   - `WeatherReading` resolves temperature and feels-like by **15-minute floor-step** (`floor(date, 900s)`, no client-side linear interpolation) from `quarterHours`, falling back cleanly to forecast `hours` (legacy cache) and then `/v1/archive` (**Almanac Scrub**). `WeatherFace` remains strictly pure and stateless (no outfit hysteresis; transitions smooth over `0.6s`).
   - **WMO 29-code mapping & null carry-forward**: map `95, 96, 97, 99 -> .storm`; map unknown future codes by decade (`9x -> .storm`, `8x/6x/5x -> .rain`, `7x -> .snow`, `4x -> .mist`, else `.overcast`); carry forward the previous valid hour's `weather_code` whenever Open-Meteo emits `null`. Remap freezing drizzle/rain (`56, 57, 66, 67`) to `.rain` + `.freezingRain` (Forecast Ring retains its ice/snow frost-silver alert). Map `99 -> .hail(.heavy)`; gate `96 -> .hail(.light)` behind `precipitation >= 2.5 mm/h` (else `.rain(.heavy)`).
   - **6-dimension `AtmosphericProfile` on `WeatherFace`**:
     1. `precipitation`: `phase` (`none`, `drizzle`, `rain`, `freezingRain`, `sleet`, `snow`, `hail`) + `intensity` (`none`, `light < 2.5`, `moderate 2.5–7.6`, `heavy >= 7.6` mm/h; drizzle `< 1.3`).
     2. `wind`: Beaufort `tier` (`calm < 12`, `breezy 12–28`, `windy 29–49`, `gale 50–74`, `storm >= 75` km/h) + `gustKmh: Double?`.
     3. `cloudDensity`: `clear < 20%`, `scattered 20–50%`, `broken 50–80%`, `overcast >= 80%`.
     4. `fogKind`: `none`, `mist` (`45`), `rimeFog` (`48`).
     5. `mugginess`: `comfortable <= 12.8°C`, `sticky 12.8–18.3°C`, `oppressive >= 18.3°C` computed locally from temperature + `relative_humidity_2m` via the Magnus dew-point formula (`a = 17.62, b = 243.12°C`).
     6. `airQuality`: `unknown`, `clean`, `haze(light|moderate|heavy)` (`pm2_5` `35/75/150` µg/m³ or `AOD` `0.4/0.6/1.0`), `dust(light|moderate|heavy, blowing: Bool)` (`dust` `50/200/1000` µg/m³ or `pm10 >= 150/350/600` with `pm10/pm2_5 >= 2`; `blowing` when `wind >= 29` or `gust >= 50` km/h). Dust leads when both fire; apply a **50% wet-deposition visual attenuation** to haze/dust when `precipitation >= 2.5 mm/h`.
   - 3h pressure trend from `pressure_msl` delta (`>= +1.5 hPa` rising, `<= -1.5 hPa` falling). Today's low and high (`dayRange`) reads `quarterHours` when present (falling back to `hours`). No severe government weather alerts in v1 (not offered by Open-Meteo).
4. **Location & micro-grid cache**:
   - **Permission**: `WhenInUse` plus `NSWidgetWantsLocation = true`. No `Always` prompt and no `NSLocationDefaultAccuracyReduced = true`; never nag when `.reducedAccuracy` is active.
   - **Lifecycle triggers**: `@MainActor` one-shot `CLLocationManager.requestLocation()` at `kCLLocationAccuracyHundredMeters` (`kCLLocationAccuracyKilometer` in Low Power Mode) on cold launch, foreground resume (`scenePhase == .active`: immediate if backgrounded `> 30 s`, else `60 s` debounce), immediately before each 30-minute always-on desk weather refresh, and on explicit user action. Inside `DialProvider.timeline` (for `.currentLocation` widgets with `isAuthorizedForWidgetUpdates == true`), reuse a fresh OS-cached `manager.location` (`< 5 min` precise / `< 20 min` reduced), else run one-shot `requestLocation()` under a strict **3–5 s** timeout, writing only `"places.current"` with a monotonic `updatedAt` + accuracy guard.
   - **Adaptive quantization & travel hygiene**: `.fullAccuracy` (`horizontalAccuracy <= 1500 m`) quantizes `LocationKey` to **`0.01°` (~1.11 km)**; `.reducedAccuracy` degrades cleanly to **`0.05°` (~5.5 km)** and accepts fixes up to `25 min` old. Switch current cell only on `>= 500 m` displacement into a new cell; enforce a **10-minute minimum cross-cell network fetch cooldown** for GPS travel (cached cells serve immediately at zero quota). Prune unused non-saved `wx_*.json` / archive files older than **7 days** (retaining at most **16** recent extra cells LRU).
   - **Localized city naming**: reverse geocode only on cell or `DialLanguage` change, passing `preferredLocale` (`en` / `zh-Hans` / `zh-Hant`) via `@MainActor` `MKReverseGeocodingRequest` → `addressRepresentations?.cityName` on iOS 26+ (fallback `cityWithContext(.short)` → `regionName`) and `CLGeocoder` → `locality` on iOS 15–25. Cache `(cell, language)` in the App Group; preserve prior valid name within `10 km` on offline/throttle errors. Manual city search through `MKLocalSearchCompleter`.
5. **Cadence & backoff**: foreground refresh at most every 30 minutes (city switch or manual Telemetry refresh allowed after a 5-minute cooldown). Widgets every 60 minutes plus 0-5 minutes of random jitter. Both advance across pre-fetched 15-minute slots from the shared App Group cache without extra polling. Treat commercial `HTTP 403` (monthly over-quota) alongside `429` and `5xx` for jittered exponential backoff (`1m → 5m → 15m → 60m`).
6. **Freshness, all analog, no error banners**:
   - Fresh (`0-3h` since fetch): full color.
   - Aging (`3-12h`, using timestamp-valid cached slots): Spine, Keeper, Thermal Arc, Forecast Ring, and second-hand motif desaturate 40%. Exact fetch age shows in Telemetry.
   - Unavailable (`> 12h`, never fetched, no location, or outside the forecast window): gray Keeper `--°`, neutral Spine, neutral second hand, Forecast Ring, Thermal Arc, and ambient weather hidden. Everything else keeps working.
7. **Attribution (CC BY 4.0)**: `Weather data by Open-Meteo.com` linking to open-meteo.com and the CC BY 4.0 license, noting derived values. Shown in the 4s launch/tap chrome, Telemetry, Settings, and weather-bearing widget footers.

---

## 8. Widgets and StandBy
*Sources: [ticket 010](../wayfinder/tickets/010-standby-widgetkit-degradation.md), [ticket 016](../wayfinder/tickets/016-reconcile-widgets-and-spec-for-clean-dial.md), [ticket 035](../wayfinder/tickets/035-hourly-temperature-dial-telemetry-and-widget-encoding.md), [ticket 036](../wayfinder/tickets/036-hourly-thermal-ring-and-strip-visual-prototype.md), [ticket 037](../wayfinder/tickets/037-reconcile-fine-grained-temperature-spec-and-contract.md)*

All widgets omit the second hand. Condition is carried by the Keeper's prop instead (§2.2).

| Family | Contents |
|---|---|
| Small (Home Screen) | Full-bleed Dial: hour + minute hands with Spine, the **enlarged Keeper** (full figure at `0.34R`, no label), Sun and Moon, visible weather, Forecast Ring, Thermal Arc. No printing. |
| Medium | Left: Small's Dial. Right: Gregorian date, lunar date + Solar Term, localized condition, whole-degree numeric temperature, compact **4-hour preview row** (next 4 whole hours with feels-like color dot and whole-degree temp), attribution. |
| Large | Full Dial as in the app, **full Keeper** at `0.105R`, Dial Printing, visible weather, Forecast Ring, Thermal Arc. |
| iPad Extra-Large | Large's Dial plus a Telemetry Margin panel featuring an **8-hour horizontal temperature strip** (hour, vector condition glyph, relative thermal bar, whole-degree temp, `>= 30%` rain chance) between the big temperature header and telemetry grid. |
| StandBy (`.systemSmall`, no container background, `containerBackgroundRemovable(true)`) | Small's Dial and a one-line date `27 · 十八`. |

Widget text is always light: the surround behind the dial is pure black at every hour.

**Rendering modes:**
- **StandBy Night Mode (`.vibrant` red tint) and Always-On (`isLuminanceReduced`)**: gradients flatten to opaque strokes. Living Hands render as static (`t = 0`) solid white shapes with a white `0.006R` reading line and no shadows, aura, frost, or gradients. The Keeper becomes a single-tone **outline silhouette**, whose shape still encodes the band (two snowballs, pom-pom beanie, cap, straw hat with sweat drops) and the prop. Thermal Spine color and **Thermal Arc** dropped. Forecast Ring solid for rain, dashed for snow. Hands and Keeper are `.widgetAccentable()`. No transitions.
- **Tinted / Liquid Glass (`.accented`)**: transparent-backed linework, the same silhouette Keeper, **Thermal Arc** omitted, `.widgetAccentable()` on hands, Keeper, and the Moon's lit limb.

**Timeline**: 1-minute entries for the next 30 minutes plus 5-minute entries for the following 2.5 hours (60 entries), reload `.after(30 min)`. Current-location widgets perform a bounded 3–5 s location check (reusing fresh `manager.location` first) before reading/refreshing the shared App Group cache. Each entry resolves its own 15-minute temperature slot, Keeper state, Spine color, Thermal Arc, and Forecast Ring from the cached snapshot. Fall back to 5-minute entries only if hardware testing shows OS coalescing or memory pressure.

**Constraints**: pure SwiftUI `Canvas` and resolved vector images, no `MTKView`, no `ShaderLibrary`, no per-entry rasters, App Group snapshot `< 100 KB`, well under the 30 MB widget memory limit. Public APIs only (never `_ClockHandRotationEffect`).

**Configuration and links**: On iOS / iPadOS 17+, `WidgetConfigurationIntent` binds each widget to current location or a saved city. On iOS / iPadOS 15–16, `StaticConfiguration` tracks the city currently selected in the app. Tap opens the app on that city. Tapping the Medium / Extra-Large text panel opens Telemetry.

---

## 8a. Apple Watch: Watch Dial, Watch Complications, and `.watchface` Presets
*Sources: [ticket 048](../wayfinder/tickets/048-watchos11-always-on-canvas-and-runtime-research.md), [ticket 049](../wayfinder/tickets/049-watchos-complications-smart-stack-watchface-and-sync-research.md), [ticket 050](../wayfinder/tickets/050-watch-dial-visual-scaling-always-on-and-interaction.md), [ticket 051](../wayfinder/tickets/051-watch-complications-smart-stack-and-watchface-presets.md), [ticket 052](../wayfinder/tickets/052-watch-data-sync-offline-weather-and-entitlement-contract.md), [ticket 053](../wayfinder/tickets/053-watch-dial-and-complications-interactive-prototype.md), [ticket 054](../wayfinder/tickets/054-reconcile-apple-watch-spec-and-xcode-contract.md)*

watchOS provides no public third-party custom Watch Face API. PangmiClock ships an App Store-compliant **Hybrid** watchOS 11+ experience (40mm through 49mm Ultra): an independent full-screen **Watch Dial** app paired with slot-specialized **Watch Complications**, a Smart Stack widget, and 3 curated `.watchface` presets (`CLKWatchFaceLibrary`). No fake `HKWorkoutSession` or abused `WKExtendedRuntimeSession` keep-awake workarounds are used; frontmost retention relies on *Settings › General › Return to Clock › PangmiClock › Custom › After 1 Hour* plus 1-tap complication re-entry.

### 8a.1 Watch Dial (`DialSurface.watch`, Variant A — Balanced Wrist Horology)
- **Geometry & Chapter Ring**: Full circular width (`R = min(w, h) / 2`) on an edge-to-edge pure-black (`#000000`) canvas (`R = 81..104 pt`). Omit the iPad outer artistic halo, railroad track rings, and `05..60` 5-minute numerals. Keep 12 bold applied hour batons, 60 minute ticks, and `~1.5x` widened **Thermal Arc** (`0.880R`) and **Forecast Ring** (`0.908R`).
- **Keeper & Dial Printing**: Scale **Keeper Carriage** + **Hour-Hand Resident** `~1.35x` (`thermalScale ≈ 1.65`) with a dark rounded pill backing (`rgba(18,23,32,0.92)` + hairline gold stroke) behind the whole-degree plaque (`18°`) for day-plate legibility. Cap **Dial Printing** at 2 compact lines (`en`, `zh-Hans`, `zh-Hant`): Line 1 short weekday + day (`Tue 29` / `周二 29`); Line 2 active **Solar Term** else lunar month/day, falling back cleanly to system serif if `"Songti SC"` is unavailable on watchOS.
- **Wrist-Up Motion & Dial Life**: Driven by SwiftUI `TimelineView` (`UIUpdateLink`/`CADisplayLink` are unavailable on watchOS): `.animation(minimumInterval: 1/30)` while wrist-up, rising to 60 fps during active Crown scrub, and dropping to 1 Hz `.periodic` with `DialMotion.still` in Low Power Mode. Step the second hand at 1 Hz; cut glass weather particles by ~50% and skip offscreen blurs on batons/glass. Keep all 5 **Hour-Hand Residents** active (tap-to-poke); keep **Minute-Hand Living Props**, **Rim Cameos**, **Minute-Hand Movers**, and **Second-Hand Actors** off on Watch.
- **Living Hands on Watch**: Default `HandForm` to `.classic`. Expose only the 4 wrist-legible **Living Hands** in Watch Settings (`starStream`, `livingBranch`, `koiStream`, `brassExpress`), falling back to `.classic` for dense iPhone/iPad forms (`marchingCrowd`, `pangmiParade`, `windLeaves`).
- **Always-On Display (`isLuminanceReduced`)**: Always render from `TimelineView` `context.date` (watchOS pre-renders up to 5 minutes ahead). Switch to pure-black plate (`#000000`), `DialInk.monochrome`, and `DialMotion.still`: outlined Hour/Minute hands with dimmed lume cores, hour batons, Keeper silhouette, and single-line date; strip `WeatherScene`, all `Glass*` layers, Thermal Plate, Thermal Arc, and Forecast Ring. Hide the second hand on `context.cadence == .minutes` and draw a bare stepped second hand opportunistically only if `context.cadence == .seconds` fires.
- **Digital Crown, Double Tap, Settings & Free Tier**:
  - `.digitalCrownRotation(detent:)` with haptics drives **1-hour forecast detents** bounded to the active snapshot (`+36h` WC-synced, up to `+72h` direct Watch fetch), surfacing a compact top-edge scrub pill (`+3h · 17:00 · 14°`) with a tap switch for **Almanac Scrub** (`+/- 1 year`, 1-day detents, offline astronomy/calendar only) and tap-to-return-live.
  - watchOS 11 **Double Tap** (`.handGestureShortcut(.primaryAction)`) snaps back to live time when scrubbing, or pokes the active Hour-Hand Resident when live.
  - **Long-pressing the dial** opens a compact Watch Settings sheet: City switcher, `HandStyle`, `HandForm` (Classic + 4 Watch Living Hands), Always-On dim style, Observatory Pass status + **"Restore Purchases"** (`AppStore.sync()`), and a localized 1-line *Return to Clock: After 1 Hour* reminder.
  - Free tier (no Observatory Pass) renders a completely clean, nag-free offline Watch Dial (live hands, offline Sun/Moon Sky Dome, `.offline` Keeper, Gregorian + lunar/Solar Term printing, offline Almanac Crown scrubbing) with zero on-dial upsell chrome.

### 8a.2 Watch Complications, Smart Stack, and `.watchface` Presets
- **Frozen TestFlight/App Store identifiers** (immutable once the first TestFlight build ships):
  - Extension bundle ID: `com.pangmiclock.app.watchkitapp.widgets` (no `NSWidgetWantsLocation`; watch widgets read cached Watch App Group state only).
  - Widget kinds: **`PangmiWatchKeeper`** (`accessoryCircular`, `accessoryCorner`) and **`PangmiWatchDial`** (`accessoryCircular`, `accessoryRectangular`, `accessoryInline`).
  - Intent IDs & URLs: `CityEntity.id` stays `"current"` + saved UUIDs; tap routes use `pangmiclock://watch/dial?city=<id>` and `pangmiclock://watch/keeper?city=<id>`.
- **Slot layouts**:
  - `PangmiWatchKeeper` (`accessoryCircular`): active Hour-Hand Resident bust inside bold Thermal Arc ring + whole-degree badge (`18°`) + Infograph bezel `.widgetLabel` gated on `@Environment(\.showsWidgetLabel)`. (`accessoryCorner`): Keeper bust or sky glyph + curved `.widgetLabel` (`14° · 冬至` / `14° · Rain 16:00`). Free tier shows Sun/Moon sky glyph + lunar day.
  - `PangmiWatchDial` (`accessoryCircular`): simplified mini Dial (Sky Dome, hour/minute hands, Thermal Arc, zero printing).
  - `PangmiWatchDial` (`accessoryRectangular` & Smart Stack): **Split Horological Card** with mini Dial on the left and 3 rows on the right: (1) bold feels-like temp + condition + city, (2) weekday/date + Solar Term/lunar, (3) 4 stacked non-overlapping hourly columns (`23°` over `+2h`, `+4h`, `+6h`, `+8h` beneath thermal/rain color bars). Free tier shows sunrise/sunset, moon phase, and Gregorian/lunar/Solar Term. Smart Stack wraps the card in `containerBackground(for: .widget)` using `DialTheme.surround` (automatically omitted on faces) with no inline buttons.
  - `PangmiWatchDial` (`accessoryInline`): `ViewThatFits` string (`18° Clear · Winter Solstice` / `18° 晴 · 冬至` → `18° · 冬至`; free tier `Tue 29 · 冬至`).
- **Rendering modes**: watchOS supports **`.fullColor` and `.accented` only** (`.vibrant` is unsupported). In `.accented` mode, route `DialCanvas` to `DialInk.monochrome`, tag hands, feels-like numeral, active Solar Term, and precipitation glyph with `widgetAccentable()`, and keep chapter ring, lunar date, and secondary text in the white primary group.
- **Timeline, `recommendations()`, and Smart Stack relevance**: expose `"Current Location"` + saved cities via `recommendations()`; emit 15-minute entries over 3 hours with `.after(start + 45 min)` reload (~75 reloads/day safe). Implement `relevance()` + `RelevantIntentManager` with date-only `RelevantContext.date(interval:kind: .informational)` windows (zero HealthKit permission) for **rain/snow onset** (`>= 50%` precip or WMO precip after dry hour, `onset - 45 min .. onset + 30 min`), **steep feels-like swing** (`|ΔfeelsLike| >= 6°C` within 3 h, `60 min before .. midpoint`), and **Solar Term days** (local calendar day).
- **Curated `.watchface` presets (`app/Resources/WatchFaces/`)**: 3 TestFlight-exported presets ("Include without data" + preview PNGs) presented in a paired-watch (`WCSession.default.isPaired`) **"Apple Watch"** section of iPhone `SettingsView` with Apple's official "Add Apple Watch Face" button and localized Return-to-Clock setup tips:
  1. **Observatory Infograph** (Infograph face: native analog hands + Keeper circular, Corner feels-like, Bezel Solar Term, mini-Dial sub-dial).
  2. **Almanac Modular** (Modular face: Split Horological Card center, inline Solar Term, Keeper circular; universal automatic fallback on `CLKWatchFaceLibrary.ErrorCode.faceNotAvailable`).
  3. **Expedition Modular Ultra** (Modular Ultra for Ultra 1/2/3; silently retries **Almanac Modular** on `faceNotAvailable`).

### 8a.3 WatchConnectivity Sync, Standalone Weather Quota, and Entitlement
- **Per-device App Group isolation**: iPhone and Watch each hold their own local `group.com.pangmiclock.shared` container; they never auto-sync.
- **`WatchConnectivity` v1 envelope**: iPhone pushes `updateApplicationContext` (`v: 1`, `state` JSON with Settings/saved cities/`places.current`/`pass.active` hint/iPhone `quota.day`+`quota.count`, plus zlib-compressed watch-trimmed `WeatherSnapshot`s covering **36 h hourly + 96 quarter-hours** and a trimmed **36 h Air Quality slice** [~1 KB] for at most 2 cells) and calls `transferCurrentComplicationUserInfo` (<= 50/day when `isComplicationEnabled`) on fresh forecasts. Watch writes to its local App Group, refreshes `RelevantIntentManager` + `WidgetCenter.shared.reloadAllTimelines()`, and completes every `WKWatchConnectivityRefreshBackgroundTask` once `hasContentPending == false`. The 367-day `/v1/archive` (~1.9 MB) is never transferred or fetched on Watch.
- **Settings boundary**: `saved` cities, `language`, `strictBeijingTime`, and `lichunYearBoundary` stay one-way iPhone-authoritative; Watch `selectedPlaceID`, `handStyle`, `handForm`, and `alwaysDark` stay Watch-local overrides.
- **Shared 36 calls/day quota & Watch GPS**: iPhone remains the primary fetcher; paired Watch never fetches Air Quality directly (consumes the synced 36 h slice). Unpaired Watch may fetch Air Quality directly at most `<= 2/day` (360-min TTL, isolated backoff). Watch saves WC snapshots under identical `LocationKey` (`0.01°` / `0.05°`, `0.1°` for `aq_`) and fetches Forecast directly only when iPhone is unreachable/unpaired or cache is `> 90 min` old, bounded by `min(8, max(0, 36 - syncedPhoneCountForToday))` (`8/day` unpaired) plus the 10-minute travel cooldown and HTTP 403/429/5xx backoff. Watch app runs one-shot `WhenInUse` GPS (`100 m`) only when away from iPhone or fix is `> 15 min` old, merging with iPhone `"places.current"` monotonically by `updatedAt` (`CLGeocoder` watchOS 11–25, `MKReverseGeocodingRequest` watchOS 26+).
- **StoreKit 2 Observatory Pass**: `PassStore` runs natively on Watch (`Transaction.currentEntitlements`, `Transaction.updates`, Debug `GRANT_PASS`); iPhone's WC `pass.active` acts strictly as an optimistic `true` hint (WC `false` never downgrades a locally verified watch entitlement). Checkout stays on iPhone; Watch Settings exposes "Restore Purchases".

### 8a.4 Implementation Verification & Pre-Release Checklist
- **Automated gates**: `cd app/Packages/ClockCore && swift test`; `cd app && xcodegen generate`; `xcodebuild` for both `generic/platform=iOS Simulator` and `generic/platform=watchOS Simulator`; temporary `DialPreview` PNG inspection at 40mm (`162×197`), 46mm (`208×248`), and 49mm (`205×251`) across wrist-up and Always-On monochrome.
- **Physical-watch pre-TestFlight / App Store gates**: confirm `"Songti SC"` font availability on watchOS (else bundle/fallback), profile DialKit 30 fps GPU blur/shadow cost on S9/S10+, confirm Xcode 26+ real-device install of `Watch/` vs `PlugIns/` embedding, log LTPO3 `context.cadence` during `isLuminanceReduced`, verify Return-to-Clock 1-hour timer behavior on wrist raise/notifications, and export the 3 `.watchface` presets from a TestFlight build with "Include without data".

---

## 8b. Browser: Web Dial (Standalone PWA & Public Live Demo)
*Sources: [ticket 062](../wayfinder/tickets/062-browser-architecture-ts-vs-swiftwasm-research.md), [ticket 063](../wayfinder/tickets/063-static-hosting-open-meteo-pwa-and-browser-apis-research.md), [ticket 064](../wayfinder/tickets/064-web-dial-architecture-parity-and-v1-scope.md), [ticket 065](../wayfinder/tickets/065-hosting-weather-location-urls-and-pwa-contract.md), [ticket 066](../wayfinder/tickets/066-web-dial-responsive-layout-interaction-and-typography.md), [ticket 067](../wayfinder/tickets/067-web-dial-interactive-browser-prototype.md), [ticket 068](../wayfinder/tickets/068-reconcile-web-dial-spec-and-handoff.md)*

**Web Dial** is a 100% free, zero-account, static-hosted browser timepiece and installable offline PWA living in `web/` inside this repository. It serves both as an everyday desktop/mobile desk clock and as the zero-friction public live demo of PangmiClock.

### 8b.1 Runtime Architecture, Canvas 2D Invariants & v1 Scope
- **Stack (`web/package.json`)**: Self-contained **TypeScript (strict + `noUncheckedIndexedAccess`) + `astronomy-engine@2.1.19` (~24.2 KB gz tree-shaken, $\le 10^{-12}\text{ deg}$ / $\le 3\text{ }\mu\text{s}$ parity with `CAstronomy/astronomy.c`) + HTML5 Canvas 2D + Preact + Vite 8 + Vitest**, targeting **~61–85 KB gzipped** first load. **SwiftWasm is permanently ruled out** (~17.7–18.5 MB gz Foundation/ICU payload, zero `DialKit` sharing, 5 WASI-blocked `ClockCore` files, no Swift on Cloudflare Pages).
- **Three decoupled layers**:
  - `web/src/core/`: pure TypeScript port of `ClockCore` (`ephemeris`, `lunisolar`, `weather`, `keeper`, `theme`, `calendarNames`, `handRotation`, `deterministicRng`) with **zero DOM or Canvas imports** so Vitest runs directly in Node.
  - `web/src/dial/`: pure imperative HTML5 Canvas 2D renderer mirroring `DialRenderer` draw order and `DialLayout` (§9.2) fractions, built around extension registries for `HandStyle`, `LivingHand`, `SecondHandActor`, and `MinuteHandMover` so Phase 2 appends cleanly without core renderer edits.
  - `web/src/ui/`: Preact thin DOM chrome (Settings, Places, Telemetry, Share, Shortcuts), Open-Meteo/location stores, session URL sync, Service Worker registration, and `navigator.wakeLock` hooks. Never run the Canvas 2D render loop inside Preact state renders.
- **Canvas 2D invariants (Safari/iOS Safari safe)**:
  - **Ban `CanvasRenderingContext2D.filter`** (disabled by default across Safari 18–27 and iOS Safari). Replace all 18 `DialKit` `.blur` sites with multi-stop radial gradients, layered alpha strokes, or quarter-scale offscreen canvas upscaling.
  - **Scratch-canvas isolation**: Render `GlassMist` (`globalCompositeOperation = 'destination-out'`) and frost clipping (`'source-atop'`) inside one reusable offscreen scratch `<canvas>` before compositing onto the main Dial.
  - **Static base-layer caching**: Rasterize plate, `ArtisticRim` outer halo, Rehaut, ticks, batons, and numerals onto a HiDPI (`dpr <= 2.5`) offscreen `<canvas>`, invalidated only on container resize, style change, or noticeable solar-altitude shift.
  - **Adaptive frame clock & defaults**: Match iOS first-visit defaults (`handStyle: auto` on `hourly` cadence, `handForm: ambient`, `companionsEnabled: true`, 60-step/sec sweep). Cap `requestAnimationFrame` at **30 fps passive**, rising to native **60 fps** during Rehaut scrubbing or Minute-Hand Mover bounces, dropping to **1 Hz + `DialMotion.still`** under `prefers-reduced-motion: reduce`, and pausing when `document.hidden` is true.
- **v1 feature scope vs. Phase 2**:
  - **v1 ships 100% Core Dial** (Sky Dome, offline astronomy, GB/T 33661-2017 Chinese lunisolar & 24 Solar Terms, all 5 `HandStyle`s + `ArtisticRim` halos, `KeeperCarriage`, all `Glass*` layers, `ThermalArc` + `ForecastRing`, `Almanac Scrub`, 3 languages) plus a **curated first wave of Dial Life**: all 5 **Hour-Hand Residents** (`keeper`, `cat`, `bear`, `fox`, `rabbit`) + idle `KeeperVignette`s + tap poke; **4 Living Hands** (`starStream`, `livingBranch`, `koiStream`, `brassExpress`, plus `Classic` and `Ambient`); **4 Second-Hand Actors** (`mouse`, `wind`, `firefly`, `paperBoat`); and **3 Minute-Hand Movers** (`sparrow`, `raindropPlop`, `watchmakerMallet`).
  - **Phase 2 (registry extensions)**: remaining 3 Living Hands (`marchingCrowd`, `windLeaves`, `pangmiParade`), remaining 9 Second-Hand Actors + `RimCameos`, and remaining 10 Minute-Hand Movers + `MinuteHandLivingProps`.

### 8b.2 Layout, HUD Chrome, Input Grammar & Typography (Variant A — Observatory Corners)
- **Framing & chrome**: Centered full-bleed circular **Web Dial** on pure `#000000` (`0.895` `ArtisticRim` halo clearance, `env(safe-area-inset-*)`), sized strictly via `ResizeObserver` on the dial container so mobile viewports (`390×812`) never clip the Rehaut or halo. Top-left floating **City + temperature pill** (live-weather dot); top-right **5 circular icon buttons** (Telemetry, Keep Screen On, Fullscreen, Share, Settings). Corner chrome auto-dims after **4 seconds** idle and hides completely in idle Fullscreen Desk Clock mode, waking on pointer movement, touch, or keyboard focus and remaining visible while any drawer is open.
- **Telemetry & Scrub pill**: **Telemetry** stays collapsed by default and opens on demand (`t` or HUD icon) as a floating frosted-obsidian right drawer (`300 px`, `>= 960 px`) or bottom sheet (`< 960 px`). An active **Scrub pill** (`-1d`, `+1d`, `Live`) floats top-center only while Time-Scrubbing is active.
- **Unified input parity**: Circular mouse/touch drag on the Rehaut (`0.78R..1.05R`, **1 revolution = 12 hours**); mouse-wheel / trackpad scroll (`±15 min`, `Shift + wheel` = `±1 day` Almanac Scrub); Keeper tap/click -> hop + vignette; Carriage right-click / long-press -> cycle Resident; outer Minute Hand tap -> Mover preview; dial double-tap -> Actor relay; full keyboard parity with `ClockScreen.swift` (`←`/`→`, `Shift+←`/`→`, `Esc`/`0`, `t`, `c`, `r`, `m`, `k`) plus web-native `f` (Fullscreen), `w` (Wake Lock), `s` (Settings), `p` (Places), and `?` (shortcuts).
- **Typography, mobile Keeper plaque & a11y**:
  - **CJK serif Dial Printing**: zero-webfont system-first stack (`"Songti SC", "Hiragino Mincho ProN", "Noto Serif CJK SC", "Source Han Serif SC", "SimSun", serif`, with `TC`/`PMingLiU` counterparts for `zh-Hant`) and `lang="en|zh-Hans|zh-Hant"` on `<canvas>`. (Optional ~15–25 KB WOFF2 subset of the 92 `CalendarNames.swift` Hanzi stays deferred unless real iOS/Windows hardware tests warrant it.)
  - **Tabular lining numerals**: Canvas 2D ignores CSS `font-variant-numeric`, so render Chapter Ring indices and the Keeper temperature plaque in lining system sans (never `Georgia`) using **fixed-advance per-digit drawing**; cap mobile (`R ≈ 160 px`) Keeper plaque text at `0.21 × kSize` inside a `0.38 × kSize` dark gold-stroked pill. Apply CSS `font-variant-numeric: tabular-nums` to all Preact DOM drawers.
  - **Localization & screen readers**: auto-detect initial language from `navigator.languages` (`zh-Hant` / `zh-Hans` / `en`), honor `prefers-reduced-motion: reduce`, and publish a polite `aria-label`/`aria-live` summary matching `DialSpeech.summary(frame)` throttled to once per minute or on scrub/city change.

### 8b.3 Static Hosting, Direct Open-Meteo Caching, Location, URLs & PWA Offline
- **Static hosting**: Deploy `web/` via **Cloudflare Workers with Static Assets** (`web/wrangler.jsonc`, native monorepo builds, PR previews, unlimited free static bandwidth, custom `_headers`: `Cache-Control: immutable` for hashed assets, `no-cache` for `index.html`/`sw.js`, `Permissions-Policy: geolocation=(self), screen-wake-lock=(self)`). Start on the free Cloudflare URL; attach a custom domain later as a DNS add-on for reliable Mainland China access.
- **Direct Open-Meteo weather, Air Quality & local cache ([ticket 069](../wayfinder/tickets/069-open-meteo-air-quality-wmo-and-gust-research.md), [ticket 070](../wayfinder/tickets/070-atmospheric-profile-data-model-and-air-quality-contract.md))**: Use **direct browser `fetch()`** (`CORS *`, zero preflight) for `/v1/forecast` (`1.1` call weight with `wind_gusts_10m`), `/v1/archive` (`<= 14d` windows), and `https://air-quality-api.open-meteo.com/v1/air-quality` (`1.0` weight, ~4 KB) with **zero edge proxy in v1** so every visitor uses their own per-IP free quota (`10,000`/day). Keep Forecast ahead of Air Quality in the sequential queue and split `aqBackoffUntilMs` from forecast backoff so Air Quality 429s never stall Forecast. Store snapshots in `localStorage` (LRU capped at 16 extra cells / 7 days): `0.01°` Forecast (`30-min` TTL), `0.1°` `pangmi.web.aq.*` Air Quality (`180-min` TTL, plus permanent per-window `<= 14d` history for Almanac Scrub dates `>= 2022-08-04`), and `7-day` Archive cache. Display mandatory **CC BY 4.0** Open-Meteo + GeoNames attribution in Settings/About.
- **Zero-prompt onboarding & opt-in GPS**: Map `Intl.DateTimeFormat().resolvedOptions().timeZone` synchronously on frame 1 to a **bundled ~120-city JSON index** (`<10 KB` gz with `en`/`zh-Hans`/`zh-Hant`/pinyin/coords/IANA TZ, searched before Open-Meteo Geocoding to eliminate verified 2-character CJK search failures; up to 10 saved places). Explicit *"Use my location"* calls `navigator.geolocation.getCurrentPosition()` (`enableHighAccuracy: false`, `timeout: 10000`, `maximumAge: 300000`), resolving labels via (1) nearest bundled city `<50 km`, (2) **BigDataCloud Free Client-Side Reverse Geocode** (`api-bdc.io`, CORS `*`, zero key, 1-line privacy note), or (3) formatted coordinates.
- **Shareable URLs & privacy guard**: Session-scoped query params (`city` or `lat`/`lon`/`name`/`tz`, `style`, `form`, `dark`, `lang`, `at`, `scrubDays`) override the current view without clobbering saved `localStorage` settings. Sharing *"Current Location"* exports the matched public city slug or `0.1°` (~11 km) rounded coordinates, never street-level GPS.
- **Offline PWA, Wake Lock & native bridge**: Ship `manifest.webmanifest` (`display: standalone`, `#000000`, `192`/`512`/`maskable` + `180×180` opaque `apple-touch-icon`), `viewport-fit=cover`, and an app-shell Service Worker so offline launches run live astronomy, lunar calendar, and cached weather immediately; request `navigator.storage.persist()` on user interaction/install. Back *"Keep Screen On"* with `navigator.wakeLock` (re-acquiring on `visibilitychange` with `try/catch` + next-tap fallback; zero silent-video hacks). Include one quiet *"Get the iOS / iPadOS / Apple Watch App"* link in Settings/About with zero on-dial nags.

### 8b.4 Cross-Platform Parity & Implementation Verification Gates
- **All-Weather Dial Parity ([ticket 071](../wayfinder/tickets/071-sky-dome-weather-scene-glass-and-rim-all-weather-optics.md)–[ticket 075](../wayfinder/tickets/075-reconcile-all-weather-spec-and-handoff.md))**: Mirror iOS **Atmospheric Profile** optics and behavioral gates in `web/src/dial/` (zero `ctx.filter`, reusing the offscreen scratch canvas): `WeatherScene` clouds/splashes/wind-slant, `GlassWind` (with blizzard snow mode and hail no-leaves rule), `GlassSun`, `GlassGoldenHour`, `GlassMoonlight`, `GlassAirQuality` (haze/dust veil), hail/glaze accents, Keeper/printing clearance, shared `KeeperProp`/`wearsMask`/`KeeperVignette` gates (removing the unguarded `vignetteIndex % 3` placeholder), and the updated `Ambient` Living Hand & v1 companion weather gates.
- **Golden JSON parity fixture (`web/fixtures/clockcore-golden.json`, `schemaVersion: 2`)**: Exported by an opt-in Swift test in `ClockCoreTests` covering ~85 deterministic vectors across northern/southern hemispheres, polar latitudes, lunar leap months, all 24 Solar Terms, `KeeperOutfit`/`KeeperProp`/`ThermalBand` boundary temperatures, `WeatherFace` freshness/desaturation, `DialTheme` darkness, and **`atmosphericCases`** (~30–35 vectors covering all 29 WMO codes incl. `97` + null carry-forward, freezing-rain/hail gates, Magnus dew-point mugginess, Beaufort wind tiers, raw PM2.5/PM10/dust/AOD haze/dust + 50% wet attenuation, daylight-gated `KeeperProp`, `wearsMask`, and `Ambient` / companion weather gates). Schema top-level keys: `{ schemaVersion: 2, ephemerisCases: [...], lunisolarCases: [...], keeperCases: [...], themeCases: [...], atmosphericCases: [...] }`. Asserted on every `cd web && npm test` (Vitest) run.
- **Visual & build gates**: `cd web && npm run typecheck && npm test && npm run build` (verify total first-load gzip `<= 90 KB`, zero `ctx.filter` occurrences via lint/grep); run the deterministic query-override Playwright Chromium snapshot script (`web/scripts/snapshot.ts`) across the full extreme & compound all-weather matrix (clear day, warm clear night, drizzle, downpour, hailstorm, freezing rain, light snow, blizzard, sunny gale, day/rime fog, PM2.5 haze, sandstorm, deep freeze, humid storm, all 5 `HandStyle`s, and mobile `390×844`) for side-by-side comparison against iOS `DialPreview` PNGs; verify live in Safari/WebKit and iOS Safari standalone PWA.

---

## 9. Technical Architecture
*Sources: [ticket 012](../wayfinder/tickets/012-swiftui-metal-architecture-spec.md), [ticket 016](../wayfinder/tickets/016-reconcile-widgets-and-spec-for-clean-dial.md)*

### 9.1 Modules
One Swift package, **`ClockCore`** (`platforms: [.iOS(.v15), .macOS(.v15), .watchOS(.v11)]`), shared across the iOS app (`PangmiClock`), iOS widget extension (`PangmiClockWidgets`), single-target watchOS app (`PangmiClockWatch`, `com.pangmiclock.app.watchkitapp`), and watchOS widget extension (`PangmiClockWatchWidgets`, `com.pangmiclock.app.watchkitapp.widgets`). `ClockCore` imports no UIKit or SwiftUI (`LocationFetcher.swift` guards iOS-only `isAuthorizedForWidgetUpdates`, accepts `WhenInUse` on iOS/watchOS, and checks `#available(iOS 26, macOS 26, watchOS 26, *)` for `MKReverseGeocodingRequest`). The browser **Web Dial** lives in a self-contained static TypeScript workspace under `web/` (`src/core/`, `src/dial/`, `src/ui/`), kept mathematically synchronized with `ClockCore` via checked-in golden JSON vectors (`web/fixtures/clockcore-golden.json`, §8b.4).

| Module | Responsibility |
|---|---|
| `EphemerisEngine` | Astronomy Engine (C, MIT) + Swift: solar/lunar position and altitude, phase, `χ − q` limb tilt, rise/set, twilight |
| `LunisolarEngine` | GB/T 33661-2017 calendar: lunar month/day, leap months, 24 Solar Terms, Gan-Zhi pillars, Zodiac |
| `DialGeometry` | `DialLayout(radius:)` constants (§9.2) and `KeeperState` resolution (temperature band + condition → outfit, expression, prop) |
| `WeatherSnapshot` | Codable Open-Meteo cache in the App Group container, freshness tier, WMO → category mapping |

### 9.2 `DialLayout` constants (fractions of radius `R`)
| Element | Value |
|---|---|
| Rehaut | `0.928R..0.985R` |
| Minute track | `0.892R..0.922R`; 5-minute ticks to `0.876R` |
| Batons | `0.785R..0.872R`, width `0.0145R` (double at 12, `±1.55°`) |
| 5-minute numerals | `0.735R`, `0.026R` |
| Forecast Ring | radius `0.908R`, width `0.024R` |
| Thermal Arc | radius `0.880R`, width `0.012R` (full dials), `0.017R` (compact widgets) |
| Hour hand | length `0.56R` (`0.60R` compact widgets), half-width `0.064R`–`0.084R` by style, tail `0.10R` |
| Minute hand | length `0.76R`, half-width `0.048R`–`0.064R` by style, tail `0.10R` |
| Thermal Spine | `16%..78%` of hand length |
| Second hand | length `0.82R`, width `0.012R`–`0.016R` by style, tail `0.22R`, counterweight radius `0.04R` |
| Center cap | `0.042R` |
| Keeper & Carriage | anchor `0.38R`, size `0.105R` (iPhone) / `0.17R` (iPad `R >= 330`, Large, Extra-Large); anchor `0.34R`, size `0.34R` (Small, Medium, StandBy) |
| Horizon hairline | `CY`, `CX ± 0.72R` |
| Sun / Moon orbit | radius `0.58R`, body radius `0.042R`, below-horizon alpha 22% |
| Dial Printing | §5.1 |

The only app/widget divergence is per-family composition (§8). Constants live in one place.

### 9.3 Keeper assets
Bundled vector assets (PDF/SVG, Preserve Vector Data) drawn in `Canvas` via `GraphicsContext.resolve(Image)`, composed from layers:
- **Body/outfit**: 6 feels-like states + offline gray.
- **Expression**: per-state default, plus startled (storm).
- **Prop**: none, umbrella, snow dusting, sunglasses.
- **Silhouette set**: single-tone outlines of every body and prop for `.vibrant` / `.accented`.
- Small, Medium, and StandBy draw the full figure enlarged; no separate simplified set is needed.

Designers edit the assets without code changes. `KeeperState` picks layers, so new props add an asset, not a code path.

### 9.4 Canvas vs Metal
- The entire Dial (plate, ambient weather, Sky Dome, Chapter Ring, Forecast Ring, printing, hands, Keeper) renders in one SwiftUI `Canvas` draw closure.
- Full-screen only, layered on top with `ShaderLibrary`: hand-bevel glint (`.colorEffect`, CoreMotion), Day/Night color grade (`.colorEffect`, solar altitude uniform), night lume bloom (`.layerEffect`).
- Ambient rain streaks and snow motes are drawn in the `Canvas` at the active frame-rate tier. Widgets use the same closure with shaders off, a static Sky Dome gradient per entry, and a faint static texture on Large and Extra-Large only.
- Solar altitude is computed once per frame on the CPU at `targetTimestamp` and reused for both the shader uniform and the Canvas geometry, so the grade and the Sun position never disagree.

### 9.5 Frame pacing
- iPhone/iPad: one `UIUpdateLink` (iOS 18+) or `CADisplayLink` (iOS 15–17) drives everything. `preferredFrameRateRange`: scrubbing `80-120Hz`, passive with 8Hz sweep `24-30Hz`, nightstand / Low Power / `.serious` thermal `10-15Hz` or 1Hz tick. Sample positions at `targetTimestamp`; switch between discrete thermal profiles (bloom off first); keep `CADisableMinimumFrameDurationOnPhone = true` on iPhone and respect the 60Hz Low Power cap.
- Apple Watch: `UIUpdateLink` and `CADisplayLink` are unavailable on watchOS. The Watch Dial shell drives frames via SwiftUI `TimelineView`: `.animation(minimumInterval: 1/30)` wrist-up (60 fps during active Crown scrub), 1 Hz `.periodic` in Low Power Mode, and `.everyMinute` (`context.date`) in Always-On (`isLuminanceReduced`).
- Browser (**Web Dial**): `requestAnimationFrame` capped at 30 fps passive, rising to 60 fps during active Rehaut scrubbing or Minute-Hand Mover bounces, dropping to 1 Hz + `DialMotion.still` under `prefers-reduced-motion: reduce`, and paused completely when `document.hidden` is true (§8b.1).

### 9.6 Threading
- Per frame, on main: solar altitude/azimuth, lunar position and phase (sub-millisecond).
- Per day, background `Task`: Solar Term instants, lunar month structure, Gan-Zhi, cached as `DayEphemeris`, rebuilt at local midnight or on city change.

### 9.7 Widget timeline source
The `TimelineProvider` builds every entry from the same `ClockCore` modules (ephemeris at that timestamp, cached `WeatherSnapshot`, `DialLayout`, `KeeperState`), so a 14:25 widget frame matches the app at 14:25.

### 9.8 Accessibility
- One VoiceOver summary that leads with the Keeper: *"1:15 AM. Snowman with snow on his hat: freezing, minus 6 degrees, snowing. Snow likely in 1 to 4 hours. Moon waxing gibbous, Sun below the horizon. Sunday, December 27. Leap 6th lunar month, 8th day, Major Heat."* Focusable invisible frames over the Keeper, Sky Dome, and printing.
- Reduce Motion: 1Hz tick, no glint, no bloom, frozen ambient weather, no heat shimmer, no scrub inertia.
- Increase Contrast: heavier hand and index strokes, flat plate, Keeper outlines thickened.
- Widgets use the same summary as their label.

### 9.9 App Store readiness
- **Entitlements**: App Groups; Location When In Use (*"to place the sun, moon, and weather on your dial for where you are"*). No WeatherKit entitlement.
- **Privacy manifest**: UserDefaults (settings), coarse location not linked to identity and not used for tracking, network access strictly to Open-Meteo commercial endpoints (`customer-api.open-meteo.com`, `customer-archive-api.open-meteo.com`, `customer-air-quality-api.open-meteo.com`), no third-party SDKs, no tracking domains.
- **Offline launch**: cold launch with no network shows time, sun, moon, and the Chinese calendar at once, with the gray Keeper until the first fetch.
- **Metadata**: Open-Meteo CC BY 4.0 attribution, age rating 4+, MIIT ICP filing before release on the China mainland storefront.

---

## 10. Monetization and Weather Quota
*Sources: [ticket 013](../wayfinder/tickets/013-monetization-and-weatherkit-quota-economics.md), [ticket 016](../wayfinder/tickets/016-reconcile-widgets-and-spec-for-clean-dial.md)*

1. **Free tier, zero weather calls**: ad-free offline timepiece with the Dial, hands, Sky Dome, Day/Night, Dial Printing, and the full cast of **Second-Hand Actors** and **Rim Cameos** (using offline solar, lunar, Solar Term, and calendar signals when weather is unavailable). The Keeper appears in his gray offline state with an "Observatory Pass" tap target in Telemetry.
2. **Observatory Pass** (~$6.99/yr, $0.99/mo with a 7-day trial, ~$24.99 lifetime): live weather (Spine, Keeper, second-hand motif, Forecast Ring, ambient weather), Hourly Weather Scrub, Almanac Scrub, all widgets and StandBy, 6 saved cities, Telemetry, optional acoustics. Marketed as the instrument suite, never as "weather data".
3. **Open-Meteo Commercial plan** (from ~$29/mo) funds the paid tier. Only Pass holders make calls. Guardrails:
   - Shared cap of **36 calls/day** across iPhone app + iOS widgets, with Apple Watch bounded by a dynamic fallback sub-cap of `min(8, max(0, 36 - syncedPhoneCountForToday))` (`8/day` unpaired) so paired iPhone + Watch stay within 36 calls/day total (§8a.3).
   - Deduplicate identical `0.02°` city keys across every widget and view.
   - Jittered exponential backoff (`1m → 5m → 15m → 60m`) on HTTP 429 / 5xx.
   - Quota exhaustion degrades exactly like offline (§7.6).
   - Plan volume per tier and usage-alert tooling: `[Inferred / To confirm]` against Open-Meteo's current commercial plan page before launch. Size the tier for active Pass holders × ≤1,080 calls/month.
4. **StoreKit 2, no backend**: `Product`, `Transaction.currentEntitlements`, `SubscriptionStoreView`, on-device JWS verification. Entitlement mirrored into the App Group so widgets check access offline.
5. **Web Dial free-tier boundary**: **Web Dial** (§8b) has zero accounts, zero web paywalls, and zero StoreKit/Stripe billing; live weather and Almanac Scrub stay 100% unlocked via direct per-visitor-IP browser calls to Open-Meteo's free API under CC BY 4.0 attribution.

---

## 11. Out of Scope
- Lock Screen widgets, Live Activities, macOS.
- Private or undocumented watchOS Watch Face entitlements, fake `HKWorkoutSession` or abused `WKExtendedRuntimeSession` keep-awake workarounds, watchOS 10 or earlier, and separate Watch-only paid StoreKit SKUs.
- Full iPad-density **Minute-Hand Living Props** and **Rim Cameos** on Apple Watch by default.
- Multiple dial skins or theme marketplaces.
- Custom stateful backend or weather database, SwiftWasm compilation of `ClockCore`/`DialKit`, and browser user accounts or web paywalls (**Web Dial** stays free, static, and local-first).
- Interior sub-dials, Retrograde Arcs, boxed date apertures (rejected 2026-12-27).
- Severe government weather alerts (not offered by Open-Meteo).
- Separate text-only Almanac StandBy widget.
