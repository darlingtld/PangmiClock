import Foundation

/// Versioned `WatchConnectivity` `updateApplicationContext` payload bridging iPhone's App Group
/// to the isolated watchOS App Group (`group.com.pangmiclock.shared`, spec §8a.3).
public struct WatchSyncEnvelope: Sendable, Equatable {
    public static let currentVersion = 1

    public struct StatePayload: Codable, Equatable, Sendable {
        public var settings: SharedPlaces.Settings
        public var savedPlaces: [SharedPlaces.Place]
        public var selectedPlaceID: String?
        public var currentLocation: SharedPlaces.Place?
        /// Optimistic hint only: `true` unlocks weather immediately while watch StoreKit 2 refreshes;
        /// `false` never downgrades a locally verified watch entitlement.
        public var passActiveHint: Bool
        public var phoneQuotaDay: TimeInterval
        public var phoneQuotaCount: Int

        public init(settings: SharedPlaces.Settings, savedPlaces: [SharedPlaces.Place],
                    selectedPlaceID: String?, currentLocation: SharedPlaces.Place?,
                    passActiveHint: Bool, phoneQuotaDay: TimeInterval, phoneQuotaCount: Int) {
            self.settings = settings
            self.savedPlaces = savedPlaces
            self.selectedPlaceID = selectedPlaceID
            self.currentLocation = currentLocation
            self.passActiveHint = passActiveHint
            self.phoneQuotaDay = phoneQuotaDay
            self.phoneQuotaCount = phoneQuotaCount
        }
    }

    public struct SnapshotEntry: Codable, Equatable, Sendable {
        public var storageName: String
        public var snapshot: WeatherSnapshot

        public init(storageName: String, snapshot: WeatherSnapshot) {
            self.storageName = storageName
            self.snapshot = snapshot
        }
    }

    public struct AirQualityEntry: Codable, Equatable, Sendable {
        public var storageName: String
        public var snapshot: AirQualitySnapshot

        public init(storageName: String, snapshot: AirQualitySnapshot) {
            self.storageName = storageName
            self.snapshot = snapshot
        }
    }

    public var version: Int
    public var state: StatePayload
    /// Up to 2 watch-trimmed snapshots (current location + active selected city), ~2–5 KB zlib total.
    public var snapshots: [SnapshotEntry]
    /// Up to 2 watch-trimmed 36 h Air Quality slices (~1 KB zlib total; spec §8a.3).
    public var airQuality: [AirQualityEntry]
    public var sentAt: Date

    public init(version: Int = Self.currentVersion, state: StatePayload,
                snapshots: [SnapshotEntry], airQuality: [AirQualityEntry] = [],
                sentAt: Date = Date()) {
        self.version = version
        self.state = state
        self.snapshots = Array(snapshots.prefix(2))
        self.airQuality = Array(airQuality.prefix(2))
        self.sentAt = sentAt
    }

    /// Encodes into a property-list-safe dictionary for `WCSession.updateApplicationContext` / `transferCurrentComplicationUserInfo`.
    public func encodeToContext() throws -> [String: Any] {
        let encoder = JSONEncoder()
        let stateData = try encoder.encode(state)
        let rawSnapshots = try encoder.encode(Array(snapshots.prefix(2)))
        let compressed = (try? (rawSnapshots as NSData).compressed(using: .zlib) as Data) ?? rawSnapshots
        let isCompressed = compressed.count < rawSnapshots.count
        var dict: [String: Any] = [
            "v": version,
            "state": stateData,
            "snapshots": isCompressed ? compressed : rawSnapshots,
            "snapshotsCompressed": isCompressed,
            "sentAt": sentAt.timeIntervalSince1970,
        ]
        if !airQuality.isEmpty {
            let rawAQ = try encoder.encode(Array(airQuality.prefix(2)))
            let compressedAQ = (try? (rawAQ as NSData).compressed(using: .zlib) as Data) ?? rawAQ
            let aqIsCompressed = compressedAQ.count < rawAQ.count
            dict["airQuality"] = aqIsCompressed ? compressedAQ : rawAQ
            dict["airQualityCompressed"] = aqIsCompressed
        }
        return dict
    }

    /// Decodes a `WCSession` context dictionary, returning `nil` for incompatible versions or malformed payloads.
    public static func decode(from context: [String: Any]) -> WatchSyncEnvelope? {
        guard let version = context["v"] as? Int, version == currentVersion,
              let stateData = context["state"] as? Data
        else { return nil }
        let decoder = JSONDecoder()
        guard let state = try? decoder.decode(StatePayload.self, from: stateData) else { return nil }

        var decodedSnapshots: [SnapshotEntry] = []
        if let snapData = context["snapshots"] as? Data {
            let compressed = (context["snapshotsCompressed"] as? Bool) ?? false
            let jsonBytes: Data? = compressed
                ? (try? (snapData as NSData).decompressed(using: .zlib) as Data)
                : snapData
            if let jsonBytes, let entries = try? decoder.decode([SnapshotEntry].self, from: jsonBytes) {
                decodedSnapshots = Array(entries.prefix(2))
            }
        }
        var decodedAQ: [AirQualityEntry] = []
        if let aqData = context["airQuality"] as? Data {
            let compressed = (context["airQualityCompressed"] as? Bool) ?? false
            let jsonBytes: Data? = compressed
                ? (try? (aqData as NSData).decompressed(using: .zlib) as Data)
                : aqData
            if let jsonBytes, let entries = try? decoder.decode([AirQualityEntry].self, from: jsonBytes) {
                decodedAQ = Array(entries.prefix(2))
            }
        }
        let sentAt = (context["sentAt"] as? TimeInterval).map { Date(timeIntervalSince1970: $0) } ?? Date()
        return WatchSyncEnvelope(version: version, state: state, snapshots: decodedSnapshots,
                                 airQuality: decodedAQ, sentAt: sentAt)
    }

    /// Applies an incoming iPhone envelope to the watch's isolated App Group container (spec §8a.3).
    /// - One-way iPhone-authoritative: `saved` cities, `language`, `strictBeijingTime`, `lichunYearBoundary`.
    /// - Watch-local overrides (`selectedPlaceID`, `handStyle`, `handForm`, `alwaysDark`) are preserved untouched.
    /// - `places.current` merges monotonically by `updatedAt`.
    /// - `passActiveHint == true` unlocks optimistically; `false` never downgrades a verified local entitlement.
    public func applyToWatch(store: SharedStore = .shared()) {
        var local = SharedPlaces.readSettings(in: store.defaults)
        local.language = state.settings.language
        local.strictBeijingTime = state.settings.strictBeijingTime
        local.lichunYearBoundary = state.settings.lichunYearBoundary
        store.defaults.set(try? JSONEncoder().encode(local), forKey: "settings")

        store.defaults.set(try? JSONEncoder().encode(state.savedPlaces), forKey: "places.saved")
        if let selected = state.selectedPlaceID {
            store.defaults.set(selected, forKey: "places.selected")
        } else {
            store.defaults.removeObject(forKey: "places.selected")
        }

        if let current = state.currentLocation {
            SharedPlaces.saveCurrentLocation(current, in: store.defaults)
        }

        for entry in snapshots {
            store.save(entry.snapshot, storageName: entry.storageName)
        }
        for entry in airQuality {
            store.save(entry.snapshot, storageName: entry.storageName)
        }

        store.recordSyncedPhoneQuota(day: state.phoneQuotaDay, count: state.phoneQuotaCount)

        if state.passActiveHint {
            store.hasObservatoryPass = true
        }
    }
}

private extension SharedPlaces {
    static func readSettings(in defaults: UserDefaults) -> Settings {
        guard let data = defaults.data(forKey: "settings"),
              let decoded = try? JSONDecoder().decode(Settings.self, from: data)
        else { return Settings() }
        return decoded
    }
}
