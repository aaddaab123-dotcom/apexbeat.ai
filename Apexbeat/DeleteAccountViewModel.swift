//
//  DeleteAccountViewModel.swift
//  Apexbeat
//

import Foundation

@Observable
@MainActor
final class DeleteAccountViewModel {
    enum Outcome: Equatable {
        case none
        case deleted
        case sessionExpired
    }

    var typedConfirmation: String = ""
    var confirmationToggleOn: Bool = false
    var isDeleting: Bool = false
    var errorMessage: String?
    var outcome: Outcome = .none

    private let accountService: AccountServicing
    private let onSessionCleared: @MainActor () -> Void

    init(
        accountService: AccountServicing,
        onSessionCleared: @escaping @MainActor () -> Void
    ) {
        self.accountService = accountService
        self.onSessionCleared = onSessionCleared
    }

    var canDelete: Bool {
        let typed = typedConfirmation
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased() == "DELETE"
        return (typed || confirmationToggleOn) && !isDeleting
    }

    func delete() async {
        guard canDelete else { return }
        isDeleting = true
        errorMessage = nil
        defer { isDeleting = false }

        do {
            try await accountService.deleteAccount()
            outcome = .deleted
            onSessionCleared()
        } catch APIError.sessionExpired {
            outcome = .sessionExpired
            onSessionCleared()
        } catch let APIError.httpError(_, message) {
            errorMessage = message.isEmpty
                ? Self.fallbackErrorMessage
                : message
        } catch {
            errorMessage = Self.fallbackErrorMessage
        }
    }

    /// Idempotent session-clear hook. `delete()` already clears the session
    /// the moment the server confirms deletion, so this is only kept as a
    /// safety net for any UI path that still calls it (e.g. the success
    /// alert's OK button if it manages to render before the view is torn
    /// down). `eraseLocalSession()` and `logout()` are both idempotent.
    func finalize() {
        guard outcome == .deleted || outcome == .sessionExpired else { return }
        onSessionCleared()
    }

    static let fallbackErrorMessage =
        "Couldn't delete your account. Please try again or contact support@apexbeat.ai."
}
