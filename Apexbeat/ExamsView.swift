//
//  ExamsView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 26/03/2026.
//

import SwiftUI

struct ExamsView: View {
    @Environment(ExamPaperService.self) private var examService
    @State private var searchText = ""
    @State private var selectedModules: Set<String> = []
    @State private var navigationPath = NavigationPath()
    @State private var searchTask: Task<Void, Never>?

    private var availableModules: [String] {
        if !examService.subjects.isEmpty {
            return examService.subjects.sorted()
        }
        return Array(Set(examService.papers.map(\.module))).sorted()
    }

    private var filteredPapers: [ExamPaper] {
        examService.papers.filter { paper in
            let matchesSearch = searchText.isEmpty ||
                paper.title.localizedCaseInsensitiveContains(searchText) ||
                paper.module.localizedCaseInsensitiveContains(searchText)

            let matchesModule = selectedModules.isEmpty ||
                selectedModules.contains(paper.module)

            return matchesSearch && matchesModule
        }
    }

    private var groupedPapers: [(module: String, papers: [ExamPaper])] {
        let grouped = Dictionary(grouping: filteredPapers, by: \.module)
        return grouped
            .sorted { $0.key < $1.key }
            .map { (module: $0.key, papers: $0.value) }
    }

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    takeExamCard
                    modulesSection
                    contentSection
                }
                .padding(.bottom, 40)
            }
            .navigationTitle("Exam Papers")
            .appToolbar()
            .searchable(text: $searchText, prompt: "Search Cardiology, Histology")
            .navigationDestination(for: ExamPaper.self) { paper in
                ExamPaperDetailView(examPaper: paper)
            }
            .navigationDestination(for: TakeExamRoute.self) { _ in
                TakeExamView()
            }
            .task {
                if examService.papers.isEmpty {
                    await examService.fetchAllPapers()
                }
                if examService.subjects.isEmpty {
                    await examService.fetchSubjects()
                }
            }
            .onChange(of: searchText) { _, newValue in
                searchTask?.cancel()
                searchTask = Task {
                    try? await Task.sleep(for: .milliseconds(400))
                    guard !Task.isCancelled else { return }
                    if newValue.isEmpty {
                        await examService.fetchAllPapers()
                    } else {
                        await examService.search(query: newValue)
                    }
                }
            }
        }
    }

    // MARK: - Take Exam Entry

    private var takeExamCard: some View {
        Button {
            navigationPath.append(TakeExamRoute())
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "checklist")
                    .font(.title2)
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(.white.opacity(0.2))
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 4) {
                    Text("Take Exam")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("Sit a full timed exam paper by module and sample")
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

    // MARK: - Content Section

    @ViewBuilder
    private var contentSection: some View {
        if examService.isLoading && examService.papers.isEmpty {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 60)
        } else if examService.papers.isEmpty, let message = examService.errorMessage {
            ContentUnavailableView(
                "Couldn't load papers",
                systemImage: "exclamationmark.triangle",
                description: Text(message)
            )
            .padding(.top, 40)
        } else if filteredPapers.isEmpty {
            ContentUnavailableView.search(text: searchText)
                .padding(.top, 40)
        } else {
            papersListSection
        }
    }

    // MARK: - Modules Section

    private var modulesSection: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(availableModules, id: \.self) { module in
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

    // MARK: - Papers List (Grouped by Module)

    private var papersListSection: some View {
        LazyVStack(alignment: .leading, spacing: 24, pinnedViews: []) {
            ForEach(groupedPapers, id: \.module) { group in
                Section {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(group.papers) { paper in
                            Button {
                                navigationPath.append(paper)
                            } label: {
                                ExamPaperCard(examPaper: paper)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)
                } header: {
                    Text(group.module)
                        .font(.title3.bold())
                        .padding(.horizontal)
                }
            }
        }
    }
}

#Preview {
    ExamsView()
        .environment(ExamPaperService())
}
