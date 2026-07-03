//
//  TopicService.swift
//  Apexbeat
//

import Foundation

// MARK: - Flexible JSON Decoder

private enum JSONValue: Decodable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let v = try? container.decode(Bool.self) {
            self = .bool(v)
        } else if let v = try? container.decode(Double.self) {
            self = .number(v)
        } else if let v = try? container.decode(String.self) {
            self = .string(v)
        } else if let v = try? container.decode([JSONValue].self) {
            self = .array(v)
        } else if let v = try? container.decode([String: JSONValue].self) {
            self = .object(v)
        } else {
            self = .null
        }
    }

    var stringValue: String? {
        if case .string(let s) = self { return s }
        return nil
    }

    var textContent: String? {
        switch self {
        case .string(let s):
            return s.isEmpty ? nil : s
        case .object(let dict):
            for key in ["content", "text", "body", "summary"] {
                if let val = dict[key]?.textContent, !val.isEmpty { return val }
            }
            let parts = dict.sorted { $0.key < $1.key }.compactMap { $0.value.textContent }
            return parts.isEmpty ? nil : parts.joined(separator: "\n\n")
        case .array(let arr):
            let parts = arr.compactMap { $0.textContent }
            return parts.isEmpty ? nil : parts.joined(separator: "\n\n")
        default:
            return nil
        }
    }
}

// MARK: - API Response Models

private struct APITopic: Decodable {
    let id: String
    let title: String
    let subject: String?
    let field: String?
    let author: String?
    let originalContent: String?
    let summary: JSONValue?
    let metadata: JSONValue?
    let flashCards: [JSONValue]?
    let questions: [JSONValue]?
    let mindMap: JSONValue?

    var toQuizQuestions: [QuizQuestion] {
        questions?.compactMap(Self.parseQuestion) ?? []
    }

    private static func parseQuestion(_ value: JSONValue) -> QuizQuestion? {
        guard case .object(let dict) = value else { return nil }

        let questionText = firstString(in: dict, keys: ["question", "questionText", "text", "prompt", "stem"])
        guard let text = questionText, !text.isEmpty else { return nil }

        var options: [String] = []
        var correctFromOption: Int?

        if case .array(let raw) = dict["options"] ?? dict["choices"] ?? dict["answers"] {
            for (index, entry) in raw.enumerated() {
                switch entry {
                case .string(let s):
                    options.append(s)
                case .object(let optDict):
                    if let label = firstString(in: optDict, keys: ["text", "option", "label", "value", "answer"]) {
                        options.append(label)
                    } else {
                        continue
                    }
                    if case .bool(let flag)? = optDict["isCorrect"], flag { correctFromOption = index }
                    if case .bool(let flag)? = optDict["correct"], flag { correctFromOption = index }
                default:
                    continue
                }
            }
        }

        guard !options.isEmpty else { return nil }

        let correctIndex = correctFromOption
            ?? resolveCorrectIndex(in: dict, options: options)
            ?? 0

        let explanation = firstString(in: dict, keys: ["explanation", "rationale", "reasoning", "answerExplanation"]) ?? ""

        return QuizQuestion(
            text: text,
            options: options,
            correctIndex: min(max(correctIndex, 0), options.count - 1),
            explanation: explanation
        )
    }

    private static func firstString(in dict: [String: JSONValue], keys: [String]) -> String? {
        for key in keys {
            if case .string(let s)? = dict[key], !s.isEmpty { return s }
        }
        return nil
    }

    private static func resolveCorrectIndex(in dict: [String: JSONValue], options: [String]) -> Int? {
        let keys = ["correctAnswer", "correctIndex", "correct", "answer", "answerIndex"]
        for key in keys {
            guard let raw = dict[key] else { continue }
            switch raw {
            case .number(let n):
                return Int(n)
            case .string(let s):
                let trimmed = s.trimmingCharacters(in: .whitespaces)
                if let n = Int(trimmed) { return n }
                if trimmed.count == 1, let scalar = trimmed.uppercased().unicodeScalars.first {
                    let idx = Int(scalar.value) - 65
                    if idx >= 0 && idx < options.count { return idx }
                }
                if let match = options.firstIndex(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                    return match
                }
            default:
                continue
            }
        }
        return nil
    }

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case title, subject, field, author, originalContent, summary, metadata
        case flashCards = "flashcards", questions, mindMap = "mindMap"
    }

    private var resolvedAuthor: String? {
        if let author, !author.isEmpty { return author }
        if case .object(let meta) = metadata {
            return meta["author"]?.stringValue
        }
        return nil
    }

    private var resolvedChapter: String? {
        if case .object(let meta) = metadata {
            if let h1 = meta["h1"]?.textContent, !h1.isEmpty { return h1 }
        }
        return nil
    }

    private var bestContent: String? {
        if case .object(let dict) = summary,
           let text = dict["text"]?.stringValue, !text.isEmpty {
            return text
        }
        guard let raw = originalContent, !raw.isEmpty else { return nil }
        return Self.cleanOriginalContent(raw)
    }

    private var parsedFlashcards: [LessonFlashcard] {
        guard let cards = flashCards else { return [] }
        return cards.compactMap { card in
            guard case .object(let dict) = card,
                  let front = dict["front"]?.stringValue,
                  let back = dict["back"]?.stringValue else { return nil }
            return LessonFlashcard(front: front, back: back)
        }
    }

    private var mindMapContent: String? {
        if case .object(let dict) = summary,
           case .object(let mindMap)? = dict["mindMap"],
           let code = mindMap["mermaidCode"]?.stringValue, !code.isEmpty {
            return code
        }
        return nil
    }

    private static func cleanOriginalContent(_ raw: String) -> String {
        var text = raw
        text = text.replacingOccurrences(of: "\r\n", with: "\n")
        text = text.replacingOccurrences(of: "--- PAGE BREAK ---", with: "\n\n---\n\n")
        text = text.replacingOccurrences(
            of: #"\n\d{1,4}\n"#, with: "\n", options: .regularExpression
        )

        let lines = text.components(separatedBy: "\n")
        var joined: [String] = []
        var buffer = ""

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                if !buffer.isEmpty {
                    joined.append(buffer)
                    buffer = ""
                }
                joined.append("")
                continue
            }
            if trimmed.hasPrefix("*") || trimmed.hasPrefix("-   ") || trimmed.hasPrefix("#") || trimmed == "---" {
                if !buffer.isEmpty {
                    joined.append(buffer)
                    buffer = ""
                }
                joined.append(trimmed)
                continue
            }
            if buffer.isEmpty {
                buffer = trimmed
            } else if buffer.last == "-" {
                buffer = String(buffer.dropLast()) + trimmed
            } else {
                buffer += " " + trimmed
            }
        }
        if !buffer.isEmpty { joined.append(buffer) }

        return joined.joined(separator: "\n")
    }

    var toLesson: Lesson {
        let content = bestContent
        let desc: String
        if let content {
            desc = String(content.prefix(120)).replacingOccurrences(of: "\n", with: " ")
        } else {
            desc = ""
        }

        let hasMind: Bool
        if case .null = mindMap {
            hasMind = false
        } else {
            hasMind = mindMap != nil
        }

        return Lesson(
            id: id,
            title: title,
            description: desc,
            subject: subject ?? field ?? "General",
            durationMinutes: max(5, (originalContent?.count ?? 0) / 1000),
            questionCount: questions?.count ?? 0,
            flashcardCount: flashCards?.count ?? 0,
            hasMindmap: hasMind,
            hasAudioPodcast: false,
            progress: 0.0,
            content: content,
            author: resolvedAuthor,
            chapter: resolvedChapter,
            apiFlashcards: parsedFlashcards,
            mindMapMarkdown: mindMapContent
        )
    }
}

private struct TopicsResponse: Decodable {
    let topics: [APITopic]
    let total: Int?
}

private struct TopicDetailResponse: Decodable {
    let topic: APITopic
}

struct APIModule: Decodable, Identifiable, Hashable {
    let id: String
    let year: Int
    let name: String
    let description: String?

    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case year, name, description
    }
}

private struct ModulesResponse: Decodable {
    let success: Bool?
    let modules: [APIModule]
    let year: Int?
    let total: Int?
}

private struct SubjectsResponse: Decodable {
    let success: Bool?
    let subjects: [String]
    let total: Int?
}

private struct StudyModeGetResponse: Decodable {
    let success: Bool?
    let studyMode: String?
    let studyYear: JSONValue?
    let hasSelected: Bool?
}

private struct StudyModeSetResponse: Decodable {
    let success: Bool?
    let message: String?
    let studyMode: String?
}

// MARK: - Topic Service

@Observable
@MainActor
class TopicService {
    var recentTopics: [Lesson] = []
    var allTopics: [Lesson] = []
    var subjects: [String] = []
    var modules: [APIModule] = []
    var isLoading = false
    var errorMessage: String?

    func reset() {
        recentTopics = []
        allTopics = []
        subjects = []
        modules = []
        isLoading = false
        errorMessage = nil
    }

    func fetchRecentTopics() async {
        isLoading = true
        defer { isLoading = false }

        do {
            let response: TopicsResponse = try await APIClient.request(
                "GET", path: "/api/topics/recent", authenticated: true
            )
            recentTopics = response.topics.map(\.toLesson)
        } catch {
            #if DEBUG
            print("[TopicService] fetchRecentTopics error: \(error)")
            #endif
            errorMessage = error.localizedDescription
        }
    }

    func fetchTopics(search: String? = nil, subject: String? = nil) async {
        isLoading = true
        defer { isLoading = false }

        do {
            let response: TopicsResponse
            if let search, !search.isEmpty {
                response = try await APIClient.request(
                    "GET", path: "/api/topics/search?q=\(search.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? search)&limit=50",
                    authenticated: true
                )
            } else if let subject, !subject.isEmpty {
                response = try await APIClient.request(
                    "GET", path: "/api/topics/by-field?field=\(subject.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? subject)",
                    authenticated: true
                )
            } else {
                response = try await APIClient.request(
                    "GET", path: "/api/topics/popular",
                    authenticated: true
                )
            }
            allTopics = response.topics.map(\.toLesson)
        } catch {
            #if DEBUG
            print("[TopicService] fetchTopics error: \(error)")
            #endif
            errorMessage = error.localizedDescription
        }
    }

    func searchTopics(query: String) async -> [Lesson] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return [] }
        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
        do {
            let response: TopicsResponse = try await APIClient.request(
                "GET", path: "/api/topics/search?q=\(encoded)&limit=50",
                authenticated: true
            )
            return response.topics.map(\.toLesson)
        } catch {
            #if DEBUG
            print("[TopicService] searchTopics error: \(error)")
            #endif
            return []
        }
    }

    /// Fetches the topics for a given modular module via
    /// `/api/topics/modular/search?limit=100&moduleId=<id>`. The legacy
    /// `/api/topics/by-field?field=<moduleName>` returns empty because it
    /// matches on the topic's `subject` field, which holds e.g. "Pathology"
    /// — not the module name.
    func fetchModularTopics(moduleId: String) async {
        isLoading = true
        defer { isLoading = false }

        do {
            let response: TopicsResponse = try await APIClient.request(
                "GET",
                path: "/api/topics/modular/search?limit=100&moduleId=\(moduleId)",
                authenticated: true
            )
            allTopics = response.topics.map { topic in
                var lesson = topic.toLesson
                // Modular search returns one document per (module × subject),
                // and every document's `title` is the module name itself — so
                // without this swap, all rows render identically. Promote
                // `subject` to the row title (Pathology / Pharmacology / …)
                // and demote the module name into the subject slot.
                let moduleTitle = lesson.title
                lesson.title = lesson.subject
                lesson.subject = moduleTitle
                lesson.isModular = true
                return lesson
            }
        } catch {
            #if DEBUG
            print("[TopicService] fetchModularTopics error: \(error)")
            #endif
            errorMessage = error.localizedDescription
        }
    }

    func fetchModules(year: Int) async {
        modules = []
        do {
            let response: ModulesResponse = try await APIClient.request(
                "GET", path: "/api/topics/modular/modules?year=\(year)", authenticated: true
            )
            modules = response.modules
        } catch {
            #if DEBUG
            print("[TopicService] fetchModules error: \(error)")
            #endif
        }
    }

    func fetchSubjects() async {
        do {
            let response: SubjectsResponse = try await APIClient.request(
                "GET", path: "/api/topics/subjects", authenticated: true
            )
            subjects = response.subjects
        } catch {
            #if DEBUG
            print("[TopicService] fetchSubjects error: \(error)")
            #endif
        }
    }

    func fetchTopicDetail(id: String, isModular: Bool = false) async -> Lesson? {
        let path = isModular ? "/api/topics/modular/\(id)" : "/api/topics/\(id)"
        do {
            let response: TopicDetailResponse = try await APIClient.request(
                "GET", path: path, authenticated: true
            )
            var lesson = response.topic.toLesson
            if isModular {
                // Preserve the same title/subject swap applied in
                // fetchModularTopics so the detail view stays consistent
                // with the row the user tapped.
                let moduleTitle = lesson.title
                lesson.title = lesson.subject
                lesson.subject = moduleTitle
                lesson.isModular = true
            }
            return lesson
        } catch {
            #if DEBUG
            print("[TopicService] fetchTopicDetail error: \(error)")
            #endif
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func fetchQuizQuestions(id: String, isModular: Bool = false) async -> [QuizQuestion] {
        let path = isModular ? "/api/topics/modular/\(id)" : "/api/topics/\(id)"
        do {
            let response: TopicDetailResponse = try await APIClient.request(
                "GET", path: path, authenticated: true
            )
            return response.topic.toQuizQuestions
        } catch {
            #if DEBUG
            print("[TopicService] fetchQuizQuestions error: \(error)")
            #endif
            errorMessage = error.localizedDescription
            return []
        }
    }
}
