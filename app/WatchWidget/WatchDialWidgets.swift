import AppIntents
import ClockCore
import DialKit
import SwiftUI
import WidgetKit

// MARK: Configuration Intent & Recommendations (spec §8a.2)

struct WatchCityEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "City"
    static let defaultQuery = WatchCityQuery()

    static var currentLocation: WatchCityEntity {
        let label: String = switch SharedPlaces.settings().language {
        case .english: "Current Location"
        case .simplifiedChinese: "当前位置"
        case .traditionalChinese: "目前位置"
        }
        return WatchCityEntity(id: "current", name: label, latitude: 0, longitude: 0, timeZoneID: "")
    }

    var id: String
    var name: String
    var latitude: Double
    var longitude: Double
    var timeZoneID: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct WatchCityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [WatchCityEntity] {
        try await suggestedEntities().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [WatchCityEntity] {
        [WatchCityEntity.currentLocation] + SharedPlaces.saved().compactMap { place in
            place.id.map {
                WatchCityEntity(id: $0, name: place.name, latitude: place.latitude,
                                longitude: place.longitude, timeZoneID: place.timeZoneID)
            }
        }
    }

    func defaultResult() async -> WatchCityEntity? { .currentLocation }
}

struct WatchDialIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "PangmiClock"
    static let description = IntentDescription("Shows the watch dial, Temperature Keeper, or lunar calendar for a city.")

    @Parameter(title: "City") var city: WatchCityEntity?

    init() {}
    init(city: WatchCityEntity?) { self.city = city }
}

// MARK: Timeline Entry & Provider (cached Watch App Group only, 15-min entries / 45-min reload)

struct WatchDialEntry: TimelineEntry {
    let date: Date
    let cityID: String
    let place: SharedPlaces.Place?
    let snapshot: WeatherSnapshot?
    var airQuality: AirQualitySnapshot? = nil
    let settings: SharedPlaces.Settings
    let overrides: SharedPlaces.WatchOverrides
    let hasPass: Bool
}

struct WatchDialProvider: AppIntentTimelineProvider {
    let widgetKind: String

    func placeholder(in context: Context) -> WatchDialEntry {
        WatchDialEntry(date: Date(), cityID: "current", place: nil, snapshot: nil,
                       settings: SharedPlaces.settings(), overrides: SharedPlaces.watchOverrides(),
                       hasPass: SharedStore.shared().hasObservatoryPass)
    }

    func snapshot(for configuration: WatchDialIntent, in context: Context) async -> WatchDialEntry {
        makeEntry(at: Date(), configuration: configuration)
    }

    func timeline(for configuration: WatchDialIntent, in context: Context) async -> Timeline<WatchDialEntry> {
        let now = Date()
        let start = Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now
        // 15-minute entries spanning 3 hours (13 entries), reload after 45 min (~75 reloads/day safe; spec §8a.2).
        let entries = (0...12).map { step in
            makeEntry(at: start.addingTimeInterval(Double(step) * 900), configuration: configuration)
        }
        return Timeline(entries: entries, policy: .after(start.addingTimeInterval(45 * 60)))
    }

    func recommendations() -> [AppIntentRecommendation<WatchDialIntent>] {
        let current = WatchCityEntity.currentLocation
        var list = [AppIntentRecommendation(intent: WatchDialIntent(city: current), description: current.name)]
        for place in SharedPlaces.saved() {
            guard let id = place.id else { continue }
            let entity = WatchCityEntity(id: id, name: place.name, latitude: place.latitude,
                                         longitude: place.longitude, timeZoneID: place.timeZoneID)
            list.append(AppIntentRecommendation(intent: WatchDialIntent(city: entity), description: place.name))
        }
        return list
    }

    /// watchOS 11+ Smart Stack relevance windows: rain/snow onset, >= 6°C feels-like swing, Solar Term days (spec §8a.2).
    func relevance() async -> WidgetRelevance<WatchDialIntent> {
        let now = Date()
        let store = SharedStore.shared()
        let settings = SharedPlaces.settings()
        let hasPass = store.hasObservatoryPass
        var attributes: [WidgetRelevanceAttribute<WatchDialIntent>] = []

        let candidates: [(WatchCityEntity, SharedPlaces.Place?)] = [
            (WatchCityEntity.currentLocation, SharedPlaces.currentLocation()),
        ] + SharedPlaces.saved().compactMap { place in
            place.id.map {
                (WatchCityEntity(id: $0, name: place.name, latitude: place.latitude,
                                 longitude: place.longitude, timeZoneID: place.timeZoneID), place)
            }
        }

        for (entity, place) in candidates {
            let intent = WatchDialIntent(city: entity)
            let tz = place.flatMap { TimeZone(identifier: $0.timeZoneID) } ?? .current

            // 1. Solar Term calendar day trigger (works offline and on free tier).
            let printing = DialPrinting.make(for: now, timeZone: tz, language: settings.language,
                                             strictBeijingTime: settings.strictBeijingTime)
            if printing?.solarTerm != nil {
                var cal = Calendar(identifier: .gregorian)
                cal.timeZone = tz
                let dayStart = cal.startOfDay(for: now)
                let dayEnd = dayStart.addingTimeInterval(86_400)
                attributes.append(.init(configuration: intent, context: .date(from: dayStart, to: dayEnd)))
            }

            // 2 & 3. Rain/snow onset & >= 6°C feels-like swing within 3 h (Observatory Pass cached snapshots only).
            guard hasPass, let place, let snap = store.snapshot(for: place.locationKey) else { continue }
            let next12 = snap.hours.filter { $0.time >= now.addingTimeInterval(-3600) && $0.time <= now.addingTimeInterval(12 * 3600) }

            var sawDry = false
            for hour in next12 {
                let wet = hour.precipitationProbability >= 50 || [.rain, .snow, .storm].contains(hour.category)
                if !wet {
                    sawDry = true
                } else if sawDry {
                    let start = max(now, hour.time.addingTimeInterval(-45 * 60))
                    let end = hour.time.addingTimeInterval(30 * 60)
                    attributes.append(.init(configuration: intent, context: .date(from: start, to: end)))
                    break
                }
            }

            if next12.count >= 4 {
                for i in 0..<(next12.count - 3) {
                    let delta = abs(next12[i + 3].apparentTemperature - next12[i].apparentTemperature)
                    if delta >= 6.0 {
                        let start = max(now, next12[i].time.addingTimeInterval(-60 * 60))
                        let mid = next12[i].time.addingTimeInterval(90 * 60)
                        attributes.append(.init(configuration: intent, context: .date(from: start, to: mid)))
                        break
                    }
                }
            }
        }
        return WidgetRelevance(attributes)
    }

    private func makeEntry(at date: Date, configuration: WatchDialIntent) -> WatchDialEntry {
        let store = SharedStore.shared()
        let settings = SharedPlaces.settings()
        let overrides = SharedPlaces.watchOverrides()
        let hasPass = store.hasObservatoryPass
        let chosen = configuration.city ?? .currentLocation
        let place: SharedPlaces.Place? = chosen.id == "current"
            ? SharedPlaces.currentLocation()
            : SharedPlaces.saved().first { $0.id == chosen.id }
        let snap: WeatherSnapshot? = (hasPass && place != nil) ? store.snapshot(for: place!.locationKey) : nil
        let aq: AirQualitySnapshot? = (hasPass && place != nil)
            ? store.airQuality(for: AirQualityLocationKey(locationKey: place!.locationKey))
            : nil
        return WatchDialEntry(date: date, cityID: chosen.id, place: place, snapshot: snap,
                              airQuality: aq, settings: settings, overrides: overrides, hasPass: hasPass)
    }
}

// MARK: Shared Helpers

private extension WatchDialEntry {
    var timeZone: TimeZone {
        place.flatMap { TimeZone(identifier: $0.timeZoneID) } ?? .current
    }

    var observer: Observer {
        if let place { return Observer(latitude: place.latitude, longitude: place.longitude) }
        return Observer(latitude: 37.3318, longitude: -122.0312)
    }

    var weatherSnapshot: WeatherSnapshot? { hasPass ? snapshot : nil }
    var weatherAirQuality: AirQualitySnapshot? { hasPass ? airQuality : nil }

    var printing: DialPrinting? {
        DialPrinting.make(for: date, timeZone: timeZone, language: settings.language,
                          strictBeijingTime: settings.strictBeijingTime)
    }

    var gregorianText: String { printing?.gregorian ?? "" }
    var lunarText: String { printing.map { $0.leapPrefix + $0.lunar } ?? "" }
    var solarTermText: String? { printing?.solarTerm }

    var reading: WeatherReading? {
        guard hasPass else { return nil }
        return WeatherReading.resolve(forecast: snapshot, archive: nil, at: date)
    }

    var sky: SkyState {
        EphemerisEngine.sky(at: date, observer: observer)
    }

    func dialFrame(mono: Bool) -> DialFrame {
        DialFrame.make(
            at: date,
            now: date,
            observer: observer,
            timeZone: timeZone,
            snapshot: weatherSnapshot,
            archive: nil,
            airQuality: weatherAirQuality,
            language: settings.language,
            surface: .widgetCompact,
            ink: mono ? .monochrome : .fullColor,
            alwaysDark: overrides.alwaysDark,
            strictBeijingTime: settings.strictBeijingTime,
            ambientPhase: 0,
            isPreview: false,
            beat: 1,
            handStyle: overrides.handStyle,
            handForm: overrides.handForm.watchResolved,
            handRotationCadence: settings.handRotationCadence,
            motion: .snapshot,
            companionsEnabled: false
        )
    }

    func bandColor(for feelsLike: Double) -> Color {
        ThermalBand(feelsLike: feelsLike).color(dark: true)
    }

    func weatherSymbol(for category: WeatherCategory?) -> String {
        switch category {
        case .clear: sky.sunAltitude >= 0 ? "sun.max.fill" : "moon.stars.fill"
        case .partlyCloudy: sky.sunAltitude >= 0 ? "cloud.sun.fill" : "cloud.moon.fill"
        case .overcast: "cloud.fill"
        case .mist: "cloud.fog.fill"
        case .rain: "cloud.rain.fill"
        case .snow: "snowflake"
        case .storm: "cloud.bolt.rain.fill"
        case nil: sky.sunAltitude >= 0 ? "sun.max.fill" : "moon.stars.fill"
        }
    }

    var shortCityName: String {
        if let name = place?.name, !name.isEmpty { return name }
        return switch settings.language {
        case .english: "Local"
        case .simplifiedChinese: "本地"
        case .traditionalChinese: "本地"
        }
    }

    var smartStackSkyGradient: LinearGradient {
        let alt = overrides.alwaysDark ? -28 : sky.sunAltitude
        let top: Color = if alt >= 12 {
            Color(red: 0.14, green: 0.22, blue: 0.33)
        } else if alt >= -5 {
            Color(red: 0.23, green: 0.17, blue: 0.30)
        } else {
            Color(red: 0.06, green: 0.11, blue: 0.20)
        }
        return LinearGradient(colors: [top, Color(red: 0.03, green: 0.05, blue: 0.08)],
                              startPoint: .top, endPoint: .bottom)
    }

    func upcomingHourlySteps() -> [(offset: Int, temp: Int, color: Color, isWet: Bool)] {
        guard hasPass, let snap = snapshot else { return [] }
        return [2, 4, 6, 8].compactMap { offset in
            let target = date.addingTimeInterval(Double(offset) * 3600)
            guard let h = snap.hour(at: target) else { return nil }
            let wet = h.precipitationProbability >= 40 || [.rain, .snow, .storm].contains(h.category)
            let col: Color = wet ? Color(red: 0.36, green: 0.65, blue: 0.96) : bandColor(for: h.apparentTemperature)
            return (offset, Int(h.apparentTemperature.rounded()), col, wet)
        }
    }
}

// MARK: Widget 1 — PangmiWatchKeeper (accessoryCircular + accessoryCorner)

struct PangmiWatchKeeperView: View {
    let entry: WatchDialEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.showsWidgetLabel) private var showsWidgetLabel

    private var mono: Bool { renderingMode != .fullColor || luminanceReduced }

    var body: some View {
        Group {
            switch family {
            case .accessoryCorner:
                cornerView
            default:
                circularView
            }
        }
        .widgetURL(URL(string: "pangmiclock://watch/keeper?city=\(entry.cityID)"))
        .containerBackground(for: .widget) {
            entry.smartStackSkyGradient
        }
    }

    private var circularView: some View {
        let reading = entry.reading
        let tempText = reading.map { "\(Int($0.apparentTemperature.rounded()))°" }
        let ringColor: Color = mono ? .white : (reading.map { entry.bandColor(for: $0.apparentTemperature) } ?? Color(red: 0.48, green: 0.53, blue: 0.61))

        return ZStack {
            AccessoryWidgetBackground()
            Circle()
                .trim(from: 0.12, to: 0.88)
                .stroke(ringColor, style: StrokeStyle(lineWidth: 2.8, lineCap: .round))
                .rotationEffect(.degrees(90))
                .padding(2)
                .widgetAccentable()

            VStack(spacing: 1) {
                Image(systemName: entry.weatherSymbol(for: reading?.hour.category))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(mono ? .white : ringColor)
                    .widgetAccentable()
                if let tempText {
                    Text(tempText)
                        .font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                        .widgetAccentable()
                } else {
                    Text(entry.solarTermText ?? entry.lunarText)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
        }
        .widgetLabel {
            if showsWidgetLabel {
                if let term = entry.solarTermText {
                    Text(term)
                } else if let reading {
                    Text(reading.hour.category.name(entry.settings.language))
                } else {
                    Text(entry.lunarText)
                }
            }
        }
    }

    private var cornerView: some View {
        let reading = entry.reading
        let labelText: String
        if let reading {
            let t = "\(Int(reading.apparentTemperature.rounded()))°"
            let tail = entry.solarTermText ?? reading.hour.category.name(entry.settings.language)
            labelText = "\(t) · \(tail)"
        } else {
            labelText = entry.solarTermText ?? entry.lunarText
        }

        return ZStack {
            AccessoryWidgetBackground()
            Image(systemName: entry.weatherSymbol(for: reading?.hour.category))
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(mono ? .white : (reading.map { entry.bandColor(for: $0.apparentTemperature) } ?? .yellow))
                .widgetAccentable()
        }
        .widgetLabel {
            Text(labelText)
                .widgetAccentable()
        }
    }
}

struct PangmiWatchKeeperWidget: Widget {
    static let kind = "PangmiWatchKeeper"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind, intent: WatchDialIntent.self,
                               provider: WatchDialProvider(widgetKind: Self.kind)) { entry in
            PangmiWatchKeeperView(entry: entry)
        }
        .configurationDisplayName("Temperature Keeper")
        .description("Feels-like temperature, sky condition, and Solar Term.")
        .supportedFamilies([.accessoryCircular, .accessoryCorner])
        .contentMarginsDisabled()
    }
}

// MARK: Widget 2 — PangmiWatchDial (accessoryCircular + accessoryRectangular + accessoryInline)

struct PangmiWatchDialView: View {
    let entry: WatchDialEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.isLuminanceReduced) private var luminanceReduced

    private var mono: Bool { renderingMode != .fullColor || luminanceReduced }

    var body: some View {
        Group {
            switch family {
            case .accessoryRectangular:
                splitHorologicalCard
            case .accessoryInline:
                inlineView
            default:
                miniDialCircular
            }
        }
        .widgetURL(URL(string: "pangmiclock://watch/dial?city=\(entry.cityID)"))
        .containerBackground(for: .widget) {
            entry.smartStackSkyGradient
        }
    }

    private var miniDialCircular: some View {
        DialCanvas(frame: entry.dialFrame(mono: mono))
            .clipShape(Circle())
            .widgetAccentable()
    }

    /// Split Horological Card (spec §8a.2 & Prototype 053 Variant A):
    /// left mini Dial + right 3 rows (feels-like/city, date/Solar Term, 4 stacked non-overlapping hourly columns).
    private var splitHorologicalCard: some View {
        let reading = entry.reading
        let steps = entry.upcomingHourlySteps()
        let gold = Color(red: 0.85, green: 0.71, blue: 0.41)

        return HStack(spacing: 7) {
            DialCanvas(frame: entry.dialFrame(mono: mono))
                .aspectRatio(1, contentMode: .fit)
                .clipShape(Circle())
                .widgetAccentable()

            VStack(alignment: .leading, spacing: 2) {
                if let reading {
                    // Row 1: bold feels-like + condition + city
                    HStack(spacing: 3) {
                        Text("\(Int(reading.apparentTemperature.rounded()))°")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white)
                            .widgetAccentable()
                        Text("\(reading.hour.category.name(entry.settings.language)) · \(entry.shortCityName)")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(mono ? .white.opacity(0.85) : gold)
                            .lineLimit(1)
                    }

                    // Row 2: Gregorian + Solar Term / lunar
                    HStack(spacing: 3) {
                        Text(entry.gregorianText)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.82))
                            .lineLimit(1)
                        Text("·")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                        if let term = entry.solarTermText {
                            Text(term)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(mono ? .white : gold)
                                .lineLimit(1)
                                .widgetAccentable()
                        } else {
                            Text(entry.lunarText)
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.75))
                                .lineLimit(1)
                        }
                    }

                    // Row 3: 4 stacked non-overlapping hourly columns (23° over +2h beneath thermal/rain bar)
                    if !steps.isEmpty {
                        HStack(spacing: 3) {
                            ForEach(steps, id: \.offset) { item in
                                VStack(spacing: 1) {
                                    Capsule()
                                        .fill(mono ? .white : item.color)
                                        .frame(height: 2.5)
                                        .widgetAccentable(item.isWet)
                                    Text("\(item.temp)°")
                                        .font(.system(size: 8.5, weight: .bold).monospacedDigit())
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text("+\(item.offset)h")
                                        .font(.system(size: 7.5, weight: .medium).monospacedDigit())
                                        .foregroundStyle(.white.opacity(0.65))
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                        .padding(.top, 1)
                    }
                } else {
                    // Free offline tier: Solar Term / lunar, Gregorian + city, sunrise/sunset
                    Text(entry.solarTermText ?? entry.lunarText)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(mono ? .white : gold)
                        .lineLimit(1)
                        .widgetAccentable()
                    Text("\(entry.gregorianText) · \(entry.shortCityName)")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(1)
                    Text(offlineSunSummary())
                        .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
    }

    private var inlineView: some View {
        let secondary = entry.solarTermText ?? entry.lunarText
        if let reading = entry.reading {
            let t = "\(Int(reading.apparentTemperature.rounded()))°"
            let cond = reading.hour.category.name(entry.settings.language)
            return AnyView(ViewThatFits {
                Text("\(t) \(cond) · \(secondary)")
                Text("\(t) · \(secondary)")
                Text("\(t) \(cond)")
            })
        }
        return AnyView(ViewThatFits {
            Text("\(entry.gregorianText) · \(secondary)")
            Text(secondary)
        })
    }

    private func offlineSunSummary() -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = entry.timeZone
        let day = EphemerisEngine.day(startingAt: cal.startOfDay(for: entry.date), observer: entry.observer)
        let fmt = DateFormatter()
        fmt.timeZone = entry.timeZone
        fmt.dateFormat = "HH:mm"
        let rise = day.sunrise.map { fmt.string(from: $0) } ?? "--:--"
        let set = day.sunset.map { fmt.string(from: $0) } ?? "--:--"
        return switch entry.settings.language {
        case .english: "☀ \(rise) · ☾ \(set)"
        case .simplifiedChinese: "日出 \(rise) · 日落 \(set)"
        case .traditionalChinese: "日出 \(rise) · 日落 \(set)"
        }
    }
}

struct PangmiWatchDialWidget: Widget {
    static let kind = "PangmiWatchDial"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind, intent: WatchDialIntent.self,
                               provider: WatchDialProvider(widgetKind: Self.kind)) { entry in
            PangmiWatchDialView(entry: entry)
        }
        .configurationDisplayName("Watch Dial")
        .description("Mini observatory dial, feels-like forecast, and lunisolar almanac.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

@main
struct PangmiClockWatchWidgetBundle: WidgetBundle {
    var body: some Widget {
        PangmiWatchKeeperWidget()
        PangmiWatchDialWidget()
    }
}
