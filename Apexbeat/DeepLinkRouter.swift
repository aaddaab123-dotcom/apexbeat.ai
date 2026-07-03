//
//  DeepLinkRouter.swift
//  Apexbeat
//

import Foundation

enum AuthDeepLink: Hashable {
    case register
    case forgotPassword
}

enum DeepLinkRouter {
    private static let supportedHosts: Set<String> = [
        "apexbeat.ai",
        "www.apexbeat.ai",
    ]

    static func tab(for url: URL) -> AppTab? {
        guard isSupported(url) else { return nil }

        switch normalizedPath(for: url) {
        case "", "home", "dashboard":
            return .dashboard
        case "study":
            return .study
        case "practice":
            return .practice
        case "exams":
            return .exams
        case "search":
            return .search
        default:
            return nil
        }
    }

    static func authRoute(for url: URL) -> AuthDeepLink? {
        guard isSupported(url) else { return nil }

        switch normalizedPath(for: url) {
        case "register", "signup", "sign-up":
            return .register
        case "forgot-password", "reset-password":
            return .forgotPassword
        default:
            return nil
        }
    }

    private static func isSupported(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return supportedHosts.contains(host)
    }

    private static func normalizedPath(for url: URL) -> String {
        url.path
            .lowercased()
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
}
