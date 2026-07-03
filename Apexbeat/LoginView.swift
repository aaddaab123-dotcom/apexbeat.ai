//
//  LoginView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 25/03/2026.
//

import SwiftUI

struct LoginView: View {
    @Environment(AuthManager.self) private var authManager
    @State private var username = ""
    @State private var password = ""
    @State private var rememberMe = true
    @FocusState private var focusedField: LoginField?

    private enum LoginField {
        case username, password
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                // Logo and header
                VStack(spacing: 12) {
                    Image("apexbeat-sm-color")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 36)
                        .padding(.top, 60)

                    Text("Login")
                        .font(.largeTitle.bold())

                    Text("Use your credentials to login and start learning!")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.bottom, 8)

                // Input fields
                VStack(spacing: 16) {
                    TextField("Username", text: $username)
                        .textContentType(.username)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .focused($focusedField, equals: .username)
                        .apexbeatTextField(
                            icon: "person",
                            helperText: "Your username or email",
                            isFocused: focusedField == .username
                        )

                    SecureField("Password", text: $password)
                        .textContentType(.password)
                        .focused($focusedField, equals: .password)
                        .apexbeatTextField(
                            icon: "lock",
                            isFocused: focusedField == .password
                        )
                }

                if let error = authManager.errorMessage {
                    Text(error)
                        .font(.subheadline)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                // Remember me
                HStack {
                    Toggle("Remember me", isOn: $rememberMe)
                        .font(.subheadline)
                }
                .toggleStyle(.switch)

                // Action buttons
                VStack(spacing: 16) {
                    Button {
                        Task {
                            await authManager.login(username: username, password: password)
                        }
                    } label: {
                        if authManager.isLoading {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                        } else {
                            Text("Login")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4)
                        }
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(username.isEmpty || password.isEmpty || authManager.isLoading)

                    // Forgot & Register
                    HStack {
                        NavigationLink("Forgot password?") {
                            ForgotPasswordView()
                        }
                        .font(.subheadline)
                        Spacer()
                        NavigationLink("Register") {
                            RegisterView()
                        }
                        .font(.subheadline)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
    }
}

#Preview {
    LoginView()
        .environment(AuthManager())
}
