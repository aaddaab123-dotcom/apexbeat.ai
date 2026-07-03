//
//  CalendarView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 28/03/2026.
//

import SwiftUI

// MARK: - Models

private struct UpcomingTask: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let color: Color
    let icon: String
}

private struct EventItem: Identifiable {
    let id = UUID()
    let title: String
    let date: String
}

// MARK: - Calendar View

struct CalendarView: View {
    @State private var selectedDate = Date()

    private let upcomingTasks: [UpcomingTask] = [
        UpcomingTask(title: "Finish Quiz", subtitle: "In 15 mins", color: .green, icon: "checkmark.circle"),
        UpcomingTask(title: "Mock Test", subtitle: "Tomorrow at 5:30 PM", color: Color("AccentColor"), icon: "doc.text"),
        UpcomingTask(title: "Webinar", subtitle: "Saturday, Oct 20th", color: Color("AccentColor"), icon: "video"),
        UpcomingTask(title: "Study Group", subtitle: "Monday at 2:00 PM", color: .orange, icon: "person.3"),
    ]

    private let events: [EventItem] = [
        EventItem(title: "Anatomy Workshop", date: "Nov 5"),
        EventItem(title: "Clinical Skills Lab", date: "Nov 12"),
        EventItem(title: "Research Symposium", date: "Nov 18"),
    ]

    private let announcements: [EventItem] = [
        EventItem(title: "Exam Schedule Released", date: "Today"),
        EventItem(title: "New Study Materials", date: "Yesterday"),
        EventItem(title: "Campus Update", date: "Oct 15"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    calendarSection
                    upcomingSection
                    eventsSection
                    announcementsSection
                }
                .padding(.bottom, 40)
            }
            .navigationTitle("Calendar")
            .appToolbar()
        }
    }

    // MARK: - Calendar

    private var calendarSection: some View {
        DatePicker("Date", selection: $selectedDate, displayedComponents: .date)
            .datePickerStyle(.graphical)
            .tint(Color("AccentColor"))
            .padding(.horizontal)
    }

    // MARK: - Upcoming Tasks

    private var upcomingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Upcoming")
                    .font(.title2.bold())
                Spacer()
                Button {
                    // Create new task
                } label: {
                    Label("New Task", systemImage: "plus")
                        .font(.subheadline.weight(.medium))
                }
            }
            .padding(.horizontal)

            VStack(spacing: 0) {
                ForEach(Array(upcomingTasks.enumerated()), id: \.element.id) { index, task in
                    HStack(spacing: 14) {
                        Circle()
                            .fill(task.color)
                            .frame(width: 10, height: 10)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(task.title)
                                .font(.subheadline.weight(.semibold))
                            Text(task.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Image(systemName: task.icon)
                            .foregroundStyle(.secondary)
                            .font(.subheadline)
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 14)

                    if index < upcomingTasks.count - 1 {
                        Divider()
                            .padding(.leading, 38)
                    }
                }
            }
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal)
        }
    }

    // MARK: - Events

    private var eventsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Events")
                    .font(.title2.bold())
                Spacer()
                Button("See All") { }
                    .font(.subheadline)
            }
            .padding(.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(events) { event in
                        eventCard(title: event.title, subtitle: event.date, variant: 0)
                    }
                }
                .padding(.horizontal)
            }
        }
    }

    // MARK: - Announcements

    private var announcementsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Announcements")
                    .font(.title2.bold())
                Spacer()
                Button("See All") { }
                    .font(.subheadline)
            }
            .padding(.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(announcements) { event in
                        eventCard(title: event.title, subtitle: event.date, variant: 1)
                    }
                }
                .padding(.horizontal)
            }
        }
    }

    // MARK: - Event Card

    private func eventCard(title: String, subtitle: String, variant: Int) -> some View {
        ZStack(alignment: .bottomLeading) {
            // Mesh gradient background with slight variation per variant
            MeshGradient(width: 3, height: 3, points: [
                .init(0, 0), .init(0.5, 0), .init(1, 0),
                .init(0, 0.5), .init(0.5, 0.5), .init(1, 0.5),
                .init(0, 1), .init(0.5, 1), .init(1, 1)
            ], colors: variant == 0 ? [
                Color("SolidColor"),                Color("AccentColor").opacity(0.8), Color("AccentColor"),
                Color("AccentColor").opacity(0.6),  Color("SolidColor"),               Color("AccentColor").opacity(0.7),
                Color("AccentColor").opacity(0.9),  Color("SolidColor"),               Color("SecondaryColor").opacity(0.35)
            ] : [
                Color("AccentColor").opacity(0.9),  Color("SolidColor"),               Color("AccentColor").opacity(0.7),
                Color("SolidColor"),                Color("AccentColor").opacity(0.6), Color("SolidColor"),
                Color("AccentColor"),               Color("AccentColor").opacity(0.8), Color("SecondaryColor").opacity(0.4)
            ])

            // Decorative shapes
            GeometryReader { geo in
                ZStack {
                    Circle()
                        .stroke(.white.opacity(0.06), lineWidth: 1)
                        .frame(width: 100, height: 100)
                        .position(x: geo.size.width * 0.75, y: geo.size.height * 0.3)

                    Circle()
                        .stroke(.white.opacity(0.04), lineWidth: 1)
                        .frame(width: 60, height: 60)
                        .position(x: geo.size.width * 0.2, y: geo.size.height * 0.7)
                }
            }

            // Noise
            NoiseTexture(intensity: 0.06)

            // Content
            VStack(alignment: .leading, spacing: 4) {
                Spacer()
                Text(subtitle)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.6))
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
            }
            .padding(12)
        }
        .frame(width: 180, height: 140)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

#Preview {
    CalendarView()
}
