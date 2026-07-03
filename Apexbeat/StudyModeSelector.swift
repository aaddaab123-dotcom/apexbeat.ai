//
//  StudyModeSelector.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 28/03/2026.
//

import SwiftUI

// MARK: - Data Model

enum StudyModeType: String, CaseIterable {
    case modular
    case subjectWise

    var title: String {
        switch self {
        case .modular: "Modular"
        case .subjectWise: "Subject-wise"
        }
    }

    var subtitle: String {
        switch self {
        case .modular: "Study by year and module"
        case .subjectWise: "Browse topics by subject"
        }
    }

    var icon: String {
        switch self {
        case .modular: "square.grid.2x2"
        case .subjectWise: "text.book.closed"
        }
    }
}

struct StudyYear: Identifiable {
    let id: Int
    let name: String
    let subtitle: String

    static let all: [StudyYear] = [
        StudyYear(id: 1, name: "Year 1", subtitle: "Foundation Sciences"),
        StudyYear(id: 2, name: "Year 2", subtitle: "Body Systems"),
        StudyYear(id: 3, name: "Year 3", subtitle: "Clinical Sciences"),
        StudyYear(id: 4, name: "Year 4", subtitle: "Clinical Rotations"),
        StudyYear(id: 5, name: "Year 5", subtitle: "Advanced Practice"),
    ]
}


struct StudyModeSelection: Equatable {
    var mode: StudyModeType = .modular
    var yearID: Int? = nil
    var moduleName: String? = nil
    var moduleId: String? = nil
    var subjectName: String? = nil

    var displayLabel: String {
        switch mode {
        case .modular:
            if let yearID, let moduleName {
                return "Y\(yearID) · \(moduleName)"
            } else if let yearID {
                return "Year \(yearID)"
            }
            return "Modular"
        case .subjectWise:
            if let subjectName {
                return subjectName
            }
            return "Subject-wise"
        }
    }
}

// MARK: - Step State

private enum SelectorStep: Equatable {
    case modeChoice
    case yearChoice
    case moduleChoice(yearID: Int)
    case subjectChoice
}

// MARK: - Selector Overlay

struct StudyModeSelector: View {
    @Binding var selection: StudyModeSelection
    @Binding var isPresented: Bool
    @Environment(TopicService.self) private var topicService
    @Environment(\.colorScheme) private var colorScheme

    @State private var step: SelectorStep = .modeChoice
    @State private var isForward = true
    @State private var appeared = false
    @Namespace private var glassNamespace

    private let spring = Animation.spring(response: 0.45, dampingFraction: 0.82)

    var body: some View {
        ZStack {
            // Blurred background
            Color.clear
                .background(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
                .ignoresSafeArea()
                .opacity(appeared ? 1 : 0)
                .onTapGesture { dismissSelector() }

            VStack(spacing: 0) {
                // Top bar
                topBar
                    .padding(.top, 12)
                    .padding(.horizontal, 20)

                // Content
                ScrollView {
                    Group {
                        switch step {
                        case .modeChoice:
                            modeChoiceContent
                                .transition(stepTransition)
                        case .yearChoice:
                            yearChoiceContent
                                .transition(stepTransition)
                        case .moduleChoice(let yearID):
                            moduleChoiceContent(yearID: yearID)
                                .transition(stepTransition)
                        case .subjectChoice:
                            subjectChoiceContent
                                .transition(stepTransition)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
                    .padding(.bottom, 60)
                }
            }
            .opacity(appeared ? 1 : 0)
            .scaleEffect(appeared ? 1 : 0.95)
        }
        .onAppear {
            withAnimation(spring) { appeared = true }
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack {
            // Back button
            if step != .modeChoice {
                Button {
                    lightHaptic()
                    isForward = false
                    withAnimation(spring) {
                        switch step {
                        case .moduleChoice:
                            step = .yearChoice
                        case .yearChoice, .subjectChoice:
                            step = .modeChoice
                        default:
                            break
                        }
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(width: 36, height: 36)
                        .background(.white.opacity(0.1))
                        .clipShape(Circle())
                }
            } else {
                Color.clear.frame(width: 36, height: 36)
            }

            Spacer()

            // Step title
            Text(stepTitle)
                .font(.headline)
                .foregroundStyle(.white)

            Spacer()

            // Close button
            Button {
                dismissSelector()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.8))
                    .frame(width: 36, height: 36)
                    .background(.white.opacity(0.1))
                    .clipShape(Circle())
            }
        }
    }

    private var stepTitle: String {
        switch step {
        case .modeChoice: "Study Mode"
        case .yearChoice: "Select Year"
        case .moduleChoice: "Select Module"
        case .subjectChoice: "Select Subject"
        }
    }

    // MARK: - Step 1: Mode Choice

    private var modeChoiceContent: some View {
        GlassEffectContainer(spacing: 16) {
            VStack(spacing: 16) {
                ForEach(Array(StudyModeType.allCases.enumerated()), id: \.element) { index, mode in
                    Button {
                        mediumHaptic()
                        if mode == .modular {
                            isForward = true
                            withAnimation(spring) { step = .yearChoice }
                        } else {
                            isForward = true
                            Task { await topicService.fetchSubjects() }
                            withAnimation(spring) { step = .subjectChoice }
                        }
                    } label: {
                        selectorCard(
                            title: mode.title,
                            subtitle: mode.subtitle,
                            icon: mode.icon,
                            tintColor: mode == .modular ? Color("AccentColor") : Color("SecondaryColor").opacity(0.55),
                            isSelected: selection.mode == mode
                        )
                    }
                    .buttonStyle(.plain)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 20)
                    .animation(spring.delay(Double(index) * 0.06), value: appeared)
                }
            }
        }
    }

    // MARK: - Step 2: Year Choice

    private var yearChoiceContent: some View {
        GlassEffectContainer(spacing: 14) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                ForEach(Array(StudyYear.all.enumerated()), id: \.element.id) { index, year in
                    Button {
                        mediumHaptic()
                        isForward = true
                        Task { await topicService.fetchModules(year: year.id) }
                        withAnimation(spring) { step = .moduleChoice(yearID: year.id) }
                    } label: {
                        selectorCard(
                            title: year.name,
                            subtitle: year.subtitle,
                            icon: "graduationcap",
                            tintColor: yearTintColor(for: year.id),
                            isSelected: selection.yearID == year.id
                        )
                    }
                    .buttonStyle(.plain)
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 20)
                    .animation(spring.delay(Double(index) * 0.06), value: appeared)
                }
            }
        }
    }

    // MARK: - Step 3: Module Choice

    private func moduleChoiceContent(yearID: Int) -> some View {
        GlassEffectContainer(spacing: 14) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                if topicService.modules.isEmpty {
                    ProgressView()
                        .tint(.white)
                        .frame(maxWidth: .infinity)
                        .gridCellColumns(2)
                } else {
                    ForEach(Array(topicService.modules.enumerated()), id: \.element.id) { index, module in
                        Button {
                            mediumHaptic()
                            selection = StudyModeSelection(
                                mode: .modular,
                                yearID: yearID,
                                moduleName: module.name,
                                moduleId: module.id
                            )
                            dismissSelector()
                        } label: {
                            selectorCard(
                                title: module.name,
                                subtitle: nil,
                                icon: "book.closed",
                                tintColor: Color("AccentColor").opacity(0.7),
                                isSelected: selection.moduleName == module.name
                            )
                        }
                        .buttonStyle(.plain)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 20)
                        .animation(spring.delay(Double(index) * 0.06), value: appeared)
                    }
                }
            }
        }
    }

    // MARK: - Step 4: Subject Choice

    private var subjectChoiceContent: some View {
        GlassEffectContainer(spacing: 14) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                if topicService.subjects.isEmpty {
                    ProgressView()
                        .tint(.white)
                        .frame(maxWidth: .infinity)
                        .gridCellColumns(2)
                } else {
                    ForEach(Array(topicService.subjects.enumerated()), id: \.element) { index, subject in
                        Button {
                            mediumHaptic()
                            selection = StudyModeSelection(mode: .subjectWise, subjectName: subject)
                            dismissSelector()
                        } label: {
                            selectorCard(
                                title: subject,
                                subtitle: nil,
                                icon: "book.closed",
                                tintColor: Color("SecondaryColor").opacity(0.55),
                                isSelected: selection.subjectName == subject
                            )
                        }
                        .buttonStyle(.plain)
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 20)
                        .animation(spring.delay(Double(index) * 0.06), value: appeared)
                    }
                }
            }
        }
    }

    // MARK: - Selector Card

    private func selectorCard(
        title: String,
        subtitle: String?,
        icon: String,
        tintColor: Color,
        isSelected: Bool
    ) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title.weight(.semibold))
                .foregroundStyle(.white)

            VStack(spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.white)

                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
                        .multilineTextAlignment(.center)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: subtitle != nil ? 140 : 110)
        .glassEffect(.regular.tint(tintColor).interactive(), in: .rect(cornerRadius: 20))
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 20)
                    .strokeBorder(.white.opacity(0.4), lineWidth: 2)
            }
        }
    }

    // MARK: - Tint Colors

    private func yearTintColor(for yearID: Int) -> Color {
        switch yearID {
        case 1: return Color("AccentColor")
        case 2: return .indigo
        case 3: return .purple
        case 4: return Color.purple.opacity(0.7)
        case 5: return Color("SecondaryColor").opacity(0.55)
        default: return Color("AccentColor")
        }
    }

    // MARK: - Transitions

    private var stepTransition: AnyTransition {
        let edge: Edge = isForward ? .trailing : .leading
        return .asymmetric(
            insertion: .move(edge: edge).combined(with: .opacity),
            removal: .move(edge: edge == .trailing ? .leading : .trailing).combined(with: .opacity)
        )
    }

    // MARK: - Actions

    private func dismissSelector() {
        lightHaptic()
        withAnimation(spring) { appeared = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            isPresented = false
        }
    }

    private func mediumHaptic() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    private func lightHaptic() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

// MARK: - Compact Badge Button

struct StudyModeBadge: View {
    let selection: StudyModeSelection
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                // Gradient dot
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color("AccentColor"), Color("SecondaryColor")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 8, height: 8)

                Text(selection.displayLabel)
                    .font(.subheadline.weight(.medium))

                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color(.systemGray5))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Clear Background Helper

/// Makes fullScreenCover transparent so our blur material shows through
struct ClearBackground: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        DispatchQueue.main.async {
            view.superview?.superview?.backgroundColor = .clear
        }
        return view
    }
    func updateUIView(_ uiView: UIView, context: Context) {}
}

// MARK: - Module Chip (Shared)

struct ModuleChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.caption2.bold())
                }
                Text(title)
                    .font(.subheadline.weight(.medium))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(isSelected ? Color.accentColor : Color(.systemGray5))
            .foregroundStyle(isSelected ? .white : .primary)
            .clipShape(Capsule())
        }
        .animation(.easeInOut(duration: 0.2), value: isSelected)
    }
}

// MARK: - Previews

#Preview("Selector") {
    struct PreviewWrapper: View {
        @State private var selection = StudyModeSelection()
        @State private var showSelector = true

        var body: some View {
            ZStack {
                Color(.systemBackground).ignoresSafeArea()

                VStack {
                    StudyModeBadge(selection: selection) {
                        showSelector = true
                    }
                }

                if showSelector {
                    StudyModeSelector(selection: $selection, isPresented: $showSelector)
                }
            }
        }
    }

    return PreviewWrapper()
        .environment(TopicService())
}

#Preview("Badge") {
    VStack(spacing: 16) {
        StudyModeBadge(selection: StudyModeSelection(mode: .modular, yearID: 3, moduleName: "Cardiology")) {}
        StudyModeBadge(selection: StudyModeSelection(mode: .subjectWise, subjectName: "Histology")) {}
    }
    .padding()
}
