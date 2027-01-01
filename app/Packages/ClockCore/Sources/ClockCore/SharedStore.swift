import Foundation
import os

private let log = Logger(subsystem: "com.pangmiclock", category: "weather")

/// Shared App Group container for the app and widgets (spec §7.5, §10.3, §10.4).
public struct SharedStore: Sendable {
    public static let appGroup = "group.com.pangmiclock.shared"
    public static let dailyCallCap = 36
    /// Standalone Apple Watch daily fallback cap (spec §8a.3); paired watches further clamp to `36 - phoneCount`.
    public static let watchDailyCallCap = 8
    /// Maximum daily Air Quality calls inside the shared `36/day` iPhone budget (reserving `>= 28/day` for Forecast; spec §7.2).
    public static let airQualityDailySubCap = 8
    /// Maximum daily Air Quality fallback calls on an unpaired Apple Watch (spec §8a.3).
    public static let watchAirQualityDailySubCap = 2

    /// UserDefaults is thread-safe; the SDK just doesn't annotate it Sendable.
    nonisolated(unsafe) let defaults: UserDefaults
    let directory: URL

    public init(defaults: UserDefaults, directory: URL) {
        self.defaults = defaults
        self.directory = directory
    }

    private static let cachedShared: SharedStore = {
        // AltStore / SideStore inject remapped App Group IDs under `ALTAppGroups` when re-signing with a personal team.
        let candidates = [appGroup] + ((Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String]) ?? [])
        for groupID in candidates {
            if let defaults = UserDefaults(suiteName: groupID),
               let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) {
                return SharedStore(defaults: defaults, directory: dir)
            }
        }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("PangmiClockShared", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return SharedStore(defaults: .standard, directory: dir)
    }()

    /// The real App Group store, or a temporary one when the entitlement is missing (unsigned simulator builds).
    public static func shared() -> SharedStore { cachedShared }

    // MARK: Weather cache

    func url(_ key: LocationKey, archive: Bool) -> URL {
        directory.appendingPathComponent(key.storageName + (archive ? "-archive" : "") + ".json")
    }

    public func snapshot(for key: LocationKey, archive: Bool = false) -> WeatherSnapshot? {
        guard let data = try? Data(contentsOf: url(key, archive: archive)) else { return nil }
        return try? JSONDecoder().decode(WeatherSnapshot.self, from: data)
    }

    public func save(_ snapshot: WeatherSnapshot, for key: LocationKey, archive: Bool = false) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: url(key, archive: archive), options: .atomic)
    }

    /// Saves a snapshot directly under a precomputed `LocationKey.storageName` (used by WatchConnectivity sync).
    public func save(_ snapshot: WeatherSnapshot, storageName: String) {
        guard storageName.hasPrefix("wx_"), !storageName.contains("/"), !storageName.contains("..") else { return }
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        let target = directory.appendingPathComponent(storageName + ".json")
        try? data.write(to: target, options: .atomic)
    }

    // MARK: Air Quality cache (`0.1°`, decoupled from forecast)

    func airQualityURL(_ key: AirQualityLocationKey) -> URL {
        directory.appendingPathComponent(key.storageName + ".json")
    }

    func airQualityArchiveURL(_ key: AirQualityLocationKey, windowStartTag: String) -> URL {
        directory.appendingPathComponent(key.archiveStorageName(windowStartTag: windowStartTag) + ".json")
    }

    public func airQuality(for key: AirQualityLocationKey) -> AirQualitySnapshot? {
        guard let data = try? Data(contentsOf: airQualityURL(key)) else { return nil }
        return try? JSONDecoder().decode(AirQualitySnapshot.self, from: data)
    }

    public func save(_ snapshot: AirQualitySnapshot, for key: AirQualityLocationKey) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: airQualityURL(key), options: .atomic)
    }

    /// Saves a WatchConnectivity-synced Air Quality slice under a precomputed `aq_` storage name.
    public func save(_ snapshot: AirQualitySnapshot, storageName: String) {
        guard storageName.hasPrefix("aq_"), !storageName.contains("/"), !storageName.contains("..") else { return }
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        let target = directory.appendingPathComponent(storageName + ".json")
        try? data.write(to: target, options: .atomic)
    }

    public func airQualityArchive(for key: AirQualityLocationKey, windowStartTag: String) -> AirQualitySnapshot? {
        guard let data = try? Data(contentsOf: airQualityArchiveURL(key, windowStartTag: windowStartTag)) else { return nil }
        return try? JSONDecoder().decode(AirQualitySnapshot.self, from: data)
    }

    public func saveAirQualityArchive(_ snapshot: AirQualitySnapshot, for key: AirQualityLocationKey, windowStartTag: String) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? data.write(to: airQualityArchiveURL(key, windowStartTag: windowStartTag), options: .atomic)
    }

    /// Removes unused `wx_*.json`, `aq_*.json`, and `aq_hist_*.json` cache files outside `protectedKeys`
    /// when older than `maxAge` (7 days) or exceeding `maxExtraCells` (16 LRU cells per kind; spec §7.2, §7.4).
    public func pruneCache(keeping protectedKeys: Set<LocationKey>, now: Date = Date(),
                           maxAge: TimeInterval = 7 * 86_400, maxExtraCells: Int = 16) {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey],
                                                     options: [.skipsHiddenFiles])
        else { return }
        let protectedWx = Set(protectedKeys.map(\.storageName))
        let protectedAQ = Set(protectedKeys.map { AirQualityLocationKey(locationKey: $0).storageName })

        func prune(matching extractBase: (String) -> String?, protected: Set<String>) {
            var groups: [String: (urls: [URL], latestMtime: Date)] = [:]
            for file in urls where file.pathExtension == "json" {
                let stem = file.deletingPathExtension().lastPathComponent
                guard let base = extractBase(stem), !protected.contains(base) else { continue }
                let mtime = (try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                var entry = groups[base] ?? ([], .distantPast)
                entry.urls.append(file)
                if mtime > entry.latestMtime { entry.latestMtime = mtime }
                groups[base] = entry
            }
            var survivors: [(base: String, urls: [URL], latestMtime: Date)] = []
            for (base, entry) in groups {
                if now.timeIntervalSince(entry.latestMtime) > maxAge {
                    for u in entry.urls { try? fm.removeItem(at: u) }
                } else {
                    survivors.append((base, entry.urls, entry.latestMtime))
                }
            }
            if survivors.count > maxExtraCells {
                survivors.sort { $0.latestMtime < $1.latestMtime }
                for drop in survivors.prefix(survivors.count - maxExtraCells) {
                    for u in drop.urls { try? fm.removeItem(at: u) }
                }
            }
        }

        prune(matching: { stem in
            guard stem.hasPrefix("wx_") else { return nil }
            return stem.hasSuffix("-archive") ? String(stem.dropLast("-archive".count)) : stem
        }, protected: protectedWx)

        prune(matching: { stem in
            guard stem.hasPrefix("aq_") else { return nil }
            if stem.hasPrefix("aq_hist_") {
                // `aq_hist_<lat>_<lon>_<YYYY-MM-DD>` groups by its own window stem so unused history windows expire cleanly.
                return stem
            }
            return stem
        }, protected: protectedAQ)
    }

    // MARK: Travel fetch cooldown

    /// True when a different GPS cell was fetched within `cooldown` seconds.
    func isTravelThrottled(for key: LocationKey, cooldown: TimeInterval, now: Date) -> Bool {
        guard cooldown > 0 else { return false }
        let lastKey = defaults.string(forKey: "travel.lastKey")
        let lastTime = defaults.double(forKey: "travel.lastAt")
        guard let lastKey, lastKey != key.storageName, lastTime > 0 else { return false }
        return now.timeIntervalSince(Date(timeIntervalSince1970: lastTime)) < cooldown
    }

    func recordTravelFetch(for key: LocationKey, now: Date) {
        defaults.set(key.storageName, forKey: "travel.lastKey")
        defaults.set(now.timeIntervalSince1970, forKey: "travel.lastAt")
    }

    // MARK: Entitlement mirror

    public var hasObservatoryPass: Bool {
        get { defaults.bool(forKey: "pass.active") }
        nonmutating set { defaults.set(newValue, forKey: "pass.active") }
    }

    // MARK: Quota

    /// Current day's local quota timestamp and call count (mirrored from iPhone to Watch via WatchConnectivity).
    public func todayQuota(now: Date = Date(), calendar: Calendar = .current) -> (day: TimeInterval, count: Int) {
        let day = calendar.startOfDay(for: now).timeIntervalSince1970
        if defaults.double(forKey: "quota.day") != day {
            return (day, 0)
        }
        return (day, defaults.integer(forKey: "quota.count"))
    }

    /// Records the paired iPhone's Open-Meteo call count so Watch clamps combined usage within 36 calls/day (spec §8a.3).
    public func recordSyncedPhoneQuota(day: TimeInterval, count: Int) {
        defaults.set(day, forKey: "quota.phoneDay")
        defaults.set(max(0, count), forKey: "quota.phoneCount")
    }

    /// Effective daily Open-Meteo cap for this device (`36` on iOS/macOS; `min(8, max(0, 36 - phoneCount))` on watchOS).
    public func effectiveDailyCap(now: Date = Date(), calendar: Calendar = .current, isWatch: Bool = {
        #if os(watchOS)
        return true
        #else
        return false
        #endif
    }()) -> Int {
        guard isWatch else { return Self.dailyCallCap }
        let day = calendar.startOfDay(for: now).timeIntervalSince1970
        let phoneDay = defaults.double(forKey: "quota.phoneDay")
        if phoneDay == day {
            let phoneCount = defaults.integer(forKey: "quota.phoneCount")
            return min(Self.watchDailyCallCap, max(0, Self.dailyCallCap - phoneCount))
        }
        return Self.watchDailyCallCap
    }

    /// Claims one call against today's effective cap. False when the cap is reached.
    public func claimCall(now: Date = Date(), calendar: Calendar = .current, cap: Int? = nil) -> Bool {
        let day = calendar.startOfDay(for: now).timeIntervalSince1970
        if defaults.double(forKey: "quota.day") != day {
            defaults.set(day, forKey: "quota.day")
            defaults.set(0, forKey: "quota.count")
        }
        let limit = cap ?? effectiveDailyCap(now: now, calendar: calendar)
        let count = defaults.integer(forKey: "quota.count")
        guard count < limit else { return false }
        defaults.set(count + 1, forKey: "quota.count")
        return true
    }

    /// Earliest time another fetch may start after `failures` consecutive 429/5xx errors.
    public func backoffUntil() -> Date {
        Date(timeIntervalSince1970: defaults.double(forKey: "backoff.until"))
    }

    public func recordFailure(now: Date = Date()) {
        let failures = min(defaults.integer(forKey: "backoff.failures") + 1, 8)
        defaults.set(failures, forKey: "backoff.failures")
        let base: TimeInterval = [60, 300, 900, 3600][min(failures, 4) - 1]
        defaults.set(now.addingTimeInterval(base * Double.random(in: 0.8...1.2)).timeIntervalSince1970,
                     forKey: "backoff.until")
    }

    public func recordSuccess() {
        defaults.set(0, forKey: "backoff.failures")
        defaults.set(0, forKey: "backoff.until")
    }

    // MARK: Isolated Air Quality Quota & Backoff (spec §7.2)

    /// Claims one Air Quality call against both the AQ daily sub-cap (`<= 8` iOS, `<= 2` Watch)
    /// and the shared daily Open-Meteo cap (`36/day`), reserving `>= 28/day` for Forecast.
    public func claimAirQualityCall(now: Date = Date(), calendar: Calendar = .current,
                                    subCap: Int? = nil, totalCap: Int? = nil) -> Bool {
        let day = calendar.startOfDay(for: now).timeIntervalSince1970
        if defaults.double(forKey: "aq.quota.day") != day {
            defaults.set(day, forKey: "aq.quota.day")
            defaults.set(0, forKey: "aq.quota.count")
        }
        let defaultSubCap: Int = {
            #if os(watchOS)
            return Self.watchAirQualityDailySubCap
            #else
            return Self.airQualityDailySubCap
            #endif
        }()
        let aqLimit = subCap ?? defaultSubCap
        let aqCount = defaults.integer(forKey: "aq.quota.count")
        guard aqCount < aqLimit else { return false }
        guard claimCall(now: now, calendar: calendar, cap: totalCap) else { return false }
        defaults.set(aqCount + 1, forKey: "aq.quota.count")
        return true
    }

    /// Isolated Air Quality backoff timestamp; never stalls Forecast refreshes.
    public func airQualityBackoffUntil() -> Date {
        Date(timeIntervalSince1970: defaults.double(forKey: "aq.backoff.until"))
    }

    public func recordAirQualityFailure(now: Date = Date()) {
        let failures = min(defaults.integer(forKey: "aq.backoff.failures") + 1, 8)
        defaults.set(failures, forKey: "aq.backoff.failures")
        let base: TimeInterval = [60, 300, 900, 3600][min(failures, 4) - 1]
        defaults.set(now.addingTimeInterval(base * Double.random(in: 0.8...1.2)).timeIntervalSince1970,
                     forKey: "aq.backoff.until")
    }

    public func recordAirQualitySuccess() {
        defaults.set(0, forKey: "aq.backoff.failures")
        defaults.set(0, forKey: "aq.backoff.until")
    }
}

/// Fetch policy shared by the app and the widget: Pass gate, cache age, cap, backoff, dedup by key.
public struct WeatherService: Sendable {
    let store: SharedStore
    let provider: WeatherDataProvider

    public init(store: SharedStore, provider: WeatherDataProvider) {
        self.store = store
        self.provider = provider
    }

    /// Minimum network cooldown across distinct GPS cells during travel (spec §7.4).
    public static let travelFetchCooldown: TimeInterval = 10 * 60

    /// Returns the cached snapshot, refreshing first when it is older than `maxAge` and policy allows.
    public func snapshot(latitude: Double, longitude: Double, maxAge: TimeInterval,
                         reducedAccuracy: Bool = false, travelCooldown: TimeInterval = 0,
                         now: Date = Date()) async -> WeatherSnapshot? {
        let key = LocationKey(latitude: latitude, longitude: longitude, reducedAccuracy: reducedAccuracy)
        return await cachedFetch(key: key, archive: false, maxAge: maxAge,
                                 travelCooldown: travelCooldown, now: now) {
            try await provider.forecast(latitude: key.latitude, longitude: key.longitude)
        }
    }

    /// The archive is refetched weekly; recorded weather doesn't change, only the window slides.
    public static let archiveMaxAge: TimeInterval = 7 * 86_400
    /// Default Air Quality TTL (180 minutes on iPhone; 360 minutes fallback for Widgets / unpaired Watch; spec §7.2).
    public static let airQualityMaxAge: TimeInterval = 180 * 60
    public static let airQualityFallbackMaxAge: TimeInterval = 360 * 60

    /// Recorded hourly weather covering the last 367 days, for the Almanac Scrub past the forecast window.
    public func archive(latitude: Double, longitude: Double, reducedAccuracy: Bool = false,
                        now: Date = Date()) async -> WeatherSnapshot? {
        let key = LocationKey(latitude: latitude, longitude: longitude, reducedAccuracy: reducedAccuracy)
        return await cachedFetch(key: key, archive: true, maxAge: Self.archiveMaxAge,
                                 travelCooldown: 0, now: now) {
            try await provider.archive(latitude: key.latitude, longitude: key.longitude,
                                       start: now.addingTimeInterval(-367 * 86_400), end: now)
        }
    }

    /// Returns cached Air Quality (`0.1°`), refreshing on an isolated TTL, sub-cap, and 429 backoff (spec §7.2).
    /// Failures never affect Forecast `.fresh` state.
    public func airQuality(latitude: Double, longitude: Double,
                           maxAge: TimeInterval = WeatherService.airQualityMaxAge,
                           allowFetch: Bool = true, subCap: Int? = nil,
                           now: Date = Date()) async -> AirQualitySnapshot? {
        guard store.hasObservatoryPass else { return nil }
        let key = AirQualityLocationKey(latitude: latitude, longitude: longitude)
        let cached = store.airQuality(for: key)
        if let cached, now.timeIntervalSince(cached.fetchedAt) < maxAge { return cached }
        guard allowFetch, now >= store.airQualityBackoffUntil(),
              store.claimAirQualityCall(now: now, subCap: subCap)
        else { return cached }
        do {
            let fresh = try await provider.airQuality(latitude: key.latitude, longitude: key.longitude)
            store.recordAirQualitySuccess()
            if let fresh {
                store.save(fresh, for: key)
                return fresh
            }
            return cached
        } catch WeatherError.http(let code) where code == 403 || code == 429 || code >= 500 {
            log.error("Air quality fetch HTTP \(code, privacy: .public); backing off AQ only")
            store.recordAirQualityFailure(now: now)
            return cached
        } catch WeatherError.malformed {
            log.error("Air quality fetch returned malformed payload; backing off AQ only")
            store.recordAirQualityFailure(now: now)
            return cached
        } catch {
            log.error("Air quality fetch failed: \(String(describing: error), privacy: .private)")
            return cached
        }
    }

    /// On-demand `<= 14-day` historical Air Quality window for Almanac Scrub dates `>= 2022-08-04` (spec §7.2).
    /// Returns `nil` silently for earlier dates, offline sessions, or exhausted AQ quota.
    public func airQualityForScrub(latitude: Double, longitude: Double, date: Date,
                                   now: Date = Date()) async -> AirQualitySnapshot? {
        guard store.hasObservatoryPass else { return nil }
        guard let window = AirQualityLocationKey.scrubWindow(for: date, now: now) else { return nil }
        let key = AirQualityLocationKey(latitude: latitude, longitude: longitude)
        if let cached = store.airQualityArchive(for: key, windowStartTag: window.startTag) {
            return cached
        }
        guard now >= store.airQualityBackoffUntil(), store.claimAirQualityCall(now: now) else {
            return nil
        }
        do {
            let fresh = try await provider.airQualityArchive(latitude: key.latitude, longitude: key.longitude,
                                                             start: window.start, end: window.end)
            store.recordAirQualitySuccess()
            if let fresh {
                store.saveAirQualityArchive(fresh, for: key, windowStartTag: window.startTag)
                return fresh
            }
            return nil
        } catch WeatherError.http(let code) where code == 403 || code == 429 || code >= 500 {
            store.recordAirQualityFailure(now: now)
            return nil
        } catch WeatherError.malformed {
            store.recordAirQualityFailure(now: now)
            return nil
        } catch {
            return nil
        }
    }

    private func cachedFetch(key: LocationKey, archive: Bool, maxAge: TimeInterval,
                             travelCooldown: TimeInterval, now: Date,
                             fetch: () async throws -> WeatherSnapshot) async -> WeatherSnapshot? {
        guard store.hasObservatoryPass else { return nil }
        let cached = store.snapshot(for: key, archive: archive)
        if let cached, now.timeIntervalSince(cached.fetchedAt) < maxAge { return cached }
        if !archive, store.isTravelThrottled(for: key, cooldown: travelCooldown, now: now) {
            return cached
        }
        guard now >= store.backoffUntil(), store.claimCall(now: now) else { return cached }
        do {
            let fresh = try await fetch()
            store.save(fresh, for: key, archive: archive)
            store.recordSuccess()
            if !archive, travelCooldown > 0 { store.recordTravelFetch(for: key, now: now) }
            return fresh
        } catch WeatherError.http(let code) where code == 403 || code == 429 || code >= 500 {
            log.error("Weather fetch HTTP \(code, privacy: .public); backing off")
            store.recordFailure(now: now)
            return cached
        } catch WeatherError.malformed {
            log.error("Weather fetch returned malformed payload; backing off")
            store.recordFailure(now: now)
            return cached
        } catch {
            log.error("Weather fetch failed: \(String(describing: error), privacy: .private)")
            return cached
        }
    }
}
