import ClockCore
import SwiftUI

/// Places the printed date where the hands and the Keeper aren't.
///
/// The block is designed for the bottom of the dial. When the hour hand, minute hand, or the Keeper
/// would cover it there, it moves to the first clear spot in `slots`. Hands move one way, so the date
/// changes place once per crossing; it doesn't flicker.
enum PrintingPlacement {
    /// Slot centers as (angle clockwise from 12 o'clock in degrees, radius as a fraction of R).
    /// Bottom first because that's the designed home; top keeps the dial symmetric; diagonals last.
    static let slots: [(Double, CGFloat)] = [(180, 0.47), (0, 0.44), (135, 0.50), (225, 0.50), (45, 0.50), (315, 0.50)]
    /// Gap kept between the date and anything that would cover it.
    static let clearance: CGFloat = 0.025

    /// One line's box, centered at `offset` from the block center.
    struct Box {
        var offset: CGPoint
        var size: CGSize
    }

    struct Placed {
        var center: CGPoint
        var divider: CGPoint
        /// Union of the lines' boxes, in dial coordinates.
        var bounds: CGRect
    }

    /// Something the date must not sit under: a thick segment from the pinion, or a disc.
    enum Obstacle {
        case segment(from: CGPoint, to: CGPoint, halfWidth: CGFloat)
        case disc(center: CGPoint, radius: CGFloat)

        /// Gap between the obstacle's edge and `rect`; negative when they overlap.
        func distance(to rect: CGRect) -> CGFloat {
            switch self {
            case .disc(let c, let r):
                return Self.distance(c, rect) - r
            case .segment(let a, let b, let w):
                // Sample the segment; the date box is far larger than the step.
                var best = CGFloat.infinity
                for i in 0...32 {
                    let t = CGFloat(i) / 32
                    best = min(best, Self.distance(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t), rect))
                }
                return best - w
            }
        }

        static func distance(_ p: CGPoint, _ r: CGRect) -> CGFloat {
            let dx = max(r.minX - p.x, 0, p.x - r.maxX)
            let dy = max(r.minY - p.y, 0, p.y - r.maxY)
            return hypot(dx, dy)
        }
    }

    /// Picks the first slot the obstacles leave clear, or the least covered one if none is.
    static func place(boxes: [Box], dividerOffset: CGPoint, obstacles: [Obstacle], C: CGPoint, R: CGFloat) -> Placed {
        func placed(_ slot: (Double, CGFloat)) -> Placed {
            let a = (slot.0 - 90) * .pi / 180
            let center = CGPoint(x: C.x + R * slot.1 * cos(a), y: C.y + R * slot.1 * sin(a))
            let bounds = boxes.reduce(CGRect.null) { box, l in
                box.union(CGRect(x: center.x + l.offset.x - l.size.width / 2, y: center.y + l.offset.y - l.size.height / 2,
                                 width: l.size.width, height: l.size.height))
            }
            return Placed(center: center, divider: CGPoint(x: center.x + dividerOffset.x, y: center.y + dividerOffset.y),
                          bounds: bounds)
        }
        func room(_ p: Placed) -> CGFloat {
            obstacles.map { $0.distance(to: p.bounds) }.min() ?? .infinity
        }
        let candidates = slots.map(placed)
        return candidates.first { room($0) >= R * clearance } ?? candidates.max { room($0) < room($1) }!
    }
}
