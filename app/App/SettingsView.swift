import ClockCore
import Combine
import MapKit
import StoreKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: ClockModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @StateObject private var search = CitySearch()

    private var lang: DialLanguage { model.settings.language }

    private func tr(_ en: String, _ hans: String, _ hant: String) -> String {
        switch lang {
        case .english: en
        case .simplifiedChinese: hans
        case .traditionalChinese: hant
        }
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            NavigationStack { settingsForm }
        } else {
            NavigationView { settingsForm }
                .navigationViewStyle(.stack)
        }
    }

    private var settingsForm: some View {
        Form {
            Section(tr("Observatory Pass", "观星通行证", "觀星通行證")) {
                if model.pass.isActive {
                    Label(tr("Active", "已激活", "已啟用"), systemImage: "checkmark.seal.fill")
                } else {
                    if #available(iOS 17.0, *) {
                        SubscriptionStoreView(groupID: PassStore.subscriptionGroupID)
                            .frame(minHeight: 280)
                    } else {
                        legacyPassStoreSection
                    }
                    Button(tr("Restore Purchases", "恢复购买", "恢復購買")) {
                        Task { try? await AppStore.sync(); await model.pass.refresh() }
                    }
                }
            }
                Section(tr("Cities", "城市", "城市")) {
                    Button {
                        model.places.selectCurrentLocation()
                        Task { await model.refreshLocationAndWeather(force: true) }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Label(currentLocationTitle(lang), systemImage: "location.fill")
                                if let sub = currentLocationSubtitle(lang) {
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
                        Button(openSettingsLabel(lang)) { openURL(url) }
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
                        TextField(tr("Add a city", "添加城市", "新增城市"), text: $search.query)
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
                Section(tr("Dial", "表盘", "錶盤")) {
                    Picker(tr("Language", "语言", "語言"), selection: $model.settings.language) {
                        Text("English").tag(DialLanguage.english)
                        Text("简体中文").tag(DialLanguage.simplifiedChinese)
                        Text("繁體中文").tag(DialLanguage.traditionalChinese)
                    }
                    Picker(tr("Hand form", "指针形态", "指針形態"), selection: $model.settings.handForm) {
                        ForEach(HandForm.allCases) { form in
                            Text(form.name(lang)).tag(form)
                        }
                    }
                    Picker(tr("Hand style", "指针风格", "指針風格"), selection: $model.settings.handStyle) {
                        ForEach(HandStyleMode.allCases) { mode in
                            Text(mode.name(lang)).tag(mode)
                        }
                    }
                    if model.settings.handForm == .ambient || model.settings.handStyle == .auto {
                        Picker(tr("Auto-switch every", "自动切换周期", "自動切換週期"),
                               selection: $model.settings.handRotationCadence) {
                            ForEach(HandRotationCadence.allCases) { cadence in
                                Text(cadence.name(lang)).tag(cadence)
                            }
                        }
                    }
                    Toggle(tr("Always Dark", "深色表盘", "深色錶盤"), isOn: $model.settings.alwaysDark)
                    Toggle(tr("Dial Companions", "表盘旅伴", "錶盤旅伴"), isOn: $model.settings.companionsEnabled)
                }
                Section {
                    Picker(tr("Keep screen on", "保持常亮", "保持常亮"), selection: $model.settings.keepAwake) {
                        ForEach(KeepAwake.allCases) { mode in
                            Text(mode.name(lang)).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text(tr("Keep Screen On", "屏幕常亮", "螢幕常亮"))
                } footer: {
                    Text(model.settings.keepAwake == .always
                         ? tr("The screen stays on while the clock is open, even on battery. On battery the clock ticks once a second to save power, and it lets the screen sleep below 15% charge.",
                              "时钟打开时即使使用电池也会保持常亮。未插电时自动降为每秒一跳以省电，电量低于 15% 时允许自动息屏。",
                              "時鐘開啟時即使使用電池也會保持常亮。未插電時自動降為每秒一跳以省電，電量低於 15% 時允許自動休眠。")
                         : tr("Always keeps the screen on even on battery, for an iPad on a desk or nightstand.",
                              "选择「始终」可在未插电时也保持屏幕常亮，适合将 iPad 摆放在桌面或床头。",
                              "選擇「始終」可在未插電時也保持螢幕常亮，適合將 iPad 擺放在桌面或床頭。"))
                }
                Section {
                    Toggle(tr("Strict Beijing Time", "严格北京时间", "嚴格北京時間"), isOn: $model.settings.strictBeijingTime)
                    Toggle(tr("Zodiac year starts at 立春 Lichun", "生肖年以立春为界", "生肖年以立春為界"), isOn: $model.settings.lichunYearBoundary)
                } header: {
                    Text(tr("Chinese Calendar", "农历历法", "農曆曆法"))
                } footer: {
                    Text(tr("By default the lunar date follows your local civil day and the zodiac year changes at Lunar New Year (GB/T 33661-2017).",
                            "默认农历日期跟随当地自然日，生肖年以农历正月初一为界（GB/T 33661-2017）。",
                            "預設農曆日期跟隨當地自然日，生肖年以農曆正月初一為界（GB/T 33661-2017）。"))
                }
                if model.watchSync.isPaired {
                    Section {
                        ForEach(WatchFacePreset.allCases) { preset in
                            Button {
                                Task { await model.watchSync.addPreset(preset, language: lang) }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(preset.title(lang)).foregroundStyle(.primary)
                                        Text(preset.subtitle(lang)).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "applewatch.side.right")
                                        .foregroundStyle(.tint)
                                }
                            }
                        }
                        if let msg = model.watchSync.watchFaceMessage {
                            Text(msg).font(.footnote).foregroundStyle(.secondary)
                        }
                    } header: {
                        Text(tr("Apple Watch", "Apple Watch", "Apple Watch"))
                    } footer: {
                        Text(tr("To keep the Watch Dial open on your wrist longer, open Watch Settings › General › Return to Clock › PangmiClock › Custom › After 1 Hour.",
                                "如需让手表表盘更久停留在腕间，请在 Apple Watch「设置 › 通用 › 返回时钟 › PangmiClock › 自定义」中选择「1 小时后」。",
                                "如需讓手錶錶盤更久停留在腕間，請在 Apple Watch「設定 › 一般 › 返回時鐘 › PangmiClock › 自訂」中選擇「1 小時後」。"))
                    }
                }
                Section(tr("About", "关于", "關於")) {
                    Link(tr("Weather data by Open-Meteo.com (CC BY 4.0)", "天气数据由 Open-Meteo.com 提供（CC BY 4.0）", "天氣資料由 Open-Meteo.com 提供（CC BY 4.0）"),
                         destination: URL(string: "https://open-meteo.com/")!)
                    Link(tr("Astronomy Engine by Don Cross (MIT)", "天文算法：Astronomy Engine by Don Cross（MIT）", "天文演算法：Astronomy Engine by Don Cross（MIT）"),
                         destination: URL(string: "https://github.com/cosinekitty/astronomy")!)
                }
            }
            .navigationTitle(tr("Settings", "设置", "設定"))
            .toolbar { Button(tr("Done", "完成", "完成")) { dismiss() } }
    }

    @ViewBuilder
    private var legacyPassStoreSection: some View {
        Group {
            if model.pass.isLoadingProducts && model.pass.products.isEmpty {
                HStack {
                    Spacer()
                    ProgressView()
                    Spacer()
                }
                .padding(.vertical, 8)
            } else if model.pass.products.isEmpty {
                HStack {
                    Text(tr("Unable to load plans right now.", "暂时无法加载方案。", "暫時無法載入方案。"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(tr("Try Again", "重试", "重試")) {
                        Task { await model.pass.loadProducts() }
                    }
                }
            } else {
                ForEach(model.pass.products, id: \.id) { product in
                    Button {
                        Task { await model.pass.purchase(product) }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(product.displayName).foregroundStyle(.primary)
                                if !product.description.isEmpty {
                                    Text(product.description).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            if model.pass.purchasingID == product.id {
                                ProgressView()
                            } else {
                                Text(product.displayPrice)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.tint)
                            }
                        }
                    }
                    .disabled(model.pass.purchasingID != nil)
                }
            }
        }
        .task {
            if model.pass.products.isEmpty {
                await model.pass.loadProducts()
            }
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
final class CitySearch: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    @Published var query = "" { didSet { completer.queryFragment = query } }
    @Published private(set) var results: [MKLocalSearchCompletion] = []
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
