//
//  PracticeView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 26/03/2026.
//

import SwiftUI

struct PracticeView: View {
    @Environment(TopicService.self) private var topicService
    @State private var searchText = ""
    @State private var selectedModules: Set<String> = []
    @State private var navigationPath = NavigationPath()
    @State private var searchTask: Task<Void, Never>?

    private var allQuizzes: [Quiz] {
        topicService.allTopics.map(Quiz.init(from:))
    }

    private var recentQuizzes: [Quiz] {
        topicService.recentTopics.map(Quiz.init(from:))
    }

    private var modules: [String] {
        topicService.subjects
    }

    private var filteredQuizzes: [Quiz] {
        allQuizzes.filter { quiz in
            let matchesSearch = searchText.isEmpty ||
                quiz.title.localizedCaseInsensitiveContains(searchText) ||
                quiz.tags.contains { $0.localizedCaseInsensitiveContains(searchText) }

            let matchesModule = selectedModules.isEmpty ||
                quiz.tags.contains { selectedModules.contains($0) }

            return matchesSearch && matchesModule
        }
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    realtimeMcqCard
                    recentQuizzesSection
                    modulesSection
                    quizListSection
                }
                .padding(.bottom, 40)
            }
            .navigationTitle("Practice")
            .appToolbar()
            .searchable(text: $searchText, prompt: "Search quizzes")
            .navigationDestination(for: Quiz.self) { quiz in
                QuizStartView(quiz: quiz, navigationPath: $navigationPath)
            }
            .navigationDestination(for: RealtimeMcqRoute.self) { route in
                RealtimeMcqView(topicContext: route.topicContext)
            }
            .task {
                if topicService.recentTopics.isEmpty {
                    await topicService.fetchRecentTopics()
                }
                if topicService.allTopics.isEmpty {
                    await topicService.fetchTopics()
                }
                if topicService.subjects.isEmpty {
                    await topicService.fetchSubjects()
                }
            }
            .onChange(of: searchText) { _, newValue in
                searchTask?.cancel()
                searchTask = Task {
                    try? await Task.sleep(for: .milliseconds(400))
                    guard !Task.isCancelled else { return }
                    if newValue.isEmpty {
                        await topicService.fetchTopics()
                    } else {
                        await topicService.fetchTopics(search: newValue)
                    }
                }
            }
        }
    }

    // MARK: - Realtime MCQs

    private var realtimeMcqCard: some View {
        Button {
            navigationPath.append(RealtimeMcqRoute())
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "bolt.fill")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(.white.opacity(0.2))
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 4) {
                    Text("Realtime MCQs")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("AI-generated questions on any topic, instantly")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.9))
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .padding()
            .background(
                LinearGradient(
                    colors: [Color.accentColor, Color.accentColor.opacity(0.7)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .padding(.horizontal)
    }

    // MARK: - Recent Quizzes

    private var recentQuizzesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent Quizzes")
                .font(.title2.bold())
                .padding(.horizontal)

            if recentQuizzes.isEmpty && topicService.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(recentQuizzes) { quiz in
                            Button {
                                navigationPath.append(quiz)
                            } label: {
                                QuizCard(quiz: quiz, style: .compact)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
    }

    // MARK: - Modules Section

    private var modulesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Modules")
                .font(.title2.bold())
                .padding(.horizontal)

            if modules.isEmpty {
                Text("No modules available")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(modules, id: \.self) { module in
                            ModuleChip(
                                title: module,
                                isSelected: selectedModules.contains(module)
                            ) {
                                if selectedModules.contains(module) {
                                    selectedModules.remove(module)
                                } else {
                                    selectedModules.insert(module)
                                }
                            }
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
    }

    // MARK: - Quiz List

    private var quizListSection: some View {
        VStack(spacing: 14) {
            if topicService.isLoading && allQuizzes.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
            } else if filteredQuizzes.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else {
                ForEach(filteredQuizzes) { quiz in
                    Button {
                        navigationPath.append(quiz)
                    } label: {
                        QuizCard(quiz: quiz, style: .expanded)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal)
    }
}

#Preview {
    PracticeView()
        .environment(TopicService())
}
