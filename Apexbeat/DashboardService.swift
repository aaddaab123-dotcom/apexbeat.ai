//
//  DashboardService.swift
//  Apexbeat
//

import Foundation

// MARK: - API Response Models

struct DashboardUser: Decodable {
    let fullName: String
    let email: String
    let subscriptionPlan: String
    let studyMode: String?
}

struct DashboardActivityStats: Decodable {
    let mcqsAttempted: Int
    let flashcardsViewedCount: Int
    let audioPodcastsListened: Int
    let mindmapsViewed: Int
    let studyTimeMinutes: Int
    let currentStreak: Int
}

struct DashboardDailyUsage: Decodable {
    let date: String
    let flashcardsViewedCount: Int
    let audioPodcastsListened: Int
    let postsCreated: Int
    let commentsCreated: Int
    let aiAssistantPrompts: Int
}

private struct DashboardResponse: Decodable {
    let user: DashboardUser
    let activityStats: DashboardActivityStats
    let dailyUsage: DashboardDailyUsage
}

// MARK: - Dashboard Service

@Observable
@MainActor
class DashboardService {
    var dashboardUser: DashboardUser?
    var activityStats: DashboardActivityStats?
    var dailyUsage: DashboardDailyUsage?
    var isLoading = false
    var errorMessage: String?

    func reset() {
        dashboardUser = nil
        activityStats = nil
        dailyUsage = nil
        isLoading = false
        errorMessage = nil
    }

    var studyTimeHours: Int {
        (activityStats?.studyTimeMinutes ?? 0) / 60
    }

    var studyTimeRemainingMinutes: Int {
        (activityStats?.studyTimeMinutes ?? 0) % 60
    }

    var todayStats: [ActivityStat] {
        guard let stats = activityStats else { return [] }
        return [
            ActivityStat(value: "\(stats.mcqsAttempted)", label: "MCQs", icon: "checkmark.circle"),
            ActivityStat(value: "\(stats.flashcardsViewedCount)", label: "Flashcards", icon: "rectangle.on.rectangle"),
            ActivityStat(value: "\(stats.audioPodcastsListened)", label: "Podcasts", icon: "headphones"),
            ActivityStat(value: "\(stats.mindmapsViewed)", label: "Mindmaps", icon: "brain"),
        ]
    }

    func fetchDashboard(subscriptionStore: SubscriptionStore? = nil) async {
        isLoading = true
        defer { isLoading = false }

        do {
            let response: DashboardResponse = try await APIClient.request(
                "GET", path: "/api/user/dashboard?filterView=yearwise", authenticated: true
            )
            #if DEBUG
            print("[Dashboard] fetchDashboard OK — user=\(response.user.email), studyMode=\(response.user.studyMode ?? "nil")")
            #endif
            dashboardUser = response.user
            activityStats = response.activityStats
            dailyUsage = response.dailyUsage
            subscriptionStore?.applyBackendPlan(response.user.subscriptionPlan)
        } catch {
            #if DEBUG
            if case let APIError.httpError(statusCode, message) = error {
                print("[Dashboard] fetchDashboard HTTP \(statusCode): \(message)")
            } else {
                print("[Dashboard] fetchDashboard error: \(error)")
            }
            #endif
            errorMessage = error.localizedDescription
        }
    }
}
