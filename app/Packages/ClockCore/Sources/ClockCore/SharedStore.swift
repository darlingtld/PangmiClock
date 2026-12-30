import Foundation
import os

private let log = Logger(subsystem: "com.pangmiclock", category: "weather")

/// Shared App Group container for the app and widgets (spec §7.5, §10.3, §10.4).
public struct SharedStore: Sendable {
    public static let appGroup = "group.com.pangmiclock.shared"
    public static let dailyCallCap = 36
    /// Standalone Apple Watch daily fallback cap (spec §8a.3); paired watches further clamp to `36 - phoneCount`.
    public static let watchDailyCallCap = 8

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

    /// Removes unused `wx_*.json` (and `-archive.json`) cache files outside `protectedKeys`
    /// when older than `maxAge` (7 days) or exceeding `maxExtraCells` (16 LRU cells; spec §7.4).
    public func pruneCache(keeping protectedKeys: Set<LocationKey>, now: Date = Date(),
                           maxAge: TimeInterval = 7 * 86_400, maxExtraCells: Int = 16) {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.contentModificationDateKey],
                                                     options: [.skipsHiddenFiles])
        else { return }
        let protectedNames = Set(protectedKeys.map(\.storageName))
        var groups: [String: (urls: [URL], latestMtime: Date)] = [:]
        for file in urls where file.pathExtension == "json" {
            let stem = file.deletingPathExtension().lastPathComponent
            guard stem.hasPrefix("wx_") else { continue }
            let base = stem.hasSuffix("-archive") ? String(stem.dropLast("-archive".count)) : stem
            guard !protectedNames.contains(base) else { continue }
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
