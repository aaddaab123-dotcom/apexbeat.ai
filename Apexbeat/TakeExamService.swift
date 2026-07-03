//
//  TakeExamService.swift
//  Apexbeat
//
//  Drives the "Take Exam" flow: list modules for a year, fetch a full exam
//  paper by sample, and submit the attempt for scoring.
//

import Foundation

// MARK: - Models

/// A single answerable exam question.
struct ExamQuestion: Identifiable {
    let id = UUID()
    let text: String
    let optionKeys: [String]   // e.g. ["A", "B", "C", "D"]
    let options: [String]      // parallel to optionKeys
    let correctIndex: Int
    let explanation: String
}

/// A fully-loaded exam paper ready to be taken.
struct ExamPaperContent {
    let year: Int
    let module: String
    let sample: Int
    let questions: [ExamQuestion]

    var totalQuestions: Int { questions.count }
}

/// Server-computed results returned from /take-exam/submit.
struct ExamResults: Decodable {
    let score: Double?
    let accuracy: Double?
    let attemptedAccuracy: Double?
    let correctPercentage: Double?
    let incorrectPercentage: Double?
    let unansweredPercentage: Double?
    let correctAnswers: Int?
    let wrongAnswers: Int?
    let unansweredQuestions: Int?
    let totalQuestions: Int?
    let timeSpent: Double?
}

// MARK: - Wire models

private struct TakeExamModulesResponse: Decodable {
    let modules: [String]
}

private struct TakeExamPaperResponse: Decodable {
    let exam: AIJSONValue
}

private struct ExamAnswerDTO: Encodable {
    let selectedAnswer: Int?
    let isCorrect: Bool
    let userDeclaredConfidence: Double?
    let systemAnalyzedConfidence: Double?
}

private struct SubmitExamRequest: Encodable {
    let year: Int
    let moduleName: String
    let sampleNumber: Int
    let totalQuestions: Int
    let timeSpent: Double
    let questionsAnswered: [ExamAnswerDTO]
}

private struct SubmitExamResponse: Decodable {
    let results: ExamResults
}

/// A single graded answer to submit.
struct ExamAnswer {
    let selectedIndex: Int?
    let isCorrect: Bool
    let confidence: Double?   // 0…1
}

// MARK: - Service

@Observable
@MainActor
class TakeExamService {
    var modules: [String] = []
    var isLoadingModules = false
    var isLoadingPaper = false
    var isSubmitting = false
    var errorMessage: String?

    /// The number of samples surfaced per module (matches the web experience).
    static let sampleCount = 5

    func fetchModules(year: Int) async {
        isLoadingModules = true
        modules = []
        defer { isLoadingModules = false }
        do {
            let response: TakeExamModulesResponse = try await APIClient.request(
                "GET", path: "/api/take-exam/modules?year=\(year)", authenticated: true
            )
            modules = response.modules
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Fetches and parses a single exam paper. Returns nil (with `errorMessage`) on failure.
    func fetchPaper(year: Int, module: String, sample: Int) async -> ExamPaperContent? {
        isLoadingPaper = true
        errorMessage = nil
        defer { isLoadingPaper = false }

        let encodedModule = module.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? module
        do {
            let response: TakeExamPaperResponse = try await APIClient.request(
                "GET",
                path: "/api/take-exam/paper?year=\(year)&module=\(encodedModule)&sample_number=\(sample)",
                authenticated: true
            )
            let questions = ExamQuestionParser.parse(response.exam)
            guard !questions.isEmpty else {
                errorMessage = "This exam paper couldn't be read. Please try another sample."
                return nil
            }
            return ExamPaperContent(year: year, module: module, sample: sample, questions: questions)
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    /// Submits an exam attempt and returns computed metrics.
    @discardableResult
    func submit(
        year: Int,
        module: String,
        sample: Int,
        totalQuestions: Int,
        timeSpent: Double,
        answers: [ExamAnswer]
    ) async -> ExamResults? {
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        let payload = SubmitExamRequest(
            year: year,
            moduleName: module,
            sampleNumber: sample,
            totalQuestions: totalQuestions,
            timeSpent: timeSpent,
            questionsAnswered: answers.map {
                ExamAnswerDTO(
                    selectedAnswer: $0.selectedIndex,
                    isCorrect: $0.isCorrect,
                    userDeclaredConfidence: $0.confidence,
                    systemAnalyzedConfidence: nil
                )
            }
        )

        do {
            let body = try JSONEncoder().encode(payload)
            let response: SubmitExamResponse = try await APIClient.request(
                "POST", path: "/api/take-exam/submit", body: body, authenticated: true
            )
            return response.results
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }
}

// MARK: - Question Parser

/// Parses the exam paper. `exam_questions` is an array of subject groups
/// (`{ subject, mcqs: [...] }`); each MCQ has `questionText`, an `options` array
/// of `{ text, isCorrect, label }`, and (redundantly) a 0-based `correctAnswer`.
/// Tolerant of a few alternate field names / flat shapes as a safety net.
enum ExamQuestionParser {
    static func parse(_ exam: AIJSONValue) -> [ExamQuestion] {
        let groups = exam["exam_questions"]?.arrayValue
            ?? exam["questions"]?.arrayValue
            ?? exam["mcqs"]?.arrayValue
            ?? []

        var result: [ExamQuestion] = []
        for group in groups {
            if let mcqs = group["mcqs"]?.arrayValue {
                // Subject group: flatten its nested MCQs.
                result.append(contentsOf: mcqs.compactMap(mapQuestion))
            } else if let question = mapQuestion(group) {
                // Already a flat question.
                result.append(question)
            }
        }
        return result
    }

    private static func mapQuestion(_ item: AIJSONValue) -> ExamQuestion? {
        guard let obj = item.objectValue else { return nil }

        let text = firstString(obj, [
            "questionText", "question", "question_text", "text", "stem", "statement",
        ]) ?? ""
        guard !text.isEmpty else { return nil }

        var keys: [String] = []
        var options: [String] = []
        var correctFromFlag: Int? = nil

        if let container = obj["options"] ?? obj["choices"] ?? obj["answers"] {
            if let array = container.arrayValue {
                for (index, value) in array.enumerated() {
                    guard let text = optionText(value) else { continue }
                    keys.append(value["label"]?.stringValue ?? letter(index))
                    options.append(text)
                    if value["isCorrect"]?.boolValue == true { correctFromFlag = options.count - 1 }
                }
            } else if let dict = container.objectValue {
                for key in dict.keys.sorted() {
                    guard let text = optionText(dict[key]) else { continue }
                    keys.append(key)
                    options.append(text)
                    if dict[key]?["isCorrect"]?.boolValue == true { correctFromFlag = options.count - 1 }
                }
            }
        }

        // Fallback: flat keys like option_a / a / A.
        if options.isEmpty {
            for index in 0..<8 {
                if let value = firstString(obj, flatOptionKeys(index)) {
                    keys.append(letter(index))
                    options.append(value)
                } else {
                    break
                }
            }
        }

        guard options.count >= 2 else { return nil }

        // Prefer the option flagged isCorrect; otherwise fall back to correctAnswer/label.
        let correctIndex = correctFromFlag ?? resolveCorrectIndex(
            firstString(obj, ["correctAnswer", "correct_answer", "correctOption", "correct_option", "answer", "correct"]),
            keys: keys,
            options: options
        )

        let explanation = firstString(obj, [
            "explanation", "rationale", "reason", "answer_explanation",
        ]) ?? ""

        return ExamQuestion(
            text: text,
            optionKeys: keys,
            options: options,
            correctIndex: correctIndex,
            explanation: explanation
        )
    }

    /// An option value may be a plain string or an object like { text, isCorrect, label }.
    private static func optionText(_ value: AIJSONValue?) -> String? {
        guard let value else { return nil }
        if let s = value.stringValue, !s.isEmpty { return s }
        if let obj = value.objectValue {
            return firstString(obj, ["text", "option", "value", "content", "optionText"])
        }
        return nil
    }

    private static func resolveCorrectIndex(_ answer: String?, keys: [String], options: [String]) -> Int {
        guard let answer = answer?.trimmingCharacters(in: .whitespacesAndNewlines), !answer.isEmpty else {
            return 0
        }
        // Numeric answer: treated as a 0-based index (matches the exam data).
        if let n = Int(answer) {
            if n >= 0 && n < options.count { return n }
            if n >= 1 && n <= options.count { return n - 1 }
        }
        if let idx = keys.firstIndex(where: { $0.caseInsensitiveCompare(answer) == .orderedSame }) {
            return idx
        }
        if let idx = options.firstIndex(where: { $0.caseInsensitiveCompare(answer) == .orderedSame }) {
            return idx
        }
        if answer.count == 1, let scalar = answer.uppercased().unicodeScalars.first {
            let idx = Int(scalar.value) - Int(("A" as Unicode.Scalar).value)
            if idx >= 0 && idx < options.count { return idx }
        }
        return 0
    }

    private static func flatOptionKeys(_ index: Int) -> [String] {
        let lower = letter(index).lowercased()
        let upper = letter(index)
        return ["option_\(lower)", "option\(upper)", "opt_\(lower)", lower, upper]
    }

    private static func letter(_ index: Int) -> String {
        guard index >= 0, index < 26,
              let scalar = Unicode.Scalar(Int(("A" as Unicode.Scalar).value) + index)
        else { return "\(index + 1)" }
        return String(scalar)
    }
}

/// Shared helper: first non-empty string among candidate keys of a JSON object.
private func firstString(_ object: [String: AIJSONValue], _ keys: [String]) -> String? {
    for key in keys {
        if let value = object[key]?.stringValue, !value.trimmingCharacters(in: .whitespaces).isEmpty {
            return value.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
    return nil
}
