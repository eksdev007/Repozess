import CoreGraphics
import Foundation
import ReposesSemanticGraphModel

public typealias SemanticCanvasCardMetrics = SemanticGraphCardMetrics

public struct SemanticCanvasScene: Sendable {
    public enum Diagnostic: Hashable, Sendable {
        case duplicateNode(id: String, keptIndex: Int, droppedIndex: Int)
        case missingEdgeEndpoint(edgeID: String, missingNodeIDs: [String])
    }

    public struct NodeItem: Identifiable, Sendable {
        public let placement: SemanticNodePlacement
        public let worldRect: CGRect

        public init(placement: SemanticNodePlacement, worldRect: CGRect) {
            self.placement = placement
            self.worldRect = worldRect
        }

        public var id: String { placement.id }
        public var center: CGPoint { placement.position }
        public var emphasis: GraphEmphasis { placement.emphasis }
    }

    public struct EdgeItem: Identifiable, Sendable {
        public let placement: SemanticEdgePlacement
        public let sourceRect: CGRect
        public let targetRect: CGRect
        public let start: CGPoint
        public let end: CGPoint
        public let control: CGPoint
        public let labelWorldPoint: CGPoint?

        public init(
            placement: SemanticEdgePlacement,
            sourceRect: CGRect,
            targetRect: CGRect,
            start: CGPoint,
            end: CGPoint,
            control: CGPoint,
            labelWorldPoint: CGPoint?
        ) {
            self.placement = placement
            self.sourceRect = sourceRect
            self.targetRect = targetRect
            self.start = start
            self.end = end
            self.control = control
            self.labelWorldPoint = labelWorldPoint
        }

        public var id: String { placement.id }
        public var bounds: CGRect {
            semanticCanvasRect(containing: [start, end, control])
        }
    }

    public let nodes: [NodeItem]
    public let edges: [EdgeItem]
    public let focusID: String?
    public let diagnostics: [Diagnostic]

    public init(
        nodes: [NodeItem],
        edges: [EdgeItem],
        focusID: String?,
        diagnostics: [Diagnostic] = []
    ) {
        self.nodes = nodes
        self.edges = edges
        self.focusID = focusID
        self.diagnostics = diagnostics
    }

    public var nodeWorldBounds: CGRect? {
        semanticCanvasUnion(of: nodes.map(\.worldRect))
    }

    public var worldBounds: CGRect? {
        let nodeBounds = nodes.map(\.worldRect)
        let edgeBounds = edges.map(\.bounds)
        return semanticCanvasUnion(of: nodeBounds + edgeBounds)
    }

    public func nodeItem(id: String) -> NodeItem? {
        nodes.first { $0.id == id }
    }

    public func hitTestNode(at worldPoint: CGPoint) -> String? {
        nodes
            .enumerated()
            .filter { $0.element.worldRect.contains(worldPoint) }
            .max { lhs, rhs in
                semanticCanvasHitPriority(for: lhs) < semanticCanvasHitPriority(for: rhs)
            }?
            .element
            .id
    }

    public func culled(to visibleRect: CGRect, padding: CGFloat = 160) -> SemanticCanvasScene {
        guard visibleRect.isEmpty == false, visibleRect.isNull == false else {
            return self
        }

        let cullRect = visibleRect.insetBy(dx: -padding, dy: -padding)
        let directlyVisibleNodes = nodes.filter { node in
            node.id == focusID || node.worldRect.intersects(cullRect)
        }
        let directlyVisibleNodeIDs = Set(directlyVisibleNodes.map(\.id))
        let visibleEdges = edges.filter { edge in
            edge.sourceRect.intersects(cullRect) ||
            edge.targetRect.intersects(cullRect) ||
            edge.bounds.intersects(cullRect)
        }
        let incidentNodeIDs = Set(visibleEdges.flatMap { [$0.placement.edge.sourceID, $0.placement.edge.targetID] })
        let visibleNodes = nodes.filter { node in
            directlyVisibleNodeIDs.contains(node.id) || incidentNodeIDs.contains(node.id)
        }

        return SemanticCanvasScene(
            nodes: visibleNodes,
            edges: visibleEdges,
            focusID: focusID,
            diagnostics: diagnostics
        )
    }
}

public struct SemanticCanvasSceneBuilder {
    public init() {}

    public func build(from projection: SemanticGraphProjection, cardScale: CGFloat = 1.0) -> SemanticCanvasScene {
        var diagnostics: [SemanticCanvasScene.Diagnostic] = []
        var nodeItems: [SemanticCanvasScene.NodeItem] = []
        var nodesByID: [String: SemanticCanvasScene.NodeItem] = [:]
        var firstIndexByID: [String: Int] = [:]

        for (index, placement) in projection.nodes.enumerated() {
            let nodeItem = SemanticCanvasScene.NodeItem(
                placement: placement,
                worldRect: SemanticCanvasCardMetrics.worldRect(
                    centeredAt: placement.position,
                    node: placement.node,
                    emphasis: placement.emphasis,
                    cardScale: cardScale
                )
            )

            if let keptIndex = firstIndexByID[nodeItem.id] {
                diagnostics.append(.duplicateNode(id: nodeItem.id, keptIndex: keptIndex, droppedIndex: index))
                continue
            }

            firstIndexByID[nodeItem.id] = index
            nodeItems.append(nodeItem)
            nodesByID[nodeItem.id] = nodeItem
        }

        let edgeItems = projection.edges.compactMap { placement in
            makeEdgeItem(for: placement, nodesByID: nodesByID, diagnostics: &diagnostics)
        }

        return SemanticCanvasScene(
            nodes: nodeItems,
            edges: edgeItems,
            focusID: projection.focusID,
            diagnostics: diagnostics
        )
    }

    private func makeEdgeItem(
        for placement: SemanticEdgePlacement,
        nodesByID: [String: SemanticCanvasScene.NodeItem],
        diagnostics: inout [SemanticCanvasScene.Diagnostic]
    ) -> SemanticCanvasScene.EdgeItem? {
        guard let sourceNode = nodesByID[placement.edge.sourceID],
              let targetNode = nodesByID[placement.edge.targetID] else {
            var missingNodeIDs: [String] = []
            if nodesByID[placement.edge.sourceID] == nil {
                missingNodeIDs.append(placement.edge.sourceID)
            }
            if nodesByID[placement.edge.targetID] == nil {
                missingNodeIDs.append(placement.edge.targetID)
            }
            diagnostics.append(
                .missingEdgeEndpoint(
                    edgeID: placement.id,
                    missingNodeIDs: missingNodeIDs.sorted()
                )
            )
            return nil
        }

        let sourceFallback = CGVector(
            dx: placement.target.x - placement.source.x,
            dy: placement.target.y - placement.source.y
        )
        let targetFallback = CGVector(
            dx: placement.source.x - placement.target.x,
            dy: placement.source.y - placement.target.y
        )
        let start = semanticCanvasBoundaryPoint(
            of: sourceNode.worldRect,
            toward: targetNode.center,
            fallbackDirection: sourceFallback,
            defaultDirection: CGVector(dx: 1, dy: 0)
        )
        let end = semanticCanvasBoundaryPoint(
            of: targetNode.worldRect,
            toward: sourceNode.center,
            fallbackDirection: targetFallback,
            defaultDirection: CGVector(dx: -1, dy: 0)
        )
        let control = semanticCanvasControlPoint(
            start: start,
            end: end,
            emphasis: placement.emphasis,
            weight: placement.edge.weight
        )
        let labelWorldPoint = semanticCanvasLabelPoint(
            for: placement,
            start: start,
            end: end,
            control: control
        )

        return SemanticCanvasScene.EdgeItem(
            placement: placement,
            sourceRect: sourceNode.worldRect,
            targetRect: targetNode.worldRect,
            start: start,
            end: end,
            control: control,
            labelWorldPoint: labelWorldPoint
        )
    }
}

private func semanticCanvasHitPriority(
    for entry: (offset: Int, element: SemanticCanvasScene.NodeItem)
) -> Int {
    (semanticCanvasEmphasisRank(entry.element.emphasis) * 1_000) + entry.offset
}

private func semanticCanvasEmphasisRank(_ emphasis: GraphEmphasis) -> Int {
    switch emphasis {
    case .focus:
        return 3
    case .related:
        return 2
    case .context:
        return 1
    }
}

private func semanticCanvasBoundaryPoint(
    of rect: CGRect,
    toward target: CGPoint,
    fallbackDirection: CGVector,
    defaultDirection: CGVector
) -> CGPoint {
    let center = CGPoint(x: rect.midX, y: rect.midY)
    let halfWidth = rect.width / 2
    let halfHeight = rect.height / 2

    guard halfWidth > 0, halfHeight > 0 else {
        return center
    }

    var dx = target.x - center.x
    var dy = target.y - center.y

    if semanticCanvasIsNearZero(dx) && semanticCanvasIsNearZero(dy) {
        dx = fallbackDirection.dx
        dy = fallbackDirection.dy
    }

    if semanticCanvasIsNearZero(dx) && semanticCanvasIsNearZero(dy) {
        dx = defaultDirection.dx
        dy = defaultDirection.dy
    }

    let denominator = max(abs(dx) / halfWidth, abs(dy) / halfHeight)
    guard denominator > 0 else {
        return CGPoint(x: center.x + halfWidth, y: center.y)
    }

    return CGPoint(
        x: center.x + (dx / denominator),
        y: center.y + (dy / denominator)
    )
}

private func semanticCanvasControlPoint(
    start: CGPoint,
    end: CGPoint,
    emphasis: GraphEmphasis,
    weight: Double
) -> CGPoint {
    let dx = end.x - start.x
    let dy = end.y - start.y
    let distance = max(abs(dx), 1)
    let midpoint = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
    let horizontalDirection: CGFloat = dx >= 0 ? 1 : -1
    let horizontalBend = min(
        max(distance * semanticCanvasCurveAmount(for: emphasis, weight: weight), 48),
        240
    )
    let verticalBias = (dy * 0.18)

    return CGPoint(
        x: midpoint.x + (horizontalDirection * horizontalBend),
        y: midpoint.y + verticalBias
    )
}

private func semanticCanvasCurveAmount(for emphasis: GraphEmphasis, weight: Double) -> CGFloat {
    let base: CGFloat

    switch emphasis {
    case .focus:
        base = 0.34
    case .related:
        base = 0.3
    case .context:
        base = 0.26
    }

    return base + (CGFloat(weight) * 0.04)
}

private func semanticCanvasLabelPoint(
    for placement: SemanticEdgePlacement,
    start: CGPoint,
    end: CGPoint,
    control: CGPoint
) -> CGPoint? {
    guard
        placement.emphasis == .focus,
        placement.edge.label != nil,
        placement.edge.weight >= 0.62
    else {
        return nil
    }

    let midpoint = semanticCanvasQuadraticPoint(
        t: 0.5,
        start: start,
        control: control,
        end: end
    )
    let dx = end.x - start.x
    let dy = end.y - start.y
    let distance = max(hypot(dx, dy), 1)
    let normal = CGPoint(x: -dy / distance, y: dx / distance)
    let direction: CGFloat = dx >= 0 ? 1 : -1
    let offset: CGFloat = 14

    return CGPoint(
        x: midpoint.x + (normal.x * offset * direction),
        y: midpoint.y + (normal.y * offset * direction)
    )
}

private func semanticCanvasQuadraticPoint(
    t: CGFloat,
    start: CGPoint,
    control: CGPoint,
    end: CGPoint
) -> CGPoint {
    let inverseT = 1 - t
    let x = (inverseT * inverseT * start.x) + (2 * inverseT * t * control.x) + (t * t * end.x)
    let y = (inverseT * inverseT * start.y) + (2 * inverseT * t * control.y) + (t * t * end.y)
    return CGPoint(x: x, y: y)
}

private func semanticCanvasRect(containing points: [CGPoint]) -> CGRect {
    guard let firstPoint = points.first else {
        return .null
    }

    var minX = firstPoint.x
    var minY = firstPoint.y
    var maxX = firstPoint.x
    var maxY = firstPoint.y

    for point in points.dropFirst() {
        minX = min(minX, point.x)
        minY = min(minY, point.y)
        maxX = max(maxX, point.x)
        maxY = max(maxY, point.y)
    }

    return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
}

private func semanticCanvasUnion(of rects: [CGRect]) -> CGRect? {
    let validRects = rects.filter { $0.isNull == false }
    guard let firstRect = validRects.first else {
        return nil
    }

    return validRects.dropFirst().reduce(firstRect) { partialResult, rect in
        partialResult.union(rect)
    }
}

private func semanticCanvasIsNearZero(_ value: CGFloat) -> Bool {
    abs(value) < 0.0001
}
