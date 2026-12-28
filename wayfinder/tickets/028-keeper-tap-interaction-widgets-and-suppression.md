---
id: "028"
title: "Direct Keeper tap interaction, WidgetKit snapshot poses, and suppression boundaries"
parent: map-004
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by: []
---

## Question

Settle how the user can directly play with the **Temperature Keeper**, how **Keeper Vignettes** translate into Home Screen and StandBy widget snapshots, and how every low-power / accessibility / clean-dial mode suppresses them.

Specifically decide:

- **Direct Keeper tap interaction**: When the user taps directly on the **Temperature Keeper** while live (`!isPreview`), what happens (immediate cheerful reaction + advancing to a fresh **Keeper Vignette**, light haptic feedback, cooldown)? How do we hit-test his exact polar anchor (`0.47R` at `hourDeg`) cleanly without breaking `rehautDrag` (`>= 0.45R` circular Time-Scrubbing), single-tap chrome reveal, or live double-tap second-hand re-roll?
- **WidgetKit `.snapshot` mapping**: Across Home Screen widgets (Small, Medium, Large, iPad Extra-Large), which static **Keeper Vignettes** and micro-props appear per timeline entry (deterministic per entry timestamp), and which animated-only routines stay app-only? Confirm StandBy Night Mode (`.vibrant` monochrome) and Tinted/Liquid Glass (`.accented`) keep clean readable silhouettes.
- **Suppression & clean-dial contract**: Confirm exact quiet-standing fallback when Settings **Dial Companions** is toggled off (`companionsEnabled == false`), Reduce Motion / Low Power / thermal / unplugged 1 Hz throttle (`motion == .still`), and **Time-Scrubbing** preview (`isPreview == true`).

## Resolution

Locked the direct Keeper tap hit-testing and gesture routing, WidgetKit `.snapshot` mapping, StandBy monochrome restraint, and quiet-stand suppression contract:

### 1. Direct Keeper Tap Interaction (Live App Only)
- Upgrade single tap on the full-screen Dial while live (`!isPreview`) and `companionsEnabled == true` to a coordinate-aware `SpatialTapGesture`:
  - **Hit target**: Circle centered on the Keeper's body above the `0.47R` hour-hand anchor with radius `max(26pt, 0.85 * keeperSize)`.
  - **Hit behavior**: Does **not** wake top chrome; fires a light `.impact(weight: .light)` haptic, triggers an immediate ~0.8 s delighted hop reaction, and smoothly advances to a fresh non-repeating **Keeper Vignette** (**1.5 s debounce cooldown**, zero banners/toasts).
  - **Miss behavior**: Tapping anywhere else on the Dial calls `revealChrome()` as before.
  - **Zero gesture conflict**: Circular `rehautDrag` (`>= 0.45R` drag with translation) and live double-tap (3-second **Second-Hand Actor** re-roll; `returnToLive()` while in preview) stay completely intact.
- *Codebase note verified in `KeeperRenderer.swift`*: Umbrella grip sits on the **right** side (`cx = +0.18`), so **Umbrella Rain Play** tilts the umbrella slightly right and extends the free **left** hand to catch bouncing raindrops.

### 2. WidgetKit `.snapshot` & StandBy Mapping
- **Full-Color Home Screen Widgets (Small, Medium, Large, iPad Extra-Large)**: Deterministically sample a context-eligible static vignette pose per timeline entry from `frame.ambientPhase` (Sit & Swing Legs, Warm Cup Sip, Brass Spyglass, Snowball Juggle, Popsicle, Umbrella Rain Play, Late-Night Doze, Stargaze, Big Stretch, Cheerful Wave) so each widget refresh shows the Keeper in a fresh living moment.
- **StandBy Night Mode (`.monochrome`) & Tinted/Liquid Glass (`.vibrant` / `.accented`)**: Render a clean, crisp standing silhouette only — omit fine steam wisps, floating `z`s, and intricate micro-props so night-vision and single-tone outlines stay razor clear.

### 3. Quiet-Stand Suppression & Always Dark Contract
- When Settings **Dial Companions** is toggled off (`companionsEnabled == false`), or under Reduce Motion / Low Power / thermal / unplugged 1 Hz throttle (`motion == .still`), or during **Time-Scrubbing** preview (`isPreview == true`), the **Temperature Keeper** stays on the hour hand in a calm standing pose (preserving instant outfit, weather-prop, and temperature readability while pausing all vignettes, cross-hand glances, and tap reactions).
- Under **Always Dark**, circadian routines (**Late-Night Doze**, **Stargaze**) continue to follow real solar altitude (`frame.isNight`, `sunAltitude < -3°`).
