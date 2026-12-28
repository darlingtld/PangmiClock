import Foundation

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

        public init(id: String?, name: String, latitude: Double, longitude: Double, timeZoneID: String) {
            self.id = id
            self.name = name
            self.latitude = latitude
            self.longitude = longitude
            self.timeZoneID = timeZoneID
        }
    }

    public struct Settings: Codable, Equatable, Sendable {
        public var language: DialLanguage
        public var alwaysDark: Bool
        public var strictBeijingTime: Bool
        public var lichunYearBoundary: Bool
        public var keepAwake: KeepAwake
        public var handStyle: HandStyle
        public var companionsEnabled: Bool

        public init(language: DialLanguage = .preferred(), alwaysDark: Bool = false, strictBeijingTime: Bool = false,
                    lichunYearBoundary: Bool = false, keepAwake: KeepAwake = .whileCharging,
                    handStyle: HandStyle = .observatory, companionsEnabled: Bool = true) {
            self.language = language
            self.alwaysDark = alwaysDark
            self.strictBeijingTime = strictBeijingTime
            self.lichunYearBoundary = lichunYearBoundary
            self.keepAwake = keepAwake
            self.handStyle = handStyle
            self.companionsEnabled = companionsEnabled
        }

        enum CodingKeys: String, CodingKey {
            case language, alwaysDark, strictBeijingTime, lichunYearBoundary, keepAwake, handStyle, companionsEnabled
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
            handStyle = try c.decodeIfPresent(HandStyle.self, forKey: .handStyle) ?? d.handStyle
            companionsEnabled = try c.decodeIfPresent(Bool.self, forKey: .companionsEnabled) ?? d.companionsEnabled
        }

        public var zodiacBoundary: ZodiacYearBoundary { lichunYearBoundary ? .lichun : .lunarNewYear }
    }

    static var defaults: UserDefaults { SharedStore.shared().defaults }

    static func read<T: Decodable>(_ key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    static func write<T: Encodable>(_ value: T?, _ key: String) {
        defaults.set(value.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
    }

    public static func saved() -> [Place] { read("places.saved") ?? [] }
    public static func setSaved(_ places: [Place]) { write(places, "places.saved") }

    public static func currentLocation() -> Place? { read("places.current") }
    public static func setCurrentLocation(_ place: Place?) { write(place, "places.current") }

    public static func settings() -> Settings { read("settings") ?? Settings() }
    public static func setSettings(_ s: Settings) { write(s, "settings") }

    public static func selectedID() -> String? { defaults.string(forKey: "places.selected") }
    public static func setSelectedID(_ id: String?) { defaults.set(id, forKey: "places.selected") }
}
