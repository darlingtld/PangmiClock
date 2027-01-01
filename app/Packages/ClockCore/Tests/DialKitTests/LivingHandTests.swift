import ClockCore
import Foundation
import Testing
@testable import DialKit

@Suite("Living Hands")
struct LivingHandTests {
    @Test("Ambient selection prioritizes storm/sandstorm, snow/blizzard, rain/mist, dry high wind, and clear night")
    func ambientSelection() {
        let windy = CompanionTests.frame(at: 20, wind: 32, category: .clear, handForm: .ambient)
        #expect(windy.livingHand == .windLeaves)

        let rain = CompanionTests.frame(at: 20, wind: 8, category: .rain, handForm: .ambient)
        #expect(rain.livingHand == .koiStream)

        let storm = CompanionTests.frame(at: 20, wind: 42, category: .storm, handForm: .ambient)
        #expect(storm.livingHand == .brassExpress)

        let snow = CompanionTests.frame(at: 20, wind: 5, category: .snow, handForm: .ambient)
        #expect(snow.livingHand == .livingBranch)

        // Blizzard (snow + high wind) MUST choose livingBranch, never windLeaves (spec §2.1a).
        let blizzard = CompanionTests.frame(at: 20, wind: 45, category: .snow, handForm: .ambient)
        #expect(blizzard.livingHand == .livingBranch)

        // Rainy night MUST choose koiStream, never starStream.
        let rainyNight = CompanionTests.frame(at: 20, wind: 8, category: .rain, sunAltitude: -18, handForm: .ambient)
        #expect(rainyNight.livingHand == .koiStream)

        let clearNight = CompanionTests.frame(at: 20, wind: 4, category: .clear, sunAltitude: -18, handForm: .ambient)
        #expect(clearNight.livingHand == .starStream)
    }

    @Test("Classic resolves nil and fixed living form ignores ambient weather")
    func classicAndFixed() {
        let classic = CompanionTests.frame(at: 20, wind: 25, category: .rain, handForm: .classic)
        #expect(classic.livingHand == nil)

        let fixed = CompanionTests.frame(at: 20, wind: 10, category: .rain, sunAltitude: 30, handForm: .living(.starStream))
        #expect(fixed.livingHand == .starStream)
    }

    @Test("Ambient clear-day rotation is stable within an hour and varies across 24 hours")
    func clearDayHourlyRotation() {
        // Align to exact top of an hour so +5 min and +55 min stay in the same epochHour.
        let hourStart = floor(CompanionTests.baseEpoch / 3600) * 3600
        let delta = hourStart - CompanionTests.baseEpoch
        let early = CompanionTests.frame(at: delta + 5 * 60, wind: 4, category: .clear, sunAltitude: 30, handForm: .ambient)
        let late = CompanionTests.frame(at: delta + 55 * 60, wind: 4, category: .clear, sunAltitude: 30, handForm: .ambient)
        #expect(early.livingHand != nil)
        #expect(early.livingHand == late.livingHand)

        let seq = (0..<24).compactMap { h in
            CompanionTests.frame(at: delta + Double(h) * 3600 + 60, wind: 4, category: .clear,
                                 sunAltitude: 30, handForm: .ambient).livingHand
        }
        #expect(Set(seq).count == 5)
        for i in 1..<seq.count {
            #expect(seq[i] != seq[i - 1], "hour \(i) repeated \(seq[i])")
        }
    }

    @Test("HandStyleDirector and LivingHandDirector honor 15m/hourly/daily cadence with zero consecutive repeats")
    func periodicAutoRotation() {
        let tz = TimeZone(identifier: "Asia/Shanghai")!
        let base = Date(timeIntervalSince1970: 1_798_416_000) // 2026-12-28 00:00:00 UTC = 08:00:00 Shanghai

        for (cadence, step) in [(HandRotationCadence.quarterHour, 900.0), (.hourly, 3600.0), (.daily, 86_400.0)] {
            // Stable within the same slot (+1 min vs +10 min).
            let a = HandStyleDirector.style(at: base.addingTimeInterval(60), timeZone: tz, cadence: cadence)
            let b = HandStyleDirector.style(at: base.addingTimeInterval(600), timeZone: tz, cadence: cadence)
            #expect(a == b)

            // Visits all 5 styles and never repeats back-to-back across 25 consecutive slots.
            let styles = (0..<25).map { i in
                HandStyleDirector.style(at: base.addingTimeInterval(Double(i) * step + 60), timeZone: tz, cadence: cadence)
            }
            #expect(Set(styles).count == HandStyle.allCases.count)
            for i in 1..<styles.count {
                #expect(styles[i] != styles[i - 1], "\(cadence) repeated \(styles[i]) at slot \(i)")
            }
        }

        // Quarter-hour cadence flips LivingHand on every 15-minute boundary too.
        var q1 = CompanionTests.frame(at: 60, wind: 4, category: .clear, sunAltitude: 30, handForm: .ambient)
        q1.handRotationCadence = .quarterHour
        var q2 = CompanionTests.frame(at: 60 + 900, wind: 4, category: .clear, sunAltitude: 30, handForm: .ambient)
        q2.handRotationCadence = .quarterHour
        #expect(q1.livingHand != q2.livingHand)
    }

    @Test("Minute-hand living props appear only on forms with a physical line to hang from")
    func minutePropGate() {
        let date = Date(timeIntervalSince1970: CompanionTests.baseEpoch + 25)
        let weather = WeatherFace(outfit: .summer, prop: .none, band: .mild, category: .clear,
                                  temperature: 22, feelsLike: 22, freshness: .fresh, forecast: [], windSpeed: 6)
        let sky = SkyState(sunAltitude: 32, sunRising: true, sunHourAngle: 0, moonHourAngle: 6, moonAltitude: 10,
                           moonIllumination: 0.5, moonPhaseAngle: 90, moonBrightLimbZenithAngle: 0)

        let crowd = DialFrame(date: date, timeZone: CompanionTests.utc, sky: sky, weather: weather, printing: nil,
                              seconds: 25, surface: .app, handForm: .living(.marchingCrowd), motion: .live)
        #expect(MinuteHandPropDirector.resolve(for: crowd, minuteDeg: 90, hourDeg: 300) == nil)

        let branch = DialFrame(date: date, timeZone: CompanionTests.utc, sky: sky, weather: weather, printing: nil,
                               seconds: 25, surface: .app, handForm: .living(.livingBranch), motion: .live)
        #expect(MinuteHandPropDirector.resolve(for: branch, minuteDeg: 90, hourDeg: 300)?.prop == .laundry)
    }
}
