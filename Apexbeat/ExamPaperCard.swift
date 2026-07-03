//
//  ExamPaperCard.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 26/03/2026.
//

import SwiftUI

// MARK: - Exam Paper Model

struct ExamPaper: Identifiable, Hashable {
    var apiId: String
    var title: String
    var unit: String
    var module: String

    var id: String { apiId }
}

// MARK: - Exam Paper Card

struct ExamPaperCard: View {
    let examPaper: ExamPaper

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Hero: mesh gradient with paper icon
            ZStack {
                MeshGradient(width: 3, height: 3, points: [
                    .init(0, 0), .init(0.5, 0), .init(1, 0),
                    .init(0, 0.5), .init(0.5, 0.5), .init(1, 0.5),
                    .init(0, 1), .init(0.5, 1), .init(1, 1)
                ], colors: [
                    Color("SolidColor"),                Color("AccentColor").opacity(0.8), Color("AccentColor"),
                    Color("AccentColor").opacity(0.6),  Color("SolidColor"),               Color("AccentColor").opacity(0.7),
                    Color("AccentColor").opacity(0.9),  Color("SolidColor"),               Color("SecondaryColor").opacity(0.35)
                ])

                decorativeShapes
                NoiseTexture(intensity: 0.06)

                Image(systemName: "doc.text.fill")
                    .font(.system(size: 38, weight: .light))
                    .foregroundStyle(.white.opacity(0.95))
            }
            .frame(height: 110)
            .clipShape(UnevenRoundedRectangle(
                topLeadingRadius: 16,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 16
            ))

            // Content
            VStack(alignment: .leading, spacing: 6) {
                Text(examPaper.title)
                    .font(.subheadline.bold())
                    .lineLimit(2)
                    .frame(minHeight: 36, alignment: .topLeading)

                if !examPaper.unit.isEmpty {
                    Label(examPaper.unit, systemImage: "book.closed")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Decorative Shapes

    private var decorativeShapes: some View {
        GeometryReader { geo in
            ZStack {
                Circle()
                    .stroke(.white.opacity(0.08), lineWidth: 1)
                    .frame(width: 120, height: 120)
                    .position(x: geo.size.width * 0.75, y: geo.size.height * 0.25)

                Circle()
                    .stroke(.white.opacity(0.05), lineWidth: 1.5)
                    .frame(width: 160, height: 160)
                    .position(x: geo.size.width * 0.4, y: geo.size.height * 0.7)

                Circle()
                    .stroke(.white.opacity(0.06), lineWidth: 1)
                    .frame(width: 70, height: 70)
                    .position(x: geo.size.width * 0.15, y: geo.size.height * 0.7)
            }
        }
    }
}

// MARK: - Sample Data

extension ExamPaper {
    static let samples: [ExamPaper] = [
        ExamPaper(apiId: "sample-1", title: "Cranial Nerves", unit: "Unit 9", module: "Histology"),
        ExamPaper(apiId: "sample-2", title: "Cardiac Conduction", unit: "Unit 5", module: "Cardiology"),
        ExamPaper(apiId: "sample-3", title: "Renal Physiology", unit: "Unit 7", module: "Medicine"),
        ExamPaper(apiId: "sample-4", title: "Pulmonary Function", unit: "Unit 3", module: "Histology"),
    ]
}

#Preview {
    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
        ForEach(ExamPaper.samples.prefix(4)) { paper in
            ExamPaperCard(examPaper: paper)
        }
    }
    .padding()
}
