import ClockCore
import DialKit
import Foundation
import WidgetKit

/// App state: place, weather, settings, and the Time-Scrubbing offset.
@MainActor
@Observable
final class ClockModel {
    let places = PlaceStore()
    let shared = SharedStore.shared()
    let pass: PassStore
    private let weather: WeatherService

    private(set) var snapshot: WeatherSnapshot?
    /// Recorded weather for the past year, read past the forecast window when scrubbing.
    private(set) var archive: WeatherSnapshot?
    var settings = SharedPlaces.settings() {
        didSet {
            SharedPlaces.setSettings(settings)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    /// True while Keep Screen On is Always and the iPad is on battery: the clock drops to a 1 Hz tick.
    var batteryThrottle = false

    /// Preview offset in seconds while scrubbing; 0 = live.
    private(set) var scrubOffset: TimeInterval = 0
    private var lastScrubTouch = Date.distantPast
    static let scrubRange: ClosedRange<TimeInterval> = -24 * 3600 ... 72 * 3600

    init() {
        #if DEBUG
        // -debugLanguage zh-Hans sets the dial language.
        let args = UserDefaults.standard
        #endif
        if PassStore.granted { shared.hasObservatoryPass = true }
        pass = PassStore(store: shared)
        weather = WeatherService(store: shared,
                                 provider: OpenMeteoProvider(apiKey: Bundle.main.object(forInfoDictionaryKey: "OpenMeteoAPIKey")
                                     .flatMap { $0 as? String }.flatMap { $0.isEmpty ? nil : $0 }))
        #if DEBUG
        if let lang = args.string(forKey: "debugLanguage").flatMap(DialLanguage.init(rawValue:)) { settings.language = lang }
        if let style = args.string(forKey: "debugHandStyle").flatMap(HandStyle.init(rawValue:)) { settings.handStyle = style }
        // -debugClock 06:30 shows that local time; the clock keeps running from there.
        if let hm = args.string(forKey: "debugClock")?.split(separator: ":").compactMap({ Int($0) }), hm.count == 2 {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = places.active.timeZone
            let now = Date()
            var c = cal.dateComponents([.year, .month, .day], from: now)
            c.hour = hm[0]; c.minute = hm[1]
            if let target = cal.date(from: c) { debugOffset = target.timeIntervalSince(now) }
        }
        // -debugScrubDays 200 opens the Almanac Scrub that many days ahead and holds it there.
        if let days = args.object(forKey: "debugScrubDays").flatMap({ Int("\($0)") }) {
            almanacStep(days: days)
            lastScrubTouch = .distantFuture
        }
        #endif
    }

    var isPreview: Bool { scrubOffset != 0 }

    /// DEBUG only: fixed shift applied to the live clock by `-debugClock`.
    private var debugOffset: TimeInterval = 0

    func displayDate(now: Date) -> Date { now.addingTimeInterval(debugOffset + scrubOffset) }

    // MARK: Weather

    /// Foreground refresh, at most every 30 minutes (spec §7.5).
    func refreshWeather(force: Bool = false) async {
        guard places.hasRealPlace else { snapshot = nil; archive = nil; return }
        let place = places.active
        snapshot = await weather.snapshot(latitude: place.latitude, longitude: place.longitude,
                                          maxAge: force ? 300 : 1800)
        WidgetCenter.shared.reloadAllTimelines()
        archive = await weather.archive(latitude: place.latitude, longitude: place.longitude)
    }

    // MARK: Time-Scrubbing (spec §6.2)

    /// Adds a scrub delta in seconds, clamped to the hourly weather window.
    func scrub(by seconds: TimeInterval) {
        scrubOffset = min(max(scrubOffset + seconds, Self.scrubRange.lowerBound), Self.scrubRange.upperBound)
        lastScrubTouch = Date()
    }

    /// Day-step Almanac Scrub, up to ±1 year.
    func almanacStep(days: Int) {
        scrubOffset = min(max(scrubOffset + Double(days) * 86_400, -366 * 86_400), 366 * 86_400)
        lastScrubTouch = Date()
    }

    func returnToLive() {
        scrubOffset = 0
    }

    /// Springs back after 15 s without scrub input.
    func expireScrubIfIdle(now: Date) {
        if isPreview && now.timeIntervalSince(lastScrubTouch) > 15 { returnToLive() }
    }

    // MARK: Frame

    func frame(now: Date, ambientPhase: Double, beat: Double, motion: DialMotion) -> DialFrame {
        let place = places.active
        return DialFrame.make(
            at: displayDate(now: now), now: now, observer: place.observer, timeZone: place.timeZone,
            snapshot: pass.isActive ? snapshot : nil, archive: pass.isActive ? archive : nil,
            language: settings.language, surface: .app,
            alwaysDark: settings.alwaysDark, strictBeijingTime: settings.strictBeijingTime,
            ambientPhase: ambientPhase, isPreview: isPreview, beat: beat,
            handStyle: settings.handStyle, motion: motion
        )
    }

}
