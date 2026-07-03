//
//  MindMapView.swift
//  Apexbeat
//
//  Created by Abdul Moeez on 25/03/2026.
//

import SwiftUI

// MARK: - Mind Map Node Model

@Observable
class MindMapNode: Identifiable {
    let id = UUID()
    let title: String
    let depth: Int
    var children: [MindMapNode]
    var isExpanded: Bool

    init(title: String, depth: Int = 0, children: [MindMapNode] = [], isExpanded: Bool = true) {
        self.title = title
        self.depth = depth
        self.children = children
        self.isExpanded = isExpanded
    }
}

extension MindMapNode {
    static func sampleTree(for lessonTitle: String) -> MindMapNode {
        MindMapNode(title: lessonTitle, depth: 0, children: [
            MindMapNode(title: "Anatomy", depth: 1, children: [
                MindMapNode(title: "Gross Structure", depth: 2),
                MindMapNode(title: "Lobes & Segments", depth: 2),
                MindMapNode(title: "Ligaments", depth: 2),
            ]),
            MindMapNode(title: "Histology", depth: 1, children: [
                MindMapNode(title: "Lobules", depth: 2),
                MindMapNode(title: "Hepatocytes", depth: 2),
                MindMapNode(title: "Sinusoids", depth: 2),
            ]),
            MindMapNode(title: "Vasculature", depth: 1, children: [
                MindMapNode(title: "Portal Vein", depth: 2),
                MindMapNode(title: "Hepatic Artery", depth: 2),
                MindMapNode(title: "Hepatic Veins", depth: 2),
            ]),
            MindMapNode(title: "Function", depth: 1, children: [
                MindMapNode(title: "Metabolism", depth: 2),
                MindMapNode(title: "Bile Production", depth: 2),
                MindMapNode(title: "Detoxification", depth: 2),
            ]),
            MindMapNode(title: "Pathology", depth: 1, children: [
                MindMapNode(title: "Cirrhosis", depth: 2),
                MindMapNode(title: "Hepatitis", depth: 2),
            ]),
        ])
    }
}

// MARK: - Positioned Node (layout result)

struct PositionedNode: Identifiable {
    let id: UUID
    let node: MindMapNode
    let position: CGPoint
    let parentPosition: CGPoint?
}

// MARK: - Mind Map Layout Engine

struct MindMapLayout {
    private static let horizontalSpacing: CGFloat = 160
    private static let nodeHeight: CGFloat = 44
    private static let verticalGap: CGFloat = 16

    static func layout(root: MindMapNode) -> [PositionedNode] {
        var result: [PositionedNode] = []
        let rootPos = CGPoint.zero

        result.append(PositionedNode(id: root.id, node: root, position: rootPos, parentPosition: nil))

        if root.isExpanded {
            layoutChildren(of: root, parentPos: rootPos, result: &result)
        }

        return result
    }

    /// Measures the total vertical extent of a node's visible subtree.
    private static func subtreeHeight(of node: MindMapNode) -> CGFloat {
        guard node.isExpanded, !node.children.isEmpty else {
            return nodeHeight
        }
        let childrenHeight = node.children.map { subtreeHeight(of: $0) }.reduce(0, +)
        let gaps = CGFloat(node.children.count - 1) * verticalGap
        return childrenHeight + gaps
    }

    private static func layoutChildren(of node: MindMapNode, parentPos: CGPoint, result: inout [PositionedNode]) {
        let children = node.children
        guard !children.isEmpty else { return }

        // Measure each child's subtree height
        let heights = children.map { subtreeHeight(of: $0) }
        let totalHeight = heights.reduce(0, +) + CGFloat(children.count - 1) * verticalGap

        // Start so the group is vertically centered on the parent
        var currentY = parentPos.y - totalHeight / 2

        for (index, child) in children.enumerated() {
            let childCenterY = currentY + heights[index] / 2
            let childPos = CGPoint(
                x: parentPos.x + horizontalSpacing,
                y: childCenterY
            )

            result.append(PositionedNode(id: child.id, node: child, position: childPos, parentPosition: parentPos))

            if child.isExpanded {
                layoutChildren(of: child, parentPos: childPos, result: &result)
            }

            currentY += heights[index] + verticalGap
        }
    }
}

// MARK: - Mind Map Section View (for LessonDetailView)

struct MindMapSectionView: View {
    let lesson: Lesson
    @State private var rootNode: MindMapNode
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var scale: CGFloat = 0.65
    @State private var lastScale: CGFloat = 0.65

    private let haptic = UIImpactFeedbackGenerator(style: .light)

    init(lesson: Lesson) {
        self.lesson = lesson
        if let markdown = lesson.mindMapMarkdown {
            _rootNode = State(wrappedValue: Self.parseMarkdownToTree(markdown, fallbackTitle: lesson.title))
        } else {
            _rootNode = State(wrappedValue: MindMapNode.sampleTree(for: lesson.title))
        }
    }

    private static func parseMarkdownToTree(_ markdown: String, fallbackTitle: String) -> MindMapNode {
        let lines = markdown.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        let root = MindMapNode(title: fallbackTitle, depth: 0)
        var stack: [(node: MindMapNode, level: Int)] = [(root, 0)]

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            var level = 0
            if trimmed.hasPrefix("##### ") { level = 5 }
            else if trimmed.hasPrefix("#### ") { level = 4 }
            else if trimmed.hasPrefix("### ") { level = 3 }
            else if trimmed.hasPrefix("## ") { level = 2 }
            else if trimmed.hasPrefix("# ") { level = 1 }
            else { continue }

            let title = trimmed.drop(while: { $0 == "#" || $0 == " " })
            guard !title.isEmpty else { continue }

            if level == 1 {
                root.children.removeAll()
                stack = [(root, 0)]
                let node = MindMapNode(title: String(title), depth: 0)
                root.children.removeAll()
                root.children.append(node) // won't use directly, root title stays
                // Actually, set root title
                // Can't mutate root.title since it's let. Just treat level 1 as root-equivalent.
                // Skip adding and just update stack
                root.children.removeAll()
                stack = [(root, 0)]
                continue
            }

            let node = MindMapNode(title: String(title), depth: level - 1)

            while stack.count > 1 && stack.last!.level >= level {
                stack.removeLast()
            }

            stack.last!.node.children.append(node)
            stack.append((node, level))
        }

        return root
    }

    var body: some View {
        GeometryReader { geo in
            let positioned = MindMapLayout.layout(root: rootNode)
            let center = CGPoint(x: geo.size.width * 0.15, y: geo.size.height / 2)

            ZStack {
                // Background
                Color(.systemBackground)

                // Canvas — single group so lines and nodes share coordinate space
                Canvas { context, size in
                    // Draw connection lines
                    for item in positioned where item.parentPosition != nil {
                        var path = Path()
                        let from = CGPoint(
                            x: item.parentPosition!.x + center.x,
                            y: item.parentPosition!.y + center.y
                        )
                        let to = CGPoint(
                            x: item.position.x + center.x,
                            y: item.position.y + center.y
                        )
                        path.move(to: from)
                        let midX = (from.x + to.x) / 2
                        path.addCurve(
                            to: to,
                            control1: CGPoint(x: midX, y: from.y),
                            control2: CGPoint(x: midX, y: to.y)
                        )
                        let lineColor: Color = item.node.depth <= 1
                            ? Color.accentColor.opacity(0.3)
                            : Color("SecondaryColor").opacity(0.3)
                        context.stroke(path, with: .color(lineColor), lineWidth: 2.5)
                    }
                }
                .allowsHitTesting(false)
                .offset(offset)
                .scaleEffect(scale)

                // Node views
                ForEach(positioned) { item in
                    MindMapNodeView(node: item.node) {
                        haptic.impactOccurred()
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                            item.node.isExpanded.toggle()
                        }
                    }
                    .position(x: item.position.x + center.x,
                              y: item.position.y + center.y)
                }
                .offset(offset)
                .scaleEffect(scale)
            }
            .gesture(
                DragGesture()
                    .onChanged { value in
                        offset = CGSize(
                            width: lastOffset.width + value.translation.width,
                            height: lastOffset.height + value.translation.height
                        )
                    }
                    .onEnded { _ in
                        lastOffset = offset
                    }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        scale = min(max(lastScale * value, 0.3), 2.0)
                    }
                    .onEnded { _ in
                        lastScale = scale
                    }
            )
            .clipped()
            .overlay(alignment: .topLeading) {
                legend
            }
        }
        .frame(minHeight: 500)
    }

    // MARK: - Legend

    private var legend: some View {
        HStack(spacing: 12) {
            HStack(spacing: 4) {
                Circle().fill(Color.accentColor).frame(width: 8, height: 8)
                Text("Root")
            }
            HStack(spacing: 4) {
                Circle().fill(Color.accentColor.opacity(0.3)).frame(width: 8, height: 8)
                Text("Branch")
            }
            HStack(spacing: 4) {
                Circle().fill(Color("SecondaryColor").opacity(0.4)).frame(width: 8, height: 8)
                Text("Leaf")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(10)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .padding()
    }
}

// MARK: - Node View

struct MindMapNodeView: View {
    var node: MindMapNode
    let onTap: () -> Void

    private var nodeColor: Color {
        switch node.depth {
        case 0: Color.accentColor
        case 1: Color.accentColor.opacity(0.3)
        default: Color("SecondaryColor").opacity(0.4)
        }
    }

    private var textColor: Color {
        node.depth == 0 ? .white : .primary
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 6) {
                Text(node.title)
                    .font(node.depth == 0 ? .headline : .subheadline)
                    .fontWeight(node.depth == 0 ? .bold : .medium)

                if !node.children.isEmpty {
                    Image(systemName: node.isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.bold))
                }
            }
            .foregroundStyle(textColor)
            .padding(.horizontal, node.depth == 0 ? 28 : 18)
            .padding(.vertical, node.depth == 0 ? 16 : 10)
            .background(nodeColor)
            .clipShape(Capsule())
            .shadow(color: nodeColor.opacity(0.3), radius: 4, y: 2)
        }
    }
}

#Preview {
    NavigationStack {
        ScrollView {
            MindMapSectionView(lesson: Lesson.samples[0])
        }
    }
}
