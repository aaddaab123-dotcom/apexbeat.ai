//
//  QuizQuestionView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 26/03/2026.
//

import SwiftUI

// MARK: - Quiz Question Model

struct QuizQuestion: Identifiable {
    let id = UUID()
    var text: String
    var options: [String]
    var correctIndex: Int
    var explanation: String
}

// MARK: - Confidence Level

enum ConfidenceLevel: Int, CaseIterable {
    case guess = 0
    case semiConfident = 1
    case confident = 2

    var label: String {
        switch self {
        case .guess: "Guess"
        case .semiConfident: "Semi-confident"
        case .confident: "Confident"
        }
    }
}

// MARK: - Quiz Exam Mode

enum QuizExamMode: String, CaseIterable {
    case regular = "Regular"
    case usmle = "USMLE"
}

// MARK: - Quiz Question View

struct QuizQuestionView: View {
    let quiz: Quiz
    let questions: [QuizQuestion]
    let examMode: QuizExamMode
    @Binding var navigationPath: NavigationPath

    @State private var currentIndex = 0
    @State private var selectedAnswer: Int? = nil
    @State private var answers: [Int?] = []
    @State private var confidences: [ConfidenceLevel] = []
    @State private var confidenceValue: Double = 1.0
    @State private var elapsedSeconds: Int = 0
    @State private var showResults = false
    @State private var showExitAlert = false
    @State private var timer: Timer? = nil

    @Environment(\.dismiss) private var dismiss

    private let selectionHaptic = UIImpactFeedbackGenerator(style: .light)
    private let nextHaptic = UIImpactFeedbackGenerator(style: .medium)
    private let completionHaptic = UINotificationFeedbackGenerator()

    private var currentQuestion: QuizQuestion {
        questions[currentIndex]
    }

    private var isLastQuestion: Bool {
        currentIndex >= questions.count - 1
    }

    private var formattedTime: String {
        let minutes = elapsedSeconds / 60
        let seconds = elapsedSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Scrollable question + answers area
            ScrollView {
                VStack(spacing: 16) {
                    questionCardSection
                    answersSection
                }
                .padding(.horizontal)
                .padding(.top, 8)
                .padding(.bottom, 16)
            }

            // Pinned bottom controls
            VStack(spacing: 12) {
                confidenceSection

                nextButton
            }
            .padding(.horizontal)
            .padding(.top, 12)
            .padding(.bottom, 8)
            .background(.bar)
        }
        .navigationTitle("Quiz: \(quiz.title)")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbarVisibility(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    showExitAlert = true
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.medium))
                }
            }
            ToolbarItem(placement: .principal) {
                Text("Question \(currentIndex + 1)/\(questions.count)")
                    .font(.headline)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Text(formattedTime)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .alert("End Quiz?", isPresented: $showExitAlert) {
            Button("Continue Quiz", role: .cancel) {}
            Button("End Quiz", role: .destructive) { dismiss() }
        } message: {
            Text("Your progress will be lost.")
        }
        .navigationDestination(isPresented: $showResults) {
            QuizResultsView(result: buildResult(), navigationPath: $navigationPath)
        }
        .onAppear {
            startTimer()
        }
        .onDisappear {
            timer?.invalidate()
        }
    }

    // MARK: - Question Card

    private var questionCardSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Question \(currentIndex + 1)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.7))

            Text(currentQuestion.text)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Color.accentColor, Color("SecondaryColor").opacity(0.9)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    // MARK: - Answer Options

    private var answersSection: some View {
        VStack(spacing: 10) {
            ForEach(Array(currentQuestion.options.enumerated()), id: \.offset) { index, option in
                Button {
                    selectionHaptic.impactOccurred()
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedAnswer = index
                    }
                } label: {
                    HStack(spacing: 12) {
                        Text(letterForIndex(index))
                            .font(.subheadline.bold())
                            .foregroundStyle(selectedAnswer == index ? .white : .primary)
                            .frame(width: 32, height: 32)
                            .background(selectedAnswer == index ? Color.accentColor : Color(.systemGray5))
                            .clipShape(Circle())

                        Text(option)
                            .font(.body)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)

                        Spacer()

                        if selectedAnswer == index {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                    .padding()
                    .background(selectedAnswer == index ? Color.accentColor.opacity(0.1) : Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(selectedAnswer == index ? Color.accentColor : .clear, lineWidth: 2)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Confidence Slider

    private var confidenceSection: some View {
        VStack(spacing: 4) {
            Slider(value: $confidenceValue, in: 0...2, step: 1)
                .tint(Color.accentColor)

            HStack {
                Text("Guess")
                Spacer()
                Text("Semi-confident")
                Spacer()
                Text("Confident")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Next Button

    private var nextButton: some View {
        Button {
            nextHaptic.impactOccurred()
            advanceToNext()
        } label: {
            HStack {
                Text(isLastQuestion ? "Finish" : "Next")
                    .font(.headline)
                Image(systemName: isLastQuestion ? "checkmark" : "arrow.right")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
        .buttonStyle(.glassProminent)
        .disabled(selectedAnswer == nil)
    }

    // MARK: - Logic

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            elapsedSeconds += 1
        }
    }

    private func advanceToNext() {
        answers.append(selectedAnswer)
        confidences.append(ConfidenceLevel(rawValue: Int(confidenceValue)) ?? .semiConfident)

        if currentIndex < questions.count - 1 {
            withAnimation {
                selectedAnswer = nil
                confidenceValue = 1.0
                currentIndex += 1
            }
        } else {
            timer?.invalidate()
            completionHaptic.notificationOccurred(.success)
            showResults = true
        }
    }

    private func buildResult() -> QuizResult {
        let finalAnswers = answers.count < questions.count
            ? answers + [selectedAnswer]
            : answers
        let finalConfidences = confidences.count < questions.count
            ? confidences + [ConfidenceLevel(rawValue: Int(confidenceValue)) ?? .semiConfident]
            : confidences

        let correct = zip(finalAnswers, questions).filter { answer, question in
            answer == question.correctIndex
        }.count

        return QuizResult(
            quiz: quiz,
            answers: finalAnswers,
            confidences: finalConfidences,
            correctCount: correct,
            totalQuestions: questions.count,
            timeTaken: TimeInterval(elapsedSeconds)
        )
    }

    private func letterForIndex(_ index: Int) -> String {
        ["A", "B", "C", "D"][index]
    }
}

// MARK: - Sample Data

extension QuizQuestion {
    static let samples: [QuizQuestion] = [
        QuizQuestion(
            text: "Which of the following best describes the primary characteristic of the blood supplied to the liver via the hepatic portal vein?",
            options: [
                "Oxygenated blood from the lungs",
                "Nutrient-rich, deoxygenated blood from the GI tract",
                "Filtered blood from the kidneys",
                "Oxygenated blood from the hepatic artery"
            ],
            correctIndex: 1,
            explanation: "The hepatic portal vein carries nutrient-rich, deoxygenated blood from the gastrointestinal tract to the liver for processing."
        ),
        QuizQuestion(
            text: "Which lobe of the liver is the largest?",
            options: [
                "Caudate lobe",
                "Quadrate lobe",
                "Left lobe",
                "Right lobe"
            ],
            correctIndex: 3,
            explanation: "The right lobe is the largest of the four anatomical lobes of the liver."
        ),
        QuizQuestion(
            text: "What is the functional unit of the liver?",
            options: [
                "Nephron",
                "Hepatic lobule",
                "Alveolus",
                "Islet of Langerhans"
            ],
            correctIndex: 1,
            explanation: "The hepatic lobule is the structural and functional unit of the liver."
        ),
        QuizQuestion(
            text: "Which cells are responsible for producing bile in the liver?",
            options: [
                "Kupffer cells",
                "Hepatic stellate cells",
                "Hepatocytes",
                "Endothelial cells"
            ],
            correctIndex: 2,
            explanation: "Hepatocytes are the primary cells of the liver and are responsible for bile production."
        ),
        QuizQuestion(
            text: "Which ligament is a remnant of the umbilical vein?",
            options: [
                "Falciform ligament",
                "Ligamentum teres",
                "Coronary ligament",
                "Triangular ligament"
            ],
            correctIndex: 1,
            explanation: "The ligamentum teres (round ligament) is the remnant of the obliterated umbilical vein."
        ),
        QuizQuestion(
            text: "What is the most common cause of cirrhosis worldwide?",
            options: [
                "Hepatitis A",
                "Alcohol abuse",
                "Autoimmune hepatitis",
                "Wilson's disease"
            ],
            correctIndex: 1,
            explanation: "Chronic alcohol abuse is one of the leading causes of cirrhosis globally."
        ),
    ]
}

#Preview {
    NavigationStack {
        QuizQuestionView(
            quiz: Quiz.samples[0],
            questions: QuizQuestion.samples,
            examMode: .regular,
            navigationPath: .constant(NavigationPath())
        )
    }
}
