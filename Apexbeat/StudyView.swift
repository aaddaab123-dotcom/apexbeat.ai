//
//  StudyView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 25/03/2026.
//

import SwiftUI

struct StudyView: View {
    @Environment(TopicService.self) private var topicService
    @State private var searchText = ""
    @State private var modeSelection = StudyModeSelection()
    @State private var showModeSelector = false
    @State private var searchTask: Task<Void, Never>?

    private var filteredLessons: [Lesson] {
        topicService.allTopics.filter { lesson in
            let matchesSearch = searchText.isEmpty ||
                lesson.title.localizedCaseInsensitiveContains(searchText) ||
                lesson.subject.localizedCaseInsensitiveContains(searchText)

            // In modular mode the API already returns the topics scoped to the
            // selected module — the topic's `subject` here is "Pathology" etc.,
            // not the module name, so a name-contains filter would zero out
            // every row. Trust the server-side scoping instead.
            let matchesMode: Bool
            if modeSelection.mode == .modular {
                matchesMode = true
            } else if let moduleName = modeSelection.moduleName {
                matchesMode = lesson.subject.localizedCaseInsensitiveContains(moduleName)
            } else {
                matchesMode = true
            }

            return matchesSearch && matchesMode
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    recentTopicsSection
                    searchSection
                    lessonListSection
                }
                .padding(.bottom, 40)
            }
            .navigationTitle("Study")
            .appToolbar()
            .fullScreenCover(isPresented: $showModeSelector) {
                StudyModeSelector(selection: $modeSelection, isPresented: $showModeSelector)
                    .presentationBackground(.clear)
                    .background(ClearBackground())
            }
            .task {
                if topicService.allTopics.isEmpty {
                    await topicService.fetchTopics()
                }
                if topicService.recentTopics.isEmpty {
                    await topicService.fetchRecentTopics()
                }
            }
            .onChange(of: searchText) { _, newValue in
                searchTask?.cancel()
                searchTask = Task {
                    try? await Task.sleep(for: .milliseconds(400))
                    guard !Task.isCancelled else { return }
                    if newValue.isEmpty {
                        await fetchForCurrentMode()
                    } else {
                        await topicService.fetchTopics(search: newValue)
                    }
                }
            }
            .onChange(of: modeSelection) { _, _ in
                Task { await fetchForCurrentMode() }
            }
        }
    }

    private func fetchForCurrentMode() async {
        switch modeSelection.mode {
        case .modular:
            if let moduleId = modeSelection.moduleId {
                await topicService.fetchModularTopics(moduleId: moduleId)
            } else {
                await topicService.fetchTopics()
            }
        case .subjectWise:
            if let subject = modeSelection.subjectName {
                await topicService.fetchTopics(subject: subject)
            } else {
                await topicService.fetchTopics()
            }
        }
    }

    // MARK: - Recent Topics

    private var recentTopicsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent Topics")
                    .font(.title2.bold())

                Spacer()

                StudyModeBadge(selection: modeSelection) {
                    showModeSelector = true
                }
            }
            .padding(.horizontal)

            if topicService.recentTopics.isEmpty && topicService.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(topicService.recentTopics) { lesson in
                            NavigationLink {
                                LessonDetailView(lesson: lesson)
                            } label: {
                                LessonCard(lesson: lesson, style: .compact)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                }
            }
        }
    }

    // MARK: - Search Section

    private var searchSection: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search topics...", text: $searchText)
            }
            .padding(10)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 10))

            if !searchText.isEmpty {
                Button("Cancel") {
                    searchText = ""
                }
                .font(.subheadline)
            }
        }
        .padding(.horizontal)
    }

    // MARK: - Lesson List

    private var lessonListSection: some View {
        VStack(spacing: 14) {
            if topicService.isLoading && topicService.allTopics.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
            } else if filteredLessons.isEmpty {
                ContentUnavailableView.search(text: searchText)
            } else {
                ForEach(filteredLessons) { lesson in
                    NavigationLink {
                        LessonDetailView(lesson: lesson)
                    } label: {
                        LessonCard(lesson: lesson, style: .expanded)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal)
    }
}

#Preview {
    StudyView()
        .environment(TopicService())
}
