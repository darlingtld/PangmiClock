import AppIntents
import ClockCore
import DialKit
import SwiftUI
import WidgetKit

// MARK: Configuration (spec §8: per-widget city binding)

struct CityEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "City"
    static let defaultQuery = CityQuery()
    static let currentLocation = CityEntity(id: "current", name: "Current Location", latitude: 0, longitude: 0, timeZoneID: "")

    var id: String
    var name: String
    var latitude: Double
    var longitude: Double
    var timeZoneID: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct CityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [CityEntity] {
        try await suggestedEntities().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [CityEntity] {
        [CityEntity.currentLocation] + SharedPlaces.saved().compactMap { p in
            p.id.map { CityEntity(id: $0, name: p.name, latitude: p.latitude, longitude: p.longitude, timeZoneID: p.timeZoneID) }
        }
    }

    func defaultResult() async -> CityEntity? { .currentLocation }
}

struct DialWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Dial"
    static let description = IntentDescription("Shows the observatory dial for a city.")

    @Parameter(title: "City") var city: CityEntity?
}

// MARK: Timeline

struct DialEntry: TimelineEntry {
    let date: Date
    let place: SharedPlaces.Place?
    let snapshot: WeatherSnapshot?
    let settings: SharedPlaces.Settings
}

struct DialProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> DialEntry {
        DialEntry(date: Date(), place: nil, snapshot: nil, settings: .init())
    }

    func snapshot(for configuration: DialWidgetIntent, in context: Context) async -> DialEntry {
        DialEntry(date: Date(), place: place(for: configuration), snapshot: nil, settings: SharedPlaces.settings())
    }

    func timeline(for configuration: DialWidgetIntent, in context: Context) async -> Timeline<DialEntry> {
        let place = place(for: configuration)
        let store = SharedStore.shared()
        let apiKey = Bundle.main.object(forInfoDictionaryKey: "OpenMeteoAPIKey") as? String
        var snapshot: WeatherSnapshot?
        if let place {
            // Widgets refresh hourly with 0-5 min jitter (spec §7.5).
            let jitter = TimeInterval.random(in: 0...300)
            snapshot = await WeatherService(store: store, provider: OpenMeteoProvider(apiKey: apiKey?.isEmpty == false ? apiKey : nil))
                .snapshot(latitude: place.latitude, longitude: place.longitude, maxAge: 3600 - jitter)
        }
        let settings = SharedPlaces.settings()
        let start = Calendar.current.dateInterval(of: .minute, for: Date())!.start
        // 1-minute entries for 30 minutes, then 5-minute entries for 2.5 hours: 60 entries (spec §8).
        let offsets = (0..<30).map { Double($0) * 60 } + (0..<30).map { 1800 + Double($0) * 300 }
        let entries = offsets.map { DialEntry(date: start.addingTimeInterval($0), place: place, snapshot: snapshot, settings: settings) }
        return Timeline(entries: entries, policy: .after(start.addingTimeInterval(1800)))
    }

    private func place(for configuration: DialWidgetIntent) -> SharedPlaces.Place? {
        let chosen = configuration.city ?? .currentLocation
        if chosen.id == CityEntity.currentLocation.id { return SharedPlaces.currentLocation() }
        return SharedPlaces.saved().first { $0.id == chosen.id }
    }
}

// MARK: View

struct DialWidgetView: View {
    let entry: DialEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.showsWidgetContainerBackground) private var showsBackground

    var body: some View {
        let frame = makeFrame()
        Group {
            switch family {
            case .systemMedium:
                HStack(spacing: 14) {
                    DialCanvas(frame: frame).widgetAccentable()
                    InfoColumn(frame: frame, snapshot: entry.snapshot)
                }
                .padding(10)
            case .systemExtraLarge:
                HStack(spacing: 24) {
                    DialCanvas(frame: frame).widgetAccentable()
                    ExtraLargePanel(frame: frame, snapshot: entry.snapshot, place: entry.place)
                }
                .padding(18)
            default:
                ZStack(alignment: .bottom) {
                    DialCanvas(frame: frame).widgetAccentable()
                        .padding(showsBackground ? 6 : 0)
                    if !showsBackground, let p = frame.printing {
                        // StandBy: one-line date (spec §8).
                        Text("\(dayNumber(frame)) · \(p.lunar.suffix(2))")
                            .font(.caption2.weight(.medium)).foregroundStyle(.secondary)
                    }
                }
            }
        }
        // The surround behind the dial is dark at every hour, so text must be light.
        .environment(\.colorScheme, .dark)
        .containerBackground(for: .widget) {
            DialTheme(altitude: frame.sky.sunAltitude, rising: frame.sky.sunRising, cooling: 0,
                      alwaysDark: entry.settings.alwaysDark).surround
        }
        .widgetURL(URL(string: "pangmiclock://place/\(entry.place?.id ?? "current")"))
    }

    private func makeFrame() -> DialFrame {
        let place = entry.place
        let mono = renderingMode != .fullColor || luminanceReduced
        let surface: DialSurface = [.systemLarge, .systemExtraLarge].contains(family) ? .widgetFull : .widgetCompact
        return DialFrame.make(
            at: entry.date,
            observer: Observer(latitude: place?.latitude ?? 39.9, longitude: place?.longitude ?? 116.4),
            timeZone: place.flatMap { TimeZone(identifier: $0.timeZoneID) } ?? .current,
            snapshot: entry.snapshot, language: entry.settings.language, surface: surface,
            ink: mono ? .monochrome : .fullColor, alwaysDark: entry.settings.alwaysDark,
            strictBeijingTime: entry.settings.strictBeijingTime,
            // Each timeline entry gets its own particle positions, so snow and rain move between refreshes.
            ambientPhase: entry.date.timeIntervalSince1970.truncatingRemainder(dividingBy: 3600) / 7,
            handStyle: entry.settings.handStyle
        )
    }

    private func dayNumber(_ f: DialFrame) -> Int {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = f.timeZone
        return c.component(.day, from: f.date)
    }
}

struct InfoColumn: View {
    let frame: DialFrame
    let snapshot: WeatherSnapshot?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let p = frame.printing {
                Text(p.gregorian).font(.caption.weight(.semibold))
                (Text(p.leapPrefix).foregroundStyle(DialTheme.gold) + Text(p.lunar))
                    .font(p.language.isChinese ? .custom("Songti SC", size: 15) : .system(.footnote, design: .serif))
                if let term = p.solarTerm {
                    Text(term).font(.caption2).foregroundStyle(DialTheme.gold)
                }
            }
            Spacer(minLength: 4)
            if let c = frame.weather.category, let t = frame.weather.temperature {
                Text("\(Int(t.rounded()))°").font(.title2.weight(.semibold).monospacedDigit())
                Text(c.name(frame.printing?.language ?? .english)).font(.caption)
                Text("Weather data by Open-Meteo.com").font(.system(size: 8)).foregroundStyle(.tertiary)
            } else {
                Text("--°").font(.title2.weight(.semibold)).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// iPad Extra-Large: big temperature, then sun, moon, and almanac rows that fill the panel.
struct ExtraLargePanel: View {
    let frame: DialFrame
    let snapshot: WeatherSnapshot?
    let place: SharedPlaces.Place?

    private var language: DialLanguage { frame.printing?.language ?? .english }
    private var zh: Bool { language.isChinese }

    var body: some View {
        let observer = Observer(latitude: place?.latitude ?? 39.9, longitude: place?.longitude ?? 116.4)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = frame.timeZone
        let day = EphemerisEngine.day(startingAt: cal.startOfDay(for: frame.date), observer: observer)

        return VStack(alignment: .leading, spacing: 0) {
            if let p = frame.printing {
                Text(p.gregorian).font(.subheadline.weight(.semibold))
                (Text(p.leapPrefix).foregroundStyle(DialTheme.gold) + Text(p.lunar)
                    + Text(p.solarTerm.map { " · \($0)" } ?? "").foregroundStyle(DialTheme.gold))
                    .font(zh ? .custom("Songti SC", size: 19) : .system(.callout, design: .serif))
                    .padding(.top, 2)
            }
            Spacer(minLength: 10)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(frame.weather.temperature.map { "\(Int($0.rounded()))°" } ?? "--°")
                    .font(.system(size: 52, weight: .semibold).monospacedDigit())
                if let c = frame.weather.category {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(c.name(language)).font(.headline)
                        if let s = snapshot, let r = s.dayRange(at: frame.date, calendar: cal) {
                            Text("\(Int(r.lowerBound.rounded()))° – \(Int(r.upperBound.rounded()))°")
                                .font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                }
            }
            Spacer(minLength: 10)
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 7) {
                if let s = snapshot, let h = s.hour(at: frame.date) {
                    GridRow {
                        cell(zh ? "体感" : "Feels", "\(Int(h.apparentTemperature.rounded()))°")
                        cell(zh ? "湿度" : "Humidity", "\(Int(h.humidity.rounded()))%")
                    }
                    GridRow {
                        cell(zh ? "风速" : "Wind", "\(Int(h.windSpeed.rounded())) km/h")
                        cell(zh ? "降水" : "Rain", "\(Int(h.precipitationProbability.rounded()))%")
                    }
                }
                GridRow {
                    cell(zh ? "日出" : "Sunrise", time(day.sunrise))
                    cell(zh ? "日落" : "Sunset", time(day.sunset))
                }
                GridRow {
                    cell(zh ? "月出" : "Moonrise", time(day.moonrise))
                    cell(zh ? "月相" : "Moon", "\(Int((frame.sky.moonIllumination * 100).rounded()))%")
                }
            }
            Spacer(minLength: 8)
            if snapshot != nil {
                Text("Weather data by Open-Meteo.com").font(.system(size: 9)).foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func cell(_ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(label).foregroundStyle(.secondary).frame(minWidth: 56, alignment: .leading)
            Text(value).monospacedDigit()
        }
        .font(.subheadline)
    }

    private func time(_ d: Date?) -> String {
        guard let d else { return "—" }
        return Date.FormatStyle(date: .omitted, time: .shortened, locale: Locale(identifier: language.rawValue),
                                timeZone: frame.timeZone).format(d)
    }
}

struct DialWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "DialWidget", intent: DialWidgetIntent.self, provider: DialProvider()) { entry in
            DialWidgetView(entry: entry)
        }
        .configurationDisplayName("PangmiClock")
        .description("The dial with the Temperature Keeper.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge])
        .containerBackgroundRemovable(true)
        .contentMarginsDisabled()
    }
}

@main
struct PangmiClockWidgets: WidgetBundle {
    var body: some Widget { DialWidget() }
}
