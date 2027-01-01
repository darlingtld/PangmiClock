---
id: "071"
title: "Sky Dome occlusion, DialTheme twilight cooling, WeatherScene/Glass layers, and ArtisticRim weather optics"
parent: map-011
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "070"
---

## Question

Using the locked **Atmospheric Profile** from [Atmospheric Profile data model, WMO/AQI modifier thresholds, and dual-endpoint budget contract](./070-atmospheric-profile-data-model-and-air-quality-contract.md), decide every background, sky, crystal-glass, and rim optical rule across all weather states, solar altitudes, and surfaces:

1. **Sky Dome & Day/Night Transformation (`DialRenderer.drawSky`, `DialTheme`)**:
   - Define Sun & Moon opacity, halo attenuation, and tinting under `partlyCloudy`, `overcast`, `mist`, `rain`, `snow`, `storm`, haze, and sandstorm — keeping astronomical positions subtly readable without harsh sunny discs shining through blizzards or storms.
   - Extend `DialTheme.cooling` across golden hour (`0°..12°`), civil twilight (`-6°..0°`), `.snow`, haze, and sandstorm (muted warm-ochre dust veil, cool-slate blizzard plate, damped cloudy sunset) while preserving legibility of hands and **Dial Printing**.
   - Fix clear-night `sunbeams` (suppress below horizon; align nighttime atmospheric glow with Moon/stars instead).
2. **WeatherScene & Glass Layers (`WeatherScene.swift`, `Glass*.swift`, `ThermalDecor.swift`)**:
   - Add background cloud decks for `.rain` and `.snow`, scale particle density/size by precipitation intensity (drizzle vs heavy rain, flurries vs heavy snow), and couple rain slant, snow drift, and cloud drift speed to wind speed.
   - Define visual grammar for compound and newly distinguished states: **blizzard** (`snow` + high wind streaks in `GlassWind`), **freezing rain / sleet / hail** (glaze ice sheen, fast angled ice pellets / bouncing hailstones), **rime fog** (WMO `48` frosted mist), **PM2.5 haze/smog** (muted pale-amber/slate veil softening contrast without obscuring hands), and **dust/sandstorm** (warm ochre drifting particulate veil + wind streaks).
   - Ensure pale-plate visibility (`darkness < 0.35`), Keeper/printing clearance, and deterministic `.snapshot` widget freeze-frames for every new layer.
3. **ArtisticRim & Cross-Surface Degradation**:
   - Define subtle, style-faithful `ArtisticRim` outer-halo weather responses (storm dimmed + flash sync, blizzard frost shimmer, sandstorm muted ochre) that never break the 5 `HandStyle` silhouettes.
   - Lock exact per-surface degradation across iOS/iPadOS `.app`, `.widgetFull`, `.widgetCompact`, `.watch`, StandBy `mono`, and Safari-safe `Web Dial` Canvas 2D (closing `web/src/dial/glassWeather.ts` parity gaps: clouds, `GlassWind`, sun/moon/golden-hour cues, and clearance).

## Resolution

Locked all background, sky-dome, crystal-glass, outer-halo, and cross-surface optical rules across every **Atmospheric Profile** state (building on [Atmospheric Profile data model, WMO/AQI modifier thresholds, and dual-endpoint budget contract](./070-atmospheric-profile-data-model-and-air-quality-contract.md)):

1. **Sky Dome Occlusion & Celestial Transmittance (`DialRenderer.drawSky`, `WeatherScene`, `GlassSun`/`GlassStars`/`GlassMoonlight`/`GlassGoldenHour`)**:
   - Preserve PangmiClock's astronomical readability by attenuating rather than erasing Sun & Moon discs under cloud/weather:
     - `clear` / `partlyCloudy`: `0.95` alpha (softened warm-amber halo when light haze/dust is present).
     - `overcast` / `mist` / `rain` / `snow` / `haze.moderate`: `0.40–0.55` alpha with tightened, muted halo.
     - `storm` / `heavy` precip / `rimeFog` / `haze.heavy` / `dust.heavy`: `0.22–0.28` alpha so celestial position remains quietly legible without glaring through severe weather.
   - Gate `WeatherScene.sunbeams` strictly to daytime (`sunAltitude > -0.833°`), removing below-horizon rays on clear nights so night optics come purely from `GlassStars` and `GlassMoonlight`.
   - Multiply `GlassSun`, `GlassGoldenHour`, `GlassStars`, and `GlassMoonlight` by an atmospheric transmittance factor (dropping stars and harsh solar glare to `0–0.2` in heavy haze/sandstorms while softening lunar halos in light/moderate haze).

2. **Full-Altitude `DialTheme` Weather Cooling & Air-Quality Plate Tints**:
   - Extend `DialTheme.cooling` smoothly across golden hour (`0°..12°` at `0.75×` strength) and civil twilight (`-6°..0°` at `0.50×` strength), and add cool silver-blue snow cooling (`0.16` snow, `0.26` blizzard) so overcast/rainy/snowy dawns and dusks no longer wash out into clear-sky sunsets.
   - Add restrained, `1 - desaturation`-scaled atmospheric plate shifts (clamped for extreme CAMS values to protect hand and **Dial Printing** contrast):
     - `haze`: muted slate-taupe wash (day mix toward `0xD5D0C5` capped at `0.28`; night dark floor softened to `0x161A22`).
     - `dust` / sandstorm: matte ochre-sand wash (day mix toward `0xDFC396` capped at `0.34`; night muted amber-umbral `0x221A12`).
     - `oppressive` mugginess: no global plate tint (keep thermal heat shimmer + Keeper cues visually distinct from dust).

3. **`WeatherScene` & Crystal Glass Layers (`Glass*.swift` + new `GlassAirQuality`)**:
   - **Background clouds & intensity/wind coupling (`WeatherScene`)**: add upper cloud decks during `.rain` and `.snow` scaled by `cloudDensity` & intensity; scale raindrop/snowflake density, stroke weight, and rim splashes across `light` / `moderate` / `heavy` (finer drizzle vs heavy downpour); couple rain slant, snow horizontal drift, and cloud scroll speed to `wind.tier` and `gustKmh`.
   - **New compound & phase optics** (respecting pale-plate `darkness < 0.35` painted dark-edge contrast, `.plusLighter` on dark plates, Keeper/printing clearance, and deterministic `Companions.rand` salts for `.snapshot` widgets):
     - **Blizzard** (`snow` + `wind >= windy`): `GlassWind` switches from leaves to high-speed icy-white horizontal driving-snow streaks and fine snow grit across the crystal.
     - **Freezing rain / sleet**: mix specular ice pellets into precipitation + add a thin rim glaze-ice sheen over the crystal edge alongside `ThermalDecor` frost.
     - **Hail** (`99` and intensity-gated `96`): draw fast angled faceted white hailstones + subtle bottom-rim bounce flecks between lightning and rain layers, clear of Keeper and printing.
     - **Rime fog** (`rimeFog` / WMO `48`): layer delicate crystalline rim frost speckles over `GlassMist` condensation.
     - **Haze & Dust (`GlassAirQuality`)**: sits alongside `GlassMist`/`GlassWind`; renders a soft low-contrast atmospheric veil cleared gently around the Keeper for `haze`, and warm ochre drifting particulates (plus horizontal crystal sand-streaks when `blowing == true`) for `dust`, strictly clearing Keeper face and **Dial Printing**.

4. **Restrained `ArtisticRim` Outer-Halo Weather Coupling**:
   - Keep all 5 `HandStyle` outer-halo geometries intact and limit weather reactions to 4 high-signal extremes:
     - `storm`: dim steady halo to `0.72×` and trigger a brief cool violet-white side pulse synced with `GlassLightning` strikes.
     - Blizzard / `rimeFog`: subtle icy-silver tint shift and slightly brisker flow.
     - Severe/blowing `dust`: muted amber-ochre tint and softer specular edge.
     - Non-storm `gale+`: accelerate halo flow/pulse phase (`1.4×`).
     - Mild/ordinary weather leaves the 5 styles untouched.

5. **Cross-Surface Degradation & `Web Dial` Parity**:
   - **iOS/iPadOS `.app`**: full optics stack including `GlassAirQuality` and `ArtisticRim` weather responses.
   - **Widgets (`.widgetFull` / `.widgetCompact`)**: deterministic `.snapshot` freeze-frames of core layers (clouds, precip/hail/blizzard, mist/rime, haze/dust veil) scaled via `thermalScale` (`1.6×`/`2.4×`), omitting outer halo and fine micro-grit.
   - **Apple Watch (`.watch`)**: core interior weather layers with reduced particle counts, Keeper/printing clearance, zero offscreen blur filters, and no outer halo or fine glaze texture.
   - **StandBy `mono`**: early exit across all weather and glass layers (pure monochrome horology).
   - **`Web Dial` (Safari-safe Canvas 2D)**: close parity gaps in `web/src/dial/` by adding `WeatherScene` clouds/splashes/wind-slant, `GlassWind` (with blizzard snow mode), `GlassSun`, `GlassGoldenHour`, `GlassMoonlight`, `GlassAirQuality` (reusing offscreen scratch canvas, zero `ctx.filter`), hail/glaze accents, and Keeper/printing clearance within existing 30 fps passive / `prefers-reduced-motion` still budgets.
