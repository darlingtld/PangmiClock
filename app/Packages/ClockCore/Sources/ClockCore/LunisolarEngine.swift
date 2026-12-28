import Foundation
import Synchronization

/// A date in the Chinese lunisolar calendar.
public struct LunarDate: Sendable, Hashable {
    /// Gregorian year in which this lunar year's 正月 begins.
    public var year: Int
    /// Lunar month, 1...12.
    public var month: Int
    /// Day of the lunar month, 1...30.
    public var day: Int
    public var isLeapMonth: Bool

    public init(year: Int, month: Int, day: Int, isLeapMonth: Bool) {
        self.year = year
        self.month = month
        self.day = day
        self.isLeapMonth = isLeapMonth
    }
}

/// The Solar Term in force on a civil day.
public struct SolarTermState: Sendable, Equatable {
    /// 0 = 立春 Start of Spring (λ☉ 315°), increasing by 15° to 23 = 大寒 Major Cold.
    public var index: Int
    /// Exact instant the Sun reached this term's longitude.
    public var instant: Date
    /// True when `instant` falls inside the civil day.
    public var isEntryDay: Bool
}

/// One heavenly stem + earthly branch pair. Both are 0-based (0 = 甲, 0 = 子).
public struct Sexagenary: Sendable, Equatable {
    public var stem: Int
    public var branch: Int

    public init(stem: Int, branch: Int) {
        self.stem = stem
        self.branch = branch
    }
}

public struct FourPillars: Sendable, Equatable {
    public var year: Sexagenary
    public var month: Sexagenary
    public var day: Sexagenary
    public var hour: Sexagenary
}

/// Where the Gan-Zhi year and Zodiac animal change (spec §5.2).
public enum ZodiacYearBoundary: Sendable {
    case lunarNewYear
    case lichun
}

/// GB/T 33661-2017 Chinese calendar on Astronomy Engine.
///
/// Rules: months start on the Beijing-time day of each new moon; the month holding
/// the December solstice is month 11; when 13 months fall between consecutive
/// month-11 starts, the first one without a principal term (λ☉ multiple of 30°)
/// is the leap month and repeats the previous month's number.
public enum LunisolarEngine {
    static let beijingOffset: TimeInterval = 8 * 3600
    public static let beijing = TimeZone(secondsFromGMT: 8 * 3600)!

    // MARK: Day numbers

    /// Days since 1970-01-01 for a proleptic Gregorian civil date (Hinnant's days_from_civil).
    public static func dayNumber(year: Int, month: Int, day: Int) -> Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (month + 9) % 12
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    static func beijingDay(_ date: Date) -> Int {
        Int(((date.timeIntervalSince1970 + beijingOffset) / 86_400).rounded(.down))
    }

    static func beijingMidnight(_ day: Int) -> Date {
        Date(timeIntervalSince1970: Double(day) * 86_400 - beijingOffset)
    }

    // MARK: Month cycles (December solstice to December solstice)

    struct MonthLabel: Sendable {
        var year: Int
        var month: Int
        var leap: Bool
    }

    struct Cycle: Sendable {
        /// Beijing day numbers of month starts; one more element than `labels`.
        var starts: [Int]
        var labels: [MonthLabel]
    }

    static let cycles = Mutex<[Int: Cycle]>([:])

    static func cycle(solsticeYear y: Int) -> Cycle? {
        if let cached = cycles.withLock({ $0[y] }) { return cached }
        guard let computed = computeCycle(y) else { return nil }
        cycles.withLock { $0[y] = computed }
        return computed
    }

    static func decemberSolstice(_ year: Int) -> Date? {
        let start = beijingMidnight(dayNumber(year: year, month: 12, day: 1))
        return EphemerisEngine.nextSunLongitude(270, after: start, limitDays: 40)
    }

    static func computeCycle(_ y: Int) -> Cycle? {
        guard let ws1 = decemberSolstice(y), let ws2 = decemberSolstice(y + 1) else { return nil }
        let d1 = beijingDay(ws1), d2 = beijingDay(ws2)

        var moons: [Int] = []
        var cursor = ws1.addingTimeInterval(-35 * 86_400)
        while let newMoon = EphemerisEngine.nextNewMoon(after: cursor) {
            let day = beijingDay(newMoon)
            if day > d2 { break }
            moons.append(day)
            cursor = newMoon.addingTimeInterval(86_400)
        }
        guard let first = moons.lastIndex(where: { $0 <= d1 }),
              let last = moons.lastIndex(where: { $0 <= d2 }),
              last > first
        else { return nil }

        let starts = Array(moons[first...last])
        let monthCount = starts.count - 1
        let leapIndex = monthCount == 13
            ? (1..<monthCount).first { !containsPrincipalTerm(starts[$0], starts[$0 + 1]) }
            : nil

        var labels: [MonthLabel] = []
        var month = 11, year = y
        for i in 0..<monthCount {
            if i > 0 && i != leapIndex {
                month = month % 12 + 1
                if month == 1 { year = y + 1 }
            }
            labels.append(MonthLabel(year: year, month: month, leap: i == leapIndex))
        }
        return Cycle(starts: starts, labels: labels)
    }

    /// True when a principal term (λ☉ = 0°, 30°, …) falls on a Beijing day in [startDay, endDay).
    static func containsPrincipalTerm(_ startDay: Int, _ endDay: Int) -> Bool {
        let a = EphemerisEngine.sunLongitude(at: beijingMidnight(startDay))
        var b = EphemerisEngine.sunLongitude(at: beijingMidnight(endDay))
        if b < a { b += 360 }
        return (b / 30).rounded(.down) > (a / 30).rounded(.down)
    }

    // MARK: Public API

    /// Lunar date for a civil date, with month structure computed in Beijing time.
    public static func lunarDate(year: Int, month: Int, day: Int) -> LunarDate? {
        let target = dayNumber(year: year, month: month, day: day)
        for solsticeYear in [year - 1, year] {
            guard let c = cycle(solsticeYear: solsticeYear) else { continue }
            for i in 0..<c.labels.count where c.starts[i] <= target && target < c.starts[i + 1] {
                let label = c.labels[i]
                return LunarDate(year: label.year, month: label.month,
                                 day: target - c.starts[i] + 1, isLeapMonth: label.leap)
            }
        }
        return nil
    }

    /// The Solar Term in force at the end of the civil day [dayStart, dayEnd).
    public static func solarTerm(dayStart: Date, dayEnd: Date) -> SolarTermState? {
        let longitude = EphemerisEngine.sunLongitude(at: dayEnd)
        let sinceLichun = mod(longitude - 315, 360)
        let index = Int((sinceLichun / 15).rounded(.down)) % 24
        let target = mod(315 + 15 * Double(index), 360)
        guard let instant = EphemerisEngine.nextSunLongitude(
            target, after: dayEnd.addingTimeInterval(-20 * 86_400), limitDays: 25
        ) else { return nil }
        return SolarTermState(index: index, instant: instant,
                              isEntryDay: instant >= dayStart && instant < dayEnd)
    }

    /// Year, month (Jieqi-bounded, Five Tigers), day, and hour pillars.
    /// The day pillar changes at civil midnight in `timeZone`.
    public static func pillars(at date: Date, timeZone: TimeZone,
                               lunarYear: Int, boundary: ZodiacYearBoundary) -> FourPillars {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day, .hour], from: date)
        let civilYear = c.year!

        let lichun = EphemerisEngine.nextSunLongitude(
            315, after: beijingMidnight(dayNumber(year: civilYear, month: 1, day: 1)), limitDays: 60
        )
        let lichunYear = lichun.map { date >= $0 ? civilYear : civilYear - 1 } ?? civilYear
        let yearNumber = boundary == .lichun ? lichunYear : lunarYear
        let year = Sexagenary(stem: mod(yearNumber - 4, 10), branch: mod(yearNumber - 4, 12))

        let monthIndex = Int((mod(EphemerisEngine.sunLongitude(at: date) - 315, 360) / 30).rounded(.down))
        let tigerStem = mod(lichunYear - 4, 10) * 2 + 2
        let month = Sexagenary(stem: mod(tigerStem + monthIndex, 10), branch: mod(2 + monthIndex, 12))

        let dayIndex = mod(dayNumber(year: civilYear, month: c.month!, day: c.day!) + 2_440_577, 60)
        let day = Sexagenary(stem: dayIndex % 10, branch: dayIndex % 12)

        let hourBranch = ((c.hour! + 1) / 2) % 12
        let hour = Sexagenary(stem: mod(day.stem * 2 + hourBranch, 10), branch: hourBranch)

        return FourPillars(year: year, month: month, day: day, hour: hour)
    }

    static func mod(_ a: Int, _ n: Int) -> Int { ((a % n) + n) % n }
    static func mod(_ a: Double, _ n: Double) -> Double {
        let r = a.truncatingRemainder(dividingBy: n)
        return r < 0 ? r + n : r
    }
}
