//
//  ExamPaperDetailView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 26/03/2026.
//

import SwiftUI
import PDFKit

// MARK: - PDF Controller

@Observable
@MainActor
final class PDFController {
    weak var pdfView: PDFView?
    var canZoomIn: Bool = false
    var canZoomOut: Bool = false

    func zoomIn() {
        pdfView?.zoomIn(nil)
        refreshZoomState()
    }

    func zoomOut() {
        pdfView?.zoomOut(nil)
        refreshZoomState()
    }

    func refreshZoomState() {
        canZoomIn = pdfView?.canZoomIn ?? false
        canZoomOut = pdfView?.canZoomOut ?? false
    }
}

// MARK: - Detail View

struct ExamPaperDetailView: View {
    let examPaper: ExamPaper

    @Environment(ExamPaperService.self) private var examService
    @State private var pdfDocument: PDFDocument?
    @State private var isLoading = true
    @State private var loadError: String?
    @State private var pdfController = PDFController()

    var body: some View {
        VStack(spacing: 0) {
            headerBar

            pdfContent

            Spacer(minLength: 0)
        }
        .navigationTitle("Exam Paper: \(examPaper.title)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 2) {
                    Text("Exam Paper: \(examPaper.title)")
                        .font(.headline)
                    Text(examPaper.unit)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .task {
            await loadPDF()
            await examService.recordView(paperId: examPaper.apiId)
        }
    }

    // MARK: - Loading

    private func loadPDF() async {
        isLoading = true
        defer { isLoading = false }

        guard let presigned = await examService.fetchPresignedURL(paperId: examPaper.apiId),
              let url = URL(string: presigned.url) else {
            loadError = examService.errorMessage ?? "Unable to load paper"
            return
        }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let doc = PDFDocument(data: data) {
                pdfDocument = doc
            } else {
                loadError = "Could not open PDF"
            }
        } catch {
            loadError = error.localizedDescription
        }
    }

    // MARK: - Header Bar

    private var headerBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(examPaper.title)
                    .font(.title3.bold())
                if !examPaper.unit.isEmpty {
                    Text(examPaper.unit)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Text(examPaper.module)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.accentColor)
                .clipShape(Capsule())
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
    }

    // MARK: - PDF Content

    @ViewBuilder
    private var pdfContent: some View {
        if isLoading {
            ProgressView("Loading paper…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = loadError {
            ContentUnavailableView(
                "Couldn't load paper",
                systemImage: "exclamationmark.triangle",
                description: Text(error)
            )
        } else if let document = pdfDocument {
            ZStack(alignment: .bottomTrailing) {
                PDFKitView(document: document, controller: pdfController)
                    .ignoresSafeArea(edges: .bottom)

                zoomControls
                    .padding(.trailing, 16)
                    .padding(.bottom, 24)
            }
        } else {
            ContentUnavailableView(
                "Paper unavailable",
                systemImage: "doc.text"
            )
        }
    }

    // MARK: - Zoom Controls

    private var zoomControls: some View {
        GlassEffectContainer(spacing: 8) {
            VStack(spacing: 8) {
                Button {
                    pdfController.zoomIn()
                } label: {
                    Image(systemName: "plus")
                        .font(.title3.weight(.semibold))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.glass)
                .disabled(!pdfController.canZoomIn)

                Button {
                    pdfController.zoomOut()
                } label: {
                    Image(systemName: "minus")
                        .font(.title3.weight(.semibold))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.glass)
                .disabled(!pdfController.canZoomOut)
            }
        }
    }
}

// MARK: - PDFKit Bridge

private struct PDFKitView: UIViewRepresentable {
    let document: PDFDocument
    let controller: PDFController

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.document = document
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.usePageViewController(false)
        controller.pdfView = view

        NotificationCenter.default.addObserver(
            forName: .PDFViewScaleChanged,
            object: view,
            queue: .main
        ) { _ in
            Task { @MainActor in
                controller.refreshZoomState()
            }
        }

        DispatchQueue.main.async {
            controller.refreshZoomState()
        }

        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if uiView.document !== document {
            uiView.document = document
            controller.pdfView = uiView
            DispatchQueue.main.async {
                controller.refreshZoomState()
            }
        }
    }
}

#Preview {
    NavigationStack {
        ExamPaperDetailView(examPaper: ExamPaper.samples[0])
            .environment(ExamPaperService())
    }
}
