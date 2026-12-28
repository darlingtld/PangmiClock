---
id: "027"
title: "Keeper Vignette pacing, castSeed randomization, cross-hand reactions, and priority preemption"
parent: map-004
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by: []
---

## Question

Define the deterministic timing engine, randomization weighting, cross-hand ecological reactions, and preemption hierarchy that bring the **Temperature Keeper** to life without turning the center of the Dial restless.

Specifically decide:

- **Idle rhythm & vignette envelope**: Lock exact quiet-interval range (`8–18 s`), vignette duration range (`4–8 s`), and smooth entry/sustain/exit phasing so movements feel unhurried and natural rather than snappy loops.
- **Deterministic seeding & anti-repeat**: How does `DialFrame.castSeed` (fresh on cold launch and `>30 s` background return) seed the Keeper's vignette sequence, what cooldown prevents repeating the same vignette back-to-back, and how does context weighting bias circadian (dawn/day/dusk/night), weather, feels-like, and offline states?
- **Cross-hand micro-reactions**: When a **Second-Hand Actor** sweeps near the hour hand's angle or a minute-hand visitor (`BirdVisit`) lands and knocks the hand, how often and how subtly should the Keeper glance over, wave, or duck without creating visual noise?
- **Preemption priority stack**: Lock the exact priority order and smooth blending when simultaneous events collide (thunderstorm `GlassLightning` `0.3 s` startle, direct user tap reaction, top-of-hour `:00` celebration, every-minute stepping hop, scheduled **Keeper Vignette**, and ambient breathing/blinking).

## Resolution

Locked the deterministic pacing engine, `castSeed` randomization, cross-hand ecological micro-reactions, and 6-level preemption hierarchy for **Keeper Vignettes**:

### 1. Variable Pacing & First-Glance Envelope
- Replace the rigid 15-second loop with seeded variable cycles driven purely by `DialFrame.castSeed`:
  - **Quiet breathing baseline**: `8–16 s` (gentle breathing, natural blinking, occasional mild cold breath puff in freezing weather — no repetitive robotic shivering).
  - **Vignette arc**: `5–7 s` smooth envelope — `0.7 s` smoothstep ease-in (sitting down / raising prop), `3.6–5.6 s` active sustain, and `0.7 s` smoothstep ease-out back to standing.
  - **First-glance quick start**: On cold launch or foreground return after `> 30 s`, the opening quiet gap shortens to **`~1.5 s`** so the user catches a lively vignette within two seconds of looking at the clock.

### 2. Deterministic Shuffle, Cooldown & Context Weighting
- Fully pure function of `DialFrame.castSeed` (zero mutable renderer state, 100% deterministic in tests).
- **Anti-repeat cooldown**: Every vignette obeys a **minimum 3-cycle cooldown** before repeating (gracefully degrading to no back-to-back repeats whenever a constrained weather pool has fewer than 4 eligible entries).
- **Gentle context weighting**: Universal posture vignettes carry `1.0x` baseline weight; vignettes matching current feels-like tier, weather, or solar phase (warm cup in cold, snowball in snow, umbrella rain play in rain, stargaze on clear night, doze late at night, big stretch at dawn) receive **`2.5x`** affinity weight.

### 3. Subtle Cross-Hand Micro-Reactions
- **Minute-hand visitor arrival (`0s..1.2s`)**: When the sparrow, owl, or flying squirrel lands and knocks the minute hand, the Keeper glances toward the minute-hand tip (with an occasional subtle nod) without interrupting his main pose.
- **Passing Second-Hand Actor (`|secondDeg - hourDeg| < 18°`)**: Whenever the Keeper is not dozing or peering through his spyglass, a seeded **~35% chance** triggers a subtle clockwise head/eye follow (and occasional brief wave) as the second-hand actor sweeps past.

### 4. Six-Level Preemption Priority Stack & Smooth Minute-Boundary Stand-Up
From highest to lowest priority (strictly one authoritative motion driver per frame):
1. **Thunderstorm `GlassLightning` `0.3 s` startle** (expression & shoulder flinch overlay only).
2. **Direct user tap reaction** (detailed in ticket `028`).
3. **Top-of-hour `:00` Hat Tip celebration (`2.5 s`)** (replaces that minute's normal step and idle).
4. **Every-minute stepping hop (`0s..0.9s`)** — if a seated or prop vignette is still running at `59.4 s`, it smoothly eases back to standing over `59.4s..60.0s` (`0.6 s`) so there is never an abrupt snap into the step.
5. **Scheduled Keeper Vignette (`5–7 s`)**.
6. **Ambient breathing, blinking, and subtle cross-hand glance**.
