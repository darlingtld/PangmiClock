---
id: "023"
title: "Rim Cameo playbook, actor-specific reactions, and micro-theater pairings"
parent: map-003
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by:
  - "020"
  - "021"
---

## Question

Design the **Rim Cameo** library and micro-theater pairings (building on the roster from [Second-Hand Actor roster, motion archetypes, and poetic imagination bounds](./020-second-hand-actor-roster-and-motion-archetypes.md) and the cadence/weighting rules from [Randomization engine, shift-change cadence, context weighting, and transition choreography](./021-randomization-cadence-context-weighting-and-handoffs.md)) so even seeing the same **Second-Hand Actor** twice can unfold into a different miniature story during the 60-second sweep.

Specifically decide:

- **Cameo catalog**: Beyond the existing stalking cat chase, which mid-minute **Rim Cameos** make the v1 lineup (spanning universal rim events, actor-specific pairings, and day/night/weather/Solar Term cameos)?
- **Actor pairing and reactions**: For each cameo, which **Second-Hand Actors** can trigger it, how does the actor react visually (like the mouse's wide eye and sweat drop during the cat pounce), and how do we guarantee no cameo ever makes an actor lose physical contact with the true second-hand time?
- **Timing and non-collision windows**: Lock exact start/duration windows inside each minute so cameos never collide with the minute-hand visitor arrival and departure (`56s..6.5s`), never overlap shift handoffs, and keep the dial calm between events.
- **Visual restraint**: Define maximum simultaneous elements and opacity/scale caps so cameos read as brief poetic vignettes rather than screen clutter.

## Resolution

Locked the 8-vignette **Rim Cameo** playbook, actor micro-reactions, timing/restraint caps, and loose coupling to glass weather layers:

### 1. Eight Rim Cameo Vignettes
| Cameo | Eligible Actors / Context | Micro-Theater Vignette |
|---|---|---|
| **Stalking Cat** (偷袭小猫) | Field Mouse, Pond Koi | Day ginger tabby / night glowing-eye black cat. With Field Mouse: classic stalk, pounce, miss, retreat. With Pond Koi: crouches on the inner rim, swats once at the water ripples, shakes its wet paw, and fades out. |
| **Dragonfly / Butterfly Escort** (蜻蜓/彩蝶伴飞) | Daytime (Paper Airplane, Origami Boat, Ant Relay Crew, Field Mouse, Acrobat) | Warm-season dragonfly or spring butterfly enters from the rim, flutters alongside the actor, dips once near the hand, and arcs away. |
| **Rim Shooting Star / Companion Fireflies** (流星掠缘 / 流萤伴行) | Nighttime (Lantern Firefly, Scarab, Mini Comet, Shy Ghost, Jade Rabbit, Pond Koi) | Either a hairline warm-gold shooting star arcs cleanly across the outer rim, or 3-4 tiny companion fireflies drift briefly around the actor before fading. |
| **Seasonal Drift** (季候飘絮) | Universal, keyed to offline 24 Solar Terms | Up to 4 vector drift pieces cross the sweep path: spring blossoms (立春–谷雨), summer dandelion puffs, autumn maple/ginkgo leaves (白露–立冬), and winter frost stars. |
| **Origami Crane Companion** (纸鹤同行) | Origami Boat, Paper Airplane, Tightrope Acrobat, Clockwork Mini Train | A tiny folded white paper crane glides in from the rim, paces alongside the actor as a silent origami kin, and drifts off. |
| **Baton Hitchhiker** (刻度小访客：小蜗牛 / 红瓢虫) | Rim-grounded actors (Field Mouse, Ant Relay Crew, Scarab, Mini Train, Acrobat) | A miniature snail or ladybug rests on an upcoming hour baton; as the hand passes, the actor hops, puffs smoke, or steps cleanly past it before it fades. |
| **Raindrop Ripple** (微雨落珠) | Rainy conditions, Pond Koi, Origami Boat | 1-2 delicate concentric ripples bloom ahead on the outer track; the boat bobs, the koi flicks its tail faster, or the mouse shakes its ear. |
| **Festival Sky Lantern** (佳节微灯) | Offline lunar calendar & Solar Terms (Lunar New Year, Lantern Festival, Mid-Autumn, Winter Solstice) | A restrained warm-glowing miniature sky lantern (or Winter Solstice warm star) floats gently along the outer rim. |

### 2. Actor Micro-Reactions & True-Time Anchor Invariant
- Actors respond with compact, readable cues (Mouse wide eye + sweat bead, Mini Train double smoke puff, Acrobat brief pole wobble and recovery, Koi swift tail flick, Paper Airplane gentle banking wiggle, Shy Ghost peeking behind hands, Scarab quicker leg kick).
- **True-Time Anchor Invariant**: No cameo ever causes an actor to detach from, lag behind, teleport across, or obscure the civil second-hand angle.

### 3. Timing, Concurrency, and Visual Restraint Caps
- **Window & Duration**: Strictly inside **`12s..50s`**, lasting **`10s..28s`** per vignette, fading cleanly in/out along the outer rim (`0.88R..0.91R`).
- **Concurrency Cap**: Strictly **at most 1 active Rim Cameo** at any instant.
- **Element Cap**: Multi-piece cameos (petals, fireflies, dandelion puffs, frost stars) draw **at most 4 vector elements** to preserve Observatory Dial serenity.

### 4. Glass Weather Layer Coupling
- Actors and cameos stay loosely coupled to `Glass*.swift` layers (no per-particle raindrop/snowflake tracking), with one lightweight touch: during a thunderstorm, when `GlassLightning` flashes, the active **Second-Hand Actor** exhibits a brief **0.3s startled blink / flinch**.
