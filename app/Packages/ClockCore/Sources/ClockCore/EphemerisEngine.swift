import CAstronomy
import Foundation

/// A point on Earth the dial is computed for.
public struct Observer: Sendable, Hashable, Codable {
    public var latitude: Double
    public var longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

/// Per-frame sky state (spec §3, §9.6). Cheap enough to compute every frame.
public struct SkyState: Sendable, Equatable {
    /// Solar altitude in degrees, refraction-corrected.
    public var sunAltitude: Double
    /// True when the Sun is climbing (dawn side of the day).
    public var sunRising: Bool
    /// Sun hour angle in hours, 0 = local solar noon, range -12..<12.
    public var sunHourAngle: Double
    /// Moon hour angle in hours, 0 = upper culmination, range -12..<12.
    public var moonHourAngle: Double
    public var moonAltitude: Double
    /// Illuminated fraction of the lunar disc, 0...1.
    public var moonIllumination: Double
    /// Ecliptic phase angle, 0 = new, 90 = first quarter, 180 = full, 270 = last quarter.
    public var moonPhaseAngle: Double
    /// Angle from the observer's zenith to the Moon's bright limb, degrees (χ − q).
    public var moonBrightLimbZenithAngle: Double

    public init(sunAltitude: Double, sunRising: Bool, sunHourAngle: Double, moonHourAngle: Double,
                moonAltitude: Double, moonIllumination: Double, moonPhaseAngle: Double, moonBrightLimbZenithAngle: Double) {
        self.sunAltitude = sunAltitude
        self.sunRising = sunRising
        self.sunHourAngle = sunHourAngle
        self.moonHourAngle = moonHourAngle
        self.moonAltitude = moonAltitude
        self.moonIllumination = moonIllumination
        self.moonPhaseAngle = moonPhaseAngle
        self.moonBrightLimbZenithAngle = moonBrightLimbZenithAngle
    }
}

/// Rise/set and twilight instants for one civil day at one place.
public struct DayEphemeris: Sendable, Equatable {
    public var sunrise: Date?
    public var sunset: Date?
    public var civilDawn: Date?
    public var civilDusk: Date?
    public var moonrise: Date?
    public var moonset: Date?
}

/// Offline solar and lunar ephemeris on Astronomy Engine (MIT, ≤1 arcminute).
public enum EphemerisEngine {
    // MARK: Time conversion

    static func astroTime(_ date: Date) -> astro_time_t {
        // Astronomy Engine counts UT days from J2000 (2000-01-01 12:00 UTC).
        let j2000 = Date(timeIntervalSince1970: 946_728_000)
        return Astronomy_TimeFromDays(date.timeIntervalSince(j2000) / 86_400)
    }

    static func date(_ time: astro_time_t) -> Date {
        Date(timeIntervalSince1970: 946_728_000 + time.ut * 86_400)
    }

    // MARK: Per-frame

    public static func sky(at date: Date, observer: Observer) -> SkyState {
        var time = astroTime(date)
        let obs = Astronomy_MakeObserver(observer.latitude, observer.longitude, 0)

        let sunEq = Astronomy_Equator(BODY_SUN, &time, obs, EQUATOR_OF_DATE, ABERRATION)
        let sunHor = Astronomy_Horizon(&time, obs, sunEq.ra, sunEq.dec, REFRACTION_NORMAL)
        let sunHA = Astronomy_HourAngle(BODY_SUN, &time, obs).value

        var later = Astronomy_AddDays(time, 2.0 / 1440)
        let sunEq2 = Astronomy_Equator(BODY_SUN, &later, obs, EQUATOR_OF_DATE, ABERRATION)
        let sunAlt2 = Astronomy_Horizon(&later, obs, sunEq2.ra, sunEq2.dec, REFRACTION_NORMAL).altitude

        let moonEq = Astronomy_Equator(BODY_MOON, &time, obs, EQUATOR_OF_DATE, ABERRATION)
        let moonHor = Astronomy_Horizon(&time, obs, moonEq.ra, moonEq.dec, REFRACTION_NORMAL)
        let moonHA = Astronomy_HourAngle(BODY_MOON, &time, obs).value
        let illum = Astronomy_Illumination(BODY_MOON, time)
        let phase = Astronomy_MoonPhase(time).angle

        let tilt = brightLimbZenithAngle(
            sunRA: sunEq.ra, sunDec: sunEq.dec,
            moonRA: moonEq.ra, moonDec: moonEq.dec,
            moonHourAngleHours: moonHA, latitude: observer.latitude
        )

        return SkyState(
            sunAltitude: sunHor.altitude,
            sunRising: sunAlt2 > sunHor.altitude,
            sunHourAngle: signedHours(sunHA),
            moonHourAngle: signedHours(moonHA),
            moonAltitude: moonHor.altitude,
            moonIllumination: illum.phase_fraction,
            moonPhaseAngle: phase,
            moonBrightLimbZenithAngle: tilt
        )
    }

    /// Hour angle from 0..<24 to -12..<12.
    static func signedHours(_ h: Double) -> Double {
        let wrapped = h.truncatingRemainder(dividingBy: 24)
        return wrapped >= 12 ? wrapped - 24 : wrapped
    }

    /// χ − q: bright-limb position angle minus parallactic angle (Meeus ch. 14 and 48).
    static func brightLimbZenithAngle(
        sunRA: Double, sunDec: Double,
        moonRA: Double, moonDec: Double,
        moonHourAngleHours: Double, latitude: Double
    ) -> Double {
        let rad = Double.pi / 180
        let a0 = sunRA * 15 * rad, d0 = sunDec * rad
        let a = moonRA * 15 * rad, d = moonDec * rad
        let chi = atan2(
            cos(d0) * sin(a0 - a),
            sin(d0) * cos(d) - cos(d0) * sin(d) * cos(a0 - a)
        )
        let h = moonHourAngleHours * 15 * rad, phi = latitude * rad
        let q = atan2(sin(h), tan(phi) * cos(d) - sin(d) * cos(h))
        return (chi - q) / rad
    }

    // MARK: Per-day

    /// Searches events in the 24 hours starting at `startOfDay`.
    public static func day(startingAt startOfDay: Date, observer: Observer) -> DayEphemeris {
        let t0 = astroTime(startOfDay)
        let obs = Astronomy_MakeObserver(observer.latitude, observer.longitude, 0)

        func find(_ r: astro_search_result_t) -> Date? {
            r.status == ASTRO_SUCCESS ? date(r.time) : nil
        }
        return DayEphemeris(
            sunrise: find(Astronomy_SearchRiseSetEx(BODY_SUN, obs, DIRECTION_RISE, t0, 1, 0)),
            sunset: find(Astronomy_SearchRiseSetEx(BODY_SUN, obs, DIRECTION_SET, t0, 1, 0)),
            civilDawn: find(Astronomy_SearchAltitude(BODY_SUN, obs, DIRECTION_RISE, t0, 1, -6)),
            civilDusk: find(Astronomy_SearchAltitude(BODY_SUN, obs, DIRECTION_SET, t0, 1, -6)),
            moonrise: find(Astronomy_SearchRiseSetEx(BODY_MOON, obs, DIRECTION_RISE, t0, 1, 0)),
            moonset: find(Astronomy_SearchRiseSetEx(BODY_MOON, obs, DIRECTION_SET, t0, 1, 0))
        )
    }

    // MARK: Calendar support

    /// Next instant the Sun's apparent ecliptic longitude reaches `degrees`, within `limitDays`.
    static func nextSunLongitude(_ degrees: Double, after date: Date, limitDays: Double = 400) -> Date? {
        let r = Astronomy_SearchSunLongitude(degrees, astroTime(date), limitDays)
        return r.status == ASTRO_SUCCESS ? self.date(r.time) : nil
    }

    /// Next new moon at or after `date`.
    static func nextNewMoon(after date: Date) -> Date? {
        let r = Astronomy_SearchMoonPhase(0, astroTime(date), 40)
        return r.status == ASTRO_SUCCESS ? self.date(r.time) : nil
    }

    /// Apparent solar ecliptic longitude in degrees at `date`.
    public static func sunLongitude(at date: Date) -> Double {
        Astronomy_SunPosition(astroTime(date)).elon
    }
}
