@testable import ClockCore
import Foundation
import Testing

@Suite("Apple Watch Sync, Quota, and HandForm")
struct WatchSyncTests {
    private func makeIsolatedStore(_ suffix: String) -> SharedStore {
        let suiteName = "com.pangmiclock.tests.watch.\(suffix).\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PangmiClockWatchTests-\(suffix)-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return SharedStore(defaults: defaults, directory: dir)
    }

    private func makeSnapshot(now: Date, hoursCount: Int = 96, quarterCount: Int = 388) -> WeatherSnapshot {
        let startH = now.addingTimeInterval(-24 * 3600)
        let hours = (0..<hoursCount).map { i in
            HourWeather(
                time: startH.addingTimeInterval(Double(i) * 3600),
                weatherCode: i % 5 == 0 ? 61 : 0,
                temperature: 14 + Double(i % 10),
                apparentTemperature: 13 + Double(i % 10),
                precipitationProbability: i % 5 == 0 ? 65 : 10,
                precipitation: i % 5 == 0 ? 1.2 : 0,
                cloudCover: 25,
                pressure: 1014,
                windSpeed: 10,
                uvIndex: 3,
                humidity: 60
            )
        }
        let startQ = now.addingTimeInterval(-24 * 3600)
        let quarters = (0..<quarterCount).map { i in
            QuarterHourTemperature(
                time: startQ.addingTimeInterval(Double(i) * 900),
                temperature: 14 + Double(i % 12) * 0.5,
                apparentTemperature: 13 + Double(i % 12) * 0.5
            )
        }
        return WeatherSnapshot(latitude: 37.33, longitude: -122.03, fetchedAt: now,
                               hours: hours, quarterHours: quarters, elevation: 72)
    }

    @Test("WeatherSnapshot.trimmedForWatch keeps 36h hourly and 96 quarter-hours")
    func trimmedForWatchBounds() {
        let now = Date(timeIntervalSince1970: 1_767_000_000)
        let full = makeSnapshot(now: now)
        let trimmed = full.trimmedForWatch(now: now)

        #expect(trimmed.hours.count <= 39)
        #expect(trimmed.hours.count >= 35)
        #expect((trimmed.quarterHours?.count ?? 0) <= 101)
        #expect((trimmed.quarterHours?.count ?? 0) >= 95)
        #expect(trimmed.elevation == 72)
    }

    @Test("WatchSyncEnvelope encodes with zlib, caps at 2 snapshots, and round-trips")
    func envelopeRoundTripAndLimit() throws {
        let now = Date(timeIntervalSince1970: 1_767_000_000)
        let snap = makeSnapshot(now: now).trimmedForWatch(now: now)
        let state = WatchSyncEnvelope.StatePayload(
            settings: SharedPlaces.Settings(language: .simplifiedChinese, strictBeijingTime: true, lichunYearBoundary: true),
            savedPlaces: [SharedPlaces.Place(id: "city-1", name: "杭州", latitude: 30.27, longitude: 120.15, timeZoneID: "Asia/Shanghai")],
            selectedPlaceID: "city-1",
            currentLocation: SharedPlaces.Place(id: nil, name: "库比蒂诺", latitude: 37.33, longitude: -122.03, timeZoneID: "America/Los_Angeles", updatedAt: now),
            passActiveHint: true,
            phoneQuotaDay: 1_766_966_400,
            phoneQuotaCount: 12
        )
        let entries = [
            WatchSyncEnvelope.SnapshotEntry(storageName: "wx_3733_-12203", snapshot: snap),
            WatchSyncEnvelope.SnapshotEntry(storageName: "wx_3027_12015", snapshot: snap),
            WatchSyncEnvelope.SnapshotEntry(storageName: "wx_3568_13969", snapshot: snap),
        ]
        let aqFull = AirQualitySnapshot(
            latitude: 37.33, longitude: -122.03, fetchedAt: now,
            hours: (-24..<72).map { h in
                AirQualityHour(time: now.addingTimeInterval(Double(h) * 3600),
                               pm25: 42, pm10: 60, dust: 10, aerosolOpticalDepth: 0.35)
            }
        )
        let aqTrimmed = aqFull.trimmedForWatch(now: now)
        #expect(aqTrimmed.hours.count <= 39 && aqTrimmed.hours.count >= 35)
        let aqEntries = [
            WatchSyncEnvelope.AirQualityEntry(storageName: "aq_37.3_-122.0", snapshot: aqTrimmed),
            WatchSyncEnvelope.AirQualityEntry(storageName: "aq_30.3_120.2", snapshot: aqTrimmed),
            WatchSyncEnvelope.AirQualityEntry(storageName: "aq_35.7_139.7", snapshot: aqTrimmed),
        ]

        let envelope = WatchSyncEnvelope(state: state, snapshots: entries, airQuality: aqEntries, sentAt: now)
        #expect(envelope.snapshots.count == 2)
        #expect(envelope.airQuality.count == 2)

        let context = try envelope.encodeToContext()
        let decoded = WatchSyncEnvelope.decode(from: context)
        #expect(decoded == envelope)

        var bad = context
        bad["v"] = 99
        #expect(WatchSyncEnvelope.decode(from: bad) == nil)
    }

    @Test("WatchSyncEnvelope.applyToWatch protects Watch-local overrides and never downgrades verified Pass")
    func applyToWatchRules() {
        let store = makeIsolatedStore("apply")
        let now = Date(timeIntervalSince1970: 1_767_000_000)

        // Pre-seed Watch-local overrides and a locally verified Pass + newer GPS fix.
        let localOverrides = SharedPlaces.WatchOverrides(
            selectedPlaceID: "tokyo",
            hasCustomPlaceSelection: true,
            handStyle: .fixed(.artDeco),
            handForm: .living(.starStream),
            alwaysDark: true
        )
        SharedPlaces.setWatchOverrides(localOverrides, in: store.defaults)
        store.hasObservatoryPass = true
        SharedPlaces.saveCurrentLocation(
            SharedPlaces.Place(id: nil, name: "Watch GPS", latitude: 35.68, longitude: 139.76,
                               timeZoneID: "Asia/Tokyo", updatedAt: now.addingTimeInterval(120)),
            in: store.defaults
        )

        let state = WatchSyncEnvelope.StatePayload(
            settings: SharedPlaces.Settings(language: .traditionalChinese, alwaysDark: false,
                                            strictBeijingTime: true, lichunYearBoundary: true,
                                            handForm: .ambient),
            savedPlaces: [SharedPlaces.Place(id: "tokyo", name: "東京", latitude: 35.68, longitude: 139.76, timeZoneID: "Asia/Tokyo")],
            selectedPlaceID: nil,
            currentLocation: SharedPlaces.Place(id: nil, name: "Older iPhone Fix", latitude: 37.33, longitude: -122.03,
                                                timeZoneID: "America/Los_Angeles", updatedAt: now),
            passActiveHint: false,
            phoneQuotaDay: Calendar.current.startOfDay(for: now).timeIntervalSince1970,
            phoneQuotaCount: 33
        )
        let snap = makeSnapshot(now: now).trimmedForWatch(now: now)
        let key = LocationKey(latitude: 35.68, longitude: 139.76)
        let envelope = WatchSyncEnvelope(
            state: state,
            snapshots: [.init(storageName: key.storageName, snapshot: snap)],
            sentAt: now
        )
        envelope.applyToWatch(store: store)

        // Verified local Pass must NOT be downgraded by WC false hint.
        #expect(store.hasObservatoryPass == true)
        // Watch-local overrides remain completely intact.
        #expect(SharedPlaces.watchOverrides(in: store.defaults) == localOverrides)
        // Newer Watch GPS fix is preserved over older iPhone fix.
        #expect(SharedPlaces.currentLocation(in: store.defaults)?.name == "Watch GPS")
        // Snapshot persisted under identical LocationKey.
        #expect(store.snapshot(for: key) == snap)
        // Combined quota clamped: min(8, 36 - 33) = 3.
        #expect(store.effectiveDailyCap(now: now, isWatch: true) == 3)
    }

    @Test("Watch dynamic quota sub-cap clamps combined iPhone + Watch usage to 36 calls/day")
    func watchQuotaSubCap() {
        let store = makeIsolatedStore("quota")
        let cal = Calendar(identifier: .gregorian)
        let now = Date(timeIntervalSince1970: 1_767_000_000)
        let today = cal.startOfDay(for: now).timeIntervalSince1970

        // Unpaired / no phone count: flat 8/day cap.
        #expect(store.effectiveDailyCap(now: now, calendar: cal, isWatch: true) == 8)

        // Phone used 20 today -> Watch still capped at 8.
        store.recordSyncedPhoneQuota(day: today, count: 20)
        #expect(store.effectiveDailyCap(now: now, calendar: cal, isWatch: true) == 8)

        // Phone used 34 today -> Watch gets 2.
        store.recordSyncedPhoneQuota(day: today, count: 34)
        #expect(store.effectiveDailyCap(now: now, calendar: cal, isWatch: true) == 2)
        #expect(store.claimCall(now: now, calendar: cal, cap: store.effectiveDailyCap(now: now, calendar: cal, isWatch: true)) == true)
        #expect(store.claimCall(now: now, calendar: cal, cap: store.effectiveDailyCap(now: now, calendar: cal, isWatch: true)) == true)
        #expect(store.claimCall(now: now, calendar: cal, cap: store.effectiveDailyCap(now: now, calendar: cal, isWatch: true)) == false)

        // Phone used 36 today -> Watch gets 0.
        store.recordSyncedPhoneQuota(day: today, count: 36)
        #expect(store.effectiveDailyCap(now: now, calendar: cal, isWatch: true) == 0)

        // Yesterday's phone count is ignored on a new day.
        store.recordSyncedPhoneQuota(day: today - 86_400, count: 36)
        #expect(store.effectiveDailyCap(now: now, calendar: cal, isWatch: true) == 8)
    }

    @Test("HandForm watch subset exposes Classic + 4 wrist-legible Living Hands and clamps dense forms")
    func watchLivingHandSubset() {
        #expect(HandForm.watchCases == [
            .classic,
            .living(.livingBranch),
            .living(.starStream),
            .living(.koiStream),
            .living(.brassExpress),
        ])
        #expect(HandForm.ambient.watchResolved == .classic)
        #expect(HandForm.living(.marchingCrowd).watchResolved == .classic)
        #expect(HandForm.living(.pangmiParade).watchResolved == .classic)
        #expect(HandForm.living(.windLeaves).watchResolved == .classic)
        #expect(HandForm.living(.starStream).watchResolved == .living(.starStream))
    }
}
