import ClockCore
import Foundation
import Testing
@testable import DialKit

@Suite("Characters that move the hands")
struct CompanionTests {
    static let utc = TimeZone(identifier: "UTC")!

    static func frame(at seconds: Double, motion: DialMotion, wind: Double? = nil, category: WeatherCategory? = .clear,
                      preview: Bool = false) -> DialFrame {
        // 2026-12-28 09:29:00 UTC plus `seconds`.
        let date = Date(timeIntervalSince1970: 1_798_450_140 + seconds)
        let weather = WeatherFace(outfit: .content, prop: .none, band: .mild, category: category, temperature: 18,
                                  freshness: .fresh, forecast: [], windSpeed: wind)
        let sky = SkyState(sunAltitude: 20, sunRising: true, sunHourAngle: 0, moonHourAngle: 6, moonAltitude: 10,
                           moonIllumination: 0.5, moonPhaseAngle: 90, moonBrightLimbZenithAngle: 0)
        return DialFrame(date: date, timeZone: utc, sky: sky, weather: weather, printing: nil, seconds: 0,
                         surface: .app, isPreview: preview, motion: motion)
    }

    @Test("The minute hand jumps once a minute and lands exactly on the minute")
    func minuteJump() {
        // Settled: exactly on 29 for the whole minute.
        for s in [1.0, 15, 30, 59.9] {
            let a = Self.frame(at: s, motion: .live).handAngles()
            #expect(abs(a.minute - 29 * 6) < 1e-6)
            #expect(a.settle == nil)
        }
        // At the instant the minute turns over the hand is still on the previous minute.
        #expect(abs(Self.frame(at: 0, motion: .live).handAngles().minute - 28 * 6) < 1e-6)
        // Mid-jump it overshoots past 29 (the bounce), then comes back.
        let peak = (0..<90).map { Self.frame(at: Double($0) / 100, motion: .live).handAngles().minute }.max()!
        #expect(peak > 29 * 6 + 0.5 && peak < 29 * 6 + 3)
    }

    @Test("Widgets, Reduce Motion, and scrubbing never animate the jump")
    func noJumpWhenStill() {
        for motion in [DialMotion.still, .snapshot] {
            let a = Self.frame(at: 0.2, motion: motion).handAngles()
            #expect(abs(a.minute - 29 * 6) < 1e-6 && a.settle == nil)
        }
        let scrub = Self.frame(at: 0.2, motion: .live, preview: true).handAngles()
        #expect(abs(scrub.minute - 29 * 6) < 1e-6)
        // The date placement always uses the settled angle.
        #expect(abs(Self.frame(at: 0.2, motion: .live).handAngles(settled: true).minute - 29 * 6) < 1e-6)
    }

    @Test("The hour hand moves with the minute hand")
    func hourFollows() {
        let a = Self.frame(at: 30, motion: .live).handAngles()
        #expect(abs(a.hour - (9 + 29.0 / 60) * 30) < 1e-6)
    }

    @Test("The bird arrives in the last seconds, perches across the jump, and leaves")
    func birdSchedule() {
        #expect(BirdVisit.at(secondsIntoMinute: 30, minute: 29) == nil)
        let arriving = BirdVisit.at(secondsIntoMinute: 57, minute: 29)
        #expect(arriving?.phase == .arriving && arriving?.minute == 30)
        // The jump happens during the first 0.9 s of the minute; the bird is already on the hand.
        #expect(BirdVisit.at(secondsIntoMinute: 0.3, minute: 30)?.phase == .perched)
        #expect(BirdVisit.at(secondsIntoMinute: 5, minute: 30)?.phase == .leaving)
        #expect(BirdVisit.at(secondsIntoMinute: 7, minute: 30) == nil)
        #expect(BirdVisit.at(secondsIntoMinute: 57, minute: 59)?.minute == 0)
    }

    @Test("Calm weather sends the mouse; strong wind or a storm sends the wind", arguments: [
        (nil as Double?, WeatherCategory.clear, false),
        (12, .clear, false),
        (19.9, .rain, false),
        (20, .clear, true),
        (45, .overcast, true),
        (5, .storm, true),
    ])
    func driver(_ wind: Double?, _ category: WeatherCategory, _ windy: Bool) {
        let face = WeatherFace(outfit: .content, prop: .none, band: .mild, category: category, temperature: 15,
                               freshness: .fresh, forecast: [], windSpeed: wind)
        if case .wind = SecondDriver(weather: face) { #expect(windy) } else { #expect(!windy) }
        #expect(SecondDriver(weather: .offline) == .mouse)
    }

    @Test("The cat chases every third minute, from 12 s to 42 s, clear of the bird")
    func catSchedule() {
        #expect(CatChase.at(secondsIntoMinute: 20, minute: 1) == nil)
        #expect(CatChase.at(secondsIntoMinute: 11.9, minute: 3) == nil)
        #expect(CatChase.at(secondsIntoMinute: 12, minute: 3) != nil)
        #expect(CatChase.at(secondsIntoMinute: 41.9, minute: 57) != nil)
        #expect(CatChase.at(secondsIntoMinute: 42, minute: 57) == nil)
        // The bird is around from 56 s to 6.5 s; the chase never overlaps it.
        for s in stride(from: 0.0, to: 60, by: 0.25) where CatChase.at(secondsIntoMinute: s, minute: 0) != nil {
            #expect(BirdVisit.at(secondsIntoMinute: s, minute: 0) == nil)
        }
    }

    @Test("The cat never catches the mouse and never jumps around the rim")
    func catNeverCatches() {
        var last: Double?
        var minGap = Double.infinity
        for s in stride(from: 12.0, to: 42, by: 0.02) {
            let chase = CatChase.at(secondsIntoMinute: s, minute: 0)!
            minGap = min(minGap, chase.gap)
            if let last { #expect(abs(chase.gap - last) < 0.5, "gap jumped at \(s) s") }
            last = chase.gap
            #expect(chase.opacity >= 0 && chase.opacity <= 1)
        }
        #expect(abs(minGap - CatChase.closest) < 0.05)
        // It leaps only around the pounce.
        #expect(CatChase.at(secondsIntoMinute: 12 + 0.52 * 30, minute: 0)!.leap > 0.9)
        #expect(CatChase.at(secondsIntoMinute: 20, minute: 0)!.leap == 0)
    }

    @Test("Night brings the owl and the flying squirrel by turns; day brings the sparrow")
    func visitors() {
        #expect(Visitor.choose(minute: 7, night: false) == .sparrow)
        #expect(Visitor.choose(minute: 8, night: false) == .sparrow)
        #expect(Visitor.choose(minute: 7, night: true) == .flyingSquirrel)
        #expect(Visitor.choose(minute: 8, night: true) == .owl)
    }

    @Test("Night follows the Sun, not Always Dark")
    func night() {
        var f = Self.frame(at: 30, motion: .live)
        f.alwaysDark = true
        #expect(!f.isNight)
        f.sky.sunAltitude = -5
        #expect(f.isNight)
    }

    @Test("The Keeper rests when still and steps while the minute hand lands")
    func keeperPose() {
        let still = Self.frame(at: 0.3, motion: .still)
        #expect(still.keeperPose(angles: still.handAngles()) == .rest)
        let live = Self.frame(at: 0.3, motion: .live)
        let pose = live.keeperPose(angles: live.handAngles())
        #expect(pose.liftedFoot != nil && pose.bob < -0.05)
        let later = Self.frame(at: 30, motion: .live)
        #expect(later.keeperPose(angles: later.handAngles()).liftedFoot == nil)
    }
}
