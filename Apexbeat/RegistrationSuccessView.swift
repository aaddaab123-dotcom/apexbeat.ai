//
//  RegistrationSuccessView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 25/03/2026.
//

import SwiftUI

struct RegistrationSuccessView: View {
    var userName: String = "User"

    @Environment(\.dismiss) private var dismiss
    @State private var navigateToLogin = false

    var body: some View {
        VStack(spacing: 0) {
            // Logo
            Image("apexbeat-sm-color")
                .resizable()
                .scaledToFit()
                .frame(height: 36)
                .padding(.top, 60)

            // Header
            VStack(spacing: 8) {
                Text("Account created!")
                    .font(.largeTitle.bold())

                Text("Welcome to Apexbeat, \(userName).")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 16)

            Spacer()

            // Success image
            Image("apex-sucess")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 280)

            Spacer()

            // Redirecting indicator
            HStack(spacing: 12) {
                ProgressView()
                Text("Redirecting you to the login...")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom, 60)
        }
        .frame(maxWidth: .infinity)
        .navigationBarBackButtonHidden(true)
        .task {
            try? await Task.sleep(for: .seconds(3))
            navigateToLogin = true
        }
        .navigationDestination(isPresented: $navigateToLogin) {
            LoginView()
                .navigationBarBackButtonHidden(true)
        }
    }
}

#Preview {
    NavigationStack {
        RegistrationSuccessView(userName: "Farwa")
    }
    .environment(AuthManager())
}
