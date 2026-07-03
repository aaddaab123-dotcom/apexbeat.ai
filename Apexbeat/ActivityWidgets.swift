//
//  ActivityWidgets.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 28/03/2026.
//

import SwiftUI
import Charts

// MARK: - Data Models

struct TopicProgress: Identifiable {
    let id = UUID()
    let name: String
    let percentage: Double
    let questionsAttempted: Int
    let totalQuestions: Int
    let color: Color
    let isAttempted: Bool
}

struct ActivityStat: Identifiable {
    let id = UUID()
    let value: String
    let label: String
    let icon: String
}

struct QuizScoreSlice: Identifiable {
    let id = UUID()
    let category: String
    let count: Int
    let percentage: Double
    let color: Color
}

struct PerformancePoint: Identifiable {
    let id = UUID()
    let date: Date
    let value: Double
    let series: String
}

// MARK: - 1. Progress by Topics Card

struct ProgressByTopicsCard: View {
    var topics: [TopicProgress] = TopicProgress.sampleData
    var totalQuestions: Int = 30

    private var attemptedCount: Int { topics.filter(\.isAttempted).count }
    private var attemptedPercent: Double {
        topics.filter(\.isAttempted).reduce(0) { $0 + $1.percentage } / Double(max(topics.count, 1))
    }

    private var chartSlices: [(name: String, value: Double, color: Color)] {
        var slices: [(String, Double, Color)] = topics.filter(\.isAttempted).map { ($0.name, $0.percentage, $0.color) }
        let total = slices.reduce(0.0) { $0 + $1.1 }
        if total < 100 { slices.append(("Remaining", 100 - total, Color(.systemGray5))) }
        return slices
    }

    var body: some View {
        HStack(spacing: 16) {
            // Mini donut
            ZStack {
                Chart(chartSlices, id: \.0) { name, value, color in
                    SectorMark(angle: .value("V", value), innerRadius: .ratio(0.72), angularInset: 1)
                        .cornerRadius(2)
                        .foregroundStyle(color)
                }
                .chartLegend(.hidden)
                .frame(width: 56, height: 56)

                Text("\(totalQuestions)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Progress by Topics")
                    .font(.subheadline.weight(.semibold))
                Text("\(attemptedCount) of \(topics.count) topics attempted")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(16)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - 2. Today's Activity Card (Hero with mesh)

struct TodaysActivityCard: View {
    var totalTimeHours: Int = 3
    var totalTimeMinutes: Int = 45
    var stats: [ActivityStat] = ActivityStat.sampleData

    @State private var meshPhase: Float = 0
    @State private var noiseOffset: Int = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Today's Activity")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text("\(totalTimeHours)h \(totalTimeMinutes)m")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.7))
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.4))
            }

            // Stats row
            HStack(spacing: 0) {
                ForEach(Array(stats.enumerated()), id: \.element.id) { index, stat in
                    if index > 0 {
                        Divider()
                            .frame(height: 36)
                            .overlay(Color.white.opacity(0.15))
                    }
                    VStack(spacing: 3) {
                        Image(systemName: stat.icon)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.6))
                        Text(stat.value)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                        Text(stat.label)
                            .font(.system(size: 9))
                            .foregroundStyle(.white.opacity(0.55))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(16)
        .background {
            ZStack {
                MeshGradient(width: 3, height: 3,
                    points: activityWaveMeshPoints(phase: meshPhase),
                    colors: [
                        Color("SolidColor"),                Color("AccentColor").opacity(0.8), Color("AccentColor"),
                        Color("AccentColor").opacity(0.6),  Color("SolidColor"),               Color("AccentColor").opacity(0.7),
                        Color("AccentColor").opacity(0.9),  Color("SolidColor"),               Color("SecondaryColor").opacity(0.35)
                    ]
                )
                NoiseTexture(grain: 2, offset: noiseOffset, intensity: 0.06)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .task {
            while !Task.isCancelled {
                meshPhase += Float(1.0 / 30.0)
                noiseOffset = Int(meshPhase * 8)
                try? await Task.sleep(for: .seconds(1.0 / 30.0))
            }
        }
    }

    private func activityWaveMeshPoints(phase: Float) -> [SIMD2<Float>] {
        let t = phase
        return [
            .init(0, 0), .init(0.5 + 0.10 * sin(t * 3.0), 0), .init(1, 0),
            .init(0, 0.5 + 0.15 * sin(t * 2.5)), .init(0.5 + 0.15 * cos(t * 2.0), 0.5 + 0.15 * sin(t * 3.0)), .init(1, 0.5 + 0.12 * cos(t * 2.8)),
            .init(0, 1), .init(0.5 + 0.10 * cos(t * 2.2), 1), .init(1, 1)
        ]
    }
}

// MARK: - 3. Quiz Scores Card

struct QuizScoresCard: View {
    var slices: [QuizScoreSlice] = QuizScoreSlice.sampleData
    var confidencePercent: Int = 100

    var body: some View {
        HStack(spacing: 16) {
            // Mini donut
            ZStack {
                Chart(slices) { slice in
                    SectorMark(angle: .value("V", slice.percentage), innerRadius: .ratio(0.72), angularInset: 1)
                        .cornerRadius(2)
                        .foregroundStyle(slice.color)
                }
                .chartLegend(.hidden)
                .frame(width: 56, height: 56)

                Text("\(confidencePercent)")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Quiz Scores")
                    .font(.subheadline.weight(.semibold))
                HStack(spacing: 10) {
                    ForEach(slices) { slice in
                        HStack(spacing: 4) {
                            Circle().fill(slice.color).frame(width: 6, height: 6)
                            Text("\(Int(slice.percentage))%")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(16)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - 4. Performance Card

struct PerformanceCard: View {
    var data: [PerformancePoint] = PerformancePoint.sampleData

    private var avgAccuracy: Int {
        let acc = data.filter { $0.series == "Accuracy" }
        guard !acc.isEmpty else { return 0 }
        return Int(acc.reduce(0) { $0 + $1.value } / Double(acc.count))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Performance")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("\(avgAccuracy)% avg")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }

            // Sparkline
            Chart(data) { point in
                LineMark(x: .value("Date", point.date), y: .value("Value", point.value))
                    .foregroundStyle(by: .value("Series", point.series))
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 2))
            }
            .chartForegroundStyleScale([
                "Accuracy": Color("SecondaryColor"),
                "Confidence": Color("AccentColor")
            ])
            .chartLegend(.hidden)
            .chartYScale(domain: 0...100)
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: 60)

            // Inline legend
            HStack(spacing: 14) {
                HStack(spacing: 5) {
                    Circle().fill(Color("SecondaryColor")).frame(width: 6, height: 6)
                    Text("Accuracy").font(.caption2).foregroundStyle(.secondary)
                }
                HStack(spacing: 5) {
                    Circle().fill(Color("AccentColor")).frame(width: 6, height: 6)
                    Text("Confidence").font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Detail Views

struct TopicProgressDetailView: View {
    var topics: [TopicProgress] = TopicProgress.sampleData
    var totalQuestions: Int = 30

    private var chartSlices: [(name: String, value: Double, color: Color)] {
        var slices: [(String, Double, Color)] = topics.map { ($0.name, max($0.percentage, 0.5), $0.color) }
        let total = topics.reduce(0.0) { $0 + $1.percentage }
        if total < 100 { slices.append(("Remaining", 100 - total, Color(.systemGray5))) }
        return slices
    }

    var body: some View {
        List {
            // Chart section
            Section {
                ZStack {
                    Chart(chartSlices, id: \.0) { name, value, color in
                        SectorMark(angle: .value("V", value), innerRadius: .ratio(0.65), angularInset: 1.5)
                            .cornerRadius(4)
                            .foregroundStyle(color)
                    }
                    .chartLegend(.hidden)
                    .frame(height: 220)

                    VStack(spacing: 2) {
                        Text("\(totalQuestions)")
                            .font(.largeTitle.bold())
                        Text("Total Questions")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 16, leading: 0, bottom: 16, trailing: 0))
            }

            // Topics table
            Section("Topics Breakdown") {
                ForEach(topics) { topic in
                    HStack {
                        Circle().fill(topic.color).frame(width: 10, height: 10)
                        Text(topic.name)
                        Spacer()
                        Text("\(topic.questionsAttempted)/\(topic.totalQuestions)")
                            .foregroundStyle(.secondary)
                            .font(.subheadline)
                        Text("\(Int(topic.percentage))%")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 44, alignment: .trailing)
                    }
                }
            }

            // Summary
            Section("Summary") {
                LabeledContent("Total Topics", value: "\(topics.count)")
                LabeledContent("Attempted", value: "\(topics.filter(\.isAttempted).count)")
                LabeledContent("Completion", value: "\(Int(topics.reduce(0) { $0 + $1.percentage } / Double(topics.count)))%")
            }
        }
        .navigationTitle("Progress by Topics")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct TodaysActivityDetailView: View {
    @Environment(DashboardService.self) private var dashboardService

    @State private var meshPhase: Float = 0
    @State private var noiseOffset: Int = 0

    private var totalTimeHours: Int { dashboardService.studyTimeHours }
    private var totalTimeMinutes: Int { dashboardService.studyTimeRemainingMinutes }
    private var stats: [ActivityStat] {
        dashboardService.todayStats.isEmpty ? ActivityStat.sampleData : dashboardService.todayStats
    }

    var body: some View {
        List {
            // Hero section
            Section {
                ZStack {
                    MeshGradient(width: 3, height: 3,
                        points: waveMeshPoints(phase: meshPhase),
                        colors: [
                            Color("SolidColor"),                Color("AccentColor").opacity(0.8), Color("AccentColor"),
                            Color("AccentColor").opacity(0.6),  Color("SolidColor"),               Color("AccentColor").opacity(0.7),
                            Color("AccentColor").opacity(0.9),  Color("SolidColor"),               Color("SecondaryColor").opacity(0.35)
                        ]
                    )
                    NoiseTexture(grain: 2, offset: noiseOffset, intensity: 0.06)

                    VStack(spacing: 6) {
                        Text("\(totalTimeHours)h \(totalTimeMinutes)m")
                            .font(.system(size: 42, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Total Learning Time")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
                .frame(height: 160)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                .listRowBackground(Color.clear)
            }
            .task {
                while !Task.isCancelled {
                    meshPhase += Float(1.0 / 30.0)
                    noiseOffset = Int(meshPhase * 8)
                    try? await Task.sleep(for: .seconds(1.0 / 30.0))
                }
            }

            // Activity breakdown
            Section("Activity Breakdown") {
                ForEach(stats) { stat in
                    HStack {
                        Image(systemName: stat.icon)
                            .foregroundStyle(Color("AccentColor"))
                            .frame(width: 28)
                        Text(stat.label)
                        Spacer()
                        Text(stat.value)
                            .font(.body.weight(.semibold))
                    }
                }
            }

            if let daily = dashboardService.dailyUsage {
                Section("Today's Usage") {
                    LabeledContent("Flashcards Viewed", value: "\(daily.flashcardsViewedCount)")
                    LabeledContent("Podcasts Listened", value: "\(daily.audioPodcastsListened)")
                    LabeledContent("Posts Created", value: "\(daily.postsCreated)")
                    LabeledContent("AI Prompts", value: "\(daily.aiAssistantPrompts)")
                }
            }

            if let stats = dashboardService.activityStats {
                Section("Overall Stats") {
                    LabeledContent("Current Streak", value: "\(stats.currentStreak) days")
                    LabeledContent("Total Study Time", value: "\(stats.studyTimeMinutes) min")
                }
            }
        }
        .navigationTitle("Today's Activity")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func waveMeshPoints(phase: Float) -> [SIMD2<Float>] {
        let t = phase
        return [
            .init(0, 0), .init(0.5 + 0.10 * sin(t * 3.0), 0), .init(1, 0),
            .init(0, 0.5 + 0.15 * sin(t * 2.5)), .init(0.5 + 0.15 * cos(t * 2.0), 0.5 + 0.15 * sin(t * 3.0)), .init(1, 0.5 + 0.12 * cos(t * 2.8)),
            .init(0, 1), .init(0.5 + 0.10 * cos(t * 2.2), 1), .init(1, 1)
        ]
    }
}

struct QuizScoresDetailView: View {
    var slices: [QuizScoreSlice] = QuizScoreSlice.sampleData
    var confidencePercent: Int = 100
    var userConfidence: Int = 20
    var aiConfidence: Int = 10

    var body: some View {
        List {
            // Donut chart
            Section {
                ZStack {
                    Chart(slices) { slice in
                        SectorMark(angle: .value("V", slice.percentage), innerRadius: .ratio(0.65), angularInset: 1.5)
                            .cornerRadius(4)
                            .foregroundStyle(slice.color)
                    }
                    .chartLegend(.hidden)
                    .frame(height: 220)

                    VStack(spacing: 2) {
                        Text("\(confidencePercent)%")
                            .font(.largeTitle.bold())
                        Text("Confidence")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 16, leading: 0, bottom: 16, trailing: 0))
            }

            // Score breakdown
            Section("Score Breakdown") {
                ForEach(slices) { slice in
                    HStack {
                        Circle().fill(slice.color).frame(width: 10, height: 10)
                        Text(slice.category)
                        Spacer()
                        Text("\(slice.count) questions")
                            .foregroundStyle(.secondary)
                            .font(.subheadline)
                        Text("\(Int(slice.percentage))%")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 44, alignment: .trailing)
                    }
                }
            }

            // Confidence
            Section("Confidence Analysis") {
                HStack {
                    Label("Your Confidence", systemImage: "person.fill")
                    Spacer()
                    Text("\(userConfidence)%")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color("SecondaryColor"))
                }
                HStack {
                    Label("ApexAI Estimate", systemImage: "sparkles")
                    Spacer()
                    Text("\(aiConfidence)%")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color("AccentColor"))
                }
            }
        }
        .navigationTitle("Quiz Scores")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PerformanceDetailView: View {
    var data: [PerformancePoint] = PerformancePoint.sampleData

    private var avgAccuracy: Int {
        let acc = data.filter { $0.series == "Accuracy" }
        guard !acc.isEmpty else { return 0 }
        return Int(acc.reduce(0) { $0 + $1.value } / Double(acc.count))
    }

    private var avgConfidence: Int {
        let conf = data.filter { $0.series == "Confidence" }
        guard !conf.isEmpty else { return 0 }
        return Int(conf.reduce(0) { $0 + $1.value } / Double(conf.count))
    }

    var body: some View {
        List {
            // Full chart
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 14) {
                        HStack(spacing: 5) {
                            Circle().fill(Color("SecondaryColor")).frame(width: 7, height: 7)
                            Text("Accuracy").font(.caption).foregroundStyle(.secondary)
                        }
                        HStack(spacing: 5) {
                            Circle().fill(Color("AccentColor")).frame(width: 7, height: 7)
                            Text("Confidence").font(.caption).foregroundStyle(.secondary)
                        }
                    }

                    Chart(data) { point in
                        LineMark(x: .value("Date", point.date), y: .value("Value", point.value))
                            .foregroundStyle(by: .value("Series", point.series))
                            .interpolationMethod(.catmullRom)
                            .lineStyle(StrokeStyle(lineWidth: 2.5))

                        AreaMark(x: .value("Date", point.date), y: .value("Value", point.value))
                            .foregroundStyle(by: .value("Series", point.series))
                            .opacity(0.08)

                        PointMark(x: .value("Date", point.date), y: .value("Value", point.value))
                            .foregroundStyle(by: .value("Series", point.series))
                            .symbolSize(24)
                    }
                    .chartForegroundStyleScale([
                        "Accuracy": Color("SecondaryColor"),
                        "Confidence": Color("AccentColor")
                    ])
                    .chartLegend(.hidden)
                    .chartYScale(domain: 0...100)
                    .chartYAxis {
                        AxisMarks(values: [0, 25, 50, 75, 100]) { value in
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [4]))
                                .foregroundStyle(Color(.systemGray4))
                            AxisValueLabel {
                                if let v = value.as(Int.self) {
                                    Text("\(v)").font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .chartXAxis {
                        AxisMarks(values: .automatic(desiredCount: 5)) { value in
                            AxisValueLabel {
                                if let date = value.as(Date.self) {
                                    Text(date, format: .dateTime.day().month(.abbreviated))
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .frame(height: 220)
                }
                .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
            }

            // Averages
            Section("Averages") {
                HStack {
                    Label("Accuracy", systemImage: "target")
                    Spacer()
                    Text("\(avgAccuracy)%")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color("SecondaryColor"))
                }
                HStack {
                    Label("Confidence", systemImage: "brain.head.profile")
                    Spacer()
                    Text("\(avgConfidence)%")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color("AccentColor"))
                }
            }

            // Daily breakdown
            Section("Daily Breakdown") {
                let dates = Set(data.map { Calendar.current.startOfDay(for: $0.date) }).sorted()
                ForEach(dates, id: \.self) { date in
                    let dayData = data.filter { Calendar.current.isDate($0.date, inSameDayAs: date) }
                    let acc = dayData.first { $0.series == "Accuracy" }?.value ?? 0
                    let conf = dayData.first { $0.series == "Confidence" }?.value ?? 0
                    HStack {
                        Text(date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                            .font(.subheadline)
                        Spacer()
                        HStack(spacing: 16) {
                            Text("\(Int(acc))%")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Color("SecondaryColor"))
                                .frame(width: 40, alignment: .trailing)
                            Text("\(Int(conf))%")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Color("AccentColor"))
                                .frame(width: 40, alignment: .trailing)
                        }
                    }
                }
            }
        }
        .navigationTitle("Performance")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Sample Data

extension TopicProgress {
    static let sampleData: [TopicProgress] = [
        TopicProgress(name: "Anatomy", percentage: 100, questionsAttempted: 30, totalQuestions: 30, color: Color("SecondaryColor"), isAttempted: true),
        TopicProgress(name: "Eye", percentage: 0, questionsAttempted: 0, totalQuestions: 25, color: .yellow, isAttempted: false),
        TopicProgress(name: "Medical", percentage: 0, questionsAttempted: 0, totalQuestions: 20, color: .pink, isAttempted: false),
        TopicProgress(name: "Forensics", percentage: 0, questionsAttempted: 0, totalQuestions: 15, color: Color("SecondaryColor").opacity(0.5), isAttempted: false),
    ]
}

extension ActivityStat {
    static let sampleData: [ActivityStat] = [
        ActivityStat(value: "3", label: "Topics", icon: "book.fill"),
        ActivityStat(value: "5", label: "Flashcards", icon: "rectangle.on.rectangle"),
        ActivityStat(value: "2hr", label: "Podcast", icon: "headphones"),
        ActivityStat(value: "8", label: "MCQs", icon: "checkmark.circle"),
    ]
}

extension QuizScoreSlice {
    static let sampleData: [QuizScoreSlice] = [
        QuizScoreSlice(category: "Correct", count: 6, percentage: 20, color: Color("SecondaryColor")),
        QuizScoreSlice(category: "Incorrect", count: 6, percentage: 20, color: Color(.label)),
        QuizScoreSlice(category: "No Answer", count: 6, percentage: 20, color: Color("AccentColor")),
    ]
}

extension PerformancePoint {
    static let sampleData: [PerformancePoint] = {
        let calendar = Calendar.current
        let today = Date()
        let dates = (0..<7).map { calendar.date(byAdding: .day, value: -6 + $0, to: today)! }

        let accuracyValues: [Double] = [35, 55, 40, 80, 70, 65, 42]
        let confidenceValues: [Double] = [20, 30, 25, 60, 55, 50, 38]

        var points: [PerformancePoint] = []
        for (i, date) in dates.enumerated() {
            points.append(PerformancePoint(date: date, value: accuracyValues[i], series: "Accuracy"))
            points.append(PerformancePoint(date: date, value: confidenceValues[i], series: "Confidence"))
        }
        return points
    }()
}

// MARK: - Previews

#Preview("Dashboard Widgets") {
    NavigationStack {
        ScrollView {
            VStack(spacing: 12) {
                NavigationLink { TodaysActivityDetailView() } label: { TodaysActivityCard() }
                NavigationLink { TopicProgressDetailView() } label: { ProgressByTopicsCard() }
                NavigationLink { QuizScoresDetailView() } label: { QuizScoresCard() }
                NavigationLink { PerformanceDetailView() } label: { PerformanceCard() }
            }
            .buttonStyle(.plain)
            .padding()
        }
    }
}

#Preview("Topic Detail") {
    NavigationStack {
        TopicProgressDetailView()
    }
}

#Preview("Performance Detail") {
    NavigationStack {
        PerformanceDetailView()
    }
}
