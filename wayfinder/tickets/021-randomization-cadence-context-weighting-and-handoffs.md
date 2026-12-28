---
id: "021"
title: "Randomization engine, shift-change cadence, context weighting, and transition choreography"
parent: map-003
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by: []
---

## Question

Define the two-layer randomization system and shift-change choreography so the user gets a fresh, unhurried surprise every time they glance at PangmiClock, both on quick app opens and during long desk-clock sessions.

Specifically decide:

- **Session and wake freshness vs `DialFrame` determinism**: How does a fresh random seed get minted on app launch and foreground return (and optional manual re-roll if adopted) while keeping `DialRenderer` deterministic for any given `DialFrame` and testable in `CompanionTests`?
- **Desk-session rotation cadence**: When the clock sits live on a desk, how often does the active **Second-Hand Actor** rotate (e.g., every 1, 3, or 5 minutes, or variable multi-minute shifts), and what non-repeating shuffle-bag / cooldown rules prevent repeats across consecutive looks?
- **Context weighting**: How strongly do solar day/twilight/night, live weather condition, feels-like temperature, moon phase, 24 Solar Terms, and lunar holidays bias the draw pool? How does the pool behave when weather is unavailable or offline, and when should severe wind (`>= 20 km/h`) or storm override vs weight the draw?
- **Rarity tiers**: Define concrete probability tiers for resident actors, context-boosted actors, rare actors, and mid-minute **Rim Cameos** so rare moments feel special yet actually happen in normal weekly use.
- **Shift-change choreography**: How does one **Second-Hand Actor** hand off the second hand to the next (at the minute boundary, off the rim, or via a brief dissolve/relay) so transitions feel natural and never clash with the minute-hand bird landing (`56s..6.5s`)?

## Resolution

Locked the two-layer randomization engine, context weighting, rarity tiers, and non-overlapping minute choreography for **Second-Hand Actors** and **Rim Cameos**:

### 1. Deterministic Seeding & Wake Freshness
- Add a pure value field `castSeed: UInt64` to `DialFrame` so `DialRenderer` and unit tests remain 100% deterministic for any given `DialFrame`.
- `ClockModel` mints a fresh `castSeed` on **cold launch** and whenever the app **returns to foreground after > 30 seconds in the background** (brief < 30s app switches keep the current actor stable without jarring jumps).
- Remember the last active actor across seed refreshes so a wake re-roll never immediately repeats the actor the user just saw.

### 2. Desk-Session Shift Cadence & Anti-Repeat Rules
- **Variable Shift Length**: Each live shift lasts a pseudo-random whole number of minutes in **`2...4` minutes** (derived from `castSeed`), avoiding a mechanical fixed interval.
- **Cooldown Shuffle**: Weighted random selection enforces a **minimum 4-shift cooldown** before any resident actor can return, guaranteeing rich variety during long desk sessions.

### 3. Context Weighting, Wind Override, and Offline Fallback
- **Gentle Affinity Weighting**: All eligible resident actors carry a `1.0x` baseline weight; actors matching current solar phase, weather, feels-like temperature, moon phase, Solar Term, or lunar holiday receive **`2.5x–3.0x`** weighting (never monopolizing the pool).
- **High-Wind / Storm Balance**: When wind speed `>= 20 km/h` or category is `.storm`, **Puffing Wind Cloud** rises to **~50% draw weight** instead of 100% takeover, leaving the remaining ~50% open to other actors (such as Paper Airplane, Origami Paper Boat, Clockwork Mini Train, or Tightrope Acrobat).
- **Offline / No-Weather Fallback**: When `weather.freshness == .unavailable`, weather weights drop cleanly and the engine weights solely on offline solar altitude, moon phase, 24 Solar Terms, and lunar date, keeping all 10 residents and 3 rare actors available.

### 4. Rarity Tiers & Rim Cameo Pacing
- **Rare Surprise Actors**:
  - During eligible night / late-night windows, the rare tier (**Shy Little Ghost**, **Mini Comet**, **Jade Rabbit**) holds a combined **10%–12%** draw probability per shift.
  - On full moon nights (`moonIllumination >= 0.95`) or Mid-Autumn night, **Jade Rabbit** independently boosts to **~25%**.
  - During daytime, **Shy Little Ghost** and **Mini Comet** stay nocturnal-only, while **Jade Rabbit** retains a **~2%** ultra-rare cameo chance.
- **Rim Cameo Cadence**: Replace fixed `minute % 3 == 0` with a **~40% per-minute** seeded trigger guarded by spacing bounds: **at most 2 consecutive cameo minutes** and **at most 4 consecutive quiet minutes**.

### 5. Three-Zone Non-Overlapping Minute Timeline
Partition every 60-second cycle into three strictly disjoint performance windows so characters never visually collide:
- **`56s..6.5s`**: Minute-hand visitor exclusive (`BirdVisit`: sparrow, owl, flying squirrel arrival, knock, perch, and departure).
- **`8s..11s`** *(shift-change minutes only)*: **Second-Hand Actor** 3-second relay handoff (first 1.5s outgoing actor fades/exits off-rim or upward, next 1.5s incoming actor enters smoothly onto the moving second hand with zero hand pause).
- **`12s..50s`**: **Rim Cameo** exclusive stage window.
