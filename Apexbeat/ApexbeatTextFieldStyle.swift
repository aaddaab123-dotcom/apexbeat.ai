//
//  ApexbeatTextFieldStyle.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 25/03/2026.
//

import SwiftUI

struct ApexbeatTextFieldStyle: ViewModifier {
    var icon: String?
    var helperText: String?
    var isFocused: Bool

    func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                if let icon {
                    Image(systemName: icon)
                        .foregroundStyle(isFocused ? Color.accentColor : .secondary)
                        .frame(width: 20)
                }

                content
            }
            .padding()
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(
                        Color.accentColor.opacity(isFocused ? 1.0 : 0.3),
                        lineWidth: 1
                    )
            )
            .animation(.easeInOut(duration: 0.2), value: isFocused)

            if let helperText {
                Text(helperText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 4)
            }
        }
    }
}

extension View {
    func apexbeatTextField(
        icon: String? = nil,
        helperText: String? = nil,
        isFocused: Bool = false
    ) -> some View {
        modifier(ApexbeatTextFieldStyle(
            icon: icon,
            helperText: helperText,
            isFocused: isFocused
        ))
    }
}
