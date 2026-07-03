//
//  LessonActivityAttributes.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 26/03/2026.
//

import ActivityKit
import Foundation

struct LessonActivityAttributes: ActivityAttributes {
    /// Static data that doesn't change during the Live Activity
    var lessonTitle: String
    var totalQuestions: Int

    /// Dynamic data that updates during the Live Activity
    struct ContentState: Codable, Hashable {
        var progress: Double // 0.0 to 1.0
        var currentSection: String
    }
}
