---
id: "043"
title: "Hour-Hand Resident cast, feels-like outfit compatibility, and shift rotation"
parent: map-007
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by: []
---

## Question

Design and lock the 5-character **Hour-Hand Resident** cast and shift-rotation contract inside the **Keeper Carriage**:

1. **Cast silhouettes & personality traits**: Lock the exact visual traits of all 5 residents — classic **Temperature Keeper**, **Pangmi Cat** (chubby orange tabby with ear tufts, whiskers, and tiny tail peeking inside the Carriage), **Little Bear** (round warm-brown ears & cream muzzle), **Little Fox** (pointed russet ears with cream tips & cheek fluff), and **Little Rabbit** (long soft ears that flop gently during hops and naps) — plus how each adapts across all 5 `HandStyle` modes and StandBy monochrome.
2. **Feels-like outfit & prop compatibility**: How do all 7 feels-like outfits (`.snowman`, `.parka`, `.bundled`, `.content`, `.summer`, `.melting`, `.offline`) and 4 props (`.umbrella`, `.umbrellaInsideOut`, `.snowDusting`, `.sunglasses`) sit cleanly on animal ears and heads (e.g., ear cutouts in hats or perched caps, snow-cat / snow-bear / snow-fox / snow-bunny variants below `-5°C`!) without hurting room-distance temperature legibility?
3. **Shift rotation, manual swap, and widget parity**: Confirm the deterministic hourly + >5-minute return weighting (~40% Keeper, ~15% each animal), long-press Carriage + `k` keyboard shortcut manual rotation (coexisting cleanly with single-tap `pokeKeeper` and double-tap `rerollSecondHandActor`), and how Home Screen widgets / TelemetryPanel display the active resident's localized name (`en`, `zh-Hans`, `zh-Hant`).

## Resolution

Locked the 5-character **Hour-Hand Resident** cast, outfit/prop fit, and shift-rotation contract:

1. **Five-resident cast (`HourHandResident`) & snow-sculpture variants (`<= -5°C`)**:
   - All 5 residents share the same rounded miniature automaton head-to-body ratio (`head r = 0.25 * size`, `body h = 0.50 * size`), `KeeperRenderer.Pen` 5-style brushwork assimilation, and StandBy monochrome pure-white outline treatment:
     - **`keeper`** ("Temperature Keeper" / "温守小人" / "溫守小人", `40%` weight): classic warm-skin Keeper; classic top-hat snowman below `-5°C`.
     - **`pangmiCat`** ("Pangmi Cat" / "胖咪橘猫" / "胖咪橘貓", `15%` weight): warm orange tabby round face, 3 forehead stripes, pink nose, whiskers, pink-lined triangular ears, and subtle wagging tail peeking beside the Carriage; snow-cat sculpture below `-5°C`.
     - **`littleBear`** ("Little Bear" / "小棕熊" / "小棕熊", `15%` weight): cocoa-brown round ears and cream muzzle with dark nose; snow-bear sculpture below `-5°C`.
     - **`littleFox`** ("Little Fox" / "小狐狸" / "小狐狸", `15%` weight): pointed russet ears with cream tips, cheek tufts, and white-tipped fluffy tail peeking behind the Carriage; snow-fox sculpture below `-5°C`.
     - **`littleRabbit`** ("Little Rabbit" / "小白兔" / "小白兔", `15%` weight): warm cream face, soft pink-lined long ears that sway gently during hops/naps/peeks, pink nose; snow-bunny sculpture below `-5°C`.
2. **Feels-like outfit & prop ear-clearance rule**:
   - All 7 feels-like temperature outfit palettes remain 100% unchanged for room-distance temperature legibility.
   - Caps, knit beanies, trapper hats, and straw hats perch cleanly on the crown while animal ears emerge crisply from the sides/rim (rabbit ears droop gently outside the brim); sunglasses and umbrellas align uniformly across all 5 residents.
3. **Shift rotation, manual swap, and widget/telemetry parity**:
   - Deterministic hourly rotation keyed by `castSeed ^ epochHour` (avoiding repeating the exact same non-Keeper animal on consecutive hours), naturally refreshing on `>5 min` background return when `castSeed` rotates.
   - Manual instant swap via **long-press on the Keeper Carriage (`0.45 s`, `.impact(.medium)` haptic)** or hardware keyboard **`k`** in live app mode (zero conflict with single-tap `pokeKeeper` or double-tap `rerollSecondHandActor`, without waking top chrome).
   - Home Screen widgets resolve deterministically by `epochHour` with zero extra App Group persistence; `TelemetryPanel` displays the active resident's localized name (`en`, `zh-Hans`, `zh-Hant`) alongside the active Minute-Hand Mover and Second-Hand Actor.
