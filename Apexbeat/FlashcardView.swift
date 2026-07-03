//
//  FlashcardView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 25/03/2026.
//

import SwiftUI

// MARK: - Flashcard Model

struct Flashcard: Identifiable {
    let id = UUID()
    var question: String
    var answer: String
    var difficulty: String // "A", "B", "C"
    var isStarred: Bool = false
}

extension Flashcard {
    static let samples: [Flashcard] = [
        Flashcard(
            question: "Explain the functional significance of the differential thickness of the ventricular myocardium, particularly comparing the left and right ventricles.",
            answer: "The left ventricle has a thicker myocardium (approximately 3x thicker) than the right ventricle because it must generate higher pressures to pump blood through the systemic circulation. The right ventricle only needs to pump blood to the lungs (pulmonary circulation), which has lower resistance.",
            difficulty: "A"
        ),
        Flashcard(
            question: "What are the three layers of the heart wall and their primary functions?",
            answer: "1. Epicardium (outer layer) - visceral layer of serous pericardium, provides protection. 2. Myocardium (middle layer) - thick muscular layer responsible for contraction. 3. Endocardium (inner layer) - lines the chambers and valves, provides a smooth surface for blood flow.",
            difficulty: "B"
        ),
        Flashcard(
            question: "Describe the blood supply to the heart and the significance of coronary circulation.",
            answer: "The heart is supplied by the left and right coronary arteries, which arise from the aortic sinuses. The left coronary artery divides into the left anterior descending (LAD) and circumflex arteries. Coronary circulation is critical because the myocardium cannot extract sufficient oxygen from blood within its chambers.",
            difficulty: "A"
        ),
        Flashcard(
            question: "What is the cardiac conduction system and list its components in order?",
            answer: "The cardiac conduction system generates and propagates electrical impulses. Components in order: 1. SA node (pacemaker) → 2. AV node → 3. Bundle of His → 4. Right and Left bundle branches → 5. Purkinje fibres. The SA node sets the heart rate at approximately 60-100 bpm.",
            difficulty: "B"
        ),
        Flashcard(
            question: "Explain the Frank-Starling mechanism and its clinical significance.",
            answer: "The Frank-Starling mechanism states that the stroke volume of the heart increases in response to an increase in end-diastolic volume (preload). Greater stretching of cardiac muscle fibres leads to a more forceful contraction. Clinically, this mechanism helps balance output between the left and right ventricles and compensates for changes in venous return.",
            difficulty: "C"
        ),
    ]
}

// MARK: - Flashcard Card View

struct FlashcardCardView: View {
    let flashcard: Flashcard
    let isFlipped: Bool
    let onStar: () -> Void

    var body: some View {
        ZStack {
            // Front (Question)
            cardFace(isQuestion: true)
                .opacity(isFlipped ? 0 : 1)
                .rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))

            // Back (Answer)
            cardFace(isQuestion: false)
                .opacity(isFlipped ? 1 : 0)
                .rotation3DEffect(.degrees(isFlipped ? 0 : -180), axis: (x: 0, y: 1, z: 0))
        }
    }

    private func cardFace(isQuestion: Bool) -> some View {
        VStack(alignment: .leading) {
            // Top row: difficulty badge
            HStack {
                Text(isQuestion ? "Question" : "Answer")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.7))

                Spacer()

                // Difficulty badge
                Text(flashcard.difficulty)
                    .font(.caption.bold())
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(.white.opacity(0.2))
                    .clipShape(Circle())
            }

            Spacer()

            // Content
            Text(isQuestion ? flashcard.question : flashcard.answer)
                .font(isQuestion ? .title3.weight(.semibold) : .body)
                .foregroundStyle(.white)
                .multilineTextAlignment(isQuestion ? .center : .leading)
                .frame(maxWidth: .infinity, alignment: isQuestion ? .center : .leading)
                .lineSpacing(4)

            Spacer()

            // Bottom row: star
            HStack {
                Spacer()
                Button(action: onStar) {
                    Image(systemName: flashcard.isStarred ? "star.fill" : "star")
                        .font(.title3)
                        .foregroundStyle(flashcard.isStarred ? .yellow : .white.opacity(0.6))
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .frame(height: 340)
        .background(
            LinearGradient(
                colors: [
                    Color.accentColor,
                    isQuestion ? Color.accentColor.opacity(0.8) : Color("SecondaryColor").opacity(0.9)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: .black.opacity(0.15), radius: 10, y: 5)
    }
}

// MARK: - Flashcards Section View

struct FlashcardsSectionView: View {
    let lesson: Lesson
    @State private var flashcards: [Flashcard] = []
    @State private var currentIndex = 0
    @State private var isFlipped = false
    @State private var dragOffset: CGFloat = 0
    @State private var hasTriggeredThresholdHaptic = false

    private let flipHaptic = UIImpactFeedbackGenerator(style: .medium)
    private let swipeHaptic = UIImpactFeedbackGenerator(style: .light)
    private let thresholdHaptic = UIImpactFeedbackGenerator(style: .rigid)
    private let starHaptic = UIImpactFeedbackGenerator(style: .soft)

    private var currentFlashcard: Flashcard {
        flashcards[currentIndex]
    }

    var body: some View {
        if flashcards.isEmpty {
            ProgressView("Loading flashcards...")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 60)
                .onAppear { loadFlashcards() }
        } else {
            flashcardContent
        }
    }

    private func loadFlashcards() {
        if !lesson.apiFlashcards.isEmpty {
            flashcards = lesson.apiFlashcards.map { card in
                Flashcard(question: card.front, answer: card.back, difficulty: "A")
            }
        } else {
            flashcards = Flashcard.samples
        }
    }

    private var flashcardContent: some View {
        VStack(spacing: 24) {
            // Card stack
            ZStack {
                // Peeking cards behind (show up to 2 behind)
                ForEach(peekingIndices, id: \.self) { index in
                    let depth = index - currentIndex
                    FlashcardCardView(
                        flashcard: flashcards[index],
                        isFlipped: false
                    ) {}
                    .scaleEffect(1.0 - CGFloat(depth) * 0.06)
                    .offset(y: CGFloat(depth) * 12)
                    .opacity(1.0 - CGFloat(depth) * 0.25)
                    .allowsHitTesting(false)
                }

                // Current card with drag + flip
                FlashcardCardView(
                    flashcard: currentFlashcard,
                    isFlipped: isFlipped
                ) {
                    flashcards[currentIndex].isStarred.toggle()
                }
                .offset(x: dragOffset)
                .rotationEffect(.degrees(Double(dragOffset) / 20), anchor: .bottom)
                .scaleEffect(dragOffset == 0 ? 1.0 : 0.97)
                .onTapGesture {
                    flipHaptic.impactOccurred()
                    withAnimation(.easeInOut(duration: 0.5)) {
                        isFlipped.toggle()
                    }
                }
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            dragOffset = value.translation.width
                            let threshold: CGFloat = 80
                            let pastThreshold = abs(value.translation.width) > threshold
                            if pastThreshold && !hasTriggeredThresholdHaptic {
                                thresholdHaptic.impactOccurred()
                                hasTriggeredThresholdHaptic = true
                            } else if !pastThreshold {
                                hasTriggeredThresholdHaptic = false
                            }
                        }
                        .onEnded { value in
                            hasTriggeredThresholdHaptic = false
                            let threshold: CGFloat = 80
                            if value.translation.width < -threshold {
                                swipeAway(direction: .left)
                            } else if value.translation.width > threshold {
                                swipeAway(direction: .right)
                            } else {
                                swipeHaptic.impactOccurred()
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                                    dragOffset = 0
                                }
                            }
                        }
                )
            }
            .padding(.top, 8)

            // Progress
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(currentIndex + 1)/\(flashcards.count)")
                        .font(.title3.bold())
                    Text("Total Flashcards")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                ProgressView(value: Double(currentIndex + 1), total: Double(flashcards.count))
                    .tint(Color.accentColor)
            }

            // Action buttons
            HStack(spacing: 16) {
                // Star button
                Button {
                    starHaptic.impactOccurred()
                    flashcards[currentIndex].isStarred.toggle()
                } label: {
                    Image(systemName: currentFlashcard.isStarred ? "star.fill" : "star")
                        .font(.title3)
                        .frame(width: 50, height: 50)
                }
                .buttonStyle(.bordered)
                .tint(currentFlashcard.isStarred ? .yellow : .secondary)

                // Reveal / Next button
                Button {
                    if isFlipped {
                        swipeAway(direction: .left)
                    } else {
                        flipHaptic.impactOccurred()
                        withAnimation(.easeInOut(duration: 0.5)) {
                            isFlipped = true
                        }
                    }
                } label: {
                    HStack {
                        Text(isFlipped ? "Next Card" : "Reveal Answer")
                            .font(.headline)
                        Image(systemName: "arrow.right")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
            }

            // Navigation arrows
            HStack {
                Button {
                    swipeAway(direction: .right)
                } label: {
                    Label("Previous", systemImage: "chevron.left")
                }
                .disabled(currentIndex == 0)

                Spacer()

                Button {
                    swipeAway(direction: .left)
                } label: {
                    Label("Next", systemImage: "chevron.right")
                        .labelStyle(.trailingIcon)
                }
                .disabled(currentIndex == flashcards.count - 1)
            }
            .font(.subheadline)
        }
        .padding()
    }

    // Indices of cards peeking behind the current one
    private var peekingIndices: [Int] {
        let maxPeek = 2
        let end = min(currentIndex + maxPeek, flashcards.count - 1)
        guard end > currentIndex else { return [] }
        return Array((currentIndex + 1)...end).reversed()
    }

    private enum SwipeDirection {
        case left, right
    }

    private func swipeAway(direction: SwipeDirection) {
        let isNext = direction == .left
        guard isNext ? currentIndex < flashcards.count - 1 : currentIndex > 0 else {
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.warning)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                dragOffset = 0
            }
            return
        }

        swipeHaptic.impactOccurred()

        // Animate card off screen
        withAnimation(.easeIn(duration: 0.25)) {
            dragOffset = isNext ? -400 : 400
        }

        // After card leaves, reset and advance
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            dragOffset = 0
            isFlipped = false
            currentIndex += isNext ? 1 : -1
        }
    }
}

// MARK: - Trailing Icon Label Style

struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.title
            configuration.icon
        }
    }
}

extension LabelStyle where Self == TrailingIconLabelStyle {
    static var trailingIcon: TrailingIconLabelStyle { TrailingIconLabelStyle() }
}

#Preview {
    NavigationStack {
        ScrollView {
            FlashcardsSectionView(lesson: Lesson.samples[0])
        }
    }
}
