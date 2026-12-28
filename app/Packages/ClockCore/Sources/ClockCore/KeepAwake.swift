import Foundation

/// When the full-screen clock keeps the display on.
public enum KeepAwake: String, Sendable, Codable, CaseIterable, Identifiable {
    /// Follow the system Auto-Lock.
    case never
    /// Stay on while plugged in.
    case whileCharging
    /// Stay on even on battery, for an iPad standing on a desk. Releases the screen at low battery.
    case always

    public var id: String { rawValue }

    /// On battery, Always stops holding the screen on below this charge so the iPad isn't drained flat.
    public static let lowBatteryCutoff: Float = 0.15

    /// Whether to disable the idle timer right now.
    /// - Parameter batteryLevel: 0...1, or a negative value when unknown (battery monitoring off or simulator).
    public func holdsScreen(active: Bool, charging: Bool, batteryLevel: Float) -> Bool {
        guard active else { return false }
        switch self {
        case .never: return false
        case .whileCharging: return charging
        case .always: return charging || batteryLevel < 0 || batteryLevel >= Self.lowBatteryCutoff
        }
    }

    /// Always-on draws the dial for hours on battery, so the frame rate drops to the 1 Hz tick.
    public func throttles(charging: Bool) -> Bool { self == .always && !charging }

    public func name(_ language: DialLanguage) -> String {
        switch (self, language) {
        case (.never, .english): "Off"
        case (.whileCharging, .english): "While charging"
        case (.always, .english): "Always"
        case (.never, .simplifiedChinese): "关闭"
        case (.never, .traditionalChinese): "關閉"
        case (.whileCharging, .simplifiedChinese): "充电时"
        case (.whileCharging, .traditionalChinese): "充電時"
        case (.always, _): "始终"
        }
    }
}
