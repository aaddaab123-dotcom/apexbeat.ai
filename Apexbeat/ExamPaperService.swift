//
//  ExamPaperService.swift
//  Apexbeat
//

import Foundation

// MARK: - Flexible JSON Decoder

private enum AnyJSON: Decodable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: AnyJSON])
    case array([AnyJSON])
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
        } else if let v = try? container.decode([AnyJSON].self) {
            self = .array(v)
        } else if let v = try? container.decode([String: AnyJSON].self) {
            self = .object(v)
        } else {
            self = .null
        }
    }

    var stringValue: String? {
        switch self {
        case .string(let s): return s
        case .number(let n):
            if n.rounded() == n { return String(Int(n)) }
            return String(n)
        case .bool(let b): return String(b)
        default: return nil
        }
    }

    var intValue: Int? {
        switch self {
        case .number(let n): return Int(n)
        case .string(let s): return Int(s.trimmingCharacters(in: .whitespaces))
        default: return nil
        }
    }
}

private extension Dictionary where Key == String, Value == AnyJSON {
    func firstString(_ keys: [String]) -> String? {
        for key in keys {
            if let v = self[key]?.stringValue, !v.isEmpty { return v }
        }
        return nil
    }

    func firstInt(_ keys: [String]) -> Int? {
        for key in keys {
            if let v = self[key]?.intValue { return v }
        }
        return nil
    }
}

// MARK: - API Response Models

private struct APIExamPaper: Decodable {
    let raw: [String: AnyJSON]

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        raw = (try? container.decode([String: AnyJSON].self)) ?? [:]
    }

    var id: String {
        raw.firstString(["_id", "id", "paperId"]) ?? UUID().uuidString
    }

    private var fileName: String? {
        raw.firstString(["file_name", "fileName", "filename"])
    }

    private var parsedFromFileName: (title: String, unit: String)? {
        guard let name = fileName else { return nil }
        // Strip extension
        let base = (name as NSString).deletingPathExtension
        // Pattern: {Subject}_UNIT_{N}_{Title}_SAMPLE_{N}
        guard let unitRange = base.range(of: "_UNIT_") else { return nil }
        let afterUnit = base[unitRange.upperBound...]
        let beforeSample: Substring
        if let sampleRange = afterUnit.range(of: "_SAMPLE_") {
            beforeSample = afterUnit[..<sampleRange.lowerBound]
        } else {
            beforeSample = afterUnit
        }
        // beforeSample = "9_The Nervous System"
        guard let firstUnderscore = beforeSample.firstIndex(of: "_") else {
            return (title: String(beforeSample), unit: "")
        }
        let unitNumber = String(beforeSample[..<firstUnderscore])
        let title = String(beforeSample[beforeSample.index(after: firstUnderscore)...])
        return (title: title, unit: "Unit \(unitNumber)")
    }

    var title: String {
        if let explicit = raw.firstString(["title", "name", "paperTitle"]), !explicit.isEmpty {
            return explicit
        }
        if let parsed = parsedFromFileName?.title, !parsed.isEmpty {
            return parsed
        }
        if let name = fileName {
            return (name as NSString).deletingPathExtension
        }
        return "Untitled Paper"
    }

    var subject: String {
        raw.firstString(["subject", "module", "field", "category"]) ?? "General"
    }

    var unit: String {
        if let unit = raw.firstString(["unit", "topic", "chapter"]) {
            return unit
        }
        if let parsedUnit = parsedFromFileName?.unit, !parsedUnit.isEmpty {
            return parsedUnit
        }
        if let yearInt = raw.firstInt(["year"]) {
            return "Year \(yearInt)"
        }
        if let yearStr = raw.firstString(["year"]) {
            return "Year \(yearStr)"
        }
        return ""
    }

    var toExamPaper: ExamPaper {
        ExamPaper(
            apiId: id,
            title: title,
            unit: unit,
            module: subject
        )
    }
}

private struct ExamPapersListResponse: Decodable {
    let papers: [APIExamPaper]
}

private struct ExamPaperSubjectsResponse: Decodable {
    let subjects: [String]
}

struct PresignedPaperResponse: Decodable {
    let url: String
    let fileName: String?
    let subject: String?
}

// MARK: - Exam Paper Service

@Observable
@MainActor
class ExamPaperService {
    var papers: [ExamPaper] = []
    var subjects: [String] = []
    var isLoading = false
    var errorMessage: String?

    func reset() {
        papers = []
        subjects = []
        isLoading = false
        errorMessage = nil
    }

    func fetchAllPapers() async {
        isLoading = true
        defer { isLoading = false }

        do {
            let response: ExamPapersListResponse = try await APIClient.request(
                "GET", path: "/api/exam-papers/all", authenticated: true
            )
            papers = response.papers.map(\.toExamPaper)
        } catch {
            #if DEBUG
            print("[ExamPaperService] fetchAllPapers error: \(error)")
            #endif
            errorMessage = error.localizedDescription
        }
    }

    func fetchSubjects() async {
        do {
            let response: ExamPaperSubjectsResponse = try await APIClient.request(
                "GET", path: "/api/exam-papers/subjects", authenticated: true
            )
            subjects = response.subjects
        } catch {
            #if DEBUG
            print("[ExamPaperService] fetchSubjects error: \(error)")
            #endif
        }
    }

    func search(query: String) async {
        isLoading = true
        defer { isLoading = false }

        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        do {
            let response: ExamPapersListResponse = try await APIClient.request(
                "GET", path: "/api/exam-papers/search?q=\(encoded)", authenticated: true
            )
            papers = response.papers.map(\.toExamPaper)
        } catch {
            #if DEBUG
            print("[ExamPaperService] search error: \(error)")
            #endif
            errorMessage = error.localizedDescription
        }
    }

    func searchPapers(query: String) async -> [ExamPaper] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return [] }
        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
        do {
            let response: ExamPapersListResponse = try await APIClient.request(
                "GET", path: "/api/exam-papers/search?q=\(encoded)", authenticated: true
            )
            return response.papers.map(\.toExamPaper)
        } catch {
            #if DEBUG
            print("[ExamPaperService] searchPapers error: \(error)")
            #endif
            return []
        }
    }

    func fetchPresignedURL(paperId: String) async -> PresignedPaperResponse? {
        do {
            let response: PresignedPaperResponse = try await APIClient.request(
                "GET", path: "/api/s3/papers/\(paperId)/presigned", authenticated: true
            )
            return response
        } catch {
            #if DEBUG
            print("[ExamPaperService] fetchPresignedURL error: \(error)")
            #endif
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func recordView(paperId: String) async {
        struct EmptyResponse: Decodable {}
        do {
            let _: EmptyResponse = try await APIClient.request(
                "POST", path: "/api/exam-papers/\(paperId)/view", authenticated: true
            )
        } catch {
            #if DEBUG
            print("[ExamPaperService] recordView error: \(error)")
            #endif
        }
    }
}
