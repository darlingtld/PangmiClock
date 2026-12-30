import ClockCore
import Combine
import StoreKit

/// Observatory Pass entitlement through StoreKit 2, mirrored into the App Group (spec §10.4).
@MainActor
final class PassStore: ObservableObject {
    static let productIDs = ["com.pangmiclock.pass.annual", "com.pangmiclock.pass.monthly", "com.pangmiclock.pass.lifetime"]
    static let subscriptionGroupID = "SOTAPASS"

    /// Debug builds grant the Pass without a purchase (project.yml sets GRANT_PASS for Debug only).
    #if GRANT_PASS
    static let granted = true
    #else
    static let granted = false
    #endif

    @Published private(set) var isActive: Bool
    @Published private(set) var products: [Product] = []
    @Published private(set) var isLoadingProducts = false
    @Published private(set) var purchasingID: String?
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

    /// Loads StoreKit 2 products in canonical display order for the iOS 15-16 paywall fallback.
    func loadProducts() async {
        guard !isLoadingProducts else { return }
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        guard let fetched = try? await Product.products(for: Self.productIDs) else { return }
        let order = Dictionary(uniqueKeysWithValues: Self.productIDs.enumerated().map { ($1, $0) })
        products = fetched.sorted { (order[$0.id] ?? Int.max) < (order[$1.id] ?? Int.max) }
    }

    /// Purchases a StoreKit 2 product on iOS 15-16 and refreshes entitlement state.
    func purchase(_ product: Product) async {
        guard purchasingID == nil else { return }
        purchasingID = product.id
        defer { purchasingID = nil }
        if let result = try? await product.purchase(),
           case .success(.verified(let transaction)) = result {
            await transaction.finish()
            await refresh()
        }
    }

    private func listen() async {
        for await result in Transaction.updates {
            if case .verified(let t) = result { await t.finish() }
            await refresh()
        }
    }
}
