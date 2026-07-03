//
//  TakeExamView.swift
//  Apexbeat
//
//  End-to-end "Take Exam": pick year → module → sample, load a full exam paper,
//  answer it, and submit the attempt for scoring.
//

import SwiftUI

/// Navigation route used to push the Take Exam screen.
struct TakeExamRoute: Hashable {}

private enum TakeExamPhase {
    case setup
    case exam
    case results
}

struct TakeExamView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var service = TakeExamService()

    @State private var phase: TakeExamPhase = .setup

    // Setup
    @State private var year = 1
    @State private var selectedModule: String? = nil
    @State private var didLoad = false

    // Exam
    @State private var paper: ExamPaperContent? = nil
    @State private var currentIndex = 0
    @State private var selections: [Int?] = []
    @State private var confidences: [Int] = []
    @State private var selectedOption: Int? = nil
    @State private var confidenceValue: Double = 1
    @State private var elapsedSeconds = 0
    @State private var timer: Timer? = nil
    @State private var showExitAlert = false

    // Results
    @State private var results: ExamResults? = nil

    private let years = Array(1...5)

    var body: some View {
        Group {
            switch phase {
            case .setup: setupView
            case .exam: examView
            case .results: resultsView
            }
        }
        .navigationTitle(navTitle)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(phase == .exam)
        .toolbar {
            if phase == .exam {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showExitAlert = true } label: {
                        Image(systemName: "xmark")
                    }
                }
            }
        }
        .alert("End Exam?", isPresented: $showExitAlert) {
            Button("Continue", role: .cancel) {}
            Button("End Exam", role: .destructive) { resetToSetup() }
        } message: {
            Text("Your progress will be lost.")
        }
        .alert("Error", isPresented: Binding(
            get: { service.errorMessage != nil },
            set: { if !$0 { service.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(service.errorMessage ?? "")
        }
        .task {
            guard !didLoad else { return }
            didLoad = true
            await service.fetchModules(year: year)
        }
        .onDisappear { timer?.invalidate() }
    }

    private var navTitle: String {
        if phase == .exam, let paper {
            return "\(paper.module): Sample \(paper.sample)"
        }
        return "Take Exam"
    }

    // MARK: - Setup

    private var setupView: some View {
        Form {
            Section("Select Year") {
                Picker("Year", selection: $year) {
                    ForEach(years, id: \.self) { Text("Year \($0)").tag($0) }
                }
                .onChange(of: year) { _, newYear in
                    selectedModule = nil
                    Task { await service.fetchModules(year: newYear) }
                }
            }

            Section("Select Module") {
                if service.isLoadingModules {
                    HStack { ProgressView(); Text("Loading modules…").foregroundStyle(.secondary) }
                } else if service.modules.isEmpty {
                    Text("No modules available for this year.")
                        .foregroundStyle(.secondary)
                } else {
                    Picker("Module", selection: $selectedModule) {
                        Text("Select a module").tag(String?.none)
                        ForEach(service.modules, id: \.self) { module in
                            Text(module).tag(String?.some(module))
                        }
                    }
                }
            }

            if let module = selectedModule {
                Section("Available Samples") {
                    ForEach(1...TakeExamService.sampleCount, id: \.self) { sample in
                        Button {
                            startExam(module: module, sample: sample)
                        } label: {
                            sampleRow(module: module, sample: sample)
                        }
                        .buttonStyle(.plain)
                        .disabled(service.isLoadingPaper)
                    }
                }
            }
        }
        .overlay {
            if service.isLoadingPaper {
                loadingOverlay
            }
        }
    }

    private func sampleRow(module: String, sample: Int) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "doc.text.fill")
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(
                    LinearGradient(
                        colors: [Color.accentColor, Color.accentColor.opacity(0.7)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 2) {
                Text(module)
                    .font(.body.weight(.semibold))
                    .lineLimit(1)
                Text("Year \(year) · Sample \(sample)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
        .padding(.vertical, 2)
    }

    private var loadingOverlay: some View {
        ZStack {
            Color.black.opacity(0.2).ignoresSafeArea()
            VStack(spacing: 12) {
                ProgressView()
                Text("Loading exam paper…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    // MARK: - Exam

    private var questions: [ExamQuestion] { paper?.questions ?? [] }
    private var currentQuestion: ExamQuestion { questions[currentIndex] }
    private var isLastQuestion: Bool { currentIndex >= questions.count - 1 }

    private var formattedTime: String {
        String(format: "%02d:%02d", elapsedSeconds / 60, elapsedSeconds % 60)
    }

    private var examView: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    questionCard
                    optionsList
                }
                .padding()
            }

            VStack(spacing: 12) {
                confidenceSlider
                Button(action: advance) {
                    HStack {
                        Text(isLastQuestion ? "Finish" : "Next")
                        Image(systemName: isLastQuestion ? "checkmark" : "arrow.right")
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedOption == nil || service.isSubmitting)
            }
            .padding()
            .background(.bar)
        }
    }

    private var header: some View {
        HStack {
            Text("Question \(currentIndex + 1) / \(questions.count)")
                .font(.subheadline.weight(.semibold))
            Spacer()
            Label(formattedTime, systemImage: "clock")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private var questionCard: some View {
        Text(currentQuestion.text)
            .font(.title3.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(
                LinearGradient(
                    colors: [Color.accentColor, Color.accentColor.opacity(0.75)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private var optionsList: some View {
        VStack(spacing: 10) {
            ForEach(Array(currentQuestion.options.enumerated()), id: \.offset) { index, option in
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { selectedOption = index }
                } label: {
                    HStack(spacing: 12) {
                        Text(currentQuestion.optionKeys[safe: index] ?? "\(index + 1)")
                            .font(.subheadline.bold())
                            .foregroundStyle(selectedOption == index ? .white : .primary)
                            .frame(width: 32, height: 32)
                            .background(selectedOption == index ? Color.accentColor : Color(.systemGray5))
                            .clipShape(Circle())

                        Text(option)
                            .font(.body)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)

                        Spacer(minLength: 0)

                        if selectedOption == index {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                    .padding()
                    .background(selectedOption == index ? Color.accentColor.opacity(0.1) : Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(selectedOption == index ? Color.accentColor : .clear, lineWidth: 2)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var confidenceSlider: some View {
        VStack(spacing: 4) {
            Slider(value: $confidenceValue, in: 0...2, step: 1)
                .tint(Color.accentColor)
            HStack {
                Text("Guess")
                Spacer()
                Text("Confident")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Results

    private var correctCount: Int {
        zip(selections, questions).filter { $0.0 == $0.1.correctIndex }.count
    }

    private var resultsView: some View {
        ScrollView {
            VStack(spacing: 20) {
                scoreCard

                VStack(alignment: .leading, spacing: 12) {
                    Text("Review")
                        .font(.title3.bold())
                        .frame(maxWidth: .infinity, alignment: .leading)

                    ForEach(Array(questions.enumerated()), id: \.offset) { index, question in
                        reviewCard(index: index, question: question)
                    }
                }

                Button {
                    dismiss()
                } label: {
                    Text("Done").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
    }

    private var scoreCard: some View {
        let total = questions.count
        let accuracy = results?.accuracy ?? (total > 0 ? Double(correctCount) / Double(total) * 100 : 0)
        return VStack(spacing: 8) {
            Text("\(correctCount)/\(total)")
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(String(format: "%.0f%% accuracy", accuracy))
                .font(.headline)
                .foregroundStyle(.white.opacity(0.9))
            if let score = results?.score {
                Text(String(format: "Score: %.0f", score))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.8))
            }
            Text("Time: \(formattedTime)")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(
            LinearGradient(
                colors: [Color.accentColor, Color.accentColor.opacity(0.75)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    private func reviewCard(index: Int, question: ExamQuestion) -> some View {
        let chosen = selections[safe: index] ?? nil
        let isCorrect = chosen == question.correctIndex
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(isCorrect ? .green : .red)
                Text(question.text)
                    .font(.subheadline.weight(.semibold))
            }

            ForEach(Array(question.options.enumerated()), id: \.offset) { optIndex, option in
                let isAnswer = optIndex == question.correctIndex
                let isChosen = optIndex == chosen
                HStack(spacing: 8) {
                    Text(question.optionKeys[safe: optIndex] ?? "\(optIndex + 1)")
                        .font(.caption.bold())
                    Text(option).font(.caption)
                    Spacer(minLength: 0)
                    if isAnswer {
                        Image(systemName: "checkmark").foregroundStyle(.green)
                    } else if isChosen {
                        Image(systemName: "xmark").foregroundStyle(.red)
                    }
                }
                .foregroundStyle(isAnswer ? Color.green : (isChosen ? Color.red : Color.secondary))
            }

            if !question.explanation.isEmpty {
                Text(question.explanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Logic

    private func startExam(module: String, sample: Int) {
        Task {
            guard let loaded = await service.fetchPaper(year: year, module: module, sample: sample) else { return }
            paper = loaded
            selections = []
            confidences = []
            currentIndex = 0
            selectedOption = nil
            confidenceValue = 1
            elapsedSeconds = 0
            results = nil
            startTimer()
            phase = .exam
        }
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            elapsedSeconds += 1
        }
    }

    private func advance() {
        selections.append(selectedOption)
        confidences.append(Int(confidenceValue))

        if !isLastQuestion {
            withAnimation {
                currentIndex += 1
                selectedOption = nil
                confidenceValue = 1
            }
        } else {
            timer?.invalidate()
            finish()
        }
    }

    private func finish() {
        guard let paper else { return }
        let answers: [ExamAnswer] = zip(selections, questions).map { selection, question in
            ExamAnswer(
                selectedIndex: selection,
                isCorrect: selection == question.correctIndex,
                confidence: nil
            )
        }
        // Attach normalized confidence per answer.
        let withConfidence = answers.enumerated().map { index, answer in
            ExamAnswer(
                selectedIndex: answer.selectedIndex,
                isCorrect: answer.isCorrect,
                confidence: confidences[safe: index].map { Double($0) / 2.0 }
            )
        }

        Task {
            results = await service.submit(
                year: paper.year,
                module: paper.module,
                sample: paper.sample,
                totalQuestions: paper.totalQuestions,
                timeSpent: Double(elapsedSeconds),
                answers: withConfidence
            )
            phase = .results
        }
    }

    private func resetToSetup() {
        timer?.invalidate()
        paper = nil
        results = nil
        phase = .setup
    }
}

// MARK: - Safe indexing

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

#Preview {
    NavigationStack {
        TakeExamView()
    }
}
