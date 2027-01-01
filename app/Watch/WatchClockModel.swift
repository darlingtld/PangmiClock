import ClockCore
import CoreLocation
import DialKit
import Foundation
import SwiftUI
import WidgetKit

/// Crown Time-Scrubbing mode on Apple Watch (spec §8a.1).
enum WatchScrubMode: String, Sendable {
    /// 1-hour forecast detents bounded by the active cached snapshot (+36h WC-synced, up to +72h direct).
    case forecast
    /// 1-day offline astronomy and Gregorian/Chinese lunisolar Almanac detents (±365 days).
    case almanac
}

/// Watch Dial application model: merges iPhone-authoritative settings/cities with Watch-local overrides,
/// handles standalone Watch GPS + dynamic sub-cap Open-Meteo fallback, and drives Digital Crown scrubbing.
@MainActor
@Observable
final class WatchClockModel {
    let shared = SharedStore.shared()
    let pass: WatchPassStore
    let sync = WatchSyncReceiver.shared

    private let weather: WeatherService
    private let locationFetcher = LocationFetcher()
    private let authManager = CLLocationManager()

    private(set) var settings: SharedPlaces.Settings
    private(set) var savedPlaces: [SharedPlaces.Place]
    private(set) var currentLocation: SharedPlaces.Place?
    private(set) var snapshot: WeatherSnapshot?
    private(set) var airQuality: AirQualitySnapshot?

    /// Watch-local presentation overrides that never overwrite iPhone/iPad settings (spec §8a.3).
    var overrides: SharedPlaces.WatchOverrides {
        didSet {
            SharedPlaces.setWatchOverrides(overrides)
            loadCachedSnapshot()
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    var scrubMode: WatchScrubMode = .forecast {
        didSet {
            if scrubMode != oldValue {
                crownDetent = 0
            }
        }
    }
    var crownDetent: Double = 0
    var isCrownActive = false
    var showingSettings = false

    private var keeperTapState: (vignette: KeeperVignette, startedAt: Date)?
    private let castSeed: UInt64 = UInt64.random(in: 1...UInt64.max)
    private(set) var pokeCount = 0

    /// Fallback observer (Cupertino) used only before any GPS fix or synced saved city exists.
    private static let fallbackPlace = SharedPlaces.Place(
        id: "fallback",
        name: "",
        latitude: 37.3318,
        longitude: -122.0312,
        timeZoneID: TimeZone.current.identifier
    )

    init() {
        pass = WatchPassStore(store: shared)
        settings = SharedPlaces.settings()
        savedPlaces = SharedPlaces.saved()
        currentLocation = SharedPlaces.currentLocation()
        overrides = SharedPlaces.watchOverrides()
        let apiKey = (Bundle.main.object(forInfoDictionaryKey: "OpenMeteoAPIKey") as? String)
            .flatMap { $0.isEmpty ? nil : $0 }
        weather = WeatherService(store: shared, provider: OpenMeteoProvider(apiKey: apiKey))

        sync.onEnvelopeApplied = { [weak self] envelope in
            self?.handleEnvelope(envelope)
        }
        loadCachedSnapshot()
    }

    // MARK: Active place & settings

    var language: DialLanguage { settings.language }

    var activePlace: SharedPlaces.Place {
        let targetID = overrides.hasCustomPlaceSelection ? overrides.selectedPlaceID : SharedPlaces.selectedID()
        if let id = targetID, let match = savedPlaces.first(where: { $0.id == id }) {
            return match
        }
        if let current = currentLocation {
            return current
        }
        if let first = savedPlaces.first {
            return first
        }
        return Self.fallbackPlace
    }

    var activePlaceID: String? {
        overrides.hasCustomPlaceSelection ? overrides.selectedPlaceID : SharedPlaces.selectedID()
    }

    var activeTimeZone: TimeZone {
        TimeZone(identifier: activePlace.timeZoneID) ?? .current
    }

    var isPreview: Bool { Int(crownDetent.rounded()) != 0 }

    /// Forecast scrub bounds match the active snapshot (+36h WC-synced, up to +72h direct fetch);
    /// Almanac scrub spans ±365 days offline.
    var crownRange: ClosedRange<Double> {
        switch scrubMode {
        case .forecast:
            guard pass.isActive, let snap = snapshot, let last = snap.hours.last else { return 0...0 }
            let ahead = max(0, min(72, Int(floor(last.time.timeIntervalSinceNow / 3600))))
            let back = snap.hours.first.map { max(-24, min(0, Int(ceil($0.time.timeIntervalSinceNow / 3600)))) } ?? 0
            return Double(back)...Double(max(ahead, 1))
        case .almanac:
            return -365...365
        }
    }

    var scrubOffsetSeconds: TimeInterval {
        let steps = Int(crownDetent.rounded())
        guard steps != 0 else { return 0 }
        return switch scrubMode {
        case .forecast: Double(steps) * 3600
        case .almanac: Double(steps) * 86_400
        }
    }

    func displayDate(from now: Date) -> Date {
        now.addingTimeInterval(scrubOffsetSeconds)
    }

    // MARK: Actions

    func selectPlace(id: String?) {
        overrides.selectedPlaceID = id
        overrides.hasCustomPlaceSelection = true
    }

    func resetScrub() {
        crownDetent = 0
    }

    func toggleScrubMode() {
        scrubMode = (scrubMode == .forecast) ? .almanac : .forecast
    }

    func pokeKeeper(now: Date = Date()) {
        if let active = keeperTapState, now.timeIntervalSince(active.startedAt) < 1.5 { return }
        let probe = makeFrame(at: now, isLuminanceReduced: false, cadenceAllowsSeconds: true, reduceMotion: false)
        let current = KeeperDirector.activeVignette(for: probe)
        let next = KeeperDirector.nextTapVignette(excluding: current, seed: castSeed,
                                                  step: pokeCount + 1, frame: probe)
        keeperTapState = (next, now)
        pokeCount += 1
    }

    func handleDeepLink(_ url: URL) {
        guard url.scheme == "pangmiclock" else { return }
        if let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let city = comps.queryItems?.first(where: { $0.name == "city" })?.value {
            if city == "current" {
                selectPlace(id: nil)
            } else if savedPlaces.contains(where: { $0.id == city }) {
                selectPlace(id: city)
            }
        }
        resetScrub()
    }

    // MARK: Frame construction

    func makeFrame(at now: Date, isLuminanceReduced: Bool, cadenceAllowsSeconds: Bool,
                   reduceMotion: Bool) -> DialFrame {
        let display = displayDate(from: now)
        let place = activePlace
        let observer = Observer(latitude: place.latitude, longitude: place.longitude)
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        let ink: DialInk = isLuminanceReduced ? .monochrome : .fullColor
        let motion: DialMotion = (isLuminanceReduced || lowPower || reduceMotion) ? .still : .live
        let weatherSnapshot: WeatherSnapshot? = (pass.isActive && scrubMode != .almanac) ? snapshot : nil
        let weatherAQ: AirQualitySnapshot? = (pass.isActive && scrubMode != .almanac) ? airQuality : nil

        let tapEvent: KeeperTapEvent?
        if !isLuminanceReduced, let tap = keeperTapState {
            let elapsed = now.timeIntervalSince(tap.startedAt)
            if elapsed >= 0, elapsed < KeeperTapEvent.vignetteDuration {
                let bounce = elapsed < KeeperTapEvent.bounceDuration ? elapsed / KeeperTapEvent.bounceDuration : 0
                tapEvent = KeeperTapEvent(vignette: tap.vignette, bounce: bounce, elapsed: elapsed)
            } else {
                tapEvent = nil
            }
        } else {
            tapEvent = nil
        }

        let showSec = !isPreview && (!isLuminanceReduced || cadenceAllowsSeconds)
        return DialFrame.make(
            at: display,
            now: now,
            observer: observer,
            timeZone: activeTimeZone,
            snapshot: weatherSnapshot,
            archive: nil,
            airQuality: weatherAQ,
            language: settings.language,
            surface: .watch,
            ink: ink,
            alwaysDark: overrides.alwaysDark,
            strictBeijingTime: settings.strictBeijingTime,
            ambientPhase: motion == .live ? now.timeIntervalSinceReferenceDate : 0,
            isPreview: isPreview,
            beat: 1, // Clean 1 Hz stepped second hand on Apple Watch (spec §8a.1).
            handStyle: overrides.handStyle,
            handForm: overrides.handForm.watchResolved,
            handRotationCadence: settings.handRotationCadence,
            motion: motion,
            companionsEnabled: false,
            keeperTap: tapEvent,
            showWatchSecondHand: showSec
        )
    }

    // MARK: Sync, Watch GPS, and Standalone Weather Fallback

    private func handleEnvelope(_ envelope: WatchSyncEnvelope) {
        settings = SharedPlaces.settings()
        savedPlaces = SharedPlaces.saved()
        currentLocation = SharedPlaces.currentLocation()
        pass.applyCompanionHint(envelope.state.passActiveHint)
        loadCachedSnapshot()
    }

    func reloadFromAppGroup() {
        settings = SharedPlaces.settings()
        savedPlaces = SharedPlaces.saved()
        currentLocation = SharedPlaces.currentLocation()
        loadCachedSnapshot()
    }

    private func loadCachedSnapshot() {
        let place = activePlace
        guard place.id != "fallback" else { snapshot = nil; airQuality = nil; return }
        snapshot = shared.snapshot(for: place.locationKey)
        airQuality = shared.airQuality(for: AirQualityLocationKey(locationKey: place.locationKey))
    }

    /// Foreground/background refresh: resolves Watch GPS only when stale (> 15 min) or unpaired,
    /// and fetches Open-Meteo directly only when iPhone is unreachable or cache is > 90 min old (spec §8a.3).
    func refreshIfNeeded(isBackground: Bool = false) async {
        reloadFromAppGroup()
        await refreshWatchLocationIfStale(isBackground: isBackground)
        await refreshWeatherIfStale()
    }

    private func refreshWatchLocationIfStale(isBackground: Bool) async {
        if !isBackground, authManager.authorizationStatus == .notDetermined {
            authManager.requestWhenInUseAuthorization()
        }
        let now = Date()
        let currentAge = currentLocation?.updatedAt.map { now.timeIntervalSince($0) } ?? .infinity
        let needsFix = currentLocation == nil || (!sync.isReachable && currentAge > 15 * 60) || currentAge > 30 * 60
        guard needsFix else { return }

        guard let fix = await locationFetcher.fetch(timeout: isBackground ? 3.0 : 4.0, isWidget: false) else { return }
        let key = LocationKey(latitude: fix.latitude, longitude: fix.longitude, reducedAccuracy: fix.isReducedAccuracy)
        var name = SharedPlaces.cachedLabel(for: key, language: settings.language)?.name ?? ""
        var tzID = SharedPlaces.cachedLabel(for: key, language: settings.language)?.timeZoneID ?? TimeZone.current.identifier

        if name.isEmpty, let geo = await PlaceGeocoder.resolve(latitude: fix.latitude, longitude: fix.longitude,
                                                               language: settings.language, timeout: 3.0) {
            name = geo.name
            tzID = geo.timeZoneID ?? tzID
            SharedPlaces.cacheLabel(.init(name: name, timeZoneID: tzID, cachedAt: now), for: key, language: settings.language)
        }
        let candidate = SharedPlaces.Place(
            id: nil,
            name: name,
            latitude: fix.latitude,
            longitude: fix.longitude,
            timeZoneID: tzID,
            updatedAt: fix.timestamp,
            isReducedAccuracy: fix.isReducedAccuracy,
            nameLanguage: settings.language
        )
        currentLocation = SharedPlaces.saveCurrentLocation(candidate)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func refreshWeatherIfStale() async {
        guard pass.isActive else { snapshot = nil; airQuality = nil; return }
        let place = activePlace
        guard place.id != "fallback" else { return }
        let key = place.locationKey
        let cached = shared.snapshot(for: key)
        snapshot = cached
        airQuality = shared.airQuality(for: AirQualityLocationKey(locationKey: key))

        let cacheAge = cached.map { Date().timeIntervalSince($0.fetchedAt) } ?? .infinity
        // Paired watches wait up to 90 min for iPhone WC snapshots before claiming a Watch fallback call (spec §8a.3).
        let threshold: TimeInterval = sync.isReachable ? 90 * 60 : 60 * 60
        var updated = false
        if cacheAge >= threshold, let fresh = await weather.snapshot(
            latitude: place.latitude,
            longitude: place.longitude,
            maxAge: threshold,
            reducedAccuracy: place.isReducedAccuracy == true,
            travelCooldown: place.id == nil ? WeatherService.travelFetchCooldown : 0
        ) {
            snapshot = fresh
            updated = true
        }
        // Paired watches consume the synced 36 h AQ slice; unpaired watches may fetch at 360-min TTL (<= 2/day; spec §8a.3).
        if !sync.isReachable, let freshAQ = await weather.airQuality(
            latitude: place.latitude,
            longitude: place.longitude,
            maxAge: WeatherService.airQualityFallbackMaxAge,
            allowFetch: true,
            subCap: SharedStore.watchAirQualityDailySubCap
        ) {
            if freshAQ != airQuality { updated = true }
            airQuality = freshAQ
        }
        if updated {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}

