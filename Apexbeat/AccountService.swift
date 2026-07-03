//
//  AccountService.swift
//  Apexbeat
//

import Foundation

@MainActor
protocol AccountServicing {
    func deleteAccount() async throws
}

@MainActor
final class AccountService: AccountServicing {
    func deleteAccount() async throws {
        struct EmptyResponse: Decodable {}
        let _: EmptyResponse = try await APIClient.request(
            "DELETE",
            path: "/api/user/me",
            authenticated: true
        )
    }
}
