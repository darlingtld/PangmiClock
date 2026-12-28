import Foundation

/// The three dial languages (spec: EN, zh-Hans, zh-Hant).
public enum DialLanguage: String, Sendable, Codable, CaseIterable {
    case english = "en"
    case simplifiedChinese = "zh-Hans"
    case traditionalChinese = "zh-Hant"

    public var isChinese: Bool { self != .english }

    public static func preferred(_ languages: [String] = Locale.preferredLanguages) -> DialLanguage {
        guard let zh = languages.first(where: { $0.hasPrefix("zh") }), languages.first == zh else {
            return .english
        }
        let traditional = ["Hant", "-TW", "-HK", "-MO"].contains { zh.contains($0) }
        return traditional ? .traditionalChinese : .simplifiedChinese
    }
}

/// The frameless date lines printed at 6 o'clock (spec §5.1).
public struct DialPrinting: Sendable, Equatable {
    public var gregorian: String
    /// "", "闰", "閏", or "Leap ".
    public var leapPrefix: String
    /// "冬月十八" or "11th Mo · 18".
    public var lunar: String
    /// The Solar Term that begins today, or nil. Calendars name a term only on the day it starts;
    /// printing it across its whole ~15-day span reads as if every one of those days were the term.
    public var solarTerm: String?
    public var language: DialLanguage

    /// - Parameter strictBeijingTime: use the Beijing civil date instead of the local one (Settings switch).
    public static func make(for date: Date, timeZone: TimeZone, language: DialLanguage,
                            strictBeijingTime: Bool = false) -> DialPrinting? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = strictBeijingTime ? LunisolarEngine.beijing : timeZone
        let c = cal.dateComponents([.year, .month, .day, .weekday], from: date)
        let dayStart = cal.startOfDay(for: date)
        guard let dayEnd = cal.date(byAdding: .day, value: 1, to: dayStart),
              let lunar = LunisolarEngine.lunarDate(year: c.year!, month: c.month!, day: c.day!),
              let term = LunisolarEngine.solarTerm(dayStart: dayStart, dayEnd: dayEnd)
        else { return nil }

        let f = CalendarNames.self
        return DialPrinting(
            gregorian: f.gregorianLine(weekday: c.weekday!, month: c.month!, day: c.day!, language: language),
            leapPrefix: lunar.isLeapMonth ? f.leapPrefix(language) : "",
            lunar: f.lunarLine(lunar, language: language),
            solarTerm: term.isEntryDay ? f.solarTerm(term.index, language: language) : nil,
            language: language
        )
    }
}

/// Localized names for the Gregorian and Chinese calendars.
public enum CalendarNames {
    static let weekdaysEN = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
    static let monthsEN = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
    static let weekdayHanzi = ["日", "一", "二", "三", "四", "五", "六"]

    static let lunarMonthsHans = ["正月", "二月", "三月", "四月", "五月", "六月", "七月", "八月", "九月", "十月", "冬月", "腊月"]
    static let lunarMonthsHant = ["正月", "二月", "三月", "四月", "五月", "六月", "七月", "八月", "九月", "十月", "冬月", "臘月"]
    static let lunarDays = [
        "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
        "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
        "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十",
    ]

    /// Index 0 = 立春 Start of Spring.
    static let termsHans = ["立春", "雨水", "惊蛰", "春分", "清明", "谷雨", "立夏", "小满", "芒种", "夏至", "小暑", "大暑",
                            "立秋", "处暑", "白露", "秋分", "寒露", "霜降", "立冬", "小雪", "大雪", "冬至", "小寒", "大寒"]
    static let termsHant = ["立春", "雨水", "驚蟄", "春分", "清明", "穀雨", "立夏", "小滿", "芒種", "夏至", "小暑", "大暑",
                            "立秋", "處暑", "白露", "秋分", "寒露", "霜降", "立冬", "小雪", "大雪", "冬至", "小寒", "大寒"]
    static let termsEN = ["Start of Spring", "Rain Water", "Awakening of Insects", "Spring Equinox", "Pure Brightness",
                          "Grain Rain", "Start of Summer", "Grain Buds", "Grain in Ear", "Summer Solstice", "Minor Heat",
                          "Major Heat", "Start of Autumn", "End of Heat", "White Dew", "Autumn Equinox", "Cold Dew",
                          "Frost's Descent", "Start of Winter", "Minor Snow", "Major Snow", "Winter Solstice",
                          "Minor Cold", "Major Cold"]

    public static let stems = ["甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸"]
    public static let branches = ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]
    static let zodiacHans = ["鼠", "牛", "虎", "兔", "龙", "蛇", "马", "羊", "猴", "鸡", "狗", "猪"]
    static let zodiacHant = ["鼠", "牛", "虎", "兔", "龍", "蛇", "馬", "羊", "猴", "雞", "狗", "豬"]
    static let zodiacEN = ["Rat", "Ox", "Tiger", "Rabbit", "Dragon", "Snake", "Horse", "Goat", "Monkey", "Rooster", "Dog", "Pig"]

    /// `weekday` uses Calendar's 1 = Sunday.
    public static func gregorianLine(weekday: Int, month: Int, day: Int, language: DialLanguage) -> String {
        switch language {
        case .english: "\(weekdaysEN[weekday - 1]) · \(monthsEN[month - 1]) \(day)"
        case .simplifiedChinese: "周\(weekdayHanzi[weekday - 1]) · \(month)月\(day)日"
        case .traditionalChinese: "週\(weekdayHanzi[weekday - 1]) · \(month)月\(day)日"
        }
    }

    public static func leapPrefix(_ language: DialLanguage) -> String {
        switch language {
        case .english: "Leap "
        case .simplifiedChinese: "闰"
        case .traditionalChinese: "閏"
        }
    }

    public static func lunarLine(_ date: LunarDate, language: DialLanguage) -> String {
        switch language {
        case .english: "\(ordinal(date.month)) Mo · \(date.day)"
        case .simplifiedChinese: lunarMonthsHans[date.month - 1] + lunarDays[date.day - 1]
        case .traditionalChinese: lunarMonthsHant[date.month - 1] + lunarDays[date.day - 1]
        }
    }

    public static func solarTerm(_ index: Int, language: DialLanguage) -> String {
        switch language {
        case .english: termsEN[index]
        case .simplifiedChinese: termsHans[index]
        case .traditionalChinese: termsHant[index]
        }
    }

    public static func zodiac(_ branch: Int, language: DialLanguage) -> String {
        switch language {
        case .english: zodiacEN[branch]
        case .simplifiedChinese: zodiacHans[branch]
        case .traditionalChinese: zodiacHant[branch]
        }
    }

    public static func ganZhi(_ s: Sexagenary) -> String { stems[s.stem] + branches[s.branch] }

    static func ordinal(_ n: Int) -> String {
        let suffix = switch n % 100 {
        case 11, 12, 13: "th"
        default: switch n % 10 { case 1: "st"; case 2: "nd"; case 3: "rd"; default: "th" }
        }
        return "\(n)\(suffix)"
    }
}
