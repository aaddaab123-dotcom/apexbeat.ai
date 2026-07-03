//
//  LessonDetailView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 25/03/2026.
//

import SwiftUI

enum LessonTab: String, CaseIterable {
    case read = "Read"
    case mindmap = "Mindmap"
    case flashcards = "Flashcards"
    case podcast = "Podcast"

    var icon: String {
        switch self {
        case .read: "book"
        case .mindmap: "brain"
        case .flashcards: "rectangle.on.rectangle"
        case .podcast: "headphones"
        }
    }
}

struct LessonDetailView: View {
    let lesson: Lesson
    @Environment(TopicService.self) private var topicService
    @State private var fullLesson: Lesson?
    @State private var selectedTab: LessonTab = .read
    @State private var animateMesh = false
    @State private var showAIDrawer = false
    @State private var isLoadingDetail = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    private let activityManager = LessonActivityManager.shared

    private var displayLesson: Lesson { fullLesson ?? lesson }

    private var currentHeadings: [(index: Int, level: Int, title: String)] {
        guard selectedTab == .read,
              let content = displayLesson.content, !content.isEmpty else { return [] }
        let parsed = ContentParser.parse(content)
        return parsed.enumerated().compactMap { index, block in
            if case .heading(let level, let title) = block {
                return (index, level, title)
            }
            return nil
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    heroSection
                    tabSection
                    contentSection
                }
            }
            .overlay(alignment: .trailing) {
                let headings = currentHeadings
                if headings.count > 1 {
                    SectionScrubber(
                        headings: headings,
                        onSelect: { idx in
                            withAnimation(.easeOut(duration: 0.3)) {
                                proxy.scrollTo(idx, anchor: .top)
                            }
                        }
                    )
                    .padding(.trailing, 2)
                    .padding(.top, 100)
                }
            }
        }
        .ignoresSafeArea(edges: .top)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .task {
            if lesson.content == nil {
                isLoadingDetail = true
                fullLesson = await topicService.fetchTopicDetail(id: lesson.id, isModular: lesson.isModular)
                isLoadingDetail = false
            }
        }
        .onAppear {
            activityManager.startActivity(lesson: lesson)
        }
        .onDisappear {
            Task {
                await activityManager.endActivity()
            }
        }
        .onChange(of: selectedTab) { _, newTab in
            Task {
                await activityManager.updateActivity(
                    progress: lesson.progress,
                    section: newTab.rawValue
                )
            }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 2) {
                    Text(lesson.title)
                        .font(.headline)
                    Text("\(Int(lesson.progress * 100))% Complete")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showAIDrawer = true
                } label: {
                    Image(systemName: "sparkles")
                        .foregroundStyle(colorScheme == .dark ? Color("SecondaryColor") : Color("AccentColor"))
                }
            }
        }
        .sheet(isPresented: $showAIDrawer) {
            AIDrawerView(topicContext: displayLesson.title)
        }
    }

    // MARK: - Hero Section

    private var heroSection: some View {
        ZStack(alignment: .bottomLeading) {
            // Animated mesh gradient background
            MeshGradient(width: 3, height: 3, points: [
                .init(0, 0),
                .init(0.5, 0),
                .init(1, 0),
                .init(0, animateMesh ? 0.55 : 0.45),
                .init(animateMesh ? 0.6 : 0.4, animateMesh ? 0.55 : 0.45),
                .init(1, animateMesh ? 0.45 : 0.55),
                .init(0, 1),
                .init(0.5, 1),
                .init(1, 1)
            ], colors: [
                Color("SolidColor"),                Color("AccentColor").opacity(0.8), Color("AccentColor"),
                Color("AccentColor").opacity(0.6),  Color("SolidColor"),               Color("AccentColor").opacity(0.7),
                Color("AccentColor").opacity(0.9),  Color("SolidColor"),               Color("SecondaryColor").opacity(0.35)
            ])
            .onAppear {
                withAnimation(.easeInOut(duration: 5).repeatForever(autoreverses: true)) {
                    animateMesh = true
                }
            }
            .frame(height: 340)

            // Decorative shapes
            heroDecorativeShapes
                .frame(height: 340)

            // Noise texture
            NoiseTexture()
                .frame(height: 340)

            // Content overlay
            VStack(alignment: .leading, spacing: 8) {
                Spacer()

                // Metadata badges
                HStack(spacing: 8) {
                    Text("Now Reading")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.white.opacity(0.2))
                        .clipShape(Capsule())

                    if let author = displayLesson.author {
                        Text(author)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.white.opacity(0.2))
                            .clipShape(Capsule())
                    }
                }

                if let chapter = displayLesson.chapter {
                    Text(chapter)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.75))
                }

                // Stats
                HStack(spacing: 12) {
                    Label("\(displayLesson.durationMinutes) mins read", systemImage: "clock")
                    Label("\(displayLesson.questionCount) questions", systemImage: "questionmark.circle")
                    Text(displayLesson.subject)
                }
                .font(.caption)
                .foregroundStyle(.white.opacity(0.85))

                // Title
                Text(displayLesson.title)
                    .font(.title.bold())
                    .foregroundStyle(.white)
            }
            .padding()
            .padding(.bottom, 8)
        }
    }

    // MARK: - Hero Decorative Shapes

    private var heroDecorativeShapes: some View {
        GeometryReader { geo in
            ZStack {
                Circle()
                    .stroke(.white.opacity(0.06), lineWidth: 1)
                    .frame(width: 200, height: 200)
                    .position(x: geo.size.width * 0.8, y: geo.size.height * 0.25)

                Circle()
                    .stroke(.white.opacity(0.04), lineWidth: 1.5)
                    .frame(width: 280, height: 280)
                    .position(x: geo.size.width * 0.3, y: geo.size.height * 0.5)

                Circle()
                    .stroke(.white.opacity(0.05), lineWidth: 1)
                    .frame(width: 120, height: 120)
                    .position(x: geo.size.width * 0.65, y: geo.size.height * 0.75)
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - Tab Section

    private var tabSection: some View {
        Picker("Section", selection: $selectedTab) {
            ForEach(LessonTab.allCases, id: \.self) { tab in
                Label(tab.rawValue, systemImage: tab.icon)
                    .tag(tab)
            }
        }
        .pickerStyle(.segmented)
        .padding()
    }

    // MARK: - Content Section

    @ViewBuilder
    private var contentSection: some View {
        if isLoadingDetail {
            VStack(spacing: 16) {
                ProgressView()
                    .controlSize(.large)
                Text("Loading topic...")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 60)
        } else {
            switch selectedTab {
            case .read:
                readContent
            case .mindmap:
                MindMapSectionView(lesson: displayLesson)
            case .flashcards:
                FlashcardsSectionView(lesson: displayLesson)
            case .podcast:
                PodcastSectionView(lesson: displayLesson)
            }
        }
    }

    // MARK: - Read Content

    private var readContent: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 16) {
                statBadge(icon: "rectangle.on.rectangle", value: "\(displayLesson.flashcardCount)", label: "Flashcards")
                statBadge(icon: "brain", value: displayLesson.hasMindmap ? "1" : "0", label: "Mindmap")
                statBadge(icon: "questionmark.circle", value: "\(displayLesson.questionCount)", label: "Questions")
            }
            .frame(maxWidth: .infinity)

            Divider()

            if let content = displayLesson.content, !content.isEmpty {
                let parsed = ContentParser.parse(content)
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(parsed.enumerated()), id: \.offset) { index, block in
                        contentBlockView(block)
                            .id(index)
                    }
                }
                .padding(.trailing, 20)
            } else if topicService.isLoading {
                ProgressView("Loading content...")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
            } else {
                ContentUnavailableView(
                    "No Content",
                    systemImage: "doc.text",
                    description: Text("Content is not available for this topic.")
                )
            }
        }
        .padding()
        .padding(.bottom, 40)
    }

    // MARK: - Content Block Rendering

    @ViewBuilder
    private func contentBlockView(_ block: ContentBlock) -> some View {
        switch block {
        case .heading(let level, let title):
            Text(title)
                .font(level == 1 ? .title2.bold() : level == 2 ? .title3.bold() : .headline)
                .padding(.top, level == 1 ? 16 : level == 2 ? 12 : 8)
        case .paragraph(let text):
            markdownText(text)
                .padding(.vertical, 2)
        case .bullet(let text):
            HStack(alignment: .top, spacing: 8) {
                Text("\u{2022}")
                    .font(.body)
                    .foregroundStyle(.secondary)
                markdownText(text)
            }
            .padding(.leading, 8)
        case .divider:
            Divider().padding(.vertical, 8)
        case .spacer:
            Spacer().frame(height: 4)
        }
    }

    private func markdownText(_ text: String) -> Text {
        if let attributed = try? AttributedString(
            markdown: text,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ), !String(attributed.characters).contains("**") {
            return Text(attributed)
                .font(.body)
        }
        var result = AttributedString()
        var remaining = text[text.startIndex...]

        while let starRange = remaining.range(of: "**") {
            let before = remaining[remaining.startIndex..<starRange.lowerBound]
            remaining = remaining[starRange.upperBound...]

            if let endRange = remaining.range(of: "**") {
                let boldContent = remaining[remaining.startIndex..<endRange.lowerBound]
                remaining = remaining[endRange.upperBound...]
                result.append(AttributedString(before))
                var bold = AttributedString(boldContent)
                bold.inlinePresentationIntent = .stronglyEmphasized
                result.append(bold)
            } else {
                result.append(AttributedString(before))
                result.append(AttributedString("**"))
            }
        }
        result.append(AttributedString(remaining))

        return Text(result).font(.body)
    }

    // MARK: - Stat Badge

    private func statBadge(icon: String, value: String, label: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.accentColor)

            Text(value)
                .font(.headline)

            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Placeholder Content

    private func placeholderContent(_ title: String, icon: String, description: String) -> some View {
        ContentUnavailableView(
            title,
            systemImage: icon,
            description: Text(description)
        )
        .padding(.top, 40)
    }
}

// MARK: - Content Block Model

enum ContentBlock {
    case heading(level: Int, title: String)
    case paragraph(String)
    case bullet(String)
    case divider
    case spacer
}

// MARK: - Content Parser

enum ContentParser {
    static func parse(_ raw: String) -> [ContentBlock] {
        let lines = raw.components(separatedBy: "\n")
        var blocks: [ContentBlock] = []

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)

            if trimmed.isEmpty {
                if blocks.last.map({ if case .spacer = $0 { return true } else { return false } }) != true {
                    blocks.append(.spacer)
                }
                continue
            }

            if trimmed == "---" || trimmed.hasPrefix("--- PAGE BREAK") {
                blocks.append(.divider)
                continue
            }

            if let headingLevel = Self.headingLevel(trimmed) {
                var title = String(trimmed.drop(while: { $0 == "#" }).trimmingCharacters(in: .whitespaces))
                title = Self.stripBold(title)
                blocks.append(.heading(level: headingLevel, title: title))
                continue
            }

            if trimmed.hasPrefix("*   ") || trimmed.hasPrefix("- ") || trimmed.hasPrefix("• ") {
                let text = trimmed.replacingOccurrences(of: #"^[\*\-\u{2022}]\s+"#, with: "", options: .regularExpression)
                blocks.append(.bullet(text))
                continue
            }

            if Self.isStandaloneBold(trimmed) {
                let title = Self.stripBold(trimmed)
                blocks.append(.heading(level: 3, title: title))
                continue
            }

            if trimmed.allSatisfy({ $0.isNumber || $0.isWhitespace }) { continue }

            blocks.append(.paragraph(trimmed))
        }

        return blocks
    }

    private static func headingLevel(_ line: String) -> Int? {
        var count = 0
        for char in line {
            if char == "#" { count += 1 }
            else if char == " " && count > 0 { return min(count, 5) }
            else { return nil }
        }
        return nil
    }

    private static func isStandaloneBold(_ text: String) -> Bool {
        let s = text.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("**") && s.hasSuffix("**") && s.count > 4 {
            let inner = s.dropFirst(2).dropLast(2)
            return !inner.contains("**")
        }
        if s.hasPrefix("__") && s.hasSuffix("__") && s.count > 4 {
            let inner = s.dropFirst(2).dropLast(2)
            return !inner.contains("__")
        }
        return false
    }

    private static func stripBold(_ text: String) -> String {
        var s = text.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("**") { s = String(s.dropFirst(2)) }
        if s.hasSuffix("**") { s = String(s.dropLast(2)) }
        if s.hasPrefix("__") { s = String(s.dropFirst(2)) }
        if s.hasSuffix("__") { s = String(s.dropLast(2)) }
        return s.trimmingCharacters(in: .whitespaces)
    }
}

// MARK: - Section Scrubber

struct SectionScrubber: View {
    let headings: [(index: Int, level: Int, title: String)]
    let onSelect: (Int) -> Void

    @State private var isDragging = false
    @State private var activeIndex: Int?

    private let haptic = UISelectionFeedbackGenerator()

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            ForEach(Array(headings.enumerated()), id: \.element.index) { i, heading in
                let isActive = activeIndex == i
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(isActive ? Color.accentColor : Color(.systemGray3))
                    .frame(
                        width: heading.level == 1 ? 20 : heading.level == 2 ? 14 : 8,
                        height: heading.level == 1 ? 4 : 3
                    )
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .contentShape(Rectangle().inset(by: -20))
        .overlay(alignment: .trailing) {
            if isDragging, let idx = activeIndex, idx < headings.count {
                Text(headings[idx].title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.accentColor)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .fixedSize()
                    .offset(x: -32)
                    .offset(y: tooltipOffset(for: idx))
                    .transition(.opacity)
            }
        }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    if !isDragging {
                        isDragging = true
                        haptic.prepare()
                    }
                    let tickHeight: CGFloat = 9
                    let totalHeight = CGFloat(headings.count) * tickHeight
                    let fraction = max(0, min(1, value.location.y / totalHeight))
                    let newIndex = min(Int(fraction * CGFloat(headings.count)), headings.count - 1)
                    if newIndex != activeIndex {
                        activeIndex = newIndex
                        haptic.selectionChanged()
                        onSelect(headings[newIndex].index)
                    }
                }
                .onEnded { _ in
                    withAnimation(.easeOut(duration: 0.3)) {
                        isDragging = false
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                        activeIndex = nil
                    }
                }
        )
    }

    private func tooltipOffset(for index: Int) -> CGFloat {
        let tickHeight: CGFloat = 9
        let totalHeight = CGFloat(headings.count) * tickHeight
        let y = CGFloat(index) * tickHeight
        return y - totalHeight / 2
    }
}

#Preview {
    NavigationStack {
        LessonDetailView(lesson: Lesson.samples[0])
    }
    .environment(TopicService())
}
