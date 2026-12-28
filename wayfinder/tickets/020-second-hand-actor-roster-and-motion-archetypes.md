---
id: "020"
title: "Second-Hand Actor roster, motion archetypes, and poetic imagination bounds"
parent: map-003
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by: []
---

## Question

Design and lock the v1 lineup of **Second-Hand Actors** (target 8-12 resident actors plus rare surprise actors) for PangmiClock's **Weather Second Hand**, ensuring every single actor brings a distinct visual silhouette and motion archetype rather than reskinning the field mouse.

Specifically decide:

- **Motion archetypes**: Which distinct ways of moving or animating the 60-second sweep make the cut (for example: rim runner pushing from behind, rider balancing atop the hand, aerial/water courier towing from ahead, tiny cooperative crew, poetic mechanical or celestial miniature, environmental force)?
- **Resident roster (8-12 actors)**: Name each resident actor, its core movement mechanic, how it behaves across the full 360-degree rotation (including upright vs rim-tangent orientation around 6 o'clock and 12 o'clock), and its day vs night visual treatment.
- **Role of existing drivers**: How do the current field mouse and puffed-cheek wind cloud fit into the expanded roster (kept as classic residents, upgraded, or wind kept as a high-wind/storm override)?
- **Rare surprise actors**: Which 2-4 genuinely imaginative, low-probability rare actors deliver the "wait, what did I just see?" delight without breaking the Contemporary Observatory Instrument aesthetic?
- **Readability bounds**: Confirm each candidate's silhouette works at compact iPhone dial radii (`R < 330`), across light porcelain and dark obsidian plates, and stays clear of the **Temperature Keeper** and **Dial Printing**.

## Resolution

Locked the v1 **Second-Hand Actor** lineup around 6 distinct motion archetypes, 10 resident actors, 3 rare surprise actors, 3 physical orientation rules, and strict outer-stage legibility bounds.

### 1. Six Motion Archetypes
1. **Rim Runner (贴缘推针)**: Runs along the inner rim wall pushing the second hand from behind.
2. **Hand Rider (针上平衡)**: Stands or balances atop the moving second hand while keeping upright poise.
3. **Front Tower (前方牵引)**: Leads ahead of the second hand, pulling it via a glowing thread, breeze stream, or slipstream.
4. **Track Glider (沿轨航行)**: Sails, glides, or swims smoothly along a circular orbital track, nudging or pulling the hand.
5. **Tiny Crew (微型协作)**: Multiple tiny creatures working in formation to carry or relay the hand forward.
6. **Elemental Force (天象之力)**: Personified natural or celestial force propelling the sweep.

### 2. Resident Roster (10 Actors)
| Actor | Archetype | Orientation | Context Affinity | Core Visual Mechanic |
|---|---|---|---|---|
| **Field Mouse** (小田鼠) | Rim Runner | Rim-grounded | All-around classic | Existing wheel-running mouse pushing the hand from behind. |
| **Puffing Wind Cloud** (鼓腮风精灵) | Elemental Force | Gravity-upright | High wind / storm priority, occasional breezy guest | Existing puffed-cheek cloud blowing gusts and tumbling leaves onto the hand. |
| **Lantern Firefly** (提灯萤火虫) | Front Tower | Tangent-aligned | Night / dusk affinity | Flies ahead carrying a warm micro-lantern or glow, pulling the hand by a fine luminous thread. |
| **Ant Relay Crew** (搬针小蚁队) | Tiny Crew | Rim-grounded | Daytime affinity | 3-4 miniature ants marching along the inner rim, hoisting the outer shaft in sync. |
| **Origami Paper Boat** (折纸小帆船) | Track Glider | Tangent-aligned | Rain / overcast affinity | Crisp folded paper boat sailing at the leading edge of the hand with 2-3 subtle wake ripples. |
| **Paper Airplane** (纸飞机领航员) | Front Tower | Tangent-aligned | Clear / breezy affinity | Gently banking folded paper plane gliding ahead with a dashed slipstream towing the hand. |
| **Star-Rolling Scarab** (滚星圣甲虫) | Rim Runner | Rim-grounded | Dusk / night affinity | Metallic indigo-black beetle walking backward to roll a glowing golden orb against the hand tip. |
| **Tightrope Acrobat** (走钢丝杂技人) | Hand Rider | Gravity-upright | All-weather | Miniature automaton silhouette in a top hat holding a long balance pole, staying upright atop the hand. |
| **Clockwork Mini Train** (发条小火车) | Track Glider | Rim-grounded | All-weather | Brass-and-blued-steel micro locomotive plus one carriage on the inner track, puffing fading white smoke rings. |
| **Pond Koi** (游园锦鲤) | Track Glider | Tangent-aligned | Day and night | Vermilion-and-silver koi swimming gracefully along the outer ring, nudging the hand with subtle water ripples. |

### 3. Rare Surprise Actors (3 Actors)
1. **Shy Little Ghost** (害羞小幽灵) — *Elemental / Gravity-upright* (late-night rare): Translucent milk-white ghost floating gently behind the hand, nudging it along and occasionally tilting its head.
2. **Mini Comet** (微型小彗星) — *Elemental / Tangent-aligned* (night / stargazing rare): Warm-gold comet core with a fine stardust tail racing ahead to pull the second hand along the orbit.
3. **Jade Rabbit** (月宫玉兔) — *Rim Runner / Rim-grounded* (full moon / Mid-Autumn / night rare): Sculpted white rabbit hopping smoothly along the inner rim, nudging the hand forward with each bound.

### 4. Full-360° Orientation Rules
- **Rim-grounded** (Field Mouse, Ant Relay Crew, Clockwork Mini Train, Star-Rolling Scarab, Jade Rabbit): Feet always planted toward the inner rim wall, naturally inverting across 12 o'clock as if moving inside the watch case.
- **Tangent-aligned** (Pond Koi, Origami Paper Boat, Paper Airplane, Lantern Firefly, Mini Comet): Body always points along the clockwise travel tangent for fluid swimming or flight.
- **Gravity-upright** (Tightrope Acrobat, Puffing Wind Cloud, Shy Little Ghost): Always stays vertically upright under gravity, matching the **Temperature Keeper**.

### 5. Stage Bounds and Legibility Guardrails
- **Outer Stage Band**: All actor geometry stays strictly within `0.58R..0.89R`, never intruding on the **Temperature Keeper** (`0.47R`) or **Dial Printing** (`0.39R..0.555R`).
- **Compact Scaling**: Preserve the existing `R < 330` optical scale boost from `Companions.swift` so silhouettes stay unmistakable on iPhone dials.
- **Day/Night and Hand-Style Contrast**: Pure SwiftUI `Canvas` vector paths; every dark-bodied actor (Scarab, Acrobat silhouette, Mini Train, nocturnal accents) receives a mandatory light rim stroke or self-luminous accent on obsidian night plates, verified across all five hand styles (`Observatory`, `Oil Painting`, `Bauhaus`, `Ink Brush`, `Art Deco`).
