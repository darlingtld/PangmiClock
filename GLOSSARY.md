# PangmiClock (胖咪时钟)

An App Store-grade analog timepiece for iPhone and iPad that pairs physical horological rendering with meteorological cues woven directly into the Main Hands and full Dial background, offline solar/lunar astronomy, and frameless Gregorian plus Chinese lunisolar calendar typography.

## Language

**Dial**:
The single unobstructed circular face of the timepiece holding the Sky Dome, Chapter Ring, Main Hands, and frameless Dial Printing, with zero embedded interior sub-dials or widgets.
_Avoid_: Watch face, clock screen, dashboard, sub-dial layout

**Watch Dial**:
The full-screen Apple Watch presentation of PangmiClock's Dial, adapted to wrist-scale legibility, Digital Crown Time-Scrubbing, and Always-On dimmed display inside the companion watch app.
_Avoid_: Custom watch face, third-party watch face, mini dial app

**System Watch Face**:
A native Apple-supplied watchOS face (such as Infograph, Meridian, California, or Modular) that serves as the Apple Watch home screen and hosts Watch Complications.
_Avoid_: Native dial, stock clock, Apple dial

**Watch Complication**:
A PangmiClock glanceable slot embedded on a System Watch Face or in the watchOS Smart Stack (circular, corner, rectangular, or inline) that surfaces live temperature, sky, Keeper, or calendar cues and launches directly into the Watch Dial on tap.
_Avoid_: Watch widget, mini face, slot badge

**Web Dial**:
The browser-hosted, installable PWA presentation of PangmiClock's Dial, adapted for responsive desktop, tablet, and mobile viewports, pointer and keyboard Time-Scrubbing, Screen Wake Lock, and zero-install live sharing without native Apple widgets or StandBy.
_Avoid_: Web widget, browser demo, mini clock page, web wrapper

**Main Hands**:
The primary hour, minute, and sweep-second pointers that indicate civil local time while subtly carrying live temperature and sky-condition cues.
_Avoid_: Clock needles, extra gauge hands

**Thermal Spine**:
The narrow central inlay running down the faceted Hour and Minute Main Hands whose horological patina encodes current air temperature while preserving high-contrast metallic bevels.
_Avoid_: Colored hand, thermometer bar, temp gauge

**Temperature Keeper**:
The small upright automaton figure standing on the tip of the Hour Hand whose body, clothing, and pose change with outdoor temperature, from snowman to melting straw-hat keeper.
_Avoid_: Mascot, avatar, emoji, character widget

**Weather Second Hand**:
The sweep-second hand whose sculpted counterweight motif and tip accent encode the active sky condition (solar disc, silver ring, mist tip, cobalt droplet, frost crystal, or vermilion bolt).
_Avoid_: Weather needle, condition pointer

**Sky Dome**:
The full-dial atmospheric and astronomical background combining solar-altitude Day/Night Transformation, a hairline 9h-to-3h horizon, open orbiting Sun and true-tilt Moon, and restrained ambient weather atmosphere.
_Avoid_: Sky widget, celestial sub-dial, weather wallpaper

**Forecast Ring**:
The whisper-thin clockwise arc along the outer Chapter Ring spanning up to +11 hours ahead of the current hour hand to mark upcoming rain (cobalt) or snow/ice (frost-silver) when precipitation probability hits 30% or higher.
_Avoid_: Rain bar, hourly chart, precipitation sub-dial

**Thermal Arc**:
The fine clockwise color arc along the inner edge of the Chapter Ring spanning up to +11 hours ahead of the current hour hand to encode upcoming hourly feels-like warmth in the same five-band palette as the Thermal Spine, remaining radially separate from the Forecast Ring.
_Avoid_: Temp ring, heat bar, hourly temperature gauge

**Day/Night Transformation**:
The continuous physical shift of the Dial's lighting, color temperature, shadow geometry, and luminous accents across daylight, twilight, and night based on local solar altitude.
_Avoid_: Dark mode, night theme, color swap

**Dial Printing**:
Frameless horological typography printed directly onto the lower Dial plate for Gregorian weekday/date, Chinese lunar month/day, leap-month prefix, and active Solar Term without cutout boxes or widget borders.
_Avoid_: Date box, aperture card, calendar widget

**Solar Term**:
One of the 24 Jieqi milestones of the traditional Chinese lunisolar calendar, defined by exact 15-degree increments of apparent solar longitude.
_Avoid_: Chinese season, lunar holiday, solar date

**Time-Scrubbing**:
Direct manipulation of a virtual bezel, crown, or dial gesture to preview past or future clock, weather, celestial, and calendar states before returning to live time.
_Avoid_: Timeline slider, forecast scroll

**Rehaut**:
The narrow, angled inner ring framing the outer perimeter of the Dial without a bulky watch case or lugs.
_Avoid_: Outer bezel, border ring, watch frame

**Lume**:
Self-luminous treatment on Main Hands and indices that activates smoothly across twilight and night.
_Avoid_: Glow effect, neon outline, night highlight

**Chapter Ring**:
The peripheral track on the Dial holding the railroad minute scale, 5-minute tabular numerals, applied hour indices, and the optional Forecast Ring.
_Avoid_: Outer track, tick ring, hour border

**Almanac Scrub**:
Day-step offline Time-Scrubbing across +/- 1 year to preview future or past solar/lunar positions, twilight, and Chinese lunisolar dates with weather hints faded back to neutral horological finish.
_Avoid_: Date picker preview, calendar jump

**Dial Companions**:
The miniature living creatures and poetic forces that animate the hands on the full-screen Dial, encompassing Second-Hand Actors, Rim Cameos, and Minute-Hand Movers.
_Avoid_: Mascot, pet, sticker, cartoon overlay

**Minute-Hand Mover**:
One of the 13 rotating creatures, weather forces, or horological miniatures that trigger the Minute Hand's `:00` jump (or a live minute-tip tap preview) via five physical delivery archetypes: Sky Swoop, Baton Leap, Sky Drop, Breeze Push, and Horological Strike.
_Avoid_: Minute bird, minute pet, jump animation

**Hour-Hand Resident**:
One of the personified characters who take turns riding inside the Keeper Carriage on the Hour Hand — led by the classic Temperature Keeper and joined by Pangmi Cat, Little Bear, Little Fox, and Little Rabbit — each wearing the exact feels-like temperature outfit and weather prop so temperature stays instantly legible.
_Avoid_: Avatar skin, cosmetic character, pet swap

**Minute-Hand Living Prop**:
A restrained, weather-matched miniature domestic scene — led by sunny-day laundry hanging vertically under gravity — that appears along the middle section of the Minute Hand when it lies near-horizontal and yields cleanly during minute jumps and hand crossings.
_Avoid_: Hand sticker, hanging badge, minute widget

**Second-Hand Actor**:
The active creature, miniature vehicle, or natural force currently driving, riding, or orchestrating the sweep of the Weather Second Hand during a rotation.
_Avoid_: Second-hand skin, runner sprite, animation theme

**Rim Cameo**:
An occasional mid-minute micro-event that enters near the inner rim or along the sweep path to interact with the active Second-Hand Actor before exiting, such as the stalking cat.
_Avoid_: Pop-up event, random effect, Easter egg banner

**Keeper Vignette**:
A brief, context-aware idle routine or micro-prop scene performed by the Temperature Keeper on the hour hand — such as sitting to swing his legs, sipping a warm cup in the cold, peering through a tiny spyglass, or nodding off late at night — that gives the automaton living personality while preserving instant temperature legibility.
_Avoid_: Idle emote, sticker animation, pet action

**Keeper Carriage**:
The sculpted, gravity-leveled mount built directly into the Hour Hand that cradles the Temperature Keeper with front-and-back depth and an integrated temperature plaque, unifying the automaton and the hand into one horological instrument across all five artistic styles.
_Avoid_: Avatar stand, sticker badge, floating pedestal, character box

**Hand Form**:
The user setting choosing `Ambient` (default — automatic selection from weather, night, wind, festival, and periodic rotation slot), `Classic` (the five `HandStyle` hands), or one fixed Living Hand; independent of `HandStyle` (which also defaults to periodic `Auto Rotate` on the shared `HandRotationCadence`).
_Avoid_: Hand theme, skin preset, pointer pack

**Living Hand**:
A clock hand built from many small moving pieces arranged around a continuous reading line that terminates at the exact tip (`0.56R` hour, `0.76R` minute), pairing a form-matched Keeper seat, center cap, and second-hand ornament.
_Avoid_: Animated hand sticker, particle pointer, novelty needle

**Atmospheric Profile**:
The structured weather intensity and compound-condition layer paired with the seven sky categories, capturing wind tier, precipitation intensity and phase (drizzle, freezing rain, sleet, hail), cloud density, humidity, and air quality (haze, dust, sandstorm), so the Sky Dome, glass layers, Temperature Keeper, Dial Companions, and Living Hands adapt coherently to every real-world weather state.
_Avoid_: Weather flags, extended weather enum, AQI theme, particle preset
