//
//  ProfileView.swift
//  Apexbeat
//

import StoreKit
import SwiftUI

struct ProfileView: View {
    @Environment(AuthManager.self) private var authManager
    @Environment(DashboardService.self) private var dashboardService
    @Environment(SubscriptionStore.self) private var subscriptionStore
    @State private var showPaywall = false
    @State private var showManageSubscriptions = false

    private var planLabel: String {
        if subscriptionStore.effectivePlan != .free {
            return subscriptionStore.effectivePlan.displayName
        }
        return (dashboardService.dashboardUser?.subscriptionPlan ?? "Free").capitalized
    }

    private var activeProduct: Product? {
        guard let id = subscriptionStore.activeProductID else { return nil }
        return subscriptionStore.products[id]
    }

    private var priceLabel: String? {
        guard let product = activeProduct else { return nil }
        if let period = product.subscription?.subscriptionPeriod {
            return "\(product.displayPrice) / \(periodLabel(for: period))"
        }
        return product.displayPrice
    }

    private func periodLabel(for period: Product.SubscriptionPeriod) -> String {
        let unit: String
        switch period.unit {
        case .day:   unit = "day"
        case .week:  unit = "week"
        case .month: unit = "month"
        case .year:  unit = "year"
        @unknown default: unit = "period"
        }
        if period.value == 1 { return unit }
        return "\(period.value) \(unit)s"
    }

    private func formatted(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    /// Title + value for the renewal/expiry row, derived from the display
    /// state so cancelled-but-still-active subscriptions read "Cancels on"
    /// instead of the misleading "Renews on".
    private var renewalRow: (title: String, value: String, footnote: String?)? {
        switch subscriptionStore.displayState {
        case .activeRenews(let date):
            guard let date else { return nil }
            return ("Renews", formatted(date), nil)
        case .activeCancels(let date):
            guard let date else { return nil }
            return ("Cancels", formatted(date), "Reverts to the Free plan on this date.")
        case .expired:
            if let date = subscriptionStore.expiresDate {
                return ("Expired", formatted(date), nil)
            }
            return ("Status", "Expired", nil)
        case .free:
            return nil
        }
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 16) {
                    Image(systemName: "person.circle.fill")
                        .font(.system(size: 60))
                        .foregroundStyle(Color("AccentColor"))

                    VStack(alignment: .leading, spacing: 4) {
                        Text(dashboardService.dashboardUser?.fullName ?? authManager.currentUser?.fullName ?? "User")
                            .font(.title2.bold())
                        Text(dashboardService.dashboardUser?.email ?? authManager.currentUser?.officialEmail ?? "")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 8)
            }

            if !subscriptionStore.hasActiveSubscription {
                Section {
                    Button {
                        showPaywall = true
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "sparkles")
                                .font(.title2)
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(
                                    LinearGradient(
                                        colors: [Color("AccentColor"), Color("AccentColor").opacity(0.7)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    in: RoundedRectangle(cornerRadius: 12)
                                )
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Upgrade to Pro")
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text("Unlimited access to every feature")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }

            Section("Account") {
                LabeledContent("Plan", value: planLabel)
                if subscriptionStore.currentPlan != .free {
                    if let priceLabel {
                        LabeledContent("Price", value: priceLabel)
                    }
                    if let row = renewalRow {
                        VStack(alignment: .leading, spacing: 4) {
                            LabeledContent(row.title, value: row.value)
                            if let footnote = row.footnote {
                                Text(footnote)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Button("Manage Subscription") {
                        showManageSubscriptions = true
                    }
                }
                LabeledContent("Study Mode", value: (dashboardService.dashboardUser?.studyMode ?? "—").capitalized)
                Button("Restore Purchases") {
                    Task { await subscriptionStore.restorePurchases() }
                }
                if let error = subscriptionStore.statusRefreshError {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }

            if let stats = dashboardService.activityStats {
                Section("Stats") {
                    LabeledContent("MCQs Attempted", value: "\(stats.mcqsAttempted)")
                    LabeledContent("Flashcards Viewed", value: "\(stats.flashcardsViewedCount)")
                    LabeledContent("Podcasts Listened", value: "\(stats.audioPodcastsListened)")
                    LabeledContent("Study Time", value: "\(stats.studyTimeMinutes) min")
                    LabeledContent("Current Streak", value: "\(stats.currentStreak) days")
                }
            }

            Section {
                Button("Log Out", role: .destructive) {
                    authManager.logout()
                }

                NavigationLink {
                    DeleteAccountView(
                        accountService: AccountService(),
                        authManager: authManager
                    )
                } label: {
                    Label {
                        Text("Delete Account")
                            .foregroundStyle(.red)
                    } icon: {
                        Image(systemName: "trash")
                            .foregroundStyle(.red)
                    }
                }
                .accessibilityLabel("Delete account")
                .accessibilityHint("Permanently deletes your account and all associated data")
            }
        }
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await subscriptionStore.refreshStatus(force: true)
            await dashboardService.fetchDashboard(subscriptionStore: subscriptionStore)
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView()
        }
        .manageSubscriptionsSheet(isPresented: $showManageSubscriptions)
        .onChange(of: showManageSubscriptions) { _, isShown in
            // When the sheet dismisses, reconcile any new transactions
            // (refund / revoke / auto-renew toggle) and refresh server state.
            guard isShown == false else { return }
            Task {
                await subscriptionStore.reconcileCurrentEntitlements()
                await subscriptionStore.refreshStatus(force: true)
            }
        }
        .task {
            if subscriptionStore.products.isEmpty {
                await subscriptionStore.loadProducts()
            }
            if dashboardService.dashboardUser == nil {
                await dashboardService.fetchDashboard(subscriptionStore: subscriptionStore)
            } else {
                subscriptionStore.applyBackendPlan(dashboardService.dashboardUser?.subscriptionPlan)
            }
        }
    }
}

#Preview {
    NavigationStack {
        ProfileView()
            .environment(AuthManager())
            .environment(DashboardService())
            .environment(SubscriptionStore())
    }
}
