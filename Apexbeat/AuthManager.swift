//
//  AuthManager.swift
//  Apexbeat
//

import Foundation

@Observable
@MainActor
class AuthManager {
    var isAuthenticated = false
    var isLoading = false
    var errorMessage: String?

    init() {
        isAuthenticated = KeychainHelper.read(for: APIClient.accessTokenKey) != nil
    }

    // MARK: - Login

    private struct LoginRequest: Encodable {
        let username: String
        let password: String
    }

    struct User: Codable {
        let id: String
        let username: String
        let fullName: String
        let officialEmail: String
        let subscriptionPlan: String
        let isOnTrial: Bool
    }

    private struct LoginResponse: Decodable {
        let accessToken: String
        let message: String
        let user: User

        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case message
            case user
        }
    }

    var currentUser: User?

    func login(username: String, password: String) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let body = try JSONEncoder().encode(LoginRequest(username: username, password: password))
            let response: LoginResponse = try await APIClient.request("POST", path: "/auth/login", body: body)
            if let tokenData = response.accessToken.data(using: .utf8) {
                KeychainHelper.save(tokenData, for: APIClient.accessTokenKey)
            }
            currentUser = response.user
            isAuthenticated = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Signup (Direct, no OTP)

    struct PendingSignup {
        var email: String
        var password: String
        var fullName: String
        var country: String
        var stateOrProvince: String
        var city: String
        var medicalCollege: String
        var phoneNo: String
        var studyYear: Int
    }

    var pendingSignup: PendingSignup?

    private struct SignupDirectRequest: Encodable {
        let officialEmail: String
        let password: String
        let country: String
        let stateOrProvince: String
        let city: String
        let phoneNo: String
        let fullName: String?
        let medicalCollege: String?
        let studyYear: Int?
    }

    private struct SignupResponse: Decodable {
        let accessToken: String
        let refreshToken: String?
        let message: String?
        let user: User

        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case refreshToken = "refresh_token"
            case message
            case user
        }
    }

    func signupDirect() async -> Bool {
        guard let signup = pendingSignup else {
            errorMessage = "No signup in progress"
            return false
        }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let body = try JSONEncoder().encode(SignupDirectRequest(
                officialEmail: signup.email,
                password: signup.password,
                country: signup.country,
                stateOrProvince: signup.stateOrProvince,
                city: signup.city,
                phoneNo: signup.phoneNo,
                fullName: signup.fullName.isEmpty ? nil : signup.fullName,
                medicalCollege: signup.medicalCollege.isEmpty ? nil : signup.medicalCollege,
                studyYear: signup.studyYear == 0 ? nil : signup.studyYear
            ))
            let response: SignupResponse = try await APIClient.request(
                "POST",
                path: "/auth/signup-direct",
                body: body
            )

            if let tokenData = response.accessToken.data(using: .utf8) {
                KeychainHelper.save(tokenData, for: APIClient.accessTokenKey)
            }
            if let refresh = response.refreshToken,
               let refreshData = refresh.data(using: .utf8) {
                KeychainHelper.save(refreshData, for: APIClient.refreshTokenKey)
            }
            currentUser = response.user
            isAuthenticated = true
            pendingSignup = nil
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    // MARK: - Password Reset

    private struct SendPasswordResetOtpRequest: Encodable {
        let email: String
    }

    private struct SendPasswordResetOtpResponse: Decodable {
        let message: String?
        let resetId: String
    }

    private struct VerifyPasswordResetOtpRequest: Encodable {
        let resetId: String
        let otp: String
    }

    private struct ResetPasswordRequest: Encodable {
        let resetId: String
        let newPassword: String
        let confirmPassword: String
    }

    private struct SimpleMessageResponse: Decodable {
        let message: String?
    }

    /// Requests a password-reset OTP for the given email.
    /// Returns the server-issued `resetId` on success, which must be supplied
    /// to `verifyPasswordResetOtp` and `resetPassword`.
    func sendPasswordResetOtp(email: String) async -> String? {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let body = try JSONEncoder().encode(SendPasswordResetOtpRequest(email: email))
            let response: SendPasswordResetOtpResponse = try await APIClient.request(
                "POST",
                path: "/auth/send-password-reset-otp",
                body: body
            )
            return response.resetId
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func verifyPasswordResetOtp(resetId: String, otp: String) async -> Bool {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let body = try JSONEncoder().encode(VerifyPasswordResetOtpRequest(resetId: resetId, otp: otp))
            let _: SimpleMessageResponse = try await APIClient.request(
                "POST",
                path: "/auth/verify-password-reset-otp",
                body: body
            )
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func resetPassword(resetId: String, newPassword: String, confirmPassword: String) async -> Bool {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let body = try JSONEncoder().encode(ResetPasswordRequest(
                resetId: resetId,
                newPassword: newPassword,
                confirmPassword: confirmPassword
            ))
            let _: SimpleMessageResponse = try await APIClient.request(
                "POST",
                path: "/auth/reset-password",
                body: body
            )
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    // MARK: - Logout

    func logout() {
        KeychainHelper.delete(for: APIClient.accessTokenKey)
        KeychainHelper.delete(for: APIClient.refreshTokenKey)
        currentUser = nil
        isAuthenticated = false
        errorMessage = nil
    }

    /// Wipes all local session state after account deletion.
    /// Extends `logout()` with caches/cookies that survive a normal sign-out
    /// so a deleted account cannot leak data into the next sign-in.
    func eraseLocalSession() {
        logout()
        URLCache.shared.removeAllCachedResponses()
        if let cookies = HTTPCookieStorage.shared.cookies {
            for cookie in cookies {
                HTTPCookieStorage.shared.deleteCookie(cookie)
            }
        }
        pendingSignup = nil
    }
}
