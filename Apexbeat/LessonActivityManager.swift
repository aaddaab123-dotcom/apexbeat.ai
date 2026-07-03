//
//  LessonActivityManager.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 26/03/2026.
//

import ActivityKit
import Foundation
import Observation

@Observable
final class LessonActivityManager {
    static let shared = LessonActivityManager()

    private var currentActivity: Activity<LessonActivityAttributes>?

    private init() {}

    /// Starts a Live Activity for the given lesson
    func startActivity(lesson: Lesson) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let attributes = LessonActivityAttributes(
            lessonTitle: lesson.title,
            totalQuestions: lesson.questionCount
        )

        let initialState = LessonActivityAttributes.ContentState(
            progress: lesson.progress,
            currentSection: "Reading"
        )

        let content = ActivityContent(state: initialState, staleDate: nil)

        do {
            currentActivity = try Activity.request(
                attributes: attributes,
                content: content
            )
        } catch {
            print("Failed to start Live Activity: \(error)")
        }
    }

    /// Updates the Live Activity with new progress and section
    func updateActivity(progress: Double, section: String) async {
        guard let activity = currentActivity else { return }

        let updatedState = LessonActivityAttributes.ContentState(
            progress: progress,
            currentSection: section
        )

        let content = ActivityContent(state: updatedState, staleDate: nil)
        await activity.update(content)
    }

    /// Ends the Live Activity
    func endActivity() async {
        guard let activity = currentActivity else { return }

        let finalState = LessonActivityAttributes.ContentState(
            progress: 1.0,
            currentSection: "Completed"
        )

        let content = ActivityContent(state: finalState, staleDate: nil)
        await activity.end(content, dismissalPolicy: .default)
        currentActivity = nil
    }
}
