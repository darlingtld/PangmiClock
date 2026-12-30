import Foundation
import os

private let placesLog = Logger(subsystem: "com.pangmiclock", category: "places")

/// Places and display settings shared with widgets through the App Group (spec §8).
/// The app writes; widgets read.
public enum SharedPlaces {
    public struct Place: Codable, Hashable, Sendable, Identifiable {
        /// nil for the current GPS location.
        public var id: String?
        public var name: String
        public var latitude: Double
        public var longitude: Double
        public var timeZoneID: String
        /// Timestamp of the underlying CoreLocation fix for monotonic cross-process writes.
        public var updatedAt: Date?
        /// True when produced under `CLAccuracyAuthorization.reducedAccuracy` (~5 km).
        public var isReducedAccuracy: Bool?
        /// Dial language used when `name` was reverse-geocoded.
        public var nameLanguage: DialLanguage?

        public init(id: String?, name: String, latitude: Double, longitude: Double, timeZoneID: String,
                    updatedAt: Date? = nil, isReducedAccuracy: Bool? = nil, nameLanguage: DialLanguage? = nil) {
            self.id = id
            self.name = name
            self.latitude = latitude
            self.longitude = longitude
            self.timeZoneID = timeZoneID
            self.updatedAt = updatedAt
            self.isReducedAccuracy = isReducedAccuracy
            self.nameLanguage = nameLanguage
        }

        public var locationKey: LocationKey {
            LocationKey(latitude: latitude, longitude: longitude, reducedAccuracy: isReducedAccuracy == true)
        }
    }

    public struct CachedLabel: Codable, Equatable, Sendable {
        public var name: String
        public var timeZoneID: String
        public var cachedAt: Date

        public init(name: String, timeZoneID: String, cachedAt: Date = Date()) {
            self.name = name
            self.timeZoneID = timeZoneID
            self.cachedAt = cachedAt
        }
    }

    public struct Settings: Codable, Equatable, Sendable {
        public var language: DialLanguage
        public var alwaysDark: Bool
        public var strictBeijingTime: Bool
        public var lichunYearBoundary: Bool
        public var keepAwake: KeepAwake
        public var handStyle: HandStyleMode
        public var handForm: HandForm
        public var handRotationCadence: HandRotationCadence
        public var companionsEnabled: Bool

        public init(language: DialLanguage = .preferred(), alwaysDark: Bool = false, strictBeijingTime: Bool = false,
                    lichunYearBoundary: Bool = false, keepAwake: KeepAwake = .whileCharging,
                    handStyle: HandStyleMode = .auto, handForm: HandForm = .ambient,
                    handRotationCadence: HandRotationCadence = .hourly,
                    companionsEnabled: Bool = true) {
            self.language = language
            self.alwaysDark = alwaysDark
            self.strictBeijingTime = strictBeijingTime
            self.lichunYearBoundary = lichunYearBoundary
            self.keepAwake = keepAwake
            self.handStyle = handStyle
            self.handForm = handForm
            self.handRotationCadence = handRotationCadence
            self.companionsEnabled = companionsEnabled
        }

        enum CodingKeys: String, CodingKey {
            case language, alwaysDark, strictBeijingTime, lichunYearBoundary, keepAwake
            case handStyle, handForm, handRotationCadence, companionsEnabled
            /// Earlier builds stored a Bool; read once to migrate, never written.
            case keepAwakeWhileCharging
        }

        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(language, forKey: .language)
            try c.encode(alwaysDark, forKey: .alwaysDark)
            try c.encode(strictBeijingTime, forKey: .strictBeijingTime)
            try c.encode(lichunYearBoundary, forKey: .lichunYearBoundary)
            try c.encode(keepAwake, forKey: .keepAwake)
            try c.encode(handStyle, forKey: .handStyle)
            try c.encode(handForm, forKey: .handForm)
            try c.encode(handRotationCadence, forKey: .handRotationCadence)
            try c.encode(companionsEnabled, forKey: .companionsEnabled)
        }

        /// Missing keys fall back to defaults, so settings saved by older builds still load.
        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let d = Settings()
            language = try c.decodeIfPresent(DialLanguage.self, forKey: .language) ?? d.language
            alwaysDark = try c.decodeIfPresent(Bool.self, forKey: .alwaysDark) ?? d.alwaysDark
            strictBeijingTime = try c.decodeIfPresent(Bool.self, forKey: .strictBeijingTime) ?? d.strictBeijingTime
            lichunYearBoundary = try c.decodeIfPresent(Bool.self, forKey: .lichunYearBoundary) ?? d.lichunYearBoundary
            if let mode = try c.decodeIfPresent(KeepAwake.self, forKey: .keepAwake) {
                keepAwake = mode
            } else if let legacy = try c.decodeIfPresent(Bool.self, forKey: .keepAwakeWhileCharging) {
                keepAwake = legacy ? .whileCharging : .never
            } else {
                keepAwake = d.keepAwake
            }
            let hasCadenceKey = c.contains(.handRotationCadence)
            handRotationCadence = ((try? c.decodeIfPresent(HandRotationCadence.self, forKey: .handRotationCadence)) ?? nil)
                ?? d.handRotationCadence
            let decodedStyle = ((try? c.decodeIfPresent(HandStyleMode.self, forKey: .handStyle)) ?? nil) ?? d.handStyle
            let decodedForm = ((try? c.decodeIfPresent(HandForm.self, forKey: .handForm)) ?? nil) ?? d.handForm
            // Upgrade unmodified pre-rotation defaults (.observatory + .classic saved before cadence existed) to auto-rotation.
            if !hasCadenceKey && decodedStyle == .fixed(.observatory) && decodedForm == .classic {
                handStyle = d.handStyle
                handForm = d.handForm
            } else {
                handStyle = decodedStyle
                handForm = decodedForm
            }
            companionsEnabled = try c.decodeIfPresent(Bool.self, forKey: .companionsEnabled) ?? d.companionsEnabled
        }

        public var zodiacBoundary: ZodiacYearBoundary { lichunYearBoundary ? .lichun : .lunarNewYear }
    }

    static var defaults: UserDefaults { SharedStore.shared().defaults }

    static func read<T: Decodable>(_ key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            placesLog.error("Failed to decode App Group key \(key, privacy: .public): \(String(describing: error), privacy: .private)")
            if defaults.data(forKey: "\(key).corrupt") == nil {
                defaults.set(data, forKey: "\(key).corrupt")
            }
            return nil
        }
    }

    static func write<T: Encodable>(_ value: T?, _ key: String) {
        guard let value else {
            defaults.removeObject(forKey: key)
            return
        }
        do {
            defaults.set(try JSONEncoder().encode(value), forKey: key)
        } catch {
            placesLog.error("Failed to encode App Group key \(key, privacy: .public): \(String(describing: error), privacy: .private)")
        }
    }

    public static func saved() -> [Place] { read("places.saved") ?? [] }
    public static func setSaved(_ places: [Place]) { write(places, "places.saved") }

    public static func currentLocation(in defaults: UserDefaults? = nil) -> Place? {
        let store = defaults ?? Self.defaults
        return store.data(forKey: "places.current").flatMap { try? JSONDecoder().decode(Place.self, from: $0) }
    }

    public static func setCurrentLocation(_ place: Place?, in defaults: UserDefaults? = nil) {
        let store = defaults ?? Self.defaults
        store.set(place.flatMap { try? JSONEncoder().encode($0) }, forKey: "places.current")
    }

    /// Monotonic cross-process write for `"places.current"` shared by the app and WidgetKit (spec §7.4).
    /// Rejects older fixes (unless upgrading reduced → full accuracy within 60 s) and never clobbers a valid name with `""`.
    @discardableResult
    public static func saveCurrentLocation(_ candidate: Place, in defaults: UserDefaults? = nil) -> Place {
        let store = defaults ?? Self.defaults
        var next = candidate
        if let existing = currentLocation(in: store) {
            let oldTime = existing.updatedAt ?? .distantPast
            let newTime = next.updatedAt ?? Date()
            let upgradingAccuracy = (existing.isReducedAccuracy == true) && (next.isReducedAccuracy != true)
            if newTime < oldTime {
                let withinUpgradeWindow = oldTime.timeIntervalSince(newTime) <= 60
                if !(upgradingAccuracy && withinUpgradeWindow) {
                    return existing
                }
            }
            if next.name.isEmpty, !existing.name.isEmpty {
                let dist = LocationKey.distanceMeters(
                    from: (existing.latitude, existing.longitude),
                    to: (next.latitude, next.longitude)
                )
                if dist < 10_000 {
                    next.name = existing.name
                    next.nameLanguage = existing.nameLanguage
                }
            }
        }
        setCurrentLocation(next, in: store)
        return next
    }

    /// Reads a cached `(cell, language)` reverse-geocoded place label from the App Group.
    public static func cachedLabel(for key: LocationKey, language: DialLanguage,
                                   in defaults: UserDefaults? = nil) -> CachedLabel? {
        let store = defaults ?? Self.defaults
        let map = labelCache(in: store)
        return map["\(key.storageName)|\(language.rawValue)"]
    }

    /// Persists a `(cell, language)` reverse-geocoded label in the App Group (bounded to 32 entries LRU).
    public static func cacheLabel(_ label: CachedLabel, for key: LocationKey, language: DialLanguage,
                                  in defaults: UserDefaults? = nil) {
        guard !label.name.isEmpty else { return }
        let store = defaults ?? Self.defaults
        var map = labelCache(in: store)
        map["\(key.storageName)|\(language.rawValue)"] = label
        if map.count > 32 {
            let oldest = map.sorted { $0.value.cachedAt < $1.value.cachedAt }.prefix(map.count - 32)
            for (k, _) in oldest { map.removeValue(forKey: k) }
        }
        store.set(try? JSONEncoder().encode(map), forKey: "places.labelCache")
    }

    private static func labelCache(in defaults: UserDefaults) -> [String: CachedLabel] {
        defaults.data(forKey: "places.labelCache")
            .flatMap { try? JSONDecoder().decode([String: CachedLabel].self, from: $0) } ?? [:]
    }

    public static func settings() -> Settings { read("settings") ?? Settings() }
    public static func setSettings(_ s: Settings) { write(s, "settings") }

    public static func selectedID() -> String? { defaults.string(forKey: "places.selected") }
    public static func setSelectedID(_ id: String?) { defaults.set(id, forKey: "places.selected") }

    /// Pure active-place resolution shared by the app and iOS 15-16 `StaticConfiguration` widgets.
    public static func resolveActivePlace(selectedID: String?, saved: [Place], current: Place?) -> Place? {
        if let selectedID, let match = saved.first(where: { $0.id == selectedID }) {
            return match
        }
        return current ?? saved.first
    }

    // MARK: Watch-local overrides (spec §8a.3)

    /// Watch-only presentation overrides that never push back to overwrite iPhone or iPad preferences.
    public struct WatchOverrides: Codable, Equatable, Sendable {
        public var selectedPlaceID: String?
        public var hasCustomPlaceSelection: Bool
        public var handStyle: HandStyleMode
        public var handForm: HandForm
        public var alwaysDark: Bool

        public init(selectedPlaceID: String? = nil, hasCustomPlaceSelection: Bool = false,
                    handStyle: HandStyleMode = .auto, handForm: HandForm = .classic,
                    alwaysDark: Bool = false) {
            self.selectedPlaceID = selectedPlaceID
            self.hasCustomPlaceSelection = hasCustomPlaceSelection
            self.handStyle = handStyle
            self.handForm = handForm.watchResolved
            self.alwaysDark = alwaysDark
        }
    }

    public static func watchOverrides(in defaults: UserDefaults? = nil) -> WatchOverrides {
        let store = defaults ?? Self.defaults
        guard let data = store.data(forKey: "watch.overrides"),
              var decoded = try? JSONDecoder().decode(WatchOverrides.self, from: data)
        else { return WatchOverrides() }
        decoded.handForm = decoded.handForm.watchResolved
        return decoded
    }

    public static func setWatchOverrides(_ overrides: WatchOverrides, in defaults: UserDefaults? = nil) {
        let store = defaults ?? Self.defaults
        var sanitized = overrides
        sanitized.handForm = sanitized.handForm.watchResolved
        store.set(try? JSONEncoder().encode(sanitized), forKey: "watch.overrides")
    }
}
