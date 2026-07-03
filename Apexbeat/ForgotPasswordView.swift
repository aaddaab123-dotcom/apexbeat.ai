//
//  ForgotPasswordView.swift
//  Apexbeat
//

import SwiftUI

struct ForgotPasswordView: View {
    @Environment(AuthManager.self) private var authManager
    @Environment(\.dismiss) private var dismiss

    enum Step {
        case email, otp, newPassword, success
    }

    @State private var step: Step = .email
    @State private var email = ""
    @State private var otp = ""
    @State private var newPassword = ""
    @State private var confirmPassword = ""
    @State private var resetId: String?

    @FocusState private var focusedField: Field?

    private enum Field {
        case email, otp, newPassword, confirmPassword
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                header

                Group {
                    switch step {
                    case .email:        emailStep
                    case .otp:          otpStep
                    case .newPassword:  newPasswordStep
                    case .success:      successStep
                    }
                }
                .animation(.default, value: step)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
        .navigationBarTitleDisplayMode(.inline)
        .alert("Error", isPresented: Binding(
            get: { authManager.errorMessage != nil },
            set: { if !$0 { authManager.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(authManager.errorMessage ?? "")
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 12) {
            Image("apexbeat-sm-color")
                .resizable()
                .scaledToFit()
                .frame(height: 36)
                .padding(.top, 60)

            Text(titleForStep)
                .font(.largeTitle.bold())

            Text(subtitleForStep)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.bottom, 8)
    }

    private var titleForStep: String {
        switch step {
        case .email:        "Forgot password"
        case .otp:          "Enter code"
        case .newPassword:  "New password"
        case .success:      "Password updated"
        }
    }

    private var subtitleForStep: String {
        switch step {
        case .email:        "Enter the email associated with your account and we'll send you a verification code."
        case .otp:          "Enter the 6-digit code we sent to \(email)."
        case .newPassword:  "Choose a new password with at least 6 characters."
        case .success:      "You can now sign in with your new password."
        }
    }

    // MARK: - Email Step

    private var emailStep: some View {
        VStack(spacing: 16) {
            TextField("Email", text: $email)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($focusedField, equals: .email)
                .apexbeatTextField(
                    icon: "envelope",
                    isFocused: focusedField == .email
                )

            Button {
                Task {
                    if let id = await authManager.sendPasswordResetOtp(email: email) {
                        resetId = id
                        otp = ""
                        step = .otp
                        focusedField = .otp
                    }
                }
            } label: {
                if authManager.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                } else {
                    Text("Send code")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
            }
            .buttonStyle(.glassProminent)
            .disabled(email.isEmpty || authManager.isLoading)
        }
    }

    // MARK: - OTP Step

    private var otpStep: some View {
        VStack(spacing: 16) {
            TextField("Verification code", text: $otp)
                .textContentType(.oneTimeCode)
                .keyboardType(.numberPad)
                .focused($focusedField, equals: .otp)
                .apexbeatTextField(
                    icon: "number",
                    isFocused: focusedField == .otp
                )

            Button {
                guard let resetId else { return }
                Task {
                    if await authManager.verifyPasswordResetOtp(resetId: resetId, otp: otp) {
                        step = .newPassword
                        focusedField = .newPassword
                    }
                }
            } label: {
                if authManager.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                } else {
                    Text("Verify code")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
            }
            .buttonStyle(.glassProminent)
            .disabled(otp.isEmpty || resetId == nil || authManager.isLoading)

            HStack {
                Button("Resend code") {
                    Task {
                        if let id = await authManager.sendPasswordResetOtp(email: email) {
                            resetId = id
                        }
                    }
                }
                .font(.subheadline)
                .disabled(authManager.isLoading)

                Spacer()

                Button("Change email") {
                    step = .email
                    focusedField = .email
                }
                .font(.subheadline)
            }
        }
    }

    // MARK: - New Password Step

    private var newPasswordStep: some View {
        VStack(spacing: 16) {
            SecureField("New password", text: $newPassword)
                .textContentType(.newPassword)
                .focused($focusedField, equals: .newPassword)
                .apexbeatTextField(
                    icon: "lock",
                    helperText: "At least 6 characters",
                    isFocused: focusedField == .newPassword
                )

            SecureField("Confirm password", text: $confirmPassword)
                .textContentType(.newPassword)
                .focused($focusedField, equals: .confirmPassword)
                .apexbeatTextField(
                    icon: "lock.rotation",
                    isFocused: focusedField == .confirmPassword
                )

            if !confirmPassword.isEmpty && newPassword != confirmPassword {
                Text("Passwords do not match")
                    .font(.subheadline)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button {
                guard let resetId else { return }
                Task {
                    if await authManager.resetPassword(
                        resetId: resetId,
                        newPassword: newPassword,
                        confirmPassword: confirmPassword
                    ) {
                        step = .success
                    }
                }
            } label: {
                if authManager.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                } else {
                    Text("Reset password")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
            }
            .buttonStyle(.glassProminent)
            .disabled(!isNewPasswordReady || authManager.isLoading)
        }
    }

    private var isNewPasswordReady: Bool {
        newPassword.count >= 6 && newPassword == confirmPassword && resetId != nil
    }

    // MARK: - Success Step

    private var successStep: some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.seal.fill")
                .resizable()
                .scaledToFit()
                .frame(width: 96, height: 96)
                .foregroundStyle(Color.accentColor)
                .padding(.top, 16)

            Button {
                dismiss()
            } label: {
                Text("Back to login")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.glassProminent)
        }
    }
}

#Preview("Email") {
    NavigationStack {
        ForgotPasswordView()
            .environment(AuthManager())
    }
}
