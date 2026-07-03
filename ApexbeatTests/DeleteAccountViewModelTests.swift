//
//  DeleteAccountViewModelTests.swift
//  ApexbeatTests
//

import Testing
@testable import Apexbeat

@MainActor
final class MockAccountService: AccountServicing {
    enum Mode {
        case success
        case sessionExpired
        case serverError(message: String)
        case unknownError
    }

    var mode: Mode = .success
    private(set) var callCount = 0

    func deleteAccount() async throws {
        callCount += 1
        switch mode {
        case .success:
            return
        case .sessionExpired:
            throw APIError.sessionExpired
        case .serverError(let message):
            throw APIError.httpError(statusCode: 500, message: message)
        case .unknownError:
            throw APIError.invalidResponse
        }
    }
}

@MainActor
private func makeViewModel(
    service: MockAccountService,
    sessionClearedHandler: @escaping @MainActor () -> Void = {}
) -> DeleteAccountViewModel {
    let viewModel = DeleteAccountViewModel(
        accountService: service,
        onSessionCleared: sessionClearedHandler
    )
    viewModel.confirmationToggleOn = true
    return viewModel
}

@MainActor
@Suite("DeleteAccountViewModel")
struct DeleteAccountViewModelTests {

    @Test("canDelete is false when neither toggle nor DELETE text is provided")
    func canDelete_falseWhenNoConfirmation() {
        let service = MockAccountService()
        let viewModel = DeleteAccountViewModel(
            accountService: service,
            onSessionCleared: {}
        )
        #expect(viewModel.canDelete == false)
    }

    @Test("canDelete accepts typed DELETE confirmation (case-insensitive)")
    func canDelete_acceptsTypedDelete() {
        let service = MockAccountService()
        let viewModel = DeleteAccountViewModel(
            accountService: service,
            onSessionCleared: {}
        )
        viewModel.typedConfirmation = "delete"
        #expect(viewModel.canDelete == true)
    }

    @Test("canDelete accepts toggle alone")
    func canDelete_acceptsToggle() {
        let service = MockAccountService()
        let viewModel = DeleteAccountViewModel(
            accountService: service,
            onSessionCleared: {}
        )
        viewModel.confirmationToggleOn = true
        #expect(viewModel.canDelete == true)
    }

    @Test("Successful delete clears the session immediately, with no need to tap an alert")
    func delete_success_clearsSessionAndNavigatesOut() async {
        let service = MockAccountService()
        service.mode = .success

        var sessionClearedCount = 0
        let viewModel = makeViewModel(service: service) {
            sessionClearedCount += 1
        }

        await viewModel.delete()

        #expect(service.callCount == 1)
        #expect(viewModel.outcome == .deleted)
        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.isDeleting == false)
        // Session is cleared the moment the backend confirms deletion so the
        // user can never be stranded if the success alert fails to render.
        #expect(sessionClearedCount == 1)

        // finalize() remains idempotent for any legacy callers (e.g. an
        // alert OK button that happened to render before tear-down).
        viewModel.finalize()
        #expect(sessionClearedCount == 2)
    }

    @Test("Server error keeps user on screen with the server message")
    func delete_serverError_keepsUserOnScreenWithMessage() async {
        let service = MockAccountService()
        service.mode = .serverError(message: "Failed to delete user")

        var sessionCleared = false
        let viewModel = makeViewModel(service: service) {
            sessionCleared = true
        }

        await viewModel.delete()

        #expect(viewModel.outcome == .none)
        #expect(viewModel.errorMessage == "Failed to delete user")
        #expect(viewModel.isDeleting == false)
        #expect(sessionCleared == false)
    }

    @Test("Unknown error surfaces the fallback support message")
    func delete_unknownError_surfacesFallback() async {
        let service = MockAccountService()
        service.mode = .unknownError

        let viewModel = makeViewModel(service: service)
        await viewModel.delete()

        #expect(viewModel.outcome == .none)
        #expect(viewModel.errorMessage == DeleteAccountViewModel.fallbackErrorMessage)
    }

    @Test("401 session expired forces re-auth via session clearing")
    func delete_sessionExpired_forcesReauth() async {
        let service = MockAccountService()
        service.mode = .sessionExpired

        var sessionClearedCount = 0
        let viewModel = makeViewModel(service: service) {
            sessionClearedCount += 1
        }

        await viewModel.delete()

        #expect(viewModel.outcome == .sessionExpired)
        #expect(viewModel.errorMessage == nil)
        #expect(sessionClearedCount == 1)

        viewModel.finalize()
        #expect(sessionClearedCount == 2)
    }

    @Test("delete() is a no-op when no confirmation has been provided")
    func delete_noOpWithoutConfirmation() async {
        let service = MockAccountService()
        let viewModel = DeleteAccountViewModel(
            accountService: service,
            onSessionCleared: {}
        )

        await viewModel.delete()

        #expect(service.callCount == 0)
        #expect(viewModel.outcome == .none)
    }
}
