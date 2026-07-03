//
//  SearchView.swift
//  Apexbeat
//

import SwiftUI

private enum SearchScope: String, CaseIterable, Identifiable {
    case all = "All"
    case lessons = "Lessons"
    case quizzes = "Quizzes"
    case exams = "Exams"

    var id: String { rawValue }
}

@MainActor
struct SearchView: View {
    @Environment(TopicService.self) private var topicService
    @Environment(ExamPaperService.self) private var examService

    @State private var searchText = ""
    @State private var scope: SearchScope = .all
    @State private var lessons: [Lesson] = []
    @State private var papers: [ExamPaper] = []
    @State private var isLoading = false
    @State private var hasSearched = false
    @State private var searchTask: Task<Void, Never>?
    @State private var navigationPath = NavigationPath()

    private let gridColumns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    private var quizzes: [Quiz] {
        lessons.map(Quiz.init(from:))
    }

    private var visibleLessons: [Lesson] {
        (scope == .all || scope == .lessons) ? lessons : []
    }

    private var visibleQuizzes: [Quiz] {
        (scope == .all || scope == .quizzes) ? quizzes : []
    }

    private var visiblePapers: [ExamPaper] {
        (scope == .all || scope == .exams) ? papers : []
    }

    private var hasAnyResults: Bool {
        !visibleLessons.isEmpty || !visibleQuizzes.isEmpty || !visiblePapers.isEmpty
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if hasSearched || isLoading {
                        Picker("Scope", selection: $scope) {
                            ForEach(SearchScope.allCases) { item in
                                Text(item.rawValue).tag(item)
                            }
                        }
                        .pickerStyle(.segmented)
                        .padding(.horizontal)
                    }

                    contentBody
                }
                .padding(.top, 8)
                .padding(.bottom, 40)
            }
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Search lessons, quizzes, exams")
            .navigationDestination(for: Lesson.self) { lesson in
                LessonDetailView(lesson: lesson)
            }
            .navigationDestination(for: ExamPaper.self) { paper in
                ExamPaperDetailView(examPaper: paper)
            }
            .navigationDestination(for: Quiz.self) { quiz in
                QuizStartView(quiz: quiz, navigationPath: $navigationPath)
            }
            .onChange(of: searchText) { _, newValue in
                handleQueryChange(newValue)
            }
        }
    }

    @ViewBuilder
    private var contentBody: some View {
        if searchText.trimmingCharacters(in: .whitespaces).isEmpty {
            ContentUnavailableView(
                "Search Apexbeat",
                systemImage: "magnifyingglass",
                description: Text("Find lessons, quizzes, and exam papers.")
            )
            .padding(.top, 60)
        } else if isLoading && !hasAnyResults {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.top, 60)
        } else if hasSearched && !hasAnyResults {
            ContentUnavailableView.search(text: searchText)
                .padding(.top, 40)
        } else {
            resultsSections
        }
    }

    private var resultsSections: some View {
        VStack(alignment: .leading, spacing: 28) {
            if !visibleLessons.isEmpty {
                sectionHeader(title: "Lessons", count: visibleLessons.count)
                VStack(spacing: 12) {
                    ForEach(visibleLessons) { lesson in
                        NavigationLink(value: lesson) {
                            LessonCard(lesson: lesson, style: .expanded)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }

            if !visibleQuizzes.isEmpty {
                sectionHeader(title: "Quizzes", count: visibleQuizzes.count)
                VStack(spacing: 12) {
                    ForEach(visibleQuizzes) { quiz in
                        NavigationLink(value: quiz) {
                            QuizCard(quiz: quiz, style: .expanded)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }

            if !visiblePapers.isEmpty {
                sectionHeader(title: "Exam Papers", count: visiblePapers.count)
                LazyVGrid(columns: gridColumns, spacing: 14) {
                    ForEach(visiblePapers) { paper in
                        NavigationLink(value: paper) {
                            ExamPaperCard(examPaper: paper)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
        }
    }

    private func sectionHeader(title: String, count: Int) -> some View {
        HStack {
            Text(title)
                .font(.title3.bold())
            Spacer()
            Text("\(count)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal)
    }

    private func handleQueryChange(_ newValue: String) {
        searchTask?.cancel()
        let query = newValue.trimmingCharacters(in: .whitespaces)
        if query.isEmpty {
            lessons = []
            papers = []
            hasSearched = false
            isLoading = false
            return
        }
        isLoading = true
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            await performSearch(query: query)
        }
    }

    private func performSearch(query: String) async {
        async let lessonResults = topicService.searchTopics(query: query)
        async let paperResults = examService.searchPapers(query: query)
        let (foundLessons, foundPapers) = await (lessonResults, paperResults)
        guard !Task.isCancelled else { return }
        lessons = foundLessons
        papers = foundPapers
        isLoading = false
        hasSearched = true
    }
}

#Preview {
    SearchView()
        .environment(TopicService())
        .environment(ExamPaperService())
}
