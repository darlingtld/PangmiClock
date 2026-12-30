#if canImport(CoreLocation)
import CoreLocation
import Foundation
#if canImport(MapKit)
@preconcurrency import MapKit
#endif

/// Shared `@MainActor` one-shot location fetcher used by both the app and WidgetKit (spec §7.4).
/// Turns location hardware off immediately after each fix and enforces a strict async timeout.
@MainActor
public final class LocationFetcher: NSObject, CLLocationManagerDelegate {
    public struct Fix: Sendable, Equatable {
        public var latitude: Double
        public var longitude: Double
        public var timestamp: Date
        public var horizontalAccuracy: Double
        public var isReducedAccuracy: Bool

        public init(latitude: Double, longitude: Double, timestamp: Date,
                    horizontalAccuracy: Double, isReducedAccuracy: Bool) {
            self.latitude = latitude
            self.longitude = longitude
            self.timestamp = timestamp
            self.horizontalAccuracy = horizontalAccuracy
            self.isReducedAccuracy = isReducedAccuracy
        }
    }

    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<Fix?, Never>?
    private var timeoutTask: Task<Void, Never>?

    public override init() {
        super.init()
        manager.delegate = self
    }

    /// Requests a single location fix with a bounded timeout.
    /// Reuses a fresh OS-cached `manager.location` first to avoid unnecessary radio wakes.
    public func fetch(timeout: TimeInterval = 4.0, isWidget: Bool = false) async -> Fix? {
        if isWidget {
            #if os(iOS)
            guard manager.isAuthorizedForWidgetUpdates else { return nil }
            #else
            // watchOS WidgetKit extensions lack isAuthorizedForWidgetUpdates (spec §8a.2); read cached App Group place only.
            return nil
            #endif
        } else {
            let status = manager.authorizationStatus
            #if os(iOS) || os(watchOS)
            guard status == .authorizedWhenInUse || status == .authorizedAlways else { return nil }
            #else
            guard status == .authorizedAlways else { return nil }
            #endif
        }

        let reduced = manager.accuracyAuthorization == .reducedAccuracy
        let freshWindow: TimeInterval = reduced ? 20 * 60 : 5 * 60
        if let cached = manager.location,
           cached.horizontalAccuracy >= 0,
           Date().timeIntervalSince(cached.timestamp) < freshWindow {
            return makeFix(from: cached, reducedAuthorization: reduced)
        }

        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        manager.desiredAccuracy = lowPower ? kCLLocationAccuracyKilometer : kCLLocationAccuracyHundredMeters
        let effectiveTimeout = (isWidget && lowPower) ? min(timeout, 2.5) : timeout

        return await withTaskCancellationHandler {
            await withCheckedContinuation { (cont: CheckedContinuation<Fix?, Never>) in
                self.cancelInFlight()
                self.continuation = cont
                self.timeoutTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: UInt64(max(0, effectiveTimeout) * 1_000_000_000))
                    self?.cancelInFlight()
                }
                self.manager.requestLocation()
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.cancelInFlight()
            }
        }
    }

    private func cancelInFlight() {
        timeoutTask?.cancel()
        timeoutTask = nil
        manager.stopUpdatingLocation()
        if let cont = continuation {
            continuation = nil
            cont.resume(returning: nil)
        }
    }

    private func makeFix(from loc: CLLocation, reducedAuthorization: Bool) -> Fix {
        let reduced = reducedAuthorization || loc.horizontalAccuracy > 1500
        return Fix(latitude: loc.coordinate.latitude, longitude: loc.coordinate.longitude,
                   timestamp: loc.timestamp, horizontalAccuracy: loc.horizontalAccuracy,
                   isReducedAccuracy: reduced)
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        Task { @MainActor [weak self] in
            guard let self, let cont = self.continuation else { return }
            self.timeoutTask?.cancel()
            self.timeoutTask = nil
            self.continuation = nil
            let reduced = self.manager.accuracyAuthorization == .reducedAccuracy
            cont.resume(returning: self.makeFix(from: loc, reducedAuthorization: reduced))
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor [weak self] in
            guard let self, let cont = self.continuation else { return }
            self.timeoutTask?.cancel()
            self.timeoutTask = nil
            self.continuation = nil
            cont.resume(returning: nil)
        }
    }
}

/// Localized city-name reverse geocoder shared across iOS 18–26+ (spec §7.4).
@MainActor
public enum PlaceGeocoder {
    public struct Result: Sendable, Equatable {
        public var name: String
        public var timeZoneID: String?
    }

    /// Resolves a localized city label matching `language`, returning `nil` on offline/throttle/timeout.
    public static func resolve(latitude: Double, longitude: Double, language: DialLanguage,
                               timeout: TimeInterval = 4.0) async -> Result? {
        let languageRaw = language.rawValue
        return await withTaskGroup(of: Result?.self) { group in
            group.addTask {
                await Self.performGeocode(latitude: latitude, longitude: longitude, languageRaw: languageRaw)
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: UInt64(max(0, timeout) * 1_000_000_000))
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }

    private static func performGeocode(latitude: Double, longitude: Double, languageRaw: String) async -> Result? {
        let loc = CLLocation(latitude: latitude, longitude: longitude)
        let locale = Locale(identifier: languageRaw)
        #if canImport(MapKit)
        if #available(iOS 26, macOS 26, watchOS 26, *) {
            guard let request = MKReverseGeocodingRequest(location: loc) else { return nil }
            request.preferredLocale = locale
            guard let item = try? await request.mapItems.first else { return nil }
            let reps = item.addressRepresentations
            let name = reps?.cityName
                ?? reps?.cityWithContext(.short)
                ?? reps?.regionName
                ?? item.address?.shortAddress
                ?? item.name
                ?? ""
            guard !name.isEmpty else { return nil }
            return Result(name: name, timeZoneID: item.timeZone?.identifier)
        }
        #endif
        return await performLegacyGeocode(loc: loc, locale: locale)
    }

    @available(iOS, deprecated: 26.0)
    @available(macOS, deprecated: 26.0)
    @available(watchOS, deprecated: 26.0)
    private static func performLegacyGeocode(loc: CLLocation, locale: Locale) async -> Result? {
        guard let mark = try? await CLGeocoder().reverseGeocodeLocation(loc, preferredLocale: locale).first else {
            return nil
        }
        let name = mark.locality ?? mark.subAdministrativeArea ?? mark.administrativeArea ?? mark.country ?? mark.name ?? ""
        guard !name.isEmpty else { return nil }
        return Result(name: name, timeZoneID: mark.timeZone?.identifier)
    }
}
#endif
