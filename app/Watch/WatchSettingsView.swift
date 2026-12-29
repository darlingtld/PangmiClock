import ClockCore
import SwiftUI

/// Compact Watch Settings sheet opened via long-press on the Watch Dial (spec §8a.1).
/// Mutates Watch-local overrides only; never pushes Watch presentation changes back to iPhone.
struct WatchSettingsView: View {
    @Environment(WatchClockModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var restoring = false

    private var lang: DialLanguage { model.language }

    private func tr(_ en: String, _ hans: String, _ hant: String) -> String {
        switch lang {
        case .english: en
        case .simplifiedChinese: hans
        case .traditionalChinese: hant
        }
    }

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            List {
                Section(tr("City", "城市", "城市")) {
                    Button {
                        model.selectPlace(id: nil)
                        dismiss()
                    } label: {
                        HStack {
                            Label(tr("Current Location", "当前位置", "目前位置"), systemImage: "location.fill")
                            Spacer()
                            if model.activePlaceID == nil {
                                Image(systemName: "checkmark").foregroundStyle(.tint)
                            }
                        }
                    }
                    ForEach(model.savedPlaces) { place in
                        Button {
                            model.selectPlace(id: place.id)
                            dismiss()
                        } label: {
                            HStack {
                                Text(place.name)
                                Spacer()
                                if model.activePlaceID == place.id {
                                    Image(systemName: "checkmark").foregroundStyle(.tint)
                                }
                            }
                        }
                    }
                }

                Section(tr("Watch Dial", "手表表盘", "手錶錶盤")) {
                    Picker(tr("Hand Style", "指针风格", "指針風格"), selection: $model.overrides.handStyle) {
                        ForEach(HandStyleMode.allCases) { mode in
                            Text(mode.name(lang)).tag(mode)
                        }
                    }
                    Picker(tr("Hand Form", "指针形态", "指針形態"), selection: $model.overrides.handForm) {
                        ForEach(HandForm.watchCases) { form in
                            Text(form.name(lang)).tag(form)
                        }
                    }
                    Toggle(tr("Always Dark", "始终深色", "始終深色"), isOn: $model.overrides.alwaysDark)
                }

                Section(tr("Crown Scrub", "表冠拨时", "錶冠撥時")) {
                    Picker(tr("Mode", "模式", "模式"), selection: $model.scrubMode) {
                        Text(tr("Forecast (1h)", "预报（逐时）", "預報（逐時）")).tag(WatchScrubMode.forecast)
                        Text(tr("Almanac (1d)", "历法（逐日）", "曆法（逐日）")).tag(WatchScrubMode.almanac)
                    }
                }

                Section {
                    HStack {
                        Text(tr("Observatory Pass", "观星通行证", "觀星通行證"))
                        Spacer()
                        Text(model.pass.isActive
                             ? tr("Active", "已激活", "已啟用")
                             : tr("Offline", "免费版", "免費版"))
                            .foregroundStyle(.secondary)
                    }
                    if !model.pass.isActive {
                        Button {
                            restoring = true
                            Task {
                                await model.pass.restorePurchases()
                                await model.refreshIfNeeded()
                                restoring = false
                            }
                        } label: {
                            Text(restoring
                                 ? tr("Restoring...", "正在恢复...", "正在恢復...")
                                 : tr("Restore Purchases", "恢复购买", "恢復購買"))
                        }
                        .disabled(restoring)
                    }
                } footer: {
                    Text(tr("To stay open longer: Settings › General › Return to Clock › PangmiClock › After 1 Hour.",
                            "保持更久常驻：设置 › 通用 › 返回时钟 › PangmiClock › 1 小时后。",
                            "保持更久常駐：設定 › 一般 › 返回時鐘 › PangmiClock › 1 小時後。"))
                }
            }
            .navigationTitle(tr("Settings", "设置", "設定"))
        }
    }
}
