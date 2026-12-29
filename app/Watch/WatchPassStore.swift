import ClockCore
import Foundation
import StoreKit

/// Native StoreKit 2 Observatory Pass verification for watchOS 11+ (spec §8a.3).
/// Mirrors verified entitlement into the watch's local App Group container (`pass.active`).
@MainActor
@Observable
final class WatchPassStore {
    static let productIDs = ["com.pangmiclock.pass.annual", "com.pangmiclock.pass.monthly", "com.pangmiclock.pass.lifetime"]

    #if GRANT_PASS
    static let granted = true
    #else
    static let granted = false
    #endif

    private(set) var isActive: Bool
    private(set) var hasLocalVerification = false
    private let store: SharedStore

    init(store: SharedStore) {
        self.store = store
        self.isActive = Self.granted || store.hasObservatoryPass
        if Self.granted { store.hasObservatoryPass = true }
        Task { await refresh() }
        Task { await listen() }
    }

    /// Re-derives entitlement from signed StoreKit 2 transactions directly on Apple Watch.
    func refresh() async {
        var active = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let tx) = result, Self.productIDs.contains(tx.productID), tx.revocationDate == nil {
                active = true
            }
        }
        if Self.granted { active = true }
        hasLocalVerification = true
        isActive = active
        store.hasObservatoryPass = active
    }

    /// Optimistic hint from iPhone WatchConnectivity: `true` unlocks immediately while StoreKit syncs;
    /// `false` never downgrades a locally verified watch entitlement.
    func applyCompanionHint(_ hint: Bool) {
        if hint {
            isActive = true
            store.hasObservatoryPass = true
        }
    }

    func restorePurchases() async {
        try? await AppStore.sync()
        await refresh()
    }

    private func listen() async {
        for await result in Transaction.updates {
            if case .verified(let tx) = result { await tx.finish() }
            await refresh()
        }
    }
}
