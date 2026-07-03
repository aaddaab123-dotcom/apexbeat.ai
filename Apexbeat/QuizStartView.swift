//
//  QuizStartView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 26/03/2026.
//

import SwiftUI

struct QuizStartView: View {
    let quiz: Quiz
    @Binding var navigationPath: NavigationPath
    @Environment(TopicService.self) private var topicService
    @State private var examMode: QuizExamMode = .regular
    @State private var loadedQuestions: [QuizQuestion] = []
    @State private var isLoadingQuestions = false
    @State private var loadError: String?
    @State private var showQuiz = false

    private let buttonHaptic = UIImpactFeedbackGenerator(style: .medium)

    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                scoreRingSection
                quizInfoSection
                Divider()
                statsSection
                Divider()
                examModeSection
                disclaimerSection
                takeQuizButton

                if let loadError {
                    Text(loadError)
                        .font(.subheadline)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 40)
        }
        .navigationTitle("Quiz: \(quiz.title)")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showQuiz) {
            QuizQuestionView(
                quiz: quiz,
                questions: loadedQuestions,
                examMode: examMode,
                navigationPath: $navigationPath
            )
        }
    }

    // MARK: - Score Ring

    private var scoreRingSection: some View {
        ZStack {
            Circle()
                .stroke(Color(.systemGray4), lineWidth: 10)

            if let score = quiz.bestScore {
                Circle()
                    .trim(from: 0, to: score)
                    .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }

            VStack(spacing: 4) {
                Text("\(quiz.questionCount)")
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                Text("Questions")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 180, height: 180)
        .padding(.top, 8)
    }

    // MARK: - Quiz Info

    private var quizInfoSection: some View {
        VStack(spacing: 8) {
            Text(quiz.title)
                .font(.title.bold())

            Text(quiz.description)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    // MARK: - Stats Section

    private var statsSection: some View {
        HStack(spacing: 16) {
            statBadge(icon: "clock", value: "\(quiz.durationMinutes) mins", label: "Duration")
            statBadge(icon: "chart.bar", value: quiz.difficulty.rawValue, label: "Difficulty")
            statBadge(
                icon: "trophy",
                value: quiz.bestScore.map { "\(Int($0 * 100))%" } ?? "—",
                label: "Best Score"
            )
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

    // MARK: - Exam Mode

    private var examModeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Exam Mode")
                .font(.headline)

            Picker("Exam Mode", selection: $examMode) {
                ForEach(QuizExamMode.allCases, id: \.self) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    // MARK: - Disclaimer

    private var disclaimerSection: some View {
        Text("This quiz is timed and tracks your confidence for each question. Questions are for educational purposes only.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }

    // MARK: - Take Quiz Button

    private var takeQuizButton: some View {
        Button {
            buttonHaptic.impactOccurred()
            Task { await loadAndStart() }
        } label: {
            HStack {
                if isLoadingQuestions {
                    ProgressView()
                        .tint(.white)
                    Text("Loading...")
                        .font(.headline)
                } else {
                    Text("Take Quiz")
                        .font(.headline)
                    Image(systemName: "arrow.right")
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
        .buttonStyle(.glassProminent)
        .disabled(isLoadingQuestions)
    }

    // MARK: - Loading

    private func loadAndStart() async {
        loadError = nil
        isLoadingQuestions = true
        let fetched = await topicService.fetchQuizQuestions(id: quiz.id, isModular: quiz.isModular)
        isLoadingQuestions = false

        guard !fetched.isEmpty else {
            loadError = "No questions are available for this quiz yet."
            return
        }

        loadedQuestions = fetched
        showQuiz = true
    }
}

#Preview {
    NavigationStack {
        QuizStartView(quiz: Quiz.samples[0], navigationPath: .constant(NavigationPath()))
    }
    .environment(TopicService())
}
