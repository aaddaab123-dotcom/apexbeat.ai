//
//  RegisterView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 25/03/2026.
//

import SwiftUI

enum RegisterTab: String, CaseIterable {
    case about = "About"
    case details = "Details"
    case education = "Education"
}

struct RegisterView: View {
    @Environment(AuthManager.self) private var authManager
    var initialTab: RegisterTab = .about
    @State private var selectedTab: RegisterTab = .about
    @State private var showSuccess = false
    @FocusState private var focusedField: RegisterField?

    private enum RegisterField {
        case email, password, fullName, stateOrProvince, city, phone, referralCode
    }

    // About fields
    @State private var email = ""
    @State private var password = ""
    @State private var fullName = ""
    @State private var agreedToTerms = true

    // Details fields
    @State private var selectedCountry = ""
    @State private var stateOrProvince = ""
    @State private var city = ""
    @State private var phone = ""
    @State private var referralCode = ""

    private let countries: [(name: String, dialCode: String)] = [
        ("Pakistan", "+92"),
        ("United States", "+1"),
        ("United Kingdom", "+44"),
        ("Canada", "+1"),
        ("Australia", "+61"),
        ("India", "+91"),
        ("Germany", "+49"),
        ("France", "+33"),
        ("Saudi Arabia", "+966"),
        ("UAE", "+971"),
        ("China", "+86"),
        ("Japan", "+81"),
        ("South Korea", "+82"),
        ("Turkey", "+90"),
        ("Malaysia", "+60")
    ]

    private var dialCode: String {
        countries.first(where: { $0.name == selectedCountry })?.dialCode ?? ""
    }

    private var e164Phone: String {
        let digits = phone.filter(\.isNumber)
        guard !dialCode.isEmpty, !digits.isEmpty else { return digits }
        return "\(dialCode)\(digits)"
    }

    // Education fields
    @State private var selectedUniversity = ""
    @State private var selectedStudyYear: Int = 0

    private let universities = [
        "Beaconhouse National University",
        "LUMS",
        "NUST",
        "COMSATS",
        "FAST-NUCES",
        "UET Lahore",
        "Punjab University",
        "Aga Khan University",
        "IBA Karachi",
        "Other"
    ]

    private let studyYears: [(Int, String)] = [
        (1, "Year 1"), (2, "Year 2"), (3, "Year 3"), (4, "Year 4"), (5, "Year 5")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Logo and header
                VStack(spacing: 12) {
                    Image("apexbeat-sm-color")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 36)
                        .padding(.top, 60)

                    Text("Register")
                        .font(.largeTitle.bold())

                    Text("Sign up and start learning")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                // Tab picker
                Picker("Step", selection: $selectedTab) {
                    ForEach(RegisterTab.allCases, id: \.self) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)

                // Tab content
                Group {
                    switch selectedTab {
                    case .about:    aboutTab
                    case .details:  detailsTab
                    case .education: educationTab
                    }
                }
                .animation(.default, value: selectedTab)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
        .onAppear {
            selectedTab = initialTab
        }
        .alert("Error", isPresented: Binding(
            get: { authManager.errorMessage != nil },
            set: { if !$0 { authManager.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(authManager.errorMessage ?? "")
        }
    }

    // MARK: - About Tab

    private var aboutTab: some View {
        VStack(spacing: 16) {
            TextField("Email", text: $email)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($focusedField, equals: .email)
                .apexbeatTextField(
                    icon: "envelope",
                    helperText: "Your email will be your username",
                    isFocused: focusedField == .email
                )

            SecureField("Password", text: $password)
                .textContentType(.newPassword)
                .focused($focusedField, equals: .password)
                .apexbeatTextField(
                    icon: "lock",
                    isFocused: focusedField == .password
                )

            TextField("Full name", text: $fullName)
                .textContentType(.name)
                .focused($focusedField, equals: .fullName)
                .apexbeatTextField(
                    icon: "person",
                    isFocused: focusedField == .fullName
                )

            Toggle("By continuing, I agree to accept the terms and conditions", isOn: $agreedToTerms)
                .font(.subheadline)
                .toggleStyle(.switch)

            // Continue button
            Button {
                withAnimation {
                    selectedTab = .details
                }
            } label: {
                Text("Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.glassProminent)

        }
    }

    // MARK: - Details Tab

    private var detailsTab: some View {
        VStack(spacing: 16) {
            // Country picker
            VStack(alignment: .leading, spacing: 6) {
                Picker(selection: $selectedCountry) {
                    Text("Select a country").tag("")
                    ForEach(countries, id: \.name) { country in
                        Text(country.name).tag(country.name)
                    }
                } label: {
                    HStack {
                        Image(systemName: "globe")
                            .foregroundStyle(.secondary)
                            .frame(width: 20)
                        Text(selectedCountry.isEmpty ? "Country (optional)" : selectedCountry)
                            .foregroundStyle(selectedCountry.isEmpty ? .secondary : .primary)
                        Spacer()
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.accentColor.opacity(0.3), lineWidth: 1)
                )

                Text("Your residential country (optional)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 4)
            }

            TextField("State / Province (optional)", text: $stateOrProvince)
                .textContentType(.addressState)
                .focused($focusedField, equals: .stateOrProvince)
                .apexbeatTextField(
                    icon: "map",
                    isFocused: focusedField == .stateOrProvince
                )

            TextField("City (optional)", text: $city)
                .textContentType(.addressCity)
                .focused($focusedField, equals: .city)
                .apexbeatTextField(
                    icon: "building.2",
                    isFocused: focusedField == .city
                )

            HStack(spacing: 8) {
                Text(dialCode.isEmpty ? "+—" : dialCode)
                    .font(.body)
                    .foregroundStyle(dialCode.isEmpty ? .secondary : .primary)
                    .frame(minWidth: 44, alignment: .leading)

                Divider()
                    .frame(height: 20)

                TextField("Phone number (optional)", text: $phone)
                    .textContentType(.telephoneNumber)
                    .keyboardType(.phonePad)
                    .focused($focusedField, equals: .phone)
                    .onChange(of: phone) { _, newValue in
                        let filtered = newValue.filter(\.isNumber)
                        if filtered != newValue { phone = filtered }
                    }
            }
            .apexbeatTextField(
                icon: "phone",
                helperText: phone.isEmpty ? "Optional" : (selectedCountry.isEmpty ? "Select a country for dial code" : nil),
                isFocused: focusedField == .phone
            )

            TextField("Referral Code", text: $referralCode)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.characters)
                .focused($focusedField, equals: .referralCode)
                .apexbeatTextField(
                    icon: "tag",
                    isFocused: focusedField == .referralCode
                )

            Spacer()

            // Continue button
            Button {
                withAnimation {
                    selectedTab = .education
                }
            } label: {
                Text("Continue")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.glassProminent)
        }
    }

    // MARK: - Education Tab

    private var educationTab: some View {
        VStack(spacing: 16) {
            // University picker
            VStack(alignment: .leading, spacing: 6) {
                Picker(selection: $selectedUniversity) {
                    Text("Select").tag("")
                    ForEach(universities, id: \.self) { uni in
                        Text(uni).tag(uni)
                    }
                } label: {
                    HStack {
                        Image(systemName: "building.columns")
                            .foregroundStyle(.secondary)
                            .frame(width: 20)
                        Text(selectedUniversity.isEmpty ? "University/College" : selectedUniversity)
                            .foregroundStyle(selectedUniversity.isEmpty ? .secondary : .primary)
                        Spacer()
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.accentColor.opacity(0.3), lineWidth: 1)
                )

                Text("Please select the institution you are currently in")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 4)
            }

            // Study year picker
            VStack(alignment: .leading, spacing: 6) {
                Picker(selection: $selectedStudyYear) {
                    Text("Select").tag(0)
                    ForEach(studyYears, id: \.0) { year in
                        Text(year.1).tag(year.0)
                    }
                } label: {
                    HStack {
                        Image(systemName: "calendar")
                            .foregroundStyle(.secondary)
                            .frame(width: 20)
                        Text(selectedStudyYear == 0 ? "Study year" : "Year \(selectedStudyYear)")
                            .foregroundStyle(selectedStudyYear == 0 ? .secondary : .primary)
                        Spacer()
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.accentColor.opacity(0.3), lineWidth: 1)
                )
            }

            Spacer()

            // Continue button
            Button {
                Task {
                    authManager.pendingSignup = AuthManager.PendingSignup(
                        email: email,
                        password: password,
                        fullName: fullName,
                        country: selectedCountry,
                        stateOrProvince: stateOrProvince,
                        city: city,
                        medicalCollege: selectedUniversity,
                        phoneNo: e164Phone,
                        studyYear: selectedStudyYear
                    )
                    if await authManager.signupDirect() {
                        showSuccess = true
                    }
                }
            } label: {
                if authManager.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                } else {
                    Text("Continue")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
            }
            .buttonStyle(.glassProminent)
            .disabled(authManager.isLoading || !isSignupReady)
            .navigationDestination(isPresented: $showSuccess) {
                RegistrationSuccessView(userName: fullName)
            }
        }
    }

    private var isSignupReady: Bool {
        !email.isEmpty && !password.isEmpty && !fullName.isEmpty
            && !selectedUniversity.isEmpty && selectedStudyYear != 0
            && agreedToTerms
    }

}

#Preview("About") {
    RegisterView()
        .environment(AuthManager())
}

#Preview("Details") {
    RegisterView(initialTab: .details)
        .environment(AuthManager())
}

#Preview("Education") {
    RegisterView(initialTab: .education)
        .environment(AuthManager())
}
