# On-Device Offline Astronomy & Chinese Lunisolar Calendar Algorithms

**Ticket:** `003` (`../wayfinder/tickets/003-offline-astronomy-chinese-lunar-algorithms.md`)  
**Scope:** Primary-source technical verification of offline solar/lunar ephemeris algorithms, Apple `Foundation.Calendar(identifier: .chinese)` (ICU), GB/T 33661-2017 (24 Solar Terms & Chinese calendar), Gan-Zhi / Zodiac conventions, and open-source Swift/C libraries for iOS/iPadOS (including WidgetKit and StandBy).

---

## Executive Summary & Architecture Recommendation

1. **Recommended Astronomical Engine (Primary):** Embed **Don Cross's Astronomy Engine (`cosinekitty/astronomy` v2.1.19)** directly as a zero-dependency C target in Swift Package Manager (`astronomy.c` = 481 KB, `astronomy.h` = 64 KB; MIT license). It implements truncated VSOP87 + NOVAS C 3.1 reductions + Montenbruck–Pfleger lunar theory + Espenak–Meeus $\Delta T$, validated to $\le 1'$ against JPL Horizons/NOVAS across millennia, with native C–Swift interop, no C++ runtime overhead, and fast microsecond queries suitable for 120 Hz dial updates and WidgetKit memory limits (~30 MB). Add ~25 lines of pure Swift using USNO/Meeus spherical trigonometry on Astronomy Engine's topocentric equator-of-date positions for lunar bright-limb orientation ($\chi - q$).
   - **Pure-Swift Alternative:** **`openwatersio/almanac`** (MIT, Swift 6, ~7,400 LOC, zero C/C++) translates Astronomy Engine's models into native Swift and includes `moonOrientation` (`brightLimbAngleDeg`, `parallacticAngleDeg`) out of the box, though it is currently pre-1.0 (`0.16.0`), bounded by default to `1950–2100`, and does **not** expose arbitrary ecliptic-longitude root search (needed for all 24 Solar Terms, beyond the 4 equinoxes/solstices).
2. **Chinese Lunisolar Calendar:** **Do NOT rely solely on Apple `Foundation.Calendar(identifier: .chinese)`'s formatting or unbounded date accuracy.** Empirical tests on Apple Darwin (`Foundation` backed by ICU4C `chnsecal.cpp` + `astro.cpp`) confirm:
   - `DateComponents([.era, .year, .month, .day, .isLeapMonth])` provides reliable lunar month/day/leap status for near-term dates (2020–2056), **but** ICU's low-precision Duffett-Smith `CalendarAstronomer` exhibits known midnight-boundary bugs (empirically verified: returns **`day = 0`** on `2057-09-28` and `2097-08-07`, and shifts `2089-09-04` by 1 day).
   - `Calendar(.chinese)` has **zero** native support for the **24 Solar Terms (Jieqi)**, **Gan-Zhi day/month/hour pillars**, or **12 Zodiac animals**.
   - `DateFormatter` / `Date.FormatStyle` in `en_US` renders leap months as **`"Sixth Monthbis"`** / **`"Mo6bis"`** (CLDR `{0}bis` quirk), which is unsuitable for an App Store flagship dial.
   - **Recommended Hybrid:** Use **Astronomy Engine** (`Astronomy_SearchSunLongitude` for all 24 Solar Terms and `Astronomy_SearchMoonPhase(0, ...)` for New Moons) to drive a compact (~150-line) GB/T 33661-2017 Chinese lunisolar calendar + Gan-Zhi engine in Swift—or use `Calendar(.chinese)` pinned to `TimeZone(identifier: "Asia/Shanghai")` strictly for current-era lunar month/day lookup while computing all 24 Solar Terms, Gan-Zhi pillars, zodiac mapping, and custom EN/zh-Hans/zh-Hant formatting in app code. Computing lunations + solar terms from Astronomy Engine guarantees 100% consistency between the moon-phase complication, the 24 Solar Terms, and lunar Day 1 (朔日) with zero ICU `day = 0` bugs.

---

## 1. Offline Solar & Lunar Ephemeris

### 1.1 Standard Definitions (USNO & NOAA)

Per the U.S. Naval Observatory (*Rise, Set, and Twilight Definitions*, [aa.usno.navy.mil/faq/RST_defs](https://aa.usno.navy.mil/faq/RST_defs)) and NOAA Global Monitoring Laboratory (*Solar Calculation Details*, [gml.noaa.gov/grad/solcalc/calcdetails.html](https://gml.noaa.gov/grad/solcalc/calcdetails.html)):

| Phenomenon | Geometric Criterion | Atmospheric Refraction | Disk Limb / Parallax |
|---|---|---|---|
| **Sunrise / Sunset** | Geometric zenith distance of Sun's center = $90.8333^\circ$ (altitude $-50' = -0.8333^\circ$) | $34'$ ($0.5667^\circ$) standard at horizon | Upper limb ($+16'$ mean solar semidiameter; dynamic $0.2666^\circ / R_{\text{AU}}$ in high-precision engines) |
| **Civil Twilight** | Geometric altitude of Sun's center = $-6^\circ$ (zenith distance $96^\circ$) | None (unrefracted geometric center) | Center of disk |
| **Nautical Twilight** | Geometric altitude of Sun's center = $-12^\circ$ (zenith distance $102^\circ$) | None | Center of disk |
| **Astronomical Twilight** | Geometric altitude of Sun's center = $-18^\circ$ (zenith distance $108^\circ$) | None | Center of disk |
| **Moonrise / Moonset** | Geocentric zenith distance $= 90.5666^\circ + s_{\text{Moon}} - \pi_{\text{Moon}}$ (or topocentric upper limb crossing refracted horizon) | $34'$ standard at horizon | **Must** account for variable apparent semidiameter ($15'$–$17'$) and large horizontal parallax ($54'$–$61'$); geocentric center is $5'$–$10'$ *above* geocentric horizon at rise/set |

**Accuracy ceiling of nature:** USNO explicitly warns ([RST_defs](https://aa.usno.navy.mil/faq/RST_defs)) that unpredictable atmospheric pressure, temperature, humidity, and local topography introduce $\ge 1\text{ min}$ real-world variation at mid-latitudes and many minutes at high latitudes where bodies intersect the horizon at shallow angles. Thus, an ephemeris accurate to $\le 1'$ (producing rise/set times accurate to $\le 5\text{–}60\text{ s}$ against USNO/JPL Horizons) exceeds physical atmospheric certainty.

### 1.2 Real-Time Solar & Lunar Altitude / Azimuth

Per USNO (*Computing Altitude and Azimuth from GAST*, [aa.usno.navy.mil/faq/alt_az](https://aa.usno.navy.mil/faq/alt_az)):

Given apparent right ascension $\alpha$, declination $\delta$ (equator of date), Greenwich Apparent Sidereal Time $\text{GAST}$, observer latitude $\phi$ (north positive), and east longitude $\lambda$:

$$\text{LHA} = (\text{GAST} - \alpha) \times 15^\circ + \lambda$$

$$\sin a = \cos(\text{LHA})\cos\delta\cos\phi + \sin\delta\sin\phi$$

$$A = \operatorname{atan2}\!\Big(-\sin(\text{LHA}),\; \tan\delta\cos\phi - \sin\phi\cos(\text{LHA})\Big) \pmod{360^\circ}$$

where $a \in [-90^\circ, +90^\circ]$ is geometric altitude and $A \in [0^\circ, 360^\circ)$ is azimuth clockwise from true north. For apparent (refracted) altitude above/near the horizon, NOAA ([calcdetails.html](https://gml.noaa.gov/grad/solcalc/calcdetails.html)) applies piecewise refraction (e.g., for $5^\circ \le h \le 85^\circ$: $\Delta h = \frac{1}{3600}(58.1/\tan h - 0.07/\tan^3 h + 0.000086/\tan^5 h)$), while Astronomy Engine applies a smooth standard-atmosphere model via `Astronomy_Horizon(..., REFRACTION_NORMAL)`. For the Moon, **topocentric parallax** (up to $\sim 1^\circ$ near the horizon) is mandatory before converting $(\alpha, \delta) \to (a, A)$; `Astronomy_Equator(BODY_MOON, &t, observer, EQUATOR_OF_DATE, ABERRATION)` applies topocentric parallax automatically.

### 1.3 Moon Phase Angle, Illumination Fraction & Hemisphere-Dependent Lunar Limb Tilt

Per USNO (*Phases of the Moon*, [aa.usno.navy.mil/faq/moon_phases](https://aa.usno.navy.mil/faq/moon_phases)) and Taylor, Bell, Hilton & Sinclair (*Computation of the Quantities Describing the Lunar Librations in The Astronomical Almanac*, USNO/HMNAO Technical Note 2011, Appendix C, [aa.usno.navy.mil/downloads/reports/Tayloretal2011.pdf](https://aa.usno.navy.mil/downloads/reports/Tayloretal2011.pdf)):

1. **Lunar Phase (Ecliptic Elongation):** Primary phases occur at exact excess of apparent geocentric ecliptic longitude of the Moon over the Sun:
   - New Moon = $0^\circ$, First Quarter = $90^\circ$, Full Moon = $180^\circ$, Last Quarter = $270^\circ$ (`Astronomy_MoonPhase` returns $[0^\circ, 360^\circ)$).
2. **Illuminated Fraction ($f_i$):** From geocentric angular elongation $E$, where $\cos E = \sin\delta_S\sin\delta + \cos\delta_S\cos\delta\cos(\alpha_S - \alpha)$, and Earth–Moon distance $d$, Earth–Sun distance $d_S$ (Taylor et al. 2011, Eq. C.3–C.7):
   $$\cos i = \frac{d - d_S\cos E}{\sqrt{d^2 + d_S^2 - 2 d d_S\cos E}}, \qquad f_i = \frac{1 + \cos i}{2}$$
   where $i \in [0^\circ, 180^\circ]$ is the selenocentric phase angle ($0^\circ$ at Full Moon, $180^\circ$ at New Moon). `Astronomy_Illumination(BODY_MOON, t)` returns both `phase_angle` ($i$) and `phase_fraction` ($f_i$).
3. **Hemisphere-Dependent Lunar Limb Tilt (Why the Crescent Tilts Differently in Northern vs. Southern Hemispheres and Across the Night):**
   - **Position angle of the bright limb ($\chi$ / $PA_B$):** Angle of the midpoint of the illuminated limb measured eastward (counterclockwise on sky) from celestial north on the true equator of date (Taylor et al. 2011, Eq. C.1–C.4; Meeus *Astronomical Algorithms* Eq. 48.5):
     $$\chi = \operatorname{atan2}\!\Big(\cos\delta_S \sin(\alpha_S - \alpha),\; \sin\delta_S\cos\delta - \cos\delta_S\sin\delta\cos(\alpha_S - \alpha)\Big) \pmod{360^\circ}$$
   - **Parallactic angle ($q$):** Angle at the Moon from celestial north to the observer's zenith, negative east of meridian and positive west of meridian (Meeus *Astronomical Algorithms* Eq. 14.1; verified in Almanac `CONTRACT.md` [docs/CONTRACT.md](https://raw.githubusercontent.com/openwatersio/almanac/main/docs/CONTRACT.md)):
     $$q = \operatorname{atan2}\!\Big(\sin H,\; \tan\phi\cos\delta - \sin\delta\cos H\Big)$$
     where $H$ is the Moon's topocentric local hour angle and $\phi$ is observer geodetic latitude.
   - **Zenith angle of the bright limb (rendering rotation):**
     $$\theta_{\text{zenith}} = \chi - q$$
     As stated in Taylor et al. (2011, p. 15): *"The zenith angle of the bright limb is $PA_B$ minus the parallactic angle of the Moon."* This single formula naturally handles:
     - **Northern Hemisphere** (waxing crescent lit on right / lower-right),
     - **Southern Hemisphere** (flipped ~180° — waxing crescent lit on left),
     - **Tropics** ("Cheshire Cat" / boat-shaped horizontal crescent when $\theta_{\text{zenith}} \approx 180^\circ$ or $0^\circ$), and
     - **Diurnal field rotation** from moonrise through culmination to moonset.
   - **Dial Design Note:** Horological moonphase apertures can expose a toggle or deliberate design choice between *traditional northern-hemisphere horological orientation* (fixed upright waxing-right / waning-left dial) vs. *true local sky orientation* ($\chi - q$). Both are trivially supported once $\chi$ and $q$ are computed.

### 1.4 Algorithm Tiers: Accuracy vs. Complexity

| Algorithm Tier | Primary Source | Solar Accuracy | Lunar Accuracy | Polar / Edge Cases | Implementation Complexity |
|---|---|---|---|---|---|
| **Low-precision closed-form** (USNO `sun_approx` / NOAA spreadsheet / *Almanac for Computers*) | [aa.usno.navy.mil/faq/sun_approx](https://aa.usno.navy.mil/faq/sun_approx), [gml.noaa.gov/grad/solcalc/calcdetails.html](https://gml.noaa.gov/grad/solcalc/calcdetails.html) | $\sim 1'$ (1800–2200); sunrise/set $\le 1\text{ min}$ within $\pm 72^\circ$, $\le 10\text{ min}$ beyond $\pm 72^\circ$ | Does **not** provide accurate Moon coordinates / moonrise / moonset | Single-day $\arccos(-\tan\phi\tan\delta)$ clips cleanly when $|\cos H_0| > 1$, but misses midnight crossings & shallow polar grazing | ~100–250 LOC; **insufficient** for lunar ephemeris & 1-second 24 Solar Terms |
| **Mid-precision analytic (Meeus Ch. 25, 47, 48 / ELP-2000 truncated)** | Jean Meeus, *Astronomical Algorithms* (2nd ed., 1998/1999) | $\sim 0.01^\circ$ (Ch. 25) to $\le 1''$ (VSOP87D App. III) | $\sim 10''$ lon, $\sim 4''$ lat (Ch. 47: 60 periodic terms) | Requires iterative root-finding (Ch. 15 or Brent/secant) for high-latitude rise/set & moonrise/set | ~1,200–2,500 LOC in pure Swift; high maintenance & verification burden |
| **Truncated VSOP87 + Montenbruck–Pfleger MOON2 + IAU 2000B nutation** (Astronomy Engine / Almanac) | Don Cross [github.com/cosinekitty/astronomy](https://github.com/cosinekitty/astronomy), NOVAS C 3.1, JPL Horizons | **$\le 1'$** (equinoxes/solstices verified $\le 2\text{ min}$ 1800–2100; modern solar terms within seconds; event times $\le 60\text{ s}$) | **$\le 1'$** angular, $\le 70\text{ km}$ distance; full topocentric parallax | Iterative bracketed root search (`SearchRiseSetEx`, `SearchAltitude`, `SearchHourAngleEx`) handles polar day/night & multi-day gaps natively | **Zero custom math** (drop-in 2-file MIT C library or SwiftPM package) |
| **Full VSOP87 + ELP/MPP02** (AA+ / SwiftAA) | P.J. Naughter AA+ / [github.com/onekiloparsec/SwiftAA](https://github.com/onekiloparsec/SwiftAA) | Sub-arcsecond | Sub-arcsecond | Supported, but Meeus Ch. 15 single-day rise/set needs care near poles | ~430,000 LOC / 31 MB C++ source; overkill & licensing caveat (see §5) |

### 1.5 High-Latitude Polar Day / Polar Night & Moonrise Edge Cases

1. **Polar Day / Polar Night / Perpetual Twilight:**
   - Above $|\phi| \approx 66.56^\circ$ (and slightly equatorward due to $50'$ refraction + solar semidiameter, down to $\sim 65.7^\circ$), the Sun may stay continuously above the horizon (**midnight sun / polar day**) or below it (**polar night**) for days to months.
   - Even at mid-high latitudes ($|\phi| > 48.5^\circ$, e.g. London, Paris, Seattle, Vancouver in June), the Sun never descends below $-18^\circ$ at local solar midnight — **astronomical night never occurs** (perpetual astronomical twilight). Above $\sim 54.5^\circ$ nautical twilight persists all night; above $\sim 60.5^\circ$ civil twilight persists all night.
   - **API Behavior:** In Astronomy Engine, `Astronomy_SearchRiseSetEx` and `Astronomy_SearchAltitude` return `ASTRO_SEARCH_FAILURE` (a documented normal condition, not an error — [source/c/README.md](https://raw.githubusercontent.com/cosinekitty/astronomy/master/source/c/README.md)) when no crossing occurs within `limitDays`.
   - **Clock / Dial State Machine Requirement:** Never assume every civil day has a `[sunrise, sunset]` pair or all 6 twilight transitions. Instead, drive the continuous day/night dial transform from **instantaneous solar altitude $a_\odot(t)$** (always well-defined for every $(\phi, \lambda, t)$) and sample the 24-hour curve $[a_\odot(t_0), \dots, a_\odot(t_0 + 24\text{h})]$ plus optional next-event searches (`limitDays = 1` for today's dial ticks, or `limitDays = 365` if displaying "Next sunrise in N days").
2. **Moonrise / Moonset Skipping a Civil Day:**
   - Because the Moon advances eastward by $\sim 13.2^\circ/\text{day}$, consecutive moonrises are separated by **~24h 50m** on average (USNO [RST_defs](https://aa.usno.navy.mil/faq/RST_defs)). Roughly once every ~29 days, a civil calendar date has **no moonrise** or **no moonset** (e.g., rises at 23:45 on Day $N$ and 00:35 on Day $N+2$).
   - **UI Requirement:** Moonrise/moonset fields must be nullable (`Date?`) per civil day, showing `"—"` (or next upcoming event with date badge) rather than crashing or wrapping to the previous day.

---

## 2. Apple `Foundation.Calendar(identifier: .chinese)` (ICU-Backed)

### 2.1 Primary Sources & Empirical Verification

Verified against:
- Apple Developer Documentation: [`Calendar.Identifier.chinese`](https://developer.apple.com/documentation/foundation/calendar/identifier-swift.enum/chinese)
- ICU4C source code: [`icu4c/source/i18n/chnsecal.h`](https://raw.githubusercontent.com/unicode-org/icu/main/icu4c/source/i18n/chnsecal.h), [`chnsecal.cpp`](https://raw.githubusercontent.com/unicode-org/icu/main/icu4c/source/i18n/chnsecal.cpp), [`astro.cpp`](https://raw.githubusercontent.com/unicode-org/icu/main/icu4c/source/i18n/astro.cpp)
- Swift open-source Foundation tests: [`swiftlang/swift-foundation/.../ChineseCalendarTests.swift`](https://raw.githubusercontent.com/swiftlang/swift-foundation/main/Tests/FoundationEssentialsTests/ChineseCalendarTests.swift)
- Live empirical execution of Swift `Foundation.Calendar(identifier: .chinese)` on Apple Darwin (macOS arm64, same CoreFoundation/ICU engine as iOS/iPadOS).

### 2.2 What `DateComponents` Provides

Requesting `calendar.dateComponents([.era, .year, .month, .day, .isLeapMonth], from: date)` returns:

| Component | Meaning in `.chinese` | Verified Example (`2025-01-29` CST, LNY) | Verified Example (`2025-07-25` CST, Leap 6) |
|---|---|---|---|
| `era` | 60-year sexagenary cycle number starting from 2637 BCE (61st year of Huang Di; `CYCLE_EPOCH = -2636` in `chnsecal.cpp`). `1984-02-02` = `era 78, year 1` (甲子). | `78` | `78` |
| `year` | **1..60** position within the current 60-year sexagenary cycle (NOT a Gregorian year!). `1 = 甲子`, `42 = 乙巳` (2025), `43 = 丙午` (2026). | `42` | `42` |
| `month` | **1..12** lunar month number (`1 = 正月`, `11 = 冬月`, `12 = 腊月`). Leap months share the preceding month's number. | `1` | `6` |
| `day` | **1..29** or **1..30** lunar day of month. | `1` | `1` |
| `isLeapMonth` | `Bool` (`true` if intercalary / leap month, `false` otherwise). | `false` | `true` |

### 2.3 Exact Timezone Behavior (Verified in ICU `chnsecal.cpp` & Live Swift)

There are **two distinct timezones** at work in ICU `ChineseCalendar`:
1. **Internal Astronomical Zone (`CHINA_ZONE = GMT+8:00`, hardcoded in `chnsecal.cpp:74`):** All new-moon and winter-solstice calculations are performed in fixed `UTC+8` (`CHINA_OFFSET = 8 * kOneHour`; historical pre-1929 Beijing meridian `GMT+7:45:40` is intentionally ignored per `chnsecal.h:50–53`). This assigns every Gregorian calendar date (Julian Day Number) a canonical Chinese lunar date.
2. **Caller's `Calendar.timeZone`:** Converts the input `Date` instant into a local civil calendar date `(Y, M, D)` *first*, and then looks up the Chinese date for that Julian Day Number!

**Empirical Proof (live Darwin run at `2025-01-28T16:01:00Z` = `2025-01-29 00:01 CST` = `2025-01-28 08:01 PST`):**
- `cal.timeZone = Asia/Shanghai` → `year=42, month=1, day=1` (**2025 Lunar New Year**, because it is Jan 29 in Shanghai).
- `cal.timeZone = America/Los_Angeles` → `year=41, month=12, day=29` (**still LNY Eve**, because it is Jan 28 in Los Angeles!).
- `cal.timeZone = UTC` → `year=41, month=12, day=29`.

**Implication for Clock Design:** This behavior is actually **desirable for overseas diaspora users** when `cal.timeZone = .current` (in Los Angeles, people celebrate Lunar New Year on local civil date Jan 29, not at 8:00 AM on Jan 28), **unless** the user explicitly wants Beijing-real-time lunar date synchronization. This distinction must be explicit in the app's calendar timezone policy.

### 2.4 Localization Findings (`en_US`, `zh_Hans_CN`, `zh_Hant_TW`, `zh_Hant_HK`)

Empirically observed outputs on Darwin for `2025-07-25` (乙巳年闰六月初一):

| API / Pattern | `en_US` | `zh_Hans_CN` | `zh_Hant_TW` |
|---|---|---|---|
| `Date.FormatStyle(date: .complete)` | `Friday, Sixth Monthbis 1, 2025(yi-si)` | `2025乙巳年闰六月初一星期五` | `2025(乙巳)閏六月初一 星期五` |
| `Date.FormatStyle(date: .long)` | `Sixth Monthbis 1, 2025(yi-si)` | `2025乙巳年闰六月初一` | `2025(乙巳)閏六月初一` |
| `Date.FormatStyle(date: .abbreviated)` | `Mo6bis 1, 2025` | `2025年闰六月初一` | `2025年閏六月初一` |
| `DateFormatter` `dateFormat = "U \| r \| y \| MMMM \| d"` | `yi-si \| 2025 \| 42 \| Sixth Monthbis \| 1` | `乙巳 \| 2025 \| 42 \| 闰六月 \| 1` | `乙巳 \| 2025 \| 42 \| 閏六月 \| 1` |
| `setLocalizedDateFormatFromTemplate("MMMMd")` | `Sixth Monthbis 1` | `闰6月1日` *(loses `六` & `初一`!)* | `閏6月1日` *(loses `六` & `初一`!)* |
| `setLocalizedDateFormatFromTemplate("U")` | `42` *(drops cyclic name!)* | `42年` *(drops `乙巳`!)* | `42年` *(drops `乙巳`!)* |
| `cal.monthSymbols` | `["First Month", ..., "Twelfth Month"]` | `["正月", ..., "冬月", "腊月"]` | `["正月", ..., "冬月", "臘月"]` |

**Critical Localization Pitfalls Discovered:**
1. **Unacceptable English Leap-Month Output:** ICU/CLDR formats English leap months using `{0}bis` (`"Sixth Monthbis"`, `"Mo6bis"`). A flagship horological dial MUST use a custom formatter (e.g., `"Leap 6th Mo 1"` / `"Leap Month 6, Day 1"` in English; `"闰六月初一"` in zh-Hans; `"閏六月初一"` in zh-Hant).
2. **`d` vs. Traditional Chinese Day Names (`初一`..`廿九`..`三十`):** Only `dateStyle` / `FormatStyle` invokes ICU's `hanidays` numbering system; custom `dateFormat = "d"` or `fromTemplate("MMMMd")` degrades to Arabic digits (`"闰6月1日"`). Custom lookup tables (`初一`..`初十`, `十一`..`二十`, `廿一`..`廿九`, `三十`) are 30 strings and 100% deterministic.
3. **Traditional Month 11 / 12 Naming:** Note that ICU `monthSymbols` uses `"冬月"` / `"腊月"` (`"臘月"`), whereas GB/T 33661-2017 Clause 3(2) ([PMO2022](https://pmo.cas.cn/xwdt2019/kpdt2019/202203/P020240201504886119982.pdf)) formally specifies numeric names `"十一月"` / `"十二月"` (with `"正月"` for Month 1). Both are widely recognized; horological dials conventionally prefer `"冬月"` / `"腊月"` (or `"十一月"` / `"十二月"`), which is trivially controlled in custom localization tables.

### 2.5 Verified Limitations & Bugs in ICU-Backed `Calendar(.chinese)`

1. **Low-Precision Ephemeris (`astro.cpp`):** ICU `CalendarAstronomer` uses fixed 1990-epoch 2-body Keplerian formulas from Peter Duffett-Smith's *Practical Astronomy with your Calculator* (`astro.cpp:320–450`), omitting planetary perturbations, nutation, and modern $\Delta T$. New moon timing errors reach **5–15 minutes**, causing 1-day month-boundary discrepancies whenever a new moon occurs near Beijing midnight (`00:00 CST`).
2. **Confirmed `day = 0` Bug on Live Darwin:** Empirically reproduced on this macOS Darwin runtime (and documented in Apple's own `swiftlang/swift-foundation` [`ChineseCalendarTests.swift:155`](https://raw.githubusercontent.com/swiftlang/swift-foundation/main/Tests/FoundationEssentialsTests/ChineseCalendarTests.swift)):
   - `2057-09-28 CST` → `era=79, year=14, month=9, day=0, isLeapMonth=false` *(invalid day 0!)*
   - `2097-08-07 CST` → `era=79, year=54, month=7, day=0, isLeapMonth=false` *(invalid day 0!)*
   - `2089-09-04 CST` → `era=79, year=46, month=8, day=1` *(1 day early vs. DE431/HKO `m=7, d=30`)*
   - Note: `2033-11-22` (Month 11) and `2033-12-22` (rare Leap Month 11) **do** pass correctly on Darwin.
3. **What `Calendar(.chinese)` Completely Omits:**
   - **24 Solar Terms (二十四节气):** Not exposed anywhere in `Calendar.Component` or ICU public API. (ICU internally computes only approximate 30° major solar terms in private `chnsecal.cpp:majorSolarTerm()` solely to detect leap months.)
   - **Gan-Zhi Month, Day, and Hour Pillars:** Only the cyclic Year (`year: 1...60` / format symbol `U`) exists.
   - **12 Zodiac Animals (生肖):** Not exposed by Foundation.
   - **Traditional Holidays & Festivals:** Not exposed by Foundation.

---

## 3. Exact 24 Solar Terms (二十四节气) & GB/T 33661-2017

### 3.1 National Standard Specification (GB/T 33661-2017)

Per **GB/T 33661-2017 《农历的编算和颁行》 (*Calculation and promulgation of the Chinese calendar*)**, drafted by Purple Mountain Observatory, Chinese Academy of Sciences (published 2017-05-12, effective 2017-09-01; official PMO explanatory document [pmo.cas.cn/.../P020240201504886119982.pdf](https://pmo.cas.cn/xwdt2019/kpdt2019/202203/P020240201504886119982.pdf) and Yuk Tung Liu's astronomical verification [ytliu0.github.io/ChineseCalendar/rules.html](https://ytliu0.github.io/ChineseCalendar/rules.html)):

- **Astronomical Definition (定气法 / True Ecliptic Longitude):** The 24 Solar Terms are the exact instants when the **Sun's apparent geocentric ecliptic longitude $\lambda_\odot$** (referred to the **true equinox of date**, including precession, nutation, and aberration) reaches integer multiples of **$15^\circ$**:
  - **12 Minor Solar Terms / Jieqi (节气):** $\lambda_\odot = 315^\circ, 345^\circ, 15^\circ, 45^\circ, \dots, 285^\circ$ (odd multiples of $15^\circ$).
  - **12 Major Solar Terms / Zhongqi (中气):** $\lambda_\odot = 0^\circ, 30^\circ, 60^\circ, \dots, 330^\circ$ (multiples of $30^\circ$). These govern Chinese calendar intercalation (a month without a Major Solar Term in a 13-month *suì* is the leap month; Winter Solstice $270^\circ$ anchors Month 11).
- **Reference Time Zone:** **Beijing Time (UTC+8, 120°E meridian)**. The civil date of a solar term in China is the Beijing Time calendar date (`00:00:00–23:59:59 UTC+8`) containing that instant.
- **Standard Accuracy Requirement:** **1 second** for 1900–2100 (based on IERS Conventions models, excluding unannounced future leap seconds; UTC stays within $0.9\text{ s}$ of UT1 during the leap-second era).

### 3.2 Complete 24 Solar Terms Reference Table

| $\lambda_\odot$ | Type | zh-Hans | zh-Hant | English (Standard) | Approx. Gregorian |
|---:|---|---|---|---|---|
| $315^\circ$ | 节 (J1) | 立春 | 立春 | Start of Spring (Lichun) | Feb 3–5 |
| $330^\circ$ | 中 (Z1) | 雨水 | 雨水 | Rain Water (Yushui) | Feb 18–20 |
| $345^\circ$ | 节 (J2) | 惊蛰 | 驚蟄 | Awakening of Insects (Jingzhe) | Mar 5–7 |
| $0^\circ$ | 中 (Z2) | 春分 | 春分 | Spring Equinox (Chunfen) | Mar 20–22 |
| $15^\circ$ | 节 (J3) | 清明 | 清明 | Pure Brightness (Qingming) | Apr 4–6 |
| $30^\circ$ | 中 (Z3) | 谷雨 | 穀雨 | Grain Rain (Guyu) | Apr 19–21 |
| $45^\circ$ | 节 (J4) | 立夏 | 立夏 | Start of Summer (Lixia) | May 5–7 |
| $60^\circ$ | 中 (Z4) | 小满 | 小滿 | Grain Buds (Xiaoman) | May 20–22 |
| $75^\circ$ | 节 (J5) | 芒种 | 芒種 | Grain in Ear (Mangzhong) | Jun 5–7 |
| $90^\circ$ | 中 (Z5) | 夏至 | 夏至 | Summer Solstice (Xiazhi) | Jun 21–22 |
| $105^\circ$ | 节 (J6) | 小暑 | 小暑 | Minor Heat (Xiaoshu) | Jul 6–8 |
| $120^\circ$ | 中 (Z6) | 大暑 | 大暑 | Major Heat (Dashu) | Jul 22–24 |
| $135^\circ$ | 节 (J7) | 立秋 | 立秋 | Start of Autumn (Liqiu) | Aug 7–9 |
| $150^\circ$ | 中 (Z7) | 处暑 | 處暑 | End of Heat (Chushu) | Aug 22–24 |
| $165^\circ$ | 节 (J8) | 白露 | 白露 | White Dew (Bailu) | Sep 7–9 |
| $180^\circ$ | 中 (Z8) | 秋分 | 秋分 | Autumn Equinox (Qiufen) | Sep 22–24 |
| $195^\circ$ | 节 (J9) | 寒露 | 寒露 | Cold Dew (Hanlu) | Oct 8–9 |
| $210^\circ$ | 中 (Z9) | 霜降 | 霜降 | Frost's Descent (Shuangjiang) | Oct 23–24 |
| $225^\circ$ | 节 (J10) | 立冬 | 立冬 | Start of Winter (Lidong) | Nov 7–8 |
| $240^\circ$ | 中 (Z10) | 小雪 | 小雪 | Minor Snow (Xiaoxue) | Nov 22–23 |
| $255^\circ$ | 节 (J11) | 大雪 | 大雪 | Major Snow (Daxue) | Dec 6–8 |
| $270^\circ$ | 中 (Z11) | 冬至 | 冬至 | Winter Solstice (Dongzhi) | Dec 21–23 |
| $285^\circ$ | 节 (J12) | 小寒 | 小寒 | Minor Cold (Xiaohan) | Jan 5–7 |
| $300^\circ$ | 中 (Z12) | 大寒 | 大寒 | Major Cold (Dahan) | Jan 20–21 |

### 3.3 Offline Sub-Minute Calculation

Using Astronomy Engine's **`Astronomy_SearchSunLongitude(targetLon, startTime, limitDays)`** ([source/c/astronomy.c:6786](https://raw.githubusercontent.com/cosinekitty/astronomy/master/source/c/astronomy.c), [source/c/README.md](https://raw.githubusercontent.com/cosinekitty/astronomy/master/source/c/README.md)):
- `Astronomy_SunPosition` evaluates the Sun's geocentric apparent ecliptic longitude in **ECT (True Ecliptic of Date)** — matching GB/T 33661-2017's exact coordinate frame (precession + IAU nutation + aberration, referenced to the true equinox of date).
- `Astronomy_SearchSunLongitude` finds the exact crossing to `0.01 s` solver tolerance using Brent/secant root finding (`limitDays <= 10` recommended, seeded around the approximate Gregorian date of each term).
- **Accuracy:** Truncated VSOP87 solar longitude error is $< 1''\text{–}3''$ (translating to **$\sim 1\text{–}5\text{ s}$** in solar term instant for modern years, and validated $< 2\text{ min}$ across 1800–2100 against USNO). This achieves sub-minute accuracy offline with zero lookup tables and $< 1\text{ ms}$ total compute time for all 24 terms of a year.

### 3.4 Timezone Policy Decision Input (UTC+8 vs. User Local Civil Date)

A solar term is a **single global physical instant** $t_{\text{term}}$ (UTC). Because Beijing Time is UTC+8, converting $t_{\text{term}}$ into a civil date can differ by 1 day outside Asia:
- *Example:* 2025 Lichun occurs at `2025-02-03T14:10:13Z` → **`2025-02-03 22:10` CST (UTC+8)** and **`2025-02-03 06:10` PST (UTC-8)** (same date), whereas 2026 Vernal Equinox occurs at `2026-03-20T14:46Z` (`2026-03-20 22:46` CST), while a term at `02:00 CST` on Day $D$ falls at `10:00 PST` on Day $D-1$ in California!
- **Recommended Product Decision:**
  - **Chinese calendar structural rules** (leap month placement, New Moon month boundaries) MUST always evaluate astronomically in **UTC+8 (GB/T 33661-2017)** so that every user sees the globally standard Chinese lunar calendar dates.
  - **Solar Term display:** Display the exact **instant** formatted in the user's **local timezone** (or Beijing Time when viewing Beijing), and highlight the Solar Term on the **local civil day** containing $t_{\text{term}}$ (or offer a setting: *"Standard China Time (UTC+8)"* vs. *"Local Solar Time / Local Timezone"* — default to **Local Timezone** for physical astronomical consistency with local equinox/solstice instants, while optionally annotating Beijing date if they differ, OR default to **UTC+8** for Chinese traditional calendar parity; this is an explicit product decision to lock in the spec).

---

## 4. Gan-Zhi (Sexagenary Cycle) Pillars & 12 Zodiac Animals

Primary sources: GB/T 33661-2017 PMO Interpretation ([P020240201504886119982.pdf](https://pmo.cas.cn/xwdt2019/kpdt2019/202203/P020240201504886119982.pdf)) and Yuk Tung Liu (*Sexagenary Cycle*, [ytliu0.github.io/ChineseCalendar/sexagenary.html](https://ytliu0.github.io/ChineseCalendar/sexagenary.html)).

### 4.1 Canonical Lookup Tables (0-Indexed)

- **10 Heavenly Stems (天干):** `0:甲, 1:乙, 2:丙, 3:丁, 4:戊, 5:己, 6:庚, 7:辛, 8:壬, 9:癸`
- **12 Earthly Branches (地支):** `0:子, 1:丑, 2:寅, 3:卯, 4:辰, 5:巳, 6:午, 7:未, 8:申, 9:酉, 10:戌, 11:亥`
- **12 Zodiac Animals (生肖):** `0:鼠(Rat), 1:牛(Ox), 2:虎(Tiger), 3:兔(Rabbit), 4:龙/龍(Dragon), 5:蛇(Snake), 6:马/馬(Horse), 7:羊(Goat), 8:猴(Monkey), 9:鸡/雞(Rooster), 10:狗(Dog), 11:猪/豬(Pig)`

For any 0-indexed sexagenary index $k \in \{0, \dots, 59\}$: $\text{stem} = k \bmod 10$, $\text{branch} = k \bmod 12$, $\text{zodiac} = k \bmod 12$.

### 4.2 Exact Mathematical Formulas for All Four Pillars

1. **Year Pillar (年柱) & Zodiac (生肖):**
   - **Epoch Anchor (GB/T 33661-2017):** Lunar year starting `1984-02-02 00:00 CST` = `甲子年` ($k = 0$, Rat).
   - **From `Calendar(.chinese)` `year` ($y_{\text{cycle}} \in 1\dots 60$):** $k_{\text{year}} = (y_{\text{cycle}} - 1) \bmod 60$.
   - **From Gregorian year $Y$ (after year boundary):** $k_{\text{year}} = ((Y - 1984) \bmod 60 + 60) \bmod 60$.
2. **Day Pillar (日柱) — Continuous Unbroken 60-Day Cycle (Independent of Months/Leaps):**
   - **Epoch Anchor (GB/T 33661-2017):** Gregorian `1949-10-01` (Beijing Time) = **`甲子日`** ($k = 0$).
   - Computing standard proleptic Gregorian Julian Day Number $\text{JDN}$ (at noon): $\text{JDN}(1949\text{-}10\text{-}01) = 2433191$.
   - **Canonical Formula:**
     $$k_{\text{day}} = ((\text{JDN} + 49) \bmod 60 + 60) \bmod 60$$
     *(Empirically verified: $(2433191 + 49) \bmod 60 = 0 \to \text{甲子}$; `2025-01-29` $\text{JDN} = 2460705 \to k = 34 \to \text{戊戌}$).*
   - **Day Boundary Note:** GB/T 33661-2017 changes the day pillar at **00:00 midnight** (civil day). Traditional BaZi/Ziwei practitioners sometimes split *early/late Zi hour* at 23:00; for a civil horological clock, **00:00 midnight** is canonical per GB/T 33661-2017.
3. **Month Pillar (月柱) — Five Tigers Rule (五虎遁):**
   - The Yin (寅) month stem is determined solely by the Year Stem $s_{\text{year}} \in \{0\dots 9\}$:
     $$s_{\text{month,Yin}} = ((s_{\text{year}} \bmod 5) \times 2 + 2) \bmod 10$$
     (甲/己 year → 丙寅; 乙/庚 → 戊寅; 丙/辛 → 庚寅; 丁/壬 → 壬寅; 戊/癸 → 甲寅).
   - For month offset $m \in \{0\dots 11\}$ where $0 = \text{寅}, 1 = \text{卯}, \dots, 10 = \text{子}, 11 = \text{丑}$:
     $$s_{\text{month}} = (s_{\text{month,Yin}} + m) \bmod 10, \qquad b_{\text{month}} = (2 + m) \bmod 12$$
   - **Two Historical Systems** ([ytliu0.github.io/ChineseCalendar/sexagenary.html](https://ytliu0.github.io/ChineseCalendar/sexagenary.html)):
     - *System 1 (Lunar-month bounded, civil/almanac):* $m = \text{lunarMonth} - 1$; leap months either inherit the preceding month or split at the minor solar term.
     - *System 2 (Jieqi-bounded, solar/BaZi — standard in modern perpetual calendars/almanacs):* Each month begins at the exact minor solar term (J1 立春 starts 寅月, J2 惊蛰 starts 卯月, ..., J12 小寒 starts 丑月). **Eliminates leap-month ambiguity completely.**
4. **Hour Pillar (时柱) — Five Rats Rule (五鼠遁) *(optional complication)*:**
   - The 12 double-hours (*shíchen* 时辰): `子 (23:00–01:00)`, `丑 (01:00–03:00)`, ..., `亥 (21:00–23:00)`.
   - Zi-hour stem from Day Stem $s_{\text{day}}$: $s_{\text{hour,Zi}} = ((s_{\text{day}} \bmod 5) \times 2) \bmod 10$; for branch $b_{\text{hour}} \in \{0\dots 11\}$: $s_{\text{hour}} = (s_{\text{hour,Zi}} + b_{\text{hour}}) \bmod 10$.

### 4.3 Year & Zodiac Boundary Convention: Lunar New Year vs. Lichun (立春)

| Convention | Governing Authority | Transition Moment | When They Differ |
|---|---|---|---|
| **Lunar New Year (正月初一 00:00 CST)** | **GB/T 33661-2017** (National Standard, Purple Mountain Observatory) & Apple `Foundation.Calendar(.chinese)` | 00:00 on Day 1 of Month 1 (Jan 21 – Feb 20) | Every year in the window between LNY and Lichun (Feb 3–5) — e.g., **Jan 29 – Feb 3, 2025** (LNY before Lichun) or **Feb 4 – Feb 16, 2026** (Lichun before LNY) |
| **Lichun (立春, $\lambda_\odot = 315^\circ$)** | Traditional Chinese metaphysics / Four Pillars (四柱八字 / 命理) & solar Gan-Zhi calendar (干支历) | Exact astronomical instant of $\lambda_\odot = 315^\circ$ (Feb 3–5) | Same ~1–2 week window each year |

**Recommendation for Spec:** Default to **Lunar New Year (GB/T 33661-2017)** for the Year Gan-Zhi and Zodiac animal (matching the national standard, Apple Calendar, Hong Kong Observatory, and mainstream public expectations worldwide). Because our engine computes the exact instant of Lichun anyway, we can optionally offer a clean preference toggle in Settings (*"Zodiac / Year Boundary: Lunar New Year (Standard) / Lichun (Solar Term)"*) if traditional almanac / BaZi enthusiasts are targeted—and use **Jieqi-bounded (System 2)** if displaying a full Four-Pillars Month Pillar.

---

## 5. Evaluation of Open-Source Swift / C Offline Options

Verified directly from each repository's source code, `Package.swift`, `LICENSE`, and documentation:

| Library | Language & Integration | Ephemeris Models & Accuracy | Feature Coverage (Clock Needs) | License & App Store Suitability | Footprint | Verdict |
|---|---|---|---|---|---|---|
| **Astronomy Engine** ([cosinekitty/astronomy](https://github.com/cosinekitty/astronomy) v2.1.19) | **Pure C** (2 files: `astronomy.c`, `astronomy.h`); native SwiftPM C target, zero dependencies | Truncated VSOP87 + NOVAS C 3.1 + Montenbruck–Pfleger Moon + Espenak–Meeus $\Delta T$; **$\le 1'$** vs. NOVAS/JPL Horizons across millennia | Sun/Moon alt/az, rise/set, civil/nautical/astro twilight, moon phase/illumination, eclipses, **arbitrary `SearchSunLongitude` (24 Solar Terms)**, `SearchMoonPhase` (New Moons). *(Add ~25 LOC Swift for bright-limb $\chi$ & parallactic angle $q$.)* | **MIT** — ideal for App Store; clean attribution | **545 KB** C source (~120–180 KB compiled arm64 object) | **Recommended #1** — battle-tested, tiny, covers both sky dial AND exact 24 Solar Terms + lunar calendar |
| **Almanac** ([openwatersio/almanac](https://github.com/openwatersio/almanac) v0.16.0) | **Pure Swift 6** SwiftPM package; zero dependencies | Translated from Astronomy Engine (same $\le 1'$ accuracy), verified vs. JPL Horizons/USNO for **1950–2100** | Sun/Moon alt/az, rise/set, twilights, `sunIsUp`, `moonIllumination`, **`moonOrientation` ($\chi, q$ built-in)**, eclipses, seasons (4 equinoxes/solstices). **Missing:** arbitrary `SearchSunLongitude` for 24 Solar Terms. | **MIT** — App Store safe | ~7,400 LOC Swift, zero data files | **Strong #2 (pure Swift)** — great ergonomics, but pre-1.0 (`0.x`), restricted to 1950–2100, and needs solar-longitude search added for 24 Solar Terms |
| **SwiftAA** ([onekiloparsec/SwiftAA](https://github.com/onekiloparsec/SwiftAA) v3.0.1) | Swift wrapping C (`AABridge`) wrapping **C++ (`AA+` 2.63)** | Full Meeus *Astronomical Algorithms* + full VSOP87 + ELP/MPP02 (sub-arcsecond) | Extremely comprehensive (Sun, Moon, planets, bright limb, parallactic angle, solar longitude) | **MIT wrapper, custom non-OSI AA+ license** (binary distribution allowed; source redistribution restricted to author's official releases; copyright headers immutable) | **~430,000 LOC / 31 MB C++ source**; heavy compile time & binary bloat (hurts WidgetKit extension size/RAM) | **Not recommended** — massive binary/compile footprint and non-standard AA+ license for negligible benefit over $\le 1'$ |
| **Solar** ([ceeK/Solar](https://github.com/ceeK/Solar) v4.0.1) | Pure Swift (1 file) | USNO *Almanac for Computers* low-precision formula (~5 min tolerance) | Sunrise, sunset, civil/nautical/astro twilight **only** | **MIT** | ~250 LOC | **Insufficient** — no Sun alt/az, no Moon, no 24 Solar Terms |
| **Hand-rolled Pure-Swift Meeus** | Pure Swift | Depends on terms included (Ch. 25 + Ch. 47 + Ch. 14/15/48) | Whatever is written & verified | First-party owned | ~1,500–2,500 LOC | **Not recommended** — re-implementing & validating lunar perturbations, nutation, topocentric parallax, and polar root-finding duplicates Astronomy Engine with far higher bug risk |

---

## 6. Key Decision Inputs for Product & Technical Spec

1. **Ephemeris Core:** Adopt **Astronomy Engine (C target in SwiftPM)** wrapped behind a thin, value-type, `Sendable` Swift `AstronomyEngine` facade (shared between the main app target and the WidgetKit extension). Add a 25-line pure-Swift helper computing bright-limb position angle $\chi$ (USNO Taylor et al. 2011 Eq. C.4) and parallactic angle $q$ (Meeus Eq. 14.1) from Astronomy Engine's topocentric equator-of-date Sun/Moon coordinates.
2. **Chinese Lunisolar Calendar Engine:** Build a small (~150-line) Swift `ChineseCalendarEngine` backed by Astronomy Engine's `SearchSunLongitude` (all 24 Solar Terms to seconds) and `SearchMoonPhase(0)` (New Moons in UTC+8) following GB/T 33661-2017 rules, with custom EN / zh-Hans / zh-Hant formatters. This eliminates ICU's `day = 0` bugs (2057/2097), avoids CLDR's `"Sixth Monthbis"` English leap-month bug, and guarantees perfect synchronization between the lunar calendar, 24 Solar Terms, and moon-phase complication.
3. **Product Decisions to Lock in `map.md` / Spec:**
   - **Moon Disk Tilt Mode:** True local sky orientation ($\chi - q$, hemisphere- & time-accurate) vs. traditional fixed horological moonphase orientation (or user toggle).
   - **Zodiac / Gan-Zhi Year Boundary:** Default to **Lunar New Year** (GB/T 33661-2017 standard); decide whether to expose a Settings toggle for **Lichun** (BaZi convention).
   - **Solar Term & Lunar Date Timezone Outside UTC+8:** Evaluate calendar structure in UTC+8 per GB/T 33661-2017, then decide whether overseas users see lunar dates mapped to their local civil date (matching Apple Calendar / diaspora custom) and whether Solar Terms highlight on local civil date vs. Beijing civil date.
   - **Polar Day/Night Dial UX:** Drive the continuous day/night ring from instantaneous solar altitude $a_\odot(t)$ and render nullable rise/set/twilight markers gracefully (e.g., `"Midnight Sun"` / `"Polar Night"` / `"Perpetual Twilight"` states when `ASTRO_SEARCH_FAILURE` occurs).

---

## Primary Sources Cited

- **U.S. Naval Observatory (USNO):**
  - *Rise, Set, and Twilight Definitions*: https://aa.usno.navy.mil/faq/RST_defs
  - *Computing Times of Rise, Set, and Twilight*: https://aa.usno.navy.mil/faq/rs_algor
  - *Computing Approximate Solar Coordinates*: https://aa.usno.navy.mil/faq/sun_approx
  - *Computing Altitude and Azimuth from GAST*: https://aa.usno.navy.mil/faq/alt_az
  - *Phases of the Moon and Percent Illuminated*: https://aa.usno.navy.mil/faq/moon_phases
  - Taylor, D. B., Bell, S. A., Hilton, J. L., & Sinclair, A. T. (2011), *Computation of the Quantities Describing the Lunar Librations in The Astronomical Almanac* (Appendix C: Bright Limb & Illuminated Fraction): https://aa.usno.navy.mil/downloads/reports/Tayloretal2011.pdf
- **NOAA Global Monitoring Laboratory:**
  - *Solar Calculation Details*: https://gml.noaa.gov/grad/solcalc/calcdetails.html
- **Chinese National Standard GB/T 33661-2017:**
  - Purple Mountain Observatory, Chinese Academy of Sciences, *国家标准《农历的编算和颁行》解读材料* (Official Standard Interpretation PDF): https://pmo.cas.cn/xwdt2019/kpdt2019/202203/P020240201504886119982.pdf
  - Liu, Y. T. (UIUC), *Rules for the Chinese Calendar* & *Sexagenary Cycle*: https://ytliu0.github.io/ChineseCalendar/rules.html and https://ytliu0.github.io/ChineseCalendar/sexagenary.html
- **Apple Foundation / ICU / Swift Foundation:**
  - Apple Developer Documentation — `Calendar.Identifier.chinese`: https://developer.apple.com/documentation/foundation/calendar/identifier-swift.enum/chinese
  - Unicode ICU4C source — `chnsecal.h`, `chnsecal.cpp`, `astro.cpp`: https://raw.githubusercontent.com/unicode-org/icu/main/icu4c/source/i18n/chnsecal.h, https://raw.githubusercontent.com/unicode-org/icu/main/icu4c/source/i18n/chnsecal.cpp, https://raw.githubusercontent.com/unicode-org/icu/main/icu4c/source/i18n/astro.cpp
  - Apple `swift-foundation` — `ChineseCalendarTests.swift`: https://raw.githubusercontent.com/swiftlang/swift-foundation/main/Tests/FoundationEssentialsTests/ChineseCalendarTests.swift
- **Open-Source Libraries:**
  - Don Cross, *Astronomy Engine* (v2.1.19, MIT): https://github.com/cosinekitty/astronomy (`source/c/astronomy.h`, `source/c/astronomy.c`, `source/c/README.md`)
  - OpenWaters, *Almanac* (v0.16.0, MIT): https://github.com/openwatersio/almanac (`docs/CONTRACT.md`, `docs/comparison.md`)
  - Cédric Foellmi, *SwiftAA* (v3.0.1, MIT + AA+): https://github.com/onekiloparsec/SwiftAA
  - Chris Howell, *Solar* (v4.0.1, MIT): https://github.com/ceeK/Solar
