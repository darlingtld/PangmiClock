import ClockCore
import SwiftUI
import UIKit

@main
struct PangmiClockApp: App {
    @State private var model = ClockModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ClockScreen()
                .environment(model)
                .onOpenURL { url in
                    // pangmiclock://place/<id> from a widget tap (spec §8).
                    if url.host == "place", let id = url.pathComponents.dropFirst().first,
                       let p = model.places.saved.first(where: { $0.id == id }) {
                        model.places.select(p)
                    }
                }
                .onChange(of: scenePhase) {
                    model.handleScenePhase(scenePhase)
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
                .onChange(of: model.settings.keepAwake) { updatePower() }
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
