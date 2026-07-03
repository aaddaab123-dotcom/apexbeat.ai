//
//  ApexbeatWidgetsLiveActivity.swift
//  ApexbeatWidgets
//
//  Created by Abdul Moeez on 26/03/2026.
//

import ActivityKit
import WidgetKit
import SwiftUI

struct ApexbeatWidgetsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LessonActivityAttributes.self) { context in
            // Lock Screen / Banner presentation
            lockScreenView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded presentation
                DynamicIslandExpandedRegion(.leading) {
                    Image("apexbeat-sm-color")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 36, height: 36)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text(context.attributes.lessonTitle)
                            .font(.headline)
                            .lineLimit(1)
                        Text(context.state.currentSection)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    progressRing(progress: context.state.progress, size: 36)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Label(context.attributes.lessonTitle, systemImage: "book.closed.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)

                        Spacer()

                        Text("\(Int(context.state.progress * 100))% Complete")
                            .font(.caption.bold())
                            .foregroundStyle(.primary)
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                // Compact leading: app icon
                Image("apexbeat-sm-color")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 24, height: 24)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            } compactTrailing: {
                // Compact trailing: progress ring
                progressRing(progress: context.state.progress, size: 24)
            } minimal: {
                // Minimal: small progress ring
                progressRing(progress: context.state.progress, size: 22)
            }
        }
    }

    // MARK: - Lock Screen View

    @ViewBuilder
    private func lockScreenView(context: ActivityViewContext<LessonActivityAttributes>) -> some View {
        HStack(spacing: 12) {
            Image("apexbeat-sm-color")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 2) {
                Text(context.attributes.lessonTitle)
                    .font(.headline)
                    .lineLimit(1)
                Text(context.state.currentSection)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            progressRing(progress: context.state.progress, size: 40)
        }
        .padding(16)
    }

    // MARK: - Progress Ring

    private func progressRing(progress: Double, size: CGFloat) -> some View {
        ZStack {
            Circle()
                .stroke(.tertiary, lineWidth: size > 30 ? 3 : 2)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: size > 30 ? 3 : 2, lineCap: .round))
                .rotationEffect(.degrees(-90))

            Text("\(Int(progress * 100))%")
                .font(.system(size: size * 0.28, weight: .bold, design: .rounded))
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Previews

extension LessonActivityAttributes {
    fileprivate static var preview: LessonActivityAttributes {
        LessonActivityAttributes(lessonTitle: "Liver", totalQuestions: 30)
    }
}

extension LessonActivityAttributes.ContentState {
    fileprivate static var reading: LessonActivityAttributes.ContentState {
        LessonActivityAttributes.ContentState(progress: 0.70, currentSection: "Reading")
    }

    fileprivate static var flashcards: LessonActivityAttributes.ContentState {
        LessonActivityAttributes.ContentState(progress: 0.85, currentSection: "Flashcards")
    }
}

#Preview("Notification", as: .content, using: LessonActivityAttributes.preview) {
    ApexbeatWidgetsLiveActivity()
} contentStates: {
    LessonActivityAttributes.ContentState.reading
    LessonActivityAttributes.ContentState.flashcards
}
