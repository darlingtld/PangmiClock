---
id: "074"
title: "Interactive all-weather scenario matrix prototype (extreme & compound states across day/night and surfaces)"
parent: map-011
labels:
  - wayfinder:prototype
status: closed
assignee: lingda_tang
blocked_by:
  - "071"
  - "072"
  - "073"
---

## Question

Build an interactive HTML5/Canvas throwaway prototype (`prototypes/074-all-weather-matrix/`) that visualizes the full **All-Weather Adaptation** design from [Sky Dome occlusion, DialTheme twilight cooling, WeatherScene/Glass layers, and ArtisticRim weather optics](./071-sky-dome-weather-scene-glass-and-rim-all-weather-optics.md), [Temperature Keeper, Hour-Hand Residents, props, and Keeper Vignettes all-weather dynamics](./072-keeper-residents-props-and-vignettes-all-weather-dynamics.md), and [Dial Companions, Minute-Hand Living Props, Weather Second Hand, and Living Hands all-weather rules](./073-dial-companions-minute-props-and-living-hands-weather-rules.md) so the human can visually inspect, compare, and tune every extreme and compound scenario before locking `spec/SPEC.md`:

- **Scenario Matrix (16+ presets)**: Clear bright day, Clear warm night (`28°C` — verify zero sunglasses & zero sunbeams), Overcast twilight, Light drizzle, Heavy downpour, Thunderstorm + hail, Freezing rain / sleet, Light snow, Blizzard (`-12°C` + 45 km/h wind), Sunny gale (40 km/h), Thick day fog, Rime night fog, PM2.5 haze/smog, Dust/sandstorm, Extreme deep freeze (`-18°C`), Sweltering humid storm (`36°C`), plus Aging / Offline / Almanac Scrub degradation states.
- **Interactive Controls**: Toggle solar altitude (noon / golden hour / twilight / midnight), surface size (iOS App / Widget Compact / Watch Dial), `HandStyle` (5 styles), `HandForm` (`Ambient` / `Classic` / Living), and `Hour-Hand Resident` (5 residents), showing active eligible pools for Keeper Vignettes, Second-Hand Actors, Minute-Hand Movers, and Minute-Hand Living Props in real time.
- **Key Questions to Resolve Visually**:
  - Do pale day plates (`darkness < 0.35`) keep haze, sandstorm, snow, freezing rain, and hail crisp without washing out the hands or Dial Printing?
  - Are Keeper props (mask/scarf, braced umbrella, breath puffs) and companion umbrellas readable at both App and Widget/Watch scales?
  - Does stacking background clouds + weather scene + glass layer + thermal frost/heat ever become visually noisy or obscure time-telling?

## Resolution

Approved the interactive All-Weather Scenario Matrix prototype ([prototypes/074-all-weather-matrix/index.html](../../prototypes/074-all-weather-matrix/index.html)) after automated 76-case (`19 scenarios × 4 solar altitudes`) contradiction checking and visual inspection across all 19 scenarios, 5 surfaces (`App`, `Widget L`, `Widget S`, `Watch`, `StandBy`), 5 `HandStyle`s, 7 `HandForm`s, and 5 **Hour-Hand Residents**.

### Validated Verdict & 5 Refinements Folded Into the Design Contract
1. **Zero rule contradictions across all 76 scenario × solar combinations**: no night sunglasses, no laundry in gales, no `windLeaves` in blizzards, no `starStream` in rainy nights, and healthy pool diversity (`>= 4` Second-Hand Actors, `>= 3` Minute-Hand Movers, `>= 2` Keeper Vignettes in every state).
2. **Severe-hazard `stretch` suppression**: added `stretch` to the severe-weather leisure exclusion list so the Keeper never yawns and stretches during thunderstorms, blizzards, gales, or blowing sandstorms.
3. **Gust gate on `windChime`**: added `gustKmh < 50 km/h` to `MinuteHandPropDirector` for `windChime` so strong gusts suppress the glass chime even when 10 m mean wind sits below Beaufort 7.
4. **Capped warm plate blending (`max`, not additive) & low-transmittance `sunbeams` cutoff**: when hot weather (`ThermalDecor` heat) coincides with `dust` / sandstorm tinting, cap the combined warm plate mix by `max(heatMix, dustMix)` instead of stacking both; also suppress `WeatherScene.sunbeams` whenever atmospheric transmittance `<= 0.2`.
5. **Hail wind-layer cleanup & high-contrast mask outline**: skip blowing leaves in `GlassWind` during `.hail` (rendering wind streaks + hailstones only, matching blizzard cleanliness), and enforce a dual-polarity edge stroke on the haze/dust mask so light-furred residents (`littleRabbit`, `snowman`) stay crisp at Widget and Watch scales.
