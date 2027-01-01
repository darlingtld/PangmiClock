import ClockCore
import Foundation

/// The 5 personified **Hour-Hand Residents** sharing the Keeper Carriage and all 7 feels-like outfits (spec §2.2).
public enum HourHandResident: String, CaseIterable, Sendable, Equatable, Hashable {
    case keeper
    case pangmiCat
    case littleBear
    case littleFox
    case littleRabbit

    public func name(_ language: DialLanguage) -> String {
        let (en, hans, hant): (String, String, String) = switch self {
        case .keeper: ("Temperature Keeper", "温守小人", "溫守小人")
        case .pangmiCat: ("Pangmi Cat", "胖咪橘猫", "胖咪橘貓")
        case .littleBear: ("Little Bear", "小棕熊", "小棕熊")
        case .littleFox: ("Little Fox", "小狐狸", "小狐狸")
        case .littleRabbit: ("Little Rabbit", "小白兔", "小白兔")
        }
        switch language {
        case .english: return en
        case .simplifiedChinese: return hans
        case .traditionalChinese: return hant
        }
    }

    /// Next resident in deterministic manual-swap order (long-press Carriage or `k` key).
    public var next: HourHandResident {
        let all = Self.allCases
        let idx = all.firstIndex(of: self) ?? 0
        return all[(idx + 1) % all.count]
    }

    /// Deterministic hourly rotation: 40% Keeper, 15% each animal; avoids repeating the same non-Keeper animal back-to-back.
    public static func resolve(for frame: DialFrame) -> HourHandResident {
        if let override = frame.residentOverride { return override }
        let epochHour = Int(floor(frame.date.timeIntervalSince1970 / 3600.0))
        return resolve(epochHour: epochHour, seed: frame.castSeed)
    }

    public static func resolve(epochHour: Int, seed: UInt64) -> HourHandResident {
        let mask: UInt64 = 0x5245_5349 // "RESI"
        let s = seed ^ mask
        var prev: HourHandResident? = nil
        // Walk a 6-hour window so consecutive-hour non-Keeper anti-repeat is deterministic and O(1).
        for h in (epochHour - 5)...epochHour {
            let r = SecondHandCast.rand01(seed: s, channel: UInt64(bitPattern: Int64(h)) &* 43 &+ 13)
            var pool: [(HourHandResident, Double)] = [
                (.keeper, 0.40),
                (.pangmiCat, 0.15),
                (.littleBear, 0.15),
                (.littleFox, 0.15),
                (.littleRabbit, 0.15),
            ]
            if let prev, prev != .keeper {
                pool.removeAll { $0.0 == prev }
            }
            let total = pool.reduce(0.0) { $0 + $1.1 }
            var acc = 0.0
            let target = r * total
            var picked: HourHandResident = .keeper
            for (res, w) in pool {
                acc += w
                if target <= acc { picked = res; break }
            }
            prev = picked
        }
        return prev ?? .keeper
    }
}

/// The 19 living automaton vignettes performed by the Hour-Hand Resident (spec §2.2 & §2.4).
public enum KeeperVignette: String, CaseIterable, Sendable, Equatable, Hashable {
    // Posture transformations (universal)
    case sitSwing
    case stretch
    case dance
    case peer
    // Personified everyday moods (map-007)
    case peekBehind
    case sing
    case boredSleep
    case readBook
    // Outfit- & weather-aware micro-props
    case warmCup
    case snowball
    case spyglass
    case popsicle
    case rainPlay
    // Climate reactions (map-011)
    case wipeGlass
    case braceHat
    case warmHands
    // Circadian & top-of-hour rituals
    case doze
    case stargaze
    case hatTip

    /// Static vignettes suitable for Home Screen widget `.snapshot` entries.
    public var isWidgetFriendly: Bool {
        self != .hatTip && self != .peekBehind
    }
}

/// Active direct-tap reaction triggered when tapping the Temperature Keeper live (spec §6.5).
public struct KeeperTapEvent: Sendable, Equatable {
    public var vignette: KeeperVignette
    /// 0...1 across the 0.8 s delighted hop bounce (0 once elapsed >= 0.8 s).
    public var bounce: Double
    /// Seconds elapsed since the tap (drives the 5.5 s vignette envelope).
    public var elapsed: Double

    public static let bounceDuration = 0.8
    public static let vignetteDuration = 5.5

    public init(vignette: KeeperVignette, bounce: Double, elapsed: Double) {
        self.vignette = vignette
        self.bounce = min(1, max(0, bounce))
        self.elapsed = max(0, elapsed)
    }
}

/// Complete kinematic and micro-prop pose for rendering the Temperature Keeper on one frame.
public struct KeeperPose: Sendable, Equatable {
    public var breath: Double = 0
    public var blink: Bool = false
    public var lean: Double = 0
    public var hop: Double = 0
    public var shiver: Double = 0
    /// 0 = standing, 1 = seated on the hour hand (Snowman squishes smoothly downward).
    public var sit: Double = 0
    /// 0...1 vertical body stretch for Big Stretch & Yawn.
    public var stretch: Double = 0
    /// Legacy right-arm wave radians (kept for smooth gesture blending).
    public var wave: Double = 0
    public var waveSwing: Double = 0
    /// Combined vertical offset in Keeper units (negative is upward).
    public var bob: Double { -(hop + breath) }
    /// Independent arm rotations in radians (0 = neutral resting).
    public var leftArm: Double = 0
    public var rightArm: Double = 0
    /// 0 = left foot lifted, 1 = right foot lifted (minute-hand stepping hop or dance).
    public var liftedFoot: Int? = nil
    /// Alternating shin swing (-1...1) when seated (`sit > 0.15`).
    public var leftLegSwing: Double = 0
    public var rightLegSwing: Double = 0
    /// Head tilt (radians), nod (0...1), hat tilt (radians), horizontal glance (-1...1).
    public var headTilt: Double = 0
    public var headNod: Double = 0
    public var hatTilt: Double = 0
    public var glanceX: Double = 0
    /// Umbrella sway (radians) and melting fan angle (radians).
    public var sway: Double = 0
    public var fan: Double = 0
    /// Active vignette and its smoothstep 0...1 envelope (0 = calm standing).
    public var vignette: KeeperVignette? = nil
    public var envelope: Double = 0
    /// 0...1 startled flinch during a thunderstorm GlassLightning flash.
    public var flinch: Double = 0
    /// 0...1 direct tap bounce progress.
    public var tapBounce: Double = 0
    /// Hour-hand angle in degrees (used for 12-hour adaptive seated drop).
    public var hourDeg: Double = 0
    /// Continuous animation clock for steam wisps, snowball arc, droplets, and floating `z`s.
    public var t: Double = 0

    public static let rest = KeeperPose()
}

/// Pure, deterministic director resolving the Temperature Keeper's pose, 6-level preemption stack,
/// cross-hand glances, and WidgetKit `.snapshot` variations (spec §2.4).
public enum KeeperDirector {
    public static let easeDuration = 0.7
    public static let firstGlanceQuiet = 1.5
    public static let topOfHourDuration = 2.5
    public static let stepDuration = 0.9 // 0s..0.9s every-minute stepping hop
    public static let standUpLead = 0.6  // 59.4s..60.0s smooth stand-up before minute step

    /// Resolves the authoritative `KeeperPose` for `frame`.
    public static func resolve(for frame: DialFrame, hourDeg: Double, minuteDeg: Double,
                               secondDeg: Double, minuteNumber: Int) -> KeeperPose {
        // StandBy monochrome, disabled Dial Companions, Reduce Motion / 1 Hz throttle, and Scrub preview stay calm.
        guard frame.ink == .fullColor,
              frame.companionsEnabled,
              frame.motion != .still,
              !frame.isPreview else {
            var p = KeeperPose.rest
            p.hourDeg = hourDeg
            return p
        }

        // Home Screen full-color widgets sample one context-eligible static vignette per timeline entry.
        if frame.motion == .snapshot {
            return resolveSnapshot(for: frame, hourDeg: hourDeg)
        }

        let t = frame.ambientPhase
        let s = frame.secondsIntoMinute
        let storm = frame.weather.prop == .umbrellaInsideOut
        let offline = frame.weather.freshness == .unavailable
        let atm = frame.weather.atmosphere
        let cat = offline ? nil : frame.weather.category
        let feels = frame.weather.feelsLike ?? frame.weather.temperature ?? 18.0
        let windy = !offline && atm.isWindyOrStronger
        let blizzard = !offline && atm.isBlizzard(category: cat)
        let deepFreeze = !offline && feels <= -10.0
        let oppressive = !offline && atm.mugginess == .oppressive && feels >= 26.0
        let foggy = !offline && (cat == .mist || atm.fogKind != .none)

        // 6. Ambient baseline: gentle breathing, natural blinking, and all-weather baseline kinematics (spec §2.2).
        let blinkCycle = foggy ? 5.8 : 4.7
        var pose = KeeperPose(
            breath: (oppressive ? 0.022 : 0.016) * sin(t * (oppressive ? 2.6 : 2.0)),
            blink: (t + 1.3).truncatingRemainder(dividingBy: blinkCycle) < 0.14,
            sway: storm ? 0.30 * sin(t * 9.0) : (windy ? 0.18 * sin(t * 6.5) : 0.08 * sin(t * 1.6)),
            fan: 0.55 * sin(t * (oppressive ? 9.75 : 7.5)),
            hourDeg: hourDeg,
            t: t
        )
        if storm {
            pose.lean = 0.18 + 0.08 * sin(t * 7.0)
            pose.shiver = 0.018 * sin(t * 36.0)
        } else {
            if windy {
                let windLean = min(0.16, 0.08 + max(0.0, (atm.wind.speedKmh - 29.0) / 250.0))
                pose.lean = windLean + 0.03 * sin(t * 5.0)
            }
            if blizzard || deepFreeze {
                pose.shiver = 0.010 * sin(t * 28.0)
                if blizzard { pose.lean = max(pose.lean, 0.15) }
            }
            if foggy {
                pose.glanceX = 0.35 * sin(t * 0.9)
            }
        }

        // Priority 1 overlay: thunderstorm GlassLightning 0.3 s startle.
        let flinch = SecondHandCast.lightningFlinch(weather: frame.weather, ambientPhase: t)
        pose.flinch = flinch

        // Determine highest active motion driver across Priorities 2 -> 5.
        let isTopOfHour = minuteNumber == 0 && s < topOfHourDuration

        if let tap = frame.keeperTap, tap.elapsed < KeeperTapEvent.vignetteDuration {
            // Priority 2: Direct user tap reaction + immediate fresh vignette.
            let ei = smoothstep(0, 0.35, tap.elapsed)
            let eo = smoothstep(0, easeDuration, KeeperTapEvent.vignetteDuration - tap.elapsed)
            let env = min(ei, eo)
            applyVignette(tap.vignette, env: env, t: t, prop: frame.weather.prop, to: &pose)
            pose.tapBounce = tap.bounce
            if tap.bounce > 0 {
                let b = sin(.pi * tap.bounce)
                pose.hop = max(pose.hop, 0.18 * b)
                pose.leftArm = 1.9 * b
                pose.rightArm = -1.9 * b
            }
        } else if isTopOfHour && !storm {
            // Priority 3: Top-of-hour `:00` Hat Tip celebration (2.5 s).
            let env = min(smoothstep(0, 0.4, s), smoothstep(0, 0.5, topOfHourDuration - s))
            applyVignette(.hatTip, env: env, t: t, prop: frame.weather.prop, to: &pose)
        } else if s < stepDuration {
            // Priority 4: Every-minute stepping hop (0s..0.9s).
            let k = s / stepDuration
            pose.hop = 0.08 * sin(.pi * k)
            pose.lean = 0.08 * sin(.pi * k) * (minuteNumber.isMultiple(of: 2) ? 1 : -1)
            pose.liftedFoot = minuteNumber % 2
        } else if !storm {
            // Priority 5: Scheduled seeded Keeper Vignette (8–16 s quiet, 5–7 s vignette, ~1.5 s first-glance opener).
            let scheduled = resolveScheduledVignette(for: frame)
            if let v = scheduled.vignette, scheduled.envelope > 0.001 {
                // Smooth stand-up over 59.4s..60.0s before the minute-hand step so seated poses never snap.
                let standUpMask = s >= (60.0 - standUpLead) ? smoothstep(0, standUpLead, 60.0 - s) : 1.0
                let env = scheduled.envelope * standUpMask
                if env > 0.001 {
                    applyVignette(v, env: env, t: t, prop: frame.weather.prop, to: &pose)
                }
            }
        }

        // Subtle cross-hand micro-reactions (never interrupt main vignette or sleeping/peeking/spyglass).
        if pose.vignette != .doze && pose.vignette != .boredSleep
            && pose.vignette != .peekBehind && pose.vignette != .spyglass && !storm {
            if s < 1.2 {
                // Glance toward scheduled Minute-Hand Mover arrival.
                let d = shortestAngleDelta(from: hourDeg, to: minuteDeg)
                pose.glanceX = max(-1, min(1, d / 45.0)) * smoothstep(0, 0.4, 1.2 - s)
            } else if let tap = frame.minuteTap,
                      tap.elapsed >= MinuteMoverTapEvent.impactTime,
                      tap.elapsed < MinuteMoverTapEvent.impactTime + 1.0 {
                // Glance toward a tapped Minute-Hand Mover preview on impact.
                let d = shortestAngleDelta(from: hourDeg, to: minuteDeg)
                let rem = (MinuteMoverTapEvent.impactTime + 1.0) - tap.elapsed
                pose.glanceX = max(-1, min(1, d / 45.0)) * smoothstep(0, 0.35, rem)
            } else {
                let d = shortestAngleDelta(from: hourDeg, to: secondDeg)
                if abs(d) < 18.0 {
                    let passChance = SecondHandCast.rand01(
                        seed: frame.castSeed,
                        channel: UInt64(bitPattern: Int64(minuteNumber)) &* 41 &+ 9
                    )
                    if passChance < 0.35 {
                        pose.glanceX = max(-1, min(1, d / 18.0))
                        if pose.vignette == nil && passChance < 0.15 {
                            pose.wave = 0.55 * sin((1 - abs(d) / 18.0) * .pi)
                        }
                    }
                }
            }
        }

        // Apply Priority 1 storm lightning startle overlay on top of final pose.
        if flinch > 0 {
            pose.shiver += 0.03 * sin(t * 50.0) * flinch
            pose.hop = max(pose.hop, 0.08 * flinch)
        }

        return pose
    }

    /// Context-eligible vignettes with weather, wind, visibility, and mask gates (spec §2.4, tickets 072 & 074).
    public static func eligibleVignettes(for frame: DialFrame) -> [(KeeperVignette, Double)] {
        let outfit = frame.weather.outfit
        let prop = frame.weather.prop
        if prop == .umbrellaInsideOut { return [] }

        let offline = frame.weather.freshness == .unavailable
        let atm = frame.weather.atmosphere
        let cat = offline ? nil : frame.weather.category
        let umbrella = prop.holdsUmbrella
        let wearsMask = !offline && frame.weather.wearsMask
        let severe = !offline && atm.isSevereHazard(category: cat)
        let windy = !offline && atm.isWindyOrStronger
        let blizzard = !offline && atm.isBlizzard(category: cat)
        let night = frame.isNight
        let dawn = frame.sky.sunAltitude >= 0 && frame.sky.sunAltitude < 15 && frame.sky.sunRising
        let clearSky = offline || atm.isClearSkyVisibility(category: cat)
        let cloudy = cat == .overcast || cat == .mist
        let feels = frame.weather.feelsLike ?? frame.weather.temperature ?? 18.0
        let hour24 = Calendar(identifier: .gregorian).dateComponents(in: frame.timeZone, from: frame.date).hour ?? 12
        let afternoon = hour24 >= 13 && hour24 <= 17
        let resident = HourHandResident.resolve(for: frame)

        // Severe hazards (hail, gale, blizzard, severe/blowing dust) disable all leisure/outdoor vignettes
        // (including `stretch`, ticket 074) and focus exclusively on climate-matched reactions.
        if severe {
            var pool: [(KeeperVignette, Double)] = [(.peer, 1.0)]
            if windy || blizzard || atm.airQuality.isBlowingDust {
                pool.append((.braceHat, 3.0))
            }
            if feels <= 5.0 && !umbrella && !wearsMask {
                pool.append((.warmHands, 2.5))
            }
            if outfit == .snowman || prop == .snowDusting {
                pool.append((.snowball, 2.0))
            }
            return pool
        }

        var pool: [(KeeperVignette, Double)] = [
            (.sitSwing, 1.0),
            (.stretch, dawn ? 2.5 : 1.0),
            (.peer, 1.0),
            (.boredSleep, (!night && (afternoon || cloudy)) ? 2.0 : 1.0),
        ]
        if !windy {
            pool.append((.dance, 1.0))
        }
        // Happy singing boosted on clear/partly-cloudy mild days; suppressed while wearing a mask.
        if !wearsMask {
            let singWeight = (!night && clearSky && feels >= 10 && feels <= 30) ? 2.5 : 1.0
            pool.append((.sing, singWeight))
        }
        // Quiet miniature book reading in dry, calm-to-breezy, dust-free weather.
        let dry = offline || (atm.precipitation.phase == .none && cat != .rain && cat != .snow && cat != .storm)
        if !umbrella && dry && !windy && atm.airQuality.dustTier == nil {
            pool.append((.readBook, 1.6))
        }
        // True behind-the-blade hide-and-peek (excluded on snow-sculptures and umbrellas).
        if outfit != .snowman && !umbrella {
            let playfulBoost = (resident == .pangmiCat || resident == .littleFox) ? 0.5 : 0.0
            pool.append((.peekBehind, 2.0 + playfulBoost))
        }
        if (outfit == .parka || outfit == .bundled) && !umbrella && !wearsMask {
            pool.append((.warmCup, 2.5))
        }
        if outfit == .snowman || prop == .snowDusting {
            pool.append((.snowball, 2.5))
        }
        if (outfit == .content || outfit == .bundled || outfit == .offline) && !umbrella && clearSky {
            pool.append((.spyglass, 2.5))
        }
        if (outfit == .summer || outfit == .melting) && !umbrella && !wearsMask {
            pool.append((.popsicle, 2.5))
        }
        // Rain play is strictly for mild liquid rain/drizzle (never freezing rain, hail, or storm).
        let mildRain = prop == .umbrella && atm.precipitation.phase != .freezingRain && atm.precipitation.phase != .hail
        if mildRain {
            pool.append((.rainPlay, 2.8))
        }
        if night {
            pool.append((.doze, 2.5))
            if !umbrella && clearSky {
                pool.append((.stargaze, 2.5))
            }
        }
        // 3 climate vignettes (map-011): fog/overcast glass-wipe, windy hat-brace, cold hand-warming.
        if !offline && (cat == .mist || cat == .overcast) {
            pool.append((.wipeGlass, 2.5))
        }
        if windy || atm.airQuality.isBlowingDust {
            pool.append((.braceHat, 3.0))
        }
        if !offline && feels <= 5.0 && !umbrella && !wearsMask {
            pool.append((.warmHands, 2.5))
        }
        return pool
    }

    /// Resolves the currently active vignette for `frame`, or `nil` when calm/standing.
    public static func activeVignette(for frame: DialFrame) -> KeeperVignette? {
        let angles = frame.handAngles()
        return resolve(for: frame, hourDeg: angles.hour, minuteDeg: angles.minute,
                       secondDeg: frame.isPreview ? 0 : frame.seconds * 6,
                       minuteNumber: angles.minuteNumber).vignette
    }

    /// Picks a fresh non-repeating vignette when the user directly taps the Temperature Keeper.
    public static func nextTapVignette(excluding current: KeeperVignette?, seed: UInt64, step: Int,
                                       frame: DialFrame) -> KeeperVignette {
        let pool = eligibleVignettes(for: frame)
        guard !pool.isEmpty else { return .peer }
        let filtered = pool.filter { $0.0 != current }
        let candidates = filtered.isEmpty ? pool : filtered
        return weightedPick(from: candidates, r: SecondHandCast.rand01(seed: seed ^ 0x5C5C_C5C5, channel: UInt64(step) &* 31 &+ 7))
    }

    // MARK: Internal scheduling & kinematics

    struct ScheduledVignette {
        var vignette: KeeperVignette?
        var envelope: Double
        var cycleIndex: Int
    }

    static func resolveScheduledVignette(for frame: DialFrame) -> ScheduledVignette {
        let pool = eligibleVignettes(for: frame)
        guard !pool.isEmpty else { return ScheduledVignette(vignette: nil, envelope: 0, cycleIndex: 0) }

        // Deterministic elapsed time within current session day (wraps cleanly every 24h to keep cycle walk bounded).
        let anchorSec: TimeInterval
        if let m = frame.castAnchorMinute {
            anchorSec = TimeInterval(m * 60)
        } else {
            let day = floor(frame.date.timeIntervalSince1970 / 86_400) * 86_400
            anchorSec = day
        }
        var elapsed = frame.date.timeIntervalSince1970 - anchorSec
        if elapsed < 0 { elapsed = 0 }
        if elapsed > 86_400 { elapsed = elapsed.truncatingRemainder(dividingBy: 86_400) }

        var cursor = 0.0
        var cycle = 0
        var cooldown: [KeeperVignette] = []
        let maxCool = min(3, max(0, pool.count - 1))

        while true {
            let quietLen = cycle == 0
                ? firstGlanceQuiet
                : 8.0 + SecondHandCast.rand01(seed: frame.castSeed, channel: UInt64(cycle) &* 19 &+ 3) * 8.0 // 8..16 s
            let vigLen = 5.0 + SecondHandCast.rand01(seed: frame.castSeed, channel: UInt64(cycle) &* 23 &+ 5) * 2.0 // 5..7 s

            let blocked = Set(cooldown.prefix(maxCool))
            let filtered = pool.filter { !blocked.contains($0.0) }
            let candidates = filtered.isEmpty ? pool : filtered
            let chosen = weightedPick(
                from: candidates,
                r: SecondHandCast.rand01(seed: frame.castSeed, channel: UInt64(cycle) &* 29 &+ 7)
            )

            if elapsed < cursor + quietLen {
                return ScheduledVignette(vignette: nil, envelope: 0, cycleIndex: cycle)
            }
            let vigStart = cursor + quietLen
            if elapsed < vigStart + vigLen {
                let u = elapsed - vigStart
                let env = min(smoothstep(0, easeDuration, u), smoothstep(0, easeDuration, vigLen - u))
                return ScheduledVignette(vignette: chosen, envelope: env, cycleIndex: cycle)
            }
            cooldown.insert(chosen, at: 0)
            if cooldown.count > 3 { cooldown.removeLast() }
            cursor = vigStart + vigLen
            cycle += 1
        }
    }

    static func resolveSnapshot(for frame: DialFrame, hourDeg: Double) -> KeeperPose {
        var pose = KeeperPose(hourDeg: hourDeg, t: 2.4)
        if frame.weather.prop == .umbrellaInsideOut {
            pose.lean = 0.22
            pose.sway = 0.25
            return pose
        }
        if frame.weather.freshness != .unavailable && frame.weather.atmosphere.isWindyOrStronger {
            pose.lean = 0.12
            pose.sway = 0.10
        }
        let pool = eligibleVignettes(for: frame).filter { $0.0.isWidgetFriendly }
        guard !pool.isEmpty else { return pose }
        let bucket = Int(floor(frame.ambientPhase.truncatingRemainder(dividingBy: 1000) + 1000)) % 1000
        let r = SecondHandCast.rand01(seed: frame.castSeed ^ 0x1234_5678, channel: UInt64(bucket) &* 17 &+ 3)
        let chosen = weightedPick(from: pool, r: r)
        applyVignette(chosen, env: 1.0, t: 2.4, prop: frame.weather.prop, to: &pose)
        return pose
    }

    static func applyVignette(_ v: KeeperVignette, env: Double, t: Double, prop: KeeperProp, to p: inout KeeperPose) {
        p.vignette = v
        p.envelope = env
        let umbrella = prop == .umbrella
        switch v {
        case .sitSwing:
            p.sit = env
            p.lean = -0.06 * env
            p.leftLegSwing = sin(t * 4.4) * env
            p.rightLegSwing = -sin(t * 4.4) * env
            p.leftArm = 0.25 * env
            p.rightArm = umbrella ? 0 : -0.25 * env
            p.hatTilt = 0.10 * sin(t * 2.2) * env
        case .stretch:
            p.stretch = env
            p.leftArm = 2.35 * env
            p.rightArm = umbrella ? 0 : -2.35 * env
            p.headTilt = -0.10 * env
        case .dance:
            p.hop = 0.11 * abs(sin(t * 6.2)) * env
            p.lean = 0.14 * sin(t * 3.1) * env
            p.leftArm = (0.9 + 0.65 * sin(t * 6.2)) * env
            p.rightArm = umbrella ? 0 : (-0.9 + 0.65 * sin(t * 6.2)) * env
            p.liftedFoot = sin(t * 6.2) >= 0 ? 0 : 1
        case .peer:
            p.lean = 0.15 * env
            p.glanceX = sin(t * 2.0) * env
            p.leftArm = 1.85 * env
        case .peekBehind:
            // Ducks behind the Hour Hand blade & Carriage rear, peeking crown/ears + darting eyes over the rim.
            p.glanceX = sin(t * 2.4) * env
            p.headTilt = 0.14 * env
        case .sing:
            // Happy closed-eye rhythmic sway with open arms and rising musical notes.
            p.lean = 0.10 * sin(t * 4.8) * env
            p.headTilt = 0.12 * sin(t * 4.8) * env
            p.leftArm = (0.7 + 0.45 * abs(sin(t * 4.8))) * env
            if !umbrella { p.rightArm = (-0.7 - 0.45 * abs(sin(t * 4.8))) * env }
            p.hop = 0.025 * abs(sin(t * 4.8)) * env
        case .boredSleep:
            // Daytime yawn-to-nap leaning softly onto the Carriage rim with rising `z` bubbles.
            p.headNod = (0.65 + 0.25 * sin(t * 1.2)) * env
            p.headTilt = 0.14 * env
            p.lean = 0.05 * env
        case .readBook:
            // Quietly holds an open miniature hardcover book, occasionally looking up at the sky.
            p.leftArm = 0.75 * env
            if !umbrella { p.rightArm = -0.75 * env }
            let lookUp = sin(t * 1.1) > 0.72
            p.headNod = (lookUp ? -0.15 : 0.35) * env
            p.headTilt = 0.05 * sin(t * 1.6) * env
        case .warmCup:
            p.leftArm = -0.60 * env
            p.rightArm = 0.60 * env
            p.headNod = (0.35 + 0.25 * sin(t * 2.8)) * env
        case .snowball:
            p.rightArm = (-1.1 - 0.5 * sin(t * 5.2)) * env
            p.hop = 0.05 * abs(sin(t * 5.2)) * env
        case .spyglass:
            p.rightArm = -1.65 * env
            p.headTilt = -0.12 * env
            p.glanceX = 0.8 * env
        case .popsicle:
            p.rightArm = -1.25 * env
            p.headTilt = 0.10 * sin(t * 3.5) * env
        case .rainPlay:
            // Umbrella sits on right (`cx = +0.18`), so tilt umbrella right and catch droplets with free left hand.
            p.leftArm = 1.15 * env
            p.lean = -0.08 * env
            p.sway += 0.22 * env
        case .doze:
            p.headNod = (0.75 + 0.35 * sin(t * 2.2)) * env
            p.headTilt = 0.22 * env
            p.lean = 0.08 * env
        case .stargaze:
            p.headTilt = -0.20 * env
            p.lean = -0.08 * env
        case .wipeGlass:
            // Raised left hand wipes a gentle arc across the fogged crystal with curious head tilt.
            p.leftArm = (1.65 + 0.35 * sin(t * 3.8)) * env
            p.headTilt = 0.14 * sin(t * 1.9) * env
            p.glanceX = 0.45 * sin(t * 1.9) * env
        case .braceHat:
            // Presses hat brim / shields ears while leaning into a strong gust.
            p.lean = max(p.lean, 0.16 * env)
            p.leftArm = 2.05 * env
            if !umbrella { p.rightArm = -1.65 * env }
            p.hatTilt = -0.14 * env
        case .warmHands:
            // Rubs hands together near mouth with warm breath puff (or snowman snow-pat).
            p.leftArm = (-0.55 + 0.14 * sin(t * 7.0)) * env
            if !umbrella { p.rightArm = (0.55 - 0.14 * sin(t * 7.0)) * env }
            p.headNod = 0.22 * env
        case .hatTip:
            p.hop = 0.15 * sin(env * .pi)
            p.rightArm = umbrella ? 0 : -2.15 * env
            p.leftArm = umbrella ? 1.9 * env : 0.4 * env
            p.hatTilt = 0.26 * env
        }
    }

    private static func weightedPick(from pool: [(KeeperVignette, Double)], r: Double) -> KeeperVignette {
        let total = pool.reduce(0.0) { $0 + $1.1 }
        var pick = r * total
        for (item, w) in pool {
            pick -= w
            if pick <= 0 { return item }
        }
        return pool[0].0
    }

    private static func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
        let u = min(1, max(0, (x - e0) / (e1 - e0)))
        return u * u * (3 - 2 * u)
    }

    private static func shortestAngleDelta(from a: Double, to b: Double) -> Double {
        var d = (b - a).truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        return d
    }
}
