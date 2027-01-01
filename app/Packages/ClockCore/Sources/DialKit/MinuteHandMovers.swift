import ClockCore
import Foundation
import SwiftUI

// MARK: Minute-Hand Movers Domain Model & Director (spec §2.4)

/// Physical delivery archetype by which a Minute-Hand Mover triggers the `:00` minute jump.
public enum MinuteMoverArchetype: Sendable, Equatable {
    /// Flies or glides in from outer rim `0.90R`, lands on `0.68R`, rides the bounce, then flies off.
    case skySwoop
    /// Coils on the previous minute's Chapter Ring mark (`0.84R`), leaps to `0.68R` at `:00`, then hops off.
    case batonLeap
    /// Descends vertically in gravity space from `+0.24R` above the tip, impacts `0.70R` at `:00`, then dissipates.
    case skyDrop
    /// Sweeps along the counter-clockwise tangent (`tipDeg - 38° -> tipDeg`), pushes the blade, swirls, curls away.
    case breezePush
    /// Materializes beside `tipDeg - 14°`, cocks back, taps the tip at `:00` with an acoustic ring ripple, then fades.
    case horologicalStrike
}

/// The 13 creatures, natural forces, and horological miniatures that drive the Minute Hand jump (spec §2.4).
public enum MinuteHandMover: String, CaseIterable, Sendable, Equatable, Hashable {
    // Sky Swoop (5)
    case sparrow
    case owl
    case flyingSquirrel
    case origamiCrane
    case monarchButterfly
    // Baton Leap (2)
    case treeFrog
    case clockworkCricket
    // Sky Drop (3)
    case raindropPlop
    case snowballPlop
    case starSpark
    // Breeze Push (2)
    case dandelionSeed
    case seasonalSwirl
    // Horological Strike (1)
    case watchmakerMallet

    public var archetype: MinuteMoverArchetype {
        switch self {
        case .sparrow, .owl, .flyingSquirrel, .origamiCrane, .monarchButterfly: .skySwoop
        case .treeFrog, .clockworkCricket: .batonLeap
        case .raindropPlop, .snowballPlop, .starSpark: .skyDrop
        case .dandelionSeed, .seasonalSwirl: .breezePush
        case .watchmakerMallet: .horologicalStrike
        }
    }

    public func name(_ language: DialLanguage) -> String {
        let (en, hans, hant): (String, String, String) = switch self {
        case .sparrow: ("Tree Sparrow", "树麻雀", "樹麻雀")
        case .owl: ("Little Owl", "小猫头鹰", "小貓頭鷹")
        case .flyingSquirrel: ("Flying Squirrel", "松果飞鼠", "松果飛鼠")
        case .origamiCrane: ("Origami Crane", "折纸仙鹤", "摺紙仙鶴")
        case .monarchButterfly: ("Monarch Butterfly", "帝王蝶", "帝王蝶")
        case .treeFrog: ("Rain Tree Frog", "青雨蛙", "青雨蛙")
        case .clockworkCricket: ("Brass Cricket", "发条小蟋蟀", "發條小蟋蟀")
        case .raindropPlop: ("Heavy Raindrop", "饱满雨珠", "飽滿雨珠")
        case .snowballPlop: ("Puff Snowball", "蓬松雪团", "蓬鬆雪團")
        case .starSpark: ("Falling Starlight", "坠落星芒", "墜落星芒")
        case .dandelionSeed: ("Dandelion Parachute", "蒲公英伞籽", "蒲公英傘籽")
        case .seasonalSwirl: ("Seasonal Leaf Gust", "四时风叶", "四時風葉")
        case .watchmakerMallet: ("Watchmaker's Mallet", "制表师小铜锤", "製錶師小銅錘")
        }
        switch language {
        case .english: return en
        case .simplifiedChinese: return hans
        case .traditionalChinese: return hant
        }
    }
}

/// Active live preview visit summoned by tapping the Minute Hand outer shaft or pressing `m` (spec §6.5).
public struct MinuteMoverTapEvent: Sendable, Equatable {
    public var mover: MinuteHandMover
    /// Elapsed seconds since the tap (`0..<duration`).
    public var elapsed: Double

    public static let duration: Double = 4.2
    public static let impactTime: Double = 1.4

    public init(mover: MinuteHandMover, elapsed: Double) {
        self.mover = mover
        self.elapsed = max(0, elapsed)
    }
}

/// Resolved Minute-Hand Mover visit for one frame (scheduled `:00` jump or live minute-tip tap preview).
public struct MinuteMoverVisit: Sendable, Equatable {
    public enum Phase: Sendable, Equatable { case approaching, engaged, departing }

    public var mover: MinuteHandMover
    public var archetype: MinuteMoverArchetype
    public var phase: Phase
    /// 0..<1 progress through the active phase.
    public var progress: Double
    /// The civil minute (`0..<60`) the hand lands on (or sits on during a tap preview).
    public var targetMinute: Int
    public var isTapPreview: Bool
}

/// Pure, deterministic director selecting and scheduling the 13 Minute-Hand Movers (spec §2.4).
public enum MinuteMoverDirector {
    static let standardArrive: Double = 4.0
    static let standardEngage: Double = 3.5
    static let standardDepart: Double = 3.0

    static let malletArrive: Double = 2.8
    static let malletEngage: Double = 3.2
    static let malletDepart: Double = 1.8

    private static let seedMask: UInt64 = 0x4D49_4E56 // "MINV"

    /// Scheduled minute-boundary phase window for a given mover. Strictly inside `56s..6.5s`.
    public static func scheduledWindow(secondsIntoMinute s: Double, minute: Int, mover: MinuteHandMover)
        -> (phase: MinuteMoverVisit.Phase, progress: Double, targetMinute: Int)?
    {
        let arrive = mover.archetype == .horologicalStrike ? malletArrive : standardArrive
        let engage = mover.archetype == .horologicalStrike ? malletEngage : standardEngage
        let depart = mover.archetype == .horologicalStrike ? malletDepart : standardDepart

        if s >= 60.0 - arrive {
            return (.approaching, min(0.9999, max(0, (s - (60.0 - arrive)) / arrive)), (minute + 1) % 60)
        }
        if s >= 0 && s < engage {
            return (.engaged, min(0.9999, max(0, s / engage)), minute)
        }
        if s >= engage && s < engage + depart {
            return (.departing, min(0.9999, max(0, (s - engage) / depart)), minute)
        }
        return nil
    }

    private struct MoverCacheKey: Hashable {
        let targetEpochMinute: Int
        let seed: UInt64
        let anchor: Int?
        let night: Bool
        let sunLow: Bool
        let offline: Bool
        let category: WeatherCategory?
        let feelsCoolButterfly: Bool
        let feelsFrogCold: Bool
        let feelsFreezing: Bool
        let windMid: Bool
        let windHigh: Bool
        let windyPlus: Bool
        let severe: Bool
        let clearSky: Bool
        let dry: Bool
        let dustAny: Bool
        let dustHeavy: Bool
        let moonExtreme: Bool
        let season: DialSeason
        let hasFestival: Bool
        let handStyle: HandStyle
    }

    private static let moverCache = LockedBox<[MoverCacheKey: MinuteHandMover]>([:])

    /// Context-eligible movers and their positive weights for `frame` at civil minute `minuteOfHour`.
    public static func eligibleWeights(for frame: DialFrame, minuteOfHour: Int) -> [(MinuteHandMover, Double)] {
        eligibleWeights(
            for: frame,
            minuteOfHour: minuteOfHour,
            season: DialSeason.at(frame.date),
            hasFestival: DialFestival.at(frame.date, timeZone: frame.timeZone) != nil
        )
    }

    private static func eligibleWeights(for frame: DialFrame, minuteOfHour: Int,
                                        season: DialSeason, hasFestival: Bool) -> [(MinuteHandMover, Double)] {
        let night = frame.isNight
        let wx = frame.weather
        let offline = wx.freshness == .unavailable
        let atm = wx.atmosphere
        let cat = offline ? nil : wx.category
        let feels = offline ? nil : wx.feelsLike
        let wind = offline ? 0.0 : (wx.windSpeed ?? 0.0)
        let windyPlus = !offline && atm.isWindyOrStronger
        let severe = !offline && atm.isSevereHazard(category: cat)
        let clearSky = offline || atm.isClearSkyVisibility(category: cat)
        let dry = offline || (atm.precipitation.phase == .none && cat != .rain && cat != .snow && cat != .storm)
        let dustAny = !offline && atm.airQuality.dustTier != nil
        let dustHeavy = !offline && atm.airQuality.dustTier == .heavy
        let hail = !offline && atm.precipitation.phase == .hail
        let isQuarter = ((minuteOfHour % 15) + 15) % 15 == 0

        var out: [(MinuteHandMover, Double)] = []
        out.reserveCapacity(MinuteHandMover.allCases.count)

        for mover in MinuteHandMover.allCases {
            switch mover {
            case .sparrow:
                guard !night, !severe else { continue }
                let clearish = cat == .clear || cat == .partlyCloudy
                out.append((mover, clearish ? 2.2 : 1.0))

            case .owl:
                guard night, !severe else { continue }
                out.append((mover, cat == .clear ? 2.4 : 1.0))

            case .flyingSquirrel:
                guard night, !severe else { continue }
                out.append((mover, (season == .autumn || season == .winter) ? 2.4 : 1.0))

            case .origamiCrane:
                guard !severe else { continue }
                out.append((mover, hasFestival ? 2.6 : 1.0))

            case .monarchButterfly:
                let sunnySky = offline || cat == .clear || cat == .partlyCloudy
                guard !night, sunnySky, dry, (feels ?? 18) >= 12, !windyPlus, !dustAny else { continue }
                out.append((mover, (season == .spring || season == .summer) ? 2.8 : 1.0))

            case .treeFrog:
                guard cat != .snow, cat != .storm, !hail, !dustHeavy, (feels ?? 15) >= 4 else { continue }
                let wet = cat == .rain || cat == .mist || season == .summer
                out.append((mover, wet ? 3.0 : 1.0))

            case .clockworkCricket:
                let boost = season == .autumn || frame.handStyle == .observatory || frame.handStyle == .artDeco
                out.append((mover, boost ? 2.4 : 1.0))

            case .raindropPlop:
                guard cat != .snow else { continue }
                let wet = cat == .rain || cat == .storm || cat == .mist
                guard wet || offline else { continue }
                out.append((mover, wet ? 3.2 : 0.4))

            case .snowballPlop:
                let snowy = cat == .snow
                let frosty = (feels ?? 15) <= 2
                let offlineWinter = offline && season == .winter
                guard snowy || frosty || offlineWinter else { continue }
                let w = snowy ? 3.5 : (frosty ? 2.6 : 1.2)
                out.append((mover, w))

            case .starSpark:
                guard night, clearSky else { continue }
                let moonBoost = frame.sky.moonIllumination >= 0.9 || frame.sky.moonIllumination <= 0.1
                out.append((mover, (cat == .clear || moonBoost) ? 2.8 : 1.0))

            case .dandelionSeed:
                guard frame.sky.sunAltitude > -6, dry, !dustHeavy, cat != .snow, cat != .storm else { continue }
                let boost = wind >= 12 || season == .spring || season == .summer
                out.append((mover, boost ? 2.6 : 1.0))

            case .seasonalSwirl:
                let boost = wind >= 15 || cat == .storm || severe
                out.append((mover, boost ? 2.8 : 1.0))

            case .watchmakerMallet:
                out.append((mover, isQuarter ? 4.5 : 0.7))
            }
        }
        return out.isEmpty ? [(.watchmakerMallet, 1.0)] : out
    }

    /// Deterministically resolves the mover assigned to `targetEpochMinute` with a 3-minute anti-repeat cooldown.
    public static func mover(forEpochMinute targetEpochMinute: Int, frame: DialFrame) -> MinuteHandMover {
        let season = DialSeason.at(frame.date)
        let hasFestival = DialFestival.at(frame.date, timeZone: frame.timeZone) != nil
        let wx = frame.weather
        let offline = wx.freshness == .unavailable
        let feels = offline ? nil : wx.feelsLike
        let wind = offline ? 0.0 : (wx.windSpeed ?? 0.0)
        let atm = wx.atmosphere
        let cat = offline ? nil : wx.category
        let cacheKey = MoverCacheKey(
            targetEpochMinute: targetEpochMinute,
            seed: frame.castSeed,
            anchor: frame.castAnchorMinute,
            night: frame.isNight,
            sunLow: frame.sky.sunAltitude <= -6,
            offline: offline,
            category: cat,
            feelsCoolButterfly: (feels ?? 18) < 12,
            feelsFrogCold: (feels ?? 15) < 4,
            feelsFreezing: (feels ?? 15) <= 2,
            windMid: wind >= 12,
            windHigh: wind >= 15,
            windyPlus: !offline && atm.isWindyOrStronger,
            severe: !offline && atm.isSevereHazard(category: cat),
            clearSky: offline || atm.isClearSkyVisibility(category: cat),
            dry: offline || (atm.precipitation.phase == .none && cat != .rain && cat != .snow && cat != .storm),
            dustAny: !offline && atm.airQuality.dustTier != nil,
            dustHeavy: !offline && atm.airQuality.dustTier == .heavy,
            moonExtreme: frame.sky.moonIllumination >= 0.9 || frame.sky.moonIllumination <= 0.1,
            season: season,
            hasFestival: hasFestival,
            handStyle: frame.handStyle
        )
        if let hit = moverCache.withLock({ $0[cacheKey] }) {
            return hit
        }

        let dayFloor = targetEpochMinute - ((targetEpochMinute % 1440) + 1440) % 1440
        let rawAnchor = frame.castAnchorMinute ?? dayFloor
        let start = max(min(rawAnchor, targetEpochMinute), targetEpochMinute - 24)
        let seed = frame.castSeed ^ seedMask

        // Precompute the two weight tables once (quarter-hour vs ordinary minute) outside the 25-step loop.
        let ordinaryWeights = eligibleWeights(for: frame, minuteOfHour: 1, season: season, hasFestival: hasFestival)
        let quarterWeights = eligibleWeights(for: frame, minuteOfHour: 0, season: season, hasFestival: hasFestival)

        var recent: [MinuteHandMover] = []
        recent.reserveCapacity(4)
        var picked: MinuteHandMover = .sparrow

        for m in start...targetEpochMinute {
            let isQuarter = ((m % 15) + 15) % 15 == 0
            let all = isQuarter ? quarterWeights : ordinaryWeights
            let filtered = all.filter { !recent.contains($0.0) }
            let pool = filtered.isEmpty ? all : filtered
            let r = SecondHandCast.rand01(seed: seed, channel: UInt64(bitPattern: Int64(m)) &* 31 &+ 7)
            picked = weightedPick(pool, r: r)
            recent.append(picked)
            if recent.count > 3 { recent.removeFirst() }
        }

        let result = picked
        moverCache.withLock { cache in
            if cache.count >= 64 { cache.removeAll(keepingCapacity: true) }
            cache[cacheKey] = result
        }
        return result
    }

    /// Picks a fresh mover for a live minute-tip tap preview, excluding `current`.
    public static func nextTapMover(excluding current: MinuteHandMover?, seed: UInt64, step: Int,
                                    frame: DialFrame) -> MinuteHandMover {
        let minuteOfHour = frame.handAngles(settled: true).minuteNumber
        let all = eligibleWeights(for: frame, minuteOfHour: minuteOfHour)
        let pool = all.filter { $0.0 != current }
        let effective = pool.isEmpty ? all : pool
        let r = SecondHandCast.rand01(seed: seed ^ 0x5441_504D, channel: UInt64(step) &* 29 &+ 11)
        return weightedPick(effective, r: r)
    }

    /// Resolves the active Minute-Hand Mover visit for `frame`, or `nil` when away or suppressed.
    public static func resolve(for frame: DialFrame) -> MinuteMoverVisit? {
        guard frame.companionsEnabled,
              frame.surface == .app,
              frame.motion == .live,
              frame.ink == .fullColor,
              !frame.isPreview else { return nil }

        // 1. Live minute-tip tap preview takes immediate precedence.
        if let tap = frame.minuteTap, tap.elapsed >= 0, tap.elapsed < MinuteMoverTapEvent.duration {
            let targetMinute = frame.handAngles(settled: true).minuteNumber
            let t = tap.elapsed
            let phase: MinuteMoverVisit.Phase
            let progress: Double
            if t < MinuteMoverTapEvent.impactTime {
                phase = .approaching
                progress = t / MinuteMoverTapEvent.impactTime
            } else if t < 2.9 {
                phase = .engaged
                progress = (t - MinuteMoverTapEvent.impactTime) / (2.9 - MinuteMoverTapEvent.impactTime)
            } else {
                phase = .departing
                progress = (t - 2.9) / (MinuteMoverTapEvent.duration - 2.9)
            }
            return MinuteMoverVisit(
                mover: tap.mover,
                archetype: tap.mover.archetype,
                phase: phase,
                progress: min(0.9999, max(0, progress)),
                targetMinute: targetMinute,
                isTapPreview: true
            )
        }

        // 2. Scheduled minute-boundary jump window (strictly inside 56s..6.5s).
        let s = frame.secondsIntoMinute
        guard s >= 60.0 - standardArrive || s < standardEngage + standardDepart else { return nil }

        let epochMinute = Int(floor(frame.date.timeIntervalSince1970 / 60.0))
        let targetEpoch = s >= 60.0 - standardArrive ? epochMinute + 1 : epochMinute
        let mover = Self.mover(forEpochMinute: targetEpoch, frame: frame)
        let currentCivilMinute = frame.handAngles(settled: true).minuteNumber

        guard let win = scheduledWindow(secondsIntoMinute: s, minute: currentCivilMinute, mover: mover) else {
            return nil
        }
        return MinuteMoverVisit(
            mover: mover,
            archetype: mover.archetype,
            phase: win.phase,
            progress: win.progress,
            targetMinute: win.targetMinute,
            isTapPreview: false
        )
    }

    private static func weightedPick(_ pool: [(MinuteHandMover, Double)], r: Double) -> MinuteHandMover {
        let total = pool.reduce(0.0) { $0 + $1.1 }
        guard total > 0 else { return pool.first?.0 ?? .sparrow }
        var acc = 0.0
        let target = r * total
        for (m, w) in pool {
            acc += w
            if target <= acc { return m }
        }
        return pool.last?.0 ?? .sparrow
    }
}

// MARK: Procedural Vector Renderer for all 13 Minute-Hand Movers & 5 Archetypes

extension Companions {
    /// Renders the active Minute-Hand Mover along its physical archetype trajectory onto `liveMinuteDeg`.
    func drawMinuteMover(_ ctx: inout GraphicsContext, visit: MinuteMoverVisit,
                         settledMinuteDeg: Double, liveMinuteDeg: Double, season: DialSeason) {
        let b = birdSize()
        let side: Double = Self.rand(visit.targetMinute &+ visit.mover.rawValue.count, 3) < 0.5 ? -1.0 : 1.0
        func ease(_ x: Double) -> Double { x * x * (3 - 2 * x) }
        func lerp(_ a: CGPoint, _ b: CGPoint, _ k: Double, hop: CGFloat = 0) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k - hop * CGFloat(sin(.pi * k)))
        }

        switch visit.archetype {
        case .skySwoop:
            let perch = polar(0.68, settledMinuteDeg)
            let standing = CGPoint(x: perch.x, y: perch.y - b * 0.42)
            let edgeIn = polar(0.90, settledMinuteDeg + side * 52)
            let edgeOut = polar(0.90, settledMinuteDeg - side * 52)
            var c = ctx
            switch visit.phase {
            case .approaching:
                let k = ease(visit.progress)
                c.opacity = min(1, visit.progress / 0.25)
                let flutter = visit.mover == .monarchButterfly
                    ? CGFloat(sin(visit.progress * 18)) * b * 0.22 : 0
                var pos = lerp(edgeIn, standing, k, hop: R * 0.12)
                pos.y += flutter * CGFloat(1 - k)
                drawSkySwoopMover(&c, visit.mover, center: pos, facingRight: standing.x > edgeIn.x,
                                  flap: sin(visit.progress * (visit.mover == .monarchButterfly ? 28 : 40)))
            case .engaged:
                let now = polar(0.68, liveMinuteDeg)
                let bob = visit.mover == .monarchButterfly ? 0.0 : abs(sin(visit.progress * 9)) * 0.03
                let pos = CGPoint(x: now.x, y: now.y - b * 0.42 - b * CGFloat(bob))
                let slowPulse: Double? = visit.mover == .monarchButterfly ? (0.35 + 0.65 * abs(sin(visit.progress * 7))) : nil
                drawSkySwoopMover(&c, visit.mover, center: pos, facingRight: side < 0, flap: slowPulse)
            case .departing:
                let k = ease(visit.progress)
                c.opacity = 1 - max(0, visit.progress - 0.75) / 0.25
                let pos = lerp(standing, edgeOut, k, hop: R * 0.12)
                drawSkySwoopMover(&c, visit.mover, center: pos, facingRight: edgeOut.x > standing.x,
                                  flap: sin(visit.progress * (visit.mover == .monarchButterfly ? 28 : 40)))
            }

        case .batonLeap:
            let prevDeg = settledMinuteDeg - 6.0
            let coilSpot = polar(0.84, prevDeg)
            let targetPerch = polar(0.68, settledMinuteDeg)
            let standTarget = CGPoint(x: targetPerch.x, y: targetPerch.y - b * 0.34)
            let exitSpot = polar(0.87, settledMinuteDeg + side * 14)
            var c = ctx
            switch visit.phase {
            case .approaching:
                // 0..<0.84 crouch & coil on the previous minute baton; 0.84..<1.0 explosive spring leap onto 0.68R!
                let coilEnd = 0.84
                if visit.progress < coilEnd {
                    let k = visit.progress / coilEnd
                    c.opacity = min(1, k / 0.25)
                    let crouch = sin(k * .pi * 0.5)
                    drawBatonHopper(&c, visit.mover, center: coilSpot,
                                    facingRight: standTarget.x >= coilSpot.x,
                                    leap: 0, crouch: crouch, t: visit.progress * 6)
                } else {
                    let lk = (visit.progress - coilEnd) / (1.0 - coilEnd)
                    let pos = lerp(coilSpot, standTarget, lk, hop: R * 0.11)
                    drawBatonHopper(&c, visit.mover, center: pos,
                                    facingRight: standTarget.x >= coilSpot.x,
                                    leap: sin(.pi * lk), crouch: 0, t: visit.progress * 10)
                }
            case .engaged:
                let now = polar(0.68, liveMinuteDeg)
                let pos = CGPoint(x: now.x, y: now.y - b * 0.34)
                let settleSquash = max(0, 1 - visit.progress * 4) * 0.35
                drawBatonHopper(&c, visit.mover, center: pos, facingRight: side < 0,
                                leap: 0, crouch: settleSquash, t: visit.progress * 8)
            case .departing:
                let k = ease(visit.progress)
                c.opacity = 1 - max(0, visit.progress - 0.72) / 0.28
                let pos = lerp(standTarget, exitSpot, k, hop: R * 0.10)
                drawBatonHopper(&c, visit.mover, center: pos, facingRight: exitSpot.x >= standTarget.x,
                                leap: sin(.pi * k), crouch: 0, t: visit.progress * 8)
            }

        case .skyDrop:
            let tip = polar(0.70, settledMinuteDeg)
            let startPos = CGPoint(x: tip.x, y: tip.y - R * 0.24)
            var c = ctx
            switch visit.phase {
            case .approaching:
                // Gravity acceleration downward onto the tip.
                let k = visit.progress * visit.progress
                c.opacity = min(1, visit.progress / 0.22)
                let driftX = CGFloat(sin(visit.progress * 7)) * b * (visit.mover == .snowballPlop ? 0.22 : 0.06) * CGFloat(1 - k)
                let pos = CGPoint(x: startPos.x + driftX, y: startPos.y + (tip.y - startPos.y) * k)
                drawSkyDropMover(&c, visit.mover, center: pos, impact: nil, progress: visit.progress)
            case .engaged:
                let liveTip = polar(0.70, liveMinuteDeg)
                drawSkyDropMover(&c, visit.mover, center: liveTip, impact: visit.progress, progress: visit.progress)
            case .departing:
                let liveTip = polar(0.70, liveMinuteDeg)
                let k = ease(visit.progress)
                c.opacity = max(0, 1 - k)
                let dy: CGFloat = visit.mover == .starSpark ? -b * 0.9 * CGFloat(k) : b * 0.45 * CGFloat(k)
                let pos = CGPoint(x: liveTip.x, y: liveTip.y + dy)
                drawSkyDropMover(&c, visit.mover, center: pos, impact: 1.0, progress: visit.progress)
            }

        case .breezePush:
            var c = ctx
            switch visit.phase {
            case .approaching:
                let k = ease(visit.progress)
                c.opacity = min(1, visit.progress / 0.24)
                let deg = settledMinuteDeg - 38.0 * (1.0 - k)
                let r: CGFloat = 0.70 + 0.035 * CGFloat(sin(visit.progress * 9))
                drawBreezeMover(&c, visit.mover, center: polar(r, deg), angleDeg: deg,
                                swirl: visit.progress, engaged: false, season: season)
            case .engaged:
                let k = visit.progress
                let deg = liveMinuteDeg + 4.5 * sin(k * .pi * 2.0)
                let r: CGFloat = 0.69 + 0.028 * CGFloat(cos(k * .pi * 3.0))
                drawBreezeMover(&c, visit.mover, center: polar(r, deg), angleDeg: deg,
                                swirl: k, engaged: true, season: season)
            case .departing:
                let k = ease(visit.progress)
                c.opacity = max(0, 1 - max(0, visit.progress - 0.68) / 0.32)
                let deg = liveMinuteDeg + 26.0 * k
                let r: CGFloat = 0.69 + 0.14 * CGFloat(k)
                drawBreezeMover(&c, visit.mover, center: polar(r, deg), angleDeg: deg,
                                swirl: k, engaged: false, season: season)
            }

        case .horologicalStrike:
            let tip = polar(0.70, visit.phase == .approaching ? settledMinuteDeg : liveMinuteDeg)
            let pivotDeg = (visit.phase == .approaching ? settledMinuteDeg : liveMinuteDeg) - 14.0
            let pivot = polar(0.73, pivotDeg)
            var c = ctx
            switch visit.phase {
            case .approaching:
                c.opacity = min(1, visit.progress / 0.35)
                // Gently cock back before snapping forward right at :00.
                let cock: Double = visit.progress < 0.85
                    ? ease(visit.progress / 0.85) * 0.65
                    : 0.65 * (1.0 - (visit.progress - 0.85) / 0.15)
                drawWatchmakerMallet(&c, pivot: pivot, tip: tip, cock: cock, ringProgress: nil)
            case .engaged:
                // Recoil slightly after impact while golden acoustic ripple expands around the tip!
                let recoil = min(0.32, visit.progress * 0.85)
                let ring: Double? = visit.progress < 0.42 ? visit.progress / 0.42 : nil
                drawWatchmakerMallet(&c, pivot: pivot, tip: tip, cock: recoil, ringProgress: ring)
            case .departing:
                c.opacity = max(0, 1 - ease(visit.progress))
                drawWatchmakerMallet(&c, pivot: pivot, tip: tip, cock: 0.32 + 0.25 * visit.progress, ringProgress: nil)
            }
        }
    }

    // MARK: Sky Swoop Silhouettes (Sparrow, Owl, Flying Squirrel, Origami Crane, Monarch Butterfly)

    private func drawSkySwoopMover(_ ctx: inout GraphicsContext, _ mover: MinuteHandMover,
                                   center: CGPoint, facingRight: Bool, flap: Double?) {
        switch mover {
        case .sparrow: drawBird(&ctx, center: center, facingRight: facingRight, flap: flap, owl: false)
        case .owl: drawBird(&ctx, center: center, facingRight: facingRight, flap: flap, owl: true)
        case .flyingSquirrel: drawFlyingSquirrel(&ctx, center: center, facingRight: facingRight, glide: flap)
        case .origamiCrane: drawOrigamiCrane(&ctx, center: center, facingRight: facingRight, flap: flap)
        case .monarchButterfly: drawMonarchButterfly(&ctx, center: center, facingRight: facingRight, flap: flap)
        default: break
        }
    }

    private func drawOrigamiCrane(_ ctx: inout GraphicsContext, center: CGPoint, facingRight: Bool, flap: Double?) {
        let b = birdSize() * 1.08
        var c = ctx
        c.translateBy(x: center.x, y: center.y)
        if !facingRight { c.scaleBy(x: -1, y: 1) }
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * b, y: y * b) }

        let paper = theme.isDark ? Color(hex: 0xF5F2EA) : Color(hex: 0xFAF7F0)
        let shade = theme.isDark ? Color(hex: 0xD2CCC0) : Color(hex: 0xDDD6C8)
        let wingLift = (flap ?? 0.22) * 0.42

        // Far wing
        var farWing = Path()
        farWing.addLines([p(-0.08, 0.02), p(-0.34, -0.52 - wingLift * 0.5), p(0.24, -0.10)])
        farWing.closeSubpath()
        fillOutlined(&c, farWing, fill: shade)

        // Tail spike + central diamond body + neck & folded beak
        var body = Path()
        body.addLines([p(-0.68, -0.26), p(-0.18, 0.14), p(0.22, 0.12), p(0.46, -0.34),
                       p(0.64, -0.26), p(0.40, -0.20), p(0.22, 0.0), p(-0.24, 0.0)])
        body.closeSubpath()
        fillOutlined(&c, body, fill: paper)

        // Near wing
        var nearWing = Path()
        nearWing.addLines([p(-0.14, 0.04), p(0.02, -0.56 + wingLift * 0.8), p(0.26, 0.02)])
        nearWing.closeSubpath()
        fillOutlined(&c, nearWing, fill: paper)

        // Subtle crimson origami fold accent on crown
        var crest = Path()
        crest.addLines([p(0.42, -0.31), p(0.50, -0.33), p(0.47, -0.26)])
        crest.closeSubpath()
        c.fill(crest, with: .color(DialTheme.vermilion.opacity(0.85)))
    }

    private func drawMonarchButterfly(_ ctx: inout GraphicsContext, center: CGPoint, facingRight: Bool, flap: Double?) {
        let b = birdSize() * 0.95
        var c = ctx
        c.translateBy(x: center.x, y: center.y)
        if !facingRight { c.scaleBy(x: -1, y: 1) }
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * b, y: y * b) }

        let spread = 0.42 + 0.58 * abs(flap ?? 0.65)
        let orange = Color(hex: 0xE67E22)
        let amber = Color(hex: 0xF5B041)
        let ink = Color(hex: 0x1A1B20)

        // Hindwing + Forewing (foreshortened cleanly by wing flap spread)
        var hind = Path()
        hind.move(to: p(-0.04, 0.06))
        hind.addCurve(to: p(-0.46 * spread, 0.36), control1: p(-0.34 * spread, 0.02), control2: p(-0.56 * spread, 0.24))
        hind.addQuadCurve(to: p(-0.04, 0.24), control: p(-0.22 * spread, 0.42))
        hind.closeSubpath()
        fillOutlined(&c, hind, fill: amber, stroke: ink, width: max(1.0, b * 0.075))

        var fore = Path()
        fore.move(to: p(0.02, -0.02))
        fore.addCurve(to: p(-0.54 * spread, -0.44), control1: p(-0.10 * spread, -0.46), control2: p(-0.48 * spread, -0.58))
        fore.addCurve(to: p(-0.06, 0.14), control1: p(-0.62 * spread, -0.14), control2: p(-0.34 * spread, 0.12))
        fore.closeSubpath()
        fillOutlined(&c, fore, fill: orange, stroke: ink, width: max(1.1, b * 0.085))

        // White wing-margin pearls
        for (wx, wy) in [(-0.42 * spread, -0.34), (-0.46 * spread, -0.20), (-0.36 * spread, 0.28)] {
            c.fill(Path(ellipseIn: CGRect(x: (wx - 0.035) * b, y: (wy - 0.035) * b, width: 0.07 * b, height: 0.07 * b)),
                   with: .color(.white.opacity(0.9)))
        }

        // Thorax + antennae
        c.fill(Path(ellipseIn: CGRect(x: -0.05 * b, y: -0.16 * b, width: 0.12 * b, height: 0.44 * b)), with: .color(ink))
        var ant = Path()
        ant.move(to: p(0.03, -0.15)); ant.addQuadCurve(to: p(0.24, -0.34), control: p(0.16, -0.26))
        ant.move(to: p(0.01, -0.15)); ant.addQuadCurve(to: p(0.14, -0.38), control: p(0.10, -0.28))
        c.stroke(ant, with: .color(ink), style: StrokeStyle(lineWidth: max(0.8, b * 0.035), lineCap: .round))
    }

    // MARK: Baton Leap Silhouettes (Rain Tree Frog, Brass Cricket)

    private func drawBatonHopper(_ ctx: inout GraphicsContext, _ mover: MinuteHandMover,
                                 center: CGPoint, facingRight: Bool, leap: Double, crouch: Double, t: Double) {
        let b = birdSize() * 0.96
        var c = ctx
        c.translateBy(x: center.x, y: center.y)
        if !facingRight { c.scaleBy(x: -1, y: 1) }
        c.scaleBy(x: 1 + 0.14 * crouch, y: 1 - 0.16 * crouch)
        if leap > 0.01 { c.rotate(by: .radians(-0.28 * leap)) }
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * b, y: y * b) }
        func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path {
            Path(ellipseIn: CGRect(x: (x - rx) * b, y: (y - ry) * b, width: rx * 2 * b, height: ry * 2 * b))
        }

        if mover == .treeFrog {
            let green = Color(hex: 0x4EA966)
            let darkGreen = Color(hex: 0x2F7844)
            let belly = Color(hex: 0xD8EBC0)
            let eyeGold = Color(hex: 0xF4CA4C)

            // Hind leg: tucked tight on coil, extended straight behind mid-leap!
            var leg = Path()
            if leap > 0.15 {
                leg.move(to: p(-0.20, 0.16))
                leg.addLine(to: p(-0.56 - 0.18 * leap, 0.34))
                leg.addLine(to: p(-0.74 - 0.16 * leap, 0.44))
            } else {
                leg.move(to: p(-0.18, 0.12))
                leg.addQuadCurve(to: p(-0.36, 0.36), control: p(-0.46, 0.08))
                leg.addLine(to: p(-0.14, 0.36))
            }
            c.stroke(leg, with: .color(darkGreen), style: StrokeStyle(lineWidth: max(1.4, b * 0.11), lineCap: .round, lineJoin: .round))

            // Body & pale throat sac (inflates slightly while crouching!)
            fillOutlined(&c, oval(0.0, 0.04, 0.38, 0.25), fill: green)
            let sac = 0.05 * crouch * abs(sin(t * 2.5))
            c.fill(oval(0.14, 0.16 + sac * 0.5, 0.22 + sac, 0.12 + sac), with: .color(belly))

            // Front arm
            var arm = Path()
            arm.move(to: p(0.20, 0.16)); arm.addLine(to: p(0.32, 0.36))
            c.stroke(arm, with: .color(darkGreen), style: StrokeStyle(lineWidth: max(1.1, b * 0.07), lineCap: .round))

            // Perched golden eyes on crown
            for ex in [0.14, 0.30] {
                fillOutlined(&c, oval(ex, -0.18, 0.10, 0.10), fill: eyeGold)
                c.fill(oval(ex + 0.02, -0.18, 0.045, 0.05), with: .color(Color(hex: 0x141820)))
            }
        } else {
            // Brass Clockwork Cricket
            let brass = Color(hex: 0xD8B05B)
            let brassDark = Color(hex: 0x99732B)
            let steel = theme.isDark ? Color(hex: 0xB8C6DC) : Color(hex: 0x2B476C)

            // Coiled wind-up key on its back (rotates during crouch/coil!)
            var kc = c
            kc.translateBy(x: -0.02 * b, y: -0.26 * b)
            kc.rotate(by: .radians(crouch * 2.6 + leap * 4.0))
            c.stroke(Path { path in
                path.move(to: p(-0.02, -0.14)); path.addLine(to: p(-0.02, -0.26))
            }, with: .color(brassDark), lineWidth: max(1, b * 0.05))
            kc.stroke(Path(ellipseIn: CGRect(x: -0.13 * b, y: -0.08 * b, width: 0.13 * b, height: 0.13 * b)),
                      with: .color(brass), lineWidth: max(1, b * 0.045))
            kc.stroke(Path(ellipseIn: CGRect(x: 0.0, y: -0.08 * b, width: 0.13 * b, height: 0.13 * b)),
                      with: .color(brass), lineWidth: max(1, b * 0.045))

            // Jumping hind spring-leg
            var hind = Path()
            hind.move(to: p(-0.10, 0.08))
            hind.addLine(to: p(-0.34 - 0.16 * leap, -0.18 + 0.36 * leap))
            hind.addLine(to: p(-0.48 - 0.22 * leap, 0.34))
            c.stroke(hind, with: .color(steel), style: StrokeStyle(lineWidth: max(1.2, b * 0.075), lineCap: .round, lineJoin: .round))

            // Segmented brass abdomen + blued-steel thorax + head + long antennae
            fillOutlined(&c, oval(-0.16, 0.06, 0.34, 0.16), fill: brass)
            fillOutlined(&c, oval(0.20, 0.0, 0.18, 0.17), fill: steel)
            c.fill(oval(0.26, -0.04, 0.055, 0.055), with: .color(DialTheme.vermilion)) // ruby jewel eye!
            var ant = Path()
            ant.move(to: p(0.32, -0.08)); ant.addQuadCurve(to: p(0.66, -0.34), control: p(0.50, -0.28))
            c.stroke(ant, with: .color(brass), style: StrokeStyle(lineWidth: max(0.8, b * 0.032), lineCap: .round))
        }
    }

    // MARK: Sky Drop Silhouettes (Heavy Raindrop, Puff Snowball, Falling Starlight)

    private func drawSkyDropMover(_ ctx: inout GraphicsContext, _ mover: MinuteHandMover,
                                  center: CGPoint, impact: Double?, progress: Double) {
        let b = birdSize() * 0.92
        var c = ctx
        c.translateBy(x: center.x, y: center.y)
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * b, y: y * b) }

        switch mover {
        case .raindropPlop:
            let dropColor = theme.isDark ? Color(hex: 0x7EC4F8) : Color(hex: 0x3D8AD6)
            if let imp = impact {
                // Clinging flattened water bead + 3 tiny radially arcing splash droplets!
                let squish = max(0, 1 - imp * 3.0)
                let rx = (0.30 + 0.12 * squish) * b
                let ry = (0.18 - 0.05 * squish) * b
                let bead = Path(ellipseIn: CGRect(x: -rx, y: -ry * 1.15, width: rx * 2, height: ry * 2))
                fillOutlined(&c, bead, fill: dropColor.opacity(0.88))
                c.fill(Path(ellipseIn: CGRect(x: -rx * 0.45, y: -ry * 0.85, width: rx * 0.55, height: ry * 0.45)),
                       with: .color(.white.opacity(0.75)))
                if imp < 0.45 {
                    let sp = imp / 0.45
                    for ang in [-2.35, -1.57, -0.78] {
                        let dist = b * (0.28 + 0.62 * CGFloat(sp))
                        let dx = cos(ang) * dist
                        let dy = sin(ang) * dist + b * 0.28 * CGFloat(sp * sp)
                        let r = b * 0.075 * CGFloat(1 - sp * 0.6)
                        c.fill(Path(ellipseIn: CGRect(x: dx - r, y: dy - r, width: r * 2, height: r * 2)),
                               with: .color(dropColor.opacity(1 - sp)))
                    }
                }
            } else {
                var drop = Path()
                drop.move(to: p(0, -0.52))
                drop.addCurve(to: p(0, 0.34), control1: p(0.38, -0.06), control2: p(0.36, 0.34))
                drop.addCurve(to: p(0, -0.52), control1: p(-0.36, 0.34), control2: p(-0.38, -0.06))
                fillOutlined(&c, drop, fill: dropColor.opacity(0.90))
                c.fill(Path(ellipseIn: CGRect(x: -0.14 * b, y: -0.08 * b, width: 0.11 * b, height: 0.22 * b)),
                       with: .color(.white.opacity(0.78)))
            }

        case .snowballPlop:
            let snow = Color(hex: 0xF4F9FF)
            let ice = Color(hex: 0x9BC4EC)
            let imp = impact ?? 0
            let sx = impact == nil ? 1.0 : (1.18 + 0.12 * max(0, 1 - imp * 3))
            let sy = impact == nil ? 1.0 : (0.68 - 0.10 * max(0, 1 - imp * 3))
            let ball = Path(ellipseIn: CGRect(x: -0.34 * sx * b, y: -0.34 * sy * b,
                                              width: 0.68 * sx * b, height: 0.68 * sy * b))
            fillOutlined(&c, ball, fill: snow, stroke: ice, width: max(1.0, b * 0.055))
            if let imp = impact, imp < 0.50 {
                let sp = imp / 0.50
                for (i, ang) in [-2.6, -1.9, -1.2, -0.5].enumerated() {
                    let dist = b * (0.34 + 0.55 * CGFloat(sp))
                    let pt = CGPoint(x: cos(ang) * dist, y: sin(ang) * dist - b * 0.10)
                    let r = b * (i % 2 == 0 ? 0.08 : 0.055) * CGFloat(1 - sp * 0.5)
                    c.fill(Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)),
                           with: .color(snow.opacity(1 - sp)))
                }
            } else if impact == nil {
                // Two tiny trailing ice flakes above the falling snowball
                for (fx, fy) in [(-0.22, -0.58), (0.18, -0.78)] {
                    c.fill(Path(ellipseIn: CGRect(x: fx * b, y: fy * b, width: 0.11 * b, height: 0.11 * b)),
                           with: .color(snow.opacity(0.85)))
                }
            }

        case .starSpark:
            let gold = Color(hex: 0xF5D27B)
            let warm = Color(hex: 0xFFF7D6)
            if impact == nil {
                var trail = Path()
                trail.move(to: p(0, -0.15)); trail.addLine(to: p(0, -1.10))
                c.stroke(trail, with: .linearGradient(
                    Gradient(colors: [gold.opacity(0.85), gold.opacity(0)]),
                    startPoint: p(0, -0.15), endPoint: p(0, -1.10)),
                    style: StrokeStyle(lineWidth: max(1.0, b * 0.06), lineCap: .round))
            } else if let imp = impact, imp < 0.65 {
                let sp = imp / 0.65
                let r = b * (0.28 + 0.52 * CGFloat(sp))
                c.stroke(Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)),
                         with: .color(gold.opacity((1 - sp) * 0.78)), lineWidth: max(1.0, b * 0.045))
                for k in 0..<3 {
                    let a = Double(k) * (2 * .pi / 3) + imp * 4.5
                    let pt = CGPoint(x: cos(a) * r * 0.85, y: sin(a) * r * 0.85)
                    c.fill(Path(ellipseIn: CGRect(x: pt.x - b * 0.06, y: pt.y - b * 0.06,
                                                  width: b * 0.12, height: b * 0.12)),
                           with: .color(warm.opacity(1 - sp * 0.7)))
                }
            }
            // 4-point astrolabe star core
            let s = 0.44 * (1 + 0.15 * sin(progress * 18))
            var star = Path()
            star.addLines([
                p(0, -s), p(s * 0.24, -s * 0.24), p(s, 0), p(s * 0.24, s * 0.24),
                p(0, s), p(-s * 0.24, s * 0.24), p(-s, 0), p(-s * 0.24, -s * 0.24),
            ])
            star.closeSubpath()
            c.fill(star, with: .color(warm))
            c.stroke(star, with: .color(gold), lineWidth: max(0.8, b * 0.04))

        default: break
        }
    }

    // MARK: Breeze Push Silhouettes (Dandelion Parachute, Seasonal Leaf Gust)

    private func drawBreezeMover(_ ctx: inout GraphicsContext, _ mover: MinuteHandMover,
                                 center: CGPoint, angleDeg: Double, swirl: Double,
                                 engaged: Bool, season: DialSeason) {
        let b = birdSize() * 0.98
        var c = ctx
        c.translateBy(x: center.x, y: center.y)
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * b, y: y * b) }

        // Delicate curly breeze ribbon trailing behind travel direction
        var windCtx = c
        windCtx.rotate(by: .degrees(angleDeg))
        var ribbon = Path()
        ribbon.move(to: p(-0.95, 0.08))
        ribbon.addCurve(to: p(0.18, -0.02), control1: p(-0.60, -0.22), control2: p(-0.22, 0.22))
        let ribbonCol = theme.isDark ? Color.white.opacity(0.45) : Color(hex: 0x4E6178).opacity(0.40)
        windCtx.stroke(ribbon, with: .color(ribbonCol),
                       style: StrokeStyle(lineWidth: max(1.0, b * 0.045), lineCap: .round))

        if mover == .dandelionSeed {
            // Upright pendulum-swaying dandelion parachute!
            c.rotate(by: .radians(0.24 * sin(swirl * 9.0)))
            let stem = theme.isDark ? Color(hex: 0xEAE4D8) : Color(hex: 0x6E6454)
            let pappus = theme.isDark ? Color(hex: 0xFFFFFF) : Color(hex: 0xFAF6EE)
            let seedCol = Color(hex: 0xA6743D)

            // Filament crown rays
            for k in -3...3 {
                let ang = -Double.pi / 2 + Double(k) * 0.26
                var ray = Path()
                ray.move(to: p(0, -0.18))
                ray.addLine(to: CGPoint(x: cos(ang) * 0.44 * b, y: (-0.18 + sin(ang) * 0.44) * b))
                c.stroke(ray, with: .color(pappus.opacity(0.92)),
                         style: StrokeStyle(lineWidth: max(0.8, b * 0.032), lineCap: .round))
            }
            // Crisp halo rim so white pappus pops on pale porcelain
            var crownArc = Path()
            crownArc.addArc(center: p(0, -0.18), radius: 0.44 * b,
                            startAngle: .radians(-Double.pi * 0.85), endAngle: .radians(-Double.pi * 0.15), clockwise: false)
            c.stroke(crownArc, with: .color(edgeStrokeColor), style: StrokeStyle(lineWidth: max(0.7, b * 0.028), lineCap: .round))

            // Slender stalk + ochre seed teardrop
            var stalk = Path()
            stalk.move(to: p(0, -0.18)); stalk.addLine(to: p(0, 0.28))
            c.stroke(stalk, with: .color(stem), style: StrokeStyle(lineWidth: max(0.8, b * 0.032), lineCap: .round))
            fillOutlined(&c, Path(ellipseIn: CGRect(x: -0.075 * b, y: 0.22 * b, width: 0.15 * b, height: 0.24 * b)),
                         fill: seedCol)
        } else {
            // Seasonal Leaf Gust: pair of season-matched botanicals spinning with the breeze
            let (primary, secondary): (Color, Color) = switch season {
            case .spring: (Color(hex: 0xF3A6B8), Color(hex: 0xFAD4DE))
            case .summer: (Color(hex: 0x4E9E62), Color(hex: 0x7EC484))
            case .autumn: (Color(hex: 0xD95338), Color(hex: 0xE6AE3C))
            case .winter: (Color(hex: 0xA8CBE8), Color(hex: 0xEBF4FC))
            }
            for (idx, col) in [primary, secondary].enumerated() {
                var lc = c
                let off = idx == 0 ? CGPoint(x: 0.08 * b, y: -0.06 * b) : CGPoint(x: -0.28 * b, y: 0.18 * b)
                lc.translateBy(x: off.x, y: off.y)
                lc.rotate(by: .radians(swirl * (engaged ? 6.0 : 4.2) + Double(idx) * 1.9))
                let sc: CGFloat = idx == 0 ? 1.0 : 0.72
                lc.scaleBy(x: sc, y: sc)
                var leaf = Path()
                leaf.move(to: p(-0.34, 0))
                leaf.addQuadCurve(to: p(0.36, 0), control: p(0.02, -0.32))
                leaf.addQuadCurve(to: p(-0.34, 0), control: p(0.02, 0.32))
                fillOutlined(&lc, leaf, fill: col)
                var vein = Path()
                vein.move(to: p(-0.26, 0)); vein.addLine(to: p(0.28, 0))
                lc.stroke(vein, with: .color(Color.white.opacity(0.45)), lineWidth: max(0.7, b * 0.028))
            }
        }
    }

    // MARK: Horological Strike Silhouette (Watchmaker's Mallet)

    private func drawWatchmakerMallet(_ ctx: inout GraphicsContext, pivot: CGPoint, tip: CGPoint,
                                      cock: Double, ringProgress: Double?) {
        let b = birdSize() * 1.05
        let baseAngle = atan2(Double(tip.y - pivot.y), Double(tip.x - pivot.x))
        let brass = Color(hex: 0xE5C169)
        let brassDark = Color(hex: 0x8F6B24)
        let steel = theme.isDark ? Color(hex: 0xCBD6E6) : Color(hex: 0x264266)

        // Golden acoustic chime ring expanding right off the minute tip at :00!
        if let rp = ringProgress {
            let r = b * (0.18 + 0.78 * CGFloat(rp))
            ctx.stroke(Path(ellipseIn: CGRect(x: tip.x - r, y: tip.y - r, width: r * 2, height: r * 2)),
                       with: .color(DialTheme.gold.opacity((1 - rp) * 0.88)),
                       style: StrokeStyle(lineWidth: max(1.0, b * 0.05 * CGFloat(1 - rp * 0.5))))
        }

        var c = ctx
        c.translateBy(x: pivot.x, y: pivot.y)
        c.rotate(by: .radians(baseAngle - cock * 0.75))

        let armLen = max(b * 0.65, hypot(tip.x - pivot.x, tip.y - pivot.y) * 0.88)
        // Turned blued-steel mallet stem
        var stem = Path()
        stem.move(to: .zero); stem.addLine(to: CGPoint(x: armLen, y: 0))
        c.stroke(stem, with: .color(steel), style: StrokeStyle(lineWidth: max(1.4, b * 0.085), lineCap: .round))

        // Turned brass hammer head perpendicular to the stem
        let headRect = CGRect(x: armLen - b * 0.14, y: -b * 0.24, width: b * 0.26, height: b * 0.48)
        fillOutlined(&c, Path(roundedRect: headRect, cornerRadius: b * 0.06), fill: brass, stroke: brassDark,
                     width: max(0.9, b * 0.04))
        c.fill(Path(CGRect(x: armLen - b * 0.06, y: -b * 0.20, width: b * 0.08, height: b * 0.40)),
               with: .color(Color.white.opacity(0.40)))

        // Ruby jewel pivot bearing
        fillOutlined(&c, Path(ellipseIn: CGRect(x: -b * 0.13, y: -b * 0.13, width: b * 0.26, height: b * 0.26)),
                     fill: brass, stroke: brassDark, width: max(0.8, b * 0.035))
        c.fill(Path(ellipseIn: CGRect(x: -b * 0.065, y: -b * 0.065, width: b * 0.13, height: b * 0.13)),
               with: .color(DialTheme.vermilion))
    }
}
