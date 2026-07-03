//
//  SubscriptionStoreTests.swift
//  ApexbeatTests
//

import Foundation
import Testing
@testable import Apexbeat

@MainActor
final class MockAppleIAPService: AppleIAPServicing {
    enum VerifyResult {
        case success(AppleIAPVerifyResponse)
        case failure(Error)
    }
    enum StatusResult {
        case success(AppleSubscriptionStatusResponse)
        case failure(Error)
    }

    var verifyResult: VerifyResult = .success(
        AppleIAPVerifyResponse(
            ok: true,
            environment: "Sandbox",
            planKey: "pro",
            subscriptionStatus: "active",
            originalTransactionId: "100000",
            productId: "APXBTPRO",
            expiresDate: "2026-06-30T12:00:00.000Z"
        )
    )

    var statusResult: StatusResult = .success(
        AppleSubscriptionStatusResponse(
            planKey: "pro",
            subscriptionStatus: "active",
            productId: "APXBTPRO",
            expiresDate: "2026-06-30T12:00:00.000Z",
            autoRenewStatus: 1
        )
    )

    private(set) var verifyCallCount = 0
    private(set) var lastJWS: String?
    private(set) var statusCallCount = 0

    nonisolated func verifyAppleTransaction(jws: String) async throws -> AppleIAPVerifyResponse {
        try await MainActor.run {
            verifyCallCount += 1
            lastJWS = jws
            switch verifyResult {
            case .success(let response): return response
            case .failure(let error): throw error
            }
        }
    }

    nonisolated func fetchAppleSubscriptionStatus() async throws -> AppleSubscriptionStatusResponse {
        try await MainActor.run {
            statusCallCount += 1
            switch statusResult {
            case .success(let response): return response
            case .failure(let error): throw error
            }
        }
    }
}

@MainActor
@Suite("SubscriptionStore", .serialized)
struct SubscriptionStoreTests {

    // The store's verify/status methods guard on the presence of an auth
    // token. Set one before each test and clean up after.
    private func withAuthToken<R>(_ body: () async throws -> R) async rethrows -> R {
        let token = "test-token".data(using: .utf8)!
        KeychainHelper.save(token, for: APIClient.accessTokenKey)
        defer { KeychainHelper.delete(for: APIClient.accessTokenKey) }
        return try await body()
    }

    // MARK: - displayState

    @Test("displayState is .activeRenews when active and willAutoRenew=true")
    func displayState_activeRenews() {
        let store = SubscriptionStore(apiService: MockAppleIAPService())
        store.subscriptionStatus = "active"
        store.willAutoRenew = true
        store.currentPlan = .pro
        let expires = Date(timeIntervalSince1970: 1_780_000_000)
        store.expiresDate = expires

        #expect(store.displayState == .activeRenews(expires))
    }

    @Test("displayState is .activeCancels when active but willAutoRenew=false")
    func displayState_activeCancels() {
        let store = SubscriptionStore(apiService: MockAppleIAPService())
        store.subscriptionStatus = "active"
        store.willAutoRenew = false
        store.currentPlan = .pro
        let expires = Date(timeIntervalSince1970: 1_780_000_000)
        store.expiresDate = expires

        #expect(store.displayState == .activeCancels(expires))
    }

    @Test("displayState is .expired when status is expired")
    func displayState_expired() {
        let store = SubscriptionStore(apiService: MockAppleIAPService())
        store.subscriptionStatus = "expired"
        store.currentPlan = .pro
        #expect(store.displayState == .expired)
    }

    @Test("displayState is .expired when status is revoked")
    func displayState_revoked() {
        let store = SubscriptionStore(apiService: MockAppleIAPService())
        store.subscriptionStatus = "revoked"
        store.currentPlan = .pro
        #expect(store.displayState == .expired)
    }

    @Test("displayState is .free when no Apple status and plan is free")
    func displayState_free() {
        let store = SubscriptionStore(apiService: MockAppleIAPService())
        store.subscriptionStatus = nil
        store.currentPlan = .free
        #expect(store.displayState == .free)
    }

    // MARK: - verifyWithBackend

    @Test("verifyWithBackend posts the JWS and applies the response on 200")
    func verify_success_appliesResponse() async {
        let service = MockAppleIAPService()
        let store = SubscriptionStore(apiService: service)

        let ok = await withAuthToken {
            await store.verifyWithBackend(jws: "header.payload.sig")
        }

        #expect(ok == true)
        #expect(service.verifyCallCount == 1)
        #expect(service.lastJWS == "header.payload.sig")
        #expect(store.currentPlan == .pro)
        #expect(store.subscriptionStatus == "active")
        #expect(store.activeProductID == "APXBTPRO")
    }

    @Test("verifyWithBackend returns false when the service throws")
    func verify_failure_returnsFalse() async {
        let service = MockAppleIAPService()
        service.verifyResult = .failure(
            APIError.httpError(statusCode: 500, message: "boom")
        )
        let store = SubscriptionStore(apiService: service)

        let ok = await withAuthToken {
            await store.verifyWithBackend(jws: "x.y.z")
        }

        #expect(ok == false)
        #expect(service.verifyCallCount == 1)
        // State must NOT flip on a server error — backend is the source of
        // truth and we have no confirmation yet.
        #expect(store.currentPlan == .free)
    }

    @Test("verifyWithBackend is a no-op when there is no auth token")
    func verify_skipsWhenUnauthenticated() async {
        KeychainHelper.delete(for: APIClient.accessTokenKey)

        let service = MockAppleIAPService()
        let store = SubscriptionStore(apiService: service)

        let ok = await store.verifyWithBackend(jws: "x.y.z")

        #expect(ok == false)
        #expect(service.verifyCallCount == 0)
    }

    // MARK: - refreshStatus debounce

    @Test("refreshStatus only hits the network once per 30s window")
    func refreshStatus_debounced() async {
        let service = MockAppleIAPService()
        let store = SubscriptionStore(apiService: service)

        await withAuthToken {
            await store.refreshStatus()
            await store.refreshStatus()
            await store.refreshStatus()
        }

        #expect(service.statusCallCount == 1)
    }

    @Test("refreshStatus(force: true) bypasses the 30s debounce")
    func refreshStatus_forceBypassesDebounce() async {
        let service = MockAppleIAPService()
        let store = SubscriptionStore(apiService: service)

        await withAuthToken {
            await store.refreshStatus()
            await store.refreshStatus(force: true)
            await store.refreshStatus(force: true)
        }

        #expect(service.statusCallCount == 3)
    }

    @Test("refreshStatus applies autoRenewStatus from the backend response")
    func refreshStatus_appliesAutoRenewStatus() async {
        let service = MockAppleIAPService()
        service.statusResult = .success(
            AppleSubscriptionStatusResponse(
                planKey: "pro",
                subscriptionStatus: "active",
                productId: "APXBTPRO",
                expiresDate: "2026-06-30T12:00:00.000Z",
                autoRenewStatus: 0
            )
        )
        let store = SubscriptionStore(apiService: service)

        await withAuthToken {
            await store.refreshStatus(force: true)
        }

        #expect(store.willAutoRenew == false)
        #expect(store.subscriptionStatus == "active")
    }

    @Test("refreshStatus clears state and suppresses error when backend says no subscription on file")
    func refreshStatus_noSubscriptionOnFile() async {
        let service = MockAppleIAPService()
        service.statusResult = .failure(
            APIError.httpError(statusCode: 400, message: "No subscription on file")
        )
        let store = SubscriptionStore(apiService: service)
        store.currentPlan = .pro
        store.subscriptionStatus = "active"

        await withAuthToken {
            await store.refreshStatus(force: true)
        }

        #expect(store.currentPlan == .free)
        #expect(store.subscriptionStatus == nil)
        #expect(store.statusRefreshError == nil)
    }

    @Test("refreshStatus surfaces an inline error on unexpected server failures")
    func refreshStatus_unexpectedError_surfacesError() async {
        let service = MockAppleIAPService()
        service.statusResult = .failure(
            APIError.httpError(statusCode: 500, message: "boom")
        )
        let store = SubscriptionStore(apiService: service)

        await withAuthToken {
            await store.refreshStatus(force: true)
        }

        #expect(store.statusRefreshError != nil)
    }

    @Test("refreshStatus is a no-op when there is no auth token")
    func refreshStatus_skipsWhenUnauthenticated() async {
        KeychainHelper.delete(for: APIClient.accessTokenKey)

        let service = MockAppleIAPService()
        let store = SubscriptionStore(apiService: service)

        await store.refreshStatus(force: true)

        #expect(service.statusCallCount == 0)
    }
}
