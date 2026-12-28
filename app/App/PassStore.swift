import ClockCore
import StoreKit

/// Observatory Pass entitlement through StoreKit 2, mirrored into the App Group (spec §10.4).
@MainActor
@Observable
final class PassStore {
    static let productIDs = ["com.pangmiclock.pass.annual", "com.pangmiclock.pass.monthly", "com.pangmiclock.pass.lifetime"]
    static let subscriptionGroupID = "SOTAPASS"

    /// Debug builds grant the Pass without a purchase (project.yml sets GRANT_PASS for Debug only).
    #if GRANT_PASS
    static let granted = true
    #else
    static let granted = false
    #endif

    private(set) var isActive: Bool
    private let store: SharedStore

    init(store: SharedStore) {
        self.store = store
        isActive = store.hasObservatoryPass
        Task { await refresh() }
        Task { await listen() }
    }

    /// Re-derives the entitlement from verified transactions only.
    func refresh() async {
        var active = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, Self.productIDs.contains(t.productID), t.revocationDate == nil {
                active = true
            }
        }
        if Self.granted { active = true }
        isActive = active
        store.hasObservatoryPass = active
    }

    private func listen() async {
        for await result in Transaction.updates {
            if case .verified(let t) = result { await t.finish() }
            await refresh()
        }
    }
}
