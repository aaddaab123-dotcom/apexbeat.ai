//
//  APIClient.swift
//  Apexbeat
//

import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case httpError(statusCode: Int, message: String)
    case sessionExpired
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            "Invalid URL"
        case .invalidResponse:
            "Invalid server response"
        case .httpError(_, let message):
            message
        case .sessionExpired:
            "Your session has expired. Please log in again."
        case .networkError(let error):
            error.localizedDescription
        }
    }
}

enum APIClient {
    static let baseURL = "https://apexbeat.ai/api"

    static let accessTokenKey = "auth_token"
    static let refreshTokenKey = "refresh_token"

    static var onSessionExpired: (@Sendable () -> Void)?

    static var authToken: String? {
        guard let data = KeychainHelper.read(for: accessTokenKey) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private static var refreshToken: String? {
        guard let data = KeychainHelper.read(for: refreshTokenKey) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func request<T: Decodable>(
        _ method: String,
        path: String,
        body: Data? = nil,
        authenticated: Bool = false,
        retried: Bool = false
    ) async throws -> T {
        guard let url = URL(string: baseURL + path) else {
            throw APIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("ios-native", forHTTPHeaderField: "X-Apexbeat-Platform")
        request.setValue("ios-native", forHTTPHeaderField: "X-Apexbeat-Client")
        request.httpBody = body

        if authenticated, let token = authToken {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch let error {
            throw APIError.networkError(error)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        saveRefreshCookie(for: url)

        #if DEBUG
        print("[API] \(method) \(url.absoluteString) → \(httpResponse.statusCode)")
        if let rawJSON = String(data: data, encoding: .utf8) {
            print("[API] Response: \(rawJSON)")
        }
        #endif

        // Auto-refresh on 401
        if httpResponse.statusCode == 401 && authenticated && !retried {
            if await refreshAccessToken() {
                return try await Self.request(method, path: path, body: body, authenticated: true, retried: true)
            }
            onSessionExpired?()
            throw APIError.sessionExpired
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let message: String
            if let errorResponse = try? JSONDecoder().decode(ErrorResponse.self, from: data),
               let serverMessage = errorResponse.detail ?? errorResponse.message {
                message = serverMessage
            } else {
                message = "Request failed with status \(httpResponse.statusCode)"
            }
            throw APIError.httpError(statusCode: httpResponse.statusCode, message: message)
        }

        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            print("[API] Decode error: \(error)")
            throw APIError.invalidResponse
        }
    }

    // MARK: - Token Refresh

    private struct RefreshRequest: Encodable {
        let refreshToken: String
    }

    private struct RefreshResponse: Decodable {
        let accessToken: String

        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
        }
    }

    private static func refreshAccessToken() async -> Bool {
        guard let token = refreshToken else {
            #if DEBUG
            print("[API] No refresh token available")
            #endif
            return false
        }

        guard let url = URL(string: baseURL + "/auth/refresh-access-token") else { return false }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("ios-native", forHTTPHeaderField: "X-Apexbeat-Platform")
        request.setValue("ios-native", forHTTPHeaderField: "X-Apexbeat-Client")
        request.httpBody = try? JSONEncoder().encode(RefreshRequest(refreshToken: token))

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let httpResponse = response as? HTTPURLResponse else {
            #if DEBUG
            print("[API] Refresh request failed")
            #endif
            return false
        }

        saveRefreshCookie(for: url)

        #if DEBUG
        print("[API] Refresh → \(httpResponse.statusCode)")
        #endif

        guard (200...299).contains(httpResponse.statusCode),
              let decoded = try? JSONDecoder().decode(RefreshResponse.self, from: data),
              let tokenData = decoded.accessToken.data(using: .utf8) else {
            #if DEBUG
            print("[API] Refresh failed, clearing tokens")
            #endif
            KeychainHelper.delete(for: accessTokenKey)
            KeychainHelper.delete(for: refreshTokenKey)
            return false
        }

        KeychainHelper.save(tokenData, for: accessTokenKey)
        #if DEBUG
        print("[API] Access token refreshed successfully")
        #endif
        return true
    }

    // MARK: - Cookie Handling

    private static func saveRefreshCookie(for url: URL) {
        guard let cookies = HTTPCookieStorage.shared.cookies(for: url) else { return }
        if let refreshCookie = cookies.first(where: { $0.name == "refreshToken" }),
           let data = refreshCookie.value.data(using: .utf8) {
            KeychainHelper.save(data, for: refreshTokenKey)
        }
    }

    private struct ErrorResponse: Decodable {
        let detail: String?
        let message: String?
    }
}
