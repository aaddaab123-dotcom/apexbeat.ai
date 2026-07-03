//
//  DashboardView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 25/03/2026.
//

import SwiftUI

enum DashboardSection: String, CaseIterable {
    case activity = "Your Activity"
    case calendar = "Calendar & Events"
}

struct DashboardView: View {
    @Environment(AuthManager.self) private var authManager
    @Environment(TopicService.self) private var topicService
    @Environment(DashboardService.self) private var dashboardService
    @Environment(SubscriptionStore.self) private var subscriptionStore
    @State private var selectedSection: DashboardSection = .activity

    private var userName: String {
        if let name = dashboardService.dashboardUser?.fullName.components(separatedBy: " ").first {
            return name
        }
        return authManager.currentUser?.fullName.components(separatedBy: " ").first ?? "Doc"
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 0..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        default: return "Good evening"
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Subtitle
                    Text("Your overview for today")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)

                    // Upgrade banner (hidden when user is subscribed)
                    UpgradeBanner()

                    // Recent Topics (above tabs)
                    recentTopicsSection

                    // Section picker
                    Picker("Section", selection: $selectedSection) {
                        ForEach(DashboardSection.allCases, id: \.self) { section in
                            Text(section.rawValue).tag(section)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)

                    // Section content
                    switch selectedSection {
                    case .activity:
                        activitySection
                    case .calendar:
                        calendarSection
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 40)
            }
            .navigationTitle("\(greeting), \(userName)!")
            .appToolbar()
            .task {
                if dashboardService.activityStats == nil {
                    await dashboardService.fetchDashboard(subscriptionStore: subscriptionStore)
                } else if let plan = dashboardService.dashboardUser?.subscriptionPlan {
                    subscriptionStore.applyBackendPlan(plan)
                }
            }
        }
    }

    // MARK: - Recent Topics

    private var recentTopicsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Recent Topics")
                    .font(.title3.bold())
                Spacer()
                NavigationLink {
                    StudyView()
                } label: {
                    Text("See All")
                        .font(.subheadline)
                }
            }
            .padding(.horizontal)

            if topicService.recentTopics.isEmpty && topicService.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(topicService.recentTopics) { lesson in
                            NavigationLink {
                                LessonDetailView(lesson: lesson)
                            } label: {
                                LessonCard(lesson: lesson, style: .compact)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
        .task {
            if topicService.recentTopics.isEmpty {
                await topicService.fetchRecentTopics()
            }
        }
    }

    private var activitySection: some View {
        VStack(spacing: 16) {
            // Widget cards
            VStack(spacing: 12) {
                NavigationLink { TodaysActivityDetailView() } label: {
                    TodaysActivityCard(
                        totalTimeHours: dashboardService.studyTimeHours,
                        totalTimeMinutes: dashboardService.studyTimeRemainingMinutes,
                        stats: dashboardService.todayStats.isEmpty ? ActivityStat.sampleData : dashboardService.todayStats
                    )
                }
                NavigationLink { TopicProgressDetailView() } label: {
                    ProgressByTopicsCard()
                }
                NavigationLink { QuizScoresDetailView() } label: {
                    QuizScoresCard()
                }
                NavigationLink { PerformanceDetailView() } label: {
                    PerformanceCard()
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal)
        }
    }

    // MARK: - Calendar Section

    @State private var selectedDate = Date()

    private var calendarSection: some View {
        VStack(alignment: .leading, spacing: 20) {
            // Compact calendar
            DatePicker("Date", selection: $selectedDate, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .tint(Color("AccentColor"))
                .padding(.horizontal)

            // Upcoming tasks
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Upcoming")
                        .font(.title3.bold())
                    Spacer()
                    NavigationLink {
                        CalendarView()
                    } label: {
                        Text("View All")
                            .font(.subheadline)
                    }
                }
                .padding(.horizontal)

                VStack(spacing: 0) {
                    dashboardTask(title: "Finish Quiz", subtitle: "In 15 mins", color: .green, icon: "checkmark.circle")
                    Divider().padding(.leading, 38)
                    dashboardTask(title: "Mock Test", subtitle: "Tomorrow at 5:30 PM", color: Color("AccentColor"), icon: "doc.text")
                    Divider().padding(.leading, 38)
                    dashboardTask(title: "Webinar", subtitle: "Saturday, Oct 20th", color: Color("AccentColor"), icon: "video")
                }
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .padding(.horizontal)
            }
        }
    }

    private func dashboardTask(title: String, subtitle: String, color: Color, icon: String) -> some View {
        HStack(spacing: 14) {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: icon)
                .foregroundStyle(.secondary)
                .font(.subheadline)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
    }
}

#Preview {
    DashboardView()
        .environment(AuthManager())
        .environment(TopicService())
        .environment(DashboardService())
}
