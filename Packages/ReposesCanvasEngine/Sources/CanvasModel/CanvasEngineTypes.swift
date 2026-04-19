import CoreGraphics
import Foundation
import ReposesGeometry
import ReposesSemanticGraphModel
import ReposesScene
import ReposesSemanticStyle

package enum CanvasEngineConstants {
    package static let documentSize = CGSize(width: 64_000, height: 64_000)
    package static let fitPadding = CGSize(width: 160, height: 120)
    package static let interactionViewportPublishInterval: CFTimeInterval = 1.0 / 30.0
    package static let viewportEpsilon: CGFloat = 0.001
    package static let maximumPostZoomTextureMultiplier: CGFloat = 4
}

package struct CanvasCamera: Equatable {
    package var center: CGPoint = .zero
    package var zoomScale: CGFloat = 1.0
    package var viewportSize: CGSize = .zero
    package var documentSize: CGSize = CanvasEngineConstants.documentSize

    package init() {}

    package init(
        center: CGPoint,
        zoomScale: CGFloat,
        viewportSize: CGSize,
        documentSize: CGSize = CanvasEngineConstants.documentSize
    ) {
        self.center = center
        self.zoomScale = zoomScale
        self.viewportSize = viewportSize
        self.documentSize = documentSize
    }

    package var visibleWorldRect: CGRect {
        guard viewportSize.width > 0, viewportSize.height > 0, zoomScale > 0 else {
            return .zero
        }

        let worldSize = CGSize(
            width: viewportSize.width / zoomScale,
            height: viewportSize.height / zoomScale
        )

        return CGRect(
            x: center.x - (worldSize.width / 2),
            y: center.y - (worldSize.height / 2),
            width: worldSize.width,
            height: worldSize.height
        )
    }

    package var viewport: CanvasViewport {
        let visibleWorldRect = visibleWorldRect
        let documentCenter = CGPoint(x: documentSize.width / 2, y: documentSize.height / 2)
        let visibleDocumentRect = CGRect(
            x: documentCenter.x + visibleWorldRect.minX,
            y: documentCenter.y + visibleWorldRect.minY,
            width: visibleWorldRect.width,
            height: visibleWorldRect.height
        )

        return CanvasViewport(
            zoomScale: zoomScale,
            visibleRect: visibleDocumentRect,
            logicalOrigin: center,
            documentSize: documentSize
        )
    }

    package func worldPoint(fromScreen point: CGPoint) -> CGPoint {
        CGPoint(
            x: center.x + ((point.x - (viewportSize.width / 2)) / zoomScale),
            y: center.y + ((point.y - (viewportSize.height / 2)) / zoomScale)
        )
    }

    package func screenPoint(fromWorld point: CGPoint) -> CGPoint {
        CGPoint(
            x: ((point.x - center.x) * zoomScale) + (viewportSize.width / 2),
            y: ((point.y - center.y) * zoomScale) + (viewportSize.height / 2)
        )
    }

    package func screenRect(fromWorld rect: CGRect) -> CGRect {
        CGRect(
            x: ((rect.minX - center.x) * zoomScale) + (viewportSize.width / 2),
            y: ((rect.minY - center.y) * zoomScale) + (viewportSize.height / 2),
            width: rect.width * zoomScale,
            height: rect.height * zoomScale
        )
    }

    package mutating func pan(byScreenDelta delta: CGPoint) {
        center.x -= delta.x / zoomScale
        center.y -= delta.y / zoomScale
    }

    package mutating func setZoom(
        _ zoomScale: CGFloat,
        anchoredAt screenPoint: CGPoint,
        minimumZoom: CGFloat,
        maximumZoom: CGFloat
    ) {
        let clampedZoom = min(max(zoomScale, minimumZoom), maximumZoom)
        guard abs(self.zoomScale - clampedZoom) > CanvasEngineConstants.viewportEpsilon else {
            return
        }

        let anchorWorldPoint = worldPoint(fromScreen: screenPoint)
        self.zoomScale = clampedZoom
        let adjustedWorldPoint = worldPoint(fromScreen: screenPoint)
        center.x += anchorWorldPoint.x - adjustedWorldPoint.x
        center.y += anchorWorldPoint.y - adjustedWorldPoint.y
    }

    package mutating func fit(
        to worldRect: CGRect,
        minimumZoom: CGFloat,
        maximumZoom: CGFloat
    ) {
        guard
            viewportSize.width > 0,
            viewportSize.height > 0,
            worldRect.isNull == false,
            worldRect.isEmpty == false
        else {
            return
        }

        let paddedRect = worldRect.insetBy(
            dx: -CanvasEngineConstants.fitPadding.width,
            dy: -CanvasEngineConstants.fitPadding.height
        )
        let fitScale = min(
            viewportSize.width / paddedRect.width,
            viewportSize.height / paddedRect.height
        )
        zoomScale = min(max(fitScale, minimumZoom), maximumZoom)
        center = CGPoint(x: paddedRect.midX, y: paddedRect.midY)
    }
}

package struct CanvasSceneSnapshot {
    package let nodes: [CanvasNodeRenderItem]
    package let edges: [CanvasEdgeRenderItem]
    package let focusID: String?
    package let labelVisibilityCap: Int

    package static let empty = CanvasSceneSnapshot(nodes: [], edges: [], focusID: nil, labelVisibilityCap: 0)

    package init(nodes: [CanvasNodeRenderItem], edges: [CanvasEdgeRenderItem], focusID: String?, labelVisibilityCap: Int) {
        self.nodes = nodes
        self.edges = edges
        self.focusID = focusID
        self.labelVisibilityCap = labelVisibilityCap
    }

    package init(scene: SemanticCanvasScene, scale: CGFloat, density: GraphMetadataDensity, cardScale: CGFloat) {
        self.nodes = scene.nodes.map { node in
            CanvasNodeRenderItem(node: node, scale: scale, density: density, cardScale: cardScale)
        }
        self.edges = scene.edges.map { edge in
            CanvasEdgeRenderItem(
                edge: edge,
                scale: scale,
                density: density
            )
        }
        self.focusID = scene.focusID
        switch density {
        case .concise:
            self.labelVisibilityCap = 2
        case .full:
            self.labelVisibilityCap = 5
        }
    }

    package func culled(to visibleRect: CGRect, padding: CGFloat) -> CanvasSceneSnapshot {
        guard visibleRect.isEmpty == false, visibleRect.isNull == false else {
            return self
        }

        let cullRect = visibleRect.insetBy(dx: -padding, dy: -padding)
        let directlyVisibleNodes = nodes.filter { node in
            node.id == focusID || node.worldRect.intersects(cullRect)
        }
        let directlyVisibleNodeIDs = Set(directlyVisibleNodes.map(\.id))
        let visibleEdges = edges.filter { edge in
            return
                directlyVisibleNodeIDs.contains(edge.sourceID) ||
                directlyVisibleNodeIDs.contains(edge.targetID) ||
                edge.sourceWorldRect.intersects(cullRect) ||
                edge.targetWorldRect.intersects(cullRect) ||
                edge.worldBounds.intersects(cullRect)
        }
        let incidentNodeIDs = Set(visibleEdges.flatMap { [$0.sourceID, $0.targetID] })
        let visibleNodes = nodes.filter { node in
            directlyVisibleNodeIDs.contains(node.id) || incidentNodeIDs.contains(node.id)
        }

        return CanvasSceneSnapshot(
            nodes: visibleNodes,
            edges: visibleEdges,
            focusID: focusID,
            labelVisibilityCap: labelVisibilityCap
        )
    }
}

package struct CanvasNodeRenderItem: Hashable {
    package let id: String
    package let worldRect: CGRect
    package let emphasis: GraphEmphasis
    package let opacity: Double
    package let cardConfiguration: SemanticCardConfiguration
    package let textureKey: CanvasTextureKey

    package init(node: SemanticCanvasScene.NodeItem, scale _: CGFloat, density: GraphMetadataDensity, cardScale: CGFloat) {
        let badges = graphCardBadgeTokens(for: node.placement.node, emphasis: node.emphasis)
        let detailTokens = graphCardDetailTokens(
            for: node.placement.node,
            emphasis: node.emphasis,
            density: density
        )
        let declarations = graphCardDeclarationTokens(for: node.placement.node, emphasis: node.emphasis)
        let properties = graphCardPropertyTokens(for: node.placement.node, emphasis: node.emphasis)
        let methods = graphCardMethodTokens(for: node.placement.node, emphasis: node.emphasis)

        let accent = graphCardAccent(for: node.placement.node)
        let rendersAccentChip = shouldRenderAccentChip(semanticKind: node.placement.node.kind, accent: accent)
        let promotedKind = promotedCardKind(
            baseKind: SemanticVisualKind(node.placement.node.kind),
            semanticKind: node.placement.node.kind,
            accent: accent
        )
        let subtitle: String?
        let accentLabel: String?
        let accentKind: SemanticVisualKind?

        switch node.emphasis {
        case .focus:
            subtitle = node.placement.node.relativePath
            accentLabel = rendersAccentChip ? accent?.label : nil
            accentKind = rendersAccentChip ? accent.map { SemanticVisualKind($0.kind) } : nil
        case .related:
            subtitle = nil
            accentLabel = rendersAccentChip ? accent?.label : nil
            accentKind = rendersAccentChip ? accent.map { SemanticVisualKind($0.kind) } : nil
        case .context:
            subtitle = nil
            accentLabel = nil
            accentKind = nil
        }

        let cardConfiguration = SemanticCardConfiguration(
            title: node.placement.node.title,
            subtitle: subtitle,
            kind: promotedKind,
            accentLabel: accentLabel,
            accentKind: accentKind,
            emphasis: cardEmphasis(for: node.emphasis),
            badges: badges,
            details: detailTokens,
            declarationTitle: graphCardDeclarationTitle(for: node.placement.node),
            declarations: declarations,
            properties: properties,
            methods: methods,
            evidence: [],
            zoomScale: cardScale
        )

        self.id = node.id
        self.worldRect = node.worldRect
        self.emphasis = node.emphasis
        switch node.emphasis {
        case .focus:
            self.opacity = 1
        case .related:
            self.opacity = 0.92
        case .context:
            self.opacity = 0.64
        }
        self.cardConfiguration = cardConfiguration
        self.textureKey = .card(
            CanvasCardTextureKey(
                id: node.id,
                worldSize: node.worldRect.size,
                configuration: cardConfiguration
            )
        )
    }
}

private func shouldPromoteAccentToPrimaryKind(semanticKind: SemanticNodeKind, accent: GraphCardAccent?) -> Bool {
    guard let accent else {
        return false
    }

    let promotedKind = SemanticVisualKind(accent.kind)
    let baseKind = SemanticVisualKind(semanticKind)
    return promotedKind != baseKind
}

private func shouldRenderAccentChip(semanticKind: SemanticNodeKind, accent: GraphCardAccent?) -> Bool {
    guard let accent else {
        return false
    }

    if shouldPromoteAccentToPrimaryKind(semanticKind: semanticKind, accent: accent) {
        return false
    }

    return SemanticVisualKind(semanticKind) != SemanticVisualKind(accent.kind)
}

private func promotedCardKind(
    baseKind: SemanticVisualKind,
    semanticKind: SemanticNodeKind,
    accent: GraphCardAccent?
) -> SemanticVisualKind {
    guard shouldPromoteAccentToPrimaryKind(semanticKind: semanticKind, accent: accent), let accent else {
        return baseKind
    }

    return SemanticVisualKind(accent.kind)
}

package struct CanvasEdgeRenderItem: Hashable {
    package let id: String
    package let sourceID: String
    package let targetID: String
    package let sourceWorldRect: CGRect
    package let targetWorldRect: CGRect
    package let worldBounds: CGRect
    package let start: CGPoint
    package let end: CGPoint
    package let control: CGPoint
    package let emphasis: GraphEmphasis
    package let kind: SemanticEdgeKind
    package let weight: Double
    package let opacity: Double
    package let lineWidth: CGFloat
    package let dashPattern: [CGFloat]
    package let glowOpacity: Double
    package let glowRadius: CGFloat
    package let glowLineWidthExtra: CGFloat
    package let label: CanvasLabelRenderItem?

    package init(
        edge: SemanticCanvasScene.EdgeItem,
        scale _: CGFloat,
        density: GraphMetadataDensity
    ) {
        let kind = edge.placement.edge.kind
        let emphasis = edge.placement.emphasis

        let emphasisOpacity: Double
        switch emphasis {
        case .focus:
            emphasisOpacity = 0.86
        case .related:
            emphasisOpacity = 0.2
        case .context:
            emphasisOpacity = 0.06
        }

        let baseWidth: CGFloat
        switch emphasis {
        case .focus:
            baseWidth = 2.3
        case .related:
            baseWidth = 1.15
        case .context:
            baseWidth = 0.72
        }

        self.id = edge.id
        self.sourceID = edge.placement.edge.sourceID
        self.targetID = edge.placement.edge.targetID
        self.sourceWorldRect = edge.sourceRect
        self.targetWorldRect = edge.targetRect
        self.worldBounds = canvasEdgeBounds(containing: [edge.start, edge.control, edge.end])
        self.start = edge.start
        self.end = edge.end
        self.control = edge.control
        self.emphasis = emphasis
        self.kind = kind
        self.weight = edge.placement.edge.weight
        self.opacity = min(
            max(
                emphasisOpacity * (0.5 + edge.placement.edge.weight) *
                    graphEdgeOpacityMultiplier(for: kind, emphasis: emphasis),
                0.05
            ),
            0.96
        )
        self.lineWidth = (baseWidth + CGFloat(edge.placement.edge.weight) * 0.92) *
            graphEdgeWidthMultiplier(for: kind)
        self.dashPattern = graphEdgeDashPattern(for: kind)
        let glowStyle = graphEdgeGlowStyle(for: kind, emphasis: emphasis)
        self.glowOpacity = glowStyle?.opacity ?? 0
        self.glowRadius = glowStyle?.blurRadius ?? 0
        self.glowLineWidthExtra = glowStyle?.lineWidthExtra ?? 0

        if let text = graphEdgeLabelText(
            for: edge.placement.edge,
            emphasis: edge.placement.emphasis,
            density: density
        ),
           let labelWorldPoint = edge.labelWorldPoint,
           text.isEmpty == false
        {
            self.label = CanvasLabelRenderItem(
                id: edge.id,
                text: text,
                kind: SemanticVisualKind(kind),
                worldPoint: labelWorldPoint
            )
        } else {
            self.label = nil
        }
    }
}

private func canvasEdgeBounds(containing points: [CGPoint]) -> CGRect {
    guard points.isEmpty == false else {
        return .zero
    }

    var minX = points[0].x
    var minY = points[0].y
    var maxX = points[0].x
    var maxY = points[0].y

    for point in points.dropFirst() {
        minX = min(minX, point.x)
        minY = min(minY, point.y)
        maxX = max(maxX, point.x)
        maxY = max(maxY, point.y)
    }

    return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
}

package struct CanvasLabelRenderItem: Hashable {
    package let id: String
    package let text: String
    package let kind: SemanticVisualKind
    package let worldPoint: CGPoint
    package let textureKey: CanvasTextureKey

    package init(id: String, text: String, kind: SemanticVisualKind, worldPoint: CGPoint) {
        self.id = id
        self.text = text
        self.kind = kind
        self.worldPoint = worldPoint
        self.textureKey = .label(CanvasLabelTextureKey(id: id, text: text, kind: kind))
    }
}

package enum CanvasTextureKey: Hashable {
    case card(CanvasCardTextureKey)
    case label(CanvasLabelTextureKey)
}

package struct CanvasCardTextureKey: Hashable {
    package let id: String
    package let worldSize: CGSize
    package let configuration: SemanticCardConfiguration
    package init(id: String, worldSize: CGSize, configuration: SemanticCardConfiguration) {
        self.id = id
        self.worldSize = worldSize
        self.configuration = configuration
    }
}

package struct CanvasLabelTextureKey: Hashable {
    package let id: String
    package let text: String
    package let kind: SemanticVisualKind
    package init(id: String, text: String, kind: SemanticVisualKind) {
        self.id = id
        self.text = text
        self.kind = kind
    }
}

private func cardEmphasis(for emphasis: GraphEmphasis) -> SemanticCardEmphasis {
    switch emphasis {
    case .focus:
        return .focus
    case .related:
        return .related
    case .context:
        return .context
    }
}

package func canvasTextureZoomResolutionMultiplier(
    for zoomScale: CGFloat,
    maximumMultiplier: CGFloat = CanvasEngineConstants.maximumPostZoomTextureMultiplier
) -> CGFloat {
    let cappedMaximum = max(maximumMultiplier, 1)
    let clampedZoom = min(max(zoomScale, 1), cappedMaximum)

    switch clampedZoom {
    case ..<1.35:
        return 1
    case ..<1.85:
        return min(1.5, cappedMaximum)
    case ..<2.75:
        return min(2, cappedMaximum)
    case ..<3.75:
        return min(3, cappedMaximum)
    default:
        return cappedMaximum
    }
}

package func canvasBoundaryPoint(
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

    if abs(dx) < 0.0001 && abs(dy) < 0.0001 {
        dx = fallbackDirection.dx
        dy = fallbackDirection.dy
    }

    if abs(dx) < 0.0001 && abs(dy) < 0.0001 {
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

package func canvasControlPoint(start: CGPoint, end: CGPoint, emphasis: GraphEmphasis, weight: Double) -> CGPoint {
    let dx = end.x - start.x
    let dy = end.y - start.y
    let distance = max(abs(dx), 1)
    let midpoint = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2)
    let horizontalDirection: CGFloat = dx >= 0 ? 1 : -1

    let baseCurve: CGFloat
    switch emphasis {
    case .focus:
        baseCurve = 0.34
    case .related:
        baseCurve = 0.3
    case .context:
        baseCurve = 0.26
    }

    let weightBoost = CGFloat(max(0, weight - 0.5)) * 0.08
    let horizontalBend = min(max(distance * (baseCurve + weightBoost), 36), 180)
    let verticalBias = dy * 0.18
    return CGPoint(
        x: midpoint.x + (horizontalDirection * horizontalBend),
        y: midpoint.y + verticalBias
    )
}

package func canvasQuadraticPoint(start: CGPoint, control: CGPoint, end: CGPoint, t: CGFloat) -> CGPoint {
    let clampedT = max(0, min(1, t))
    let oneMinusT = 1 - clampedT
    let x = (oneMinusT * oneMinusT * start.x) + (2 * oneMinusT * clampedT * control.x) + (clampedT * clampedT * end.x)
    let y = (oneMinusT * oneMinusT * start.y) + (2 * oneMinusT * clampedT * control.y) + (clampedT * clampedT * end.y)
    return CGPoint(x: x, y: y)
}

package func canvasShouldRenderFullSnapshot(
    visibleRect: CGRect,
    zoomScale: CGFloat,
    documentSize: CGSize = CanvasEngineConstants.documentSize
) -> Bool {
    guard
        visibleRect.isNull == false,
        visibleRect.isEmpty == false,
        documentSize.width > 0,
        documentSize.height > 0
    else {
        return true
    }

    if zoomScale <= 0.035 {
        return true
    }

    let widthCoverage = visibleRect.width / documentSize.width
    let heightCoverage = visibleRect.height / documentSize.height
    return widthCoverage >= 0.72 || heightCoverage >= 0.72 || (widthCoverage * heightCoverage) >= 0.5
}

extension CanvasCamera {
    package func revealedCenter(for worldRect: CGRect, marginFraction: CGFloat = 0.16) -> CGPoint? {
        guard worldRect.isEmpty == false, worldRect.isNull == false else {
            return nil
        }

        let visibleRect = visibleWorldRect
        guard visibleRect.isEmpty == false, visibleRect.isNull == false else {
            return nil
        }

        let safeRect = visibleRect.insetBy(
            dx: visibleRect.width * marginFraction,
            dy: visibleRect.height * marginFraction
        )

        guard safeRect.contains(worldRect) == false else {
            return nil
        }

        var nextCenter = center

        if worldRect.minX < safeRect.minX {
            nextCenter.x -= safeRect.minX - worldRect.minX
        } else if worldRect.maxX > safeRect.maxX {
            nextCenter.x += worldRect.maxX - safeRect.maxX
        }

        if worldRect.minY < safeRect.minY {
            nextCenter.y -= safeRect.minY - worldRect.minY
        } else if worldRect.maxY > safeRect.maxY {
            nextCenter.y += worldRect.maxY - safeRect.maxY
        }

        guard nextCenter != center else {
            return nil
        }

        return nextCenter
    }
}

package func canvasHoveredNeighborhood(
    hoveredNodeID: String?,
    edges: [CanvasEdgeRenderItem]
) -> Set<String> {
    guard let hoveredNodeID else {
        return []
    }

    var highlighted: Set<String> = [hoveredNodeID]
    for edge in edges where edge.sourceID == hoveredNodeID || edge.targetID == hoveredNodeID {
        highlighted.insert(edge.sourceID)
        highlighted.insert(edge.targetID)
    }
    return highlighted
}

package func canvasVisibleLabelIDs(
    edges: [CanvasEdgeRenderItem],
    hoveredNodeID: String?,
    focusID: String?,
    baseCap: Int
) -> Set<String> {
    guard baseCap > 0 else {
        return []
    }

    let cap = hoveredNodeID == nil ? baseCap : baseCap + 2

    let sorted = edges
        .filter { $0.label != nil }
        .sorted { lhs, rhs in
            let lhsPriority = canvasLabelPriority(for: lhs, hoveredNodeID: hoveredNodeID, focusID: focusID)
            let rhsPriority = canvasLabelPriority(for: rhs, hoveredNodeID: hoveredNodeID, focusID: focusID)

            if lhsPriority != rhsPriority {
                return lhsPriority < rhsPriority
            }

            if lhs.weight != rhs.weight {
                return lhs.weight > rhs.weight
            }

            return lhs.id.localizedStandardCompare(rhs.id) == .orderedAscending
        }

    return Set(sorted.prefix(cap).map(\.id))
}

private func canvasLabelPriority(
    for edge: CanvasEdgeRenderItem,
    hoveredNodeID: String?,
    focusID: String?
) -> Int {
    if let hoveredNodeID, edge.sourceID == hoveredNodeID || edge.targetID == hoveredNodeID {
        return 0
    }

    if let focusID, edge.sourceID == focusID || edge.targetID == focusID {
        return 1
    }

    switch edge.emphasis {
    case .focus:
        return 2
    case .related:
        return 3
    case .context:
        return 4
    }
}
