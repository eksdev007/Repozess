import AppKit
import ReposesInspectorUI
import ReposesSemanticGraphModel
import ReposesSemanticStyle
import ReposesWorkspaceFeature
import SwiftUI

package struct WorkspaceInspectorView: View {
    let state: WorkspaceState
    @State private var context: InspectorContextModel
    @State private var selectedConnectionID: String?

    init(state: WorkspaceState) {
        self.state = state
        _context = State(initialValue: InspectorContextModel(state: state))
    }

    package var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                if let node = context.node {
                    IdentitySection(node: node)

                    if node.signalGroups.isEmpty == false {
                        SemanticSignalsSection(groups: node.signalGroups)
                    }

                    if node.sourceGroups.isEmpty == false {
                        SourceSurfaceSection(node: node)
                    }

                    if node.relationshipGroups.isEmpty == false {
                        KeyRelationshipsSection(
                            groups: node.relationshipGroups,
                            selectedConnectionID: $selectedConnectionID,
                            onFocus: focusRelationship,
                            onOpenSource: openRelationshipSource,
                            onRevealInFinder: revealRelationshipInFinder,
                            onPin: pinRelationship
                        )
                    }

                    if node.explainability.isEmpty == false {
                        WhyWeKnowSection(items: node.explainability)
                    }
                } else {
                    WorkspaceContextEmptyState(context: context.workspace)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .textSelection(.enabled)
        .navigationTitle("Context Panel")
        .onAppear {
            refreshContext()
        }
        .onChange(of: state.canvasContentToken) { _, _ in
            refreshContext()
        }
        .onChange(of: state.workspaceTitle) { _, _ in
            refreshContext()
        }
        .onChange(of: state.selectedSemanticNodeID) { _, _ in
            selectedConnectionID = nil
        }
    }

    @MainActor
    private func refreshContext() {
        context = InspectorContextModel(state: state)
    }

    @MainActor
    private func focusRelationship(_ item: InspectorRelationshipItem) {
        state.selectSemanticNode(id: item.connection.nodeID)
    }

    @MainActor
    private func openRelationshipSource(_ item: InspectorRelationshipItem) {
        guard let fileURL = relationshipFileURL(for: item) else {
            return
        }
        NSWorkspace.shared.open(fileURL)
    }

    @MainActor
    private func revealRelationshipInFinder(_ item: InspectorRelationshipItem) {
        guard let fileURL = relationshipFileURL(for: item) else {
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting([fileURL])
    }

    @MainActor
    private func pinRelationship(_ item: InspectorRelationshipItem) {
        state.addAssistantContextNode(id: item.connection.nodeID)
    }

    @MainActor
    private func relationshipFileURL(for item: InspectorRelationshipItem) -> URL? {
        state.semanticGraph.node(id: item.connection.nodeID)?.fileURL
    }
}

private struct WorkspaceContextEmptyState: View {
    let context: InspectorWorkspaceContext

    package var body: some View {
        InspectorSectionCard(
            title: context.title,
            subtitle: "",
            kind: lensKind
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Text(context.lensTitle)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.primary)

                SemanticTokenRow(
                    tokens: context.prompts,
                    style: .badge,
                    kind: lensKind,
                    emphasis: .related
                )
            }
        }
    }

    private var lensKind: SemanticVisualKind {
        context.lens.visualKind
    }
}

private struct IdentitySection: View {
    let node: InspectorNodeContext

    package var body: some View {
        InspectorSectionCard(
            title: node.title,
            subtitle: "",
            kind: node.kind.visualKind
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if let signature = node.signature, signature.isEmpty == false {
                    SemanticHighlightedSnippet(
                        line: signature,
                        kind: node.kind.visualKind,
                        emphasis: .focus,
                        lineLimit: 3
                    )
                }

                VStack(alignment: .leading, spacing: 8) {
                    if let locationLabel = node.locationLabel {
                        Label(locationLabel, systemImage: "mappin.and.ellipse")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    if node.relativePath.isEmpty == false {
                        Text(node.relativePath)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }

                    if node.roleBadges.isEmpty == false {
                        SemanticTokenRow(
                            tokens: node.roleBadges,
                            style: .badge,
                            kind: node.kind.visualKind,
                            emphasis: .related
                        )
                    }
                }
            }
        }
    }
}

private struct SemanticSignalsSection: View {
    let groups: [InspectorSignalGroup]

    package var body: some View {
        InspectorSectionCard(
            title: "Semantic Signals",
            subtitle: "",
            kind: .state
        ) {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(group.category.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(group.category.visualColor)
                            .tracking(0.5)
                            .textCase(.uppercase)

                        SemanticTokenRow(
                            tokens: group.tokens,
                            style: .badge,
                            kind: group.category.visualKind,
                            emphasis: .related
                        )
                    }
                }
            }
        }
    }
}

private struct SourceSurfaceSection: View {
    let node: InspectorNodeContext

    package var body: some View {
        InspectorSectionCard(
            title: "Source Surface",
            subtitle: "",
            kind: node.kind.visualKind
        ) {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(node.sourceGroups) { group in
                    SemanticHighlightedSnippetGroup(
                        title: group.title,
                        lines: group.lines,
                        kind: node.kind.visualKind,
                        emphasis: .related,
                        lineLimit: 3
                    )
                }
            }
        }
    }
}

private struct KeyRelationshipsSection: View {
    let groups: [InspectorRelationshipGroup]
    @Binding var selectedConnectionID: String?
    let onFocus: @MainActor (InspectorRelationshipItem) -> Void
    let onOpenSource: @MainActor (InspectorRelationshipItem) -> Void
    let onRevealInFinder: @MainActor (InspectorRelationshipItem) -> Void
    let onPin: @MainActor (InspectorRelationshipItem) -> Void

    package var body: some View {
        InspectorSectionCard(
            title: "Key Relationships",
            subtitle: "",
            kind: .dependency
        ) {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(groups) { group in
                    VStack(alignment: .leading, spacing: 12) {
                        Text(group.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(group.category.visualColor)
                            .tracking(0.5)
                            .textCase(.uppercase)

                        ForEach(Array(group.items.enumerated()), id: \.element.id) { index, item in
                            Button {
                                selectedConnectionID = selectedConnectionID == item.id ? nil : item.id
                            } label: {
                                RelationshipRow(
                                    item: item,
                                    kind: group.category.visualKind,
                                    isExpanded: selectedConnectionID == item.id
                                )
                            }
                            .buttonStyle(.plain)

                            if selectedConnectionID == item.id {
                                RelationshipActionRow(
                                    item: item,
                                    kind: group.category.visualKind,
                                    onFocus: onFocus,
                                    onOpenSource: onOpenSource,
                                    onRevealInFinder: onRevealInFinder,
                                    onPin: onPin
                                )
                            }

                            if index < group.items.count - 1 {
                                Divider()
                                    .overlay(.primary.opacity(0.04))
                                    .padding(.leading, 15)
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct RelationshipActionRow: View {
    let item: InspectorRelationshipItem
    let kind: SemanticVisualKind
    let onFocus: @MainActor (InspectorRelationshipItem) -> Void
    let onOpenSource: @MainActor (InspectorRelationshipItem) -> Void
    let onRevealInFinder: @MainActor (InspectorRelationshipItem) -> Void
    let onPin: @MainActor (InspectorRelationshipItem) -> Void

    package var body: some View {
        HStack(spacing: 8) {
            relationshipAction("Focus", systemImage: "scope") {
                onFocus(item)
            }
            relationshipAction("Open", systemImage: "doc.text.magnifyingglass") {
                onOpenSource(item)
            }
            relationshipAction("Reveal", systemImage: "folder") {
                onRevealInFinder(item)
            }
            relationshipAction("Pin", systemImage: "pin") {
                onPin(item)
            }
        }
        .padding(.leading, 18)
        .padding(.top, 2)
    }

    private func relationshipAction(
        _ title: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.caption.weight(.semibold))
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .tint(SemanticStyleTokens.tint(for: kind))
        .help("\(title) \(item.connection.nodeTitle)")
    }
}

private struct RelationshipRow: View {
    let item: InspectorRelationshipItem
    let kind: SemanticVisualKind
    let isExpanded: Bool

    package var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                Circle()
                    .fill(SemanticStyleTokens.tint(for: kind).opacity(0.9))
                    .frame(width: 6, height: 6)
                    .padding(.top, 8)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(item.connection.nodeTitle)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)

                        SemanticToken(
                            text: item.connection.nodeKind.title,
                            style: .badge,
                            kind: item.connection.nodeKind.visualKind,
                            emphasis: .related
                        )
                    }

                    Text(item.summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 12)

                Image(systemName: isExpanded ? "chevron.down.circle.fill" : "chevron.right.circle")
                    .font(.caption)
                    .foregroundStyle(kind == .neutral ? Color.secondary.opacity(0.7) : SemanticStyleTokens.tint(for: kind).opacity(0.9))
            }

            SemanticTokenRow(
                tokens: item.support,
                style: .badge,
                kind: kind,
                emphasis: .related
            )

            if isExpanded, let reason = item.reason {
                Text(reason)
                    .font(.subheadline)
                    .foregroundStyle(.primary.opacity(0.82))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 18)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 2)
    }
}

private struct WhyWeKnowSection: View {
    let items: [InspectorExplainabilityItem]

    package var body: some View {
        InspectorSectionCard(
            title: "Why We Know",
            subtitle: "",
            kind: .warning
        ) {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(items) { item in
                    SemanticInspectorCallout(
                        title: item.title,
                        message: item.message,
                        tokens: item.support,
                        kind: .warning
                    )
                }
            }
        }
    }
}

private extension InspectorSemanticCategory {
    var visualKind: SemanticVisualKind {
        switch self {
        case .state:
            return .state
        case .concurrency:
            return .async
        case .protocols:
            return .protocolType
        case .dependency:
            return .dependency
        case .structure:
            return .structural
        case .codeShape:
            return .file
        }
    }

    var visualColor: Color {
        SemanticStyleTokens.tint(for: visualKind)
    }
}
