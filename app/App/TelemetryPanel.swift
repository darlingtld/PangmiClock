import ClockCore
import DialKit
import SwiftUI

/// Numeric details that never sit on the dial (spec §5.2, §6.3), in the dial language.
///
/// Inputs change at most once a minute; used with `.equatable()` so the rise/set and
/// Solar Term searches run once a minute instead of on every animation frame.
struct TelemetryPanel: View, Equatable {
    enum Layout: Equatable {
        /// iPad landscape: one column beside the dial.
        case column
        /// iPad portrait: three cards side by side under the dial.
        case row
        /// iPhone: a sheet.
        case sheet
    }

    /// Minute-rounded display time.
    let date: Date
    let place: Place
    let language: DialLanguage
    let boundary: ZodiacYearBoundary
    let snapshot: WeatherSnapshot?
    let archive: WeatherSnapshot?
    let passActive: Bool
    var activeActor: SecondHandActor? = nil
    var layout: Layout = .sheet

    struct Section: Identifiable {
        let id: String
        let title: String
        var rows: [(String, String)] = []
        var note: String?
    }

    var body: some View {
        let sections = [weatherSection(), skySection(), almanacSection()]
        ScrollView {
            if layout == .row {
                VStack(spacing: 10) {
                    HStack(alignment: .top, spacing: 14) { ForEach(sections) { card($0) } }
                    companionFootnote
                    attribution
                }
            } else {
                VStack(spacing: 14) {
                    ForEach(sections) { card($0) }
                    companionFootnote
                    attribution
                }
                .padding(layout == .sheet ? 20 : 0)
            }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .environment(\.colorScheme, .dark)
    }

    // MARK: Cards

    private func card(_ s: Section) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(s.title)
                .font(.caption.weight(.semibold))
                .tracking(1.2)
                .textCase(.uppercase)
                .foregroundStyle(DialTheme.gold)
                .padding(.bottom, 6)
            ForEach(s.rows.indices, id: \.self) { i in
                let label = Text(s.rows[i].0).foregroundStyle(.white.opacity(0.55))
                let value = Text(s.rows[i].1).foregroundStyle(.white.opacity(0.92)).monospacedDigit()
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    // Narrow portrait cards: fixed label column, one value size, no squeezing.
                    label.lineLimit(1).fixedSize()
                        .frame(width: layout == .row ? (language.isChinese ? 64 : 96) : nil, alignment: .leading)
                    if layout != .row { Spacer(minLength: 10) }
                    value.lineLimit(layout == .row ? 2 : 1)
                        .frame(maxWidth: layout == .row ? .infinity : nil, alignment: .leading)
                }
                .font(layout == .row ? .subheadline : .callout)
                .padding(.vertical, layout == .row ? 4 : 7)
                if i < s.rows.count - 1 {
                    Rectangle().fill(.white.opacity(0.08)).frame(height: 0.5)
                }
            }
            if let note = s.note {
                Text(note).font(.footnote).foregroundStyle(.white.opacity(0.6)).padding(.top, 2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(.white.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(.white.opacity(0.08), lineWidth: 0.5))
    }

    @ViewBuilder private var companionFootnote: some View {
        if let activeActor {
            Text("\(T.onSecondHand.in(language))\(activeActor.name(language))")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.45))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private var attribution: some View {
        if passActive && snapshot != nil {
            VStack(spacing: 2) {
                Link("Weather data by Open-Meteo.com (CC BY 4.0)", destination: URL(string: "https://open-meteo.com/")!)
                    .foregroundStyle(DialTheme.gold.opacity(0.85))
                Text(T.derived.in(language)).foregroundStyle(.white.opacity(0.4))
            }
            .font(.caption2)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Sections

    private func weatherSection() -> Section {
        var s = Section(id: "weather", title: T.weather.in(language))
        guard passActive else { s.note = T.passPrompt.in(language); return s }
        guard let reading = WeatherReading.resolve(forecast: snapshot, archive: archive, at: date) else {
            s.note = T.unavailable.in(language); return s
        }
        let snap = reading.series, h = reading.hour, at = reading.date
        var source: String? {
            switch reading.source {
            case .forecast: nil
            case .recorded(let years):
                // Recorded weather never passes for a forecast: say whose day it is.
                years == 0 ? T.recorded.in(language) : "\(T.pastYears.in(language)) · \(calendar.component(.year, from: at))"
            }
        }
        if let source { s.rows.append((T.source.in(language), source)) }
        s.rows += [
            (T.condition.in(language), h.category.name(language)),
            (T.temperature.in(language), "\(deg(h.temperature))  \(T.feels.in(language)) \(deg(h.apparentTemperature))"),
        ]
        if let r = snap.dayRange(at: at, calendar: calendar) {
            s.rows.append((source == nil ? T.today.in(language) : T.dayRange.in(language),
                           "\(deg(r.lowerBound)) – \(deg(r.upperBound))"))
        }
        s.rows += [
            (T.pressure.in(language), "\(Int(h.pressure.rounded())) hPa \(arrow(snap.pressureTrend(at: at)))"),
            (T.wind.in(language), "\(Int(h.windSpeed.rounded())) km/h"),
            (T.humidity.in(language), "\(Int(h.humidity.rounded()))%"),
        ]
        if source == nil {
            // The archive has neither UV nor a chance of rain.
            s.rows.insert((T.uv.in(language), String(format: "%.0f", h.uvIndex)), at: s.rows.count - 1)
            s.rows += [
                (T.rainChance.in(language), "\(Int(h.precipitationProbability.rounded()))%"),
                (T.updated.in(language), snap.fetchedAt.formatted(Date.RelativeFormatStyle(presentation: .named).locale(locale))),
            ]
        }
        return s
    }

    private func skySection() -> Section {
        let e = EphemerisEngine.day(startingAt: calendar.startOfDay(for: date), observer: place.observer)
        let sky = EphemerisEngine.sky(at: date, observer: place.observer)
        return Section(id: "sky", title: T.sunMoon.in(language), rows: [
            (T.sunrise.in(language), time(e.sunrise)),
            (T.sunset.in(language), time(e.sunset)),
            (T.civilDusk.in(language), time(e.civilDusk)),
            (T.moonrise.in(language), time(e.moonrise)),
            (T.moonset.in(language), time(e.moonset)),
            (T.moon.in(language), "\(moonPhase(sky.moonPhaseAngle)) · \(Int((sky.moonIllumination * 100).rounded()))%"),
        ])
    }

    private func almanacSection() -> Section {
        var s = Section(id: "almanac", title: T.almanac.in(language))
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        guard let lunar = LunisolarEngine.lunarDate(year: c.year!, month: c.month!, day: c.day!) else { return s }
        let p = LunisolarEngine.pillars(at: date, timeZone: place.timeZone, lunarYear: lunar.year, boundary: boundary)
        let leap = lunar.isLeapMonth ? CalendarNames.leapPrefix(language) : ""
        s.rows = [
            (T.lunarDate.in(language), leap + CalendarNames.lunarLine(lunar, language: language)),
            (T.year.in(language), "\(CalendarNames.ganZhi(p.year)) · \(CalendarNames.zodiac(p.year.branch, language: language))"),
            (T.pillars.in(language), [p.year, p.month, p.day, p.hour].map(CalendarNames.ganZhi).joined(separator: " ")),
        ]
        if let next = nextTerm() {
            s.rows.append((T.nextTerm.in(language), CalendarNames.solarTerm(next.index, language: language)))
            s.rows.append(("", Date.FormatStyle(date: .abbreviated, time: .shortened, locale: locale, timeZone: place.timeZone)
                .format(next.instant)))
        }
        return s
    }

    // MARK: Helpers

    private var locale: Locale { Locale(identifier: language.rawValue) }

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = place.timeZone
        return c
    }

    private func nextTerm() -> SolarTermState? {
        var day = calendar.startOfDay(for: date)
        for _ in 0..<17 {
            let end = calendar.date(byAdding: .day, value: 1, to: day)!
            if let t = LunisolarEngine.solarTerm(dayStart: day, dayEnd: end), t.instant > date { return t }
            day = end
        }
        return nil
    }

    private func deg(_ t: Double) -> String { "\(Int(t.rounded()))°" }

    private func time(_ d: Date?) -> String {
        guard let d else { return "—" }
        return Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: place.timeZone).format(d)
    }

    private func arrow(_ t: PressureTrend?) -> String {
        switch t {
        case .rising: "↑"
        case .falling: "↓"
        case .steady: "→"
        case nil: ""
        }
    }

    private func moonPhase(_ angle: Double) -> String {
        let i = Int(((angle + 22.5).truncatingRemainder(dividingBy: 360)) / 45)
        let names: [String] = switch language {
        case .english: ["New moon", "Waxing crescent", "First quarter", "Waxing gibbous",
                        "Full moon", "Waning gibbous", "Last quarter", "Waning crescent"]
        case .simplifiedChinese: ["新月", "蛾眉月", "上弦月", "盈凸月", "满月", "亏凸月", "下弦月", "残月"]
        case .traditionalChinese: ["新月", "蛾眉月", "上弦月", "盈凸月", "滿月", "虧凸月", "下弦月", "殘月"]
        }
        return names[min(i, 7)]
    }
}

/// Panel labels in the three dial languages.
private enum T {
    case weather, sunMoon, almanac, condition, temperature, feels, today, pressure, wind, uv, humidity
    case rainChance, updated, sunrise, sunset, civilDusk, moonrise, moonset, moon, lunarDate, year, pillars
    case nextTerm, passPrompt, unavailable, derived, source, recorded, pastYears, dayRange, onSecondHand

    func `in`(_ l: DialLanguage) -> String {
        let (en, hans, hant): (String, String, String) = switch self {
        case .weather: ("Weather", "天气", "天氣")
        case .sunMoon: ("Sun and Moon", "日月", "日月")
        case .almanac: ("Almanac", "历法", "曆法")
        case .condition: ("Condition", "天况", "天況")
        case .temperature: ("Temperature", "气温", "氣溫")
        case .feels: ("feels", "体感", "體感")
        case .today: ("Today", "今日", "今日")
        case .pressure: ("Pressure", "气压", "氣壓")
        case .wind: ("Wind", "风速", "風速")
        case .uv: ("UV index", "紫外线", "紫外線")
        case .humidity: ("Humidity", "湿度", "濕度")
        case .rainChance: ("Chance of rain", "降水概率", "降水機率")
        case .updated: ("Updated", "更新", "更新")
        case .sunrise: ("Sunrise", "日出", "日出")
        case .sunset: ("Sunset", "日落", "日落")
        case .civilDusk: ("Civil dusk", "昏影终", "昏影終")
        case .moonrise: ("Moonrise", "月出", "月出")
        case .moonset: ("Moonset", "月落", "月落")
        case .moon: ("Moon", "月相", "月相")
        case .lunarDate: ("Lunar date", "农历", "農曆")
        case .year: ("Year", "年", "年")
        case .pillars: ("Four pillars", "四柱", "四柱")
        case .nextTerm: ("Next term", "下一节气", "下一節氣")
        case .passPrompt: ("Live weather comes with the Observatory Pass.",
                           "订阅天文台通行证即可查看实时天气。", "訂閱天文台通行證即可查看即時天氣。")
        case .unavailable: ("Weather unavailable", "暂无天气数据", "暫無天氣資料")
        case .source: ("Source", "来源", "來源")
        case .recorded: ("Recorded weather", "实测天气", "實測天氣")
        case .pastYears: ("Same day, past year", "往年同期", "往年同期")
        case .dayRange: ("That day", "当日", "當日")
        case .derived: ("Pressure trend, daily range, and condition categories are derived from hourly data.",
                        "气压趋势、当日温差与天况分类由逐小时数据推算。", "氣壓趨勢、當日溫差與天況分類由逐小時資料推算。")
        case .onSecondHand: ("On the second hand: ", "此刻推针：", "此刻推針：")
        }
        switch l {
        case .english: return en
        case .simplifiedChinese: return hans
        case .traditionalChinese: return hant
        }
    }
}
