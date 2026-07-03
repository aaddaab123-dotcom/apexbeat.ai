//
//  AIDrawerView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 28/03/2026.
//

import SwiftUI

// MARK: - Message Model

private struct AIMessage: Identifiable {
    let id = UUID()
    let content: String
    let isUser: Bool

    var attributedContent: AttributedString {
        if let attr = try? AttributedString(
            markdown: content,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return attr
        }
        return AttributedString(content)
    }
}

// MARK: - Assistant Mode

/// Reasoning depth for the AI assistant, sent to the backend as message metadata.
enum AIAssistantMode: String, CaseIterable, Identifiable {
    case simple
    case standard
    case deep

    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var subtitle: String { "\(label) mode" }
}

// MARK: - AI Drawer View

struct AIDrawerView: View {
    var topicContext: String? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var aiService = AIAssistantService()
    @State private var messageText = ""
    @State private var showHistory = false
    @State private var mode: AIAssistantMode = .simple
    @State private var hasSeededContext = false
    @State private var messages: [AIMessage] = [
        AIMessage(content: "Hi! I'm your Apexbeat AI assistant. Ask me anything about your studies, and I'll help you understand complex topics.", isUser: false),
    ]

    private static let greetingMessage = AIMessage(
        content: "Hi! I'm your Apexbeat AI assistant. Ask me anything about your studies, and I'll help you understand complex topics.",
        isUser: false
    )

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let topic = topicContext, !topic.isEmpty {
                    topicPill(topic)
                }

                modeSelector

                // Messages
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ForEach(messages) { message in
                                messageBubble(message)
                            }
                        }
                        .padding()
                    }
                    .onChange(of: messages.count) {
                        if let last = messages.last {
                            withAnimation {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }

                Divider()

                // Input bar
                inputBar
            }
            .navigationTitle("AI Assistant")
            .navigationSubtitle(mode.subtitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button {
                            startNewChat()
                        } label: {
                            Label("New Chat", systemImage: "square.and.pencil")
                        }
                        Button {
                            showHistory = true
                        } label: {
                            Label("Chat History", systemImage: "clock.arrow.circlepath")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .alert("Error", isPresented: Binding(
            get: { aiService.errorMessage != nil && !showHistory },
            set: { if !$0 { aiService.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(aiService.errorMessage ?? "")
        }
        .sheet(isPresented: $showHistory) {
            AIChatHistoryView(service: aiService) { chatId in
                Task { await loadChat(id: chatId) }
            }
        }
    }

    // MARK: - Mode Selector

    private var modeSelector: some View {
        HStack(spacing: 8) {
            Text("Mode:")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            ForEach(AIAssistantMode.allCases) { option in
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { mode = option }
                } label: {
                    Text(option.label)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(mode == option ? .white : .primary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(
                            mode == option
                                ? AnyShapeStyle(Color.accentColor)
                                : AnyShapeStyle(Color(.secondarySystemGroupedBackground))
                        )
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
    }

    // MARK: - Message Bubble

    private func messageBubble(_ message: AIMessage) -> some View {
        HStack(alignment: .top, spacing: 10) {
            if message.isUser {
                Spacer(minLength: 48)
            } else {
                Image(systemName: "sparkles")
                    .font(.caption)
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(
                        LinearGradient(
                            colors: [Color.accentColor, Color.accentColor.opacity(0.7)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(Circle())
            }

            Text(message.attributedContent)
                .font(.subheadline)
                .textSelection(.enabled)
                .padding(.vertical, 10)
                .padding(.horizontal, 14)
                .background(
                    message.isUser
                        ? AnyShapeStyle(Color.accentColor)
                        : AnyShapeStyle(Color(.secondarySystemGroupedBackground))
                )
                .foregroundStyle(message.isUser ? .white : .primary)
                .clipShape(
                    UnevenRoundedRectangle(
                        topLeadingRadius: message.isUser ? 18 : 6,
                        bottomLeadingRadius: 18,
                        bottomTrailingRadius: message.isUser ? 6 : 18,
                        topTrailingRadius: 18
                    )
                )

            if !message.isUser {
                Spacer(minLength: 48)
            }
        }
        .id(message.id)
    }

    // MARK: - Input Bar

    private var inputBar: some View {
        HStack(spacing: 12) {
            TextField("Ask anything...", text: $messageText, axis: .vertical)
                .lineLimit(1...4)
                .padding(10)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 20))

            Button {
                sendMessage()
            } label: {
                if aiService.isSending {
                    ProgressView()
                        .frame(width: 28, height: 28)
                } else {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title2)
                        .foregroundStyle(messageText.trimmingCharacters(in: .whitespaces).isEmpty
                            ? Color(.tertiaryLabel)
                            : Color("AccentColor"))
                }
            }
            .disabled(messageText.trimmingCharacters(in: .whitespaces).isEmpty || aiService.isSending)
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
    }

    // MARK: - Send Message

    private func sendMessage() {
        let text = messageText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }

        messages.append(AIMessage(content: text, isUser: true))
        messageText = ""

        let payload: String
        if let topic = topicContext, !topic.isEmpty, !hasSeededContext {
            payload = "I'm currently studying the topic \"\(topic)\". Please keep this context in mind for our conversation.\n\n\(text)"
            hasSeededContext = true
        } else {
            payload = text
        }

        Task {
            if let reply = await aiService.sendMessage(payload, metadata: ["mode": mode.rawValue]) {
                messages.append(AIMessage(content: reply, isUser: false))
            }
        }
    }

    private func startNewChat() {
        aiService.startNewChat()
        messages = [Self.greetingMessage]
        hasSeededContext = false
    }

    private func loadChat(id: String) async {
        guard let loaded = await aiService.loadChat(id: id) else { return }
        messages = loaded.map { AIMessage(content: $0.content, isUser: $0.isUser) }
        // Loaded chat already has its own context — don't re-seed.
        hasSeededContext = true
    }

    private func topicPill(_ topic: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "book.closed.fill")
                .font(.caption)
            Text("Studying: \(topic)")
                .font(.caption.weight(.medium))
                .lineLimit(1)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            LinearGradient(
                colors: [Color.accentColor, Color.accentColor.opacity(0.7)],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .clipShape(Capsule())
        .padding(.horizontal)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Chat History View

struct AIChatHistoryView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var service: AIAssistantService
    var onSelect: (String) -> Void

    var body: some View {
        NavigationStack {
            Group {
                if service.isLoadingHistory && service.chats.isEmpty {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if service.chats.isEmpty {
                    ContentUnavailableView(
                        "No chats yet",
                        systemImage: "bubble.left.and.bubble.right",
                        description: Text("Your past conversations will appear here.")
                    )
                } else {
                    List {
                        ForEach(service.chats) { chat in
                            Button {
                                onSelect(chat.id)
                                dismiss()
                            } label: {
                                chatRow(chat)
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(Color(.secondarySystemGroupedBackground))
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    Task { await service.deleteChat(id: chat.id) }
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("Chat History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .task {
            await service.fetchChats()
        }
        .aiErrorAlert(service)
    }

    private func chatRow(_ chat: AIChatSummary) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.subheadline)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(
                    LinearGradient(
                        colors: [Color.accentColor, Color.accentColor.opacity(0.7)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 4) {
                Text(chat.displayTitle)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let preview = cleanPreview(chat.preview), !preview.isEmpty {
                    Text(preview)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                if let date = chat.relativeDate {
                    HStack(spacing: 4) {
                        Image(systemName: "clock")
                            .font(.caption2)
                        Text(date)
                            .font(.caption2)
                    }
                    .foregroundStyle(.tertiary)
                    .padding(.top, 2)
                }
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private func cleanPreview(_ raw: String?) -> String? {
        guard var s = raw else { return nil }
        s = s.replacingOccurrences(of: "#", with: "")
        s = s.replacingOccurrences(of: "*", with: "")
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? nil : s
    }
}

private extension View {
    func aiErrorAlert(_ service: AIAssistantService) -> some View {
        alert("Error", isPresented: Binding(
            get: { service.errorMessage != nil },
            set: { if !$0 { service.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(service.errorMessage ?? "")
        }
    }
}

#Preview {
    Text("Background")
        .sheet(isPresented: .constant(true)) {
            AIDrawerView()
        }
}
