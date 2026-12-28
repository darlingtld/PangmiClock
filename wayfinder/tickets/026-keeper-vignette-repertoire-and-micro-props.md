---
id: "026"
title: "Keeper Vignette repertoire, posture transformations, and outfit-aware micro-props"
parent: map-004
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by: []
---

## Question

Design and lock the v1 catalog of **Keeper Vignettes** for the **Temperature Keeper** across all four creative dimensions so he feels genuinely alive across every season, temperature band, and time of day without ever blurring his feels-like outfit or weather prop.

Specifically decide:

- **Posture transformations**: Which distinct body postures beyond upright standing make the cut (e.g. sitting down on the hour hand and swinging legs, full overhead stretch and yawn, cheerful mini dance / rhythm sway, curious lean-and-peer), and how does **Snowman** (no legs) substitute cleanly for leg-based postures?
- **Outfit- and weather-specific micro-props**: Which charming temporary props pair with each feels-like tier (`.snowman`, `.parka`, `.bundled`, `.content`, `.summer`, `.melting`, `.offline`) and weather condition (e.g. steaming warm mug in cold, tossing a tiny snowball, miniature brass spyglass on clear days/nights, popsicle in summer heat, tilting umbrella to catch raindrops in rain), and how do they coexist when the Keeper is already holding an umbrella or folding fan?
- **Circadian & top-of-hour rituals**: Which solar-time routines (dawn stretch, afternoon chill, late-night drowsy nodding off with subtle floating `z`, stargazing) and top-of-hour (`:00`) celebrations (e.g. tipping his hat / celebratory hop) make the lineup?
- **Spatial & legibility guardrails**: Confirm every posture and micro-prop stays compact inside `0.75 * keeperSize`, keeps the air-temperature label under his feet legible, and works cleanly in pure SwiftUI `Canvas` paths.

## Resolution

Locked the v1 12-vignette **Keeper Vignette** repertoire, Snowman substitutions, weather-prop coexistence rules, offline availability, and spatial bounds:

### 1. Twelve Keeper Vignettes (Four Dimensions)
| # | Vignette | Category | Affinity / Eligibility | Visual Action |
|---|---|---|---|---|
| 1 | **Sit & Swing Legs** (坐针晃腿) | Posture | Universal | Sits directly on the hour hand swinging both legs alternately with a relaxed lean and smile. |
| 2 | **Big Stretch & Yawn** (伸懒腰打哈欠) | Posture | Universal (boosted at dawn) | Raises both arms overhead in a full stretch with a round yawn, then settles back down. |
| 3 | **Cheerful Sway Dance** (轻快摇摆舞) | Posture | Universal | Alternating tiptoe hops and rhythmic torso/arm sway like a silent waltz. |
| 4 | **Lean & Peer** (俯身远眺) | Posture | Universal | Leans slightly forward shading his eyes to scan the far rim of the Dial. |
| 5 | **Warm Cup Sip** (捧热杯哈白气) | Micro-Prop | `.parka`, `.bundled`, chilly mornings | Holds a tiny terracotta mug with both hands, takes a warm sip as 2 faint steam wisps rise. |
| 6 | **Snowball Juggle** (抛接迷你雪球) | Micro-Prop | `.snowman`, snowy weather | Gently tosses and catches a miniature snowball with a soft bounce. |
| 7 | **Brass Spyglass** (举黄铜望远镜) | Micro-Prop | `.content`, `.bundled`, `.offline`, clear day/night | Raises a compact brass observatory spyglass to sweep along the horizon/sky. |
| 8 | **Popsicle & Mop Brow** (迷你冰棍 / 擦汗歇息) | Micro-Prop | `.summer`, `.melting` | Enjoys a miniature two-tone popsicle to cool down or mops his brow with a tiny white handkerchief. |
| 9 | **Umbrella Rain Play** (歪伞接雨滴) | Micro-Prop | Rain (`.umbrella`) | Tilts his umbrella slightly and extends his free right hand to catch 2 tiny bouncing raindrops. |
| 10 | **Late-Night Doze** (深夜打盹) | Circadian | Night (`sunAltitude < -3°`) | Head nods drowsily with 2 faint tiny floating `z`s before startling awake with a quick shake. |
| 11 | **Stargaze** (仰望星空) | Circadian | Clear night | Hands behind back / on hips, tilts head upward peacefully toward the moon and stars. |
| 12 | **Top-of-Hour Hat Tip** (整点举帽致意) | Ritual | Every `:00` top of the hour (2.5 s) | Cheerful celebratory hop while tipping his hat brim (hatless `.summer`/`.parka` wave both arms joyfully). |

### 2. Snowman Substitutions (No Legs)
- **Sit & Swing Legs** -> Squishes softly downward into a cozy puddle-bounce, rocking side to side while his top hat tilts and straightens.
- **Cheerful Sway Dance** -> Upper snowball bounces and twists playfully while twig arms alternate in lively arcs.
- **Late-Night Doze** -> Top hat slides slightly down over one eye as he nods, popping straight back up when he wakes.

### 3. Existing Weather-Prop Coexistence Rules
- **Rain (`.umbrella`, left hand)**: Automatically filters out two-handed props (Warm Cup, Brass Spyglass); allows Umbrella Rain Play, Sit & Swing Legs, Cheerful Sway Dance, one-armed Stretch, Late-Night Doze, and Lean & Peer so arms never clip.
- **Storm (`.storm`, inside-out umbrella)**: Stays devoted to bracing against the gale (tilting hat, leaning into gusts, and 0.3 s lightning flinch); no casual leisure props appear during a storm.
- **Heat (`.melting`, folding fan)**: Folding fan tucks away cleanly for the 4-8 s duration of Popsicle / Mop Brow, then resumes fanning smoothly.

### 4. Offline Availability & Spatial Bounds
- **Offline (`.offline` gray vest)**: Runs all 8 non-weather vignettes (4 postures, Brass Spyglass, Late-Night Doze, Stargaze, Top-of-Hour Hat Tip) so free/offline users enjoy rich living motion.
- **Spatial Clearance**: Every posture, prop, steam wisp, snowball, and floating `z` stays strictly inside the `0.75 * keeperSize` PrintingPlacement obstacle radius; seated legs never encroach on the air-temperature label at `1.04 * u`.
