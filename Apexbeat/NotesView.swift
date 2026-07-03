//
//  NotesView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 28/03/2026.
//

import SwiftUI

// MARK: - Data Model

struct StudyNote: Identifiable {
    let id = UUID()
    var title: String
    var body: String
    var date: Date
    var source: String // e.g. "You annotated", "From Lesson"
    var sections: [NoteSection] = []
}

struct NoteSection: Identifiable {
    let id = UUID()
    var content: String
}

// MARK: - Notes List View

struct NotesView: View {
    @State private var notes: [StudyNote] = StudyNote.sampleData
    @State private var showNewNote = false
    @State private var searchText = ""

    private var filtered: [StudyNote] {
        if searchText.isEmpty { return notes }
        return notes.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.body.localizedCaseInsensitiveContains(searchText)
        }
    }

    // Split into two columns for masonry layout
    private var leftColumn: [StudyNote] {
        filtered.enumerated().compactMap { $0.offset.isMultiple(of: 2) ? $0.element : nil }
    }
    private var rightColumn: [StudyNote] {
        filtered.enumerated().compactMap { !$0.offset.isMultiple(of: 2) ? $0.element : nil }
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                ScrollView {
                    if filtered.isEmpty {
                        ContentUnavailableView(
                            "No Notes Yet",
                            systemImage: "note.text",
                            description: Text("Your annotations and notes will appear here.")
                        )
                        .padding(.top, 60)
                    } else {
                        // Staggered two-column grid
                        HStack(alignment: .top, spacing: 12) {
                            LazyVStack(spacing: 12) {
                                ForEach(leftColumn) { note in
                                    NavigationLink { NoteDetailView(note: note) } label: {
                                        NoteCardView(note: note)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            LazyVStack(spacing: 12) {
                                ForEach(rightColumn) { note in
                                    NavigationLink { NoteDetailView(note: note) } label: {
                                        NoteCardView(note: note)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 100)
                    }
                }
                .searchable(text: $searchText, prompt: "Search notes")

                // Bottom bar
                HStack(spacing: 12) {
                    Button {
                        showNewNote = true
                    } label: {
                        HStack(spacing: 8) {
                            Text("Add New")
                                .font(.subheadline.weight(.semibold))
                            Image(systemName: "square.and.pencil")
                                .font(.subheadline)
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color("AccentColor"))
                        .clipShape(Capsule())
                    }

                    Menu {
                        Button("Most Recent", systemImage: "clock") {}
                        Button("Oldest First", systemImage: "clock.arrow.circlepath") {}
                        Button("By Topic", systemImage: "folder") {}
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 50, height: 50)
                            .background(Color("SecondaryColor"))
                            .clipShape(Capsule())
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            }
            .navigationTitle("Notes")
            .sheet(isPresented: $showNewNote) {
                NewNoteView { note in
                    notes.insert(note, at: 0)
                }
            }
        }
    }
}

// MARK: - Note Card (Staggered Grid Item)

struct NoteCardView: View {
    let note: StudyNote

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(note.date, format: .dateTime.day().month(.abbreviated))
                .font(.caption)
                .foregroundStyle(.secondary)

            Text("\u{201C}\(note.title)\u{201D}")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.primary)
                .underline(color: Color("SecondaryColor"))

            Text(note.source)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)

            Text(note.body)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(4)
                .padding(.top, 2)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Note Detail View

struct NoteDetailView: View {
    let note: StudyNote
    @State private var bodyText: String = ""
    @State private var sections: [NoteSection] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Title
                Text("\u{201C}\(note.title)\u{201D}")
                    .font(.title.weight(.bold))
                    .underline(color: Color("SecondaryColor"))

                // Metadata
                HStack(spacing: 8) {
                    Text(note.date, format: .dateTime.day().month(.abbreviated))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Circle().fill(.secondary).frame(width: 3, height: 3)
                    Text(note.source)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // Body
                Text(bodyText)
                    .font(.body)
                    .lineSpacing(4)

                // Additional sections
                ForEach(sections) { section in
                    Divider()
                    Text(section.content)
                        .font(.body)
                        .lineSpacing(4)
                }

                // Add section divider
                addSectionButton
            }
            .padding()
            .padding(.bottom, 40)
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            bodyText = note.body
            sections = note.sections
        }
    }

    private var addSectionButton: some View {
        HStack {
            Rectangle()
                .fill(Color("AccentColor").opacity(0.3))
                .frame(height: 2)
            Button {
                sections.append(NoteSection(content: ""))
            } label: {
                Image(systemName: "plus")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Color("AccentColor"))
                    .clipShape(Circle())
            }
            Rectangle()
                .fill(Color("AccentColor").opacity(0.3))
                .frame(height: 2)
        }
        .padding(.top, 8)
    }
}

// MARK: - New Note Sheet

struct NewNoteView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var noteContent = ""
    @FocusState private var titleFocused: Bool
    var onSave: (StudyNote) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Title") {
                    TextField("Enter a title...", text: $title)
                        .focused($titleFocused)
                }
                Section("Note") {
                    TextField("Write your note...", text: $noteContent, axis: .vertical)
                        .lineLimit(5...15)
                }
            }
            .navigationTitle("New Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let note = StudyNote(
                            title: title,
                            body: noteContent,
                            date: .now,
                            source: "You annotated"
                        )
                        onSave(note)
                        dismiss()
                    }
                    .disabled(title.isEmpty)
                }
            }
            .onAppear { titleFocused = true }
        }
    }
}

// MARK: - Sample Data

extension StudyNote {
    static let sampleData: [StudyNote] = [
        StudyNote(
            title: "The lungs system is the main part of the human body",
            body: "The lungs system is the main part of the human body, it allows us to breath and basically keeps everything else running by getting oxygen into your blood. When you inhale the air goes down your trachea and thru the bronchi until it hits these tiny sacs called alveoli which are covered in blood vessels.",
            date: Calendar.current.date(byAdding: .day, value: -2, to: .now)!,
            source: "You annotated"
        ),
        StudyNote(
            title: "Heart valves and their function",
            body: "The heart has four valves that keep blood flowing in the right direction. The mitral and tricuspid valves control blood flow from the atria to the ventricles. The aortic and pulmonary valves control blood leaving the heart.",
            date: Calendar.current.date(byAdding: .day, value: -3, to: .now)!,
            source: "From Lesson"
        ),
        StudyNote(
            title: "Liver detoxification pathways",
            body: "The liver processes toxins in two phases. Phase I involves oxidation, reduction, and hydrolysis reactions. Phase II involves conjugation reactions that make substances water-soluble for excretion.",
            date: Calendar.current.date(byAdding: .day, value: -5, to: .now)!,
            source: "You annotated"
        ),
        StudyNote(
            title: "Kidney nephron structure",
            body: "Each kidney contains about 1 million nephrons. The nephron is the functional unit responsible for filtering blood and producing urine. It consists of the glomerulus, proximal tubule, loop of Henle, distal tubule, and collecting duct.",
            date: Calendar.current.date(byAdding: .day, value: -7, to: .now)!,
            source: "From Lesson"
        ),
        StudyNote(
            title: "Cranial nerves mnemonic",
            body: "Oh Oh Oh To Touch And Feel Very Green Vegetables AH — Olfactory, Optic, Oculomotor, Trochlear, Trigeminal, Abducens, Facial, Vestibulocochlear, Glossopharyngeal, Vagus, Accessory, Hypoglossal.",
            date: Calendar.current.date(byAdding: .day, value: -1, to: .now)!,
            source: "You annotated"
        ),
    ]
}

// MARK: - Previews

#Preview("Notes List") {
    NotesView()
}

#Preview("Note Detail") {
    NavigationStack {
        NoteDetailView(note: StudyNote.sampleData[0])
    }
}
