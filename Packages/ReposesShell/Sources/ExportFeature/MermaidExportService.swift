import AppKit
import Foundation
import ReposesSemanticGraphModel
import UniformTypeIdentifiers

package enum MermaidExportError: LocalizedError {
    case userCancelled

    package var errorDescription: String? {
        switch self {
        case .userCancelled:
            return "Export was cancelled."
        }
    }
}

@MainActor
package enum MermaidExportService {
    package static func exportProjectionAsMermaid(
        _ projection: SemanticGraphProjection,
        backingGraph: SemanticGraph? = nil,
        defaultName: String
    ) throws -> URL {
        let content = mermaid(from: projection, backingGraph: backingGraph)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.nameFieldStringValue = sanitizedFilename(defaultName) + ".mmd"
        panel.title = "Export Graph as Mermaid"
        panel.prompt = "Export"

        guard panel.runModal() == .OK, let url = panel.url else {
            throw MermaidExportError.userCancelled
        }

        try content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    package static func exportSemanticGraphAsMermaid(
        _ graph: SemanticGraph,
        defaultName: String
    ) throws -> URL {
        let content = mermaid(from: graph)
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.nameFieldStringValue = sanitizedFilename(defaultName) + ".mmd"
        panel.title = "Export Full Graph as Mermaid"
        panel.prompt = "Export"

        guard panel.runModal() == .OK, let url = panel.url else {
            throw MermaidExportError.userCancelled
        }

        try content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    package static func mermaid(from projection: SemanticGraphProjection, backingGraph: SemanticGraph? = nil) -> String {
        let projectedNodes = projection.nodes.map(\.node)
        let projectedEdges = projection.edges.map(\.edge)

        if projectedEdges.isEmpty, let backingGraph {
            let graph = effectiveGraph(for: projection, backingGraph: backingGraph)
            return mermaid(nodes: graph.nodes, edges: graph.edges, emphasisByNodeID: emphasisMap(for: projection))
        }

        return mermaid(
            nodes: projectedNodes,
            edges: projectedEdges,
            emphasisByNodeID: emphasisMap(for: projection)
        )
    }

    package static func mermaid(from graph: SemanticGraph) -> String {
        mermaid(nodes: graph.nodes, edges: graph.edges)
    }

    private static func effectiveGraph(
        for projection: SemanticGraphProjection,
        backingGraph: SemanticGraph?
    ) -> SemanticGraph {
        let visibleNodes = projection.nodes.map(\.node)
        guard let backingGraph else {
            return SemanticGraph(
                nodes: visibleNodes,
                edges: projection.edges.map(\.edge),
                defaultFocusID: projection.focusID
            )
        }

        let visibleNodeIDs = Set(visibleNodes.map(\.id))
        let visibleEdges = backingGraph.edges.filter { edge in
            visibleNodeIDs.contains(edge.sourceID) && visibleNodeIDs.contains(edge.targetID)
        }

        return SemanticGraph(
            nodes: visibleNodes,
            edges: visibleEdges,
            defaultFocusID: projection.focusID ?? backingGraph.defaultFocusID
        )
    }

    private static func mermaid(
        nodes: [SemanticNode],
        edges: [SemanticEdge],
        emphasisByNodeID: [String: GraphEmphasis] = [:]
    ) -> String {
        let sortedNodes = nodes.sorted { lhs, rhs in
            if lhs.relativePath != rhs.relativePath {
                return lhs.relativePath.localizedStandardCompare(rhs.relativePath) == .orderedAscending
            }
            if lhs.title != rhs.title {
                return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
            }
            return lhs.id.localizedStandardCompare(rhs.id) == .orderedAscending
        }
        let nodeIndexByID = Dictionary(uniqueKeysWithValues: sortedNodes.enumerated().map { ($1.id, $0) })

        var lines: [String] = []
        lines.append("flowchart LR")

        let groupedNodes = Dictionary(grouping: sortedNodes, by: mermaidGroupName(for:))
        for groupName in groupedNodes.keys.sorted(by: { $0.localizedStandardCompare($1) == .orderedAscending }) {
            lines.append("    subgraph \(mermaidSubgraphID(for: groupName))[\"\(escaped(groupName))\"]")
            let groupNodes = groupedNodes[groupName, default: []].sorted { lhs, rhs in
                if lhs.title != rhs.title {
                    return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
                }
                return lhs.id.localizedStandardCompare(rhs.id) == .orderedAscending
            }
            for node in groupNodes {
                guard let index = nodeIndexByID[node.id] else {
                    continue
                }
                let mermaidID = "n\(index)"
                let label = escaped(mermaidNodeLabel(for: node, emphasis: emphasisByNodeID[node.id]))
                lines.append("        \(mermaidID)[\"\(label)\"]")
            }
            lines.append("    end")
        }

        let sortedEdges = edges.sorted { lhs, rhs in
            if lhs.sourceID != rhs.sourceID {
                return lhs.sourceID.localizedStandardCompare(rhs.sourceID) == .orderedAscending
            }
            if lhs.targetID != rhs.targetID {
                return lhs.targetID.localizedStandardCompare(rhs.targetID) == .orderedAscending
            }
            return lhs.kind.rawValue.localizedStandardCompare(rhs.kind.rawValue) == .orderedAscending
        }

        for edge in sortedEdges {
            guard
                let sourceIndex = nodeIndexByID[edge.sourceID],
                let targetIndex = nodeIndexByID[edge.targetID]
            else {
                continue
            }

            let sourceID = "n\(sourceIndex)"
            let targetID = "n\(targetIndex)"
            let label = escaped(edge.label ?? edge.kind.title)
            if edge.kind == .structural {
                lines.append("    \(sourceID) -->|\"\(label)\"| \(targetID)")
            } else {
                lines.append("    \(sourceID) -. \"\(label)\" .-> \(targetID)")
            }
        }

        return lines.joined(separator: "\n") + "\n"
    }

    private static func emphasisMap(for projection: SemanticGraphProjection) -> [String: GraphEmphasis] {
        Dictionary(uniqueKeysWithValues: projection.nodes.map { ($0.node.id, $0.emphasis) })
    }

    private static func mermaidNodeLabel(for node: SemanticNode, emphasis: GraphEmphasis?) -> String {
        var lines: [String] = []
        lines.append(node.title)

        var meta: [String] = [node.kind.title]
        if let emphasis {
            meta.append(emphasisTitle(emphasis))
        }
        if node.relativePath.isEmpty == false {
            meta.append(node.relativePath)
        }
        lines.append("<sub>\(meta.joined(separator: " • "))</sub>")

        if let signature = normalized(signature: node.signature) {
            lines.append("<br/><code>\(signature)</code>")
        }

        let tokenLine = summarizedTokens(for: node)
        if tokenLine.isEmpty == false {
            lines.append("<br/><sub>\(tokenLine)</sub>")
        }

        let contentLine = summarizedContent(for: node)
        if contentLine.isEmpty == false {
            lines.append("<br/><sub>\(contentLine)</sub>")
        }

        return lines.joined()
    }

    private static func summarizedTokens(for node: SemanticNode) -> String {
        let badgeTokens = Array(node.badges.prefix(4))
        let detailTokens = node.cardDetailTokens(limit: 4)
        let tokens = Array((badgeTokens + detailTokens).reduce(into: [String]()) { partialResult, token in
            if partialResult.contains(token) == false {
                partialResult.append(token)
            }
        }.prefix(6))
        return tokens.joined(separator: " • ")
    }

    private static func summarizedContent(for node: SemanticNode) -> String {
        node.sourceSections
            .map { summaryLine(title: $0.title, items: $0.lines) }
            .joined(separator: "<br/><sub>")
    }

    private static func summaryLine(title: String, items: [String], previewCount: Int = 3) -> String {
        let preview = items.prefix(previewCount).map(compactInline)
        let suffix = items.count > preview.count ? " +\(items.count - preview.count) more" : ""
        return "\(title): \(preview.joined(separator: " | "))\(suffix)"
    }

    private static func normalized(signature: String?) -> String? {
        guard let signature else {
            return nil
        }
        let compact = compactInline(signature)
        return compact.isEmpty ? nil : compact
    }

    private static func compactInline(_ value: String) -> String {
        value
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { $0.isEmpty == false }
            .joined(separator: " ")
    }

    private static func emphasisTitle(_ emphasis: GraphEmphasis) -> String {
        switch emphasis {
        case .focus:
            return "Focus"
        case .related:
            return "Related"
        case .context:
            return "Context"
        }
    }

    private static func mermaidGroupName(for node: SemanticNode) -> String {
        let components = node.relativePath.split(separator: "/").map(String.init)
        guard let first = components.first, first.isEmpty == false else {
            return "Workspace"
        }
        if first == ".graph" {
            return "Groups"
        }
        if first == "." {
            return "Workspace"
        }
        return first
    }

    private static func mermaidSubgraphID(for groupName: String) -> String {
        let sanitized = groupName
            .lowercased()
            .replacingOccurrences(of: "[^a-z0-9]+", with: "_", options: .regularExpression)
        return "sg_\(sanitized.isEmpty ? "group" : sanitized)"
    }

    private static func escaped(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "|", with: "\\|")
    }

    private static func sanitizedFilename(_ value: String) -> String {
        let invalid = CharacterSet(charactersIn: "/:\\?%*|\"<>")
        let parts = value.components(separatedBy: invalid)
        let joined = parts.joined(separator: "-").trimmingCharacters(in: .whitespacesAndNewlines)
        return joined.isEmpty ? "graph-export" : joined
    }
}
