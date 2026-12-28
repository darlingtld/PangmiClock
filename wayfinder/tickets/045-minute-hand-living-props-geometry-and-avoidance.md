---
id: "045"
title: "Minute-Hand Living Props (sunny laundry, breeze pinwheel, dusk lantern, rain beads) geometry and avoidance"
parent: map-007
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by: []
---

## Question

Lock the exact physics, visual design, weather triggers, and anti-clutter avoidance rules for **Minute-Hand Living Props**:

1. **Sunny-day laundry line (centerpiece)**: Exact trigger (`clear` or `partlyCloudy`, daytime `sunAltitude > 8°`, `!rain`/`!snow`, `feelsLike >= 8°C`), radial span along the Minute Hand (`0.26R..0.52R`), item lineup (3–4 miniature garments pinned cleanly to the lower edge of the blade: tiny shirt, striped socks, folded towel / baby romper — varied deterministically per hour!), real vertical gravity hang, and `windSpeed`-driven cloth sway.
2. **Complementary restrained props (max 1 active)**:
   - Mild breezy day (`windSpeed >= 12 km/h`, non-rain): tiny spinning origami pinwheel or hanging glass wind-chime (`fūrin`) with swaying paper strip.
   - Clear dusk / calm night (`sunAltitude < 4°`, non-rain): single tiny warm-gold paper lantern hanging vertically beneath `0.44R` with a soft warm halo.
   - Rainy day (`.rain` / `.mist`): 3–4 translucent water beads clinging beneath the lower blade edge, swelling and dripping cleanly downward.
3. **Angle gates, jump-window yield, and overlap protection**: Confirm the exact non-vertical angle envelope (`|sin(minuteDeg)| >= 0.65` with smooth fade-in/out across `0.58..0.68`), strict `8s..54s` yield around Minute-Hand Movers (`56s..6.5s`), Hour-Hand crossing fade (`< 28°`), Dial Printing clearance, and suppression on `.widgetCompact` / StandBy `mono` / `isPreview`.

## Resolution

Locked the **Minute-Hand Living Props** weather matrix, gravity-hanging geometry, and anti-clutter avoidance rules:

1. **Sunny-day laundry line (`.laundry` — centerpiece)**:
   - Triggers on `.clear` / `.partlyCloudy` daytime (`sunAltitude > 8°`), non-rain/non-snow, `feelsLike >= 8°C` (or mild daytime offline weather).
   - Mounts **3 miniature wooden clothespins** along the Minute Hand mid-span (`0.26R`, `0.39R`, `0.52R`), hanging **3 vertically gravity-oriented garments** chosen deterministically per `epochHour ^ castSeed` from 5 distinct silhouettes (tiny tee, striped sock, checkered towel, overalls shorts, floral handkerchief).
   - Each garment sways out-of-phase under `windSpeed` (±4° calm breathing up to ±18° breezy sway).
2. **Complementary restrained props (strictly at most 1 active)**:
   - `.rainBeads` (`.rain` / `.mist`): 3 translucent water beads along the lower edge (`0.28R..0.56R`) swelling and dripping vertically downward.
   - `.windChime` (`windSpeed >= 12 km/h`, dry, when laundry is not active): single celadon glass `fūrin` hanging at `0.42R` with swaying red-and-white paper strip.
   - `.duskLantern` (clear/cloudy dusk & night `sunAltitude < 4°`, non-rain/non-snow): single warm-gold miniature paper lantern hanging vertically at `0.44R` with a subtle soft halo.
   - `.storm` and `.snow` suppress all Minute-Hand Living Props to keep extreme weather clean.
3. **Angle envelope, jump yield, and overlap protection**:
   - Non-vertical gate via `h = abs(sin(minuteDeg * .pi / 180))`: hidden below `0.55`, smooth fade across `0.55..0.68`, full visibility at `h >= 0.68` (~`8..22` min and `38..52` min).
   - Strict `7s..55s` envelope (`7s..8s` fade-in, `8s..54s` full, `54s..55s` fade-out), completely disjoint from Minute-Hand Movers (`56s..6.5s`).
   - Hour-hand crossing fade across `18°..28°` angular separation; smooth fade-out if any hanging prop bounding box intersects the active Dial Printing rect; suppressed on widgets, StandBy monochrome, `.still`, `isPreview`, and `!companionsEnabled`.
