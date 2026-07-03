//
//  PaywallView.swift
//  Apexbeat
//

import StoreKit
import SwiftUI

private struct PlanFeature: Identifiable {
    let id = UUID()
    let text: String
    let included: Bool
}

private struct PlanContent {
    let plan: SubscriptionPlan
    let title: String
    let subtitle: String
    let features: [PlanFeature]
    let isHighlighted: Bool
}

private let liteContent = PlanContent(
    plan: .lite,
    title: "Lite",
    subtitle: "Get started with the essentials",
    features: [
        PlanFeature(text: "Limited Summaries", included: true),
        PlanFeature(text: "Limited Flash Cards", included: true),
        PlanFeature(text: "Limited Mind Maps", included: true),
        PlanFeature(text: "Limited MCQs", included: true),
        PlanFeature(text: "Basic Adaptive Learning", included: true),
        PlanFeature(text: "Limited Audio Podcast", included: true),
        PlanFeature(text: "Limited Exam Papers", included: true),
        PlanFeature(text: "AI Chatbot (capped)", included: true),
        PlanFeature(text: "Personal Notes", included: true),
        PlanFeature(text: "Great for trying the platform", included: true),
    ],
    isHighlighted: false
)

private let proContent = PlanContent(
    plan: .pro,
    title: "Pro",
    subtitle: "Complete access to all features",
    features: [
        PlanFeature(text: "All major features included", included: true),
        PlanFeature(text: "Unlimited Summaries", included: true),
        PlanFeature(text: "Unlimited Flash Cards", included: true),
        PlanFeature(text: "Unlimited Mind Maps", included: true),
        PlanFeature(text: "Unlimited MCQs", included: true),
        PlanFeature(text: "Unlimited Adaptive Learning", included: true),
        PlanFeature(text: "Unlimited Audio Podcast", included: true),
        PlanFeature(text: "Unlimited Exam Papers", included: true),
        PlanFeature(text: "Unlimited AI Chatbot", included: true),
        PlanFeature(text: "Unlimited Personal Notes", included: true),
        PlanFeature(text: "This is the full-feature premium plan", included: true),
    ],
    isHighlighted: true
)

struct PaywallView: View {
    @Environment(SubscriptionStore.self) private var store
    @Environment(AuthManager.self) private var authManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    header

                    if store.productsUnavailable {
                        Text("Plans unavailable right now. Please try again later.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 32)
                    } else {
                        planCard(content: proContent)
                        planCard(content: liteContent)
                    }

                    if let error = store.purchaseError {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }

                    footerLinks

                    Spacer(minLength: 24)
                }
                .padding(.vertical, 16)
            }
            .navigationTitle("Upgrade")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
            .task {
                if store.products.isEmpty {
                    await store.loadProducts()
                }
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 8) {
            Image(systemName: "sparkles")
                .font(.system(size: 36))
                .foregroundStyle(Color("AccentColor"))
            Text("Unlock Apexbeat")
                .font(.title2.bold())
            Text("Choose a plan to access premium features")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal)
    }

    // MARK: - Plan card

    @ViewBuilder
    private func planCard(content: PlanContent) -> some View {
        let product = store.product(for: content.plan)
        let isCurrent = store.currentPlan == content.plan

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(content.title)
                    .font(.title.bold())
                Spacer()
                if content.isHighlighted {
                    Text("Most Popular")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color("AccentColor").opacity(0.15))
                        .foregroundStyle(Color("AccentColor"))
                        .clipShape(Capsule())
                }
            }

            Text(content.subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let product {
                    Text(product.displayPrice)
                        .font(.system(size: 32, weight: .bold))
                    Text("/ month")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    Text("—")
                        .font(.system(size: 32, weight: .bold))
                        .redacted(reason: .placeholder)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                ForEach(content.features) { feature in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color("AccentColor"))
                        Text(feature.text)
                            .font(.subheadline)
                        Spacer()
                    }
                }
            }
            .padding(.top, 4)

            Button {
                guard let product else { return }
                let token = authManager.currentUser.map {
                    SubscriptionStore.appAccountToken(forUserID: $0.id)
                }
                Task {
                    let success = await store.purchase(product, appAccountToken: token)
                    if success { dismiss() }
                }
            } label: {
                if store.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                } else if isCurrent {
                    Text("Current Plan")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                } else {
                    Text("Subscribe")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
            }
            .buttonStyle(content.isHighlighted ? AnyButtonStyle(.glassProminent) : AnyButtonStyle(.glass))
            .disabled(product == nil || isCurrent || store.isLoading)
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.systemGray6))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(content.isHighlighted ? Color("AccentColor") : Color.clear, lineWidth: 2)
        )
        .padding(.horizontal)
    }

    // MARK: - Footer

    private var footerLinks: some View {
        VStack(spacing: 12) {
            Button("Restore Purchases") {
                Task { await store.restorePurchases() }
            }
            .font(.subheadline)

            HStack(spacing: 16) {
                Link("Terms of Use", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                Text("·")
                    .foregroundStyle(.secondary)
                Link("Privacy Policy", destination: URL(string: "https://apexbeat.ai/privacy")!)
            }
            .font(.footnote)

            Text("Subscriptions auto-renew unless cancelled at least 24 hours before the end of the current period. Manage in your Apple ID Settings.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Text(.init("By subscribing, you agree to our [Privacy Policy](https://apexbeat.ai/privacy) and [Terms of Use](https://www.apple.com/legal/internet-services/itunes/dev/stdeula/)."))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .tint(.secondary)
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
        }
        .padding(.top, 8)
    }
}

// Tiny wrapper so we can switch buttonStyle inline.
private struct AnyButtonStyle: ButtonStyle {
    enum Kind { case glass, glassProminent }
    let kind: Kind

    init(_ kind: Kind) { self.kind = kind }

    func makeBody(configuration: Configuration) -> some View {
        switch kind {
        case .glass:
            AnyView(
                configuration.label
                    .padding(.horizontal)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
                    .opacity(configuration.isPressed ? 0.85 : 1)
            )
        case .glassProminent:
            AnyView(
                configuration.label
                    .foregroundStyle(.white)
                    .padding(.horizontal)
                    .background(Color("AccentColor"), in: RoundedRectangle(cornerRadius: 14))
                    .opacity(configuration.isPressed ? 0.85 : 1)
            )
        }
    }
}

// MARK: - Upgrade Banner

struct UpgradeBanner: View {
    @Environment(SubscriptionStore.self) private var store
    @State private var showPaywall = false

    var body: some View {
        if !store.hasActiveSubscription {
            Button {
                showPaywall = true
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "sparkles")
                        .font(.title2)
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(
                            LinearGradient(
                                colors: [Color("AccentColor"), Color("AccentColor").opacity(0.7)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: RoundedRectangle(cornerRadius: 12)
                        )

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Upgrade to Pro")
                            .font(.headline)
                        Text("Unlock unlimited summaries, MCQs, AI chat & more")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color(.systemGray6))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color("AccentColor").opacity(0.3), lineWidth: 1)
                )
                .padding(.horizontal)
            }
            .buttonStyle(.plain)
            .sheet(isPresented: $showPaywall) {
                PaywallView()
            }
        }
    }
}

#Preview("Paywall") {
    PaywallView()
        .environment(SubscriptionStore())
}

#Preview("Banner") {
    UpgradeBanner()
        .environment(SubscriptionStore())
}
