import ClockCore
import Foundation

/// The 13 creatures, miniatures, and forces that animate the Weather Second Hand (spec §2.4).
public enum SecondHandActor: String, CaseIterable, Sendable, Equatable, Hashable {
    // 10 Resident actors
    case mouse
    case wind
    case firefly
    case ants
    case paperBoat
    case paperPlane
    case scarab
    case acrobat
    case miniTrain
    case koi
    // 3 Rare surprise actors
    case ghost
    case comet
    case jadeRabbit

    public static let residents: [SecondHandActor] = [
        .mouse, .wind, .firefly, .ants, .paperBoat, .paperPlane, .scarab, .acrobat, .miniTrain, .koi,
    ]
    public static let rares: [SecondHandActor] = [.ghost, .comet, .jadeRabbit]

    public var isRare: Bool {
        switch self {
        case .ghost, .comet, .jadeRabbit: true
        default: false
        }
    }

    public func name(_ language: DialLanguage) -> String {
        let (en, hans, hant): (String, String, String) = switch self {
        case .mouse: ("Field Mouse", "小田鼠", "小田鼠")
        case .wind: ("Puffing Wind Cloud", "鼓腮风精灵", "鼓腮風精靈")
        case .firefly: ("Lantern Firefly", "提灯萤火虫", "提燈螢火蟲")
        case .ants: ("Ant Relay Crew", "搬针小蚁队", "搬針小蟻隊")
        case .paperBoat: ("Origami Paper Boat", "折纸小帆船", "摺紙小帆船")
        case .paperPlane: ("Paper Airplane", "纸飞机领航员", "紙飛機領航員")
        case .scarab: ("Star-Rolling Scarab", "滚星圣甲虫", "滾星聖甲蟲")
        case .acrobat: ("Tightrope Acrobat", "走钢丝杂技人", "走鋼絲雜技人")
        case .miniTrain: ("Clockwork Mini Train", "发条小火车", "發條小火車")
        case .koi: ("Pond Koi", "游园锦鲤", "遊園錦鯉")
        case .ghost: ("Shy Little Ghost", "害羞小幽灵", "害羞小幽靈")
        case .comet: ("Mini Comet", "微型小彗星", "微型小彗星")
        case .jadeRabbit: ("Jade Rabbit", "月宫玉兔", "月宮玉兔")
        }
        switch language {
        case .english: return en
        case .simplifiedChinese: return hans
        case .traditionalChinese: return hant
        }
    }
}

/// Active 3-second relay handoff triggered manually via live double-tap or iPad `R` (spec §6.5).
public struct SecondHandRelay: Sendable, Equatable {
    public var from: SecondHandActor
    public var to: SecondHandActor
    /// 0...1 across the 3-second relay (< 0.5 outgoing exits, >= 0.5 incoming enters).
    public var progress: Double

    public init(from: SecondHandActor, to: SecondHandActor, progress: Double) {
        self.from = from
        self.to = to
        self.progress = min(1, max(0, progress))
    }
}

/// The 8 mid-minute micro-events that interact with the active Second-Hand Actor (spec §2.4).
public enum RimCameo: String, CaseIterable, Sendable, Equatable, Hashable {
    case cat
    case escort
    case nightSpark
    case seasonal
    case crane
    case hitchhiker
    case ripple
    case lantern
}

/// Offline season derived from solar longitude / 24 Solar Terms for Seasonal Drift and Escort.
public enum DialSeason: String, Sendable, Equatable {
    case spring, summer, autumn, winter

    public static func at(_ date: Date) -> DialSeason {
        let lon = EphemerisEngine.sunLongitude(at: date)
        let sinceLichun = (lon - 315).truncatingRemainder(dividingBy: 360)
        let norm = sinceLichun < 0 ? sinceLichun + 360 : sinceLichun
        let termIndex = Int((norm / 15).rounded(.down)) % 24
        switch termIndex {
        case 0...5: return .spring   // 立春–谷雨
        case 6...13: return .summer  // 立夏–处暑
        case 14...18: return .autumn // 白露–立冬
        default: return .winter      // 小雪–大寒
        }
    }
}

/// Offline traditional lunar / Solar Term festival trigger for Festival Sky Lantern and Jade Rabbit.
public enum DialFestival: String, Sendable, Equatable {
    case lunarNewYear
    case lanternFestival
    case midAutumn
    case winterSolstice

    public static func at(_ date: Date, timeZone: TimeZone) -> DialFestival? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        if let y = c.year, let m = c.month, let d = c.day,
           let lunar = LunisolarEngine.lunarDate(year: y, month: m, day: d), !lunar.isLeapMonth {
            if lunar.month == 1 && lunar.day == 1 { return .lunarNewYear }
            if lunar.month == 1 && lunar.day == 15 { return .lanternFestival }
            if lunar.month == 8 && lunar.day == 15 { return .midAutumn }
        }
        // Winter Solstice (λ☉ = 270°) on its civil entry day.
        let lon = EphemerisEngine.sunLongitude(at: date)
        if lon >= 270.0 && lon < 271.1 { return .winterSolstice }
        return nil
    }
}

/// Compact actor micro-reactions to an active Rim Cameo or thunderstorm lightning flash.
public struct ActorReaction: Sendable, Equatable {
    public var scared = false
    public var hop = 0.0
    public var puff = false
    public var wobble = false
    public var fast = false
    public var ripple = false
    public var wiggle = false
    public var kick = false
    public var shy = false
    /// 0...1 pulse during the 0.3 s startled flinch on a GlassLightning strike.
    public var flinch = 0.0

    public static let calm = ActorReaction()
}

/// Resolved mid-minute Rim Cameo frame strictly inside the 12s..50s window.
public struct ActiveCameo: Sendable, Equatable {
    public var cameo: RimCameo
    /// 0..<1 across the cameo's duration.
    public var progress: Double
    /// Smooth rim fade-in / fade-out opacity (0...1).
    public var opacity: Double
    /// Stalking Cat rim gap behind the mouse (degrees); nil for non-cat cameos.
    public var catGap: Double?
    /// Stalking Cat airborne leap (0...1); 0 when grounded.
    public var catLeap: Double
    public var season: DialSeason
    public var festival: DialFestival?
    public var reaction: ActorReaction
}

/// Pure, deterministic second-hand choreography resolved for one `DialFrame` (spec §2.4).
public struct SecondHandCast: Sendable, Equatable {
    public var actor: SecondHandActor
    /// Outgoing actor during a 3-second shift relay (`8s..11s` or manual re-roll).
    public var outgoing: SecondHandActor?
    /// 0...1 across the 3-second relay; nil when no relay is active.
    public var handoffProgress: Double?
    /// Active Rim Cameo strictly inside `12s..50s`; nil during bird visits, handoffs, or quiet minutes.
    public var cameo: ActiveCameo?
    /// Effective wind strength (`0.35...1`) for Puffing Wind Cloud.
    public var windStrength: Double
    /// Combined reaction (cameo + thunderstorm lightning 0.3 s flinch).
    public var reaction: ActorReaction
    /// Shift index within this session (0, 1, 2, ...).
    public var shiftIndex: Int
    /// Length of the active shift in whole minutes (`2...4`).
    public var shiftLengthMinutes: Int

    /// Wind speed (km/h) at which Puffing Wind Cloud receives its ~50% high-wind draw share and GlassWind activates.
    public static let highWindThreshold = 20.0

    /// Gust intensity (`0.35...1`) when 10 m wind reaches `highWindThreshold` or in a storm; `nil` otherwise.
    public static func windGust(for weather: WeatherFace) -> Double? {
        guard weather.freshness != .unavailable else { return nil }
        let speed = weather.windSpeed ?? 0
        guard weather.category == .storm || speed >= highWindThreshold else { return nil }
        return min(1, max(0.35, (speed - 10) / 40))
    }
    /// Duration of the storm lightning startled flinch (seconds).
    public static let lightningFlinchDuration = 0.30
    /// Disjoint three-zone timeline boundaries (seconds into minute).
    public static let relayStart = 8.0, relayDuration = 3.0
    public static let cameoWindowStart = 12.0, cameoWindowEnd = 50.0
    /// Closest the Stalking Cat gets to the mouse's tail (degrees of rim).
    public static let catClosestGap = 18.0

    /// Resolves the complete second-hand cast for `frame`, or `nil` when companions are suppressed.
    public static func resolve(for frame: DialFrame) -> SecondHandCast? {
        guard frame.companionsEnabled,
              frame.surface == .app,
              frame.motion == .live,
              frame.ink == .fullColor,
              !frame.isPreview else { return nil }

        let epochMinute = Int(floor(frame.date.timeIntervalSince1970 / 60))
        let seconds = frame.secondsIntoMinute
        let season = DialSeason.at(frame.date)
        let festival = DialFestival.at(frame.date, timeZone: frame.timeZone)
        let ctx = DrawContext(
            night: frame.isNight,
            dusk: frame.sky.sunAltitude >= -3 && frame.sky.sunAltitude < 12,
            moonIllumination: frame.sky.moonIllumination,
            weather: frame.weather,
            season: season,
            festival: festival
        )

        let shift = resolveShift(seed: frame.castSeed, anchorMinute: frame.castAnchorMinute,
                                 epochMinute: epochMinute, excludedFirst: frame.castExcludedFirst,
                                 context: ctx)

        var actor = shift.actor
        var outgoing: SecondHandActor?
        var handoff: Double?

        if let relay = frame.manualRelay {
            outgoing = relay.from
            actor = relay.to
            handoff = relay.progress
        } else if shift.shiftIndex > 0, epochMinute == shift.startMinute,
                  seconds >= relayStart, seconds < relayStart + relayDuration {
            outgoing = shift.previousActor
            handoff = (seconds - relayStart) / relayDuration
        }

        // Thunderstorm lightning 0.3 s startled flinch (loose coupling to GlassLightning cycle).
        let flinch = lightningFlinch(weather: frame.weather, ambientPhase: frame.ambientPhase)

        // Rim Cameo strictly inside 12s..50s and never during a handoff.
        var activeCameo: ActiveCameo?
        if handoff == nil, seconds >= cameoWindowStart, seconds < cameoWindowEnd {
            if let chosen = chooseCameo(seed: frame.castSeed, anchorMinute: shift.anchorMinute,
                                        epochMinute: epochMinute, actor: actor, context: ctx) {
                activeCameo = evaluateCameo(chosen, seconds: seconds, actor: actor,
                                            season: season, festival: festival, flinch: flinch)
            }
        }

        var reaction = activeCameo?.reaction ?? .calm
        reaction.flinch = flinch

        let speed = frame.weather.freshness == .unavailable ? 0 : (frame.weather.windSpeed ?? 0)
        let strength = min(1, max(0.35, (speed - 10) / 40))

        return SecondHandCast(
            actor: actor,
            outgoing: outgoing,
            handoffProgress: handoff,
            cameo: activeCameo,
            windStrength: strength,
            reaction: reaction,
            shiftIndex: shift.shiftIndex,
            shiftLengthMinutes: shift.lengthMinutes
        )
    }

    /// Resolves the next distinct actor for a manual live re-roll (double-tap / iPad `R`).
    public static func nextManualActor(from current: SecondHandActor, seed: UInt64, step: Int,
                                       frame: DialFrame) -> SecondHandActor {
        let season = DialSeason.at(frame.date)
        let festival = DialFestival.at(frame.date, timeZone: frame.timeZone)
        let ctx = DrawContext(
            night: frame.isNight,
            dusk: frame.sky.sunAltitude >= -3 && frame.sky.sunAltitude < 12,
            moonIllumination: frame.sky.moonIllumination,
            weather: frame.weather,
            season: season,
            festival: festival
        )
        return drawActor(seed: seed ^ 0xA5A5_5A5A, shiftIndex: step, cooldown: [current], context: ctx)
    }

    // MARK: Internal deterministic engine

    struct DrawContext {
        var night: Bool
        var dusk: Bool
        var moonIllumination: Double
        var weather: WeatherFace
        var season: DialSeason
        var festival: DialFestival?
    }

    struct ResolvedShift {
        var actor: SecondHandActor
        var previousActor: SecondHandActor?
        var shiftIndex: Int
        var startMinute: Int
        var lengthMinutes: Int
        var anchorMinute: Int
    }

    static func resolveShift(seed: UInt64, anchorMinute: Int?, epochMinute: Int,
                             excludedFirst: SecondHandActor?, context: DrawContext) -> ResolvedShift {
        // Anchor at session start if supplied, else start of current UTC day (at most 720 steps).
        var anchor = anchorMinute ?? (epochMinute - ((epochMinute % 1440) + 1440) % 1440)
        if anchor > epochMinute { anchor = epochMinute }
        // Guard against arbitrarily long uptimes (> 24h continuous desk run) by sliding anchor in 24h blocks.
        if epochMinute - anchor > 1440 {
            let days = (epochMinute - anchor) / 1440
            anchor += days * 1440
        }

        var m = anchor
        var shiftIdx = 0
        var cooldown: [SecondHandActor] = excludedFirst.map { [$0] } ?? []
        var prev: SecondHandActor? = excludedFirst

        while true {
            let actor = drawActor(seed: seed, shiftIndex: shiftIdx, cooldown: cooldown, context: context)
            let len = 2 + Int(rand01(seed: seed, channel: UInt64(shiftIdx) &* 13 &+ 1) * 3) // 2, 3, or 4 min
            if epochMinute < m + len {
                return ResolvedShift(actor: actor, previousActor: prev, shiftIndex: shiftIdx,
                                     startMinute: m, lengthMinutes: len, anchorMinute: anchor)
            }
            prev = actor
            if !actor.isRare {
                cooldown.insert(actor, at: 0)
                if cooldown.count > 4 { cooldown.removeLast() }
            }
            m += len
            shiftIdx += 1
        }
    }

    /// Context-weighted actor selection with 4-shift resident cooldown and rarity tiers (spec §2.4).
    static func drawActor(seed: UInt64, shiftIndex: Int, cooldown: [SecondHandActor],
                          context: DrawContext) -> SecondHandActor {
        let rRare = rand01(seed: seed, channel: UInt64(shiftIndex) &* 17 &+ 3)
        let fullMoonOrMidAutumn = context.moonIllumination >= 0.95 || context.festival == .midAutumn

        let offline = context.weather.freshness == .unavailable
        let atm = context.weather.atmosphere
        let cat = offline ? nil : context.weather.category
        let severe = !offline && atm.isSevereHazard(category: cat)
        let precip = !offline && (atm.precipitation.phase != .none || cat == .rain || cat == .snow || cat == .storm)
        let heavyAir = !offline && atm.airQuality.isHeavyAir
        let allowComet = !severe && !precip && !heavyAir
        let allowRabbit = !severe && !heavyAir

        if context.night {
            if allowRabbit && fullMoonOrMidAutumn && rRare < 0.25 && !cooldown.prefix(1).contains(.jadeRabbit) {
                return .jadeRabbit
            }
            if rRare < 0.11 {
                let eligibleRares = SecondHandActor.rares.filter { rare in
                    switch rare {
                    case .comet: allowComet
                    case .jadeRabbit: allowRabbit
                    case .ghost: true
                    default: false
                    }
                }
                if !eligibleRares.isEmpty {
                    let idx = Int(rand01(seed: seed, channel: UInt64(shiftIndex) &* 19 &+ 5) * Double(eligibleRares.count)) % eligibleRares.count
                    let candidate = eligibleRares[idx]
                    if !cooldown.prefix(1).contains(candidate) { return candidate }
                }
            }
        } else if allowRabbit && rRare < 0.02 && !cooldown.prefix(1).contains(.jadeRabbit) {
            return .jadeRabbit
        }

        let weights = residentWeights(context: context)
        let orderedCandidates = SecondHandActor.residents + [.ghost]
        let eligibleAll = orderedCandidates.compactMap { actor -> (SecondHandActor, Double)? in
            guard let w = weights[actor], w > 0 else { return nil }
            return (actor, w)
        }
        let cooling = Set(cooldown.prefix(min(4, max(1, eligibleAll.count - 1))))
        var pool = eligibleAll.filter { !cooling.contains($0.0) }
        if pool.isEmpty {
            pool = eligibleAll
        }
        let total = pool.reduce(0.0) { $0 + $1.1 }
        var pick = rand01(seed: seed, channel: UInt64(shiftIndex) &* 23 &+ 7) * total
        for (actor, w) in pool {
            pick -= w
            if pick <= 0 { return actor }
        }
        return pool[0].0
    }

    static func residentWeights(context: DrawContext) -> [SecondHandActor: Double] {
        let offline = context.weather.freshness == .unavailable
        let atm = context.weather.atmosphere
        let cat = offline ? nil : context.weather.category
        let wind = offline ? 0 : (context.weather.windSpeed ?? 0)
        let severe = !offline && atm.isSevereHazard(category: cat)
        let precip = !offline && (atm.precipitation.phase != .none || cat == .rain || cat == .snow || cat == .storm)
        let highWind = !offline && (cat == .storm || wind >= highWindThreshold || atm.isWindyOrStronger)

        // True weather exclusions replacing the old unconditional 1.0 floor (spec §2.4, ticket 073).
        var blocked: Set<SecondHandActor> = []
        if severe {
            blocked.formUnion([.firefly, .paperPlane, .acrobat, .ants, .scarab, .jadeRabbit, .comet])
            if cat == .snow {
                blocked.formUnion([.paperBoat, .koi])
            }
        }
        if precip {
            blocked.formUnion([.firefly, .paperPlane, .comet])
        }

        var weights: [SecondHandActor: Double] = [:]
        for actor in SecondHandActor.residents {
            if blocked.contains(actor) {
                weights[actor] = 0
                continue
            }
            var w = 1.0
            switch actor {
            case .firefly where context.night || context.dusk:
                w = 2.8
            case .scarab where context.night || context.dusk:
                w = 2.6
            case .ants where !context.night:
                w = 2.5
            case .paperBoat where cat == .rain || cat == .overcast:
                w = 2.9
            case .paperPlane where cat == .clear && wind >= 6:
                w = 2.8
            case .koi where cat == .rain || context.season == .spring:
                w = 2.5
            default:
                break
            }
            weights[actor] = w
        }
        // Always retain >= 4 hardy actors in severe snow/blizzard (including Shy Ghost as a 4th cast member).
        if severe {
            weights[.ghost] = max(weights[.ghost] ?? 0, 1.0)
        }
        if highWind {
            // Wind Cloud rises to ~50% draw share instead of 100% takeover.
            let others = weights.filter { $0.key != .wind && $0.value > 0 }.values.reduce(0, +)
            weights[.wind] = max(1.0, others)
        }
        return weights
    }

    // MARK: Rim Cameo selection & evaluation

    /// ~40% per minute seeded trigger with max 2 consecutive cameo minutes and max 4 consecutive quiet minutes.
    static func cameoFires(seed: UInt64, anchorMinute: Int, epochMinute: Int) -> Bool {
        let start = max(anchorMinute, epochMinute - 8)
        var consec = 0
        var quiet = 0
        var fired = false
        for m in start...epochMinute {
            var fire = rand01(seed: seed, channel: UInt64(bitPattern: Int64(m)) &* 31 &+ 11) < 0.40
            if consec >= 2 { fire = false }
            if quiet >= 4 { fire = true }
            consec = fire ? consec + 1 : 0
            quiet = fire ? 0 : quiet + 1
            if m == epochMinute { fired = fire }
        }
        return fired
    }

    static func chooseCameo(seed: UInt64, anchorMinute: Int, epochMinute: Int,
                            actor: SecondHandActor, context: DrawContext) -> RimCameo? {
        guard cameoFires(seed: seed, anchorMinute: anchorMinute, epochMinute: epochMinute) else { return nil }
        let offline = context.weather.freshness == .unavailable
        let atm = context.weather.atmosphere
        let cat = offline ? nil : context.weather.category
        let severe = !offline && atm.isSevereHazard(category: cat)
        let clearSky = offline || atm.isClearSkyVisibility(category: cat)

        var eligible: [RimCameo] = [.seasonal]
        if actor == .mouse || actor == .koi { eligible += [.cat, .cat] }
        if !context.night && !severe { eligible.append(.escort) }
        if context.night && clearSky { eligible += [.nightSpark, .nightSpark] }
        if !severe && [.paperBoat, .paperPlane, .acrobat, .miniTrain].contains(actor) { eligible.append(.crane) }
        if !severe && [.mouse, .ants, .scarab, .miniTrain, .acrobat].contains(actor) { eligible.append(.hitchhiker) }
        let isRainOrStorm = !offline && (cat == .rain || cat == .storm)
        if isRainOrStorm || actor == .koi || actor == .paperBoat { eligible.append(.ripple) }
        if !severe && context.festival != nil { eligible += [.lantern, .lantern] }

        let idx = Int(rand01(seed: seed, channel: UInt64(bitPattern: Int64(epochMinute)) &* 37 &+ 13)
                      * Double(eligible.count)) % eligible.count
        return eligible[idx]
    }

    static func evaluateCameo(_ cameo: RimCameo, seconds s: Double, actor: SecondHandActor,
                              season: DialSeason, festival: DialFestival?, flinch: Double) -> ActiveCameo? {
        let (start, duration): (Double, Double) = switch cameo {
        case .cat: (12.0, 28.0)        // 12s..40s
        case .nightSpark: (14.0, 14.0) // 14s..28s
        default: (14.0, 20.0)          // 14s..34s
        }
        guard s >= start, s < start + duration else { return nil }
        let p = (s - start) / duration
        let opacity = min(1, min(p / 0.14, (1 - p) / 0.16))

        var catGap: Double?
        var catLeap = 0.0
        if cameo == .cat {
            let keys: [(Double, Double)] = [
                (0, 82), (0.18, 50), (0.45, 29), (0.52, catClosestGap), (0.62, 28), (0.82, 42), (1, 76),
            ]
            var g = keys.last!.1
            for i in 1..<keys.count where p <= keys[i].0 {
                let a = keys[i - 1], b = keys[i]
                let k = (p - a.0) / (b.0 - a.0)
                g = a.1 + (b.1 - a.1) * k * k * (3 - 2 * k)
                break
            }
            catGap = g
            catLeap = (p > 0.45 && p < 0.60) ? sin(.pi * (p - 0.45) / 0.15) : 0
        }

        var reaction = ActorReaction(flinch: flinch)
        switch cameo {
        case .cat:
            if let g = catGap, g < 40 {
                reaction.scared = true
                reaction.fast = true
            }
        case .hitchhiker:
            if p > 0.42 && p < 0.58 {
                reaction.hop = sin(.pi * (p - 0.42) / 0.16)
                reaction.puff = true
                reaction.wobble = true
            }
        case .ripple:
            if p > 0.35 && p < 0.65 {
                reaction.ripple = true
                reaction.fast = true
            }
        case .escort, .crane:
            if p > 0.30 && p < 0.70 {
                reaction.wiggle = true
                reaction.kick = true
            }
        case .lantern, .nightSpark:
            if p > 0.40 && p < 0.65 { reaction.shy = true }
        case .seasonal:
            break
        }

        return ActiveCameo(
            cameo: cameo,
            progress: p,
            opacity: opacity,
            catGap: catGap,
            catLeap: catLeap,
            season: season,
            festival: festival,
            reaction: reaction
        )
    }

    /// 0.3 s startled flinch pulse right after a GlassLightning strike in thunderstorm conditions.
    static func lightningFlinch(weather: WeatherFace, ambientPhase: Double) -> Double {
        guard weather.freshness != .unavailable, weather.category == .storm else { return 0 }
        let t = ambientPhase.truncatingRemainder(dividingBy: DialRenderer.lightningCycle)
        let norm = t < 0 ? t + DialRenderer.lightningCycle : t
        guard norm < lightningFlinchDuration else { return 0 }
        return sin(.pi * norm / lightningFlinchDuration)
    }

    /// Pure deterministic SplitMix64 hash returning a uniform double in `[0, 1)`.
    static func rand01(seed: UInt64, channel: UInt64) -> Double {
        var z = seed &+ (channel &* 0x9E37_79B9_7F4A_7C15) &+ 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z = z ^ (z >> 31)
        return Double(z % 100_000) / 100_000.0
    }
}
