//
//  SubscriptionStore.swift
//  Apexbeat
//

import CryptoKit
import Foundation
import StoreKit

enum SubscriptionPlan: String {
    case free
    case lite
    case pro

    var displayName: String {
        switch self {
        case .free: "Free"
        case .lite: "Lite"
        case .pro: "Pro"
        }
    }

    var rank: Int {
        switch self {
        case .free: 0
        case .lite: 1
        case .pro: 2
        }
    }
}

// MARK: - API Service

struct AppleIAPVerifyResponse: Decodable, Sendable {
    let ok: Bool?
    let environment: String?
    let planKey: String?
    let subscriptionStatus: String?
    let originalTransactionId: String?
    let productId: String?
    let expiresDate: String?
}

struct AppleSubscriptionStatusResponse: Decodable, Sendable {
    let planKey: String?
    let subscriptionStatus: String?
    let productId: String?
    let expiresDate: String?
    let autoRenewStatus: Int?
}

protocol AppleIAPServicing: Sendable {
    func verifyAppleTransaction(jws: String) async throws -> AppleIAPVerifyResponse
    func fetchAppleSubscriptionStatus() async throws -> AppleSubscriptionStatusResponse
}

struct LiveAppleIAPService: AppleIAPServicing {
    private struct VerifyRequest: Encodable { let signedTransactionInfo: String }

    func verifyAppleTransaction(jws: String) async throws -> AppleIAPVerifyResponse {
        let body = try JSONEncoder().encode(VerifyRequest(signedTransactionInfo: jws))
        return try await APIClient.request(
            "POST",
            path: "/api/apple/iap/verify",
            body: body,
            authenticated: true
        )
    }

    func fetchAppleSubscriptionStatus() async throws -> AppleSubscriptionStatusResponse {
        try await APIClient.request(
            "GET",
            path: "/api/apple/subscription/status",
            authenticated: true
        )
    }
}

// MARK: - Display State

enum SubscriptionDisplayState: Equatable {
    case free
    case activeRenews(Date?)
    case activeCancels(Date?)
    case expired
}

// MARK: - Store

@Observable
@MainActor
final class SubscriptionStore {
    static let liteProductID = "APXBTLITE"
    static let proProductID = "APXBTPRO"

    static let productIDs: [String] = [liteProductID, proProductID]

    // Products keyed by id
    var products: [String: Product] = [:]

    // Current entitlement (mirrored from backend after verify, and from
    // local Transaction.currentEntitlements when offline).
    var currentPlan: SubscriptionPlan = .free
    var subscriptionStatus: String?
    var expiresDate: Date?
    var activeProductID: String?

    // Will the subscription auto-renew at expiresDate?
    // Sourced from local StoreKit 2 RenewalInfo (instantly reactive after the
    // user toggles auto-renew in the system manage-subscriptions sheet), with
    // a fallback to the backend's optional autoRenewStatus field.
    var willAutoRenew: Bool = true

    // Plan reported by the backend dashboard endpoint. Used as a fallback
    // source of truth so banners hide for users whose plan was granted
    // outside StoreKit (admin grants, web purchases) before the StoreKit
    // status endpoint has caught up.
    var backendPlanKey: String?

    var isLoading = false
    var purchaseError: String?
    var statusRefreshError: String?

    /// The current app user's appAccountToken (derived from user.id). When
    /// set, reconcile/restore will skip any Apple transactions whose token
    /// belongs to a different user. Untagged legacy transactions still get
    /// through — the backend must de-dupe those by originalTransactionId.
    var currentAppAccountToken: UUID?

    private let apiService: AppleIAPServicing
    private var transactionListener: Task<Void, Never>?

    // 30s debounce on /status calls (per the foreground reconciliation spec).
    private var lastStatusRefreshAt: Date?
    private let statusRefreshMinInterval: TimeInterval = 30
    private var statusRefreshTask: Task<Void, Never>?

    init(apiService: AppleIAPServicing? = nil) {
        self.apiService = apiService ?? LiveAppleIAPService()
        transactionListener = listenForTransactions()
    }

    // MARK: - Product Access

    func product(for plan: SubscriptionPlan) -> Product? {
        switch plan {
        case .lite: return products[Self.liteProductID]
        case .pro:  return products[Self.proProductID]
        case .free: return nil
        }
    }

    private var backendPlan: SubscriptionPlan {
        guard let key = backendPlanKey?.lowercased(),
              let plan = SubscriptionPlan(rawValue: key) else { return .free }
        return plan
    }

    var effectivePlan: SubscriptionPlan {
        currentPlan.rank >= backendPlan.rank ? currentPlan : backendPlan
    }

    var hasActiveSubscription: Bool {
        effectivePlan != .free
    }

    var displayState: SubscriptionDisplayState {
        let status = subscriptionStatus?.lowercased() ?? ""
        if status == "expired" || status == "revoked" { return .expired }
        if status == "active" {
            return willAutoRenew ? .activeRenews(expiresDate) : .activeCancels(expiresDate)
        }
        // No backend-confirmed Apple status yet — fall back to plan rank so the
        // existing dashboard-derived plan still displays sensibly.
        return effectivePlan == .free ? .free : .activeRenews(expiresDate)
    }

    func applyBackendPlan(_ planKey: String?) {
        backendPlanKey = planKey
    }

    /// Clears all in-memory entitlement state. Call on sign-out so the next
    /// user doesn't briefly see the previous user's plan/expiry. Does NOT
    /// touch StoreKit — Apple's transactions are tied to the device's Apple
    /// ID, not the app account.
    func reset() {
        currentPlan = .free
        subscriptionStatus = nil
        expiresDate = nil
        activeProductID = nil
        willAutoRenew = true
        backendPlanKey = nil
        purchaseError = nil
        statusRefreshError = nil
        lastStatusRefreshAt = nil
        currentAppAccountToken = nil
    }

    /// Deterministic UUID derived from a stable user identifier (e.g. Mongo
    /// ObjectId). Used as Apple's `appAccountToken` so the backend can detect
    /// when a transaction's bound user doesn't match the authenticated user.
    static func appAccountToken(forUserID userID: String) -> UUID {
        let digest = SHA256.hash(data: Data(userID.utf8))
        let bytes = Array(digest.prefix(16))
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }

    // MARK: - Load

    var productsUnavailable = false

    func loadProducts() async {
        #if DEBUG
        let bundleID = Bundle.main.bundleIdentifier ?? "<unknown>"
        print("[StoreKit] loadProducts request — bundleID=\(bundleID), ids=\(Self.productIDs)")
        #endif
        do {
            let fetched = try await Product.products(for: Self.productIDs)
            var map: [String: Product] = [:]
            for p in fetched { map[p.id] = p }
            products = map
            productsUnavailable = map.isEmpty
            #if DEBUG
            print("[StoreKit] products.count=\(map.count), keys=\(Array(map.keys)), bundleID=\(bundleID)")
            if map.isEmpty {
                print("[StoreKit] No products returned for IDs \(Self.productIDs). Check ASC product IDs (case-sensitive), bundle ID match (expecting com.isoft.apexbeat), In-App Purchase capability, sandbox sign-in, and that products are linked to an app version (first-subscription rule).")
            }
            #endif
        } catch {
            productsUnavailable = true
            #if DEBUG
            print("[StoreKit] loadProducts error: \(error)")
            #endif
        }
    }

    // MARK: - Purchase

    func purchase(_ product: Product, appAccountToken: UUID? = nil) async -> Bool {
        isLoading = true
        purchaseError = nil
        defer { isLoading = false }

        do {
            let options: Set<Product.PurchaseOption>
            if let appAccountToken {
                options = [.appAccountToken(appAccountToken)]
            } else {
                options = []
            }
            let result = try await product.purchase(options: options)
            switch result {
            case .success(let verification):
                let jws = verification.jwsRepresentation
                let transaction = try checkVerified(verification)
                let ok = await verifyWithBackend(jws: jws)
                if ok {
                    await transaction.finish()
                }
                await refreshLocalRenewalInfo()
                return true
            case .userCancelled:
                return false
            case .pending:
                purchaseError = "Purchase pending approval"
                return false
            @unknown default:
                return false
            }
        } catch {
            purchaseError = error.localizedDescription
            return false
        }
    }

    // MARK: - Restore

    func restorePurchases() async {
        isLoading = true
        purchaseError = nil
        defer { isLoading = false }

        do {
            try await AppStore.sync()
            await reconcileCurrentEntitlements()
            await refreshStatus(force: true)
        } catch {
            purchaseError = error.localizedDescription
        }
    }

    /// Iterate current entitlements and POST each verified JWS to /verify.
    /// Call after Restore Purchases / manage-subs sheet dismiss — catches
    /// refunds, revokes, and explicit restores. Skips transactions whose
    /// `appAccountToken` doesn't match the current user (cross-account
    /// contamination from sandbox / shared-device scenarios).
    func reconcileCurrentEntitlements() async {
        let myToken = currentAppAccountToken
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            if let txnToken = transaction.appAccountToken,
               let myToken,
               txnToken != myToken {
                #if DEBUG
                print("[SubscriptionStore] skipping transaction \(transaction.originalID) — appAccountToken belongs to another user")
                #endif
                continue
            }
            _ = await verifyWithBackend(jws: result.jwsRepresentation)
        }
        await refreshLocalRenewalInfo()
    }

    // MARK: - Transaction Listener

    private func listenForTransactions() -> Task<Void, Never> {
        Task { [weak self] in
            for await update in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = update {
                    let ok = await self.verifyWithBackend(jws: update.jwsRepresentation)
                    if ok {
                        await transaction.finish()
                    }
                    // On non-2xx (other than 401, which APIClient already retries
                    // via token refresh), leave the transaction unfinished. Apple
                    // will redeliver it on next launch / next foreground via
                    // Transaction.updates, giving us a free retry channel.
                    await self.refreshLocalRenewalInfo()
                }
            }
        }
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw NSError(
                domain: "SubscriptionStore",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "Transaction failed Apple verification"]
            )
        case .verified(let safe):
            return safe
        }
    }

    // MARK: - Backend

    /// Returns true iff the backend acknowledged the transaction (2xx).
    @discardableResult
    func verifyWithBackend(jws: String) async -> Bool {
        guard APIClient.authToken != nil else { return false }
        do {
            let response = try await apiService.verifyAppleTransaction(jws: jws)
            apply(plan: response.planKey,
                  status: response.subscriptionStatus,
                  productId: response.productId,
                  expiresDateString: response.expiresDate)
            // We now have a server-confirmed entitlement — clear any stale
            // /status banner so the user isn't left with a misleading error.
            statusRefreshError = nil
            return true
        } catch {
            if Self.isCancellation(error) {
                #if DEBUG
                print("[SubscriptionStore] verify cancelled — ignored")
                #endif
                return false
            }
            #if DEBUG
            print("[SubscriptionStore] verifyWithBackend error: \(error)")
            #endif
            purchaseError = error.localizedDescription
            return false
        }
    }

    func refreshStatus(force: Bool = false) async {
        // Skip if not logged in — endpoint requires auth.
        guard APIClient.authToken != nil else { return }

        if !force,
           let last = lastStatusRefreshAt,
           Date().timeIntervalSince(last) < statusRefreshMinInterval {
            return
        }

        // Coalesce concurrent calls so we never have two in flight that could
        // cancel each other.
        if let inFlight = statusRefreshTask {
            await inFlight.value
            return
        }

        let task = Task { [weak self] in
            guard let self else { return }
            await self.performStatusRefresh()
        }
        statusRefreshTask = task
        await task.value
        statusRefreshTask = nil
    }

    private func performStatusRefresh() async {
        do {
            let response = try await apiService.fetchAppleSubscriptionStatus()
            apply(plan: response.planKey,
                  status: response.subscriptionStatus,
                  productId: response.productId,
                  expiresDateString: response.expiresDate)
            if let autoRenewStatus = response.autoRenewStatus {
                willAutoRenew = autoRenewStatus == 1
            }
            await refreshLocalRenewalInfo()
            lastStatusRefreshAt = Date()
            statusRefreshError = nil
        } catch {
            if Self.isCancellation(error) {
                #if DEBUG
                print("[SubscriptionStore] refreshStatus cancelled — ignored")
                #endif
                return
            }
            if case let APIError.httpError(statusCode, message) = error,
               statusCode == 400,
               Self.isNoSubscriptionMessage(message) {
                // User just hasn't subscribed yet — that's not an error.
                currentPlan = .free
                subscriptionStatus = nil
                activeProductID = nil
                expiresDate = nil
                willAutoRenew = true
                statusRefreshError = nil
                lastStatusRefreshAt = Date()
                return
            }
            #if DEBUG
            print("[SubscriptionStore] refreshStatus error: \(error)")
            #endif
            // Don't alarm the user when verify already established a valid
            // entitlement — /status only enriches it with autoRenewStatus, so
            // a transient 5xx here shouldn't show as a top-level error.
            if subscriptionStatus == nil {
                statusRefreshError = "Couldn't refresh subscription status. Pull to retry."
            }
        }
    }

    /// True iff this device's Apple ID has an auto-renewable subscription
    /// that will renew. Used by the delete-account flow — the backend
    /// dashboard plan can lag Apple (especially when /status is down), so
    /// nagging users to cancel based on `effectivePlan` produces false
    /// positives for people who already cancelled auto-renew or whose plan
    /// was granted outside StoreKit.
    func hasRenewingAppleSubscription() async -> Bool {
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            guard let status = await transaction.subscriptionStatus else { continue }
            if case .verified(let info) = status.renewalInfo,
               info.autoRenewPreference != nil {
                return true
            }
        }
        return false
    }

    /// Pull willAutoRenew from local StoreKit 2 RenewalInfo. This stays in
    /// sync with the user's choices in the manage-subscriptions sheet without
    /// requiring a backend round-trip.
    private func refreshLocalRenewalInfo() async {
        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            guard let status = await transaction.subscriptionStatus else { continue }
            if case .verified(let info) = status.renewalInfo {
                // For auto-renewables, autoRenewPreference is nil if the user
                // has disabled auto-renew (or the sub is otherwise not going
                // to renew). See Apple docs for RenewalInfo.autoRenewPreference.
                willAutoRenew = info.autoRenewPreference != nil
                return
            }
        }
    }

    private static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if case let APIError.networkError(inner) = error {
            let ns = inner as NSError
            if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return true }
        }
        let ns = error as NSError
        return ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled
    }

    private static func isNoSubscriptionMessage(_ message: String) -> Bool {
        let lower = message.lowercased()
        return lower.contains("no app store subscription")
            || lower.contains("no subscription on file")
    }

    private func apply(plan: String?, status: String?, productId: String?, expiresDateString: String?) {
        if let plan, let parsed = SubscriptionPlan(rawValue: plan.lowercased()) {
            currentPlan = parsed
        }
        subscriptionStatus = status
        activeProductID = productId
        if let expiresDateString {
            expiresDate = ISO8601DateFormatter().date(from: expiresDateString)
        } else {
            expiresDate = nil
        }
    }
}
