//
//  ApexbeatApp.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 25/03/2026.
//

import SwiftUI

@main
struct ApexbeatApp: App {
    @State private var showSplash = true
    @State private var authManager = AuthManager()
    @State private var topicService = TopicService()
    @State private var dashboardService = DashboardService()
    @State private var subscriptionStore = SubscriptionStore()
    @State private var examPaperService = ExamPaperService()
    @State private var pendingTab: AppTab?
    @State private var pendingAuthRoute: AuthDeepLink?

    var body: some Scene {
        WindowGroup {
            ZStack {
                ContentView(pendingTab: $pendingTab, pendingAuthRoute: $pendingAuthRoute)
                    .environment(authManager)
                    .environment(topicService)
                    .environment(dashboardService)
                    .environment(subscriptionStore)
                    .environment(examPaperService)

                if showSplash {
                    SplashScreenView()
                        .transition(.opacity)
                }
            }
            .onOpenURL { url in
                handleIncomingURL(url)
            }
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                guard let url = activity.webpageURL else { return }
                handleIncomingURL(url)
            }
            .task {
                let manager = authManager
                let store = subscriptionStore
                APIClient.onSessionExpired = { @Sendable in
                    Task { @MainActor in
                        store.reset()
                        topicService.reset()
                        dashboardService.reset()
                        examPaperService.reset()
                        manager.logout()
                    }
                }
                async let _ = subscriptionStore.loadProducts()
                try? await Task.sleep(for: .seconds(2))
                withAnimation(.easeOut(duration: 0.4)) {
                    showSplash = false
                }
            }
        }
    }

    private func handleIncomingURL(_ url: URL) {
        if let tab = DeepLinkRouter.tab(for: url) {
            pendingTab = tab
            pendingAuthRoute = nil
            return
        }

        if let authRoute = DeepLinkRouter.authRoute(for: url) {
            pendingAuthRoute = authRoute
        }
    }
}
