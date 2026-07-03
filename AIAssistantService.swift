//
//  AIAssistantService.swift
//  Apexbeat
//

import Foundation

// MARK: - Flexible JSON

/// Decodes/encodes arbitrary JSON. Used for endpoints whose shape is defined by
/// the external AI service (proxy-generate) or aggregated server-side (ai-mcq dashboard).
enum AIJSONValue: Codable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: AIJSONValue])
    case array([AIJSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([AIJSONValue].self) {
            self = .array(value)
        } else if let value = try? container.decode([String: AIJSONValue].self) {
            self = .object(value)
        } else {
            throw DecodingError.dataCorruptedError(
                in: container, debugDescription: "Unsupported JSON value"
            )
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }

    // MARK: Convenience accessors

    var stringValue: String? { if case .string(let s) = self { return s }; return nil }
    var doubleValue: Double? { if case .number(let n) = self { return n }; return nil }
    var intValue: Int? { doubleValue.map { Int($0) } }
    var boolValue: Bool? { if case .bool(let b) = self { return b }; return nil }
    var arrayValue: [AIJSONValue]? { if case .array(let a) = self { return a }; return nil }
    var objectValue: [String: AIJSONValue]? { if case .object(let o) = self { return o }; return nil }

    subscript(key: String) -> AIJSONValue? { objectValue?[key] }

    /// Depth-first search for the first string found under any of the given keys.
    func firstString(forKeys keys: [String]) -> String? {
        switch self {
        case .object(let dict):
            for key in keys {
                if let s = dict[key]?.stringValue, !s.isEmpty { return s }
            }
            for value in dict.values {
                if let found = value.firstString(forKeys: keys) { return found }
            }
        case .array(let items):
            for item in items {
                if let found = item.firstString(forKeys: keys) { return found }
            }
        default:
            break
        }
        return nil
    }

    /// Serialize back to a JSON string (used when persisting generated MCQ content).
    var jsonString: String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

// MARK: - Chat Models

private struct CreateChatResponse: Decodable {
    let _id: String?
    let id: String?
    let chatId: String?

    var resolvedId: String? { _id ?? id ?? chatId }
}

struct AIChatMessage: Identifiable, Decodable {
    let _id: String?
    let type: String
    let content: String
    let timestamp: String?

    var id: String { _id ?? UUID().uuidString }
    var isUser: Bool { type == "user" }
}

struct AIChatSummary: Identifiable, Decodable {
    let id: String
    let title: String?
    let preview: String?
    let lastMessageAt: String?

    var displayTitle: String { (title?.isEmpty == false ? title! : "New Chat") }

    var relativeDate: String? {
        guard let lastMessageAt else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = iso.date(from: lastMessageAt) else { return nil }
        return RelativeDateTimeFormatter().localizedString(for: date, relativeTo: Date())
    }
}

private struct AIChatDetailResponse: Decodable {
    let _id: String
    let title: String?
    let messages: [AIChatMessage]
}

private struct AssistantMessageDTO: Decodable {
    let type: String?
    let role: String?
    let content: String?
    let text: String?

    var resolvedText: String? { content ?? text }
}

/// Per-feature usage returned alongside a successful message send.
struct AIFeatureUsage: Decodable {
    let current: Int?
    let limit: Int?
    let remaining: Int?
    let allowed: Bool?
}

private struct AIUsageStats: Decodable {
    let aiAssistant: AIFeatureUsage?
}

private struct SendMessageResponse: Decodable {
    let chatId: String?
    let botMessage: AssistantMessageDTO?
    let assistantMessage: AssistantMessageDTO?
    let reply: AssistantMessageDTO?
    let messages: [AssistantMessageDTO]?
    let content: String?
    let text: String?
    let message: String?
    let usageStats: AIUsageStats?

    var assistantText: String? {
        if let text = botMessage?.resolvedText { return text }
        if let text = assistantMessage?.resolvedText { return text }
        if let text = reply?.resolvedText { return text }
        if let messages,
           let last = messages.last(where: { $0.type == "bot" || $0.role == "assistant" })?.resolvedText {
            return last
        }
        return content ?? text ?? message
    }
}

private struct DeleteChatResponse: Decodable {
    let success: Bool?
    let message: String?
}

// MARK: - Generated MCQ Models

/// Filters used to drive AI MCQ generation via the proxy endpoint.
struct McqGenerationRequest {
    var userQuery: String? = nil
    var year: String? = nil
    var module: String? = nil
    var subjects: [String] = []
    var mcqType: String? = nil       // e.g. "MBBS"
    var mcqDifficulty: String? = nil // EASY / MEDIUM / HARD
    var numMcqs: Int = 10
    var pipelineExecution: String = "MCQ"
}

private struct ProxyGenerateRequest: Encodable {
    let user_query: String?
    let year: String?
    let module: String?
    let subjects: [String]
    let mcq_type: String?
    let mcq_difficulty: String?
    let num_mcqs: Int
    let pipeline_execution: String
}

/// Raw AI-service response for a generation request. The shape is owned by the
/// external service, so the payload is kept as flexible JSON with helpers to pull
/// out the generated content string for persistence/display.
struct GeneratedMcqResponse {
    let raw: AIJSONValue

    /// Best-effort extraction of the MCQ content the AI produced.
    var generatedContent: String? {
        if let s = raw.firstString(forKeys: [
            "generated_mcqs", "generatedContent", "response", "content", "answer", "message", "text",
        ]) {
            return s
        }
        // Fall back to the full JSON payload (the server validates it contains MCQs).
        return raw.jsonString
    }
}

/// A persisted AI-generated MCQ document.
struct SavedMcq: Identifiable, Decodable {
    let mongoId: String?
    let serverId: String?
    let year: String?
    let module: String?
    let subjects: [String]?
    let mcqType: String?
    let difficulty: String?
    let userQuery: String?
    let generatedContent: String
    let createdAt: String?

    var id: String { mongoId ?? serverId ?? UUID().uuidString }

    enum CodingKeys: String, CodingKey {
        case mongoId = "_id"
        case serverId = "id"
        case year, module, subjects, mcqType, difficulty, userQuery, generatedContent, createdAt
    }
}

private struct SaveGeneratedMcqRequest: Encodable {
    let year: String?
    let module: String?
    let subjects: [String]
    let mcqType: String?
    let difficulty: String?
    let userQuery: String?
    let generatedContent: String
}

private struct SaveGeneratedMcqResponse: Decodable {
    let success: Bool?
    let mcq: SavedMcq?
}

private struct GetGeneratedMcqsResponse: Decodable {
    let success: Bool?
    let mcqs: [SavedMcq]
}

// MARK: - Realtime MCQ Models

/// A single parsed, answerable MCQ produced by the AI service.
struct RealtimeMcqQuestion: Identifiable {
    let id = UUID()
    let question: String
    let optionKeys: [String]   // e.g. ["A", "B", "C", "D"]
    let options: [String]      // option text, parallel to optionKeys
    let correctIndex: Int
    let explanation: String
}

/// A generated batch of MCQs plus the raw content string (for persistence).
struct RealtimeMcqBatch {
    let questions: [RealtimeMcqQuestion]
    let rawContent: String
}

/// The AI service wraps MCQs as a markdown-fenced JSON string under `answer`,
/// shaped: `{ "generated_mcqs": [ { question, options, correct_answer, explanation } ] }`.
private struct GeneratedMcqPayload: Decodable {
    let generated_mcqs: [RawGeneratedMcq]
}

private struct RawGeneratedMcq: Decodable {
    let question: String
    let options: AIJSONValue
    let correct_answer: String?
    let explanation: String?
}

enum RealtimeMcqParser {
    /// Parses MCQs from the AI `answer` content, tolerating markdown code fences.
    static func parse(_ content: String) -> [RealtimeMcqQuestion] {
        guard let json = extractJSONObject(from: content),
              let data = json.data(using: .utf8),
              let payload = try? JSONDecoder().decode(GeneratedMcqPayload.self, from: data)
        else { return [] }
        return payload.generated_mcqs.compactMap(mapQuestion)
    }

    /// Extracts the first balanced top-level JSON object (strips ```json fences, prose).
    private static func extractJSONObject(from content: String) -> String? {
        guard let start = content.firstIndex(of: "{"),
              let end = content.lastIndex(of: "}"),
              start < end
        else { return nil }
        return String(content[start...end])
    }

    private static func mapQuestion(_ raw: RawGeneratedMcq) -> RealtimeMcqQuestion? {
        let question = raw.question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty else { return nil }

        var optionKeys: [String] = []
        var options: [String] = []

        if let dict = raw.options.objectValue {
            // Keyed options: { "A": "...", "B": "..." } — preserve A→Z order.
            for key in dict.keys.sorted() {
                if let value = dict[key]?.stringValue {
                    optionKeys.append(key)
                    options.append(value)
                }
            }
        } else if let array = raw.options.arrayValue {
            // Positional options: generate letters A, B, C, …
            for (index, value) in array.enumerated() {
                guard let text = value.stringValue else { continue }
                optionKeys.append(letter(for: index))
                options.append(text)
            }
        }

        guard options.count >= 2 else { return nil }

        let correctIndex = resolveCorrectIndex(
            answer: raw.correct_answer, keys: optionKeys, options: options
        )

        return RealtimeMcqQuestion(
            question: question,
            optionKeys: optionKeys,
            options: options,
            correctIndex: correctIndex,
            explanation: (raw.explanation ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    /// Resolves the correct option index from a letter ("B"), a key, or matching text.
    private static func resolveCorrectIndex(answer: String?, keys: [String], options: [String]) -> Int {
        guard let answer = answer?.trimmingCharacters(in: .whitespacesAndNewlines), !answer.isEmpty else {
            return 0
        }
        if let idx = keys.firstIndex(where: { $0.caseInsensitiveCompare(answer) == .orderedSame }) {
            return idx
        }
        if let idx = options.firstIndex(where: { $0.caseInsensitiveCompare(answer) == .orderedSame }) {
            return idx
        }
        // Answer may be a single letter not present as a key (e.g. positional).
        if answer.count == 1, let scalar = answer.uppercased().unicodeScalars.first {
            let idx = Int(scalar.value) - Int(("A" as Unicode.Scalar).value)
            if idx >= 0 && idx < options.count { return idx }
        }
        return 0
    }

    private static func letter(for index: Int) -> String {
        guard index >= 0, index < 26,
              let scalar = Unicode.Scalar(Int(("A" as Unicode.Scalar).value) + index)
        else { return "\(index + 1)" }
        return String(scalar)
    }
}

// MARK: - AI MCQ Results Models

/// Result of an AI-generated MCQ practice session, submitted to /ai-mcq/submit.
struct AiMcqSubmission {
    var prompt: String = ""
    var mcqType: String = "NONE"
    var difficulty: String = "NONE"
    var subjects: [String] = []
    var totalQuestions: Int
    var correctAnswers: Int
    var wrongAnswers: Int
    var unansweredQuestions: Int? = nil
    var userDeclaredConfidence: Double? = nil
    var systemAnalyzedConfidence: Double? = nil
}

private struct SubmitAiMcqRequest: Encodable {
    let prompt: String
    let mcqType: String
    let difficulty: String
    let subjects: [String]
    let totalQuestions: Int
    let correctAnswers: Int
    let wrongAnswers: Int
    let unansweredQuestions: Int?
    let userDeclaredConfidence: Double?
    let systemAnalyzedConfidence: Double?
}

struct AiMcqResults: Decodable {
    let score: Double?
    let accuracy: Double?
    let correctPercentage: Double?
    let incorrectPercentage: Double?
    let unansweredPercentage: Double?
    let correctAnswers: Int?
    let wrongAnswers: Int?
    let unansweredQuestions: Int?
    let totalQuestions: Int?
}

private struct SubmitAiMcqResponse: Decodable {
    let results: AiMcqResults
}

// MARK: - AI Assistant Service

@Observable
@MainActor
class AIAssistantService {
    var chatId: String?
    var isSending = false
    var isLoadingHistory = false
    var chats: [AIChatSummary] = []
    var errorMessage: String?

    // New AI capabilities
    var isGenerating = false
    var isSubmitting = false
    var lastUsage: AIFeatureUsage?
    var generatedMcqs: [SavedMcq] = []
    var lastResults: AiMcqResults?
    var dashboard: AIJSONValue?

    private struct CreateChatRequest: Encodable {
        let title: String?
    }

    /// Creates a chat if one isn't active yet. Optionally seeds a title.
    private func ensureChat(title: String? = nil) async throws -> String {
        if let chatId { return chatId }
        let body = try JSONEncoder().encode(CreateChatRequest(title: title))
        let response: CreateChatResponse = try await APIClient.request(
            "POST", path: "/api/ai-assistant/chats", body: body, authenticated: true
        )
        guard let id = response.resolvedId else {
            throw APIError.invalidResponse
        }
        chatId = id
        return id
    }

    /// Explicitly create a new chat (optionally titled) and make it active.
    @discardableResult
    func createChat(title: String? = nil) async -> String? {
        errorMessage = nil
        do {
            chatId = nil
            return try await ensureChat(title: title)
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    private struct SendMessageRequest: Encodable {
        let message: String
        let metadata: [String: String]?
    }

    /// Sends a message in the active chat, creating one on demand. Supports optional
    /// metadata (e.g. topic context) and records returned usage stats.
    func sendMessage(_ content: String, metadata: [String: String]? = nil) async -> String? {
        isSending = true
        errorMessage = nil
        defer { isSending = false }

        do {
            let id = try await ensureChat()
            let body = try JSONEncoder().encode(SendMessageRequest(message: content, metadata: metadata))
            let response: SendMessageResponse = try await APIClient.request(
                "POST",
                path: "/api/ai-assistant/chats/\(id)/messages",
                body: body,
                authenticated: true
            )
            if let returnedId = response.chatId { chatId = returnedId }
            if let usage = response.usageStats?.aiAssistant { lastUsage = usage }
            return response.assistantText
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func fetchChats() async {
        isLoadingHistory = true
        errorMessage = nil
        defer { isLoadingHistory = false }

        do {
            let response: [AIChatSummary] = try await APIClient.request(
                "GET", path: "/api/ai-assistant/chats", authenticated: true
            )
            chats = response.sorted { (a, b) in
                (a.lastMessageAt ?? "") > (b.lastMessageAt ?? "")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func loadChat(id: String) async -> [AIChatMessage]? {
        isSending = true
        errorMessage = nil
        defer { isSending = false }

        do {
            let response: AIChatDetailResponse = try await APIClient.request(
                "GET", path: "/api/ai-assistant/chats/\(id)", authenticated: true
            )
            chatId = response._id
            return response.messages
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    /// Deletes a chat and updates local state.
    @discardableResult
    func deleteChat(id: String) async -> Bool {
        errorMessage = nil
        do {
            let _: DeleteChatResponse = try await APIClient.request(
                "DELETE", path: "/api/ai-assistant/chats/\(id)", authenticated: true
            )
            chats.removeAll { $0.id == id }
            if chatId == id { chatId = nil }
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func startNewChat() {
        chatId = nil
    }

    // MARK: - MCQ Generation

    /// Generates MCQs via the backend proxy to the external AI service.
    func generateMcqs(_ request: McqGenerationRequest) async -> GeneratedMcqResponse? {
        isGenerating = true
        errorMessage = nil
        defer { isGenerating = false }

        do {
            let payload = ProxyGenerateRequest(
                user_query: request.userQuery,
                year: request.year,
                module: request.module,
                subjects: request.subjects.filter { !$0.isEmpty },
                mcq_type: request.mcqType,
                mcq_difficulty: request.mcqDifficulty,
                num_mcqs: request.numMcqs,
                pipeline_execution: request.pipelineExecution
            )
            let body = try JSONEncoder().encode(payload)
            let raw: AIJSONValue = try await APIClient.request(
                "POST", path: "/api/ai-assistant/proxy-generate", body: body, authenticated: true
            )
            return GeneratedMcqResponse(raw: raw)
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    /// Generates MCQs and parses them into answerable questions for the Realtime
    /// MCQ flow. Returns nil (with `errorMessage` set) if nothing parseable came back.
    func generateRealtimeMcqs(_ request: McqGenerationRequest) async -> RealtimeMcqBatch? {
        guard let response = await generateMcqs(request) else { return nil }
        guard let content = response.generatedContent else {
            errorMessage = "The AI didn't return any MCQs. Please refine your prompt and try again."
            return nil
        }
        let questions = RealtimeMcqParser.parse(content)
        guard !questions.isEmpty else {
            errorMessage = "Couldn't read the generated MCQs. Please try a more specific prompt."
            return nil
        }
        return RealtimeMcqBatch(questions: questions, rawContent: content)
    }

    /// Persists a generated MCQ result for later review.
    @discardableResult
    func saveGeneratedMcq(
        generatedContent: String,
        year: String? = nil,
        module: String? = nil,
        subjects: [String] = [],
        mcqType: String? = nil,
        difficulty: String? = nil,
        userQuery: String? = nil
    ) async -> SavedMcq? {
        errorMessage = nil
        do {
            let payload = SaveGeneratedMcqRequest(
                year: year,
                module: module,
                subjects: subjects,
                mcqType: mcqType,
                difficulty: difficulty,
                userQuery: userQuery,
                generatedContent: generatedContent
            )
            let body = try JSONEncoder().encode(payload)
            let response: SaveGeneratedMcqResponse = try await APIClient.request(
                "POST", path: "/api/ai-assistant/generated-mcqs", body: body, authenticated: true
            )
            if let mcq = response.mcq {
                generatedMcqs.insert(mcq, at: 0)
            }
            return response.mcq
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    /// Loads the user's previously generated MCQs.
    func fetchGeneratedMcqs() async {
        errorMessage = nil
        do {
            let response: GetGeneratedMcqsResponse = try await APIClient.request(
                "GET", path: "/api/ai-assistant/generated-mcqs", authenticated: true
            )
            generatedMcqs = response.mcqs
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - AI MCQ Results

    /// Submits an AI MCQ practice session result and returns computed metrics.
    @discardableResult
    func submitAiMcqResults(_ submission: AiMcqSubmission) async -> AiMcqResults? {
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            let payload = SubmitAiMcqRequest(
                prompt: submission.prompt,
                mcqType: submission.mcqType,
                difficulty: submission.difficulty,
                subjects: submission.subjects,
                totalQuestions: submission.totalQuestions,
                correctAnswers: submission.correctAnswers,
                wrongAnswers: submission.wrongAnswers,
                unansweredQuestions: submission.unansweredQuestions,
                userDeclaredConfidence: submission.userDeclaredConfidence,
                systemAnalyzedConfidence: submission.systemAnalyzedConfidence
            )
            let body = try JSONEncoder().encode(payload)
            let response: SubmitAiMcqResponse = try await APIClient.request(
                "POST", path: "/api/ai-mcq/submit", body: body, authenticated: true
            )
            lastResults = response.results
            return response.results
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    /// Fetches the AI MCQ performance dashboard. Shape is server-defined, so it's
    /// surfaced as flexible JSON.
    @discardableResult
    func fetchAiMcqDashboard() async -> AIJSONValue? {
        errorMessage = nil
        do {
            let response: AIJSONValue = try await APIClient.request(
                "GET", path: "/api/ai-mcq/dashboard", authenticated: true
            )
            dashboard = response
            return response
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }
}
