import CoreGraphics
import Foundation
import Testing
import ReposesGraphProjection
import ReposesSemanticGraphModel
@testable import ReposesScene

@Suite("Semantic Canvas Scene")
struct SemanticCanvasSceneTests {
    @Test
    func edgeEndpointsAttachToCardBoundaries() throws {
        let projection = makeProjection(
            nodes: [
                makePlacement(id: "source", title: "WorkspaceState", position: .zero, emphasis: .focus),
                makePlacement(id: "target", title: "CanvasStageView", position: CGPoint(x: 320, y: 120), emphasis: .related)
            ],
            edges: [
                makeEdgePlacement(
                    sourceID: "source",
                    targetID: "target",
                    source: .zero,
                    target: CGPoint(x: 320, y: 120),
                    emphasis: .focus,
                    label: "State"
                )
            ],
            focusID: "source"
        )

        let scene = SemanticCanvasSceneBuilder().build(from: projection)
        let edge = try #require(scene.edges.first)
        let sourceNode = try #require(scene.nodeItem(id: "source"))
        let targetNode = try #require(scene.nodeItem(id: "target"))

        #expect(point(edge.start, liesOnBoundaryOf: sourceNode.worldRect))
        #expect(point(edge.end, liesOnBoundaryOf: targetNode.worldRect))
        #expect(edge.labelWorldPoint != nil)
    }

    @Test
    func nodeRectsUseSharedCardMetricsForEachEmphasis() throws {
        let projection = makeProjection(
            nodes: [
                makePlacement(id: "focus", title: "WorkspaceState", position: CGPoint(x: 0, y: 0), emphasis: .focus),
                makePlacement(id: "related", title: "CanvasStageView", position: CGPoint(x: 300, y: 0), emphasis: .related),
                makePlacement(id: "context", title: "RepoSessGraphCardAdapter", position: CGPoint(x: 600, y: 0), emphasis: .context)
            ],
            edges: [],
            focusID: "focus"
        )

        let scene = SemanticCanvasSceneBuilder().build(from: projection)
        let focusNode = try #require(scene.nodeItem(id: "focus"))
        let relatedNode = try #require(scene.nodeItem(id: "related"))
        let contextNode = try #require(scene.nodeItem(id: "context"))

        #expect(focusNode.worldRect.size == SemanticCanvasCardMetrics.size(for: focusNode.placement.node, emphasis: .focus))
        #expect(relatedNode.worldRect.size == SemanticCanvasCardMetrics.size(for: .related))
        #expect(contextNode.worldRect.size == SemanticCanvasCardMetrics.size(for: .context))
        #expect(focusNode.worldRect.midX == 0)
        #expect(relatedNode.worldRect.midX == 300)
        #expect(contextNode.worldRect.midX == 600)
    }

    @Test
    func hitTestingPrefersHigherEmphasisWhenCardsOverlap() {
        let focus = makePlacement(id: "focus", title: "WorkspaceState", position: .zero, emphasis: .focus)
        let context = makePlacement(id: "context", title: "WorkspaceGraphBuilder", position: .zero, emphasis: .context)
        let projection = makeProjection(nodes: [context, focus], edges: [], focusID: focus.id)

        let scene = SemanticCanvasSceneBuilder().build(from: projection)

        #expect(scene.hitTestNode(at: .zero) == "focus")
        #expect(scene.hitTestNode(at: CGPoint(x: 2_000, y: 2_000)) == nil)
    }

    @Test
    func cullingKeepsFocusedNodesVisibleNodesAndIntersectingEdges() {
        let focus = makePlacement(id: "focus", title: "WorkspaceState", position: CGPoint(x: -500, y: 0), emphasis: .focus)
        let visible = makePlacement(id: "visible", title: "CanvasStageView", position: .zero, emphasis: .related)
        let distantA = makePlacement(id: "distantA", title: "GraphLegendView", position: CGPoint(x: 900, y: 0), emphasis: .context)
        let distantB = makePlacement(id: "distantB", title: "GraphStatusPanel", position: CGPoint(x: 1_250, y: 0), emphasis: .context)
        let projection = makeProjection(
            nodes: [focus, visible, distantA, distantB],
            edges: [
                makeEdgePlacement(
                    sourceID: "focus",
                    targetID: "visible",
                    source: focus.position,
                    target: visible.position,
                    emphasis: .focus,
                    label: "Selection"
                ),
                makeEdgePlacement(
                    sourceID: "distantA",
                    targetID: "distantB",
                    source: distantA.position,
                    target: distantB.position,
                    emphasis: .context,
                    weight: 0.45
                )
            ],
            focusID: "focus"
        )

        let scene = SemanticCanvasSceneBuilder().build(from: projection)
        let culled = scene.culled(to: CGRect(x: -180, y: -180, width: 360, height: 360), padding: 0)

        #expect(Set(culled.nodes.map(\.id)) == ["focus", "visible"])
        #expect(Set(culled.edges.map(\.id)) == ["focus->visible:state"])
    }

    @Test
    func cullingRetainsEdgeEndpointCardsWhenCurveIntersectsViewport() {
        let source = makePlacement(id: "source", title: "WorkspaceState", position: CGPoint(x: -260, y: 0), emphasis: .related)
        let target = makePlacement(id: "target", title: "CanvasStageView", position: CGPoint(x: 220, y: 0), emphasis: .related)
        let projection = makeProjection(
            nodes: [source, target],
            edges: [
                makeEdgePlacement(
                    sourceID: "source",
                    targetID: "target",
                    source: source.position,
                    target: target.position,
                    emphasis: .related
                )
            ],
            focusID: nil
        )

        let scene = SemanticCanvasSceneBuilder().build(from: projection)
        let culled = scene.culled(to: CGRect(x: -80, y: -180, width: 160, height: 360), padding: 0)

        #expect(Set(culled.nodes.map(\.id)) == ["source", "target"])
        #expect(Set(culled.edges.map(\.id)) == ["source->target:state"])
    }

    @Test
    func buildReportsDuplicateNodesWithoutTrapping() {
        let original = makePlacement(id: "shared", title: "WorkspaceState", position: .zero, emphasis: .focus)
        let duplicate = makePlacement(id: "shared", title: "WorkspaceGraphBuilder", position: CGPoint(x: 300, y: 0), emphasis: .related)
        let projection = makeProjection(nodes: [original, duplicate], edges: [], focusID: original.id)

        let scene = SemanticCanvasSceneBuilder().build(from: projection)

        #expect(scene.nodes.map(\.id) == ["shared"])
        #expect(scene.diagnostics.contains(.duplicateNode(id: "shared", keptIndex: 0, droppedIndex: 1)))
    }

    @Test
    func buildReportsEdgesWhoseEndpointsAreMissing() {
        let source = makePlacement(id: "source", title: "WorkspaceState", position: .zero, emphasis: .focus)
        let projection = makeProjection(
            nodes: [source],
            edges: [
                makeEdgePlacement(
                    sourceID: "source",
                    targetID: "missing",
                    source: .zero,
                    target: CGPoint(x: 240, y: 0),
                    emphasis: .related
                )
            ],
            focusID: source.id
        )

        let scene = SemanticCanvasSceneBuilder().build(from: projection)

        #expect(scene.edges.isEmpty)
        #expect(scene.diagnostics.contains(.missingEdgeEndpoint(edgeID: "source->missing:state", missingNodeIDs: ["missing"])))
    }

    private func makeProjection(
        nodes: [SemanticNodePlacement],
        edges: [SemanticEdgePlacement],
        focusID: String?
    ) -> SemanticGraphProjection {
        SemanticGraphProjection(nodes: nodes, edges: edges, focusID: focusID)
    }

    private func makePlacement(
        id: String,
        title: String,
        position: CGPoint,
        emphasis: GraphEmphasis,
        kind: SemanticNodeKind = .view
    ) -> SemanticNodePlacement {
        SemanticNodePlacement(
            node: makeNode(id: id, title: title, kind: kind),
            position: position,
            emphasis: emphasis
        )
    }

    private func makeEdgePlacement(
        sourceID: String,
        targetID: String,
        source: CGPoint,
        target: CGPoint,
        emphasis: GraphEmphasis,
        label: String? = nil,
        weight: Double = 0.9,
        kind: SemanticEdgeKind = .state
    ) -> SemanticEdgePlacement {
        SemanticEdgePlacement(
            edge: SemanticEdge(
                sourceID: sourceID,
                targetID: targetID,
                kind: kind,
                label: label,
                weight: weight
            ),
            source: source,
            target: target,
            emphasis: emphasis
        )
    }

    private func makeNode(
        id: String,
        title: String,
        kind: SemanticNodeKind,
        root: URL = URL(fileURLWithPath: "/tmp/reposes-tests", isDirectory: true)
    ) -> SemanticNode {
        let fileURL = root.appending(path: "\(title).swift")
        return SemanticNode(
            id: id,
            title: title,
            kind: kind,
            relativePath: "Sources/\(title).swift",
            fileURL: fileURL,
            location: nil,
            signature: nil,
            badges: [],
            declarations: [],
            declarationSectionTitle: nil,
            properties: [],
            methods: [],
            evidence: []
        )
    }

    private func point(_ point: CGPoint, liesOnBoundaryOf rect: CGRect, epsilon: CGFloat = 0.001) -> Bool {
        let isWithinX = point.x >= rect.minX - epsilon && point.x <= rect.maxX + epsilon
        let isWithinY = point.y >= rect.minY - epsilon && point.y <= rect.maxY + epsilon
        let touchesVerticalEdge = abs(point.x - rect.minX) <= epsilon || abs(point.x - rect.maxX) <= epsilon
        let touchesHorizontalEdge = abs(point.y - rect.minY) <= epsilon || abs(point.y - rect.maxY) <= epsilon
        return isWithinX && isWithinY && (touchesVerticalEdge || touchesHorizontalEdge)
    }
}
