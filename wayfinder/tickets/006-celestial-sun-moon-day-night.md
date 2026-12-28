---
id: "006"
title: "Celestial sun/moon representation and day/night dial transformation"
parent: map-001
labels:
  - wayfinder:grilling
status: closed
assignee: lingda_tang
blocked_by: []
---

## Question

How should the dial represent live solar/lunar astronomy and drive the Day/Night Transformation? Settle:

- Solar display form: e.g., a 24-hour celestial horizon disc showing live sun arc against sunrise/sunset and civil/nautical/astronomical twilight bands, a rotating horizon aperture, or a peripheral sun-position indicator.
- Lunar display form: true astronomical moon phase (hemisphere-aware orientation and illumination) plus whether moonrise/moonset or lunar altitude also appears on the dial.
- Visual hierarchy between main time reading, weather complication hands, and celestial indicators so the dial feels unified rather than cluttered.
- Exact trigger rules tying solar altitude to the Day/Night Transformation curve (including overcast/stormy daylight interaction with weather state).

## Resolution

Locked the astronomical display and **Day/Night Transformation** rules for the signature **Dial**:

1. **Unified 12 o'clock Celestial Horizon Disc**:
   - Recessed circular astronomical sub-dial at **12 o'clock** using a **horological 24-hour rotating sky projection**: Sun rises on the left (East), culminates at the top (Solar Noon), sets on the right (West), and passes Solar Midnight at the bottom.
   - Framed by a **latitude- and season-accurate dynamic horizon mask** (wider above-horizon sky in summer, narrower in winter, fully open in polar day, fully shuttered in polar night), with subtle civil (`-6°`), nautical (`-12°`), and astronomical (`-18°`) twilight bands plus warm-gold sunrise/sunset horizon ticks.
   - Moon orbits on the same disc at its true hour-angle offset relative to the Sun, keeping the primary **Dial** purely visual. Exact numeric `Sunrise / Sunset / Moonrise / Moonset` timestamps (handling nullable daily moonrise/moonset cleanly) live on tap/inspect and iPad telemetry margins.

2. **Lunar Phase & Orientation**:
   - Default to **true local sky orientation** using $\theta_{\text{zenith}} = \chi - q$ (bright-limb position angle minus parallactic angle from Astronomy Engine + ~25-line Swift helper), naturally matching Northern Hemisphere, Southern Hemisphere, and tropical boat crescents.
   - Offer a Settings toggle for **traditional upright horological orientation**.
   - Render at horological scale (~18-22% of the disc diameter) with a crisp silver sunlit limb, subtle dark-slate **earthshine** on the unlit limb (so New Moon and thin crescents stay legible), and ~50% opacity dimming while below the horizon.

3. **Continuous 5-Band Day/Night Transformation Curve**:
   - Driven strictly by instantaneous solar altitude $a_\odot(t)$ (always well-defined even during polar day/night or perpetual summer twilight above 48.5° latitude):
     - `>= +12°`: Crisp matte warm-ivory porcelain daylight.
     - `+12° -> 0°`: Golden-hour tint and softened studio key light, with subtle dawn/dusk asymmetry (crisper pale rose-gold when rising `da/dt > 0`, deeper warm amber when setting `da/dt < 0`).
     - `0° -> -6°` (Civil twilight): Smooth dusk/dawn transition crossing dial polarity from light to dark around `-3°..-4°` as BGW9 **Lume** activates.
     - `-6° -> -12°` (Nautical twilight): Cool slate-indigo dial with active **Lume**.
     - `<= -12°` (settling through `-18°` Astronomical twilight): Full obsidian-midnight dial and pure `#000000` OLED ambient surround.

4. **Weather Coupling & Always-Dark Lock**:
   - During daylight (`a_\odot >= +6°`), heavy overcast, rain, or storm conditions apply subtle daylight cooling and ~15-25% cast-shadow softening without ever crossing into night polarity.
   - Under the **"Always Dark"** bedside Settings lock, the main **Dial** stays locked to obsidian-midnight, BGW9 **Lume**, and `#000000` surround, while the recessed **Celestial Horizon Disc** still shifts gently between muted low-glare daylight-slate and deep night-indigo so outdoor day vs night remains legible at a glance.
