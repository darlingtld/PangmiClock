---
id: "014"
title: "Clean-dial encoding: hinting weather, sun/moon, and calendar via hands and background"
parent: map-001
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by: []
---

## Question

The user rejected interior sub-dials / "small widgets inside the clock" (superseding the twin 9h/3h Retrograde Arc sub-dials, recessed 12h Celestial Horizon Disc, and boxed 6h apertures from tickets `005`, `006`, `007`, and `011`). Instead, the **Dial** must stay clean and unobstructed, expressing meteorological, astronomical, and calendar information directly through the **clock hands (hour hand, minute hand, second hand) and the full dial background / perimeter**.

Settle the complete clean-dial encoding model:

- **Weather via hands and/or background**: How do the **hour hand**, **minute hand**, **second hand** (shape, silhouette, color/finish, lume, tip ornament, dual-role counterweight, or subtle kinetic behavior), and the **full dial background** (atmospheric texture, precipitation/cloud/sky cues, gradient warmth/coolness, perimeter track) encode current weather condition, temperature, and approaching precipitation so they remain unmistakably legible without adding sub-dial widgets?
- **Sun, Moon, and Day/Night via background and hands**: Without a recessed 12 o'clock disc, how does the full **Dial** background (and/or a hand or clean perimeter arc) express real-time day/night, sunrise/sunset twilight progression, solar position, and true local moon phase ($\chi - q$)?
- **Gregorian date and Chinese lunisolar calendar (including 24 Solar Terms) without boxed sub-widgets**: How are Gregorian date, Chinese lunar date (with leap months), and active **Solar Term** integrated cleanly into the dial face, peripheral **Chapter Ring** / **Rehaut**, or subtle floating typography across English, Simplified Chinese, and Traditional Chinese without looking like embedded widgets?
- **Offline / stale weather expression**: When weather is aging (3-12h) or unavailable (>12h / offline / **Almanac Scrub**), how do the hands and background return cleanly to neutral horological styling without parked sub-dial needles or error banners?
- **Legibility hierarchy**: How do we guarantee civil time reading stays effortless at arm's length even while the hands and background carry rich weather and celestial cues?

## Resolution

Locked the clean-dial encoding model with **zero embedded interior sub-dials or boxed widgets**. All meteorological, astronomical, and calendar signals live directly in the **Main Hands**, the full-dial **Sky Dome**, the outer **Chapter Ring**, and frameless **Dial Printing**:

1. **Expressive Main Hands (Zero 4th Hand)**:
   - **Hour & Minute Hands — Thermal Spine**: Preserve crisp, high-contrast chamfered metal bevels (thermally blued steel in daylight, satin rhodium + BGW9 **Lume** at night) so time reading never loses contrast against warm dusk or cool twilight skies. Encode current air temperature inside a narrow central **Thermal Spine** inlay:
     - `< 0°C`: glacial frost-silver
     - `0..15°C`: cool ice-blue
     - `15..25°C`: neutral satin steel / champagne
     - `25..32°C`: warm bronze
     - `> 32°C`: heated vermilion-copper
   - **Weather Second Hand — Condition Motif & Counterweight**: Encode the 7-category WMO sky state via sculpted counterweight geometry and tip accent on the 8Hz hi-beat sweep second hand:
     - Clear (`0,1`): warm-gold solar disc counterweight
     - Partly Cloudy / Overcast (`2,3`): soft brushed silver ring counterweight
     - Mist / Haze (`45,48`): frosted misted silver tip
     - Rain (`51..55,61..65,80..82`): cobalt droplet counterweight + tip accent
     - Snow / Ice (`56,57,66,67,71..77,85,86`): silver crystalline star counterweight
     - Storm (`95,96,99`): **Observatory Vermilion** bolt/split counterweight + tip accent

2. **Full-Dial Sky Dome (Sun, Moon, Day/Night & Restrained Weather Atmosphere)**:
   - The entire unobstructed circular **Dial** shifts smoothly across the 5-band solar-altitude **Day/Night Transformation** curve (porcelain daylight -> rose-gold dawn / amber dusk -> slate twilight with polarity crossover at `-3°..-4.5°` -> obsidian midnight + `#000000` OLED surround).
   - **Open 9h-to-3h Horizon & Orbital Sun/Moon**: A whisper-thin horizon line spans the 9 o'clock (East) to 3 o'clock (West) midline; the muted-gold **Sun** and true observer-local **Moon** ($\chi - q$ with subtle dark-slate earthshine) glide smoothly along an open, frameless ~0.58R orbital arc (rising left, culminating toward 12h, setting right, dimming gently below the midline).
   - **Ambient Weather Atmosphere**: Restrained physical meteorology layered across the full dial (sunlit ceramic warmth, soft drifting cloud veil, matte haze diffusion, fine diagonal rain micro-streaks, sparse drifting snow motes, deep storm slate) strictly capped at **~15% visual prominence** over the solar base so hands, indices, and typography stay crisp at arm's length. Always-Dark bedside mode locks ultra-low-glare static dark styling; iOS **Reduce Motion** freezes all atmospheric movement.

3. **Clock-Native Upcoming Precipitation — Forecast Ring**:
   - Along the outer **Chapter Ring** railroad track, spanning up to **+11 hours clockwise** from the current hour hand (so it never overlaps "now"), tint any upcoming hour whose Open-Meteo `precipitation_probability >= 30%`:
     - **Rain**: translucent cobalt blue
     - **Snow / Ice**: pale frost-silver
   - Scale opacity/weight smoothly from `30%` to `100%` probability; omit the arc completely when the next 11 hours stay dry.

4. **Frameless Dial Printing (Gregorian + Chinese Lunisolar + 24 Solar Terms)**:
   - Zero rectangular frames, zero chamfered cutout boxes. Print understated horological typography directly on the calm lower dial plate around 6 o'clock (with **Main Hands** sweeping solidly over it with natural cast shadows):
     - Gregorian weekday + month + day (`FRI · DEC 25` / `周五 · 12月25日` / `週五 · 12月25日`)
     - Chinese lunar month/day + current active **Solar Term** using the custom GB/T 33661-2017 formatter (`冬月十六 · 冬至` / `闰六月初八 · 大暑` on one Songti line in CJK; clean two-line Serif `Leap 6th Mo · 8` / `Major Heat` in English), with muted warm-gold accent on leap-month prefixes and exact Solar Term entry days.
   - Full numeric details (exact temperature, feels-like, barometer + 3h trend, wind, UV, sunrise/sunset/moonrise/moonset, four Gan-Zhi pillars, 12 Zodiac, next Solar Term countdown) remain in the tap/swipe **Telemetry Sheet** (iPhone) and toggleable **Telemetry Margin** (iPad).

5. **Offline & Stale Weather Expression**:
   - When weather is aging (`3-12h`) or unavailable (`>12h`, offline cold launch, or outside the forecast window during **Almanac Scrub**), smoothly desaturate the **Thermal Spine**, **Weather Second Hand** motif accent, atmospheric texture, and **Forecast Ring** back to neutral blued-steel / satin-rhodium horological finish and pure solar day/night sky — zero parked needles, zero error banners.
