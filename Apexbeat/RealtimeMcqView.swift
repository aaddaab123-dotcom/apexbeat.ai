//
//  RealtimeMcqView.swift
//  Apexbeat
//
//  End-to-end "Realtime MCQs": generate AI MCQs on demand, answer them, and
//  submit the session for scoring + performance tracking.
//

import SwiftUI

/// Navigation route used to push the Realtime MCQ screen.
struct RealtimeMcqRoute: Hashable {
    var topicContext: String? = nil
}

private enum RealtimeMcqPhase {
    case setup
    case quiz
    case results
}

struct RealtimeMcqView: View {
    var topicContext: String? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(TopicService.self) private var topicService
    @State private var service = AIAssistantService()

    @State private var phase: RealtimeMcqPhase = .setup

    // Setup selections
    @State private var year = 1
    @State private var selectedModule: APIModule? = nil
    @State private var selectedSubjects: Set<String> = []
    @State private var mcqType = "MBBS"
    @State private var difficulty = "MEDIUM"
    @State private var questionCount = 10
    @State private var isLoadingModules = false
    @State private var didLoad = false

    // Quiz state
    @State private var questions: [RealtimeMcqQuestion] = []
    @State private var rawContent = ""
    @State private var currentIndex = 0
    @State private var selections: [Int?] = []
    @State private var confidences: [Int] = []
    @State private var selectedOption: Int? = nil
    @State private var confidenceValue: Double = 1
    @State private var elapsedSeconds = 0
    @State private var timer: Timer? = nil

    // Results
    @State private var results: AiMcqResults? = nil

    private let difficulties = ["EASY", "MEDIUM", "HARD"]
    private let mcqTypes = ["MBBS", "PLAB"]
    private let years = Array(1...5)

    var body: some View {
        Group {
            switch phase {
            case .setup: setupView
            case .quiz: quizView
            case .results: resultsView
            }
        }
        .navigationTitle("Realtime MCQs")
        .navigationBarTitleDisplayMode(.inline)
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
            if topicService.subjects.isEmpty {
                await topicService.fetchSubjects()
            }
            await loadModules()
        }
        .onDisappear { timer?.invalidate() }
    }

    // MARK: - Setup

    private var canGenerate: Bool {
        selectedModule != nil && !selectedSubjects.isEmpty && !service.isGenerating
    }

    private var setupView: some View {
        Form {
            Section {
                Picker("Year", selection: $year) {
                    ForEach(years, id: \.self) { Text("Year \($0)").tag($0) }
                }

                Picker("Module", selection: $selectedModule) {
                    Text(isLoadingModules ? "Loading…" : "Select a module")
                        .tag(APIModule?.none)
                    ForEach(topicService.modules) { module in
                        Text(module.name).tag(APIModule?.some(module))
                    }
                }
                .disabled(isLoadingModules || topicService.modules.isEmpty)
            } header: {
                Text("Year & Module")
            }

            Section("Subjects") {
                FlowLayout(spacing: 8) {
                    ForEach(topicService.subjects, id: \.self) { subject in
                        subjectChip(subject)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Format") {
                Picker("MCQ Type", selection: $mcqType) {
                    ForEach(mcqTypes, id: \.self) { Text($0).tag($0) }
                }
                Picker("Difficulty", selection: $difficulty) {
                    ForEach(difficulties, id: \.self) { Text($0.capitalized).tag($0) }
                }
                Stepper("\(questionCount) questions", value: $questionCount, in: 1...20)
            }

            Section {
                Button(action: start) {
                    HStack {
                        Spacer()
                        if service.isGenerating {
                            ProgressView()
                        } else {
                            Label("Generate & Start", systemImage: "bolt.fill")
                                .font(.headline)
                        }
                        Spacer()
                    }
                }
                .disabled(!canGenerate)
            } footer: {
                Text("Questions are generated in real time by the Apexbeat AI from your selected module and subjects.")
            }
        }
        .onChange(of: year) { _, _ in
            Task { await loadModules() }
        }
    }

    private func subjectChip(_ subject: String) -> some View {
        let isSelected = selectedSubjects.contains(subject)
        return Button {
            if isSelected { selectedSubjects.remove(subject) }
            else { selectedSubjects.insert(subject) }
        } label: {
            Text(subject)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(isSelected ? .white : .primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    isSelected
                        ? AnyShapeStyle(Color.accentColor)
                        : AnyShapeStyle(Color(.tertiarySystemFill))
                )
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func loadModules() async {
        isLoadingModules = true
        selectedModule = nil
        await topicService.fetchModules(year: year)
        isLoadingModules = false
    }

    // MARK: - Quiz

    private var currentQuestion: RealtimeMcqQuestion { questions[currentIndex] }
    private var isLastQuestion: Bool { currentIndex >= questions.count - 1 }

    private var formattedTime: String {
        String(format: "%02d:%02d", elapsedSeconds / 60, elapsedSeconds % 60)
    }

    private var quizView: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    progressHeader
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

    private var progressHeader: some View {
        HStack {
            Text("Question \(currentIndex + 1) of \(questions.count)")
                .font(.subheadline.weight(.semibold))
            Spacer()
            Label(formattedTime, systemImage: "clock")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private var questionCard: some View {
        Text(currentQuestion.question)
            .font(.title3.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .background(
                LinearGradient(
                    colors: [Color.accentColor, Color.accentColor.opacity(0.75)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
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
                Text("Semi-confident")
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

                HStack(spacing: 12) {
                    Button {
                        resetToSetup()
                    } label: {
                        Label("New Set", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        dismiss()
                    } label: {
                        Text("Done").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
        }
    }

    private var scoreCard: some View {
        let total = questions.count
        let accuracy = results?.accuracy ?? (total > 0 ? Double(correctCount) / Double(total) * 100 : 0)
        let score = results?.score
        return VStack(spacing: 8) {
            Text("\(correctCount)/\(total)")
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text(String(format: "%.0f%% accuracy", accuracy))
                .font(.headline)
                .foregroundStyle(.white.opacity(0.9))
            if let score {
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
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    private func reviewCard(index: Int, question: RealtimeMcqQuestion) -> some View {
        let chosen = selections[safe: index] ?? nil
        let isCorrect = chosen == question.correctIndex
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .foregroundStyle(isCorrect ? .green : .red)
                Text(question.question)
                    .font(.subheadline.weight(.semibold))
            }

            ForEach(Array(question.options.enumerated()), id: \.offset) { optIndex, option in
                let isAnswer = optIndex == question.correctIndex
                let isChosen = optIndex == chosen
                HStack(spacing: 8) {
                    Text(question.optionKeys[safe: optIndex] ?? "\(optIndex + 1)")
                        .font(.caption.bold())
                    Text(option)
                        .font(.caption)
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

    private func start() {
        guard let module = selectedModule, !selectedSubjects.isEmpty else { return }

        let subjects = selectedSubjects.sorted()
        let subjectList = subjects.joined(separator: ", ")
        let query = "Generate \(questionCount) \(difficulty.capitalized) \(mcqType) MCQs from \(module.name) module on \(subjectList)."

        var request = McqGenerationRequest()
        request.userQuery = query
        request.year = String(year)
        request.module = module.name
        request.subjects = subjects
        request.mcqType = mcqType
        request.mcqDifficulty = difficulty
        request.numMcqs = questionCount

        Task {
            guard let batch = await service.generateRealtimeMcqs(request) else { return }
            questions = batch.questions
            rawContent = batch.rawContent
            selections = []
            confidences = []
            currentIndex = 0
            selectedOption = nil
            confidenceValue = 1
            elapsedSeconds = 0
            startTimer()
            phase = .quiz

            // Persist the generated set (fire-and-forget) so it appears under saved MCQs.
            Task {
                await service.saveGeneratedMcq(
                    generatedContent: rawContent,
                    year: request.year,
                    module: request.module,
                    subjects: request.subjects,
                    mcqType: request.mcqType,
                    difficulty: difficulty,
                    userQuery: request.userQuery
                )
            }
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
        let total = questions.count
        let correct = correctCount
        let answered = selections.compactMap { $0 }.count
        let wrong = answered - correct
        let unanswered = total - answered
        let avgConfidence = confidences.isEmpty
            ? nil
            : Double(confidences.reduce(0, +)) / Double(confidences.count) / 2.0  // normalize 0…1

        let submission = AiMcqSubmission(
            prompt: selectedModule?.name ?? "",
            mcqType: mcqType,
            difficulty: difficulty,
            subjects: selectedSubjects.sorted(),
            totalQuestions: total,
            correctAnswers: correct,
            wrongAnswers: wrong,
            unansweredQuestions: unanswered,
            userDeclaredConfidence: avgConfidence
        )

        Task {
            results = await service.submitAiMcqResults(submission)
            phase = .results
        }
    }

    private func resetToSetup() {
        timer?.invalidate()
        questions = []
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

// MARK: - Flow Layout

/// A simple wrapping layout that flows subviews left-to-right, wrapping to a new
/// row when the current one runs out of horizontal space (used for subject chips).
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var rowWidth: CGFloat = 0
        var rowHeight: CGFloat = 0
        var totalHeight: CGFloat = 0
        var totalWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if rowWidth + size.width > maxWidth, rowWidth > 0 {
                totalHeight += rowHeight + spacing
                totalWidth = max(totalWidth, rowWidth - spacing)
                rowWidth = 0
                rowHeight = 0
            }
            rowWidth += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        totalHeight += rowHeight
        totalWidth = max(totalWidth, rowWidth - spacing)
        return CGSize(width: proposal.width ?? totalWidth, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

#Preview {
    NavigationStack {
        RealtimeMcqView()
    }
    .environment(TopicService())
}
