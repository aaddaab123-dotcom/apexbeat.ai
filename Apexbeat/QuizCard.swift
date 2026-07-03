//
//  QuizCard.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 26/03/2026.
//

import SwiftUI

// MARK: - Quiz Model

struct Quiz: Identifiable, Hashable {
    let id: String
    var title: String
    var description: String
    var tags: [String]
    var questionCount: Int
    var durationMinutes: Int
    var difficulty: QuizDifficulty
    var bestScore: Double? // 0.0 to 1.0, nil if never attempted
    var isModular: Bool = false
}

extension Quiz {
    init(from lesson: Lesson) {
        let subject = lesson.subject.trimmingCharacters(in: .whitespaces)
        let tags = (subject.isEmpty || subject.caseInsensitiveCompare("General") == .orderedSame) ? [] : [subject]
        let description = lesson.description.isEmpty
            ? "Test your knowledge on \(lesson.title)."
            : lesson.description
        let duration = max(5, lesson.questionCount > 0 ? lesson.questionCount / 2 : lesson.durationMinutes)

        self.init(
            id: lesson.id,
            title: lesson.title,
            description: description,
            tags: tags,
            questionCount: lesson.questionCount,
            durationMinutes: duration,
            difficulty: .mixed,
            bestScore: lesson.progress > 0 ? lesson.progress : nil,
            isModular: lesson.isModular
        )
    }
}

enum QuizDifficulty: String, CaseIterable {
    case easy = "Easy"
    case mixed = "Mixed"
    case hard = "Hard"
}

// MARK: - Quiz Card

struct QuizCard: View {
    let quiz: Quiz
    var style: CardStyle = .compact

    enum CardStyle {
        case compact   // Horizontal scroll cards
        case expanded  // Full-width list cards
    }

    var body: some View {
        switch style {
        case .compact:
            compactLayout
        case .expanded:
            expandedLayout
        }
    }

    // MARK: - Compact Layout

    private var compactLayout: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Hero: mesh gradient with quiz stats overlay
            ZStack(alignment: .topTrailing) {
                meshHero

                scoreRing(size: 44)
                    .padding(12)

                VStack(alignment: .leading) {
                    Spacer()
                    HStack(spacing: 10) {
                        Label("\(quiz.durationMinutes) min", systemImage: "clock")
                        Label("\(quiz.questionCount) Qs", systemImage: "questionmark.circle")
                    }
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.85))
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 110)
            .clipShape(UnevenRoundedRectangle(
                topLeadingRadius: 16,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 16
            ))

            // Content
            VStack(alignment: .leading, spacing: 8) {
                Text(quiz.title)
                    .font(.headline)
                    .lineLimit(2)
                    .frame(minHeight: 44, alignment: .topLeading)

                Text(quiz.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                HStack(spacing: 6) {
                    ForEach(quiz.tags, id: \.self) { tag in
                        tagCapsule(tag)
                    }
                    difficultyBadge
                }
            }
            .padding(12)
        }
        .frame(width: 260)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Expanded Layout

    private var expandedLayout: some View {
        HStack(spacing: 14) {
            // Left: Mini mesh gradient with score
            ZStack {
                meshHero
                NoiseTexture(intensity: 0.06)

                scoreRing(size: 56)
            }
            .frame(width: 88, height: 88)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            // Right: Content
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(quiz.title)
                        .font(.headline)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }

                Text(quiz.description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                HStack(spacing: 12) {
                    Label("\(quiz.durationMinutes) min", systemImage: "clock")
                    Label("\(quiz.questionCount) Qs", systemImage: "questionmark.circle")
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                HStack(spacing: 6) {
                    ForEach(quiz.tags, id: \.self) { tag in
                        tagCapsule(tag)
                    }
                    difficultyBadge
                }
            }
        }
        .padding(14)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Mesh Hero

    private var meshHero: some View {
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

            decorativeShapes
            NoiseTexture(intensity: 0.06)
        }
    }

    private var decorativeShapes: some View {
        GeometryReader { geo in
            ZStack {
                Circle()
                    .stroke(.white.opacity(0.08), lineWidth: 1)
                    .frame(width: 120, height: 120)
                    .position(x: geo.size.width * 0.75, y: geo.size.height * 0.25)

                Circle()
                    .stroke(.white.opacity(0.05), lineWidth: 1.5)
                    .frame(width: 160, height: 160)
                    .position(x: geo.size.width * 0.4, y: geo.size.height * 0.7)

                Circle()
                    .stroke(.white.opacity(0.06), lineWidth: 1)
                    .frame(width: 70, height: 70)
                    .position(x: geo.size.width * 0.15, y: geo.size.height * 0.7)
            }
        }
    }

    // MARK: - Shared Components

    private func tagCapsule(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .foregroundStyle(Color(.label))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color(.secondarySystemFill))
            .clipShape(Capsule())
    }

    private var difficultyBadge: some View {
        Text(quiz.difficulty.rawValue)
            .font(.caption2.weight(.medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(difficultyColor)
            .clipShape(Capsule())
    }

    private var difficultyColor: Color {
        switch quiz.difficulty {
        case .easy: .green
        case .mixed: .orange
        case .hard: .red
        }
    }

    private func scoreRing(size: CGFloat) -> some View {
        ZStack {
            Circle()
                .stroke(.white.opacity(0.25), lineWidth: 4)

            if let score = quiz.bestScore {
                Circle()
                    .trim(from: 0, to: score)
                    .stroke(.white, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))

                Text("\(Int(score * 100))%")
                    .font(.caption2.bold())
                    .foregroundStyle(.white)
            } else {
                Text("New")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Sample Data

extension Quiz {
    static let samples: [Quiz] = [
        Quiz(
            id: "sample-liver",
            title: "Liver Quiz",
            description: "Test your knowledge on hepatic anatomy, histology, and pathology.",
            tags: ["Histology"],
            questionCount: 30,
            durationMinutes: 15,
            difficulty: .mixed,
            bestScore: 0.93
        ),
        Quiz(
            id: "sample-cardiac",
            title: "Cardiac Physiology",
            description: "Questions covering heart mechanics, conduction system, and hemodynamics.",
            tags: ["Cardiology"],
            questionCount: 25,
            durationMinutes: 12,
            difficulty: .hard,
            bestScore: nil
        ),
        Quiz(
            id: "sample-renal",
            title: "Renal Function",
            description: "Covers nephron structure, GFR, and electrolyte balance.",
            tags: ["Medicine"],
            questionCount: 20,
            durationMinutes: 10,
            difficulty: .easy,
            bestScore: 0.75
        ),
        Quiz(
            id: "sample-pulm",
            title: "Pulmonary Anatomy",
            description: "Respiratory tract structure, lung lobes, and pleural anatomy.",
            tags: ["Histology"],
            questionCount: 28,
            durationMinutes: 14,
            difficulty: .mixed,
            bestScore: 0.60
        ),
    ]
}

#Preview("Compact") {
    ScrollView(.horizontal) {
        HStack(spacing: 16) {
            ForEach(Quiz.samples) { quiz in
                QuizCard(quiz: quiz, style: .compact)
            }
        }
        .padding()
    }
}

#Preview("Expanded") {
    QuizCard(quiz: Quiz.samples[0], style: .expanded)
        .padding()
}
