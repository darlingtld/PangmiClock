import ClockCore
import Combine
import CoreLocation
import Foundation
import MapKit
import WidgetKit

typealias Place = SharedPlaces.Place

extension SharedPlaces.Place {
    var observer: Observer { Observer(latitude: latitude, longitude: longitude) }
    var timeZone: TimeZone { TimeZone(identifier: timeZoneID) ?? .current }

    /// Shown until location permission resolves; never used for a weather fetch.
    static let fallback = Place(id: nil, name: "", latitude: 39.9, longitude: 116.4,
                                timeZoneID: TimeZone.current.identifier)
}

/// When-In-Use location (spec §7.4) plus up to six saved cities (spec §6.8), stored in the App Group.
@MainActor
final class PlaceStore: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let maxSaved = 6

    @Published private(set) var current: Place? = SharedPlaces.currentLocation()
    @Published private(set) var saved: [Place] = SharedPlaces.saved()
    @Published private(set) var selectedID: String? = SharedPlaces.selectedID()
    @Published private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published private(set) var isReducedAccuracy: Bool = false

    private let manager = CLLocationManager()
    private let fetcher = LocationFetcher()
    private var lastFetchAt = Date.distantPast
    private var debugPinned = false

    override init() {
        super.init()
        manager.delegate = self
        authorizationStatus = manager.authorizationStatus
        isReducedAccuracy = manager.accuracyAuthorization == .reducedAccuracy
        #if DEBUG
        // -debugPlace "lat,lon,TimeZoneID,Name" pins the current place for simulator runs.
        if let spec = UserDefaults.standard.string(forKey: "debugPlace") {
            let f = spec.split(separator: ",", maxSplits: 3).map(String.init)
            if f.count == 4, let lat = Double(f[0]), let lon = Double(f[1]) {
                debugPinned = true
                current = Place(id: nil, name: f[3], latitude: lat, longitude: lon, timeZoneID: f[2],
                                updatedAt: Date(), isReducedAccuracy: false)
                SharedPlaces.setCurrentLocation(current)
                selectedID = nil
            }
        }
        #endif
    }

    var active: Place {
        if let id = selectedID, let p = saved.first(where: { $0.id == id }) { return p }
        return current ?? saved.first ?? .fallback
    }

    /// False while showing `.fallback`: no city chosen and no location yet.
    var hasRealPlace: Bool { current != nil || !saved.isEmpty }

    var all: [Place] { (current.map { [$0] } ?? []) + saved }

    var isLocationDenied: Bool {
        authorizationStatus == .denied || authorizationStatus == .restricted
    }

    func requestLocation() {
        if debugPinned { return }
        authorizationStatus = manager.authorizationStatus
        isReducedAccuracy = manager.accuracyAuthorization == .reducedAccuracy
        if authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            Task { await refreshLocation(language: SharedPlaces.settings().language, force: false) }
        }
    }

    /// One-shot location refresh with 60 s debounce (unless `force`), `>= 500 m` cell-change check,
    /// `(cell, language)` cached geocoding, and monotonic App Group persistence (spec §7.4).
    func refreshLocation(language: DialLanguage, force: Bool = false) async {
        if debugPinned { return }
        authorizationStatus = manager.authorizationStatus
        isReducedAccuracy = manager.accuracyAuthorization == .reducedAccuracy
        if authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
            return
        }
        guard authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways else { return }
        let now = Date()
        if !force, now.timeIntervalSince(lastFetchAt) < 60 { return }
        lastFetchAt = now

        guard let fix = await fetcher.fetch(timeout: 5.0, isWidget: false) else { return }
        isReducedAccuracy = fix.isReducedAccuracy

        let newKey = LocationKey(latitude: fix.latitude, longitude: fix.longitude, reducedAccuracy: fix.isReducedAccuracy)
        if let existing = current {
            let dist = LocationKey.distanceMeters(
                from: (existing.latitude, existing.longitude),
                to: (fix.latitude, fix.longitude)
            )
            let sameCell = existing.locationKey == newKey
            let sameAccuracy = (existing.isReducedAccuracy == true) == fix.isReducedAccuracy
            let hasLocalizedName = !existing.name.isEmpty && existing.nameLanguage == language
            // Ignore sub-500 m jitter within the same quantized cell when label & accuracy match.
            if (sameCell || dist < 500) && sameAccuracy && hasLocalizedName {
                return
            }
        }

        let (name, tzID) = await resolveLabel(latitude: fix.latitude, longitude: fix.longitude,
                                              key: newKey, language: language, existing: current)
        let candidate = Place(id: nil, name: name, latitude: fix.latitude, longitude: fix.longitude,
                              timeZoneID: tzID, updatedAt: fix.timestamp,
                              isReducedAccuracy: fix.isReducedAccuracy,
                              nameLanguage: name.isEmpty ? nil : language)
        current = SharedPlaces.saveCurrentLocation(candidate)
    }

    /// Re-localizes the current GPS city label when the user changes `DialLanguage` in Settings.
    func refreshLabelForLanguage(_ language: DialLanguage) async {
        guard !debugPinned, let existing = current, existing.nameLanguage != language else { return }
        let key = existing.locationKey
        let (name, tzID) = await resolveLabel(latitude: existing.latitude, longitude: existing.longitude,
                                              key: key, language: language, existing: existing)
        guard !name.isEmpty else { return }
        var updated = existing
        updated.name = name
        updated.timeZoneID = tzID
        updated.nameLanguage = language
        updated.updatedAt = max(existing.updatedAt ?? .distantPast, Date())
        current = SharedPlaces.saveCurrentLocation(updated)
    }

    private func resolveLabel(latitude: Double, longitude: Double, key: LocationKey,
                              language: DialLanguage, existing: Place?) async -> (String, String) {
        if let cached = SharedPlaces.cachedLabel(for: key, language: language) {
            return (cached.name, cached.timeZoneID)
        }
        if let geo = await PlaceGeocoder.resolve(latitude: latitude, longitude: longitude,
                                                 language: language, timeout: 4.0) {
            let tz = geo.timeZoneID ?? existing?.timeZoneID ?? TimeZone.current.identifier
            SharedPlaces.cacheLabel(.init(name: geo.name, timeZoneID: tz), for: key, language: language)
            return (geo.name, tz)
        }
        if let existing, !existing.name.isEmpty {
            let dist = LocationKey.distanceMeters(
                from: (existing.latitude, existing.longitude),
                to: (latitude, longitude)
            )
            if dist < 10_000 {
                return (existing.name, existing.timeZoneID)
            }
        }
        return ("", TimeZone.current.identifier)
    }

    func selectCurrentLocation() {
        selectedID = nil
        SharedPlaces.setSelectedID(nil)
        WidgetCenter.shared.reloadTimelines(ofKind: "DialWidget")
    }

    func select(_ place: Place) {
        selectedID = place.id
        SharedPlaces.setSelectedID(place.id)
        WidgetCenter.shared.reloadTimelines(ofKind: "DialWidget")
    }

    func cycle() {
        guard all.count > 1, let i = all.firstIndex(of: active) else { return }
        select(all[(i + 1) % all.count])
    }

    func add(_ item: MKMapItem) {
        guard saved.count < Self.maxSaved else { return }
        let coordinate: CLLocationCoordinate2D
        let displayName: String
        if #available(iOS 26, *) {
            coordinate = item.location.coordinate
            displayName = item.addressRepresentations?.cityName ?? item.name ?? ""
        } else {
            coordinate = item.placemark.coordinate
            displayName = item.name ?? ""
        }
        let place = Place(id: UUID().uuidString, name: displayName,
                          latitude: coordinate.latitude, longitude: coordinate.longitude,
                          timeZoneID: (item.timeZone ?? .current).identifier)
        saved.append(place)
        SharedPlaces.setSaved(saved)
        select(place)
    }

    func remove(_ place: Place) {
        saved.removeAll { $0.id == place.id }
        SharedPlaces.setSaved(saved)
        if selectedID == place.id {
            select(current ?? saved.first ?? .fallback)
        } else {
            WidgetCenter.shared.reloadTimelines(ofKind: "DialWidget")
        }
    }

    // MARK: CLLocationManagerDelegate

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        let reduced = manager.accuracyAuthorization == .reducedAccuracy
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.authorizationStatus = status
            self.isReducedAccuracy = reduced
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                await self.refreshLocation(language: SharedPlaces.settings().language, force: true)
            }
        }
    }
}
