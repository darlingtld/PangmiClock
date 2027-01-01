import ClockCore
import ClockKit
import Combine
import Foundation
import os
#if canImport(WatchConnectivity)
import WatchConnectivity
#endif

private let watchLog = Logger(subsystem: "com.pangmiclock", category: "watchsync")

/// Curated Apple Watch System Watch Face presets bundled after TestFlight export (spec §8a.2).
enum WatchFacePreset: String, CaseIterable, Identifiable {
    case observatoryInfograph = "ObservatoryInfograph"
    case almanacModular = "AlmanacModular"
    case expeditionModularUltra = "ExpeditionModularUltra"

    var id: String { rawValue }

    func title(_ language: DialLanguage) -> String {
        switch (self, language) {
        case (.observatoryInfograph, .english): "Observatory Infograph"
        case (.observatoryInfograph, .simplifiedChinese): "观星图文"
        case (.observatoryInfograph, .traditionalChinese): "觀星圖文"
        case (.almanacModular, .english): "Almanac Modular"
        case (.almanacModular, .simplifiedChinese): "节气模块"
        case (.almanacModular, .traditionalChinese): "節氣模組"
        case (.expeditionModularUltra, .english): "Expedition Modular Ultra"
        case (.expeditionModularUltra, .simplifiedChinese): "探险模块 Ultra"
        case (.expeditionModularUltra, .traditionalChinese): "探險模組 Ultra"
        }
    }

    func subtitle(_ language: DialLanguage) -> String {
        switch (self, language) {
        case (.observatoryInfograph, .english): "Analog Infograph · Keeper + Mini Dial + Solar Term"
        case (.observatoryInfograph, .simplifiedChinese): "图文指针表盘 · 温守小人 + 迷你表盘 + 节气"
        case (.observatoryInfograph, .traditionalChinese): "圖文指針錶盤 · 溫守小人 + 迷你錶盤 + 節氣"
        case (.almanacModular, .english): "Universal Modular · Split Horological Card + Keeper"
        case (.almanacModular, .simplifiedChinese): "通用模块表盘 · 分栏时计卡 + 温守小人"
        case (.almanacModular, .traditionalChinese): "通用模組錶盤 · 分欄時計卡 + 溫守小人"
        case (.expeditionModularUltra, .english): "Apple Watch Ultra · Auto-falls back to Almanac Modular"
        case (.expeditionModularUltra, .simplifiedChinese): "Apple Watch Ultra · 非 Ultra 自动回退至节气模块"
        case (.expeditionModularUltra, .traditionalChinese): "Apple Watch Ultra · 非 Ultra 自動回退至節氣模組"
        }
    }

    var bundledURL: URL? {
        Bundle.main.url(forResource: rawValue, withExtension: "watchface", subdirectory: "WatchFaces")
            ?? Bundle.main.url(forResource: rawValue, withExtension: "watchface")
    }
}

/// Bridges iPhone's App Group state & trimmed weather snapshots to Apple Watch over WatchConnectivity
/// and handles curated `.watchface` preset installation via `CLKWatchFaceLibrary` (spec §8a.2, §8a.3).
@MainActor
final class WatchSyncBridge: NSObject, ObservableObject {
    @Published private(set) var isPaired = false
    @Published private(set) var isWatchAppInstalled = false
    @Published private(set) var watchFaceMessage: String?

    override init() {
        super.init()
        #if canImport(WatchConnectivity) && os(iOS)
        if WCSession.isSupported() {
            let session = WCSession.default
            session.delegate = self
            session.activate()
            refreshSessionFlags(session)
        }
        #endif
    }

    func push(store: SharedStore, settings: SharedPlaces.Settings, places: PlaceStore,
              passActive: Bool, latestSnapshot: WeatherSnapshot?,
              latestAirQuality: AirQualitySnapshot? = nil, wakeComplications: Bool = false) {
        #if canImport(WatchConnectivity) && os(iOS)
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired else { return }

        let now = Date()
        let quota = store.todayQuota(now: now)
        var snapshotEntries: [WatchSyncEnvelope.SnapshotEntry] = []
        var aqEntries: [WatchSyncEnvelope.AirQualityEntry] = []
        var seenKeys = Set<String>()
        var seenAQKeys = Set<String>()

        func appendSnapshot(for place: SharedPlaces.Place?, candidate: WeatherSnapshot?,
                            aqCandidate: AirQualitySnapshot?) {
            guard let place else { return }
            let key = place.locationKey
            if snapshotEntries.count < 2, !seenKeys.contains(key.storageName),
               let snap = candidate ?? store.snapshot(for: key) {
                seenKeys.insert(key.storageName)
                snapshotEntries.append(.init(storageName: key.storageName, snapshot: snap.trimmedForWatch(now: now)))
            }
            let aqKey = AirQualityLocationKey(locationKey: key)
            if aqEntries.count < 2, !seenAQKeys.contains(aqKey.storageName),
               let aq = aqCandidate ?? store.airQuality(for: aqKey) {
                seenAQKeys.insert(aqKey.storageName)
                aqEntries.append(.init(storageName: aqKey.storageName, snapshot: aq.trimmedForWatch(now: now)))
            }
        }

        appendSnapshot(for: places.active, candidate: latestSnapshot, aqCandidate: latestAirQuality)
        if let current = places.current, current.locationKey.storageName != places.active.locationKey.storageName {
            appendSnapshot(for: current, candidate: nil, aqCandidate: nil)
        }

        let state = WatchSyncEnvelope.StatePayload(
            settings: settings,
            savedPlaces: places.saved,
            selectedPlaceID: places.selectedID,
            currentLocation: places.current,
            passActiveHint: passActive,
            phoneQuotaDay: quota.day,
            phoneQuotaCount: quota.count
        )
        let envelope = WatchSyncEnvelope(state: state, snapshots: snapshotEntries,
                                         airQuality: aqEntries, sentAt: now)
        guard let context = try? envelope.encodeToContext() else { return }

        do {
            try session.updateApplicationContext(context)
        } catch {
            watchLog.error("updateApplicationContext failed: \(String(describing: error), privacy: .public)")
        }

        if wakeComplications, session.isComplicationEnabled, session.remainingComplicationUserInfoTransfers > 0 {
            session.transferCurrentComplicationUserInfo(context)
        }
        #endif
    }

    /// Adds a curated `.watchface` preset to the paired Apple Watch, automatically falling back
    /// to `AlmanacModular` when `CLKWatchFaceLibrary.ErrorCode.faceNotAvailable` fires (spec §8a.2).
    func addPreset(_ preset: WatchFacePreset, language: DialLanguage) async {
        #if os(iOS)
        guard let url = preset.bundledURL else {
            watchFaceMessage = switch language {
            case .english: "Preset archive will be bundled after the first TestFlight build."
            case .simplifiedChinese: "表盘预设文件将在首个 TestFlight 版本导出后内置。"
            case .traditionalChinese: "錶盤預設檔將在首個 TestFlight 版本匯出後內建。"
            }
            return
        }
        let error = await importFace(at: url)
        if let nsErr = error as NSError?,
           nsErr.domain == CLKWatchFaceLibrary.ErrorDomain,
           nsErr.code == CLKWatchFaceLibrary.ErrorCode.faceNotAvailable.rawValue,
           preset != .almanacModular,
           let fallbackURL = WatchFacePreset.almanacModular.bundledURL {
            let fallbackError = await importFace(at: fallbackURL)
            watchFaceMessage = statusText(error: fallbackError, language: language)
        } else {
            watchFaceMessage = statusText(error: error, language: language)
        }
        #endif
    }

    #if os(iOS)
    private func importFace(at url: URL) async -> Error? {
        await withCheckedContinuation { cont in
            CLKWatchFaceLibrary().addWatchFace(at: url) { error in
                cont.resume(returning: error)
            }
        }
    }

    private func statusText(error: Error?, language: DialLanguage) -> String {
        if error == nil {
            return switch language {
            case .english: "Opened in the Watch app."
            case .simplifiedChinese: "已在 Watch 应用中打开。"
            case .traditionalChinese: "已在 Watch App 中開啟。"
            }
        }
        return switch language {
        case .english: "Could not add this watch face on the paired Apple Watch."
        case .simplifiedChinese: "无法将此表盘添加到已配对的 Apple Watch。"
        case .traditionalChinese: "無法將此錶盤加入已配對的 Apple Watch。"
        }
    }
    #endif

    #if canImport(WatchConnectivity) && os(iOS)
    private func refreshSessionFlags(_ session: WCSession) {
        isPaired = session.isPaired
        isWatchAppInstalled = session.isWatchAppInstalled
    }
    #endif
}

#if canImport(WatchConnectivity) && os(iOS)
extension WatchSyncBridge: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        let paired = session.isPaired
        let installed = session.isWatchAppInstalled
        Task { @MainActor [weak self] in
            self?.isPaired = paired
            self?.isWatchAppInstalled = installed
        }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        let paired = session.isPaired
        let installed = session.isWatchAppInstalled
        Task { @MainActor [weak self] in
            self?.isPaired = paired
            self?.isWatchAppInstalled = installed
        }
    }
}
#endif
