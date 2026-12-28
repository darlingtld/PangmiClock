import ClockCore
import MapKit
import StoreKit
import SwiftUI

struct SettingsView: View {
    @Environment(ClockModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var search = CitySearch()

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section("Observatory Pass") {
                    if model.pass.isActive {
                        Label("Active", systemImage: "checkmark.seal.fill")
                    } else {
                        SubscriptionStoreView(groupID: PassStore.subscriptionGroupID)
                            .frame(minHeight: 280)
                        Button("Restore Purchases") { Task { try? await AppStore.sync(); await model.pass.refresh() } }
                    }
                }
                Section("Cities") {
                    Button {
                        model.places.selectCurrentLocation()
                        Task { await model.refreshLocationAndWeather(force: true) }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Label(currentLocationTitle(model.settings.language), systemImage: "location.fill")
                                if let sub = currentLocationSubtitle(model.settings.language) {
                                    Text(sub).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if model.places.selectedID == nil {
                                Image(systemName: "checkmark").foregroundStyle(.tint)
                            }
                        }
                    }
                    .foregroundStyle(.primary)
                    if model.places.isLocationDenied, let url = URL(string: UIApplication.openSettingsURLString) {
                        Button(openSettingsLabel(model.settings.language)) { openURL(url) }
                            .font(.footnote)
                    }
                    ForEach(model.places.saved) { place in
                        Button {
                            model.places.select(place)
                        } label: {
                            HStack {
                                Text(place.name)
                                Spacer()
                                if model.places.selectedID == place.id {
                                    Image(systemName: "checkmark").foregroundStyle(.tint)
                                }
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                    .onDelete { idx in idx.map { model.places.saved[$0] }.forEach(model.places.remove) }
                    if model.places.saved.count < PlaceStore.maxSaved {
                        TextField("Add a city", text: $search.query)
                        ForEach(search.results, id: \.self) { r in
                            Button("\(r.title) \(r.subtitle)") {
                                Task {
                                    if let item = await search.resolve(r) { model.places.add(item) }
                                    search.query = ""
                                }
                            }
                        }
                    }
                }
                Section("Dial") {
                    Picker("Language", selection: $model.settings.language) {
                        Text("English").tag(DialLanguage.english)
                        Text("简体中文").tag(DialLanguage.simplifiedChinese)
                        Text("繁體中文").tag(DialLanguage.traditionalChinese)
                    }
                    Picker("Hand style", selection: $model.settings.handStyle) {
                        ForEach(HandStyle.allCases) { style in
                            Text(style.name(model.settings.language)).tag(style)
                        }
                    }
                    Toggle("Always Dark", isOn: $model.settings.alwaysDark)
                    Toggle(companionsLabel(model.settings.language), isOn: $model.settings.companionsEnabled)
                }
                Section {
                    Picker("Keep screen on", selection: $model.settings.keepAwake) {
                        ForEach(KeepAwake.allCases) { mode in
                            Text(mode.name(model.settings.language)).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Keep Screen On")
                } footer: {
                    Text(model.settings.keepAwake == .always
                         ? "The screen stays on while the clock is open, even on battery. On battery the clock ticks once a second to save power, and it lets the screen sleep below 15% charge."
                         : "Always keeps the screen on even on battery, for an iPad on a desk or nightstand.")
                }
                Section {
                    Toggle("Strict Beijing Time", isOn: $model.settings.strictBeijingTime)
                    Toggle("Zodiac year starts at 立春 Lichun", isOn: $model.settings.lichunYearBoundary)
                } header: {
                    Text("Chinese Calendar")
                } footer: {
                    Text("By default the lunar date follows your local civil day and the zodiac year changes at Lunar New Year (GB/T 33661-2017).")
                }
                Section("About") {
                    Link("Weather data by Open-Meteo.com (CC BY 4.0)", destination: URL(string: "https://open-meteo.com/")!)
                    Link("Astronomy Engine by Don Cross (MIT)", destination: URL(string: "https://github.com/cosinekitty/astronomy")!)
                }
            }
            .navigationTitle("Settings")
            .toolbar { Button("Done") { dismiss() } }
        }
    }

    private func companionsLabel(_ language: DialLanguage) -> String {
        switch language {
        case .english: "Dial Companions"
        case .simplifiedChinese: "表盘旅伴"
        case .traditionalChinese: "錶盤旅伴"
        }
    }

    private func currentLocationTitle(_ language: DialLanguage) -> String {
        switch language {
        case .english: "Current Location"
        case .simplifiedChinese: "当前位置"
        case .traditionalChinese: "目前位置"
        }
    }

    private func currentLocationSubtitle(_ language: DialLanguage) -> String? {
        if model.places.isLocationDenied {
            switch language {
            case .english: return "Location access is off"
            case .simplifiedChinese: return "未开启定位权限"
            case .traditionalChinese: return "未開啟定位權限"
            }
        }
        let name = model.places.current?.name ?? ""
        let approx = model.places.isReducedAccuracy || model.places.current?.isReducedAccuracy == true
        if approx {
            let tag: String = switch language {
            case .english: "Approximate"
            case .simplifiedChinese: "大致位置"
            case .traditionalChinese: "大約位置"
            }
            return name.isEmpty ? tag : "\(name) · \(tag)"
        }
        return name.isEmpty ? nil : name
    }

    private func openSettingsLabel(_ language: DialLanguage) -> String {
        switch language {
        case .english: "Open Settings"
        case .simplifiedChinese: "前往系统设置"
        case .traditionalChinese: "前往系統設定"
        }
    }
}

/// City search through MapKit autocomplete (spec §7.4).
@MainActor
@Observable
final class CitySearch: NSObject, MKLocalSearchCompleterDelegate {
    var query = "" { didSet { completer.queryFragment = query } }
    private(set) var results: [MKLocalSearchCompletion] = []
    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.resultTypes = .address
        completer.delegate = self
    }

    func resolve(_ completion: MKLocalSearchCompletion) async -> MKMapItem? {
        try? await MKLocalSearch(request: MKLocalSearch.Request(completion: completion)).start().mapItems.first
    }

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        // The completer delivers on the main thread; read its results there.
        MainActor.assumeIsolated {
            results = query.isEmpty ? [] : Array(self.completer.results.prefix(5))
        }
    }
}
