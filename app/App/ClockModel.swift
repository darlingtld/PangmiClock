import ClockCore
import Combine
import DialKit
import Foundation
import SwiftUI
import WidgetKit

/// App state: place, weather, settings, and the Time-Scrubbing offset.
@MainActor
final class ClockModel: ObservableObject {
    let places = PlaceStore()
    let shared = SharedStore.shared()
    let pass: PassStore
    let watchSync = WatchSyncBridge()
    private let weather: WeatherService
    private var cancellables: Set<AnyCancellable> = []

    @Published private(set) var snapshot: WeatherSnapshot?
    /// Recorded weather for the past year, read past the forecast window when scrubbing.
    @Published private(set) var archive: WeatherSnapshot?
    /// Hourly Air Quality (`0.1°`, decoupled TTL/backoff; spec §7.2).
    @Published private(set) var airQuality: AirQualitySnapshot?
    /// On-demand 14-day historical Air Quality window during Almanac Scrub (`>= 2022-08-04`).
    @Published private(set) var scrubAirQuality: AirQualitySnapshot?
    @Published var settings = SharedPlaces.settings() {
        didSet {
            SharedPlaces.setSettings(settings)
            let affectsWidgets = settings.language != oldValue.language
                || settings.alwaysDark != oldValue.alwaysDark
                || settings.strictBeijingTime != oldValue.strictBeijingTime
                || settings.handStyle != oldValue.handStyle
                || settings.handForm != oldValue.handForm
                || settings.handRotationCadence != oldValue.handRotationCadence
            if affectsWidgets {
                WidgetCenter.shared.reloadAllTimelines()
            }
            if settings.language != oldValue.language {
                let lang = settings.language
                Task { await self.places.refreshLabelForLanguage(lang) }
            }
            syncToWatch(wakeComplications: false)
        }
    }

    /// True while Keep Screen On is Always and the iPad is on battery: the clock drops to a 1 Hz tick.
    @Published var batteryThrottle = false

    /// Preview offset in seconds while scrubbing; 0 = live.
    @Published private(set) var scrubOffset: TimeInterval = 0
    private var lastScrubTouch = Date.distantPast
    static let scrubRange: ClosedRange<TimeInterval> = -24 * 3600 ... 72 * 3600

    /// Deterministic cast seed minted on cold launch, >30s background return, or manual re-roll (spec §2.4).
    @Published private(set) var castSeed: UInt64 = UInt64.random(in: 1...UInt64.max)
    @Published private(set) var castAnchorMinute: Int = Int(floor(Date().timeIntervalSince1970 / 60))
    private(set) var castExcludedFirst: SecondHandActor?
    private var backgroundedAt: Date?
    private var manualRelayState: (from: SecondHandActor, to: SecondHandActor, startedAt: Date)?
    /// Incremented on every accepted live re-roll to drive `.selection` haptic feedback.
    @Published private(set) var rerollCount = 0
    private var keeperTapState: (vignette: KeeperVignette, startedAt: Date)?
    /// Incremented on every accepted direct Keeper tap to drive `.impact(.light)` haptic feedback.
    @Published private(set) var keeperTapCount = 0
    private var minuteTapState: (mover: MinuteHandMover, startedAt: Date)?
    /// Incremented on every accepted live Minute-Hand tip tap to drive `.impact(.light)` haptic feedback.
    @Published private(set) var minuteTapCount = 0
    private var residentOverride: HourHandResident?
    /// Incremented on manual Hour-Hand Resident swap (long-press Carriage or `k`) to drive `.impact(.medium)`.
    @Published private(set) var residentSwapCount = 0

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
        places.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
        pass.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
        watchSync.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &cancellables)
        #if DEBUG
        if let lang = args.string(forKey: "debugLanguage").flatMap(DialLanguage.init(rawValue:)) { settings.language = lang }
        if let style = args.string(forKey: "debugHandStyle").flatMap(HandStyleMode.init(rawValue:)) { settings.handStyle = style }
        if let form = args.string(forKey: "debugHandForm").flatMap(HandForm.init(rawValue:)) { settings.handForm = form }
        if let cadence = args.string(forKey: "debugHandCadence").flatMap(HandRotationCadence.init(rawValue:)) {
            settings.handRotationCadence = cadence
        }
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
    func refreshWeather(force: Bool = false, isTravelMove: Bool = false) async {
        guard places.hasRealPlace else { snapshot = nil; archive = nil; airQuality = nil; scrubAirQuality = nil; return }
        let place = places.active
        let reduced = place.isReducedAccuracy == true
        let travelCooldown = (place.id == nil && isTravelMove && !force) ? WeatherService.travelFetchCooldown : 0
        snapshot = await weather.snapshot(latitude: place.latitude, longitude: place.longitude,
                                          maxAge: force ? 300 : 1800,
                                          reducedAccuracy: reduced,
                                          travelCooldown: travelCooldown)
        airQuality = await weather.airQuality(latitude: place.latitude, longitude: place.longitude,
                                              maxAge: force ? 600 : WeatherService.airQualityMaxAge)
        WidgetCenter.shared.reloadAllTimelines()
        syncToWatch(wakeComplications: snapshot != nil)
        shared.pruneCache(keeping: Set(places.all.map(\.locationKey)))
        archive = await weather.archive(latitude: place.latitude, longitude: place.longitude,
                                        reducedAccuracy: reduced)
    }

    /// Pushes current settings, cities, Pass hint, quota, and trimmed snapshots to a paired Apple Watch (spec §8a.3).
    func syncToWatch(wakeComplications: Bool = false) {
        watchSync.push(store: shared, settings: settings, places: places,
                       passActive: pass.isActive, latestSnapshot: snapshot,
                       latestAirQuality: airQuality,
                       wakeComplications: wakeComplications)
    }

    /// Re-checks GPS location before refreshing weather (launch, foreground return, desk tick, manual tap).
    func refreshLocationAndWeather(force: Bool = false, isTravelMove: Bool = false) async {
        await places.refreshLocation(language: settings.language, force: force)
        await refreshWeather(force: force, isTravelMove: isTravelMove)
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
        let target = displayDate(now: Date())
        if places.hasRealPlace, pass.isActive, airQuality?.hour(at: target) == nil {
            let place = places.active
            Task {
                let fetched = await weather.airQualityForScrub(latitude: place.latitude,
                                                               longitude: place.longitude,
                                                               date: target)
                if let fetched { scrubAirQuality = fetched }
            }
        }
    }

    func returnToLive() {
        scrubOffset = 0
        scrubAirQuality = nil
    }

    /// Springs back after 15 s without scrub input.
    func expireScrubIfIdle(now: Date) {
        if isPreview && now.timeIntervalSince(lastScrubTouch) > 15 { returnToLive() }
    }

    // MARK: Second-Hand Actor Lifecycle & Live Re-Roll (spec §2.4, §6.5)

    /// Tracks background duration and mints a fresh cast seed when returning after >30 s.
    func handleScenePhase(_ phase: ScenePhase, now: Date = Date()) {
        switch phase {
        case .background:
            if backgroundedAt == nil { backgroundedAt = now }
        case .active:
            let away = backgroundedAt.map { now.timeIntervalSince($0) } ?? 0
            let awayLong = away > 30
            if awayLong {
                let probe = frame(now: now, ambientPhase: 0, beat: 60, motion: .live)
                castExcludedFirst = SecondHandCast.resolve(for: probe)?.actor ?? castExcludedFirst
                castSeed = UInt64.random(in: 1...UInt64.max)
                castAnchorMinute = Int(floor(displayDate(now: now).timeIntervalSince1970 / 60))
                manualRelayState = nil
                keeperTapState = nil
                minuteTapState = nil
                if away > 300 { residentOverride = nil }
            }
            if backgroundedAt != nil {
                Task { await self.refreshLocationAndWeather(force: awayLong, isTravelMove: true) }
            }
            backgroundedAt = nil
        default:
            break
        }
    }

    /// Invites the next Second-Hand Actor via a 3-second relay (3 s debounce cooldown).
    func rerollSecondHandActor(now: Date, ambientPhase: Double, beat: Double, motion: DialMotion) {
        guard !isPreview, settings.companionsEnabled, motion == .live else { return }
        if let active = manualRelayState, now.timeIntervalSince(active.startedAt) < 3 { return }
        let currentFrame = frame(now: now, ambientPhase: ambientPhase, beat: beat, motion: motion)
        guard let current = SecondHandCast.resolve(for: currentFrame)?.actor else { return }

        castExcludedFirst = current
        castSeed = UInt64.random(in: 1...UInt64.max)
        castAnchorMinute = Int(floor(displayDate(now: now).timeIntervalSince1970 / 60))
        manualRelayState = nil

        let nextFrame = frame(now: now, ambientPhase: ambientPhase, beat: beat, motion: motion)
        let next = SecondHandCast.resolve(for: nextFrame)?.actor ?? SecondHandCast.nextManualActor(
            from: current, seed: castSeed, step: rerollCount + 1, frame: nextFrame)
        manualRelayState = (from: current, to: next, startedAt: now)
        rerollCount += 1
    }

    private func activeManualRelay(at now: Date) -> SecondHandRelay? {
        guard let r = manualRelayState else { return nil }
        let elapsed = now.timeIntervalSince(r.startedAt)
        guard elapsed >= 0, elapsed < SecondHandCast.relayDuration else { return nil }
        return SecondHandRelay(from: r.from, to: r.to, progress: elapsed / SecondHandCast.relayDuration)
    }

    /// Directly pokes the Temperature Keeper while live: 0.8 s delighted hop + fresh vignette (1.5 s cooldown).
    func pokeKeeper(now: Date, ambientPhase: Double, beat: Double, motion: DialMotion) {
        guard !isPreview, settings.companionsEnabled, motion == .live else { return }
        if let active = keeperTapState, now.timeIntervalSince(active.startedAt) < 1.5 { return }
        let probe = frame(now: now, ambientPhase: ambientPhase, beat: beat, motion: motion)
        let current = KeeperDirector.activeVignette(for: probe)
        let next = KeeperDirector.nextTapVignette(excluding: current, seed: castSeed,
                                                  step: keeperTapCount + 1, frame: probe)
        keeperTapState = (vignette: next, startedAt: now)
        keeperTapCount += 1
    }

    private func activeKeeperTap(at now: Date) -> KeeperTapEvent? {
        guard let tap = keeperTapState else { return nil }
        let elapsed = now.timeIntervalSince(tap.startedAt)
        guard elapsed >= 0, elapsed < KeeperTapEvent.vignetteDuration else { return nil }
        let bounce = elapsed < KeeperTapEvent.bounceDuration ? elapsed / KeeperTapEvent.bounceDuration : 0
        return KeeperTapEvent(vignette: tap.vignette, bounce: bounce, elapsed: elapsed)
    }

    /// Summons a fresh Minute-Hand Mover preview onto the live Minute Hand tip (2.0 s cooldown).
    func pokeMinuteMover(now: Date, ambientPhase: Double, beat: Double, motion: DialMotion) {
        guard !isPreview, settings.companionsEnabled, motion == .live else { return }
        if let active = minuteTapState {
            let age = now.timeIntervalSince(active.startedAt)
            if age < 2.0 { return }
            if age >= MinuteMoverTapEvent.duration { minuteTapState = nil }
        }
        let probe = frame(now: now, ambientPhase: ambientPhase, beat: beat, motion: motion)
        let current = MinuteMoverDirector.resolve(for: probe)?.mover
        let next = MinuteMoverDirector.nextTapMover(excluding: current, seed: castSeed,
                                                    step: minuteTapCount + 1, frame: probe)
        minuteTapState = (mover: next, startedAt: now)
        minuteTapCount += 1
    }

    private func activeMinuteTap(at now: Date) -> MinuteMoverTapEvent? {
        guard let tap = minuteTapState else { return nil }
        let elapsed = now.timeIntervalSince(tap.startedAt)
        guard elapsed >= 0, elapsed < MinuteMoverTapEvent.duration else { return nil }
        return MinuteMoverTapEvent(mover: tap.mover, elapsed: elapsed)
    }

    /// Manually swaps to the next Hour-Hand Resident inside the Keeper Carriage (long-press or `k` key, spec §6.5).
    func swapHourHandResident(now: Date, ambientPhase: Double, beat: Double, motion: DialMotion) {
        guard !isPreview, settings.companionsEnabled, motion == .live else { return }
        let probe = frame(now: now, ambientPhase: ambientPhase, beat: beat, motion: motion)
        let current = HourHandResident.resolve(for: probe)
        residentOverride = current.next
        residentSwapCount += 1
        // Give the incoming resident a cheerful arrival bounce!
        let nextVig = KeeperDirector.nextTapVignette(excluding: nil, seed: castSeed,
                                                     step: keeperTapCount + residentSwapCount + 1, frame: probe)
        keeperTapState = (vignette: nextVig, startedAt: now)
    }

    // MARK: Frame

    func frame(now: Date, ambientPhase: Double, beat: Double, motion: DialMotion) -> DialFrame {
        let place = places.active
        let displayed = displayDate(now: now)
        let activeAQ: AirQualitySnapshot?
        if pass.isActive {
            if isPreview, let scrubAQ = scrubAirQuality, scrubAQ.hour(at: displayed) != nil {
                activeAQ = scrubAQ
            } else {
                activeAQ = airQuality
            }
        } else {
            activeAQ = nil
        }
        return DialFrame.make(
            at: displayed, now: now, observer: place.observer, timeZone: place.timeZone,
            snapshot: pass.isActive ? snapshot : nil, archive: pass.isActive ? archive : nil,
            airQuality: activeAQ,
            language: settings.language, surface: .app,
            alwaysDark: settings.alwaysDark, strictBeijingTime: settings.strictBeijingTime,
            ambientPhase: ambientPhase, isPreview: isPreview, beat: beat,
            handStyle: settings.handStyle, handForm: settings.handForm,
            handRotationCadence: settings.handRotationCadence, motion: motion,
            castSeed: castSeed, castAnchorMinute: castAnchorMinute,
            castExcludedFirst: castExcludedFirst,
            companionsEnabled: settings.companionsEnabled,
            manualRelay: activeManualRelay(at: now),
            keeperTap: activeKeeperTap(at: now),
            minuteTap: activeMinuteTap(at: now),
            residentOverride: residentOverride,
            bezelRotation: (scrubOffset / (12 * 3600)) * 360,
            scrubPulse: max(0, 1 - now.timeIntervalSince(lastScrubTouch) / 0.65)
        )
    }

}
