---
id: "044"
title: "Personified Keeper moods (peek-behind, singing, daytime nap, reading) and dial-wide rain umbrellas"
parent: map-007
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "043"
---

## Question

Specify the physical staging, layer ordering, emotional weighting, and rain-umbrella choreography for the new personified vignettes:

1. **`peekBehind` (hiding behind the Hour Hand)**: Exact multi-phase choreography (duck down -> slide cleanly behind the Hour Hand blade & Carriage rear cradle in a dedicated pre-blade pass -> shyly peek crown/ears + darting eyes + two little gripping paws over the blade edge -> pop back up into the Carriage), angle safety across 12h/3h/6h/9h, and `.snowman` / `.umbrella` compatibility.
2. **`sing`, `boredSleep`, and `readBook`**: Exact visual cues, micro-props (ascending fading `♪ ♫` notes, daytime yawn-to-chin-rest nap with floating `z z Z` and tap wake-up startle, open miniature hardcover book with occasional page turn), and weather/time-of-day affinity weights alongside the existing 12 vignettes.
3. **Dial-wide rain sheltering**:
   - Upgraded Keeper/Resident rainy-day umbrella behavior (wind-leaning canopy, rhythmic raindrop splash glints on the canopy, periodic shake-off motion, and thunderstorm ducking).
   - Which of the 13 **Second-Hand Actors** automatically carry a mini rain umbrella (leaf umbrella, mushroom umbrella, or tiny cloth umbrella) during `.rain` vs stay bare (aquatic/elemental actors like `.koiFish`, `.paperBoat`, `.raindrop`, `.windGust`, `.firefly`, `.snowball`)?

## Resolution

Locked the 4 new personified **Keeper Vignettes** (`peekBehind`, `sing`, `boredSleep`, `readBook`, expanding the repertoire from 12 to 16) and dial-wide rain sheltering contract:

1. **`peekBehind` (true behind-the-blade hide-and-peek)**:
   - Three-stage ~6 s choreography: `0..0.8 s` duck down -> `0.8..5.2 s` transfer to a dedicated **Pre-Blade Pass** drawn behind the Hour Hand blade and Carriage rear cradle (exposing only half-crown, ears, darting eyes peeking along gravity-up + gentle lateral offset away from the pointer tip, paired with two tiny gripping paws drawn on the foreground Carriage rim) -> `5.2..6.0 s` pop cheerfully back up into the Carriage.
   - Automatically excluded when `outfit == .snowman` or `prop.holdsUmbrella` so snow sculptures and umbrellas never clip awkwardly.
   - Eligible across all mild/non-rain weather (`2.0x` base weight, `+0.5x` playful boost for `pangmiCat` and `littleFox`).
2. **`sing`, `boredSleep`, and `readBook`**:
   - **`sing`**: happy closed eyes, rhythmic side-to-side head sway, open arms, and 2–3 ascending fading musical notes (`♪`, `♫`) drifting up-right (dark gold/ink by day, warm luminous gold by night). Boosted `2.5x` in clear/partly-cloudy mild daytime (`10°C..30°C`).
   - **`boredSleep`**: available during daytime as well as quiet hours — opens with a tiny chin-rest yawn, then leans softly onto the Carriage front lip with 2 gently rising `z` bubbles (`2.0x` boost during quiet afternoon `13:00..17:00` or overcast/cloudy skies); single-tapping startles the resident awake into a delighted hop.
   - **`readBook`**: holds an open miniature hardcover book with cream pages and occasional gentle page turn + quick skyward glance (`1.6x` weight in dry weather).
3. **Dial-wide rain sheltering**:
   - **Hour-Hand Resident umbrella upgrade (`.rain` / `.storm`)**: subtle wind-tilted canopy sway, rhythmic tiny water-splash glints popping off the canopy crown every ~1.2 s, periodic ~12 s canopy shake-off flick, and low protective ducking during thunderstorm `flinch > 0`.
   - **Second-Hand Actor mini umbrellas (`.rain` only)**: 5 character/terrestrial actors automatically carry bespoke mini rain shelters while pushing the second hand — `.mouse` (emerald lotus-leaf umbrella), `.ants` (lead ant carrying a clover rain canopy), `.acrobat` (red-and-white miniature circus parasol), `.ghost` (translucent sky-blue mini umbrella), and `.scarab` (tiny red mushroom umbrella). The remaining 8 aquatic/vehicle/elemental actors (`.koi`, `.paperBoat`, `.paperPlane`, `.miniTrain`, `.wind`, `.firefly`, `.comet`, `.bee`) stay bare.
