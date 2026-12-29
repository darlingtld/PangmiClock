import AppIntents
import ClockCore
import DialKit
import SwiftUI
import WidgetKit

// MARK: Configuration (spec §8: per-widget city binding)

struct CityEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "City"
    static let defaultQuery = CityQuery()
    static var currentLocation: CityEntity {
        let label: String = switch SharedPlaces.settings().language {
        case .english: "Current Location"
        case .simplifiedChinese: "当前位置"
        case .traditionalChinese: "目前位置"
        }
        return CityEntity(id: "current", name: label, latitude: 0, longitude: 0, timeZoneID: "")
    }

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
        let settings = SharedPlaces.settings()
        let chosen = configuration.city ?? .currentLocation
        let place: SharedPlaces.Place?
        if chosen.id == CityEntity.currentLocation.id {
            place = context.isPreview
                ? SharedPlaces.currentLocation()
                : await resolveWidgetCurrentLocation(language: settings.language)
        } else {
            place = SharedPlaces.saved().first { $0.id == chosen.id }
        }
        let store = SharedStore.shared()
        let apiKey = Bundle.main.object(forInfoDictionaryKey: "OpenMeteoAPIKey") as? String
        var snapshot: WeatherSnapshot?
        if let place {
            // Widgets refresh hourly with 0-5 min jitter (spec §7.5); travel cooldown protects quota on GPS moves.
            let jitter = TimeInterval.random(in: 0...300)
            let isCurrent = place.id == nil
            snapshot = await WeatherService(store: store, provider: OpenMeteoProvider(apiKey: apiKey?.isEmpty == false ? apiKey : nil))
                .snapshot(latitude: place.latitude, longitude: place.longitude, maxAge: 3600 - jitter,
                          reducedAccuracy: place.isReducedAccuracy == true,
                          travelCooldown: isCurrent ? WeatherService.travelFetchCooldown : 0)
        }
        let now = Date()
        let start = Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now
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

    /// Bounded 4 s CoreLocation lookup inside WidgetKit (`NSWidgetWantsLocation = true`, spec §7.4).
    private func resolveWidgetCurrentLocation(language: DialLanguage) async -> SharedPlaces.Place? {
        let existing = SharedPlaces.currentLocation()
        guard let fix = await MainActor.run(body: { LocationFetcher() }).fetch(timeout: 4.0, isWidget: true) else {
            return existing
        }
        let newKey = LocationKey(latitude: fix.latitude, longitude: fix.longitude, reducedAccuracy: fix.isReducedAccuracy)
        if let existing {
            let dist = LocationKey.distanceMeters(
                from: (existing.latitude, existing.longitude),
                to: (fix.latitude, fix.longitude)
            )
            if (existing.locationKey == newKey || dist < 500),
               (existing.isReducedAccuracy == true) == fix.isReducedAccuracy,
               !existing.name.isEmpty, existing.nameLanguage == language {
                return existing
            }
        }
        var name = ""
        var tzID = existing?.timeZoneID ?? TimeZone.current.identifier
        if let cached = SharedPlaces.cachedLabel(for: newKey, language: language) {
            name = cached.name
            tzID = cached.timeZoneID
        } else if let geo = await PlaceGeocoder.resolve(latitude: fix.latitude, longitude: fix.longitude,
                                                        language: language, timeout: 2.5) {
            name = geo.name
            tzID = geo.timeZoneID ?? tzID
            SharedPlaces.cacheLabel(.init(name: name, timeZoneID: tzID), for: newKey, language: language)
        }
        let candidate = SharedPlaces.Place(
            id: nil, name: name, latitude: fix.latitude, longitude: fix.longitude,
            timeZoneID: tzID, updatedAt: fix.timestamp,
            isReducedAccuracy: fix.isReducedAccuracy,
            nameLanguage: name.isEmpty ? nil : language
        )
        return SharedPlaces.saveCurrentLocation(candidate)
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
            handStyle: entry.settings.handStyle, handForm: entry.settings.handForm,
            handRotationCadence: entry.settings.handRotationCadence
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

    private var language: DialLanguage { frame.printing?.language ?? .english }

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = frame.timeZone
        return c
    }

    var body: some View {
        let next4 = snapshot.map { Array($0.upcomingHours(from: frame.date, count: 5).dropFirst().prefix(4)) } ?? []
        VStack(alignment: .leading, spacing: 3) {
            if let p = frame.printing {
                Text(p.gregorian).font(.caption.weight(.semibold))
                (Text(p.leapPrefix).foregroundStyle(DialTheme.gold) + Text(p.lunar))
                    .font(p.language.isChinese ? .custom("Songti SC", size: 15) : .system(.footnote, design: .serif))
                if let term = p.solarTerm {
                    Text(term).font(.caption2).foregroundStyle(DialTheme.gold)
                }
            }
            Spacer(minLength: 2)
            if let c = frame.weather.category, let t = frame.weather.temperature {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(Int(t.rounded()))°").font(.title2.weight(.semibold).monospacedDigit())
                    Text(c.name(language)).font(.caption).foregroundStyle(.secondary)
                }
                if !next4.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(next4.indices, id: \.self) { i in
                            let h = next4[i]
                            VStack(spacing: 2) {
                                Text(widgetHourLabel(h.time, calendar: calendar, language: language))
                                    .font(.system(size: 9)).foregroundStyle(.secondary).monospacedDigit()
                                Circle()
                                    .fill(ThermalBand(feelsLike: h.apparentTemperature).color(dark: true))
                                    .frame(width: 5, height: 5)
                                Text("\(Int(h.temperature.rounded()))°")
                                    .font(.system(size: 10.5, weight: .semibold)).monospacedDigit()
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.top, 3)
                }
                Text("Weather data by Open-Meteo.com").font(.system(size: 7.5)).foregroundStyle(.tertiary)
            } else {
                Text("--°").font(.title2.weight(.semibold)).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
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
            let next8 = snapshot?.upcomingHours(from: frame.date, count: 8) ?? []
            if !next8.isEmpty {
                Spacer(minLength: 8)
                extraLargeHourlyStrip(next8, calendar: cal)
            }
            Spacer(minLength: 8)
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                if let s = snapshot, let h = s.hour(at: frame.date) {
                    let feels = frame.weather.feelsLike ?? h.apparentTemperature
                    GridRow {
                        cell(tr("Feels", "体感", "體感"), "\(Int(feels.rounded()))°")
                        cell(tr("Humidity", "湿度", "濕度"), "\(Int(h.humidity.rounded()))%")
                    }
                    GridRow {
                        cell(tr("Wind", "风速", "風速"), "\(Int(h.windSpeed.rounded())) km/h")
                        cell(tr("Rain", "降水", "降水"), "\(Int(h.precipitationProbability.rounded()))%")
                    }
                }
                GridRow {
                    cell(tr("Sunrise", "日出", "日出"), time(day.sunrise))
                    cell(tr("Sunset", "日落", "日落"), time(day.sunset))
                }
                GridRow {
                    cell(tr("Moonrise", "月出", "月出"), time(day.moonrise))
                    cell(tr("Moon", "月相", "月相"), "\(Int((frame.sky.moonIllumination * 100).rounded()))%")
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

    private func extraLargeHourlyStrip(_ hours: [HourWeather], calendar: Calendar) -> some View {
        let temps = hours.map(\.temperature)
        let lo = temps.min() ?? 0
        let hi = temps.max() ?? 1
        let span = max(2.0, hi - lo)
        return HStack(spacing: 4) {
            ForEach(hours.indices, id: \.self) { idx in
                let h = hours[idx]
                let fillFrac = 0.22 + 0.78 * min(1, max(0, (h.temperature - lo) / span))
                let col = ThermalBand(feelsLike: h.apparentTemperature).color(dark: true)
                VStack(spacing: 3) {
                    Text(widgetHourLabel(h.time, calendar: calendar, language: language))
                        .font(.system(size: 10)).foregroundStyle(.secondary).monospacedDigit().lineLimit(1)
                    Image(systemName: widgetConditionSymbol(h.category))
                        .font(.system(size: 11)).symbolRenderingMode(.multicolor).frame(height: 13)
                    Text(h.precipitationProbability >= 30 ? "\(Int(h.precipitationProbability.rounded()))%" : " ")
                        .font(.system(size: 8.5, weight: .medium)).foregroundStyle(DialTheme.cobalt).monospacedDigit()
                        .frame(height: 10)
                    ZStack(alignment: .bottom) {
                        Capsule().fill(.white.opacity(0.08)).frame(width: 4.5, height: 18)
                        Capsule().fill(col).frame(width: 4.5, height: max(4, 18 * fillFrac))
                    }
                    Text("\(Int(h.temperature.rounded()))°")
                        .font(.system(size: 11, weight: .semibold)).monospacedDigit()
                }
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(idx == 0 ? DialTheme.gold.opacity(0.14) : .white.opacity(0.04))
                )
            }
        }
    }
    private func tr(_ en: String, _ hans: String, _ hant: String) -> String {
        switch language {
        case .english: en
        case .simplifiedChinese: hans
        case .traditionalChinese: hant
        }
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

private func widgetHourLabel(_ date: Date, calendar: Calendar, language: DialLanguage) -> String {
    let h = calendar.component(.hour, from: date)
    switch language {
    case .simplifiedChinese: return "\(h)时"
    case .traditionalChinese: return "\(h)時"
    case .english:
        if h == 0 { return "12A" }
        if h < 12 { return "\(h)A" }
        if h == 12 { return "12P" }
        return "\(h - 12)P"
    }
}

private func widgetConditionSymbol(_ c: WeatherCategory) -> String {
    switch c {
    case .clear: "sun.max.fill"
    case .partlyCloudy: "cloud.sun.fill"
    case .overcast: "cloud.fill"
    case .mist: "cloud.fog.fill"
    case .rain: "cloud.rain.fill"
    case .snow: "cloud.snow.fill"
    case .storm: "cloud.bolt.rain.fill"
    }
}
@main
struct PangmiClockWidgets: WidgetBundle {
    var body: some Widget { DialWidget() }
}
