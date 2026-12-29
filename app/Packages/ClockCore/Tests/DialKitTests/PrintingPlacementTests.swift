import ClockCore
import CoreGraphics
import Foundation
import Testing
@testable import DialKit

@Suite("Date printing placement")
struct PrintingPlacementTests {
    static let R: CGFloat = 500
    static let C = CGPoint(x: 500, y: 500)

    /// Line boxes the same size as the real printing at R = 500 (measured on iPad).
    static func lines(chinese: Bool) -> ([CGSize], [CGFloat]) {
        chinese
            ? ([CGSize(width: 125, height: 22), CGSize(width: 150, height: 27)], [-29, 29])
            : ([CGSize(width: 115, height: 22), CGSize(width: 95, height: 23), CGSize(width: 125, height: 21)], [-41, 26, 41])
    }

    static func obstacles(hour: Double, minute: Double,
                          hourHalfWidth: CGFloat, minuteHalfWidth: CGFloat) -> [PrintingPlacement.Obstacle] {
        func polar(_ r: CGFloat, _ deg: Double) -> CGPoint {
            let a = (deg - 90) * .pi / 180
            return CGPoint(x: C.x + R * r * cos(a), y: C.y + R * r * sin(a))
        }
        let hourDeg = hour * 30, minuteDeg = minute * 6
        let keeper = R * DialLayout.keeperSizeLarge
        let anchor = polar(DialLayout.keeperAnchor, hourDeg)
        return [
            .segment(from: C, to: polar(HandPainter.length(.hour), hourDeg),
                     halfWidth: R * hourHalfWidth),
            .segment(from: C, to: polar(HandPainter.length(.minute), minuteDeg),
                     halfWidth: R * minuteHalfWidth),
            .disc(center: CGPoint(x: anchor.x, y: anchor.y - keeper * 0.45), radius: keeper * 0.75),
        ]
    }

    @Test("Every minute of the day leaves the date clear of both hands and the Keeper",
          arguments: HandStyle.allCases, [true, false])
    func clearAllDay(style: HandStyle, chinese: Bool) {
        let (sizes, offsets) = Self.lines(chinese: chinese)
        var covered: [String] = []
        for m in 0..<(12 * 60) {
            let minute = Double(m % 60), hour = Double(m) / 60
            let obstacles = Self.obstacles(hour: hour, minute: minute,
                                           hourHalfWidth: HandPainter.width(.hour, style: style),
                                           minuteHalfWidth: HandPainter.width(.minute, style: style))
            // Resolved text isn't needed to test geometry; boxes are what matter.
            let placed = place(sizes: sizes, offsets: offsets, obstacles: obstacles)
            let room = obstacles.map { $0.distance(to: placed.bounds) }.min()!
            if room < 0 { covered.append(String(format: "%d:%02d", Int(hour), Int(minute))) }
        }
        #expect(covered.isEmpty, "covered at \(covered.prefix(8))")
    }

    @Test("Every minute of the day leaves the date clear of every Living Hand form and the Keeper",
          arguments: LivingHand.allCases, [true, false])
    func clearAllDayLiving(form: LivingHand, chinese: Bool) {
        let (sizes, offsets) = Self.lines(chinese: chinese)
        var covered: [String] = []
        for m in 0..<(12 * 60) {
            let minute = Double(m % 60), hour = Double(m) / 60
            let obstacles = Self.obstacles(hour: hour, minute: minute,
                                           hourHalfWidth: LivingHand.halfWidth(form, .hour),
                                           minuteHalfWidth: LivingHand.halfWidth(form, .minute))
            let placed = place(sizes: sizes, offsets: offsets, obstacles: obstacles)
            let room = obstacles.map { $0.distance(to: placed.bounds) }.min()!
            if room < 0 { covered.append(String(format: "%d:%02d", Int(hour), Int(minute))) }
        }
        #expect(covered.isEmpty, "covered at \(covered.prefix(8))")
    }

    @Test("The date stays at the bottom when nothing is in the way")
    func homeSlot() {
        let (sizes, offsets) = Self.lines(chinese: true)
        // 10:10: both hands point up and the Keeper is at the upper left.
        let placed = place(sizes: sizes, offsets: offsets,
                           obstacles: Self.obstacles(hour: 10 + 10.0 / 60, minute: 10,
                                                     hourHalfWidth: HandPainter.width(.hour, style: .observatory),
                                                     minuteHalfWidth: HandPainter.width(.minute, style: .observatory)))
        #expect(placed.center.y > Self.C.y + Self.R * 0.4)
    }

    @Test("It moves off the bottom at 6:30, when both hands point down")
    func movesAtSixThirty() {
        let (sizes, offsets) = Self.lines(chinese: true)
        let placed = place(sizes: sizes, offsets: offsets,
                           obstacles: Self.obstacles(hour: 6.5, minute: 30,
                                                     hourHalfWidth: HandPainter.width(.hour, style: .inkBrush),
                                                     minuteHalfWidth: HandPainter.width(.minute, style: .inkBrush)))
        #expect(placed.center.y < Self.C.y)
    }

    /// Calls the real placement with geometry-only lines.
    func place(sizes: [CGSize], offsets: [CGFloat], obstacles: [PrintingPlacement.Obstacle]) -> PrintingPlacement.Placed {
        PrintingPlacement.place(boxes: zip(sizes, offsets).map { PrintingPlacement.Box(offset: CGPoint(x: 0, y: $1), size: $0) },
                                dividerOffset: .zero, obstacles: obstacles, C: Self.C, R: Self.R)
    }
}
