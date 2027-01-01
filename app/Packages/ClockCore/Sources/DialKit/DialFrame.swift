import ClockCore
import Foundation

/// Which surface is drawing the dial (spec §8).
public enum DialSurface: Sendable, Equatable {
    /// Full-screen app: second hand, animated ambient weather.
    case app
    /// Large / Extra-Large widgets: full Keeper and printing, static faint weather texture.
    case widgetFull
    /// Small / Medium / StandBy: simplified Keeper, no printing, no texture.
    case widgetCompact
    /// Apple Watch full-screen Watch Dial (40mm–49mm): full radius, 2-line printing, 1.35× Keeper, lightweight weather (spec §8a.1).
    case watch
}

/// How the widget host renders color (spec §8 rendering modes).
public enum DialInk: Sendable, Equatable {
    case fullColor
    /// StandBy Night Mode, Always-On, Tinted / Liquid Glass: single-tone silhouettes.
    case monochrome
}

/// How much the dial's characters move.
public enum DialMotion: Sendable, Equatable {
    /// Full-screen app: the mouse runs, the wind blows, the minute hand jumps with a bounce, the Keeper steps.
    case live
    /// Reduce Motion: hands keep time, nobody moves.
    case still
    /// Widgets: each timeline entry shows the Keeper in a different moment; nothing animates within it.
    case snapshot
}

/// Everything needed to draw one frame. A plain value so app and widget build it the same way.
public struct DialFrame: Sendable {
    public var date: Date
    public var timeZone: TimeZone
    public var sky: SkyState
    public var weather: WeatherFace
    public var printing: DialPrinting?
    /// Seconds for the sweep hand, already quantized to the beat.
    public var seconds: Double
    public var surface: DialSurface
    public var ink: DialInk
    public var alwaysDark: Bool
    /// Ambient weather animation clock in seconds; constant when Reduce Motion is on.
    public var ambientPhase: Double
    /// Preview offset while Time-Scrubbing; hides the second hand.
    public var isPreview: Bool
    public var handStyle: HandStyle
    /// Hand Form setting; `.classic` draws `handStyle` hands.
    public var handForm: HandForm
    /// Rotation cadence used when `handForm == .ambient` or `HandStyleMode.auto` is active.
    public var handRotationCadence: HandRotationCadence
    public var motion: DialMotion
    /// Deterministic seed minted on cold launch / >30s background return (spec §2.4).
    public var castSeed: UInt64
    /// Epoch minute when `castSeed` was minted; nil anchors at the start of the UTC day.
    public var castAnchorMinute: Int?
    /// Previous actor remembered across wake refreshes so consecutive looks never immediately repeat.
    public var castExcludedFirst: SecondHandActor?
    /// Settings toggle (`Dial Companions`, default on); hides actors, cameos, and minute-hand visitors when off.
    public var companionsEnabled: Bool
    /// Active 3-second relay triggered by live double-tap or iPad `R` shortcut.
    public var manualRelay: SecondHandRelay?
    /// Active direct-tap reaction and vignette advance on the Temperature Keeper (spec §6.5).
    public var keeperTap: KeeperTapEvent?
    /// Active live preview visit summoned by tapping the Minute Hand outer shaft or pressing `m` (spec §6.5).
    public var minuteTap: MinuteMoverTapEvent?
    /// Manual Hour-Hand Resident override triggered by long-pressing the Carriage or pressing `k` (spec §6.5).
    public var residentOverride: HourHandResident?
    /// Astrolabe bezel rotation in degrees driven by Time-Scrubbing drag (1 revolution = 12 hours).
    public var bezelRotation: Double
    /// 0...1 transient glow pulse while actively scrubbing the Rehaut bezel.
    public var scrubPulse: Double
    /// Controls second-hand rendering on `.watch`: true wrist-up or opportunistic LTPO3 `.seconds`; false in Always-On `.minutes`.
    public var showWatchSecondHand: Bool

    public init(date: Date, timeZone: TimeZone, sky: SkyState, weather: WeatherFace, printing: DialPrinting?,
                seconds: Double, surface: DialSurface, ink: DialInk = .fullColor, alwaysDark: Bool = false,
                ambientPhase: Double = 0, isPreview: Bool = false, handStyle: HandStyle = .observatory,
                handForm: HandForm = .classic, handRotationCadence: HandRotationCadence = .hourly,
                motion: DialMotion = .snapshot, castSeed: UInt64 = 0, castAnchorMinute: Int? = nil,
                castExcludedFirst: SecondHandActor? = nil, companionsEnabled: Bool = true,
                manualRelay: SecondHandRelay? = nil, keeperTap: KeeperTapEvent? = nil,
                minuteTap: MinuteMoverTapEvent? = nil, residentOverride: HourHandResident? = nil,
                bezelRotation: Double = 0, scrubPulse: Double = 0, showWatchSecondHand: Bool = true) {
        self.date = date
        self.timeZone = timeZone
        self.sky = sky
        self.weather = weather
        self.printing = printing
        self.seconds = seconds
        self.surface = surface
        self.ink = ink
        self.alwaysDark = alwaysDark
        self.ambientPhase = ambientPhase
        self.isPreview = isPreview
        self.handStyle = handStyle
        self.handForm = handForm
        self.handRotationCadence = handRotationCadence
        self.motion = motion
        self.castSeed = castSeed
        self.castAnchorMinute = castAnchorMinute
        self.castExcludedFirst = castExcludedFirst
        self.companionsEnabled = companionsEnabled
        self.manualRelay = manualRelay
        self.keeperTap = keeperTap
        self.minuteTap = minuteTap
        self.residentOverride = residentOverride
        self.bezelRotation = bezelRotation
        self.scrubPulse = min(1, max(0, scrubPulse))
        self.showWatchSecondHand = showWatchSecondHand
    }

    /// Builds a frame from raw inputs; the one place sky, weather, and calendar meet.
    ///
    /// `now` is the real time, for judging forecast age while scrubbing; nil means `date` (widgets).
    /// `archive` supplies recorded weather past the forecast window.
    public static func make(at date: Date, now: Date? = nil, observer: Observer, timeZone: TimeZone,
                            snapshot: WeatherSnapshot?, archive: WeatherSnapshot? = nil,
                            airQuality: AirQualitySnapshot? = nil,
                            language: DialLanguage, surface: DialSurface, ink: DialInk = .fullColor,
                            alwaysDark: Bool = false, strictBeijingTime: Bool = false,
                            ambientPhase: Double = 0, isPreview: Bool = false, beat: Double = 8,
                            handStyle: HandStyleMode = .auto, handForm: HandForm = .ambient,
                            handRotationCadence: HandRotationCadence = .hourly,
                            motion: DialMotion = .snapshot,
                            castSeed: UInt64 = 0, castAnchorMinute: Int? = nil,
                            castExcludedFirst: SecondHandActor? = nil, companionsEnabled: Bool = true,
                            manualRelay: SecondHandRelay? = nil, keeperTap: KeeperTapEvent? = nil,
                            minuteTap: MinuteMoverTapEvent? = nil, residentOverride: HourHandResident? = nil,
                            bezelRotation: Double = 0, scrubPulse: Double = 0,
                            showWatchSecondHand: Bool = true) -> DialFrame {
        let rawSeconds = Double(Calendar.current.component(.second, from: date))
            + date.timeIntervalSince1970.truncatingRemainder(dividingBy: 1)
        let resolvedStyle: HandStyle = switch handStyle {
        case .auto: HandStyleDirector.style(at: date, timeZone: timeZone, cadence: handRotationCadence)
        case .fixed(let s): s
        }
        let sky = EphemerisEngine.sky(at: date, observer: observer)
        return DialFrame(
            date: date,
            timeZone: timeZone,
            sky: sky,
            weather: WeatherFace(snapshot: snapshot, archive: archive, airQuality: airQuality,
                                 at: date, now: now ?? date, isDaylight: sky.sunAltitude > -0.833),
            printing: DialPrinting.make(for: date, timeZone: timeZone, language: language,
                                        strictBeijingTime: strictBeijingTime),
            seconds: (rawSeconds * beat).rounded(.down) / beat,
            surface: surface,
            ink: ink,
            alwaysDark: alwaysDark,
            ambientPhase: ambientPhase,
            isPreview: isPreview,
            handStyle: resolvedStyle,
            handForm: handForm,
            handRotationCadence: handRotationCadence,
            motion: motion,
            castSeed: castSeed,
            castAnchorMinute: castAnchorMinute,
            castExcludedFirst: castExcludedFirst,
            companionsEnabled: companionsEnabled,
            manualRelay: manualRelay,
            keeperTap: keeperTap,
            minuteTap: minuteTap,
            residentOverride: residentOverride,
            bezelRotation: bezelRotation,
            scrubPulse: scrubPulse,
            showWatchSecondHand: showWatchSecondHand
        )
    }

    /// Where the hands point, in degrees clockwise from 12.
    ///
    /// The minute hand jumps once a minute, like a station clock: the mouse (or the wind) has pushed the
    /// second hand a full lap, and the minute hand is knocked forward with a small bounce. The hour hand
    /// moves with it, walked along by the Keeper.
    struct HandAngles {
        var hour: Double
        var minute: Double
        /// 0..<1 while the minute hand is settling after its jump; nil once it has landed.
        var settle: Double?
        /// The whole minute being shown, used to alternate the Keeper's stepping foot.
        var minuteNumber: Int
    }

    /// Seconds the minute hand takes to settle after it jumps.
    static let settleDuration = 0.9

    private static let calendarCache = LockedBox<[String: Calendar]>([:])

    private static func gregorianCalendar(for timeZone: TimeZone) -> Calendar {
        let id = timeZone.identifier
        if let cached = calendarCache.withLock({ $0[id] }) { return cached }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let built = cal
        calendarCache.withLock { cache in
            if cache.count >= 32 { cache.removeAll(keepingCapacity: true) }
            cache[id] = built
        }
        return built
    }

    /// - Parameter settled: ignore the bounce (used to place the date, which shouldn't jump with it).
    func handAngles(settled: Bool = false) -> HandAngles {
        let cal = Self.gregorianCalendar(for: timeZone)
        let c = cal.dateComponents([.hour, .minute], from: date)
        let hour = Double((c.hour ?? 0) % 12), minute = Double(c.minute ?? 0)
        // Every time-zone offset in use is a whole number of minutes, so UTC seconds are local seconds.
        let intoMinute = date.timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
        let animating = !settled && motion == .live && !isPreview && intoMinute < Self.settleDuration
        // Damped spring from the previous minute to this one: overshoots about 28% and settles in 0.9 s.
        let f = animating ? 1 - exp(-intoMinute * 8) * cos(intoMinute * 20) : 1
        let value = minute - 1 + f
        // Playful non-time-advancing micro-nudge when a tapped Minute-Hand Mover impacts the tip.
        var tapNudge = 0.0
        if !settled, motion == .live, !isPreview, let tap = minuteTap,
           tap.elapsed >= MinuteMoverTapEvent.impactTime,
           tap.elapsed < MinuteMoverTapEvent.impactTime + 0.8 {
            let dt = tap.elapsed - MinuteMoverTapEvent.impactTime
            tapNudge = 1.35 * exp(-dt * 7.0) * sin(dt * 22.0)
        }
        return HandAngles(hour: (hour + value / 60) * 30, minute: value * 6 + tapNudge,
                          settle: animating ? intoMinute / Self.settleDuration : nil, minuteNumber: c.minute!)
    }

    /// Hour and minute as fractional values in `timeZone`.
    var clock: (hour: Double, minute: Double) {
        let cal = Self.gregorianCalendar(for: timeZone)
        let c = cal.dateComponents([.hour, .minute, .second], from: date)
        let minute = Double(c.minute ?? 0) + Double(c.second ?? 0) / 60
        return (Double(c.hour ?? 0).truncatingRemainder(dividingBy: 12) + minute / 60, minute)
    }
}
