import ClockCore
import CoreGraphics
import Foundation
import Testing
@testable import DialKit

@Suite("Watch Dial Surface")
struct WatchDialTests {
    @Test("Watch surface uses full circular radius across 40mm, 46mm, and 49mm displays")
    func fullWidthRadius() {
        #expect(DialRenderer.dialRadius(in: CGSize(width: 162, height: 197), surface: .watch) == 81)
        #expect(DialRenderer.dialRadius(in: CGSize(width: 208, height: 248), surface: .watch) == 104)
        #expect(DialRenderer.dialRadius(in: CGSize(width: 205, height: 251), surface: .watch) == 102.5)
    }

    @Test("Watch surface clamps unsupported Living Hands and Ambient mode cleanly to Classic")
    func watchLivingHandClamping() {
        let base = CompanionTests.frame(at: 10, wind: 25, category: .rain, handForm: .ambient)
        var watchAmbient = base
        watchAmbient.surface = .watch
        #expect(watchAmbient.livingHand == nil)

        var watchCrowd = base
        watchCrowd.surface = .watch
        watchCrowd.handForm = .living(.marchingCrowd)
        #expect(watchCrowd.livingHand == nil)

        var watchStars = base
        watchStars.surface = .watch
        watchStars.handForm = .living(.starStream)
        #expect(watchStars.livingHand == .starStream)
    }

    @Test("Watch surface scales Keeper Carriage ~1.35x relative to iPhone dial")
    func watchKeeperScaling() {
        let size = CGSize(width: 208, height: 248)
        let rWatch = DialRenderer.dialRadius(in: size, surface: .watch)
        let expectedKeeper = rWatch * DialLayout.keeperSizeWatch
        let target = DialRenderer.keeperHitTarget(in: size, hourDeg: 300, surface: .watch)
        #expect(DialLayout.keeperSizeWatch > DialLayout.keeperSize * 1.3)
        #expect(target.radius >= expectedKeeper * 0.84)
    }
}
