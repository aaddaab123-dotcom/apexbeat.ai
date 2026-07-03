//
//  ContentView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 25/03/2026.
//

import SwiftUI

struct ContentView: View {
    @Binding var pendingTab: AppTab?
    @Binding var pendingAuthRoute: AuthDeepLink?

    @Environment(AuthManager.self) private var authManager
    @Environment(TopicService.self) private var topicService
    @Environment(DashboardService.self) private var dashboardService
    @Environment(ExamPaperService.self) private var examPaperService
    @Environment(SubscriptionStore.self) private var subscriptionStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var authNavigationPath = NavigationPath()

    var body: some View {
        Group {
            if authManager.isAuthenticated {
                MainTabView(pendingTab: $pendingTab)
            } else {
                NavigationStack(path: $authNavigationPath) {
                    LoginView()
                        .navigationDestination(for: AuthDeepLink.self) { route in
                            switch route {
                            case .register:
                                RegisterView()
                            case .forgotPassword:
                                ForgotPasswordView()
                            }
                        }
                }
            }
        }
        .onChange(of: pendingAuthRoute) { _, route in
            guard !authManager.isAuthenticated, let route else { return }
            authNavigationPath.append(route)
            pendingAuthRoute = nil
        }
        .task(id: authManager.isAuthenticated) {
            if authManager.isAuthenticated {
                // Pull server-confirmed entitlement state. We deliberately do
                // NOT auto-post Transaction.currentEntitlements here — those
                // are tied to the device's Apple ID, not the app account, and
                // would attach a previous user's purchases to the new sign-in.
                // The user can tap "Restore Purchases" if they want to bind
                // device-local entitlements to their account.
                await subscriptionStore.refreshStatus(force: true)
                await dashboardService.fetchDashboard(subscriptionStore: subscriptionStore)
            } else {
                clearUserSession()
            }
        }
        .onChange(of: authManager.currentUser?.id) { _, newID in
            subscriptionStore.currentAppAccountToken = newID.map {
                SubscriptionStore.appAccountToken(forUserID: $0)
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active, authManager.isAuthenticated else { return }
            Task { await subscriptionStore.refreshStatus() }
        }
    }

    private func clearUserSession() {
        subscriptionStore.reset()
        topicService.reset()
        dashboardService.reset()
        examPaperService.reset()
    }
}

#Preview {
    ContentView(pendingTab: .constant(nil), pendingAuthRoute: .constant(nil))
        .environment(AuthManager())
        .environment(TopicService())
        .environment(DashboardService())
        .environment(ExamPaperService())
        .environment(SubscriptionStore())
}
