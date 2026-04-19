import ReposesSemanticGraphModel
import ReposesWorkspaceFeature
import ReposesWorkspaceModel
import SwiftUI

package struct WorkspaceSidebarView: View {
    let state: WorkspaceState
    @State private var rootExpanded = true

    package var body: some View {
        let relevanceByPath = semanticRelevanceByPath

        Group {
            if let root = state.workspaceRoot {
                List(selection: selectionBinding) {
                    DisclosureGroup(isExpanded: $rootExpanded) {
                        OutlineGroup(root.children ?? [], children: \.children) { node in
                            WorkspaceSidebarRow(
                                node: node,
                                relevanceCount: relevanceCount(for: node, in: relevanceByPath)
                            )
                                .tag(Optional(node.url))
                        }
                    } label: {
                        WorkspaceSidebarRow(
                            node: root,
                            emphasize: true,
                            relevanceCount: relevanceCount(for: root, in: relevanceByPath)
                        )
                            .tag(Optional(root.url))
                    }
                }
                .listStyle(.sidebar)
                .controlSize(.small)
                .scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, 24)
                .safeAreaInset(edge: .bottom) {
                    SidebarFooter(
                        lens: state.activeLens,
                        workspaceTitle: state.workspaceTitle,
                        nodeCount: state.semanticGraph.nodes.count,
                        scopeLabel: state.graphScopeLabel
                    )
                }
                .background(Color(nsColor: .windowBackgroundColor))
            } else {
                ContentUnavailableView(
                    "No Repository Open",
                    systemImage: "folder.badge.plus",
                    description: Text("Choose a folder to populate the repository navigator.")
                )
            }
        }
        .navigationTitle(state.workspaceTitle)
    }

    private var selectionBinding: Binding<URL?> {
        Binding(
            get: { state.selectedItemURL },
            set: { state.selectFileURL($0) }
        )
    }

    private var semanticRelevanceByPath: [String: Int] {
        var counts: [String: Int] = [:]
        for node in state.semanticGraph.nodes {
            counts[node.fileURL.standardizedFileURL.path, default: 0] += 1
        }
        return counts
    }

    private func relevanceCount(for node: FileTreeNode, in counts: [String: Int]) -> Int {
        let path = node.url.standardizedFileURL.path
        if node.isDirectory {
            let prefix = path.hasSuffix("/") ? path : "\(path)/"
            return counts.reduce(0) { partial, entry in
                entry.key.hasPrefix(prefix) ? partial + entry.value : partial
            }
        }
        return counts[path] ?? 0
    }
}

private struct WorkspaceSidebarRow: View {
    let node: FileTreeNode
    var emphasize = false
    var relevanceCount = 0

    package var body: some View {
        HStack(spacing: 8) {
            Image(systemName: node.symbolName)
                .foregroundStyle(node.isDirectory ? .secondary : .tertiary)
                .frame(width: 16)

            VStack(alignment: .leading, spacing: 2) {
                Text(node.displayName)
                    .font(emphasize ? .body.weight(.semibold) : .body)
                    .lineLimit(1)

                if relevanceCount > 0 {
                    Text("\(relevanceCount) relevant \(relevanceCount == 1 ? "symbol" : "symbols")")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 6)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct SidebarFooter: View {
    let lens: WorkspaceLens
    let workspaceTitle: String
    let nodeCount: Int
    let scopeLabel: String?

    package var body: some View {
        VStack(spacing: 0) {
            Divider()

            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Label(lens.shortTitle, systemImage: lens.symbolName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)

                Spacer(minLength: 12)

                Text("\(nodeCount) symbols")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)

            HStack {
                Text(scopeLabel.map { "Scope: \($0)" } ?? workspaceTitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.top, 2)
            .padding(.bottom, 10)
        }
        .background(.regularMaterial)
    }
}
