//
//  SplashScreenView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 25/03/2026.
//

import SwiftUI

struct SplashScreenView: View {
    var body: some View {
        ZStack {
            Color(red: 0.1, green: 0.34, blue: 1.0)
                .ignoresSafeArea()

            Image("apexbeat-full-white")
                .resizable()
                .scaledToFit()
                .frame(width: 250)
        }
    }
}

#Preview {
    SplashScreenView()
}
