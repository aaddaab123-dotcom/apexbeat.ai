//
//  MainTabView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 25/03/2026.
//

import SwiftUI

enum AppTab: String, Hashable {
    case dashboard
    case study
    case practice
    case exams
    case search
}

struct MainTabView: View {
    @Binding var pendingTab: AppTab?
    @State private var selectedTab: AppTab = .dashboard

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Dashboard", systemImage: "square.grid.2x2", value: AppTab.dashboard) {
                DashboardView()
            }
            Tab("Study", systemImage: "book.closed", value: AppTab.study) {
                StudyView()
            }
            Tab("Practice", systemImage: "pencil", value: AppTab.practice) {
                PracticeView()
            }
            Tab("Exams", systemImage: "doc.text", value: AppTab.exams) {
                ExamsView()
            }
            Tab(value: AppTab.search, role: .search) {
                SearchView()
            }
        }
        .onChange(of: pendingTab) { _, tab in
            guard let tab else { return }
            selectedTab = tab
            pendingTab = nil
        }
        .onAppear {
            guard let tab = pendingTab else { return }
            selectedTab = tab
            pendingTab = nil
        }
    }
}

#Preview {
    MainTabView(pendingTab: .constant(nil))
}
