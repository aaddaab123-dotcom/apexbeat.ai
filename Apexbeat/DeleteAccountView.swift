//
//  DeleteAccountView.swift
//  Apexbeat
//

import StoreKit
import SwiftUI

struct DeleteAccountView: View {
    @Environment(AuthManager.self) private var authManager
    @Environment(SubscriptionStore.self) private var subscriptionStore

    @State private var viewModel: DeleteAccountViewModel
    @State private var showFinalConfirmation = false
    @State private var showManageSubscriptions = false
    @State private var showSuccessAlert = false
    @State private var showSessionExpiredAlert = false
    @State private var mustCancelAppleSub = false

    init(accountService: AccountServicing, authManager: AuthManager) {
        _viewModel = State(initialValue: DeleteAccountViewModel(
            accountService: accountService,
            onSessionCleared: { [weak authManager] in
                authManager?.eraseLocalSession()
            }
        ))
    }

    private var canDelete: Bool {
        viewModel.canDelete && !mustCancelAppleSub
    }

    var body: some View {
        Form {
            warningSection

            if mustCancelAppleSub {
                cancelSubscriptionSection
            } else {
                subscriptionInfoSection
            }

            confirmationSection
            deleteButtonSection
        }
        .navigationTitle("Delete Account")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(viewModel.isDeleting)
        .interactiveDismissDisabled(viewModel.isDeleting)
        .scrollDisabled(viewModel.isDeleting)
        .manageSubscriptionsSheet(isPresented: $showManageSubscriptions)
        .task(id: showManageSubscriptions) {
            // Re-check entitlement on appear and whenever the StoreKit sheet
            // closes, so the Delete button unlocks the moment the user
            // actually cancels.
            if !showManageSubscriptions {
                mustCancelAppleSub = await subscriptionStore.hasRenewingAppleSubscription()
                await subscriptionStore.refreshStatus()
            }
        }
        .confirmationDialog(
            "Delete your ApexBeat account?",
            isPresented: $showFinalConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                Task { await runDelete() }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This permanently deletes your account and all associated data. This cannot be undone.")
        }
        .alert("Account deleted", isPresented: $showSuccessAlert) {
            Button("OK") { viewModel.finalize() }
        } message: {
            Text("Your account has been deleted.")
        }
        .alert("Session expired", isPresented: $showSessionExpiredAlert) {
            Button("OK") { viewModel.finalize() }
        } message: {
            Text("Your session has expired. Please sign in again and retry deleting your account.")
        }
        .alert(
            "Couldn't delete account",
            isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )
        ) {
            Button("OK") { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? DeleteAccountViewModel.fallbackErrorMessage)
        }
    }

    // MARK: - Sections

    private var warningSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                Label("This action is permanent", systemImage: "exclamationmark.triangle.fill")
                    .font(.headline)
                    .foregroundStyle(.red)

                Text("Deleting your ApexBeat account will permanently remove all of the following:")
                    .font(.subheadline)

                VStack(alignment: .leading, spacing: 6) {
                    bullet("Your profile and login history")
                    bullet("All posts, topics, annotations, and highlights")
                    bullet("Uploaded audio files")
                    bullet("Orders, payments, and App Store entitlements")
                    bullet("Refresh tokens and discount usage records")
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)

                Text("This cannot be undone.")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.red)
            }
            .padding(.vertical, 4)
        }
    }

    private var cancelSubscriptionSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 10) {
                Label("Cancel your subscription first", systemImage: "creditcard.trianglebadge.exclamationmark")
                    .font(.headline)
                    .foregroundStyle(.orange)

                Text("Apple does not allow apps to cancel subscriptions on your behalf. Please cancel your active subscription before deleting your account — otherwise you will continue to be billed even after your data is removed.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Button {
                    showManageSubscriptions = true
                } label: {
                    HStack {
                        Spacer()
                        Image(systemName: "creditcard")
                        Text("Cancel Subscription")
                            .fontWeight(.semibold)
                        Spacer()
                    }
                    .padding(.vertical, 12)
                    .foregroundStyle(.white)
                    .background(Color.orange, in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancel your Apple subscription")
                .padding(.top, 2)
            }
            .padding(.vertical, 4)
        }
        .listRowBackground(Color.orange.opacity(0.15))
    }

    private var subscriptionInfoSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                Text("No active subscription")
                    .font(.subheadline.weight(.semibold))
                Text("You have no active Apple subscription on this Apple ID, so you won't be billed after deletion.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("Review Apple Subscriptions") {
                    showManageSubscriptions = true
                }
                .font(.footnote)
                .padding(.top, 4)
            }
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder
    private var confirmationSection: some View {
        Section("Confirm deletion") {
            Toggle(isOn: $viewModel.confirmationToggleOn) {
                Text("I understand this is permanent and irreversible.")
                    .font(.subheadline)
            }
            .accessibilityLabel("Confirm I understand deletion is irreversible")

            VStack(alignment: .leading, spacing: 6) {
                Text("Or type DELETE to confirm:")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                TextField("DELETE", text: $viewModel.typedConfirmation)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .accessibilityLabel("Type the word DELETE to confirm")
            }

            if mustCancelAppleSub {
                Text("The Delete button will unlock once your subscription is cancelled.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    private var deleteButtonSection: some View {
        Section {
            Button {
                showFinalConfirmation = true
            } label: {
                HStack {
                    Spacer()
                    if viewModel.isDeleting {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(.white)
                        Text("Deleting…")
                            .fontWeight(.semibold)
                    } else {
                        Image(systemName: "trash.fill")
                        Text("Delete My Account")
                            .fontWeight(.semibold)
                    }
                    Spacer()
                }
                .padding(.vertical, 10)
                .foregroundStyle(.white)
            }
            .disabled(!canDelete)
            .listRowBackground(canDelete ? Color.red : Color.red.opacity(0.35))
            .listRowInsets(EdgeInsets())
            .accessibilityLabel("Delete my account")
            .accessibilityHint("Permanently deletes your ApexBeat account and all associated data")
        }
    }

    @ViewBuilder
    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
            Text(text)
        }
    }

    private func runDelete() async {
        await viewModel.delete()
        switch viewModel.outcome {
        case .deleted:
            showSuccessAlert = true
        case .sessionExpired:
            showSessionExpiredAlert = true
        case .none:
            break
        }
    }
}

#Preview {
    NavigationStack {
        DeleteAccountView(
            accountService: AccountService(),
            authManager: AuthManager()
        )
        .environment(AuthManager())
        .environment(SubscriptionStore())
    }
}
