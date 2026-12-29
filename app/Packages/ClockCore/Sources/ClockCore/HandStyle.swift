import Foundation

/// Artistic style of the hour, minute, and second hands. Every style keeps the
/// Thermal Spine and the second-hand weather counterweight, so it changes the look, not the information.
public enum HandStyle: String, Sendable, Codable, CaseIterable, Identifiable {
    /// Faceted blued-steel Dauphine hands.
    case observatory
    /// Impasto brushstrokes with painted highlights.
    case oilPainting
    /// Flat primary-color bars and blocks.
    case bauhaus
    /// Chinese calligraphy strokes with dry-brush streaks and a seal.
    case inkBrush
    /// Stepped gold hands with an enamel inlay.
    case artDeco

    public var id: String { rawValue }

    public func name(_ language: DialLanguage) -> String {
        switch (self, language) {
        case (.observatory, .english): "Observatory"
        case (.oilPainting, .english): "Oil Painting"
        case (.bauhaus, .english): "Bauhaus"
        case (.inkBrush, .english): "Ink Brush"
        case (.artDeco, .english): "Art Deco"
        case (.observatory, _): "天文台"
        case (.oilPainting, _): language == .traditionalChinese ? "油畫" : "油画"
        case (.bauhaus, _): "包豪斯"
        case (.inkBrush, _): "水墨"
        case (.artDeco, .simplifiedChinese): "装饰艺术"
        case (.artDeco, _): "裝飾藝術"
        }
    }
}

/// Hand Style setting: periodic automatic rotation across all five styles, or one fixed style.
public enum HandStyleMode: Hashable, Sendable, Codable, CaseIterable, Identifiable, RawRepresentable {
    case auto
    case fixed(HandStyle)

    public static var allCases: [HandStyleMode] {
        [.auto] + HandStyle.allCases.map { .fixed($0) }
    }

    public init?(rawValue: String) {
        if rawValue == "auto" {
            self = .auto
            return
        }
        guard let style = HandStyle(rawValue: rawValue) else { return nil }
        self = .fixed(style)
    }

    public var rawValue: String {
        switch self {
        case .auto: "auto"
        case .fixed(let style): style.rawValue
        }
    }

    public var id: String { rawValue }

    public func name(_ language: DialLanguage) -> String {
        switch (self, language) {
        case (.auto, .english): "Auto Rotate"
        case (.auto, .simplifiedChinese): "定期轮换"
        case (.auto, .traditionalChinese): "定期輪換"
        case (.fixed(let style), _): style.name(language)
        }
    }
}
