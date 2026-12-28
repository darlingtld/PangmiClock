import ClockCore
import CoreLocation
import Foundation
import MapKit

typealias Place = SharedPlaces.Place

extension SharedPlaces.Place {
    var observer: Observer { Observer(latitude: latitude, longitude: longitude) }
    var timeZone: TimeZone { TimeZone(identifier: timeZoneID) ?? .current }

    /// Shown until location permission resolves; never used for a weather fetch.
    static let fallback = Place(id: nil, name: "", latitude: 39.9, longitude: 116.4,
                                timeZoneID: TimeZone.current.identifier)
}

/// When-In-Use location (spec §7.4) plus up to six saved cities (spec §6.7), stored in the App Group.
@MainActor
@Observable
final class PlaceStore: NSObject, CLLocationManagerDelegate {
    static let maxSaved = 6

    private(set) var current: Place? = SharedPlaces.currentLocation()
    private(set) var saved: [Place] = SharedPlaces.saved()
    private(set) var selectedID: String? = SharedPlaces.selectedID()

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        #if DEBUG
        // -debugPlace "lat,lon,TimeZoneID,Name" pins the current place for simulator runs.
        if let spec = UserDefaults.standard.string(forKey: "debugPlace") {
            let f = spec.split(separator: ",", maxSplits: 3).map(String.init)
            if f.count == 4, let lat = Double(f[0]), let lon = Double(f[1]) {
                debugPinned = true
                current = Place(id: nil, name: f[3], latitude: lat, longitude: lon, timeZoneID: f[2])
                SharedPlaces.setCurrentLocation(current)
                selectedID = nil
            }
        }
        #endif
    }

    private var debugPinned = false

    var active: Place {
        if let id = selectedID, let p = saved.first(where: { $0.id == id }) { return p }
        return current ?? saved.first ?? .fallback
    }

    /// False while showing `.fallback`: no city chosen and no location yet.
    var hasRealPlace: Bool { current != nil || !saved.isEmpty }

    var all: [Place] { (current.map { [$0] } ?? []) + saved }

    func requestLocation() {
        if debugPinned { return }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways: manager.requestLocation()
        default: break
        }
    }

    func select(_ place: Place) {
        selectedID = place.id
        SharedPlaces.setSelectedID(place.id)
    }

    func cycle() {
        guard all.count > 1, let i = all.firstIndex(of: active) else { return }
        select(all[(i + 1) % all.count])
    }

    func add(_ item: MKMapItem) {
        guard saved.count < Self.maxSaved else { return }
        let coordinate: CLLocationCoordinate2D
        if #available(iOS 26, *) {
            coordinate = item.location.coordinate
        } else {
            coordinate = item.placemark.coordinate
        }
        let place = Place(id: UUID().uuidString, name: item.name ?? "",
                          latitude: coordinate.latitude, longitude: coordinate.longitude,
                          timeZoneID: (item.timeZone ?? .current).identifier)
        saved.append(place)
        SharedPlaces.setSaved(saved)
        select(place)
    }

    func remove(_ place: Place) {
        saved.removeAll { $0.id == place.id }
        SharedPlaces.setSaved(saved)
        if selectedID == place.id { select(current ?? saved.first ?? .fallback) }
    }

    // MARK: CLLocationManagerDelegate

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways { manager.requestLocation() }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        Task { @MainActor in
            let (name, zone) = await Self.reverseGeocode(loc)
            let place = Place(id: nil, name: name,
                              latitude: loc.coordinate.latitude, longitude: loc.coordinate.longitude,
                              timeZoneID: (zone ?? .current).identifier)
            current = place
            SharedPlaces.setCurrentLocation(place)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    /// City name and time zone for a coordinate.
    static func reverseGeocode(_ loc: CLLocation) async -> (String, TimeZone?) {
        if #available(iOS 26, *) {
            let item = try? await MKReverseGeocodingRequest(location: loc)?.mapItems.first
            return (item?.name ?? "", item?.timeZone)
        }
        let mark = try? await CLGeocoder().reverseGeocodeLocation(loc).first
        return (mark?.locality ?? mark?.name ?? "", mark?.timeZone)
    }
}
