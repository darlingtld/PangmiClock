import Foundation

/// One of the seven Living Hand forms: a hand assembled from moving pieces
/// around a continuous reading line ending at the exact tip.
public enum LivingHand: String, Sendable, Codable, CaseIterable, Identifiable {
    case marchingCrowd
    case livingBranch
    case windLeaves
    case starStream
    case koiStream
    case pangmiParade
    case brassExpress

    public var id: String { rawValue }

    /// True for the four geometric/silhouette Living Hands that stay legible at 40mm–49mm Watch Dial scale (spec §8a.1).
    public var isWatchLegible: Bool {
        switch self {
        case .starStream, .livingBranch, .koiStream, .brassExpress: true
        case .marchingCrowd, .pangmiParade, .windLeaves: false
        }
    }

    public func name(_ language: DialLanguage) -> String {
        switch (self, language) {
        case (.marchingCrowd, .english): "Marching Crowd"
        case (.livingBranch, .english): "Living Branch"
        case (.windLeaves, .english): "Wind-Blown Leaves"
        case (.starStream, .english): "Star Stream"
        case (.koiStream, .english): "Koi & Swallows"
        case (.pangmiParade, .english): "Pangmi Cat Parade"
        case (.brassExpress, .english): "Brass Express"
        case (.marchingCrowd, _): "行旅人潮"
        case (.livingBranch, .simplifiedChinese): "四时枝桠"
        case (.livingBranch, .traditionalChinese): "四時枝椏"
        case (.windLeaves, .simplifiedChinese): "风卷落叶"
        case (.windLeaves, .traditionalChinese): "風捲落葉"
        case (.starStream, .simplifiedChinese): "星河连珠"
        case (.starStream, .traditionalChinese): "星河連珠"
        case (.koiStream, .simplifiedChinese): "鱼群飞鸟"
        case (.koiStream, .traditionalChinese): "魚群飛鳥"
        case (.pangmiParade, .simplifiedChinese): "胖咪猫步"
        case (.pangmiParade, .traditionalChinese): "胖咪貓步"
        case (.brassExpress, .simplifiedChinese): "铜轨列车"
        case (.brassExpress, .traditionalChinese): "銅軌列車"
        }
    }
}

/// Hand Form setting: Classic metal/painted hands (`HandStyle`), Ambient (auto-selected
/// from weather, night, wind, festival, and hour), or a fixed Living Hand form.
public enum HandForm: Hashable, Sendable, Codable, CaseIterable, Identifiable, RawRepresentable {
    case classic
    case ambient
    case living(LivingHand)

    public static var allCases: [HandForm] {
        [.classic, .ambient] + LivingHand.allCases.map { .living($0) }
    }

    /// Forms exposed in Watch Settings: Classic (default) plus the four wrist-legible Living Hands (spec §8a.1).
    public static var watchCases: [HandForm] {
        [.classic] + LivingHand.allCases.filter(\.isWatchLegible).map { .living($0) }
    }

    /// Clamps any unsupported form (or `.ambient`) cleanly to `.classic` on Apple Watch.
    public var watchResolved: HandForm {
        switch self {
        case .classic: .classic
        case .ambient: .classic
        case .living(let h): h.isWatchLegible ? .living(h) : .classic
        }
    }

    public init?(rawValue: String) {
        switch rawValue {
        case "classic": self = .classic
        case "ambient": self = .ambient
        default:
            guard let form = LivingHand(rawValue: rawValue) else { return nil }
            self = .living(form)
        }
    }

    public var rawValue: String {
        switch self {
        case .classic: "classic"
        case .ambient: "ambient"
        case .living(let form): form.rawValue
        }
    }

    public var id: String { rawValue }

    public func name(_ language: DialLanguage) -> String {
        switch (self, language) {
        case (.classic, .english): "Classic"
        case (.classic, .simplifiedChinese): "经典"
        case (.classic, .traditionalChinese): "經典"
        case (.ambient, .english): "Ambient"
        case (.ambient, .simplifiedChinese): "随境幻化"
        case (.ambient, .traditionalChinese): "隨境幻化"
        case (.living(let form), _): form.name(language)
        }
    }
}

/// Period on which automatic Hand Form (`HandForm.ambient`) and Hand Style (`HandStyleMode.auto`) rotate.
/// Keyed on local wall-clock slots so the app and widgets always show the same pairing.
public enum HandRotationCadence: String, Sendable, Codable, CaseIterable, Identifiable {
    case quarterHour
    case hourly
    case daily

    public var id: String { rawValue }

    public func name(_ language: DialLanguage) -> String {
        switch (self, language) {
        case (.quarterHour, .english): "Every 15 min"
        case (.quarterHour, .simplifiedChinese): "每 15 分钟"
        case (.quarterHour, .traditionalChinese): "每 15 分鐘"
        case (.hourly, .english): "Hourly"
        case (.hourly, .simplifiedChinese): "每小时"
        case (.hourly, .traditionalChinese): "每小時"
        case (.daily, .english): "Daily"
        case (.daily, .simplifiedChinese): "每天"
        case (.daily, .traditionalChinese): "每天"
        }
    }

    /// Monotonic local wall-clock slot index for deterministic app/widget rotation.
    public func slot(for date: Date, timeZone: TimeZone) -> Int {
        let local = date.timeIntervalSince1970 + Double(timeZone.secondsFromGMT(for: date))
        switch self {
        case .quarterHour: return Int(floor(local / 900.0))
        case .hourly: return Int(floor(local / 3600.0))
        case .daily: return Int(floor(local / 86_400.0))
        }
    }
}
