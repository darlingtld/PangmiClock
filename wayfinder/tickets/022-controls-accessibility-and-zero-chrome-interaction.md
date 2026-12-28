---
id: "022"
title: "User controls, subtle re-roll interaction, and throttling/accessibility boundaries"
parent: map-003
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by: []
---

## Question

Settle the exact user-control surface, optional playful re-roll interaction, and degradation rules for **Dial Companions** while preserving PangmiClock's zero-chrome idle dial and serendipity-first feel.

Specifically decide:

- **Settings surface**: Should Settings stay completely clean with zero new controls, offer a single "Dial Companions" on/off toggle, or expose a simple frequency/liveliness preference (e.g. Off / Subtle / Lively) without adding a character picker?
- **Discreet re-roll interaction**: Should there be a hidden, zero-chrome gesture to invite the next **Second-Hand Actor** on demand (such as tapping the center pinion cap or double-tapping the second-hand rim, checked against existing Time-Scrubbing Rehaut drag, double-tap Return-to-Live, and Telemetry Sheet tap targets), or should shifts remain 100% spontaneous?
- **Telemetry visibility**: Should Telemetry stay silent about the active actor to preserve mystery, or include a quiet one-line poetic note?
- **Degradation and accessibility contract**: Confirm exact behavior under Reduce Motion (`.still`), battery-unplugged 1 Hz throttle (`batteryThrottle`), Low Power Mode, serious thermal state, Always Dark (keeping real solar night rules for nocturnal actors), StandBy / monochrome, and active **Time-Scrubbing** preview (`isPreview`).

## Resolution

Locked the zero-chrome user controls, discreet re-roll interaction, Telemetry footnote, and degradation/accessibility boundaries:

### 1. Settings Surface
- Add a single clean toggle in `SettingsView` under the `Dial` section: **Dial Companions** (`EN`: `Dial Companions`, `zh-Hans`: `表盘旅伴`, `zh-Hant`: `錶盤旅伴`), defaulting to **On**.
- When toggled off, all **Second-Hand Actors**, **Rim Cameos**, and minute-hand visitors hide so the hands sweep as a pure observatory clock (the **Temperature Keeper** remains active as a meteorological indicator).
- No character picker, no frequency slider, no collection codex.

### 2. Discreet Live Re-Roll Gesture
- Reuse the currently unused **double-tap on the Dial while live (`!isPreview`)** — plus iPad keyboard shortcut **`R`** — as a hidden, zero-chrome interaction to invite the next **Second-Hand Actor** via the standard 3-second relay handoff.
- Feedback: subtle `.selection` haptic feedback only, with a **3-second debounce cooldown** and zero banners/toasts on the dial.
- While in **Time-Scrubbing** preview (`isPreview == true`), double-tap keeps its existing `returnToLive()` behavior unchanged.

### 3. Subtle Telemetry Footnote
- Keep the Dial completely free of character names or badges.
- Inside the **Telemetry Sheet / Margin** footer, show a single quiet, localized line naming the active **Second-Hand Actor** (for example `On the second hand: Lantern Firefly` / `此刻推针：提灯萤火虫` / `此刻推針：提燈螢火蟲`) whenever live companions are enabled and not in preview mode, letting curious users identify rare surprises like Jade Rabbit or Mini Comet.

### 4. Degradation and Accessibility Contract
- **Reduce Motion / Low Power / Serious-Critical Thermal / Unplugged Always-On 1 Hz Throttle (`motion == .still`)**: Hide all **Second-Hand Actors** and **Rim Cameos** cleanly; second hand ticks at 1 Hz with zero companion draw overhead.
- **Time-Scrubbing Preview (`isPreview == true`)**: Second hand parks at 12 o'clock; hide actors and cameos; returning to live immediately restores the active actor without resetting the shift.
- **Always Dark**: Nocturnal actor eligibility continues to read real solar altitude (`frame.isNight`, `sunAltitude < -3°`), never overridden by Always Dark.
- **StandBy / Monochrome / Home Screen Widgets**: All **Second-Hand Actors** and **Rim Cameos** stay excluded (widgets omit the second hand; monochrome night mode draws zero decorative companions).
