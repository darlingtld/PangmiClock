import ClockCore
import Foundation
import Testing
@testable import DialKit

@Suite("Characters that move the hands")
struct CompanionTests {
    static let utc = TimeZone(identifier: "UTC")!

    static let baseEpoch: TimeInterval = 1_798_450_140 // 2026-12-28 09:29:00 UTC
    static let baseMinute = Int(baseEpoch / 60)

    static func frame(at seconds: Double, motion: DialMotion = .live, wind: Double? = nil,
                      category: WeatherCategory? = .clear, freshness: Freshness = .fresh,
                      sunAltitude: Double = 20, moonIllumination: Double = 0.5,
                      preview: Bool = false, surface: DialSurface = .app, ink: DialInk = .fullColor,
                      seed: UInt64 = 42, anchorMinute: Int? = baseMinute,
                      excludedFirst: SecondHandActor? = nil, companionsEnabled: Bool = true,
                      ambientPhase: Double = 0, handForm: HandForm = .classic) -> DialFrame {
        let date = Date(timeIntervalSince1970: baseEpoch + seconds)
        let weather = WeatherFace(outfit: .content, prop: .none, band: .mild, category: category, temperature: 18,
                                  freshness: freshness, forecast: [], windSpeed: wind)
        let sky = SkyState(sunAltitude: sunAltitude, sunRising: true, sunHourAngle: 0, moonHourAngle: 6, moonAltitude: 10,
                           moonIllumination: moonIllumination, moonPhaseAngle: 90, moonBrightLimbZenithAngle: 0)
        return DialFrame(date: date, timeZone: utc, sky: sky, weather: weather, printing: nil, seconds: 0,
                         surface: surface, ink: ink, ambientPhase: ambientPhase, isPreview: preview,
                         handForm: handForm,
                         motion: motion, castSeed: seed, castAnchorMinute: anchorMinute,
                         castExcludedFirst: excludedFirst, companionsEnabled: companionsEnabled)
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

    @Test("Minute-Hand Movers stay strictly inside 56s..6.5s (57.2s..5.0s for mallet) and cross :59 -> :00")
    func minuteMoverSchedule() {
        #expect(MinuteMoverDirector.scheduledWindow(secondsIntoMinute: 30, minute: 29, mover: .sparrow) == nil)
        let arriving = MinuteMoverDirector.scheduledWindow(secondsIntoMinute: 57, minute: 29, mover: .treeFrog)
        #expect(arriving?.phase == .approaching && arriving?.targetMinute == 30)
        // Jump happens during 0s..0.9s while the mover is engaged on the hand.
        #expect(MinuteMoverDirector.scheduledWindow(secondsIntoMinute: 0.3, minute: 30, mover: .treeFrog)?.phase == .engaged)
        #expect(MinuteMoverDirector.scheduledWindow(secondsIntoMinute: 5, minute: 30, mover: .treeFrog)?.phase == .departing)
        #expect(MinuteMoverDirector.scheduledWindow(secondsIntoMinute: 7, minute: 30, mover: .treeFrog) == nil)
        #expect(MinuteMoverDirector.scheduledWindow(secondsIntoMinute: 57, minute: 59, mover: .sparrow)?.targetMinute == 0)

        // Watchmaker's Mallet uses the tighter 57.2s..5.0s horological window.
        #expect(MinuteMoverDirector.scheduledWindow(secondsIntoMinute: 56.5, minute: 14, mover: .watchmakerMallet) == nil)
        #expect(MinuteMoverDirector.scheduledWindow(secondsIntoMinute: 58.0, minute: 14, mover: .watchmakerMallet)?.phase == .approaching)
        #expect(MinuteMoverDirector.scheduledWindow(secondsIntoMinute: 5.5, minute: 15, mover: .watchmakerMallet) == nil)

        // Never overlaps 8s..11s Second-Hand Actor relay or 12s..50s Rim Cameo window.
        for s in stride(from: 7.0, through: 55.5, by: 1.5) {
            #expect(MinuteMoverDirector.resolve(for: Self.frame(at: s)) == nil)
        }
    }

    @Test("Minute-Hand Movers enforce 3-minute cooldown, show rich variety, and honor weather/quarter-hour boosts")
    func minuteMoverVarietyAndContext() {
        var daySeq: [MinuteHandMover] = []
        let dayFrame = Self.frame(at: 0, sunAltitude: 25, seed: 777)
        for m in 0..<120 {
            daySeq.append(MinuteMoverDirector.mover(forEpochMinute: Self.baseMinute + m, frame: dayFrame))
        }
        #expect(Set(daySeq).count >= 5)
        for i in 3..<daySeq.count {
            #expect(!daySeq[(i - 3)..<i].contains(daySeq[i]))
        }

        var nightSet: Set<MinuteHandMover> = []
        let nightFrame = Self.frame(at: 0, sunAltitude: -18, seed: 888)
        for m in 0..<60 {
            nightSet.insert(MinuteMoverDirector.mover(forEpochMinute: Self.baseMinute + m, frame: nightFrame))
        }
        #expect(nightSet.count >= 5)
        #expect(!nightSet.contains(.sparrow))
        #expect(!nightSet.contains(.monarchButterfly))

        // Rain elevates treeFrog + raindropPlop; snow elevates snowballPlop; quarter hours boost watchmakerMallet.
        let rainWeights = Dictionary(uniqueKeysWithValues: MinuteMoverDirector.eligibleWeights(
            for: Self.frame(at: 0, category: .rain, sunAltitude: 20), minuteOfHour: 7))
        #expect((rainWeights[.treeFrog] ?? 0) >= 3.0)
        #expect((rainWeights[.raindropPlop] ?? 0) >= 3.0)

        let snowWeights = Dictionary(uniqueKeysWithValues: MinuteMoverDirector.eligibleWeights(
            for: Self.frame(at: 0, category: .snow, sunAltitude: 10), minuteOfHour: 7))
        #expect((snowWeights[.snowballPlop] ?? 0) >= 3.5)
        #expect(snowWeights[.raindropPlop] == nil)

        let qtrWeights = Dictionary(uniqueKeysWithValues: MinuteMoverDirector.eligibleWeights(
            for: Self.frame(at: 0, sunAltitude: 20), minuteOfHour: 15))
        let offQtrWeights = Dictionary(uniqueKeysWithValues: MinuteMoverDirector.eligibleWeights(
            for: Self.frame(at: 0, sunAltitude: 20), minuteOfHour: 14))
        #expect((qtrWeights[.watchmakerMallet] ?? 0) > (offQtrWeights[.watchmakerMallet] ?? 0) * 5)
    }

    @Test("Minute-tip tap preview nudges live minute angle without moving settled angle and respects suppression")
    func minuteMoverTapPreviewAndSuppression() {
        let base = Self.frame(at: 25, motion: .live)
        let tap = MinuteMoverTapEvent(mover: .watchmakerMallet, elapsed: MinuteMoverTapEvent.impactTime + 0.08)
        let tapped = DialFrame(date: base.date, timeZone: base.timeZone, sky: base.sky, weather: base.weather,
                               printing: nil, seconds: 25, surface: .app, motion: .live,
                               castSeed: base.castSeed, castAnchorMinute: base.castAnchorMinute,
                               companionsEnabled: true, minuteTap: tap)

        let visit = MinuteMoverDirector.resolve(for: tapped)
        #expect(visit?.mover == .watchmakerMallet)
        #expect(visit?.phase == .engaged)
        #expect(visit?.isTapPreview == true)

        // Live angle receives a gentle damped micro-nudge while settled angle stays strictly exact.
        let liveDeg = tapped.handAngles(settled: false).minute
        let settledDeg = tapped.handAngles(settled: true).minute
        #expect(abs(settledDeg - 29 * 6) < 1e-6)
        #expect(abs(liveDeg - settledDeg) > 0.2 && abs(liveDeg - settledDeg) < 2.0)

        // Minute-tip hit test matches a point at 0.65R along minute 29 (174°) and misses the opposite side.
        let box = CGSize(width: 400, height: 400)
        let R = DialRenderer.dialRadius(in: box, surface: .app)
        let a = (29.0 * 6 - 90) * .pi / 180
        let onTip = CGPoint(x: 200 + R * 0.65 * cos(a), y: 200 + R * 0.65 * sin(a))
        let opposite = CGPoint(x: 200 - R * 0.65 * cos(a), y: 200 - R * 0.65 * sin(a))
        #expect(DialRenderer.isInsideMinuteTipHitTarget(onTip, in: box, frame: tapped))
        #expect(!DialRenderer.isInsideMinuteTipHitTarget(opposite, in: box, frame: tapped))

        // Suppressed on widgets, Reduce Motion, StandBy monochrome, preview scrub, and companions off.
        let suppressed: [DialFrame] = [
            Self.frame(at: 0.5, motion: .still),
            Self.frame(at: 0.5, motion: .snapshot, surface: .widgetFull),
            Self.frame(at: 0.5, motion: .live, ink: .monochrome),
            Self.frame(at: 0.5, motion: .live, preview: true),
            Self.frame(at: 0.5, motion: .live, companionsEnabled: false),
        ]
        for f in suppressed {
            #expect(MinuteMoverDirector.resolve(for: f) == nil)
        }
    }

    @Test("Same seed and frame resolve deterministically; wake exclusion never immediately repeats")
    func deterministicAndNoRepeat() {
        let f1 = Self.frame(at: 20, seed: 12345)
        let f2 = Self.frame(at: 20, seed: 12345)
        let c1 = SecondHandCast.resolve(for: f1)!
        let c2 = SecondHandCast.resolve(for: f2)!
        #expect(c1 == c2)
        #expect((2...4).contains(c1.shiftLengthMinutes))

        for seed: UInt64 in 1...40 {
            let excluded = SecondHandActor.residents[Int(seed) % SecondHandActor.residents.count]
            let cast = SecondHandCast.resolve(for: Self.frame(at: 20, seed: seed, excludedFirst: excluded))!
            #expect(cast.actor != excluded)
        }
    }

    @Test("Resident actors respect the 4-shift cooldown and shifts hand off cleanly at 8s..11s")
    func shiftCooldownAndRelay() {
        var seenShifts: [(index: Int, actor: SecondHandActor)] = []
        var sawHandoff = false
        for minOffset in 0..<60 {
            let castAtRelay = SecondHandCast.resolve(for: Self.frame(at: Double(minOffset * 60) + 9.5, seed: 9001))!
            if seenShifts.last?.index != castAtRelay.shiftIndex {
                seenShifts.append((castAtRelay.shiftIndex, castAtRelay.actor))
                if castAtRelay.shiftIndex > 0 {
                    #expect(castAtRelay.outgoing != nil)
                    #expect(castAtRelay.handoffProgress != nil)
                    #expect(castAtRelay.cameo == nil)
                    sawHandoff = true
                }
            }
        }
        #expect(sawHandoff)
        #expect(seenShifts.count >= 15)
        // Verify no resident repeats within its last 4 resident appearances.
        var recentResidents: [SecondHandActor] = []
        for (_, actor) in seenShifts where !actor.isRare {
            #expect(!recentResidents.suffix(4).contains(actor))
            recentResidents.append(actor)
        }
    }

    @Test("High wind or storm boosts Wind Cloud to ~50% share; offline falls back to full pool")
    func contextWeightingAndOffline() {
        var windHits = 0
        var otherHits = 0
        for seed: UInt64 in 1...400 {
            let f = Self.frame(at: 20, wind: 35, category: .storm, seed: seed)
            let actor = SecondHandCast.resolve(for: f)!.actor
            if actor == .wind { windHits += 1 } else { otherHits += 1 }
        }
        #expect(windHits > 140 && windHits < 260, "expected ~50% wind share, got \(windHits)/400")
        #expect(otherHits > 140)

        var offlineDayActors: Set<SecondHandActor> = []
        var offlineNightActors: Set<SecondHandActor> = []
        for seed: UInt64 in 1...500 {
            offlineDayActors.insert(SecondHandCast.resolve(for: Self.frame(at: 20, freshness: .unavailable, sunAltitude: 25, seed: seed))!.actor)
            offlineNightActors.insert(SecondHandCast.resolve(for: Self.frame(at: 20, freshness: .unavailable, sunAltitude: -15, seed: seed))!.actor)
        }
        #expect(Set(SecondHandActor.residents).isSubset(of: offlineDayActors))
        #expect(Set(SecondHandActor.allCases).isSubset(of: offlineNightActors))
    }

    @Test("Nocturnal rare tier holds ~10-12%, full moon boosts Jade Rabbit ~25%, day excludes Ghost/Comet")
    func rarityTiers() {
        var nightRares = 0
        var fullMoonRabbits = 0
        var dayGhostOrComet = 0
        for seed: UInt64 in 1...1000 {
            let nightActor = SecondHandCast.resolve(for: Self.frame(at: 20, sunAltitude: -15, moonIllumination: 0.4, seed: seed))!.actor
            if nightActor.isRare { nightRares += 1 }
            let fullActor = SecondHandCast.resolve(for: Self.frame(at: 20, sunAltitude: -15, moonIllumination: 0.98, seed: seed))!.actor
            if fullActor == .jadeRabbit { fullMoonRabbits += 1 }
            let dayActor = SecondHandCast.resolve(for: Self.frame(at: 20, sunAltitude: 30, seed: seed))!.actor
            if dayActor == .ghost || dayActor == .comet { dayGhostOrComet += 1 }
        }
        #expect(nightRares >= 75 && nightRares <= 155, "night rare count \(nightRares)/1000")
        #expect(fullMoonRabbits >= 190 && fullMoonRabbits <= 310, "full moon rabbit count \(fullMoonRabbits)/1000")
        #expect(dayGhostOrComet == 0)
    }

    @Test("Rim Cameos live strictly inside 12s..50s, respect spacing bounds, and never overlap bird or relay")
    func cameoBoundsAndSpacing() {
        var consec = 0
        var quiet = 0
        var firedCount = 0
        for m in 0..<120 {
            let fired = SecondHandCast.cameoFires(seed: 777, anchorMinute: Self.baseMinute, epochMinute: Self.baseMinute + m)
            if fired {
                firedCount += 1
                consec += 1
                quiet = 0
                #expect(consec <= 2)
            } else {
                quiet += 1
                consec = 0
                #expect(quiet <= 4)
            }
        }
        #expect(firedCount >= 25 && firedCount <= 75)

        // Never overlaps BirdVisit (56s..6.5s) or shift relay (8s..11s).
        for s in stride(from: 0.0, to: 60.0, by: 0.5) {
            if let ev = SecondHandCast.evaluateCameo(.cat, seconds: s, actor: .mouse, season: .winter, festival: nil, flinch: 0) {
                #expect(s >= 12.0 && s < 50.0)
                #expect(MinuteMoverDirector.scheduledWindow(secondsIntoMinute: s, minute: 0, mover: .sparrow) == nil)
                #expect(ev.opacity >= 0 && ev.opacity <= 1)
            }
        }
    }

    @Test("Stalking Cat never catches the mouse and moves smoothly around the rim")
    func catNeverCatches() {
        var last: Double?
        var minGap = Double.infinity
        for s in stride(from: 12.0, to: 40.0, by: 0.05) {
            let ev = SecondHandCast.evaluateCameo(.cat, seconds: s, actor: .mouse, season: .spring, festival: nil, flinch: 0)!
            let gap = ev.catGap!
            minGap = min(minGap, gap)
            if let last { #expect(abs(gap - last) < 0.8, "gap jumped at \(s) s") }
            last = gap
            #expect(ev.opacity >= 0 && ev.opacity <= 1)
        }
        #expect(abs(minGap - SecondHandCast.catClosestGap) < 0.1)
        let midPounce = SecondHandCast.evaluateCameo(.cat, seconds: 12 + 0.52 * 28, actor: .mouse, season: .spring, festival: nil, flinch: 0)!
        #expect(midPounce.catLeap > 0.9)
    }

    @Test("Suppression contract, storm lightning 0.3s flinch, localization, and legacy settings decode")
    func suppressionFlinchAndSettings() throws {
        #expect(SecondHandCast.resolve(for: Self.frame(at: 20, companionsEnabled: false)) == nil)
        #expect(SecondHandCast.resolve(for: Self.frame(at: 20, motion: .still)) == nil)
        #expect(SecondHandCast.resolve(for: Self.frame(at: 20, motion: .snapshot)) == nil)
        #expect(SecondHandCast.resolve(for: Self.frame(at: 20, preview: true)) == nil)
        #expect(SecondHandCast.resolve(for: Self.frame(at: 20, ink: .monochrome)) == nil)
        #expect(SecondHandCast.resolve(for: Self.frame(at: 20, surface: .widgetFull)) == nil)
        #expect(SecondHandCast.resolve(for: Self.frame(at: 20, surface: .widgetCompact)) == nil)

        // Lightning 0.3 s flinch fires only in .storm right after strike.
        let hit = SecondHandCast.resolve(for: Self.frame(at: 20, category: .storm, ambientPhase: 4.15))!
        #expect(hit.reaction.flinch > 0.8)
        let calm = SecondHandCast.resolve(for: Self.frame(at: 20, category: .storm, ambientPhase: 5.0))!
        #expect(calm.reaction.flinch == 0)
        let clear = SecondHandCast.resolve(for: Self.frame(at: 20, category: .clear, ambientPhase: 4.15))!
        #expect(clear.reaction.flinch == 0)

        // All 13 actors localized across EN, zh-Hans, zh-Hant.
        for actor in SecondHandActor.allCases {
            for lang in [DialLanguage.english, .simplifiedChinese, .traditionalChinese] {
                #expect(!actor.name(lang).isEmpty)
            }
        }

        // Legacy Settings JSON lacking companionsEnabled defaults to true.
        let legacyJSON = #"{"language":"en","alwaysDark":false,"strictBeijingTime":false,"lichunYearBoundary":false}"#
        let decoded = try JSONDecoder().decode(SharedPlaces.Settings.self, from: Data(legacyJSON.utf8))
        #expect(decoded.companionsEnabled == true)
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
        let stillA = still.handAngles()
        let stillPose = KeeperDirector.resolve(for: still, hourDeg: stillA.hour, minuteDeg: stillA.minute,
                                               secondDeg: 1.8, minuteNumber: stillA.minuteNumber)
        #expect(stillPose.vignette == nil && stillPose.hop == 0 && stillPose.liftedFoot == nil)
        let live = Self.frame(at: 0.3, motion: .live)
        let liveA = live.handAngles()
        let pose = KeeperDirector.resolve(for: live, hourDeg: liveA.hour, minuteDeg: liveA.minute,
                                          secondDeg: 1.8, minuteNumber: liveA.minuteNumber)
        #expect(pose.liftedFoot != nil && pose.bob < -0.05)
    }

    // MARK: Keeper Vignettes (spec §2.4, §6.5)

    @Test("KeeperDirector plays first-glance vignette within 2.5 s, stays deterministic, and enforces 3-cycle cooldown")
    func keeperPacingAndCooldown() {
        let fA = Self.frame(at: 2.5, seed: 2026)
        let fB = Self.frame(at: 2.5, seed: 2026)
        let pA = KeeperDirector.resolve(for: fA, hourDeg: 90, minuteDeg: 180, secondDeg: 15, minuteNumber: 29)
        let pB = KeeperDirector.resolve(for: fB, hourDeg: 90, minuteDeg: 180, secondDeg: 15, minuteNumber: 29)
        #expect(pA == pB)
        #expect(pA.vignette != nil)
        #expect(pA.envelope > 0.5)

        // Walk 300 seconds and verify consecutive vignettes obey the 3-cycle anti-repeat cooldown.
        var sequence: [KeeperVignette] = []
        var lastCycle: Int?
        for sec in stride(from: 1.8, to: 300.0, by: 0.5) {
            let f = Self.frame(at: sec, seed: 2026)
            let sched = KeeperDirector.resolveScheduledVignette(for: f)
            if let v = sched.vignette, sched.cycleIndex != lastCycle {
                #expect(!sequence.suffix(3).contains(v), "vignette \(v) repeated within 3 cycles")
                sequence.append(v)
                lastCycle = sched.cycleIndex
            }
        }
        #expect(sequence.count >= 12)
    }

    @Test("Keeper prop coexistence: umbrella blocks two-handed props, storm blocks leisure, offline keeps 12 vignettes")
    func keeperPropCoexistenceAndOffline() {
        let rainDate = Date(timeIntervalSince1970: Self.baseEpoch + 10)
        let skyDay = SkyState(sunAltitude: 25, sunRising: true, sunHourAngle: 0, moonHourAngle: 6, moonAltitude: 0,
                              moonIllumination: 0.5, moonPhaseAngle: 90, moonBrightLimbZenithAngle: 0)
        let skyNight = SkyState(sunAltitude: -15, sunRising: false, sunHourAngle: 0, moonHourAngle: 6, moonAltitude: 20,
                                moonIllumination: 0.5, moonPhaseAngle: 90, moonBrightLimbZenithAngle: 0)

        let rainWeather = WeatherFace(outfit: .bundled, prop: .umbrella, band: .cool, category: .rain, temperature: 10,
                                      freshness: .fresh, forecast: [], windSpeed: 10)
        let rainFrame = DialFrame(date: rainDate, timeZone: Self.utc, sky: skyDay, weather: rainWeather, printing: nil,
                                  seconds: 10, surface: .app, motion: .live, castSeed: 7, castAnchorMinute: Self.baseMinute)
        let rainPool = Set(KeeperDirector.eligibleVignettes(for: rainFrame).map(\.0))
        #expect(rainPool.contains(.rainPlay))
        #expect(!rainPool.contains(.warmCup))
        #expect(!rainPool.contains(.spyglass))

        let stormWeather = WeatherFace(outfit: .bundled, prop: .umbrellaInsideOut, band: .cool, category: .storm,
                                       temperature: 10, freshness: .fresh, forecast: [], windSpeed: 40)
        let stormFrame = DialFrame(date: rainDate, timeZone: Self.utc, sky: skyDay, weather: stormWeather, printing: nil,
                                   seconds: 10, surface: .app, motion: .live, castSeed: 7, castAnchorMinute: Self.baseMinute)
        #expect(KeeperDirector.eligibleVignettes(for: stormFrame).isEmpty)

        // Offline gray vest keeps all 8 non-weather vignettes across day & night (+ :00 hatTip).
        let offNight = DialFrame(date: rainDate, timeZone: Self.utc, sky: skyNight, weather: .offline, printing: nil,
                                 seconds: 10, surface: .app, motion: .live, castSeed: 7, castAnchorMinute: Self.baseMinute)
        let offPool = Set(KeeperDirector.eligibleVignettes(for: offNight).map(\.0))
        #expect(offPool == Set<KeeperVignette>([
            .sitSwing, .stretch, .dance, .peer,
            .peekBehind, .sing, .boredSleep, .readBook,
            .spyglass, .doze, .stargaze,
        ]))
    }

    @Test("Keeper 6-level preemption: lightning > direct tap > :00 hat tip > step > vignette")
    func keeperPreemptionStack() {
        // Priority 3: Top-of-hour :00 Hat Tip (minuteNumber == 0, s < 2.5)
        let topFrame = Self.frame(at: 1.0, seed: 42)
        let topPose = KeeperDirector.resolve(for: topFrame, hourDeg: 90, minuteDeg: 0, secondDeg: 6, minuteNumber: 0)
        #expect(topPose.vignette == .hatTip)
        #expect(topPose.envelope > 0.5)

        // Priority 2: Direct tap overrides :00 Hat Tip and plays bounce + requested vignette
        var tapFrame = topFrame
        tapFrame.keeperTap = KeeperTapEvent(vignette: .sitSwing, bounce: 0.5, elapsed: 0.4)
        let tapPose = KeeperDirector.resolve(for: tapFrame, hourDeg: 90, minuteDeg: 0, secondDeg: 6, minuteNumber: 0)
        #expect(tapPose.vignette == .sitSwing)
        #expect(tapPose.tapBounce == 0.5)
        #expect(tapPose.hop >= 0.15)

        // Priority 4: Every-minute step (0s..0.9s on non-zero minute)
        let stepFrame = Self.frame(at: 0.4, seed: 42)
        let stepPose = KeeperDirector.resolve(for: stepFrame, hourDeg: 90, minuteDeg: 174, secondDeg: 2.4, minuteNumber: 29)
        #expect(stepPose.vignette == nil)
        #expect(stepPose.liftedFoot == 1)
        #expect(stepPose.hop > 0.05)

        // Priority 1: Thunderstorm lightning 0.3 s startle overlays flinch
        let stormFrame = Self.frame(at: 15.0, category: .storm, ambientPhase: 4.15)
        let stormPose = KeeperDirector.resolve(for: stormFrame, hourDeg: 90, minuteDeg: 174, secondDeg: 90, minuteNumber: 29)
        #expect(stormPose.flinch > 0.8)
    }

    @Test("Widget snapshots vary across entries; StandBy mono, disabled companions, .still, and preview stay calm")
    func keeperWidgetsAndSuppression() {
        var snapshotVignettes: Set<KeeperVignette> = []
        for entry in 0..<24 {
            let f = Self.frame(at: 20, motion: .snapshot, surface: .widgetFull, seed: 99, ambientPhase: Double(entry))
            let pose = KeeperDirector.resolve(for: f, hourDeg: 90, minuteDeg: 180, secondDeg: 0, minuteNumber: 29)
            if let v = pose.vignette { snapshotVignettes.insert(v) }
            #expect(pose.vignette != .hatTip)
        }
        #expect(snapshotVignettes.count >= 3)

        let suppressedFrames = [
            Self.frame(at: 2.5, companionsEnabled: false),
            Self.frame(at: 2.5, motion: .still),
            Self.frame(at: 2.5, preview: true),
            Self.frame(at: 2.5, ink: .monochrome),
        ]
        for f in suppressedFrames {
            let p = KeeperDirector.resolve(for: f, hourDeg: 90, minuteDeg: 180, secondDeg: 15, minuteNumber: 29)
            #expect(p.vignette == nil)
            #expect(p.sit == 0)
            #expect(p.envelope == 0)
        }
    }

    @Test("Artistic rim reserves outer halo margin on app surface while keeping widgets edge-to-edge")
    func artisticRimGeometryAndBezelScrub() {
        let box = CGSize(width: 400, height: 400)
        let appR = DialRenderer.dialRadius(in: box, surface: .app)
        let widgetR = DialRenderer.dialRadius(in: box, surface: .widgetFull)
        #expect(appR * 1.11 <= 200.0)
        #expect(widgetR == 200.0)

        let hit = DialRenderer.keeperHitTarget(in: box, hourDeg: 0, surface: .app)
        #expect(hit.radius >= 26)
        #expect(abs(hit.center.x - 200) < 0.01)

        var clamped = Self.frame(at: 10)
        clamped = DialFrame(date: clamped.date, timeZone: clamped.timeZone, sky: clamped.sky,
                            weather: clamped.weather, printing: nil, seconds: 10, surface: .app,
                            bezelRotation: 45, scrubPulse: 2.5)
        #expect(clamped.bezelRotation == 45)
        #expect(clamped.scrubPulse == 1.0)
    }

    @Test("Keeper Carriage anchors at 0.38R/0.34R with unobstructed Hour Hand tip and bounded gravity pendulum")
    func keeperCarriageGeometryAndPendulum() {
        // Exposed pointer tip extends well past the Carriage anchor on both full dials and compact widgets.
        #expect(DialLayout.keeperAnchor == 0.38)
        #expect(DialLayout.keeperAnchorCompact == 0.34)
        #expect(HandPainter.length(.hour, compact: false) == 0.56)
        #expect(HandPainter.length(.hour, compact: true) == 0.60)
        #expect(HandPainter.length(.hour, compact: false) > DialLayout.keeperAnchor + 0.15)
        #expect(HandPainter.length(.hour, compact: true) > DialLayout.keeperAnchorCompact + 0.20)

        let base = Self.frame(at: 10)
        let calmPose = KeeperPose.rest
        let maxPendulum = 14.0 * .pi / 180.0 + 0.0001

        // Live steady ticking stays within calm ±0.85° breathing sway.
        let calmAngle = KeeperCarriage.pendulumAngle(for: base, pose: calmPose, mono: false)
        #expect(abs(calmAngle) <= 0.85 * .pi / 180.0)

        // Active bezel scrubbing stays bounded within ±14°.
        for deg in stride(from: 0.0, through: 360.0, by: 15.0) {
            let scrubbed = DialFrame(date: base.date, timeZone: base.timeZone, sky: base.sky,
                                     weather: base.weather, printing: nil, seconds: 10,
                                     surface: .app, ambientPhase: 4.2, motion: .live,
                                     bezelRotation: deg, scrubPulse: 1.0)
            let ang = KeeperCarriage.pendulumAngle(for: scrubbed, pose: calmPose, mono: false)
            #expect(abs(ang) <= maxPendulum)
        }

        // .still, .snapshot, and StandBy mono lock pendulum strictly to 0.
        let stillFrame = DialFrame(date: base.date, timeZone: base.timeZone, sky: base.sky,
                                   weather: base.weather, printing: nil, seconds: 10,
                                   surface: .app, ambientPhase: 4.2, motion: .still,
                                   bezelRotation: 90, scrubPulse: 1.0)
        let snapFrame = DialFrame(date: base.date, timeZone: base.timeZone, sky: base.sky,
                                  weather: base.weather, printing: nil, seconds: 10,
                                  surface: .widgetFull, ambientPhase: 4.2, motion: .snapshot,
                                  bezelRotation: 90, scrubPulse: 1.0)
        #expect(KeeperCarriage.pendulumAngle(for: stillFrame, pose: calmPose, mono: false) == 0)
        #expect(KeeperCarriage.pendulumAngle(for: snapFrame, pose: calmPose, mono: false) == 0)
        #expect(KeeperCarriage.pendulumAngle(for: base, pose: calmPose, mono: true) == 0)

        // Tap dip responds smoothly and zeroes on mono.
        var tapPose = KeeperPose.rest
        tapPose.tapBounce = 0.25
        #expect(KeeperCarriage.tapDip(pose: tapPose, mono: false) > 0)
        #expect(KeeperCarriage.tapDip(pose: tapPose, mono: true) == 0)
    }

    @Test("HourHandResident rotates across all 5 residents, avoids back-to-back non-Keeper repeats, and honors override")
    func hourHandResidentRotation() {
        var seen: Set<HourHandResident> = []
        var prev: HourHandResident? = nil
        for h in 0..<120 {
            let r = HourHandResident.resolve(epochHour: 500_000 + h, seed: 4242)
            seen.insert(r)
            if let prev, prev != .keeper {
                #expect(r != prev)
            }
            prev = r
        }
        #expect(seen == Set(HourHandResident.allCases))
        #expect(HourHandResident.keeper.next == .pangmiCat)

        let base = Self.frame(at: 10)
        let overridden = DialFrame(date: base.date, timeZone: base.timeZone, sky: base.sky, weather: base.weather,
                                   printing: nil, seconds: 10, surface: .app, residentOverride: .pangmiCat)
        #expect(HourHandResident.resolve(for: overridden) == .pangmiCat)
    }

    private static func wxFrame(at s: Double, category: WeatherCategory, sunAltitude: Double,
                                temp: Double, feels: Double, wind: Double = 8) -> DialFrame {
        let base = Self.frame(at: s, wind: wind, category: category, sunAltitude: sunAltitude)
        let wx = WeatherFace(outfit: KeeperOutfit(feelsLike: feels),
                             prop: KeeperProp(category: category, temperature: feels),
                             band: ThermalBand(feelsLike: feels),
                             category: category, temperature: temp, feelsLike: feels,
                             freshness: .fresh, forecast: [], windSpeed: wind)
        return DialFrame(date: base.date, timeZone: base.timeZone, sky: base.sky, weather: wx,
                         printing: nil, seconds: s, surface: .app, motion: .live,
                         castSeed: base.castSeed, castAnchorMinute: base.castAnchorMinute,
                         companionsEnabled: true)
    }

    @Test("New personified moods: peekBehind excludes snowman/umbrella; boredSleep & sing available in daytime")
    func personifiedMoodEligibility() {
        let sunnyDay = Self.wxFrame(at: 20, category: .clear, sunAltitude: 30, temp: 20, feels: 20)
        let sunnyWeights = Dictionary(uniqueKeysWithValues: KeeperDirector.eligibleVignettes(for: sunnyDay))
        #expect((sunnyWeights[.sing] ?? 0) >= 2.5)
        #expect((sunnyWeights[.peekBehind] ?? 0) >= 2.0)
        #expect(sunnyWeights[.boredSleep] != nil)
        #expect(sunnyWeights[.readBook] != nil)

        let freezing = Self.wxFrame(at: 20, category: .snow, sunAltitude: 10, temp: -8, feels: -9)
        let snowWeights = Dictionary(uniqueKeysWithValues: KeeperDirector.eligibleVignettes(for: freezing))
        #expect(snowWeights[.peekBehind] == nil)

        let rainy = Self.wxFrame(at: 20, category: .rain, sunAltitude: 20, temp: 12, feels: 11)
        let rainWeights = Dictionary(uniqueKeysWithValues: KeeperDirector.eligibleVignettes(for: rainy))
        #expect(rainWeights[.peekBehind] == nil)
        #expect(rainWeights[.readBook] == nil)
        #expect(!KeeperVignette.peekBehind.isWidgetFriendly)
    }

    @Test("Minute-Hand Living Props gate on weather, non-vertical angles, 7s..55s window, crossing, and printing clearance")
    func minuteHandLivingPropsRules() {
        let sunny = Self.wxFrame(at: 25, category: .clear, sunAltitude: 32, temp: 22, feels: 22)
        // Horizontal minute hand (90° = 15 min) far from hour hand (300°): full sunny laundry with 3 garments.
        let horiz = MinuteHandPropDirector.resolve(for: sunny, minuteDeg: 90, hourDeg: 300)
        #expect(horiz?.prop == .laundry)
        #expect((horiz?.alpha ?? 0) > 0.99)
        #expect(horiz?.garments.count == 3)
        #expect(Set(horiz?.garments ?? []).count == 3)

        // Vertical minute hand (0° / 180°): strictly hidden so laundry never slides down vertical blade!
        #expect(MinuteHandPropDirector.resolve(for: sunny, minuteDeg: 0, hourDeg: 300) == nil)
        #expect(MinuteHandPropDirector.resolve(for: sunny, minuteDeg: 180, hourDeg: 300) == nil)

        // Minute-jump exclusion window (56s..6.5s) and Hour-Hand crossing (< 18°): strictly hidden!
        #expect(MinuteHandPropDirector.resolve(for: Self.wxFrame(at: 3, category: .clear, sunAltitude: 32, temp: 22, feels: 22),
                                               minuteDeg: 90, hourDeg: 300) == nil)
        #expect(MinuteHandPropDirector.resolve(for: Self.wxFrame(at: 57, category: .clear, sunAltitude: 32, temp: 22, feels: 22),
                                               minuteDeg: 90, hourDeg: 300) == nil)
        #expect(MinuteHandPropDirector.resolve(for: sunny, minuteDeg: 90, hourDeg: 98) == nil)

        // Weather selection matrix: rain -> rainBeads, dusk -> duskLantern, windy overcast -> windChime, storm/snow -> nil.
        let rain = Self.wxFrame(at: 25, category: .rain, sunAltitude: 20, temp: 12, feels: 11)
        #expect(MinuteHandPropDirector.resolve(for: rain, minuteDeg: 90, hourDeg: 300)?.prop == .rainBeads)

        let dusk = Self.wxFrame(at: 25, category: .clear, sunAltitude: -8, temp: 14, feels: 14)
        #expect(MinuteHandPropDirector.resolve(for: dusk, minuteDeg: 90, hourDeg: 300)?.prop == .duskLantern)

        let breezy = Self.wxFrame(at: 25, category: .overcast, sunAltitude: 24, temp: 17, feels: 16, wind: 18)
        #expect(MinuteHandPropDirector.resolve(for: breezy, minuteDeg: 90, hourDeg: 300)?.prop == .windChime)

        let calmSnow = Self.wxFrame(at: 25, category: .snow, sunAltitude: 10, temp: -4, feels: -6, wind: 6)
        #expect(MinuteHandPropDirector.resolve(for: calmSnow, minuteDeg: 90, hourDeg: 300)?.prop == .frostIcicles)

        let blizzard = Self.wxFrame(at: 25, category: .snow, sunAltitude: 10, temp: -12, feels: -20, wind: 45)
        #expect(MinuteHandPropDirector.resolve(for: blizzard, minuteDeg: 90, hourDeg: 300) == nil)

        let sunnyGale = Self.wxFrame(at: 25, category: .clear, sunAltitude: 32, temp: 18, feels: 13, wind: 52)
        #expect(MinuteHandPropDirector.resolve(for: sunnyGale, minuteDeg: 90, hourDeg: 300) == nil)

        let storm = Self.wxFrame(at: 25, category: .storm, sunAltitude: 18, temp: 16, feels: 15)
        #expect(MinuteHandPropDirector.resolve(for: storm, minuteDeg: 90, hourDeg: 300) == nil)

        // Printing rect collision hides the prop cleanly.
        let blockRightOnPin = CGRect(x: 240, y: 195, width: 90, height: 40)
        #expect(MinuteHandPropDirector.resolve(for: sunny, minuteDeg: 90, hourDeg: 300,
                                               C: CGPoint(x: 200, y: 200), R: 180,
                                               printingRect: blockRightOnPin) == nil)
    }
}
