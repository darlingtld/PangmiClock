import CoreGraphics

/// Dial geometry as fractions of the dial radius `R` (spec §9.2).
/// The single source of truth for app and widget rendering.
public enum DialLayout {
    public static let rehautOuter: CGFloat = 0.985
    public static let rehautInner: CGFloat = 0.928
    public static let trackOuter: CGFloat = 0.922
    public static let trackInner: CGFloat = 0.892
    public static let fiveMinuteTickInner: CGFloat = 0.876
    public static let batonInner: CGFloat = 0.785
    public static let batonOuter: CGFloat = 0.872
    public static let batonWidth: CGFloat = 0.0145
    public static let doubleBatonSpreadDegrees: CGFloat = 1.55
    public static let numeralRadius: CGFloat = 0.735
    public static let numeralSize: CGFloat = 0.026

    public static let forecastRingRadius: CGFloat = 0.908
    public static let forecastRingWidth: CGFloat = 0.024
    public static let forecastRingWidthWatch: CGFloat = 0.030
    public static let thermalArcRadius: CGFloat = 0.880
    public static let thermalArcWidth: CGFloat = 0.012
    public static let thermalArcWidthCompact: CGFloat = 0.017
    public static let thermalArcWidthWatch: CGFloat = 0.018

    // Hand proportions live in HandPainter, per style.
    public static let hourHandLength: CGFloat = 0.56
    public static let hourHandLengthCompact: CGFloat = 0.60

    public static let keeperAnchor: CGFloat = 0.38
    public static let keeperSize: CGFloat = 0.105
    /// iPad full-screen: a 1000 pt dial leaves room for a Keeper you can see across a room.
    public static let keeperSizeLarge: CGFloat = 0.17
    /// Dial radius in points at which the large Keeper takes over.
    public static let largeDialRadius: CGFloat = 330
    /// Small, Medium, and StandBy: enlarged Keeper with tightened Carriage and extended pointer tip.
    public static let keeperAnchorCompact: CGFloat = 0.34
    public static let keeperSizeCompact: CGFloat = 0.34
    /// Watch Dial (40mm–49mm): ~1.35× scaled Keeper Carriage for arm's-length readability (spec §8a.1).
    public static let keeperSizeWatch: CGFloat = 0.145

    public static let horizonHalfWidth: CGFloat = 0.72
    public static let orbitRadius: CGFloat = 0.58
    public static let bodyRadius: CGFloat = 0.042
    public static let belowHorizonAlpha: CGFloat = 0.22

    public static let gregorianY: CGFloat = 0.39
    public static let gregorianSize: CGFloat = 0.036
    public static let dividerY: CGFloat = 0.445
    public static let lunarYChinese: CGFloat = 0.505
    public static let lunarSizeChinese: CGFloat = 0.045
    public static let lunarYEnglish: CGFloat = 0.495
    public static let lunarSizeEnglish: CGFloat = 0.038
    public static let termYEnglish: CGFloat = 0.555
    public static let termSizeEnglish: CGFloat = 0.035
    // Where the printing sits, and where the Sun and Moon fade for it, is chosen per frame by PrintingPlacement.
}
