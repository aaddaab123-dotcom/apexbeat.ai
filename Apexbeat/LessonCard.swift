//
//  LessonCard.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 25/03/2026.
//

import SwiftUI

// MARK: - Lesson Model

struct LessonFlashcard: Hashable {
    var front: String
    var back: String
}

struct Lesson: Identifiable, Hashable {
    let id: String
    var title: String
    var description: String
    var subject: String
    var durationMinutes: Int
    var questionCount: Int
    var flashcardCount: Int
    var hasMindmap: Bool
    var hasAudioPodcast: Bool
    var progress: Double // 0.0 to 1.0
    var content: String?
    var author: String?
    var chapter: String?
    var apiFlashcards: [LessonFlashcard] = []
    var mindMapMarkdown: String?
    /// `true` when this lesson was loaded from `/api/topics/modular/search`.
    /// Detail/quiz fetches must use `/api/topics/modular/{id}` for these IDs,
    /// since they live in the `modernconcepts_modular` collection and the
    /// regular `/api/topics/{id}` endpoint 404s for them.
    var isModular: Bool = false
}

// MARK: - Noise Texture

struct NoiseTexture: View {
    var grain: Int = 2
    var offset: Int = 0
    var intensity: Double = 0.08

    var body: some View {
        Canvas { context, size in
            for x in stride(from: 0, to: Int(size.width), by: grain) {
                for y in stride(from: 0, to: Int(size.height), by: grain) {
                    let hash = (((x &+ offset) &* 2654435761) ^ ((y &+ offset &* 7) &* 2246822519)) & 0xFF
                    let opacity = Double(hash) / 255.0 * intensity
                    context.fill(
                        Path(CGRect(x: CGFloat(x), y: CGFloat(y), width: CGFloat(grain), height: CGFloat(grain))),
                        with: .color(.white.opacity(opacity))
                    )
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Lesson Card (Reusable)

struct LessonCard: View {
    let lesson: Lesson
    var style: CardStyle = .compact
    @Environment(\.colorScheme) private var colorScheme

    enum CardStyle {
        case compact   // Horizontal scroll cards
        case expanded  // Full-width list cards
    }

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        Group {
            switch style {
            case .compact:
                compactLayout
            case .expanded:
                expandedLayout
            }
        }
    }

    // MARK: - Compact Layout (Horizontal scroll cards)

    private var compactLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Hero: mesh gradient visual
            ZStack(alignment: .bottomLeading) {
                // Mesh gradient background
                MeshGradient(width: 3, height: 3, points: [
                    .init(0, 0), .init(0.5, 0), .init(1, 0),
                    .init(0, 0.5), .init(0.5, 0.5), .init(1, 0.5),
                    .init(0, 1), .init(0.5, 1), .init(1, 1)
                ], colors: [
                    Color("SolidColor"),                Color("AccentColor").opacity(0.8), Color("AccentColor"),
                    Color("AccentColor").opacity(0.6),  Color("SolidColor"),               Color("AccentColor").opacity(0.7),
                    Color("AccentColor").opacity(0.9),  Color("SolidColor"),               Color("SecondaryColor").opacity(0.35)
                ])

                decorativeShapes
                NoiseTexture()

                // Stats overlay
                HStack(spacing: 16) {
                    compactStat(value: "\(lesson.questionCount)", label: "Questions")
                    compactStat(value: "\(lesson.flashcardCount)", label: "Cards")
                    Spacer()
                }
                .padding(12)
            }
            .frame(height: 100)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 16))

            // Content below
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    Text(lesson.title)
                        .font(.headline)
                        .lineLimit(2)
                        .frame(minHeight: 44, alignment: .topLeading)
                    Spacer()
                    if lesson.progress > 0 {
                        Text("\(Int(lesson.progress * 100))%")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color("AccentColor"))
                    }
                }

                // Metadata row
                HStack(spacing: 10) {
                    Label("\(lesson.durationMinutes) min", systemImage: "clock")
                    if !lesson.subject.isEmpty {
                        Text(lesson.subject)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                // Progress bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color(.systemGray5))
                            .frame(height: 4)
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color("AccentColor"), Color("SecondaryColor")],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: geo.size.width * lesson.progress, height: 4)
                    }
                }
                .frame(height: 4)
            }
            .padding(12)
        }
        .frame(width: 200)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func compactStat(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value)
                .font(.title3.bold())
                .foregroundStyle(.white)
            Text(label)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.white.opacity(0.65))
        }
    }

    // MARK: - Expanded Layout (Full-width list cards)

    private var expandedLayout: some View {
        HStack(spacing: 14) {
            // Left: Mini mesh gradient visual
            ZStack {
                MeshGradient(width: 3, height: 3, points: [
                    .init(0, 0), .init(0.5, 0), .init(1, 0),
                    .init(0, 0.5), .init(0.5, 0.5), .init(1, 0.5),
                    .init(0, 1), .init(0.5, 1), .init(1, 1)
                ], colors: [
                    Color("SolidColor"),                Color("AccentColor").opacity(0.8), Color("AccentColor"),
                    Color("AccentColor").opacity(0.6),  Color("SolidColor"),               Color("AccentColor").opacity(0.7),
                    Color("AccentColor").opacity(0.9),  Color("SolidColor"),               Color("SecondaryColor").opacity(0.35)
                ])
                NoiseTexture(intensity: 0.06)

                // Icon overlay
                VStack(spacing: 4) {
                    Text("\(lesson.questionCount)")
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                    Text("Q's")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(0.7))
                }
            }
            .frame(width: 72, height: 72)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            // Right: Content
            VStack(alignment: .leading, spacing: 6) {
                // Title + progress
                HStack(alignment: .firstTextBaseline) {
                    Text(lesson.title)
                        .font(.headline)
                    Spacer()
                    if lesson.progress > 0 {
                        Text("\(Int(lesson.progress * 100))%")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color("AccentColor"))
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }

                // Description
                Text(lesson.description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                // Metadata row
                HStack(spacing: 12) {
                    Label("\(lesson.durationMinutes) min", systemImage: "clock")
                    Label("\(lesson.flashcardCount) cards", systemImage: "rectangle.on.rectangle")
                    if lesson.hasAudioPodcast {
                        Image(systemName: "headphones")
                    }
                    if lesson.hasMindmap {
                        Image(systemName: "brain")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                // Progress bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color(.systemGray5))
                            .frame(height: 3)
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color("AccentColor"), Color("SecondaryColor")],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: geo.size.width * lesson.progress, height: 3)
                    }
                }
                .frame(height: 3)
            }
        }
        .padding(14)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Inner Stats Card

    private func statsCard(showFlashcards: Bool) -> some View {
        ZStack {
            // Mesh gradient background
            MeshGradient(width: 3, height: 3, points: [
                .init(0, 0), .init(0.5, 0), .init(1, 0),
                .init(0, 0.5), .init(0.5, 0.5), .init(1, 0.5),
                .init(0, 1), .init(0.5, 1), .init(1, 1)
            ], colors: [
                Color("SolidColor"),                Color("AccentColor").opacity(0.8), Color("AccentColor"),
                Color("AccentColor").opacity(0.6),  Color("SolidColor"),               Color("AccentColor").opacity(0.7),
                Color("AccentColor").opacity(0.9),  Color("SolidColor"),               Color("SecondaryColor").opacity(0.35)
            ])
            .clipShape(RoundedRectangle(cornerRadius: 14))

            // Decorative shapes
            decorativeShapes

            // Noise texture
            NoiseTexture()
                .clipShape(RoundedRectangle(cornerRadius: 14))

            // Glass border
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(.white.opacity(0.1), lineWidth: 0.5)

            // Stats content
            HStack {
                statItem(value: "\(lesson.durationMinutes)", label: "Minutes")
                Spacer()
                statItem(value: "\(lesson.questionCount)", label: "Questions")

                if showFlashcards {
                    Spacer()
                    statItem(value: "\(lesson.flashcardCount)", label: "Flashcards")
                }

                Spacer()

                // Arrow button
                Circle()
                    .fill(.white.opacity(0.15))
                    .frame(width: 30, height: 30)
                    .overlay(
                        Image(systemName: "arrow.up.right")
                            .font(.caption.bold())
                            .foregroundStyle(.white)
                    )
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 88)
    }

    private func statItem(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.65))
            Text(value)
                .font(.title2.bold())
                .foregroundStyle(.white)
        }
    }

    // MARK: - Decorative Shapes

    private var decorativeShapes: some View {
        GeometryReader { geo in
            ZStack {
                Circle()
                    .stroke(.white.opacity(0.08), lineWidth: 1)
                    .frame(width: 120, height: 120)
                    .position(x: geo.size.width * 0.7, y: geo.size.height * 0.3)

                Circle()
                    .stroke(.white.opacity(0.05), lineWidth: 1.5)
                    .frame(width: 160, height: 160)
                    .position(x: geo.size.width * 0.45, y: geo.size.height * 0.6)

                Circle()
                    .stroke(.white.opacity(0.06), lineWidth: 1)
                    .frame(width: 70, height: 70)
                    .position(x: geo.size.width * 0.15, y: geo.size.height * 0.7)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Shared Components

    private func tagCapsule(_ text: String, icon: String? = nil) -> some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
            }
            Text(text)
        }
        .font(.caption2.weight(.medium))
        .foregroundStyle(isDark ? Color.white.opacity(0.85) : Color(.label))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(isDark ? Color.white.opacity(0.12) : Color(.secondarySystemFill))
        .clipShape(Capsule())
    }

    private func progressRing(size: CGFloat) -> some View {
        ZStack {
            Circle()
                .stroke(isDark ? Color.white.opacity(0.15) : Color(.systemGray4), lineWidth: 3)

            Circle()
                .trim(from: 0, to: lesson.progress)
                .stroke(
                    LinearGradient(
                        colors: [Color("AccentColor"), Color("SecondaryColor")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            if lesson.progress > 0 {
                Text("\(Int(lesson.progress * 100))%")
                    .font(.system(size: size * 0.25, weight: .bold))
                    .foregroundStyle(isDark ? .white : Color(.label))
            } else {
                Text("0%")
                    .font(.system(size: size * 0.25, weight: .medium))
                    .foregroundStyle(isDark ? Color.white.opacity(0.5) : Color(.tertiaryLabel))
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Sample Data

extension Lesson {
    static let samples: [Lesson] = [
        Lesson(
            id: "preview-1",
            title: "Liver",
            description: "The liver is the largest internal organ, essential for digestive functions like bile...",
            subject: "Histology",
            durationMinutes: 15,
            questionCount: 30,
            flashcardCount: 30,
            hasMindmap: true,
            hasAudioPodcast: true,
            progress: 0.70
        ),
        Lesson(
            id: "preview-2",
            title: "Heart",
            description: "The heart is a muscular organ responsible for pumping blood throughout the body...",
            subject: "Cardiology",
            durationMinutes: 15,
            questionCount: 30,
            flashcardCount: 30,
            hasMindmap: false,
            hasAudioPodcast: false,
            progress: 0.0
        ),
        Lesson(
            id: "preview-3",
            title: "Kidneys",
            description: "The kidneys filter blood, remove waste products, and regulate fluid balance...",
            subject: "Medicine",
            durationMinutes: 20,
            questionCount: 25,
            flashcardCount: 20,
            hasMindmap: true,
            hasAudioPodcast: true,
            progress: 0.45
        ),
        Lesson(
            id: "preview-4",
            title: "Lungs",
            description: "The lungs are the primary organs of respiration, facilitating gas exchange...",
            subject: "Histology",
            durationMinutes: 18,
            questionCount: 28,
            flashcardCount: 22,
            hasMindmap: true,
            hasAudioPodcast: false,
            progress: 0.30
        )
    ]
}

#Preview("Compact") {
    ScrollView(.horizontal) {
        HStack(spacing: 16) {
            ForEach(Lesson.samples) { lesson in
                LessonCard(lesson: lesson, style: .compact)
            }
        }
        .padding()
    }
}

#Preview("Expanded") {
    LessonCard(lesson: Lesson.samples[0], style: .expanded)
        .padding()
}
