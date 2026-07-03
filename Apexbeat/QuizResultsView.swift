//
//  QuizResultsView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 26/03/2026.
//

import SwiftUI

// MARK: - Quiz Result Model

struct QuizResult {
    let quiz: Quiz
    let answers: [Int?]
    let confidences: [ConfidenceLevel]
    let correctCount: Int
    let totalQuestions: Int
    let timeTaken: TimeInterval

    var scorePercentage: Double {
        guard totalQuestions > 0 else { return 0 }
        return Double(correctCount) / Double(totalQuestions)
    }

    var formattedTime: String {
        let minutes = Int(timeTaken) / 60
        let seconds = Int(timeTaken) % 60
        if minutes > 0 {
            return "\(minutes) min \(seconds) sec"
        }
        return "\(seconds) sec"
    }

    var averageConfidence: String {
        guard !confidences.isEmpty else { return "—" }
        let avg = Double(confidences.map(\.rawValue).reduce(0, +)) / Double(confidences.count)
        if avg >= 1.5 { return "Confident" }
        if avg >= 0.5 { return "Semi-confident" }
        return "Guess"
    }
}

// MARK: - Quiz Results View

struct QuizResultsView: View {
    let result: QuizResult
    @Binding var navigationPath: NavigationPath

    private let celebrationHaptic = UINotificationFeedbackGenerator()

    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                Spacer(minLength: 20)

                scoreSection

                statsSection

                actionsSection
            }
            .padding()
            .padding(.bottom, 40)
        }
        .navigationTitle("Quiz: \(result.quiz.title)")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbarVisibility(.hidden, for: .tabBar)
        .onAppear {
            celebrationHaptic.notificationOccurred(.success)
        }
    }

    // MARK: - Score Section

    private var scoreSection: some View {
        VStack(spacing: 16) {
            // Large score ring
            ZStack {
                Circle()
                    .stroke(Color(.systemGray5), lineWidth: 10)

                Circle()
                    .trim(from: 0, to: result.scorePercentage)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.8), value: result.scorePercentage)

                VStack(spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("\(result.correctCount)")
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                        Text("/\(result.totalQuestions)")
                            .font(.title2.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    Text("Correct")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 180, height: 180)

            // Message
            Text(congratulationsMessage)
                .font(.title2.bold())

            Text(subtitleMessage)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Stats Section

    private var statsSection: some View {
        HStack(spacing: 16) {
            statBadge(icon: "clock", value: result.formattedTime, label: "Time")
            statBadge(icon: "percent", value: "\(Int(result.scorePercentage * 100))%", label: "Accuracy")
            statBadge(icon: "brain.head.profile", value: result.averageConfidence, label: "Confidence")
        }
    }

    private func statBadge(icon: String, value: String, label: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.accentColor)

            Text(value)
                .font(.headline)

            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Actions Section

    private var actionsSection: some View {
        VStack(spacing: 12) {
            Button {
                // View report — placeholder for future
            } label: {
                HStack {
                    Image(systemName: "doc.text")
                    Text("View Report")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
            }
            .buttonStyle(.glass)

            Button {
                navigationPath.removeLast(navigationPath.count)
            } label: {
                HStack {
                    Text("Continue")
                        .font(.headline)
                    Image(systemName: "arrow.right")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
            }
            .buttonStyle(.glassProminent)
        }
    }

    // MARK: - Helpers

    private var congratulationsMessage: String {
        if result.scorePercentage >= 0.9 { return "Excellent!" }
        if result.scorePercentage >= 0.7 { return "Well Done!" }
        if result.scorePercentage >= 0.5 { return "Good Effort!" }
        return "Keep Practising!"
    }

    private var subtitleMessage: String {
        if result.scorePercentage >= 0.9 {
            return "Outstanding performance! You've mastered this topic."
        }
        if result.scorePercentage >= 0.7 {
            return "Great job! A few more areas to review and you'll ace it."
        }
        if result.scorePercentage >= 0.5 {
            return "You're on the right track. Keep reviewing the material."
        }
        return "Don't give up! Review the topic and try again."
    }
}

#Preview {
    NavigationStack {
        QuizResultsView(
            result: QuizResult(
                quiz: Quiz.samples[0],
                answers: [1, 0, 2, 1, 3],
                confidences: [.confident, .semiConfident, .guess, .confident, .semiConfident],
                correctCount: 28,
                totalQuestions: 30,
                timeTaken: 423
            ),
            navigationPath: .constant(NavigationPath())
        )
    }
}
