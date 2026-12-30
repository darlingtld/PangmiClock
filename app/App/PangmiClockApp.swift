import ClockCore
import SwiftUI
import UIKit

@main
struct PangmiClockApp: App {
    @StateObject private var model = ClockModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ClockScreen()
                .environmentObject(model)
                .onOpenURL { url in
                    // pangmiclock://place/<id> from a widget tap (spec §8).
                    if url.host == "place", let id = url.pathComponents.dropFirst().first,
                       let p = model.places.saved.first(where: { $0.id == id }) {
                        model.places.select(p)
                    }
                }
                .onValueChange(of: scenePhase) { newPhase in
                    model.handleScenePhase(newPhase)
                    updatePower()
                }
                .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryStateDidChangeNotification)) { _ in
                    updatePower()
                }
                .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryLevelDidChangeNotification)) { _ in
                    updatePower()
                }
                .onAppear {
                    UIDevice.current.isBatteryMonitoringEnabled = true
                    updatePower()
                }
                .onValueChange(of: model.settings.keepAwake) { _ in updatePower() }
        }
    }

    /// Applies the Keep Screen On setting (spec §6.6) and the battery frame-rate cap.
    private func updatePower() {
        let device = UIDevice.current
        let charging = [.charging, .full].contains(device.batteryState)
        let mode = model.settings.keepAwake
        UIApplication.shared.isIdleTimerDisabled = mode.holdsScreen(
            active: scenePhase == .active, charging: charging, batteryLevel: device.batteryLevel)
        model.batteryThrottle = mode.throttles(charging: charging)
    }
}
