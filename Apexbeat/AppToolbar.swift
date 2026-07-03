//
//  AppToolbar.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 25/03/2026.
//

import SwiftUI

struct AppToolbar: ViewModifier {
    @State private var showAIDrawer = false
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        ProfileView()
                    } label: {
                        Image(systemName: "person.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showAIDrawer = true
                    } label: {
                        Image(systemName: "sparkles")
                            .foregroundStyle(colorScheme == .dark ? Color("SecondaryColor") : Color("AccentColor"))
                    }

                    NavigationLink {
                        NotesView()
                    } label: {
                        Image(systemName: "note.text")
                    }
                }
            }
            .sheet(isPresented: $showAIDrawer) {
                AIDrawerView()
            }
    }
}

extension View {
    func appToolbar() -> some View {
        modifier(AppToolbar())
    }
}
