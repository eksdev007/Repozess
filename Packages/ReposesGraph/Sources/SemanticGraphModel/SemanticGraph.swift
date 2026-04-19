import CoreGraphics
import Foundation
import ReposesRepositoryModel

public enum WorkspaceLens: String, CaseIterable, Codable, Identifiable, Sendable {
    case overview
    case swiftUI
    case protocols
    case concurrency
    case dependencies

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .overview:
            return "Overview"
        case .swiftUI:
            return "SwiftUI / State Flow"
        case .protocols:
            return "Protocols"
        case .concurrency:
            return "Concurrency"
        case .dependencies:
            return "Dependencies"
        }
    }

    public var shortTitle: String {
        switch self {
        case .overview:
            return "Overview"
        case .swiftUI:
            return "State Flow"
        case .protocols:
            return "Protocols"
        case .concurrency:
            return "Concurrency"
        case .dependencies:
            return "Dependencies"
        }
    }

    public var symbolName: String {
        switch self {
        case .overview:
            return "square.grid.3x2"
        case .swiftUI:
            return "point.3.connected.trianglepath.dotted"
        case .protocols:
            return "link"
        case .concurrency:
            return "bolt.horizontal"
        case .dependencies:
            return "arrow.branch"
        }
    }
}

public enum GraphPresentationMode: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case guided
    case expanded
    case directExpanded
    case simple
    case dogfood

    public var id: String { rawValue }

    public static let surfacedModes: [GraphPresentationMode] = [.simple, .directExpanded]

    public var title: String {
        switch self {
        case .guided:
            return "Guided"
        case .expanded:
            return "Expanded"
        case .directExpanded:
            return "Fully Expanded"
        case .simple:
            return "Simple"
        case .dogfood:
            return "Dogfood"
        }
    }

    public var shortTitle: String {
        switch self {
        case .guided:
            return "Guided"
        case .expanded:
            return "Expanded"
        case .directExpanded:
            return "Full"
        case .simple:
            return "Simple"
        case .dogfood:
            return "Dogfood"
        }
    }

    public var symbolName: String? {
        switch self {
        case .guided:
            return "scope"
        case .expanded:
            return "rectangle.expand.vertical"
        case .directExpanded:
            return "square.grid.3x3"
        case .simple:
            return "list.bullet.indent"
        case .dogfood:
            return "rectangle.stack.badge.plus"
        }
    }

    public var surfacedMode: GraphPresentationMode {
        switch self {
        case .guided, .expanded, .directExpanded, .dogfood:
            return .directExpanded
        case .simple:
            return .simple
        }
    }
}

public enum GraphLayoutStyle: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case topDown
    case mindMap

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .topDown:
            return "Top Down"
        case .mindMap:
            return "Mind Map"
        }
    }

    public var shortTitle: String {
        switch self {
        case .topDown:
            return "Top Down"
        case .mindMap:
            return "Mind Map"
        }
    }

    public var symbolName: String {
        switch self {
        case .topDown:
            return "arrow.down.to.line"
        case .mindMap:
            return "point.3.connected.trianglepath.dotted"
        }
    }
}

public enum SemanticNodeKind: String, Codable, CaseIterable, Hashable, Sendable {
    case app
    case view
    case store
    case model
    case protocolKind
    case actor
    case service
    case module
    case folder
    case file

    public var title: String {
        switch self {
        case .app:
            return "App"
        case .view:
            return "View"
        case .store:
            return "Store"
        case .model:
            return "Model"
        case .protocolKind:
            return "Protocol"
        case .actor:
            return "Actor"
        case .service:
            return "Service"
        case .module:
            return "Module"
        case .folder:
            return "Folder"
        case .file:
            return "File"
        }
    }
}

public enum SemanticEdgeKind: String, Codable, Hashable, CaseIterable, Sendable {
    case contains
    case declares
    case hasMember
    case imports
    case usesType
    case state
    case binding
    case protocolConformance
    case inheritsFrom
    case extends
    case async
    case structural

    public var isStructuralFamily: Bool {
        switch self {
        case .contains, .declares, .hasMember, .imports, .usesType, .inheritsFrom, .extends, .structural:
            return true
        case .state, .binding, .protocolConformance, .async:
            return false
        }
    }

    public var directionBonus: Double {
        switch self {
        case .state, .binding, .protocolConformance, .async:
            return 0.06
        case .contains, .declares, .hasMember, .imports, .usesType, .inheritsFrom, .extends, .structural:
            return 0.02
        }
    }

    public var title: String {
        switch self {
        case .contains:
            return "Contains"
        case .declares:
            return "Declares"
        case .hasMember:
            return "Member"
        case .imports:
            return "Imports"
        case .usesType:
            return "Uses"
        case .state:
            return "State"
        case .binding:
            return "Binding"
        case .protocolConformance:
            return "Protocol"
        case .inheritsFrom:
            return "Inherits"
        case .extends:
            return "Extends"
        case .async:
            return "Async"
        case .structural:
            return "Structure"
        }
    }
}

public enum SemanticSwiftDeclarationKind: String, Hashable, Codable, CaseIterable, Sendable {
    case `class`
    case `struct`
    case `enum`
    case `protocol`
    case actor
    case `extension`
    case function
    case initializer
    case property
    case variable
    case unknown
}

public enum SemanticSwiftTypeFeature: String, Hashable, Codable, CaseIterable, Sendable {
    case functionType
    case arrayType
    case dictionaryType
    case tupleType
    case optionalType
    case implicitlyUnwrappedOptionalType
    case protocolCompositionType
    case opaqueType
    case existentialAnyType
    case metatypeType
    case selfType
    case genericType
}

public enum SemanticSwiftLiteralFeature: String, Hashable, Codable, CaseIterable, Sendable {
    case integerLiteral
    case floatingPointLiteral
    case stringLiteral
    case regexLiteral
    case booleanLiteral
    case nilLiteral
}

public enum SemanticSwiftFunctionEffect: String, Hashable, Codable, CaseIterable, Sendable {
    case async
    case `throws`
    case `rethrows`
}

public struct SemanticSwiftDetails: Hashable, Codable, Sendable {
    public let declaration: SemanticSwiftDeclarationKind
    public let functionEffects: Set<SemanticSwiftFunctionEffect>
    public let typeFeatures: Set<SemanticSwiftTypeFeature>
    public let literalFeatures: Set<SemanticSwiftLiteralFeature>
    public let usesEscapedIdentifier: Bool
    public let usesImplicitParameterName: Bool
    public let usesPropertyWrapperProjection: Bool
    public let usesOperatorToken: Bool
    public let annotations: [String]

    public init(
        declaration: SemanticSwiftDeclarationKind,
        functionEffects: Set<SemanticSwiftFunctionEffect>,
        typeFeatures: Set<SemanticSwiftTypeFeature>,
        literalFeatures: Set<SemanticSwiftLiteralFeature>,
        usesEscapedIdentifier: Bool,
        usesImplicitParameterName: Bool,
        usesPropertyWrapperProjection: Bool,
        usesOperatorToken: Bool,
        annotations: [String]
    ) {
        self.declaration = declaration
        self.functionEffects = functionEffects
        self.typeFeatures = typeFeatures
        self.literalFeatures = literalFeatures
        self.usesEscapedIdentifier = usesEscapedIdentifier
        self.usesImplicitParameterName = usesImplicitParameterName
        self.usesPropertyWrapperProjection = usesPropertyWrapperProjection
        self.usesOperatorToken = usesOperatorToken
        self.annotations = annotations
    }
}

public struct SemanticSwiftDetailOptions: OptionSet, Hashable, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let declaration = SemanticSwiftDetailOptions(rawValue: 1 << 0)
    public static let annotations = SemanticSwiftDetailOptions(rawValue: 1 << 1)
    public static let effects = SemanticSwiftDetailOptions(rawValue: 1 << 2)
    public static let typeGrammar = SemanticSwiftDetailOptions(rawValue: 1 << 3)
    public static let literalGrammar = SemanticSwiftDetailOptions(rawValue: 1 << 4)
    public static let identifierGrammar = SemanticSwiftDetailOptions(rawValue: 1 << 5)

    public static let `default`: SemanticSwiftDetailOptions = [.declaration, .annotations, .effects, .typeGrammar]
}

public struct SemanticNode: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let kind: SemanticNodeKind
    public let relativePath: String
    public let fileURL: URL
    public let location: SemanticSourceLocation?
    public let signature: String?
    public let badges: [String]
    public let declarations: [String]
    public let declarationSectionTitle: String?
    public let properties: [String]
    public let methods: [String]
    public let evidence: [StructuredEvidence]

    public init(
        id: String,
        title: String,
        kind: SemanticNodeKind,
        relativePath: String,
        fileURL: URL,
        location: SemanticSourceLocation?,
        signature: String?,
        badges: [String],
        declarations: [String],
        declarationSectionTitle: String?,
        properties: [String],
        methods: [String],
        evidence: [StructuredEvidence]
    ) {
        self.id = id
        self.title = title
        self.kind = kind
        self.relativePath = relativePath
        self.fileURL = fileURL
        self.location = location
        self.signature = signature
        self.badges = badges
        self.declarations = declarations
        self.declarationSectionTitle = declarationSectionTitle
        self.properties = properties
        self.methods = methods
        self.evidence = evidence
    }

    public var swiftDetails: SemanticSwiftDetails {
        SemanticSwiftDetailsParser.parse(
            signature: signature,
            badges: badges
        )
    }

    public func swiftDetailTokens(options: SemanticSwiftDetailOptions = .default) -> [String] {
        let details = swiftDetails
        var tokens: [String] = []

        if options.contains(.declaration), details.declaration != .unknown {
            tokens.append(details.declaration.rawValue)
        }

        if options.contains(.annotations) {
            tokens.append(contentsOf: details.annotations.map { "@\($0)" })
        }

        if options.contains(.effects) {
            tokens.append(contentsOf: details.functionEffects.map(\.rawValue).sorted())
        }

        if options.contains(.typeGrammar) {
            tokens.append(contentsOf: details.typeFeatures.map(\.rawValue).sorted())
        }

        if options.contains(.literalGrammar) {
            tokens.append(contentsOf: details.literalFeatures.map(\.rawValue).sorted())
        }

        if options.contains(.identifierGrammar) {
            if details.usesEscapedIdentifier {
                tokens.append("escapedIdentifier")
            }
            if details.usesImplicitParameterName {
                tokens.append("implicitParameter")
            }
            if details.usesPropertyWrapperProjection {
                tokens.append("propertyWrapperProjection")
            }
            if details.usesOperatorToken {
                tokens.append("operator")
            }
        }

        return Array(Set(tokens)).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    public func cardDetailTokens(
        options: SemanticSwiftDetailOptions = .default,
        limit: Int? = nil
    ) -> [String] {
        let tokens = swiftDetailTokens(options: options)
        guard let limit else {
            return tokens
        }

        return Array(tokens.prefix(limit))
    }

}

public struct SemanticEdge: Identifiable, Hashable, Sendable {
    public let sourceID: String
    public let targetID: String
    public let kind: SemanticEdgeKind
    public let label: String?
    public let weight: Double
    public let rationale: String
    public let evidence: [StructuredEvidence]

    public init(
        sourceID: String,
        targetID: String,
        kind: SemanticEdgeKind,
        label: String?,
        weight: Double,
        rationale: String = "",
        evidence: [StructuredEvidence] = []
    ) {
        self.sourceID = sourceID
        self.targetID = targetID
        self.kind = kind
        self.label = label
        self.weight = min(max(weight, 0), 1)
        self.rationale = rationale
        self.evidence = evidence
    }

    public var id: String {
        "\(sourceID)->\(targetID):\(kind.rawValue)"
    }
}

public enum SemanticConnectionDirection: String, Hashable, Sendable {
    case incoming
    case outgoing
}

public struct SemanticConnection: Identifiable, Hashable, Sendable {
    public let nodeID: String
    public let nodeTitle: String
    public let nodeKind: SemanticNodeKind
    public let edgeKind: SemanticEdgeKind
    public let weight: Double
    public let direction: SemanticConnectionDirection
    public let rationale: String
    public let evidence: [StructuredEvidence]

    public init(
        nodeID: String,
        nodeTitle: String,
        nodeKind: SemanticNodeKind,
        edgeKind: SemanticEdgeKind,
        weight: Double,
        direction: SemanticConnectionDirection,
        rationale: String,
        evidence: [StructuredEvidence]
    ) {
        self.nodeID = nodeID
        self.nodeTitle = nodeTitle
        self.nodeKind = nodeKind
        self.edgeKind = edgeKind
        self.weight = weight
        self.direction = direction
        self.rationale = rationale
        self.evidence = evidence
    }

    public var id: String {
        "\(direction.rawValue):\(nodeID):\(edgeKind.rawValue)"
    }
}

public enum GraphEmphasis: String, CaseIterable, Hashable, Sendable {
    case focus
    case related
    case context
}

public struct SemanticNodePlacement: Identifiable, Sendable {
    public let node: SemanticNode
    public let position: CGPoint
    public let emphasis: GraphEmphasis

    public init(node: SemanticNode, position: CGPoint, emphasis: GraphEmphasis) {
        self.node = node
        self.position = position
        self.emphasis = emphasis
    }

    public var id: String { node.id }
}

public struct SemanticEdgePlacement: Identifiable, Sendable {
    public let edge: SemanticEdge
    public let source: CGPoint
    public let target: CGPoint
    public let emphasis: GraphEmphasis

    public init(edge: SemanticEdge, source: CGPoint, target: CGPoint, emphasis: GraphEmphasis) {
        self.edge = edge
        self.source = source
        self.target = target
        self.emphasis = emphasis
    }

    public var id: String { edge.id }
}

public struct SemanticGraphProjection: Sendable {
    public static let empty = SemanticGraphProjection(nodes: [], edges: [], focusID: nil)

    public let nodes: [SemanticNodePlacement]
    public let edges: [SemanticEdgePlacement]
    public let focusID: String?

    public init(nodes: [SemanticNodePlacement], edges: [SemanticEdgePlacement], focusID: String?) {
        self.nodes = nodes
        self.edges = edges
        self.focusID = focusID
    }
}

public struct SemanticGraph: Sendable {
    public static let empty = SemanticGraph(nodes: [], edges: [], defaultFocusID: nil)

    public let nodes: [SemanticNode]
    public let edges: [SemanticEdge]
    public let defaultFocusID: String?
    private let nodesByID: [String: SemanticNode]
    private let defaultConnectionsByNodeID: [String: [SemanticConnection]]

    public init(nodes: [SemanticNode], edges: [SemanticEdge], defaultFocusID: String?) {
        self.nodes = nodes
        self.edges = edges
        self.defaultFocusID = defaultFocusID

        let nodesByID = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0) })
        self.nodesByID = nodesByID
        self.defaultConnectionsByNodeID = Self.makeDefaultConnectionsByNodeID(
            edges: edges,
            nodesByID: nodesByID
        )
    }

    public func node(id: String?) -> SemanticNode? {
        guard let id else {
            return nil
        }

        return nodesByID[id]
    }

    public func connections(for nodeID: String) -> [SemanticConnection] {
        defaultConnectionsByNodeID[nodeID] ?? []
    }

    private static func makeDefaultConnectionsByNodeID(
        edges: [SemanticEdge],
        nodesByID: [String: SemanticNode]
    ) -> [String: [SemanticConnection]] {
        var connectionsByNodeID: [String: [SemanticConnection]] = [:]
        connectionsByNodeID.reserveCapacity(nodesByID.count)

        for edge in edges {
            if let target = nodesByID[edge.targetID] {
                connectionsByNodeID[edge.sourceID, default: []].append(
                    SemanticConnection(
                        nodeID: target.id,
                        nodeTitle: target.title,
                        nodeKind: target.kind,
                        edgeKind: edge.kind,
                        weight: edge.weight,
                        direction: .outgoing,
                        rationale: edge.rationale,
                        evidence: edge.evidence
                    )
                )
            }

            if let source = nodesByID[edge.sourceID] {
                connectionsByNodeID[edge.targetID, default: []].append(
                    SemanticConnection(
                        nodeID: source.id,
                        nodeTitle: source.title,
                        nodeKind: source.kind,
                        edgeKind: edge.kind,
                        weight: edge.weight,
                        direction: .incoming,
                        rationale: edge.rationale,
                        evidence: edge.evidence
                    )
                )
            }
        }

        for (nodeID, connections) in connectionsByNodeID {
            connectionsByNodeID[nodeID] = connections.sorted(by: defaultConnectionSort)
        }

        return connectionsByNodeID
    }

    private static func defaultConnectionSort(lhs: SemanticConnection, rhs: SemanticConnection) -> Bool {
        if lhs.weight != rhs.weight {
            return lhs.weight > rhs.weight
        }

        if lhs.direction != rhs.direction {
            return lhs.direction == .outgoing
        }

        if lhs.edgeKind != rhs.edgeKind {
            return lhs.edgeKind.rawValue.localizedStandardCompare(rhs.edgeKind.rawValue) == .orderedAscending
        }

        return lhs.nodeTitle.localizedStandardCompare(rhs.nodeTitle) == .orderedAscending
    }

    public func projection(
        lens: WorkspaceLens,
        focusID: String?,
        presentationMode: GraphPresentationMode,
        layoutStyle: GraphLayoutStyle = .topDown,
        layoutScale: CGFloat = 1.0
    ) -> SemanticGraphProjection {
        projection(
            lens: lens,
            selectedNodeID: focusID,
            expandedNodeIDs: focusID.map { [$0] } ?? [],
            presentationMode: presentationMode,
            layoutStyle: layoutStyle,
            layoutScale: layoutScale
        )
    }

    public func projection(
        lens: WorkspaceLens,
        selectedNodeID: String?,
        expandedNodeIDs: Set<String>,
        presentationMode: GraphPresentationMode,
        layoutStyle: GraphLayoutStyle = .topDown,
        layoutScale: CGFloat = 1.0
    ) -> SemanticGraphProjection {
        guard nodes.isEmpty == false else {
            return .empty
        }

        if presentationMode == .simple {
            return simpleTreeProjection(layoutScale: layoutScale)
        }

        let visibleNodeIDSet = Set(nodes.map(\.id))
        let rankedNodeIDs = globallyRankedNodeIDs(from: nodes, edges: edges)
        let nodesByID = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0) })
        let topLevelIDs: [String]
        if
            presentationMode == .dogfood,
            let selectedNodeID,
            visibleNodeIDSet.contains(selectedNodeID)
        {
            topLevelIDs = [selectedNodeID]
        } else {
            topLevelIDs = topLevelNodeIDs(
                from: rankedNodeIDs,
                nodesByID: nodesByID,
                cap: topLevelVisibilityCap(for: lens, presentationMode: presentationMode)
            )
        }
        let effectiveExpandedNodeIDs: Set<String>
        if presentationMode == .directExpanded {
            effectiveExpandedNodeIDs = visibleNodeIDSet
        } else {
            effectiveExpandedNodeIDs = expandedNodeIDs.intersection(visibleNodeIDSet)
        }
        let rankedNeighborsByNode = rankedNeighborMap(from: edges)
        var visibleIDs = resolveVisibleNodeIDs(
            rankedNeighborsByNode: rankedNeighborsByNode,
            expandedNodeIDs: effectiveExpandedNodeIDs,
            topLevelIDs: topLevelIDs,
            lens: lens,
            presentationMode: presentationMode
        )
        if let selectedNodeID, visibleNodeIDSet.contains(selectedNodeID) {
            visibleIDs.insert(selectedNodeID)
        }
        let visibleNodes = nodes.filter { visibleIDs.contains($0.id) }
        let visibleEdges = visibleEdgePlacements(
            from: edges,
            visibleIDs: visibleIDs,
            expandedNodeIDs: effectiveExpandedNodeIDs,
            presentationMode: presentationMode
        )
        let effectiveLayoutScale = adaptiveLayoutScale(
            layoutScale,
            nodeCount: visibleNodes.count,
            edgeCount: visibleEdges.count,
            presentationMode: presentationMode
        )

        guard visibleNodes.isEmpty == false else {
            return .empty
        }

        let topLevelIDSet = Set(topLevelIDs)
        let selectedBranchNodeIDs = selectionBranchNodeIDs(
            selectedNodeID: selectedNodeID,
            visibleIDs: visibleIDs,
            edges: visibleEdges,
            rankedNodeIDs: rankedNodeIDs,
            topLevelIDs: topLevelIDs,
            rankedNeighborsByNode: rankedNeighborsByNode,
            lens: lens,
            presentationMode: presentationMode
        )

        // Keep card anchors stable by laying out the full graph once, then
        // filtering visibility on top of those coordinates. Reveals should add
        // nodes into reserved positions rather than re-packing the whole canvas.
        let layoutPositions: [String: CGPoint]
        switch layoutStyle {
        case .topDown:
            if presentationMode == .directExpanded {
                layoutPositions = stableLayout(
                    for: nodes,
                    edges: edges,
                    rankedNodeIDs: rankedNodeIDs,
                    topLevelIDs: topLevelIDs,
                    rankedNeighborsByNode: rankedNeighborsByNode,
                    lens: lens,
                    presentationMode: presentationMode,
                    layoutScale: effectiveLayoutScale
                )
            } else {
                layoutPositions = flowLayout(
                    nodes: nodes,
                    edges: edges,
                    rankedNodeIDs: rankedNodeIDs,
                    topLevelIDs: topLevelIDs,
                    presentationMode: presentationMode,
                    layoutScale: effectiveLayoutScale
                )
            }
        case .mindMap:
            let hierarchicalPositions = hierarchicalMindMapLayout(
                nodes: nodes,
                edges: edges,
                rankedNodeIDs: rankedNodeIDs,
                layoutScale: effectiveLayoutScale
            )
            if hierarchicalPositions.isEmpty == false {
                layoutPositions = hierarchicalPositions
            } else {
                let fallbackFocusID = selectedNodeID ?? topLevelIDs.first(where: { visibleNodeIDSet.contains($0) })
                let relatedNodeIDsForMindMap = topLevelIDSet
                    .union(effectiveExpandedNodeIDs)
                    .union(selectedBranchNodeIDs)
                    .subtracting(fallbackFocusID.map { [$0] } ?? [])

                layoutPositions = layout(
                    for: nodes,
                    edges: edges,
                    lens: lens,
                    focusID: fallbackFocusID,
                    relatedIDs: relatedNodeIDsForMindMap,
                    layoutScale: effectiveLayoutScale
                )
            }
        }
        let stabilizedLayoutPositions: [String: CGPoint]
        if presentationMode == .directExpanded, layoutStyle == .topDown {
            let centeredPositions = topCenteredPositions(
                from: resolveElementOverlaps(
                    positions: layoutPositions,
                    nodes: nodes,
                    edges: edges,
                    topLevelIDs: topLevelIDSet,
                    expandedNodeIDs: effectiveExpandedNodeIDs,
                    presentationMode: presentationMode
                )
            )
            if let anchorNodeID = directExpandedAnchorNodeID(
                visibleIDs: visibleIDs,
                edges: visibleEdges,
                rankedNodeIDs: rankedNodeIDs,
                topLevelIDs: topLevelIDs
            ), let anchorPoint = centeredPositions[anchorNodeID] {
                stabilizedLayoutPositions = centeredPositions.mapValues { point in
                    CGPoint(x: point.x - anchorPoint.x, y: point.y - anchorPoint.y)
                }
            } else {
                stabilizedLayoutPositions = centeredPositions
            }
        } else {
            stabilizedLayoutPositions = layoutPositions
        }
        let positions = visibleNodePositions(
            from: stabilizedLayoutPositions,
            visibleIDs: visibleIDs
        )

        let nodePlacements = visibleNodes.map { node in
            SemanticNodePlacement(
                node: node,
                position: positions[node.id] ?? .zero,
                emphasis: emphasis(
                    for: node.id,
                    topLevelIDs: topLevelIDSet,
                    expandedNodeIDs: effectiveExpandedNodeIDs,
                    presentationMode: presentationMode,
                    selectedNodeID: selectedNodeID,
                    selectedBranchNodeIDs: selectedBranchNodeIDs
                )
            )
        }
        .sorted { lhs, rhs in
            if lhs.emphasis != rhs.emphasis {
                return emphasisRank(lhs.emphasis) < emphasisRank(rhs.emphasis)
            }

            return nodeOrdering(lhs: lhs.node, rhs: rhs.node)
        }

        let edgePlacements: [SemanticEdgePlacement] = visibleEdges.compactMap { edge in
            guard
                let source = positions[edge.sourceID],
                let target = positions[edge.targetID]
            else {
                return nil
            }

            let emphasis = edgeEmphasis(
                for: edge,
                expandedNodeIDs: effectiveExpandedNodeIDs,
                presentationMode: presentationMode,
                selectedNodeID: selectedNodeID,
                selectedBranchNodeIDs: selectedBranchNodeIDs
            )

            return SemanticEdgePlacement(
                edge: edge,
                source: source,
                target: target,
                emphasis: emphasis
            )
        }
        .sorted { lhs, rhs in
            if lhs.edge.weight != rhs.edge.weight {
                return lhs.edge.weight > rhs.edge.weight
            }

            return lhs.edge.id.localizedStandardCompare(rhs.edge.id) == .orderedAscending
        }

        return SemanticGraphProjection(
            nodes: nodePlacements,
            edges: edgePlacements,
            focusID: presentationMode == .directExpanded ? selectedNodeID.flatMap { visibleIDs.contains($0) ? $0 : nil } : nil
        )
    }

    private func selectionBranchNodeIDs(
        selectedNodeID: String?,
        visibleIDs: Set<String>,
        edges: [SemanticEdge],
        rankedNodeIDs: [String],
        topLevelIDs: [String],
        rankedNeighborsByNode: [String: [String]],
        lens: WorkspaceLens,
        presentationMode: GraphPresentationMode
    ) -> Set<String> {
        guard
            presentationMode == .directExpanded,
            let selectedNodeID,
            visibleIDs.contains(selectedNodeID)
        else {
            return []
        }

        let branchTree = branchTreeAssignments(
            visibleIDs: visibleIDs,
            edges: edges,
            rankedNodeIDs: rankedNodeIDs,
            topLevelIDs: topLevelIDs,
            rankedNeighborsByNode: rankedNeighborsByNode,
            lens: lens
        )

        var branchNodeIDs: Set<String> = [selectedNodeID]
        var parentID = branchTree.parentForNode[selectedNodeID]
        while let currentParentID = parentID {
            branchNodeIDs.insert(currentParentID)
            parentID = branchTree.parentForNode[currentParentID]
        }

        var processedChildren: Set<String> = []
        var childQueue = branchTree.childrenByParent[selectedNodeID, default: []]
        while let childID = childQueue.first {
            childQueue.removeFirst()
            guard processedChildren.insert(childID).inserted else {
                continue
            }
            branchNodeIDs.insert(childID)
            childQueue.append(contentsOf: branchTree.childrenByParent[childID, default: []])
        }

        return branchNodeIDs
    }

    private func directExpandedAnchorNodeID(
        visibleIDs: Set<String>,
        edges: [SemanticEdge],
        rankedNodeIDs: [String],
        topLevelIDs: [String]
    ) -> String? {
        let hierarchyEdges = edges.filter { edge in
            switch edge.kind {
            case .contains, .declares, .hasMember, .structural:
                return true
            case .imports, .usesType, .state, .binding, .protocolConformance, .inheritsFrom, .extends, .async:
                return false
            }
        }
        let hierarchyNodeIDs = Set(hierarchyEdges.flatMap { [$0.sourceID, $0.targetID] })
        let hierarchyIncomingIDs = Set(hierarchyEdges.map(\.targetID))

        if let rootID = rankedNodeIDs.first(where: { nodeID in
            visibleIDs.contains(nodeID) &&
                hierarchyNodeIDs.contains(nodeID) &&
                hierarchyIncomingIDs.contains(nodeID) == false
        }) {
            return rootID
        }

        if let topLevelID = topLevelIDs.first(where: { visibleIDs.contains($0) }) {
            return topLevelID
        }

        return rankedNodeIDs.first(where: { visibleIDs.contains($0) }) ?? visibleIDs.sorted().first
    }

    private func branchTreeAssignments(
        visibleIDs: Set<String>,
        edges: [SemanticEdge],
        rankedNodeIDs: [String],
        topLevelIDs: [String],
        rankedNeighborsByNode: [String: [String]],
        lens: WorkspaceLens
    ) -> (parentForNode: [String: String], childrenByParent: [String: [String]]) {
        let hierarchyEdges = edges.filter { edge in
            switch edge.kind {
            case .contains, .declares, .hasMember, .structural:
                return true
            case .imports, .usesType, .state, .binding, .protocolConformance, .inheritsFrom, .extends, .async:
                return false
            }
        }
        let hierarchyNodeIDs = Set(hierarchyEdges.flatMap { [$0.sourceID, $0.targetID] })
        let hierarchyIncomingIDs = Set(hierarchyEdges.map(\.targetID))

        var rootIDs = rankedNodeIDs.filter { nodeID in
            visibleIDs.contains(nodeID) &&
                hierarchyNodeIDs.contains(nodeID) &&
                hierarchyIncomingIDs.contains(nodeID) == false
        }

        if rootIDs.isEmpty {
            rootIDs = Array(topLevelIDs.filter { visibleIDs.contains($0) }.prefix(4))
        }

        if rootIDs.isEmpty {
            rootIDs = Array(rankedNodeIDs.filter { visibleIDs.contains($0) }.prefix(4))
        }

        if rootIDs.isEmpty, let fallbackRootID = visibleIDs.sorted().first {
            rootIDs = [fallbackRootID]
        }

        var rootForNode: [String: String] = Dictionary(uniqueKeysWithValues: rootIDs.map { ($0, $0) })
        var parentForNode: [String: String] = [:]
        var queue: [(nodeID: String, rootID: String, depth: Int)] = rootIDs.map { ($0, $0, 0) }
        let depthCap = maxBranchDepth(for: lens)

        while queue.isEmpty == false {
            let current = queue.removeFirst()
            guard current.depth < depthCap else {
                continue
            }

            for neighborID in rankedNeighborsByNode[current.nodeID, default: []] where visibleIDs.contains(neighborID) {
                guard rootForNode[neighborID] == nil else {
                    continue
                }

                rootForNode[neighborID] = current.rootID
                parentForNode[neighborID] = current.nodeID
                queue.append((neighborID, current.rootID, current.depth + 1))
            }
        }

        var overflowIndex = 0
        for nodeID in rankedNodeIDs where visibleIDs.contains(nodeID) && rootForNode[nodeID] == nil {
            let fallbackRoot = rootIDs[overflowIndex % rootIDs.count]
            rootForNode[nodeID] = fallbackRoot
            parentForNode[nodeID] = fallbackRoot
            overflowIndex += 1
        }

        var childrenByParent: [String: [String]] = [:]
        for (nodeID, parentID) in parentForNode {
            childrenByParent[parentID, default: []].append(nodeID)
        }

        return (parentForNode: parentForNode, childrenByParent: childrenByParent)
    }

    private func visibleNodePositions(
        from layoutPositions: [String: CGPoint],
        visibleIDs: Set<String>
    ) -> [String: CGPoint] {
        layoutPositions.reduce(into: [:]) { partialResult, entry in
            guard visibleIDs.contains(entry.key) else {
                return
            }

            partialResult[entry.key] = entry.value
        }
    }

    private func simpleTreeProjection(layoutScale: CGFloat) -> SemanticGraphProjection {
        let nodesByID = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0) })
        let structuralEdges = edges.filter { $0.kind == .structural }
        let topLevelSemanticIDs = topLevelSemanticNodeIDs(
            nodesByID: nodesByID,
            structuralEdges: structuralEdges
        )

        let simpleNodes = nodes.filter { node in
            isSimpleProjectionNode(node, topLevelSemanticIDs: topLevelSemanticIDs)
        }
        guard simpleNodes.isEmpty == false else {
            return .empty
        }

        let simpleNodeIDs = Set(simpleNodes.map(\.id))
        let simpleStructuralEdges = structuralEdges.filter { edge in
            simpleNodeIDs.contains(edge.sourceID) && simpleNodeIDs.contains(edge.targetID)
        }

        let parentByChild = selectedSimpleTreeParents(
            nodesByID: nodesByID,
            candidateEdges: simpleStructuralEdges
        )

        let childrenByParent = sortedChildrenByParent(parentByChild, nodesByID: nodesByID)

        let rootID = preferredSimpleRootNodeID(from: simpleNodes)
        let extraRoots = simpleNodes
            .map(\.id)
            .filter { parentByChild[$0] == nil && $0 != rootID }
            .sorted(by: orderedNodeIDs(nodesByID: nodesByID))
        let rootIDs = rootID.map { [$0] + extraRoots } ?? extraRoots
        guard rootIDs.isEmpty == false else {
            return .empty
        }

        let depthSpacing = max(170, 235 * layoutScale)
        let columnSpacing = max(140, 190 * layoutScale)
        let forestSpacing = max(240, 320 * layoutScale)
        let positions = simpleTreePositions(
            allNodeIDs: Set(simpleNodes.map(\.id)),
            rootIDs: rootIDs,
            childrenByParent: childrenByParent,
            depthSpacing: depthSpacing,
            columnSpacing: columnSpacing,
            forestSpacing: forestSpacing
        )
        let anchoredPositions = topCenteredPositions(from: positions)

        let nodePlacements = simpleNodes.map { node in
            let point = anchoredPositions[node.id] ?? .zero
            return SemanticNodePlacement(
                node: node,
                position: point,
                emphasis: .focus
            )
        }
        .sorted(by: { lhs, rhs in
            nodeOrdering(lhs: lhs.node, rhs: rhs.node)
        })

        let hierarchyEdges: [SemanticEdge] = parentByChild.map { childID, parentID in
            SemanticEdge(
                sourceID: parentID,
                targetID: childID,
                kind: .structural,
                label: nil,
                weight: 1,
                rationale: "Simple file tree hierarchy",
                evidence: []
            )
        }

        let edgePlacements: [SemanticEdgePlacement] = hierarchyEdges.compactMap { edge in
            guard
                let source = anchoredPositions[edge.sourceID],
                let target = anchoredPositions[edge.targetID]
            else {
                return nil
            }
            return SemanticEdgePlacement(
                edge: edge,
                source: source,
                target: target,
                emphasis: .focus
            )
        }
        .sorted { lhs, rhs in
            if lhs.edge.sourceID != rhs.edge.sourceID {
                return lhs.edge.sourceID.localizedStandardCompare(rhs.edge.sourceID) == .orderedAscending
            }
            return lhs.edge.targetID.localizedStandardCompare(rhs.edge.targetID) == .orderedAscending
        }

        return SemanticGraphProjection(nodes: nodePlacements, edges: edgePlacements, focusID: nil)
    }

    private func isSimpleProjectionNode(
        _ node: SemanticNode,
        topLevelSemanticIDs: Set<String>
    ) -> Bool {
        node.kind == .module ||
            node.kind == .folder ||
            node.kind == .file ||
            topLevelSemanticIDs.contains(node.id)
    }

    private func topLevelSemanticNodeIDs(
        nodesByID: [String: SemanticNode],
        structuralEdges: [SemanticEdge]
    ) -> Set<String> {
        let eligibleKinds: Set<SemanticNodeKind> = [.protocolKind, .model]
        var result: Set<String> = []

        for edge in structuralEdges {
            guard
                let source = nodesByID[edge.sourceID],
                let target = nodesByID[edge.targetID],
                source.kind == .file,
                eligibleKinds.contains(target.kind)
            else {
                continue
            }

            result.insert(target.id)
        }

        return result
    }

    private func orderedNodeIDs(nodesByID: [String: SemanticNode]) -> (String, String) -> Bool {
        { lhs, rhs in
            guard let lhsNode = nodesByID[lhs], let rhsNode = nodesByID[rhs] else {
                return lhs.localizedStandardCompare(rhs) == .orderedAscending
            }
            return nodeOrdering(lhs: lhsNode, rhs: rhsNode)
        }
    }

    private func sortedChildrenByParent(
        _ parentByChild: [String: String],
        nodesByID: [String: SemanticNode]
    ) -> [String: [String]] {
        let comparator = orderedNodeIDs(nodesByID: nodesByID)
        var childrenByParent: [String: [String]] = [:]
        for (childID, parentID) in parentByChild {
            childrenByParent[parentID, default: []].append(childID)
        }
        for parentID in childrenByParent.keys {
            childrenByParent[parentID]?.sort(by: comparator)
        }
        return childrenByParent
    }

    private func hierarchyEdges(
        from edges: [SemanticEdge],
        visibleNodeIDs: Set<String>,
        includeSelfEdges: Bool
    ) -> [SemanticEdge] {
        edges.filter { edge in
            guard visibleNodeIDs.contains(edge.sourceID), visibleNodeIDs.contains(edge.targetID) else {
                return false
            }
            if includeSelfEdges == false && edge.sourceID == edge.targetID {
                return false
            }

            switch edge.kind {
            case .contains, .declares, .hasMember, .structural:
                return true
            case .imports, .usesType, .state, .binding, .protocolConformance, .inheritsFrom, .extends, .async:
                return false
            }
        }
    }

    private func selectedSimpleTreeParents(
        nodesByID: [String: SemanticNode],
        candidateEdges: [SemanticEdge]
    ) -> [String: String] {
        var bestParentByChild: [String: (parentID: String, score: Int)] = [:]

        for edge in candidateEdges where edge.sourceID != edge.targetID {
            guard let parentNode = nodesByID[edge.sourceID], let childNode = nodesByID[edge.targetID] else {
                continue
            }

            let score = simpleHierarchyScore(parent: parentNode, child: childNode)
            guard score > Int.min else {
                continue
            }

            if let existing = bestParentByChild[childNode.id] {
                if score > existing.score || (score == existing.score && parentNode.id.localizedStandardCompare(existing.parentID) == .orderedAscending) {
                    bestParentByChild[childNode.id] = (parentNode.id, score)
                }
            } else {
                bestParentByChild[childNode.id] = (parentNode.id, score)
            }
        }

        return bestParentByChild.mapValues(\.parentID)
    }

    private func simpleHierarchyScore(parent: SemanticNode, child: SemanticNode) -> Int {
        let declarationKinds: Set<SemanticNodeKind> = [.protocolKind, .model]
        if declarationKinds.contains(child.kind) && parent.kind != .file {
            return Int.min
        }

        if parent.kind == .file && declarationKinds.contains(child.kind) == false {
            return Int.min
        }

        if parent.id == child.id {
            return Int.min
        }

        let parentPath = parent.fileURL.standardizedFileURL.path
        let childPath = child.fileURL.standardizedFileURL.path
        let expectedParentPath = child.fileURL.deletingLastPathComponent().standardizedFileURL.path

        var score = 0

        if parentPath == expectedParentPath {
            score += 1_000
        } else if childPath.hasPrefix(parentPath + "/") {
            score += 400
        } else {
            // Keep explicit structural relations usable even when synthetic test URLs
            // don't mirror relativePath hierarchy.
            score += 100
        }

        switch (parent.kind, child.kind) {
        case (.module, .folder), (.module, .file), (.folder, .folder), (.folder, .file):
            score += 180
        case (.file, .protocolKind), (.file, .model):
            score += 170
        case (.module, .module):
            score += 80
        default:
            score -= 100
        }

        // Prefer the nearest filesystem ancestor.
        let depthDelta = child.relativePath.split(separator: "/").count - parent.relativePath.split(separator: "/").count
        score -= max(0, depthDelta) * 5
        return score
    }

    private func preferredSimpleRootNodeID(from treeNodes: [SemanticNode]) -> String? {
        let modules = treeNodes.filter { $0.kind == .module }
        if let repositoryRoot = modules.first(where: { $0.relativePath.isEmpty }) {
            return repositoryRoot.id
        }

        return modules.sorted(by: nodeOrdering).first?.id ?? treeNodes.sorted(by: nodeOrdering).first?.id
    }

    private func simpleTreePositions(
        allNodeIDs: Set<String>,
        rootIDs: [String],
        childrenByParent: [String: [String]],
        depthSpacing: CGFloat,
        columnSpacing: CGFloat,
        forestSpacing: CGFloat
    ) -> [String: CGPoint] {
        var positions: [String: CGPoint] = [:]
        var cursorX: CGFloat = 0

        func assign(_ nodeID: String, depth: Int, stack: inout Set<String>) -> CGFloat {
            if stack.contains(nodeID) {
                let x = cursorX
                positions[nodeID] = CGPoint(x: x, y: CGFloat(depth) * depthSpacing)
                cursorX += columnSpacing
                return x
            }

            if let existing = positions[nodeID] {
                return existing.x
            }

            stack.insert(nodeID)
            let children = childrenByParent[nodeID] ?? []
            if children.isEmpty {
                let x = cursorX
                positions[nodeID] = CGPoint(x: x, y: CGFloat(depth) * depthSpacing)
                cursorX += columnSpacing
                stack.remove(nodeID)
                return x
            }

            var childXs: [CGFloat] = []
            childXs.reserveCapacity(children.count)
            for childID in children {
                childXs.append(assign(childID, depth: depth + 1, stack: &stack))
            }

            let minX = childXs.min() ?? cursorX
            let maxX = childXs.max() ?? cursorX
            let centerX = (minX + maxX) / 2
            positions[nodeID] = CGPoint(x: centerX, y: CGFloat(depth) * depthSpacing)
            stack.remove(nodeID)
            return centerX
        }

        for (index, rootID) in rootIDs.enumerated() {
            if index > 0 {
                cursorX += forestSpacing
            }
            var stack: Set<String> = []
            _ = assign(rootID, depth: 0, stack: &stack)
        }

        let unplaced = allNodeIDs.subtracting(Set(positions.keys)).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        for nodeID in unplaced {
            cursorX += forestSpacing
            var stack: Set<String> = []
            _ = assign(nodeID, depth: 0, stack: &stack)
        }

        return positions
    }

    private func topCenteredPositions(from positions: [String: CGPoint]) -> [String: CGPoint] {
        guard positions.isEmpty == false else {
            return positions
        }

        let xs = positions.values.map(\.x)
        let ys = positions.values.map(\.y)
        guard
            let minX = xs.min(),
            let maxX = xs.max(),
            let minY = ys.min()
        else {
            return positions
        }

        let centerX = (minX + maxX) / 2
        return positions.mapValues { point in
            CGPoint(x: point.x - centerX, y: point.y - minY)
        }
    }

    private func hierarchicalMindMapLayout(
        nodes: [SemanticNode],
        edges: [SemanticEdge],
        rankedNodeIDs: [String],
        layoutScale: CGFloat
    ) -> [String: CGPoint] {
        guard nodes.isEmpty == false else {
            return [:]
        }

        let nodeIDs = Set(nodes.map(\.id))
        let nodesByID = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0) })
        let rankByID = Dictionary(uniqueKeysWithValues: rankedNodeIDs.enumerated().map { ($1, $0) })
        let hierarchyEdges = hierarchyEdges(
            from: edges,
            visibleNodeIDs: nodeIDs,
            includeSelfEdges: false
        )

        guard hierarchyEdges.isEmpty == false else {
            return [:]
        }

        let parentByChild = selectedMindMapParents(
            nodesByID: nodesByID,
            candidateEdges: hierarchyEdges
        )
        guard parentByChild.isEmpty == false else {
            return [:]
        }

        let compareNodeIDs: (String, String) -> Bool = { lhsID, rhsID in
            guard let lhs = nodesByID[lhsID], let rhs = nodesByID[rhsID] else {
                return lhsID.localizedStandardCompare(rhsID) == .orderedAscending
            }

            let lhsIsContainer = lhs.kind == .module || lhs.kind == .folder || lhs.kind == .file
            let rhsIsContainer = rhs.kind == .module || rhs.kind == .folder || rhs.kind == .file
            if lhsIsContainer != rhsIsContainer {
                return lhsIsContainer
            }

            if lhs.kind != rhs.kind {
                return semanticKindDepthOrder(lhs.kind) < semanticKindDepthOrder(rhs.kind)
            }

            if lhs.relativePath != rhs.relativePath {
                return lhs.relativePath.localizedStandardCompare(rhs.relativePath) == .orderedAscending
            }

            return rankByID[lhsID, default: .max] < rankByID[rhsID, default: .max]
        }

        var childrenByParent = sortedChildrenByParent(parentByChild, nodesByID: nodesByID)
        for parentID in childrenByParent.keys {
            childrenByParent[parentID]?.sort(by: compareNodeIDs)
        }

        let rootCandidates = nodes
            .map(\.id)
            .filter { parentByChild[$0] == nil }
            .sorted(by: compareNodeIDs)
        guard rootCandidates.isEmpty == false else {
            return [:]
        }

        guard let rootID = preferredMindMapRootNodeID(
            nodesByID: nodesByID,
            rootCandidates: rootCandidates,
            rankedNodeIDs: rankedNodeIDs
        ) else {
            return [:]
        }

        var topLevelBranches = childrenByParent[rootID] ?? []
        for rootCandidate in rootCandidates where rootCandidate != rootID {
            topLevelBranches.appendIfMissing(rootCandidate)
        }
        topLevelBranches.sort(by: compareNodeIDs)

        let nodeCount = nodes.count
        let anchorSpreadPasses: Int
        let relaxationPasses: Int
        let collisionPasses: Int
        let applyStructuralSprings: Bool
        switch nodeCount {
        case 0...70:
            anchorSpreadPasses = 5
            relaxationPasses = 6
            collisionPasses = 6
            applyStructuralSprings = true
        case 71...120:
            anchorSpreadPasses = 2
            relaxationPasses = 2
            collisionPasses = 3
            applyStructuralSprings = false
        case 121...200:
            anchorSpreadPasses = 1
            relaxationPasses = 0
            collisionPasses = 2
            applyStructuralSprings = false
        default:
            anchorSpreadPasses = 0
            relaxationPasses = 0
            collisionPasses = 1
            applyStructuralSprings = false
        }

        let clampedLayoutScale = min(max(layoutScale, 0.6), 12.0)
        let ringSpacing = max(160, 210 * clampedLayoutScale)
        let startAngle = -CGFloat.pi / 2
        let fullCircle = CGFloat.pi * 2
        var positions: [String: CGPoint] = [rootID: .zero]
        var depthByNodeID: [String: Int] = [rootID: 0]
        let focusCardSizeByNodeID = Dictionary(uniqueKeysWithValues: nodes.map {
            ($0.id, SemanticGraphCardMetrics.size(for: $0, emphasis: .focus))
        })
        var subtreeUnitsCache: [String: CGFloat] = [:]

        func assign(
            nodeID: String,
            depth: Int,
            angleStart: CGFloat,
            angleEnd: CGFloat,
            stack: inout Set<String>
        ) {
            guard stack.contains(nodeID) == false else {
                return
            }
            stack.insert(nodeID)
            defer { stack.remove(nodeID) }

            let midAngle = (angleStart + angleEnd) / 2
            if positions[nodeID] == nil {
                let radius = mindMapRadius(forDepth: depth, ringSpacing: ringSpacing)
                positions[nodeID] = CGPoint(
                    x: cos(midAngle) * radius,
                    y: sin(midAngle) * radius
                )
            }
            depthByNodeID[nodeID] = max(depthByNodeID[nodeID] ?? 0, depth)

            let childIDs = (childrenByParent[nodeID] ?? []).filter { $0 != nodeID }
            guard childIDs.isEmpty == false else {
                return
            }

            let span = max(angleEnd - angleStart, 0.0001)
            func subtreeUnits(for targetID: String, stack: inout Set<String>) -> CGFloat {
                if let cached = subtreeUnitsCache[targetID] {
                    return cached
                }
                guard stack.contains(targetID) == false else {
                    return 1
                }
                stack.insert(targetID)
                defer { stack.remove(targetID) }

                let descendants = (childrenByParent[targetID] ?? []).filter { $0 != targetID }
                guard descendants.isEmpty == false else {
                    subtreeUnitsCache[targetID] = 1
                    return 1
                }

                var total: CGFloat = 0
                for descendantID in descendants {
                    total += subtreeUnits(for: descendantID, stack: &stack)
                }
                let clamped = min(max(total, 1), 64)
                subtreeUnitsCache[targetID] = clamped
                return clamped
            }

            func minimumAngularSpan(for childID: String, radius: CGFloat) -> CGFloat {
                let cardSize = focusCardSizeByNodeID[childID] ?? CGSize(width: 320, height: 220)
                let chord = max(cardSize.width + 56, cardSize.height + 44)
                guard radius > (chord / 2) else {
                    return min(CGFloat.pi, span / CGFloat(max(childIDs.count, 1)))
                }
                let ratio = min(max(chord / (2 * radius), 0), 0.98)
                return min(max(2 * asin(ratio), 0.04), CGFloat.pi)
            }

            var childDepth = depth + 1
            let maximumAdditionalDepth = childIDs.count <= 14 ? 2 : 3
            while childDepth < depth + maximumAdditionalDepth {
                let radius = mindMapRadius(forDepth: childDepth, ringSpacing: ringSpacing)
                let requiredSpan = childIDs.reduce(into: CGFloat.zero) { partialResult, childID in
                    partialResult += minimumAngularSpan(for: childID, radius: radius)
                }
                if requiredSpan <= span * 0.95 || childIDs.count <= 2 {
                    break
                }
                childDepth += 1
            }

            let radius = mindMapRadius(forDepth: childDepth, ringSpacing: ringSpacing)
            let minimumSpans = childIDs.map { minimumAngularSpan(for: $0, radius: radius) }
            let totalMinimumSpan = minimumSpans.reduce(0, +)
            let subtreeWeights = childIDs.map { childID -> CGFloat in
                var subtreeStack = stack
                return subtreeUnits(for: childID, stack: &subtreeStack)
            }
            let totalWeight = max(subtreeWeights.reduce(0, +), 0.001)
            let angleWidths: [CGFloat]
            if totalMinimumSpan >= span {
                let sharedSpan = span / CGFloat(max(childIDs.count, 1))
                angleWidths = Array(repeating: sharedSpan, count: childIDs.count)
            } else {
                let remainingSpan = span - totalMinimumSpan
                angleWidths = zip(minimumSpans, subtreeWeights).map { minSpan, weight in
                    minSpan + (remainingSpan * (weight / totalWeight))
                }
            }

            var cursor = angleStart
            for (index, childID) in childIDs.enumerated() {
                let childStart = cursor
                let childEnd: CGFloat
                if index == childIDs.indices.last {
                    childEnd = angleEnd
                } else {
                    childEnd = min(angleEnd, cursor + angleWidths[index])
                }
                assign(
                    nodeID: childID,
                    depth: childDepth,
                    angleStart: childStart,
                    angleEnd: childEnd,
                    stack: &stack
                )
                cursor = childEnd
            }
        }

        if topLevelBranches.isEmpty {
            let fallbackBranchIDs = rankedNodeIDs.filter { nodeIDs.contains($0) && $0 != rootID }
            let count = max(fallbackBranchIDs.count, 1)
            let perBranchSpan = fullCircle / CGFloat(count)
            for (index, branchID) in fallbackBranchIDs.enumerated() {
                var stack: Set<String> = [rootID]
                let branchStart = startAngle + (CGFloat(index) * perBranchSpan)
                let branchEnd = branchStart + perBranchSpan
                assign(
                    nodeID: branchID,
                    depth: 1,
                    angleStart: branchStart,
                    angleEnd: branchEnd,
                    stack: &stack
                )
            }
        } else {
            let perBranchSpan = fullCircle / CGFloat(topLevelBranches.count)
            for (index, branchID) in topLevelBranches.enumerated() {
                var stack: Set<String> = [rootID]
                let branchStart = startAngle + (CGFloat(index) * perBranchSpan)
                let branchEnd = branchStart + perBranchSpan
                assign(
                    nodeID: branchID,
                    depth: 1,
                    angleStart: branchStart,
                    angleEnd: branchEnd,
                    stack: &stack
                )
            }
        }

        let unplacedNodeIDs = rankedNodeIDs.filter { nodeIDs.contains($0) && positions[$0] == nil }
        if unplacedNodeIDs.isEmpty == false {
            let outerDepth = max((depthByNodeID.values.max() ?? 1) + 1, 2)
            let outerRadius = mindMapRadius(forDepth: outerDepth, ringSpacing: ringSpacing)
            let perNodeSpan = fullCircle / CGFloat(unplacedNodeIDs.count)
            for (index, nodeID) in unplacedNodeIDs.enumerated() {
                let angle = startAngle + (CGFloat(index) * perNodeSpan)
                positions[nodeID] = CGPoint(
                    x: cos(angle) * outerRadius,
                    y: sin(angle) * outerRadius
                )
            }
        }

        positions = opinionatedMindMapAnchorSpread(
            positions: positions,
            nodesByID: nodesByID,
            maxPasses: anchorSpreadPasses
        )

        return hierarchyRelaxedPositions(
            anchors: positions,
            nodes: nodes,
            edges: hierarchyEdges,
            rootID: rootID,
            layoutScale: clampedLayoutScale,
            maxRelaxationPasses: relaxationPasses,
            maxCollisionPasses: collisionPasses,
            applyStructuralSprings: applyStructuralSprings
        )
    }

    private func mindMapRadius(forDepth depth: Int, ringSpacing: CGFloat) -> CGFloat {
        guard depth > 0 else {
            return 0
        }
        if depth == 1 {
            return ringSpacing
        }

        let secondRingSpacing = ringSpacing * 0.56
        let subsequentRingSpacing = ringSpacing * 0.34
        return ringSpacing
            + secondRingSpacing
            + (CGFloat(max(depth - 2, 0)) * subsequentRingSpacing)
    }

    private func selectedMindMapParents(
        nodesByID: [String: SemanticNode],
        candidateEdges: [SemanticEdge]
    ) -> [String: String] {
        var bestParentByChild: [String: (parentID: String, score: Int)] = [:]

        for edge in candidateEdges where edge.sourceID != edge.targetID {
            guard let parentNode = nodesByID[edge.sourceID], let childNode = nodesByID[edge.targetID] else {
                continue
            }

            let score = mindMapHierarchyScore(parent: parentNode, child: childNode, edgeKind: edge.kind)
            guard score > Int.min else {
                continue
            }

            if let existing = bestParentByChild[childNode.id] {
                if score > existing.score || (score == existing.score && parentNode.id.localizedStandardCompare(existing.parentID) == .orderedAscending) {
                    bestParentByChild[childNode.id] = (parentNode.id, score)
                }
            } else {
                bestParentByChild[childNode.id] = (parentNode.id, score)
            }
        }

        return bestParentByChild.mapValues(\.parentID)
    }

    private func mindMapHierarchyScore(
        parent: SemanticNode,
        child: SemanticNode,
        edgeKind: SemanticEdgeKind
    ) -> Int {
        let containerKinds: Set<SemanticNodeKind> = [.module, .folder, .file]
        let parentIsContainer = containerKinds.contains(parent.kind)
        let childIsContainer = containerKinds.contains(child.kind)

        if parent.id == child.id {
            return Int.min
        }

        let base: Int
        switch edgeKind {
        case .contains:
            base = 420
        case .declares:
            base = 380
        case .hasMember:
            base = 330
        case .structural:
            base = 300
        case .imports, .usesType, .state, .binding, .protocolConformance, .inheritsFrom, .extends, .async:
            return Int.min
        }

        if childIsContainer {
            guard parentIsContainer, parent.kind != .file else {
                return Int.min
            }
        } else {
            guard parent.kind == .file || parent.kind == .folder || parent.kind == .module else {
                return Int.min
            }
        }

        var score = base

        if childIsContainer {
            switch (parent.kind, child.kind) {
            case (.module, .module), (.module, .folder), (.module, .file):
                score += 210
            case (.folder, .folder), (.folder, .file):
                score += 190
            default:
                score += 40
            }
        } else {
            switch parent.kind {
            case .file:
                score += 260
            case .folder:
                score += 170
            case .module:
                score += 140
            case .app, .view, .store, .model, .protocolKind, .actor, .service:
                return Int.min
            }
        }

        let parentPath = parent.fileURL.standardizedFileURL.path
        let childPath = child.fileURL.standardizedFileURL.path
        let expectedParentPath = child.fileURL.deletingLastPathComponent().standardizedFileURL.path
        if parentPath == expectedParentPath {
            score += 240
        } else if childPath.hasPrefix(parentPath + "/") {
            score += 130
        } else {
            score += 40
        }

        let parentDepth = parent.relativePath.split(separator: "/").count
        let childDepth = child.relativePath.split(separator: "/").count
        score -= abs((childDepth - parentDepth) - 1) * 6
        if parent.relativePath.count < child.relativePath.count {
            score += 20
        }

        return score
    }

    private func preferredMindMapRootNodeID(
        nodesByID: [String: SemanticNode],
        rootCandidates: [String],
        rankedNodeIDs: [String]
    ) -> String? {
        if let repositoryModuleID = rootCandidates.first(where: {
            guard let node = nodesByID[$0] else { return false }
            return node.kind == .module && node.relativePath.isEmpty
        }) {
            return repositoryModuleID
        }

        if let repositoryFolderID = rootCandidates.first(where: {
            guard let node = nodesByID[$0] else { return false }
            return node.kind == .folder && node.relativePath.isEmpty
        }) {
            return repositoryFolderID
        }

        let rankByID = Dictionary(uniqueKeysWithValues: rankedNodeIDs.enumerated().map { ($1, $0) })
        let containerKinds: Set<SemanticNodeKind> = [.module, .folder, .file]
        if let containerRootID = rootCandidates
            .filter({ candidateID in
                guard let node = nodesByID[candidateID] else { return false }
                return containerKinds.contains(node.kind)
            })
            .sorted(by: { lhsID, rhsID in
                guard let lhs = nodesByID[lhsID], let rhs = nodesByID[rhsID] else {
                    return lhsID.localizedStandardCompare(rhsID) == .orderedAscending
                }
                if lhs.relativePath.count != rhs.relativePath.count {
                    return lhs.relativePath.count < rhs.relativePath.count
                }
                return rankByID[lhsID, default: .max] < rankByID[rhsID, default: .max]
            })
            .first {
            return containerRootID
        }

        return rootCandidates.sorted(by: { lhsID, rhsID in
            rankByID[lhsID, default: .max] < rankByID[rhsID, default: .max]
        }).first
    }

    private func hierarchyRelaxedPositions(
        anchors: [String: CGPoint],
        nodes: [SemanticNode],
        edges: [SemanticEdge],
        rootID: String,
        layoutScale: CGFloat,
        maxRelaxationPasses: Int,
        maxCollisionPasses: Int,
        applyStructuralSprings: Bool
    ) -> [String: CGPoint] {
        guard anchors.isEmpty == false else {
            return anchors
        }

        var positions = anchors
        let nodeIDs = nodes.map(\.id).filter { anchors[$0] != nil }
        guard nodeIDs.count > 1 else {
            return anchors
        }

        let focusCardSizeByNodeID = Dictionary(uniqueKeysWithValues: nodes.map {
            ($0.id, SemanticGraphCardMetrics.size(for: $0, emphasis: .focus))
        })
        let defaultCardSize = SemanticGraphCardMetrics.size(for: .focus)
        let normalizedScale = sqrt(min(max(layoutScale, 0.6), 12.0))
        let typicalCardWidth = max(focusCardSizeByNodeID.values.map(\.width).max() ?? defaultCardSize.width, defaultCardSize.width)
        let typicalCardHeight = max(focusCardSizeByNodeID.values.map(\.height).max() ?? defaultCardSize.height, defaultCardSize.height)
        let cellSize = max(220, (max(typicalCardWidth, typicalCardHeight) + 96) * normalizedScale)
        let structuralEdges: [SemanticEdge]
        if applyStructuralSprings {
            structuralEdges = edges.filter { edge in
                switch edge.kind {
                case .contains, .declares, .hasMember, .structural:
                    return true
                case .imports, .usesType, .state, .binding, .protocolConformance, .inheritsFrom, .extends, .async:
                    return false
                }
            }
        } else {
            structuralEdges = []
        }
        let suggestedIterationCount: Int
        switch nodeIDs.count {
        case 0...80:
            suggestedIterationCount = 16
        case 81...200:
            suggestedIterationCount = 12
        default:
            suggestedIterationCount = 10
        }
        let iterationCount = min(maxRelaxationPasses, suggestedIterationCount)
        if iterationCount <= 0 {
            if maxCollisionPasses > 0 {
                return hierarchyFinalCollisionPass(
                    positions: positions,
                    anchors: anchors,
                    focusCardSizeByNodeID: focusCardSizeByNodeID,
                    defaultCardSize: defaultCardSize,
                    rootID: rootID,
                    maxIterations: maxCollisionPasses
                )
            }
            return anchors
        }
        let neighborOffsets: [(x: Int, y: Int)] = [
            (0, 0),
            (0, 1),
            (1, -1),
            (1, 0),
            (1, 1)
        ]

        for _ in 0..<iterationCount {
            var adjustments: [String: CGVector] = [:]
            var buckets: [GridKey: [String]] = [:]

            for nodeID in nodeIDs {
                guard let position = positions[nodeID] else {
                    continue
                }
                guard
                    let gridX = gridIndex(for: position.x, cellSize: cellSize),
                    let gridY = gridIndex(for: position.y, cellSize: cellSize)
                else {
                    continue
                }
                buckets[GridKey(x: gridX, y: gridY), default: []].append(nodeID)
            }

            for (cell, members) in buckets {
                for offset in neighborOffsets {
                    let neighborCell = GridKey(x: cell.x + offset.x, y: cell.y + offset.y)
                    guard let neighborMembers = buckets[neighborCell] else {
                        continue
                    }

                    if cell == neighborCell {
                        for lhsIndex in members.indices {
                            let lhsID = members[lhsIndex]
                            guard let lhsPosition = positions[lhsID] else {
                                continue
                            }
                            for rhsID in members.dropFirst(lhsIndex + 1) {
                                guard let rhsPosition = positions[rhsID] else {
                                    continue
                                }

                                let deltaX = rhsPosition.x - lhsPosition.x
                                let deltaY = rhsPosition.y - lhsPosition.y
                                let lhsCardSize = focusCardSizeByNodeID[lhsID] ?? defaultCardSize
                                let rhsCardSize = focusCardSizeByNodeID[rhsID] ?? defaultCardSize
                                let minimumDX = (lhsCardSize.width + rhsCardSize.width) / 2 + 32
                                let minimumDY = (lhsCardSize.height + rhsCardSize.height) / 2 + 24
                                let overlapX = minimumDX - abs(deltaX)
                                let overlapY = minimumDY - abs(deltaY)
                                guard overlapX > 0, overlapY > 0 else {
                                    continue
                                }

                                if overlapX < overlapY {
                                    let direction: CGFloat = deltaX >= 0 ? 1 : -1
                                    let shift = overlapX * 0.56
                                    adjustments[lhsID, default: .zero].dx -= direction * shift
                                    adjustments[rhsID, default: .zero].dx += direction * shift
                                } else {
                                    let direction: CGFloat = deltaY >= 0 ? 1 : -1
                                    let shift = overlapY * 0.56
                                    adjustments[lhsID, default: .zero].dy -= direction * shift
                                    adjustments[rhsID, default: .zero].dy += direction * shift
                                }
                            }
                        }
                    } else {
                        for lhsID in members {
                            guard let lhsPosition = positions[lhsID] else {
                                continue
                            }
                            for rhsID in neighborMembers {
                                guard let rhsPosition = positions[rhsID] else {
                                    continue
                                }

                                let deltaX = rhsPosition.x - lhsPosition.x
                                let deltaY = rhsPosition.y - lhsPosition.y
                                let lhsCardSize = focusCardSizeByNodeID[lhsID] ?? defaultCardSize
                                let rhsCardSize = focusCardSizeByNodeID[rhsID] ?? defaultCardSize
                                let minimumDX = (lhsCardSize.width + rhsCardSize.width) / 2 + 32
                                let minimumDY = (lhsCardSize.height + rhsCardSize.height) / 2 + 24
                                let overlapX = minimumDX - abs(deltaX)
                                let overlapY = minimumDY - abs(deltaY)
                                guard overlapX > 0, overlapY > 0 else {
                                    continue
                                }

                                if overlapX < overlapY {
                                    let direction: CGFloat = deltaX >= 0 ? 1 : -1
                                    let shift = overlapX * 0.56
                                    adjustments[lhsID, default: .zero].dx -= direction * shift
                                    adjustments[rhsID, default: .zero].dx += direction * shift
                                } else {
                                    let direction: CGFloat = deltaY >= 0 ? 1 : -1
                                    let shift = overlapY * 0.56
                                    adjustments[lhsID, default: .zero].dy -= direction * shift
                                    adjustments[rhsID, default: .zero].dy += direction * shift
                                }
                            }
                        }
                    }
                }
            }

            for edge in structuralEdges {
                guard
                    let source = positions[edge.sourceID],
                    let target = positions[edge.targetID],
                    let anchorSource = anchors[edge.sourceID],
                    let anchorTarget = anchors[edge.targetID]
                else {
                    continue
                }

                let dx = target.x - source.x
                let dy = target.y - source.y
                let distance = max(hypot(dx, dy), 0.001)
                let anchorDistance = hypot(anchorTarget.x - anchorSource.x, anchorTarget.y - anchorSource.y)
                let desiredDistance = max(anchorDistance * 0.92, max(typicalCardWidth, typicalCardHeight) * 0.72)
                let stretch = distance - desiredDistance
                guard abs(stretch) > 0.5 else {
                    continue
                }

                let springStrength: CGFloat = 0.012 + (CGFloat(edge.weight) * 0.008)
                let force = stretch * springStrength
                let normal = CGVector(dx: dx / distance, dy: dy / distance)
                let correction = CGVector(dx: normal.dx * force, dy: normal.dy * force)
                adjustments[edge.sourceID, default: .zero].dx += correction.dx
                adjustments[edge.sourceID, default: .zero].dy += correction.dy
                adjustments[edge.targetID, default: .zero].dx -= correction.dx
                adjustments[edge.targetID, default: .zero].dy -= correction.dy
            }

            for nodeID in nodeIDs where nodeID != rootID {
                guard let anchor = anchors[nodeID], let position = positions[nodeID] else {
                    continue
                }

                adjustments[nodeID, default: .zero].dx += (anchor.x - position.x) * 0.22
                adjustments[nodeID, default: .zero].dy += (anchor.y - position.y) * 0.22

                let anchorRadius = max(hypot(anchor.x, anchor.y), 0.001)
                let positionRadius = max(hypot(position.x, position.y), 0.001)
                let radialDelta = anchorRadius - positionRadius
                let radialDirection = CGVector(dx: position.x / positionRadius, dy: position.y / positionRadius)
                adjustments[nodeID, default: .zero].dx += radialDirection.dx * radialDelta * 0.12
                adjustments[nodeID, default: .zero].dy += radialDirection.dy * radialDelta * 0.12
            }

            var applied = false
            for (nodeID, adjustment) in adjustments {
                guard
                    nodeID != rootID,
                    let current = positions[nodeID],
                    let anchor = anchors[nodeID]
                else {
                    continue
                }

                let next = CGPoint(
                    x: current.x + max(min(adjustment.dx, 36), -36),
                    y: current.y + max(min(adjustment.dy, 36), -36)
                )
                let constrainedNext = constrainedMindMapPosition(
                    proposed: next,
                    anchor: anchor,
                    minimumRadiusScale: 0.94,
                    maximumDrift: max(28, min(52, hypot(anchor.x, anchor.y) * 0.1))
                )
                if abs(constrainedNext.x - current.x) > 0.08 || abs(constrainedNext.y - current.y) > 0.08 {
                    applied = true
                }
                positions[nodeID] = constrainedNext
            }

            positions[rootID] = .zero
            if applied == false {
                break
            }
        }

        if maxCollisionPasses <= 0 {
            positions[rootID] = .zero
            return positions
        }

        return hierarchyFinalCollisionPass(
            positions: positions,
            anchors: anchors,
            focusCardSizeByNodeID: focusCardSizeByNodeID,
            defaultCardSize: defaultCardSize,
            rootID: rootID,
            maxIterations: maxCollisionPasses
        )
    }

    private func constrainedMindMapPosition(
        proposed: CGPoint,
        anchor: CGPoint,
        minimumRadiusScale: CGFloat,
        maximumDrift: CGFloat
    ) -> CGPoint {
        let anchorRadius = hypot(anchor.x, anchor.y)
        guard anchorRadius > 0 else {
            return proposed
        }

        let proposedRadius = max(hypot(proposed.x, proposed.y), 0.001)
        let minRadius = anchorRadius * minimumRadiusScale
        let maxRadius = anchorRadius + maximumDrift
        let clampedRadius = min(max(proposedRadius, minRadius), maxRadius)
        guard abs(clampedRadius - proposedRadius) > 0.1 else {
            return proposed
        }

        let scale = clampedRadius / proposedRadius
        return CGPoint(x: proposed.x * scale, y: proposed.y * scale)
    }

    private func opinionatedMindMapAnchorSpread(
        positions: [String: CGPoint],
        nodesByID: [String: SemanticNode],
        maxPasses: Int
    ) -> [String: CGPoint] {
        guard positions.isEmpty == false, maxPasses > 0 else {
            return positions
        }

        let focusCardSizeByNodeID = Dictionary(uniqueKeysWithValues: nodesByID.map {
            ($0.key, SemanticGraphCardMetrics.size(for: $0.value, emphasis: .focus))
        })
        let defaultCardSize = SemanticGraphCardMetrics.size(for: .focus)
        var expandedPositions = positions
        let overlapStopAfter = max(128, min(1_024, positions.count * 4))

        for _ in 0..<maxPasses {
            let overlapPairs = overlapPairCount(
                positions: expandedPositions,
                focusCardSizeByNodeID: focusCardSizeByNodeID,
                defaultCardSize: defaultCardSize,
                stopAfter: overlapStopAfter
            )
            guard overlapPairs > 0 else {
                break
            }

            let factor: CGFloat
            switch overlapPairs {
            case 0:
                factor = 1
            case 1...24:
                factor = 1.08
            case 25...96:
                factor = 1.14
            default:
                factor = 1.2
            }

            expandedPositions = expandedPositions.reduce(into: [:]) { partialResult, entry in
                let nodeID = entry.key
                let point = entry.value
                if abs(point.x) <= 0.001 && abs(point.y) <= 0.001 {
                    partialResult[nodeID] = .zero
                    return
                }
                let expanded = CGPoint(x: point.x * factor, y: point.y * factor)
                let anchor = positions[nodeID] ?? point
                partialResult[nodeID] = constrainedMindMapPosition(
                    proposed: expanded,
                    anchor: anchor,
                    minimumRadiusScale: 0.96,
                    maximumDrift: max(22, min(40, hypot(anchor.x, anchor.y) * 0.08))
                )
            }
        }

        return expandedPositions
    }

    private func overlapPairCount(
        positions: [String: CGPoint],
        focusCardSizeByNodeID: [String: CGSize],
        defaultCardSize: CGSize,
        stopAfter: Int
    ) -> Int {
        guard positions.count > 1 else {
            return 0
        }

        let maxCardDimension = max(
            focusCardSizeByNodeID.values.map(\.width).max() ?? defaultCardSize.width,
            focusCardSizeByNodeID.values.map(\.height).max() ?? defaultCardSize.height
        )
        let cellSize = max(220, maxCardDimension + 96)
        let neighborOffsets: [(x: Int, y: Int)] = [
            (0, 0),
            (0, 1),
            (1, -1),
            (1, 0),
            (1, 1)
        ]

        var buckets: [GridKey: [String]] = [:]
        buckets.reserveCapacity(max(positions.count / 2, 1))
        var rectByNodeID: [String: CGRect] = [:]
        rectByNodeID.reserveCapacity(positions.count)

        for (nodeID, point) in positions {
            let size = focusCardSizeByNodeID[nodeID] ?? defaultCardSize
            rectByNodeID[nodeID] = CGRect(
                x: point.x - (size.width / 2) - 18,
                y: point.y - (size.height / 2) - 14,
                width: size.width + 36,
                height: size.height + 28
            )

            guard
                let gridX = gridIndex(for: point.x, cellSize: cellSize),
                let gridY = gridIndex(for: point.y, cellSize: cellSize)
            else {
                continue
            }
            buckets[GridKey(x: gridX, y: gridY), default: []].append(nodeID)
        }

        var overlapCount = 0
        for (cell, members) in buckets {
            for offset in neighborOffsets {
                let neighborCell = GridKey(x: cell.x + offset.x, y: cell.y + offset.y)
                guard let neighborMembers = buckets[neighborCell] else {
                    continue
                }

                if cell == neighborCell {
                    guard members.count > 1 else {
                        continue
                    }
                    for lhsIndex in members.indices {
                        let lhsID = members[lhsIndex]
                        guard let lhsRect = rectByNodeID[lhsID] else {
                            continue
                        }
                        for rhsID in members.dropFirst(lhsIndex + 1) {
                            guard let rhsRect = rectByNodeID[rhsID] else {
                                continue
                            }
                            if lhsRect.intersects(rhsRect) {
                                overlapCount += 1
                                if overlapCount >= stopAfter {
                                    return overlapCount
                                }
                            }
                        }
                    }
                } else {
                    for lhsID in members {
                        guard let lhsRect = rectByNodeID[lhsID] else {
                            continue
                        }
                        for rhsID in neighborMembers {
                            guard let rhsRect = rectByNodeID[rhsID] else {
                                continue
                            }
                            if lhsRect.intersects(rhsRect) {
                                overlapCount += 1
                                if overlapCount >= stopAfter {
                                    return overlapCount
                                }
                            }
                        }
                    }
                }
            }
        }

        return overlapCount
    }

    private func hierarchyFinalCollisionPass(
        positions: [String: CGPoint],
        anchors: [String: CGPoint],
        focusCardSizeByNodeID: [String: CGSize],
        defaultCardSize: CGSize,
        rootID: String,
        maxIterations: Int
    ) -> [String: CGPoint] {
        var adjusted = positions
        let nodeIDs = adjusted.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        guard nodeIDs.count > 1, maxIterations > 0 else {
            return adjusted
        }

        let maxCardDimension = max(
            focusCardSizeByNodeID.values.map(\.width).max() ?? defaultCardSize.width,
            focusCardSizeByNodeID.values.map(\.height).max() ?? defaultCardSize.height
        )
        let cellSize = max(220, maxCardDimension + 96)
        let neighborOffsets: [(x: Int, y: Int)] = [
            (0, 0),
            (0, 1),
            (1, -1),
            (1, 0),
            (1, 1)
        ]

        let sizeByNodeID = Dictionary(uniqueKeysWithValues: nodeIDs.map { nodeID in
            (nodeID, focusCardSizeByNodeID[nodeID] ?? defaultCardSize)
        })

        let suggestedIterations: Int
        switch nodeIDs.count {
        case 0...90:
            suggestedIterations = 13
        case 91...220:
            suggestedIterations = 10
        default:
            suggestedIterations = 8
        }
        let iterationCount = min(maxIterations, suggestedIterations)
        let overlapBudgetPerIteration = max(256, min(4_096, nodeIDs.count * 16))

        for _ in 0..<iterationCount {
            var buckets: [GridKey: [String]] = [:]
            buckets.reserveCapacity(max(nodeIDs.count / 2, 1))
            for nodeID in nodeIDs {
                guard
                    let point = adjusted[nodeID],
                    let gridX = gridIndex(for: point.x, cellSize: cellSize),
                    let gridY = gridIndex(for: point.y, cellSize: cellSize)
                else {
                    continue
                }
                buckets[GridKey(x: gridX, y: gridY), default: []].append(nodeID)
            }

            var overlapCount = 0
            var adjustments: [String: CGVector] = [:]
            var collisionCountsByNodeID: [String: Int] = [:]
            var reachedOverlapBudget = false

            outerCellLoop: for (cell, members) in buckets {
                for offset in neighborOffsets {
                    let neighborCell = GridKey(x: cell.x + offset.x, y: cell.y + offset.y)
                    guard let neighborMembers = buckets[neighborCell] else {
                        continue
                    }

                    if cell == neighborCell {
                        guard members.count > 1 else {
                            continue
                        }
                        for lhsIndex in members.indices {
                            let lhsID = members[lhsIndex]
                            guard
                                let lhsPoint = adjusted[lhsID],
                                let lhsSize = sizeByNodeID[lhsID]
                            else {
                                continue
                            }
                            for rhsID in members.dropFirst(lhsIndex + 1) {
                                guard
                                    let rhsPoint = adjusted[rhsID],
                                    let rhsSize = sizeByNodeID[rhsID]
                                else {
                                    continue
                                }

                                let deltaX = rhsPoint.x - lhsPoint.x
                                let deltaY = rhsPoint.y - lhsPoint.y
                                let minimumDX = (lhsSize.width + rhsSize.width) / 2 + 32
                                let minimumDY = (lhsSize.height + rhsSize.height) / 2 + 24
                                let overlapX = minimumDX - abs(deltaX)
                                let overlapY = minimumDY - abs(deltaY)
                                guard overlapX > 0, overlapY > 0 else {
                                    continue
                                }

                                overlapCount += 1
                                collisionCountsByNodeID[lhsID, default: 0] += 1
                                collisionCountsByNodeID[rhsID, default: 0] += 1
                                let lhsLocked = lhsID == rootID
                                let rhsLocked = rhsID == rootID

                                if overlapX < overlapY {
                                    let direction: CGFloat = deltaX >= 0 ? 1 : -1
                                    if lhsLocked == rhsLocked {
                                        let shift = overlapX * 0.56
                                        adjustments[lhsID, default: .zero].dx -= direction * shift
                                        adjustments[rhsID, default: .zero].dx += direction * shift
                                    } else if lhsLocked {
                                        adjustments[rhsID, default: .zero].dx += direction * overlapX
                                    } else {
                                        adjustments[lhsID, default: .zero].dx -= direction * overlapX
                                    }
                                } else {
                                    let direction: CGFloat = deltaY >= 0 ? 1 : -1
                                    if lhsLocked == rhsLocked {
                                        let shift = overlapY * 0.56
                                        adjustments[lhsID, default: .zero].dy -= direction * shift
                                        adjustments[rhsID, default: .zero].dy += direction * shift
                                    } else if lhsLocked {
                                        adjustments[rhsID, default: .zero].dy += direction * overlapY
                                    } else {
                                        adjustments[lhsID, default: .zero].dy -= direction * overlapY
                                    }
                                }

                                if overlapCount >= overlapBudgetPerIteration {
                                    reachedOverlapBudget = true
                                    break outerCellLoop
                                }
                            }
                        }
                    } else {
                        for lhsID in members {
                            guard
                                let lhsPoint = adjusted[lhsID],
                                let lhsSize = sizeByNodeID[lhsID]
                            else {
                                continue
                            }
                            for rhsID in neighborMembers {
                                guard
                                    let rhsPoint = adjusted[rhsID],
                                    let rhsSize = sizeByNodeID[rhsID]
                                else {
                                    continue
                                }

                                let deltaX = rhsPoint.x - lhsPoint.x
                                let deltaY = rhsPoint.y - lhsPoint.y
                                let minimumDX = (lhsSize.width + rhsSize.width) / 2 + 32
                                let minimumDY = (lhsSize.height + rhsSize.height) / 2 + 24
                                let overlapX = minimumDX - abs(deltaX)
                                let overlapY = minimumDY - abs(deltaY)
                                guard overlapX > 0, overlapY > 0 else {
                                    continue
                                }

                                overlapCount += 1
                                collisionCountsByNodeID[lhsID, default: 0] += 1
                                collisionCountsByNodeID[rhsID, default: 0] += 1
                                let lhsLocked = lhsID == rootID
                                let rhsLocked = rhsID == rootID

                                if overlapX < overlapY {
                                    let direction: CGFloat = deltaX >= 0 ? 1 : -1
                                    if lhsLocked == rhsLocked {
                                        let shift = overlapX * 0.56
                                        adjustments[lhsID, default: .zero].dx -= direction * shift
                                        adjustments[rhsID, default: .zero].dx += direction * shift
                                    } else if lhsLocked {
                                        adjustments[rhsID, default: .zero].dx += direction * overlapX
                                    } else {
                                        adjustments[lhsID, default: .zero].dx -= direction * overlapX
                                    }
                                } else {
                                    let direction: CGFloat = deltaY >= 0 ? 1 : -1
                                    if lhsLocked == rhsLocked {
                                        let shift = overlapY * 0.56
                                        adjustments[lhsID, default: .zero].dy -= direction * shift
                                        adjustments[rhsID, default: .zero].dy += direction * shift
                                    } else if lhsLocked {
                                        adjustments[rhsID, default: .zero].dy += direction * overlapY
                                    } else {
                                        adjustments[lhsID, default: .zero].dy -= direction * overlapY
                                    }
                                }

                                if overlapCount >= overlapBudgetPerIteration {
                                    reachedOverlapBudget = true
                                    break outerCellLoop
                                }
                            }
                        }
                    }
                }
            }

            guard overlapCount > 0 else {
                break
            }

            for (nodeID, collisions) in collisionCountsByNodeID where nodeID != rootID {
                guard let point = adjusted[nodeID] else {
                    continue
                }
                let radius = max(hypot(point.x, point.y), 0.001)
                let outward = CGVector(dx: point.x / radius, dy: point.y / radius)
                let boost = min(CGFloat(collisions) * 1.8, 14)
                adjustments[nodeID, default: .zero].dx += outward.dx * boost
                adjustments[nodeID, default: .zero].dy += outward.dy * boost
            }

            var moved = false
            for (nodeID, adjustment) in adjustments where nodeID != rootID {
                guard let current = adjusted[nodeID], let anchor = anchors[nodeID] else {
                    continue
                }
                let deltaX = max(min(adjustment.dx, 54), -54)
                let deltaY = max(min(adjustment.dy, 54), -54)
                let next = constrainedMindMapPosition(
                    proposed: CGPoint(x: current.x + deltaX, y: current.y + deltaY),
                    anchor: anchor,
                    minimumRadiusScale: 0.94,
                    maximumDrift: max(28, min(52, hypot(anchor.x, anchor.y) * 0.1))
                )
                if abs(deltaX) > 0.05 || abs(deltaY) > 0.05 {
                    moved = true
                }
                adjusted[nodeID] = next
            }

            if overlapCount > 84 {
                let radialExpansion = min(1.012 + (CGFloat(overlapCount) / 9_000), 1.04)
                for nodeID in nodeIDs where nodeID != rootID {
                    guard let point = adjusted[nodeID], let anchor = anchors[nodeID] else {
                        continue
                    }
                    adjusted[nodeID] = constrainedMindMapPosition(
                        proposed: CGPoint(x: point.x * radialExpansion, y: point.y * radialExpansion),
                        anchor: anchor,
                        minimumRadiusScale: 0.94,
                        maximumDrift: max(28, min(52, hypot(anchor.x, anchor.y) * 0.1))
                    )
                }
                moved = true
            }

            if reachedOverlapBudget {
                let saturationExpansion: CGFloat = 1.018
                for nodeID in nodeIDs where nodeID != rootID {
                    guard let point = adjusted[nodeID], let anchor = anchors[nodeID] else {
                        continue
                    }
                    adjusted[nodeID] = constrainedMindMapPosition(
                        proposed: CGPoint(x: point.x * saturationExpansion, y: point.y * saturationExpansion),
                        anchor: anchor,
                        minimumRadiusScale: 0.94,
                        maximumDrift: max(28, min(52, hypot(anchor.x, anchor.y) * 0.1))
                    )
                }
                moved = true
            }

            adjusted[rootID] = .zero
            if moved == false {
                break
            }
        }

        adjusted[rootID] = .zero
        return adjusted
    }

    private func resolveVisibleNodeIDs(
        rankedNeighborsByNode: [String: [String]],
        expandedNodeIDs: Set<String>,
        topLevelIDs: [String],
        lens: WorkspaceLens,
        presentationMode: GraphPresentationMode
    ) -> Set<String> {
        if presentationMode == .directExpanded {
            return Set(nodes.map(\.id))
        }

        var visibleIDs = Set(topLevelIDs)
        visibleIDs.formUnion(expandedNodeIDs)
        let cap = expandedVisibilityCap(for: lens, presentationMode: presentationMode)
        let fanout = branchFanout(for: lens, presentationMode: presentationMode)
        var queue = Array(expandedNodeIDs.filter { visibleIDs.contains($0) })
        var processed: Set<String> = []

        while queue.isEmpty == false, visibleIDs.count < cap {
            let nodeID = queue.removeFirst()
            guard processed.insert(nodeID).inserted else {
                continue
            }

            var consumed = 0
            for neighborID in rankedNeighborsByNode[nodeID, default: []] where visibleIDs.count < cap {
                if visibleIDs.insert(neighborID).inserted {
                    consumed += 1
                    if expandedNodeIDs.contains(neighborID) {
                        queue.append(neighborID)
                    }
                }

                if consumed >= fanout {
                    break
                }
            }
        }

        return visibleIDs
    }

    private func topLevelVisibilityCap(for lens: WorkspaceLens, presentationMode: GraphPresentationMode) -> Int {
        switch presentationMode {
        case .dogfood:
            return 1
        case .guided:
            switch lens {
            case .overview, .dependencies:
                return 3
            case .swiftUI, .protocols, .concurrency:
                return 2
            }
        case .expanded:
            switch lens {
            case .overview, .dependencies:
                return 8
            case .swiftUI, .protocols, .concurrency:
                return 6
            }
        case .directExpanded, .simple:
            switch lens {
            case .overview, .dependencies:
                return 24
            case .swiftUI, .protocols, .concurrency:
                return 20
            }
        }
    }

    private func expandedVisibilityCap(for lens: WorkspaceLens, presentationMode: GraphPresentationMode) -> Int {
        switch presentationMode {
        case .dogfood:
            switch lens {
            case .overview, .dependencies:
                return 96
            case .swiftUI, .protocols, .concurrency:
                return 64
            }
        case .guided:
            switch lens {
            case .overview, .dependencies:
                return 20
            case .swiftUI, .protocols, .concurrency:
                return 18
            }
        case .expanded:
            switch lens {
            case .overview, .dependencies:
                return 34
            case .swiftUI, .protocols, .concurrency:
                return 28
            }
        case .directExpanded, .simple:
            return Int.max
        }
    }

    private func branchFanout(for lens: WorkspaceLens, presentationMode: GraphPresentationMode) -> Int {
        switch presentationMode {
        case .dogfood:
            switch lens {
            case .overview, .dependencies:
                return 16
            case .swiftUI, .protocols, .concurrency:
                return 10
            }
        case .guided:
            switch lens {
            case .overview:
                return 2
            case .swiftUI, .protocols, .concurrency, .dependencies:
                return 2
            }
        case .expanded:
            switch lens {
            case .overview:
                return 4
            case .swiftUI, .protocols, .concurrency, .dependencies:
                return 3
            }
        case .directExpanded, .simple:
            return Int.max
        }
    }

    private func topLevelNodeIDs(
        from rankedGlobalIDs: [String],
        nodesByID: [String: SemanticNode],
        cap: Int
    ) -> [String] {
        var visibleIDs: [String] = []
        var usedFiles: Set<String> = []

        for nodeID in rankedGlobalIDs where visibleIDs.count < cap {
            let fileKey: String
            if let node = nodesByID[nodeID], node.kind == .module || node.kind == .file {
                fileKey = node.fileURL.standardizedFileURL.path
            } else {
                // Keep symbol nodes eligible even when their file container is already visible.
                fileKey = nodeID
            }
            guard usedFiles.insert(fileKey).inserted else {
                continue
            }

            visibleIDs.append(nodeID)
        }

        for nodeID in rankedGlobalIDs where visibleIDs.count < cap {
            visibleIDs.appendIfMissing(nodeID)
        }

        return visibleIDs
    }

    private func visibleEdgePlacements(
        from edges: [SemanticEdge],
        visibleIDs: Set<String>,
        expandedNodeIDs: Set<String>,
        presentationMode: GraphPresentationMode
    ) -> [SemanticEdge] {
        switch presentationMode {
        case .dogfood:
            guard expandedNodeIDs.isEmpty == false else {
                return []
            }

            return edges
                .filter { edge in
                    visibleIDs.contains(edge.sourceID) &&
                        visibleIDs.contains(edge.targetID) &&
                        (expandedNodeIDs.contains(edge.sourceID) || expandedNodeIDs.contains(edge.targetID))
                }
                .sorted(by: preferredEdgeOrdering)
                .prefix(96)
                .map { $0 }
        case .guided:
            guard expandedNodeIDs.isEmpty == false else {
                return []
            }

            return edges
                .filter { edge in
                visibleIDs.contains(edge.sourceID) &&
                visibleIDs.contains(edge.targetID) &&
                (expandedNodeIDs.contains(edge.sourceID) || expandedNodeIDs.contains(edge.targetID))
            }
                .filter { edge in
                    switch edge.kind {
                    case .contains, .declares, .hasMember, .structural:
                        return edge.weight >= 0.72 &&
                            expandedNodeIDs.contains(edge.sourceID) &&
                            expandedNodeIDs.contains(edge.targetID)
                    case .imports, .usesType:
                        return edge.weight >= 0.42
                    case .state, .binding, .protocolConformance, .inheritsFrom, .extends, .async:
                        return edge.weight >= 0.22
                    }
                }
                .sorted(by: preferredEdgeOrdering)
                .prefix(14)
                .map { $0 }
        case .expanded:
            return edges
                .filter { edge in
                visibleIDs.contains(edge.sourceID) && visibleIDs.contains(edge.targetID)
            }
                .filter { edge in
                    switch edge.kind {
                    case .contains, .declares, .hasMember, .structural:
                        return edge.weight >= 0.58
                    case .imports, .usesType, .state, .binding, .protocolConformance, .inheritsFrom, .extends, .async:
                        return edge.weight >= 0.16
                    }
                }
                .sorted(by: preferredEdgeOrdering)
                .prefix(24)
                .map { $0 }
        case .directExpanded, .simple:
            return directExpandedVisibleEdges(from: edges, visibleIDs: visibleIDs)
        }
    }

    private func directExpandedVisibleEdges(from edges: [SemanticEdge], visibleIDs: Set<String>) -> [SemanticEdge] {
        let visibleEdges = edges.filter { edge in
            visibleIDs.contains(edge.sourceID) && visibleIDs.contains(edge.targetID)
        }
        guard visibleEdges.count > 180 || visibleIDs.count > 90 else {
            return visibleEdges
        }

        let backboneKinds: Set<SemanticEdgeKind> = [.contains, .declares, .hasMember]
        let backboneEdges = visibleEdges
            .filter { backboneKinds.contains($0.kind) }
            .sorted(by: preferredEdgeOrdering)
        let relationshipEdges = visibleEdges
            .filter { backboneKinds.contains($0.kind) == false }
            .sorted(by: preferredEdgeOrdering)

        var output = backboneEdges
        var degreeByNode: [String: Int] = [:]
        for edge in backboneEdges {
            degreeByNode[edge.sourceID, default: 0] += 1
            degreeByNode[edge.targetID, default: 0] += 1
        }

        let perNodeRelationshipLimit = visibleIDs.count > 180 ? 4 : 6
        let relationshipLimit = min(max(visibleIDs.count * 2, 96), 360)
        let totalLimit = backboneEdges.count + relationshipLimit

        for edge in relationshipEdges where output.count < totalLimit {
            let sourceDegree = degreeByNode[edge.sourceID, default: 0]
            let targetDegree = degreeByNode[edge.targetID, default: 0]
            guard sourceDegree < perNodeRelationshipLimit, targetDegree < perNodeRelationshipLimit else {
                continue
            }

            output.append(edge)
            degreeByNode[edge.sourceID, default: 0] += 1
            degreeByNode[edge.targetID, default: 0] += 1
        }

        return output
    }

    private func adaptiveLayoutScale(
        _ layoutScale: CGFloat,
        nodeCount: Int,
        edgeCount: Int,
        presentationMode: GraphPresentationMode
    ) -> CGFloat {
        guard presentationMode == .directExpanded else {
            return layoutScale
        }

        let nodePressure = sqrt(CGFloat(max(nodeCount, 1)) / 90)
        let edgePressure = sqrt(CGFloat(max(edgeCount, 1)) / 180)
        let multiplier = min(max(max(nodePressure, edgePressure), 1), 2.4)
        return min(max(layoutScale * multiplier, 0.6), 12)
    }

    private func preferredEdgeOrdering(lhs: SemanticEdge, rhs: SemanticEdge) -> Bool {
        let lhsScore = preferredEdgeScore(lhs)
        let rhsScore = preferredEdgeScore(rhs)

        if lhsScore != rhsScore {
            return lhsScore > rhsScore
        }

        return lhs.id.localizedStandardCompare(rhs.id) == .orderedAscending
    }

    private func preferredEdgeScore(_ edge: SemanticEdge) -> Double {
        let semanticBonus: Double

        switch edge.kind {
        case .state:
            semanticBonus = 0.34
        case .binding:
            semanticBonus = 0.3
        case .async:
            semanticBonus = 0.28
        case .protocolConformance, .inheritsFrom, .extends:
            semanticBonus = 0.22
        case .imports, .usesType:
            semanticBonus = 0.16
        case .contains, .declares, .hasMember, .structural:
            semanticBonus = 0.04
        }

        return edge.weight + semanticBonus + edge.kind.directionBonus
    }

    private func rankedNeighborMap(from edges: [SemanticEdge]) -> [String: [String]] {
        var adjacency: [String: [(id: String, score: Double)]] = [:]

        for edge in edges {
            adjacency[edge.sourceID, default: []].append((id: edge.targetID, score: edge.weight + directionBonus(for: edge)))
            adjacency[edge.targetID, default: []].append((id: edge.sourceID, score: edge.weight))
        }

        var ranked: [String: [String]] = [:]
        ranked.reserveCapacity(adjacency.count)

        for (nodeID, neighbors) in adjacency {
            ranked[nodeID] = neighbors
                .sorted { lhs, rhs in
                    if lhs.score != rhs.score {
                        return lhs.score > rhs.score
                    }

                    return lhs.id.localizedStandardCompare(rhs.id) == .orderedAscending
                }
                .map(\.id)
        }

        return ranked
    }

    private func globallyRankedNodeIDs(from nodes: [SemanticNode], edges: [SemanticEdge]) -> [String] {
        var centrality: [String: Double] = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, 0) })

        for edge in edges {
            centrality[edge.sourceID, default: 0] += edge.weight + directionBonus(for: edge)
            centrality[edge.targetID, default: 0] += edge.weight
        }

        return nodes.sorted { lhs, rhs in
            let lhsScore = centrality[lhs.id, default: 0]
            let rhsScore = centrality[rhs.id, default: 0]

            if lhsScore != rhsScore {
                return lhsScore > rhsScore
            }

            return nodeOrdering(lhs: lhs, rhs: rhs)
        }
        .map(\.id)
    }

    private func emphasis(
        for nodeID: String,
        topLevelIDs: Set<String>,
        expandedNodeIDs: Set<String>,
        presentationMode: GraphPresentationMode,
        selectedNodeID: String?,
        selectedBranchNodeIDs: Set<String>
    ) -> GraphEmphasis {
        if presentationMode == .directExpanded {
            guard let selectedNodeID else {
                return .focus
            }

            if nodeID == selectedNodeID {
                return .focus
            }

            if selectedBranchNodeIDs.contains(nodeID) {
                return .related
            }

            return .context
        }

        if expandedNodeIDs.contains(nodeID) {
            return .focus
        }

        if topLevelIDs.contains(nodeID) {
            return .related
        }

        return .context
    }

    private func edgeEmphasis(
        for edge: SemanticEdge,
        expandedNodeIDs: Set<String>,
        presentationMode: GraphPresentationMode,
        selectedNodeID: String?,
        selectedBranchNodeIDs: Set<String>
    ) -> GraphEmphasis {
        if presentationMode == .directExpanded {
            guard let selectedNodeID else {
                return .focus
            }

            if edge.sourceID == selectedNodeID || edge.targetID == selectedNodeID {
                return .focus
            }

            if selectedBranchNodeIDs.contains(edge.sourceID) && selectedBranchNodeIDs.contains(edge.targetID) {
                return .related
            }

            return .context
        }

        if expandedNodeIDs.contains(edge.sourceID) && expandedNodeIDs.contains(edge.targetID) {
            return .focus
        }

        if expandedNodeIDs.contains(edge.sourceID) || expandedNodeIDs.contains(edge.targetID) {
            return .related
        }

        return .context
    }

    private func emphasis(for nodeID: String, focusID: String?, relatedIDs: Set<String>) -> GraphEmphasis {
        if nodeID == focusID {
            return .focus
        }

        if relatedIDs.contains(nodeID) {
            return .related
        }

        return .context
    }

    private func flowLayout(
        nodes: [SemanticNode],
        edges: [SemanticEdge],
        rankedNodeIDs: [String],
        topLevelIDs: [String],
        presentationMode: GraphPresentationMode,
        layoutScale: CGFloat
    ) -> [String: CGPoint] {
        guard nodes.isEmpty == false else {
            return [:]
        }

        let nodesByID = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0) })
        let nodeIDsByIndex = nodes.map(\.id)
        var incomingCount: [String: Int] = [:]
        var outgoingCount: [String: Int] = [:]
        for edge in edges {
            incomingCount[edge.targetID, default: 0] += 1
            outgoingCount[edge.sourceID, default: 0] += 1
        }

        let fallbackRankedIDs = rankedNodeIDs.isEmpty ? nodeIDsByIndex : rankedNodeIDs
        let rankByID = Dictionary(uniqueKeysWithValues: fallbackRankedIDs.enumerated().map { ($1, $0) })
        let topLevelSet = Set(topLevelIDs)
        var depthByIndex: [Int: Int] = [:]
        depthByIndex.reserveCapacity(nodeIDsByIndex.count)
        for nodeIndex in nodeIDsByIndex.indices {
            let nodeID = nodeIDsByIndex[nodeIndex]
            guard let node = nodesByID[nodeID] else {
                depthByIndex[nodeIndex] = 0
                continue
            }
            depthByIndex[nodeIndex] = fileTreeDepth(for: node)
        }

        let maxDepth = depthByIndex.values.max() ?? 0
        var columns = Array(repeating: [Int](), count: maxDepth + 1)
        for nodeIndex in nodeIDsByIndex.indices {
            let depth = depthByIndex[nodeIndex, default: 0]
            columns[depth].append(nodeIndex)
        }

        for columnIndex in columns.indices {
            columns[columnIndex].sort { lhs, rhs in
                let lhsID = nodeIDsByIndex[lhs]
                let rhsID = nodeIDsByIndex[rhs]
                let lhsNode = nodesByID[lhsID]
                let rhsNode = nodesByID[rhsID]

                let lhsTopLevel = topLevelSet.contains(lhsID)
                let rhsTopLevel = topLevelSet.contains(rhsID)
                if lhsTopLevel != rhsTopLevel {
                    return lhsTopLevel
                }

                if lhsNode?.relativePath != rhsNode?.relativePath {
                    return (lhsNode?.relativePath ?? lhsID).localizedStandardCompare(rhsNode?.relativePath ?? rhsID) == .orderedAscending
                }

                if lhsNode?.kind != rhsNode?.kind {
                    return semanticKindDepthOrder(lhsNode?.kind ?? .file) < semanticKindDepthOrder(rhsNode?.kind ?? .file)
                }

                return rankByID[lhsID, default: .max] < rankByID[rhsID, default: .max]
            }
        }

        var positions = Dictionary(uniqueKeysWithValues: nodeIDsByIndex.map { ($0, CGPoint.zero) })

        positions = rebalanceDepthColumns(
            positions: positions,
            nodesByID: nodesByID,
            nodeIDsByIndex: nodeIDsByIndex,
            depthByIndex: depthByIndex,
            rankByID: rankByID,
            presentationMode: presentationMode,
            layoutScale: layoutScale
        )

        return topCenteredPositions(from: positions)
    }

    private func rebalanceDepthColumns(
        positions: [String: CGPoint],
        nodesByID: [String: SemanticNode],
        nodeIDsByIndex: [String],
        depthByIndex: [Int: Int],
        rankByID: [String: Int],
        presentationMode: GraphPresentationMode,
        layoutScale: CGFloat
    ) -> [String: CGPoint] {
        var byDepth: [Int: [String]] = [:]
        for (nodeIndex, nodeID) in nodeIDsByIndex.enumerated() {
            let depth = depthByIndex[nodeIndex, default: 0]
            byDepth[depth, default: []].append(nodeID)
        }

        let baseDepthSpacing: CGFloat
        let laneSpacing: CGFloat
        let rowSpacing: CGFloat
        let rowDriftX: CGFloat
        switch presentationMode {
        case .dogfood:
            baseDepthSpacing = 430
            laneSpacing = 300
            rowSpacing = 170
            rowDriftX = 108
        case .guided:
            baseDepthSpacing = 440
            laneSpacing = 320
            rowSpacing = 180
            rowDriftX = 120
        case .expanded:
            baseDepthSpacing = 470
            laneSpacing = 340
            rowSpacing = 195
            rowDriftX = 132
        case .directExpanded, .simple:
            baseDepthSpacing = 520
            laneSpacing = 380
            rowSpacing = 220
            rowDriftX = 144
        }
        let nodeDensityScale = min(max(sqrt(Double(nodeIDsByIndex.count)) / 8.0, 1.0), 2.2)
        let clampedLayoutScale = min(max(layoutScale, 0.6), 6.0)
        let scaledDepthSpacing = baseDepthSpacing * CGFloat(nodeDensityScale) * clampedLayoutScale
        let scaledLaneSpacing = laneSpacing * CGFloat(nodeDensityScale) * clampedLayoutScale
        let scaledRowSpacing = rowSpacing * CGFloat(nodeDensityScale) * clampedLayoutScale
        let scaledRowDriftX = rowDriftX * CGFloat(nodeDensityScale) * clampedLayoutScale

        var output: [String: CGPoint] = positions
        for (depth, nodeIDs) in byDepth {
            let sorted = nodeIDs.sorted { lhs, rhs in
                let lhsPath = nodesByID[lhs]?.relativePath ?? lhs
                let rhsPath = nodesByID[rhs]?.relativePath ?? rhs
                if lhsPath != rhsPath {
                    return lhsPath.localizedStandardCompare(rhsPath) == .orderedAscending
                }
                return rankByID[lhs, default: .max] < rankByID[rhs, default: .max]
            }

            let count = sorted.count
            let laneCount = preferredLaneCount(
                forNodeCount: count,
                presentationMode: presentationMode
            )
            let laneHalf = CGFloat(max(laneCount - 1, 0)) / 2
            let rowCount = Int(ceil(Double(count) / Double(laneCount)))
            let rowHalf = CGFloat(max(rowCount - 1, 0)) / 2

            for (offset, nodeID) in sorted.enumerated() {
                let lane = offset % laneCount
                let row = offset / laneCount
                let x = ((CGFloat(lane) - laneHalf) * scaledLaneSpacing) + ((CGFloat(row) - rowHalf) * scaledRowDriftX)
                let y = (CGFloat(depth) * scaledDepthSpacing) + (CGFloat(row) * scaledRowSpacing)
                output[nodeID] = CGPoint(x: x, y: y)
            }
        }

        return output
    }

    private func preferredLaneCount(
        forNodeCount count: Int,
        presentationMode: GraphPresentationMode
    ) -> Int {
        guard count > 1 else {
            return 1
        }

        let base: Int
        let maximum: Int
        switch presentationMode {
        case .dogfood:
            base = Int(ceil(sqrt(Double(count)) * 1.5))
            maximum = 5
        case .guided:
            base = Int(ceil(sqrt(Double(count)) * 1.6))
            maximum = 5
        case .expanded:
            base = Int(ceil(sqrt(Double(count)) * 1.8))
            maximum = 7
        case .directExpanded, .simple:
            base = Int(ceil(sqrt(Double(count)) * 2.1))
            maximum = 9
        }

        return max(1, min(maximum, base))
    }

    private func fileTreeDepth(for node: SemanticNode) -> Int {
        let pathComponents = node.relativePath.split(separator: "/")
        let pathDepth = pathComponents.count

        switch node.kind {
        case .module, .folder:
            // Repository has empty relativePath and should anchor depth 0.
            return node.relativePath.isEmpty ? 0 : pathDepth
        case .file:
            return pathDepth
        case .app, .view, .store, .model, .protocolKind, .actor, .service:
            return pathDepth + semanticDepthOffset(for: node.kind)
        }
    }

    private func semanticDepthOffset(for kind: SemanticNodeKind) -> Int {
        switch kind {
        case .module, .folder, .file:
            return 0
        case .app, .view, .store, .model, .protocolKind, .actor, .service:
            return 1
        }
    }

    private func semanticKindDepthOrder(_ kind: SemanticNodeKind) -> Int {
        switch kind {
        case .module:
            return 0
        case .folder:
            return 1
        case .file:
            return 2
        case .app:
            return 3
        case .view:
            return 4
        case .store:
            return 5
        case .service:
            return 6
        case .model:
            return 7
        case .protocolKind:
            return 8
        case .actor:
            return 9
        }
    }

    private func resolveElementOverlaps(
        positions: [String: CGPoint],
        nodes: [SemanticNode],
        edges: [SemanticEdge],
        topLevelIDs: Set<String>,
        expandedNodeIDs: Set<String>,
        presentationMode: GraphPresentationMode
    ) -> [String: CGPoint] {
        guard nodes.count > 1 else {
            return positions
        }

        var adjusted = positions
        let nodeIDs = nodes.map(\.id)
        let nodesByID = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0) })
        let emphasisByID = Dictionary(uniqueKeysWithValues: nodeIDs.map { nodeID in
            (
                nodeID,
                emphasis(
                    for: nodeID,
                    topLevelIDs: topLevelIDs,
                    expandedNodeIDs: expandedNodeIDs,
                    presentationMode: presentationMode,
                    selectedNodeID: nil,
                    selectedBranchNodeIDs: []
                )
            )
        })

        for _ in 0..<30 {
            var deltas: [String: CGVector] = [:]

            for lhsOffset in nodeIDs.indices {
                let lhsID = nodeIDs[lhsOffset]
                guard let lhsPosition = adjusted[lhsID] else {
                    continue
                }

                for rhsID in nodeIDs.dropFirst(lhsOffset + 1) {
                    guard let rhsPosition = adjusted[rhsID] else {
                        continue
                    }

                    let lhsEmphasis = emphasisByID[lhsID] ?? .context
                    let rhsEmphasis = emphasisByID[rhsID] ?? .context
                    let lhsNode = nodesByID[lhsID]
                    let rhsNode = nodesByID[rhsID]
                    let lhsSize = lhsNode.map { SemanticGraphCardMetrics.size(for: $0, emphasis: lhsEmphasis) }
                        ?? SemanticGraphCardMetrics.size(for: lhsEmphasis)
                    let rhsSize = rhsNode.map { SemanticGraphCardMetrics.size(for: $0, emphasis: rhsEmphasis) }
                        ?? SemanticGraphCardMetrics.size(for: rhsEmphasis)

                    let minimumDX = (lhsSize.width + rhsSize.width) / 2 + 24
                    let minimumDY = (lhsSize.height + rhsSize.height) / 2 + 20
                    let dx = rhsPosition.x - lhsPosition.x
                    let dy = rhsPosition.y - lhsPosition.y
                    let overlapX = minimumDX - abs(dx)
                    let overlapY = minimumDY - abs(dy)

                    guard overlapX > 0, overlapY > 0 else {
                        continue
                    }

                    if overlapX < overlapY {
                        let direction: CGFloat = dx >= 0 ? 1 : -1
                        let shift = overlapX / 2
                        deltas[lhsID, default: .zero].dx -= direction * shift
                        deltas[rhsID, default: .zero].dx += direction * shift
                    } else {
                        let direction: CGFloat = dy >= 0 ? 1 : -1
                        let shift = overlapY / 2
                        deltas[lhsID, default: .zero].dy -= direction * shift
                        deltas[rhsID, default: .zero].dy += direction * shift
                    }
                }
            }

            for edge in edges {
                guard
                    let source = adjusted[edge.sourceID],
                    let target = adjusted[edge.targetID]
                else {
                    continue
                }

                for nodeID in nodeIDs where nodeID != edge.sourceID && nodeID != edge.targetID {
                    guard let nodePosition = adjusted[nodeID] else {
                        continue
                    }
                    let emphasis = emphasisByID[nodeID] ?? .context
                    let cardSize = nodesByID[nodeID].map { SemanticGraphCardMetrics.size(for: $0, emphasis: emphasis) }
                        ?? SemanticGraphCardMetrics.size(for: emphasis)
                    let expandedRect = CGRect(
                        x: nodePosition.x - (cardSize.width / 2) - 14,
                        y: nodePosition.y - (cardSize.height / 2) - 14,
                        width: cardSize.width + 28,
                        height: cardSize.height + 28
                    )

                    guard segmentIntersectsRect(start: source, end: target, rect: expandedRect) else {
                        continue
                    }

                    let segment = CGVector(dx: target.x - source.x, dy: target.y - source.y)
                    let length = max(hypot(segment.dx, segment.dy), 0.001)
                    let normal = CGVector(dx: -segment.dy / length, dy: segment.dx / length)
                    let toNode = CGVector(dx: nodePosition.x - source.x, dy: nodePosition.y - source.y)
                    let side = (normal.dx * toNode.dx) + (normal.dy * toNode.dy) >= 0 ? 1.0 : -1.0
                    deltas[nodeID, default: .zero].dx += normal.dx * 8 * side
                    deltas[nodeID, default: .zero].dy += normal.dy * 8 * side
                }
            }

            var moved = false
            for (nodeID, delta) in deltas {
                guard let point = adjusted[nodeID] else {
                    continue
                }
                let next = CGPoint(x: point.x + delta.dx, y: point.y + delta.dy)
                if abs(delta.dx) > 0.1 || abs(delta.dy) > 0.1 {
                    moved = true
                }
                adjusted[nodeID] = next
            }

            if moved == false {
                break
            }
        }

        return adjusted
    }

    private func segmentIntersectsRect(start: CGPoint, end: CGPoint, rect: CGRect) -> Bool {
        if rect.contains(start) || rect.contains(end) {
            return true
        }

        let topLeft = CGPoint(x: rect.minX, y: rect.minY)
        let topRight = CGPoint(x: rect.maxX, y: rect.minY)
        let bottomLeft = CGPoint(x: rect.minX, y: rect.maxY)
        let bottomRight = CGPoint(x: rect.maxX, y: rect.maxY)

        return segmentsIntersect(start, end, topLeft, topRight) ||
            segmentsIntersect(start, end, topRight, bottomRight) ||
            segmentsIntersect(start, end, bottomRight, bottomLeft) ||
            segmentsIntersect(start, end, bottomLeft, topLeft)
    }

    private func segmentsIntersect(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) -> Bool {
        let denominator = ((d.y - c.y) * (b.x - a.x)) - ((d.x - c.x) * (b.y - a.y))
        guard abs(denominator) > 0.000_001 else {
            return false
        }

        let ua = (((d.x - c.x) * (a.y - c.y)) - ((d.y - c.y) * (a.x - c.x))) / denominator
        let ub = (((b.x - a.x) * (a.y - c.y)) - ((b.y - a.y) * (a.x - c.x))) / denominator
        return (0...1).contains(ua) && (0...1).contains(ub)
    }

    private func stableLayout(
        for nodes: [SemanticNode],
        edges: [SemanticEdge],
        rankedNodeIDs: [String],
        topLevelIDs: [String],
        rankedNeighborsByNode: [String: [String]],
        lens: WorkspaceLens,
        presentationMode: GraphPresentationMode,
        layoutScale: CGFloat
    ) -> [String: CGPoint] {
        let clampedLayoutScale = min(max(layoutScale, 0.6), 3.0)
        let nodesByID = Dictionary(uniqueKeysWithValues: nodes.map { ($0.id, $0) })
        let visibleNodeIDs = Set(nodes.map(\.id))
        let hierarchyEdges = hierarchyEdges(
            from: edges,
            visibleNodeIDs: visibleNodeIDs,
            includeSelfEdges: true
        )
        let hierarchyNodeIDs = Set(hierarchyEdges.flatMap { [$0.sourceID, $0.targetID] })
        let hierarchyIncomingIDs = Set(hierarchyEdges.map(\.targetID))

        var rootIDs = rankedNodeIDs.filter { nodeID in
            visibleNodeIDs.contains(nodeID) &&
                hierarchyNodeIDs.contains(nodeID) &&
                hierarchyIncomingIDs.contains(nodeID) == false
        }

        if rootIDs.isEmpty {
            rootIDs = topLevelIDs.filter { visibleNodeIDs.contains($0) }
        }

        if rootIDs.isEmpty {
            rootIDs = Array(rankedNodeIDs.filter { visibleNodeIDs.contains($0) }.prefix(4))
        }

        if rootIDs.isEmpty, let fallbackRootID = nodes.first?.id {
            rootIDs = [fallbackRootID]
        }

        var positions: [String: CGPoint] = [:]
        let columnCount = rootColumnCount(
            forRootCount: rootIDs.count,
            presentationMode: presentationMode
        )
        let rowCount = Int(ceil(Double(rootIDs.count) / Double(max(columnCount, 1))))
        let columnSpacing = rootColumnSpacing(for: lens, presentationMode: presentationMode) * clampedLayoutScale
        let rowSpacing = rootRowSpacing(for: lens, presentationMode: presentationMode) * clampedLayoutScale
        let halfColumnSpan = CGFloat(max(columnCount - 1, 0)) / 2
        let halfRowSpan = CGFloat(max(rowCount - 1, 0)) / 2

        for (index, rootID) in rootIDs.enumerated() {
            let column = index % columnCount
            let row = index / columnCount
            let x = (CGFloat(column) - halfColumnSpan) * columnSpacing
            let y = (CGFloat(row) - halfRowSpan) * rowSpacing
            positions[rootID] = CGPoint(x: x, y: y)
        }

        var rootForNode: [String: String] = Dictionary(uniqueKeysWithValues: rootIDs.map { ($0, $0) })
        var depthForNode: [String: Int] = Dictionary(uniqueKeysWithValues: rootIDs.map { ($0, 0) })
        var parentForNode: [String: String] = [:]
        var queue: [(nodeID: String, rootID: String, depth: Int)] = rootIDs.map { ($0, $0, 0) }
        let depthCap = maxBranchDepth(for: lens)

        while queue.isEmpty == false {
            let current = queue.removeFirst()
            guard current.depth < depthCap else {
                continue
            }

            for neighborID in rankedNeighborsByNode[current.nodeID, default: []] where visibleNodeIDs.contains(neighborID) {
                guard rootForNode[neighborID] == nil else {
                    continue
                }

                rootForNode[neighborID] = current.rootID
                depthForNode[neighborID] = current.depth + 1
                parentForNode[neighborID] = current.nodeID
                queue.append((neighborID, current.rootID, current.depth + 1))
            }
        }

        var overflowIndex = 0
        for nodeID in rankedNodeIDs where visibleNodeIDs.contains(nodeID) && rootForNode[nodeID] == nil {
            let fallbackRoot = rootIDs[overflowIndex % rootIDs.count]
            rootForNode[nodeID] = fallbackRoot
            depthForNode[nodeID] = 1
            parentForNode[nodeID] = fallbackRoot
            overflowIndex += 1
        }

        let rootIDSet = Set(rootIDs)
        struct BranchBucketKey: Hashable {
            let rootID: String
            let depth: Int
        }

        var buckets: [BranchBucketKey: [String]] = [:]
        for nodeID in visibleNodeIDs where rootIDSet.contains(nodeID) == false {
            guard let rootID = rootForNode[nodeID] else {
                continue
            }

            let depth = min(max(depthForNode[nodeID] ?? 1, 1), depthCap)
            let key = BranchBucketKey(rootID: rootID, depth: depth)
            buckets[key, default: []].append(nodeID)
        }

        for key in buckets.keys {
            buckets[key]?.sort { lhs, rhs in
                guard
                    let lhsNode = nodesByID[lhs],
                    let rhsNode = nodesByID[rhs]
                else {
                    return lhs.localizedStandardCompare(rhs) == .orderedAscending
                }

                return nodeOrdering(lhs: lhsNode, rhs: rhsNode)
            }
        }

        let childrenByParent = sortedChildrenByParent(parentForNode, nodesByID: nodesByID)

        let branchStepX = branchHorizontalSpacing(for: lens, presentationMode: presentationMode) * clampedLayoutScale
        let branchStepY = branchVerticalSpacing(for: lens, presentationMode: presentationMode) * clampedLayoutScale
        let siblingGapUnits = siblingGapUnitSpacing(for: presentationMode)
        let laneShiftX = branchLaneShiftX(for: presentationMode) * clampedLayoutScale
        var subtreeUnitsCache: [String: CGFloat] = [:]

        func subtreeUnits(for nodeID: String) -> CGFloat {
            if let cached = subtreeUnitsCache[nodeID] {
                return cached
            }

            let children = childrenByParent[nodeID, default: []]
            guard children.isEmpty == false else {
                subtreeUnitsCache[nodeID] = 1
                return 1
            }

            var total: CGFloat = 0
            for childID in children {
                total += subtreeUnits(for: childID)
            }

            total += siblingGapUnits * CGFloat(max(children.count - 1, 0))
            let clamped = max(total, 1)
            subtreeUnitsCache[nodeID] = clamped
            return clamped
        }

        func placeChildren(parentID: String, rootY: CGFloat, depth: Int, parentCenterX: CGFloat) {
            let children = childrenByParent[parentID, default: []]
            guard children.isEmpty == false else {
                return
            }

            let childUnitWidths = children.map { subtreeUnits(for: $0) }
            let totalUnits = childUnitWidths.reduce(0, +) + (siblingGapUnits * CGFloat(max(children.count - 1, 0)))
            var cursorX = parentCenterX - ((totalUnits * branchStepX) / 2)
            let depthY = rootY + (CGFloat(depth) * branchStepY)

            for (index, childID) in children.enumerated() {
                let widthUnits = childUnitWidths[index]
                let width = widthUnits * branchStepX
                var childCenterX = cursorX + (width / 2)
                let laneIndex = stableLaneIndex(for: nodesByID[childID], lens: lens)
                childCenterX += CGFloat(laneIndex - 2) * laneShiftX
                positions[childID] = CGPoint(x: childCenterX, y: depthY)
                placeChildren(parentID: childID, rootY: rootY, depth: depth + 1, parentCenterX: childCenterX)
                cursorX += width + (siblingGapUnits * branchStepX)
            }
        }

        for rootID in rootIDs {
            guard let rootPosition = positions[rootID] else {
                continue
            }

            placeChildren(
                parentID: rootID,
                rootY: rootPosition.y,
                depth: 1,
                parentCenterX: rootPosition.x
            )
        }

        for nodeID in visibleNodeIDs where positions[nodeID] == nil {
            positions[nodeID] = .zero
        }

        return positions
    }

    private func rootColumnCount(
        forRootCount rootCount: Int,
        presentationMode: GraphPresentationMode
    ) -> Int {
        guard rootCount > 1 else {
            return 1
        }

        switch presentationMode {
        case .dogfood:
            return 1
        case .guided:
            return min(2, rootCount)
        case .expanded:
            return min(3, max(2, Int(ceil(Double(rootCount) / 3))))
        case .directExpanded, .simple:
            if rootCount <= 2 {
                return rootCount
            }

            return min(6, max(3, Int(ceil(sqrt(Double(rootCount))))))
        }
    }

    private func rootColumnSpacing(for lens: WorkspaceLens, presentationMode: GraphPresentationMode) -> CGFloat {
        switch presentationMode {
        case .dogfood:
            switch lens {
            case .overview, .dependencies:
                return 1_040
            case .swiftUI, .protocols, .concurrency:
                return 980
            }
        case .guided:
            switch lens {
            case .overview, .dependencies:
                return 1_360
            case .swiftUI, .protocols, .concurrency:
                return 1_260
            }
        case .expanded:
            switch lens {
            case .overview, .dependencies:
                return 1_180
            case .swiftUI, .protocols, .concurrency:
                return 1_080
            }
        case .directExpanded, .simple:
            switch lens {
            case .overview, .dependencies:
                return 1_620
            case .swiftUI, .protocols, .concurrency:
                return 1_500
            }
        }
    }

    private func rootRowSpacing(for lens: WorkspaceLens, presentationMode: GraphPresentationMode) -> CGFloat {
        switch presentationMode {
        case .dogfood:
            switch lens {
            case .overview, .dependencies:
                return 760
            case .swiftUI, .protocols, .concurrency:
                return 720
            }
        case .guided:
            switch lens {
            case .overview, .dependencies:
                return 1_060
            case .swiftUI, .protocols, .concurrency:
                return 980
            }
        case .expanded:
            switch lens {
            case .overview, .dependencies:
                return 860
            case .swiftUI, .protocols, .concurrency:
                return 800
            }
        case .directExpanded, .simple:
            switch lens {
            case .overview, .dependencies:
                return 1_020
            case .swiftUI, .protocols, .concurrency:
                return 940
            }
        }
    }

    private func branchHorizontalSpacing(for lens: WorkspaceLens, presentationMode: GraphPresentationMode) -> CGFloat {
        switch presentationMode {
        case .dogfood:
            switch lens {
            case .overview, .dependencies:
                return 340
            case .swiftUI, .protocols, .concurrency:
                return 320
            }
        case .guided:
            switch lens {
            case .overview, .dependencies:
                return 380
            case .swiftUI, .protocols, .concurrency:
                return 340
            }
        case .expanded:
            switch lens {
            case .overview, .dependencies:
                return 400
            case .swiftUI, .protocols, .concurrency:
                return 360
            }
        case .directExpanded, .simple:
            switch lens {
            case .overview, .dependencies:
                return 460
            case .swiftUI, .protocols, .concurrency:
                return 420
            }
        }
    }

    private func branchVerticalSpacing(for lens: WorkspaceLens, presentationMode: GraphPresentationMode) -> CGFloat {
        switch presentationMode {
        case .dogfood:
            switch lens {
            case .overview:
                return 560
            case .swiftUI, .protocols, .concurrency, .dependencies:
                return 530
            }
        case .guided:
            switch lens {
            case .overview:
                return 640
            case .swiftUI, .protocols, .concurrency, .dependencies:
                return 610
            }
        case .expanded:
            switch lens {
            case .overview:
                return 690
            case .swiftUI, .protocols, .concurrency, .dependencies:
                return 640
            }
        case .directExpanded, .simple:
            switch lens {
            case .overview:
                return 760
            case .swiftUI, .protocols, .concurrency, .dependencies:
                return 700
            }
        }
    }

    private func siblingGapUnitSpacing(for presentationMode: GraphPresentationMode) -> CGFloat {
        switch presentationMode {
        case .dogfood:
            return 1.0
        case .guided:
            return 0.96
        case .expanded:
            return 0.88
        case .directExpanded, .simple:
            return 0.68
        }
    }

    private func branchLaneShiftX(for presentationMode: GraphPresentationMode) -> CGFloat {
        switch presentationMode {
        case .dogfood:
            return 40
        case .guided:
            return 36
        case .expanded:
            return 30
        case .directExpanded, .simple:
            return 18
        }
    }

    private func maxBranchDepth(for lens: WorkspaceLens) -> Int {
        switch lens {
        case .overview, .dependencies:
            return 5
        case .swiftUI, .protocols, .concurrency:
            return 4
        }
    }

    private func stableLaneIndex(for node: SemanticNode?, lens: WorkspaceLens) -> Int {
        guard let node else {
            return 0
        }

        switch lens {
        case .overview:
            switch node.kind {
            case .app:
                return 0
            case .store, .service:
                return 1
            case .view:
                return 2
            case .model, .protocolKind, .actor:
                return 3
            case .module, .folder, .file:
                return 4
            }
        case .swiftUI:
            switch node.kind {
            case .app, .store, .service:
                return 0
            case .view:
                return 1
            case .model:
                return 2
            case .protocolKind, .actor:
                return 3
            case .module, .folder, .file:
                return 4
            }
        case .protocols:
            switch node.kind {
            case .protocolKind:
                return 0
            case .model, .service, .store:
                return 1
            case .view, .app:
                return 2
            case .actor:
                return 3
            case .module, .folder, .file:
                return 4
            }
        case .concurrency:
            switch node.kind {
            case .actor:
                return 0
            case .service, .store:
                return 1
            case .app, .view:
                return 2
            case .model, .protocolKind:
                return 3
            case .module, .folder, .file:
                return 4
            }
        case .dependencies:
            switch node.kind {
            case .file, .folder, .module:
                return 0
            case .app, .store, .service:
                return 1
            case .view:
                return 2
            case .model, .protocolKind, .actor:
                return 3
            }
        }
    }

    private func layout(
        for nodes: [SemanticNode],
        edges: [SemanticEdge],
        lens: WorkspaceLens,
        focusID: String?,
        relatedIDs: Set<String>,
        layoutScale: CGFloat
    ) -> [String: CGPoint] {
        var positions: [String: CGPoint] = [:]
        var anchorPositions: [String: CGPoint] = [:]
        let anchorAngles = anchorAngles(for: nodes, edges: edges, lens: lens)
        let clampedLayoutScale = min(max(layoutScale, 0.6), 12.0)

        if let focusID {
            positions[focusID] = .zero
            anchorPositions[focusID] = .zero
        }

        let remainingNodes = nodes.filter { $0.id != focusID }
        let relatedNodes = remainingNodes
            .filter { relatedIDs.contains($0.id) }
            .sorted(by: nodeOrdering)
        let contextNodes = remainingNodes
            .filter { relatedIDs.contains($0.id) == false }
            .sorted(by: nodeOrdering)

        let relatedPlacements = balancedPositions(
            for: relatedNodes,
            radius: preferredRadius(for: relatedNodes.count, emphasis: .related, layoutScale: clampedLayoutScale),
            candidateAngles: primaryAngles(count: max(relatedNodes.count, 6)),
            anchorAngles: anchorAngles
        )
        for (nodeID, position) in relatedPlacements.placements {
            positions[nodeID] = position
        }
        anchorPositions.merge(relatedPlacements.anchors, uniquingKeysWith: { _, new in new })

        let contextPlacements = balancedPositions(
            for: contextNodes,
            radius: preferredRadius(for: contextNodes.count, emphasis: .context, layoutScale: clampedLayoutScale),
            candidateAngles: secondaryAngles(count: max(contextNodes.count, 8)),
            anchorAngles: anchorAngles
        )
        for (nodeID, position) in contextPlacements.placements {
            positions[nodeID] = position
        }
        anchorPositions.merge(contextPlacements.anchors, uniquingKeysWith: { _, new in new })

        return relaxedPositions(
            from: positions,
            anchors: anchorPositions,
            nodes: nodes,
            edges: edges,
            focusID: focusID,
            relatedIDs: relatedIDs,
            layoutScale: clampedLayoutScale
        )
    }

    private func preferredRadius(for nodeCount: Int, emphasis: GraphEmphasis, layoutScale: CGFloat) -> CGFloat {
        let base: CGFloat

        switch emphasis {
        case .focus:
            base = 0
        case .related:
            base = 360
        case .context:
            base = 620
        }

        let densityOffset = min(CGFloat(nodeCount) * 18, emphasis == .context ? 220 : 120)
        return (base + densityOffset) * layoutScale
    }

    private func balancedPositions(
        for nodes: [SemanticNode],
        radius: CGFloat,
        candidateAngles: [CGFloat],
        anchorAngles: [String: CGFloat]
    ) -> (placements: [String: CGPoint], anchors: [String: CGPoint]) {
        guard nodes.isEmpty == false else {
            return ([:], [:])
        }

        var availableAngles = candidateAngles
        var positions: [String: CGPoint] = [:]
        var anchors: [String: CGPoint] = [:]

        for node in nodes.sorted(by: { preferredAngle(for: $0, anchorAngles: anchorAngles) < preferredAngle(for: $1, anchorAngles: anchorAngles) }) {
            let preferred = preferredAngle(for: node, anchorAngles: anchorAngles)
            let selectedAngle = availableAngles.min { lhs, rhs in
                angularDistance(lhs, preferred) < angularDistance(rhs, preferred)
            } ?? preferred
            let anchorPoint = CGPoint(
                x: cos(preferred) * radius,
                y: sin(preferred) * radius
            )

            positions[node.id] = CGPoint(
                x: cos(selectedAngle) * radius,
                y: sin(selectedAngle) * radius
            )
            anchors[node.id] = anchorPoint

            if let index = availableAngles.firstIndex(of: selectedAngle) {
                availableAngles.remove(at: index)
            }
        }

        return (positions, anchors)
    }

    private struct GridKey: Hashable {
        let x: Int
        let y: Int
    }

    private func relaxedPositions(
        from seedPositions: [String: CGPoint],
        anchors: [String: CGPoint],
        nodes: [SemanticNode],
        edges: [SemanticEdge],
        focusID: String?,
        relatedIDs: Set<String>,
        layoutScale: CGFloat
    ) -> [String: CGPoint] {
        var positions = seedPositions
        let nodeIDs = nodes.map(\.id)

        guard nodeIDs.count > 1 else {
            return positions
        }

        let iterationCount: Int
        switch nodeIDs.count {
        case 0...80:
            iterationCount = 24
        case 81...200:
            iterationCount = 18
        default:
            iterationCount = 12
        }

        let cellSize = max(160, 260 * layoutScale)

        for _ in 0..<iterationCount {
            var adjustments: [String: CGVector] = [:]
            var buckets: [GridKey: [String]] = [:]

            for nodeID in nodeIDs {
                guard let position = positions[nodeID] else {
                    continue
                }
                guard
                    let gridX = gridIndex(for: position.x, cellSize: cellSize),
                    let gridY = gridIndex(for: position.y, cellSize: cellSize)
                else {
                    positions[nodeID] = .zero
                    continue
                }
                buckets[GridKey(x: gridX, y: gridY), default: []].append(nodeID)
            }

            for (cell, members) in buckets {
                for dx in -1...1 {
                    for dy in -1...1 {
                        let neighborCell = GridKey(x: cell.x + dx, y: cell.y + dy)
                        guard let neighborMembers = buckets[neighborCell] else {
                            continue
                        }

                        for lhsID in members {
                            guard let lhsPosition = positions[lhsID] else {
                                continue
                            }

                            for rhsID in neighborMembers where lhsID.localizedStandardCompare(rhsID) == .orderedAscending {
                                guard let rhsPosition = positions[rhsID] else {
                                    continue
                                }

                                let distanceX = rhsPosition.x - lhsPosition.x
                                let distanceY = rhsPosition.y - lhsPosition.y
                                let distance = max(hypot(distanceX, distanceY), 0.001)
                                let minimumDistance = minimumCenterDistance(
                                    between: emphasis(for: lhsID, focusID: focusID, relatedIDs: relatedIDs),
                                    and: emphasis(for: rhsID, focusID: focusID, relatedIDs: relatedIDs),
                                    layoutScale: layoutScale
                                )

                                guard distance < minimumDistance else {
                                    continue
                                }

                                let overlap = (minimumDistance - distance) / 2
                                let normal = CGVector(
                                    dx: distanceX / distance,
                                    dy: distanceY / distance
                                )
                                let correction = CGVector(
                                    dx: normal.dx * overlap,
                                    dy: normal.dy * overlap
                                )

                                adjustments[lhsID, default: .zero].dx -= correction.dx
                                adjustments[lhsID, default: .zero].dy -= correction.dy
                                adjustments[rhsID, default: .zero].dx += correction.dx
                                adjustments[rhsID, default: .zero].dy += correction.dy
                            }
                        }
                    }
                }
            }

            for edge in edges {
                guard
                    let source = positions[edge.sourceID],
                    let target = positions[edge.targetID]
                else {
                    continue
                }

                let dx = target.x - source.x
                let dy = target.y - source.y
                let distance = max(hypot(dx, dy), 0.001)
                let targetDistance: CGFloat = (edge.kind.isStructuralFamily ? 180 : 220) * layoutScale
                let stretch = distance - targetDistance
                guard abs(stretch) > 0.5 else {
                    continue
                }

                let springStrength: CGFloat = 0.024 + CGFloat(edge.weight) * 0.016
                let force = stretch * springStrength
                let normal = CGVector(dx: dx / distance, dy: dy / distance)
                let correction = CGVector(dx: normal.dx * force, dy: normal.dy * force)

                adjustments[edge.sourceID, default: .zero].dx += correction.dx
                adjustments[edge.sourceID, default: .zero].dy += correction.dy
                adjustments[edge.targetID, default: .zero].dx -= correction.dx
                adjustments[edge.targetID, default: .zero].dy -= correction.dy
            }

            for nodeID in nodeIDs where nodeID != focusID {
                guard let position = positions[nodeID] else {
                    continue
                }

                let emphasis = emphasis(for: nodeID, focusID: focusID, relatedIDs: relatedIDs)
                let minimumRadius = minimumOrbitRadius(for: emphasis, layoutScale: layoutScale)
                let distanceFromCenter = max(hypot(position.x, position.y), 0.001)

                guard distanceFromCenter < minimumRadius else {
                    continue
                }

                let outward = CGVector(
                    dx: position.x / distanceFromCenter,
                    dy: position.y / distanceFromCenter
                )
                let boost = minimumRadius - distanceFromCenter

                adjustments[nodeID, default: .zero].dx += outward.dx * boost
                adjustments[nodeID, default: .zero].dy += outward.dy * boost
            }

            for nodeID in nodeIDs where nodeID != focusID {
                guard
                    let position = positions[nodeID],
                    let anchor = anchors[nodeID]
                else {
                    continue
                }

                adjustments[nodeID, default: .zero].dx += (anchor.x - position.x) * 0.12
                adjustments[nodeID, default: .zero].dy += (anchor.y - position.y) * 0.12
            }

            var appliedAnyAdjustment = false

            for (nodeID, adjustment) in adjustments {
                guard focusID != nodeID, let current = positions[nodeID] else {
                    continue
                }

                if abs(adjustment.dx) > 0.01 || abs(adjustment.dy) > 0.01 {
                    appliedAnyAdjustment = true
                }

                positions[nodeID] = CGPoint(
                    x: current.x + max(min(adjustment.dx, 42), -42),
                    y: current.y + max(min(adjustment.dy, 42), -42)
                )
                if let nextPosition = positions[nodeID],
                   (nextPosition.x.isFinite == false || nextPosition.y.isFinite == false) {
                    positions[nodeID] = .zero
                }
            }

            if appliedAnyAdjustment == false {
                break
            }
        }

        return positions
    }

    private func gridIndex(for value: CGFloat, cellSize: CGFloat) -> Int? {
        guard value.isFinite, cellSize > 0 else {
            return nil
        }
        let scaled = floor(value / cellSize)
        guard scaled.isFinite else {
            return nil
        }

        let limit = CGFloat(Int.max / 4)
        guard scaled > -limit, scaled < limit else {
            return nil
        }

        return Int(scaled)
    }

    private func anchorAngles(
        for nodes: [SemanticNode],
        edges: [SemanticEdge],
        lens: WorkspaceLens
    ) -> [String: CGFloat] {
        let incidentKinds = Dictionary(uniqueKeysWithValues: nodes.map { node in
            (node.id, strongestIncidentEdgeKind(for: node.id, edges: edges))
        })

        return Dictionary(uniqueKeysWithValues: nodes.map { node in
            let baseAngle = preferredAngle(for: node, lens: lens)
            let resolvedAngle: CGFloat

            if let kind = incidentKinds[node.id] ?? nil {
                resolvedAngle = blendedAngle(baseAngle, relationAngle(for: kind, lens: lens))
            } else {
                resolvedAngle = baseAngle
            }

            return (node.id, resolvedAngle)
        })
    }

    private func minimumCenterDistance(between lhs: GraphEmphasis, and rhs: GraphEmphasis, layoutScale: CGFloat) -> CGFloat {
        let base: CGFloat
        switch (lhs, rhs) {
        case (.focus, .focus):
            base = 260
        case (.focus, .related), (.related, .focus):
            base = 250
        case (.focus, .context), (.context, .focus):
            base = 240
        case (.related, .related):
            base = 220
        case (.related, .context), (.context, .related):
            base = 205
        case (.context, .context):
            base = 188
        }
        return base * layoutScale
    }

    private func minimumOrbitRadius(for emphasis: GraphEmphasis, layoutScale: CGFloat) -> CGFloat {
        switch emphasis {
        case .focus:
            return 0
        case .related:
            return 320 * layoutScale
        case .context:
            return 520 * layoutScale
        }
    }

    private func primaryAngles(count: Int) -> [CGFloat] {
        let palette: [CGFloat] = [-110, -35, 35, 110, 180, 145, -145, 0].map { $0.radians }

        guard count > palette.count else {
            return Array(palette.prefix(count))
        }

        return evenlySpacedAngles(count: count, offset: -90)
    }

    private func secondaryAngles(count: Int) -> [CGFloat] {
        let palette: [CGFloat] = [-90, -50, -10, 30, 70, 110, 150, 190, -150, -130].map { $0.radians }

        guard count > palette.count else {
            return Array(palette.prefix(count))
        }

        return evenlySpacedAngles(count: count, offset: -90)
    }

    private func evenlySpacedAngles(count: Int, offset: CGFloat) -> [CGFloat] {
        guard count > 0 else {
            return []
        }

        return (0..<count).map { index in
            (offset + (CGFloat(index) * (360 / CGFloat(count)))).radians
        }
    }

    private func preferredAngle(for node: SemanticNode, anchorAngles: [String: CGFloat]) -> CGFloat {
        anchorAngles[node.id] ?? 0
    }

    private func preferredAngle(for node: SemanticNode, lens: WorkspaceLens) -> CGFloat {
        switch lens {
        case .overview:
            switch node.kind {
            case .app:
                return (-90).radians
            case .view:
                return 180.radians
            case .store:
                return 140.radians
            case .model:
                return 0.radians
            case .protocolKind:
                return (-35).radians
            case .actor:
                return 75.radians
            case .service:
                return 105.radians
            case .module, .folder, .file:
                return 0.radians
            }
        case .swiftUI:
            switch node.kind {
            case .app:
                return (-90).radians
            case .view:
                return 180.radians
            case .store:
                return 25.radians
            case .model:
                return 65.radians
            case .protocolKind:
                return 120.radians
            case .actor:
                return 95.radians
            case .service:
                return 140.radians
            case .module, .folder, .file:
                return 0.radians
            }
        case .protocols:
            switch node.kind {
            case .protocolKind:
                return (-90).radians
            case .view:
                return (-150).radians
            case .store:
                return 155.radians
            case .model:
                return (-15).radians
            case .service:
                return 55.radians
            case .actor:
                return 95.radians
            case .app, .module, .folder, .file:
                return 180.radians
            }
        case .concurrency:
            switch node.kind {
            case .app:
                return (-90).radians
            case .actor:
                return 0.radians
            case .service:
                return 60.radians
            case .store:
                return 150.radians
            case .view:
                return 180.radians
            case .model:
                return 110.radians
            case .protocolKind, .module, .folder, .file:
                return (-30).radians
            }
        case .dependencies:
            switch node.kind {
            case .app:
                return (-90).radians
            case .service:
                return (-150).radians
            case .store:
                return 180.radians
            case .view:
                return (-20).radians
            case .model:
                return 35.radians
            case .protocolKind:
                return 95.radians
            case .actor:
                return 145.radians
            case .module, .folder, .file:
                return 0.radians
            }
        }
    }

    private func strongestIncidentEdgeKind(for nodeID: String, edges: [SemanticEdge]) -> SemanticEdgeKind? {
        edges
            .filter { $0.sourceID == nodeID || $0.targetID == nodeID }
            .sorted { lhs, rhs in
                if lhs.weight != rhs.weight {
                    return lhs.weight > rhs.weight
                }

                if lhs.kind != rhs.kind {
                    return lhs.kind.rawValue.localizedStandardCompare(rhs.kind.rawValue) == .orderedAscending
                }

                return lhs.id.localizedStandardCompare(rhs.id) == .orderedAscending
            }
            .first?
            .kind
    }

    private func relationAngle(for kind: SemanticEdgeKind, lens: WorkspaceLens) -> CGFloat {
        switch lens {
        case .overview, .dependencies:
            if kind.isStructuralFamily {
                return 15.radians
            }
            switch kind {
            case .state:
                return 165.radians
            case .binding:
                return (-155).radians
            case .protocolConformance:
                return (-25).radians
            case .async:
                return 70.radians
            case .contains, .declares, .hasMember, .imports, .usesType, .inheritsFrom, .extends, .structural:
                return 15.radians
            }
        case .swiftUI:
            if kind.isStructuralFamily {
                return 25.radians
            }
            switch kind {
            case .state:
                return 170.radians
            case .binding:
                return (-150).radians
            case .protocolConformance:
                return 110.radians
            case .async:
                return 70.radians
            case .contains, .declares, .hasMember, .imports, .usesType, .inheritsFrom, .extends, .structural:
                return 25.radians
            }
        case .protocols:
            if kind.isStructuralFamily {
                return 20.radians
            }
            switch kind {
            case .protocolConformance:
                return (-90).radians
            case .state:
                return 165.radians
            case .binding:
                return (-145).radians
            case .async:
                return 90.radians
            case .contains, .declares, .hasMember, .imports, .usesType, .inheritsFrom, .extends, .structural:
                return 20.radians
            }
        case .concurrency:
            if kind.isStructuralFamily {
                return 45.radians
            }
            switch kind {
            case .async:
                return 10.radians
            case .state:
                return 155.radians
            case .binding:
                return (-150).radians
            case .protocolConformance:
                return 105.radians
            case .contains, .declares, .hasMember, .imports, .usesType, .inheritsFrom, .extends, .structural:
                return 45.radians
            }
        }
    }

    private func blendedAngle(_ lhs: CGFloat, _ rhs: CGFloat) -> CGFloat {
        atan2((sin(lhs) * 0.55) + (sin(rhs) * 0.45), (cos(lhs) * 0.55) + (cos(rhs) * 0.45))
    }

    private func angularDistance(_ lhs: CGFloat, _ rhs: CGFloat) -> CGFloat {
        let delta = abs(lhs - rhs).truncatingRemainder(dividingBy: (.pi * 2))
        return min(delta, (.pi * 2) - delta)
    }

    private func directionBonus(for edge: SemanticEdge) -> Double {
        edge.kind.directionBonus
    }

    private func nodeOrdering(lhs: SemanticNode, rhs: SemanticNode) -> Bool {
        if lhs.kind != rhs.kind {
            return lhs.kind.rawValue < rhs.kind.rawValue
        }

        return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
    }

    private func emphasisRank(_ emphasis: GraphEmphasis) -> Int {
        switch emphasis {
        case .focus:
            return 0
        case .related:
            return 1
        case .context:
            return 2
        }
    }
}

private enum SemanticSwiftDetailsParser {
    static func parse(signature: String?, badges: [String]) -> SemanticSwiftDetails {
        let normalizedSignature = signature?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let declaration = declarationKind(from: normalizedSignature)

        var functionEffects: Set<SemanticSwiftFunctionEffect> = []
        if containsWord("async", in: normalizedSignature) {
            functionEffects.insert(.async)
        }
        if containsWord("rethrows", in: normalizedSignature) {
            functionEffects.insert(.rethrows)
        } else if containsWord("throws", in: normalizedSignature) {
            functionEffects.insert(.throws)
        }

        var typeFeatures: Set<SemanticSwiftTypeFeature> = []
        if normalizedSignature.contains("->") {
            typeFeatures.insert(.functionType)
        }
        if normalizedSignature.contains("[") && normalizedSignature.contains("]") {
            if normalizedSignature.contains(":") {
                typeFeatures.insert(.dictionaryType)
            } else {
                typeFeatures.insert(.arrayType)
            }
        }
        if normalizedSignature.contains("("), normalizedSignature.contains(")"), normalizedSignature.contains(",") {
            typeFeatures.insert(.tupleType)
        }
        if normalizedSignature.contains("?") {
            typeFeatures.insert(.optionalType)
        }
        if normalizedSignature.contains("!") {
            typeFeatures.insert(.implicitlyUnwrappedOptionalType)
        }
        if normalizedSignature.contains("&") {
            typeFeatures.insert(.protocolCompositionType)
        }
        if containsWord("some", in: normalizedSignature) {
            typeFeatures.insert(.opaqueType)
        }
        if containsWord("any", in: normalizedSignature) {
            typeFeatures.insert(.existentialAnyType)
        }
        if normalizedSignature.contains(".Type") || normalizedSignature.contains(".Protocol") {
            typeFeatures.insert(.metatypeType)
        }
        if containsWord("Self", in: normalizedSignature) || containsWord("self", in: normalizedSignature) {
            typeFeatures.insert(.selfType)
        }
        if normalizedSignature.contains("<"), normalizedSignature.contains(">") {
            typeFeatures.insert(.genericType)
        }

        var literalFeatures: Set<SemanticSwiftLiteralFeature> = []
        if normalizedSignature.containsRegexPattern(Self.integerPattern) {
            literalFeatures.insert(.integerLiteral)
        }
        if normalizedSignature.containsRegexPattern(Self.floatingPointPattern) {
            literalFeatures.insert(.floatingPointLiteral)
        }
        if normalizedSignature.contains("\"") {
            literalFeatures.insert(.stringLiteral)
        }
        if normalizedSignature.containsRegexPattern(Self.regexLiteralPattern) {
            literalFeatures.insert(.regexLiteral)
        }
        if normalizedSignature.containsRegexPattern(Self.booleanPattern) {
            literalFeatures.insert(.booleanLiteral)
        }
        if containsWord("nil", in: normalizedSignature) {
            literalFeatures.insert(.nilLiteral)
        }

        let usesEscapedIdentifier = normalizedSignature.containsRegexPattern(#"`[^`]+`"#)
        let usesImplicitParameterName = normalizedSignature.containsRegexPattern(#"\$\d+"#)
        let usesPropertyWrapperProjection = normalizedSignature.containsRegexPattern(#"\$[A-Za-z_]\w*"#)
        let usesOperatorToken = normalizedSignature.unicodeScalars.contains { operatorScalars.contains($0) }

        let annotations = badges
            .compactMap { badge -> String? in
                let trimmed = badge.trimmingCharacters(in: .whitespacesAndNewlines)
                guard trimmed.hasPrefix("@"), trimmed.count > 1 else {
                    return nil
                }
                return String(trimmed.dropFirst())
            }
            .uniquedAndSorted()

        return SemanticSwiftDetails(
            declaration: declaration,
            functionEffects: functionEffects,
            typeFeatures: typeFeatures,
            literalFeatures: literalFeatures,
            usesEscapedIdentifier: usesEscapedIdentifier,
            usesImplicitParameterName: usesImplicitParameterName,
            usesPropertyWrapperProjection: usesPropertyWrapperProjection,
            usesOperatorToken: usesOperatorToken,
            annotations: annotations
        )
    }

    private static let integerPattern = #"(?<![\w.])-?(?:0b[01_]+|0o[0-7_]+|0x[0-9A-Fa-f_]+|\d[\d_]*)(?![\w.])"#
    private static let floatingPointPattern = #"(?<![\w.])-?\d[\d_]*\.\d[\d_]*(?:[eE][+\-]?\d[\d_]*)?"#
    private static let regexLiteralPattern = #"(#*/[^/\n]+/[a-zA-Z]*#*)"# // Best-effort regex literal detector.
    private static let booleanPattern = #"\b(?:true|false)\b"#
    private static let operatorScalars = CharacterSet(charactersIn: #"/=-+!*%<>&|^~?"#)

    private static func declarationKind(from signature: String) -> SemanticSwiftDeclarationKind {
        if containsWord("class", in: signature) { return .class }
        if containsWord("struct", in: signature) { return .struct }
        if containsWord("enum", in: signature) { return .enum }
        if containsWord("protocol", in: signature) { return .protocol }
        if containsWord("actor", in: signature) { return .actor }
        if containsWord("extension", in: signature) { return .extension }
        if containsWord("func", in: signature) { return .function }
        if containsWord("init", in: signature) { return .initializer }
        if containsWord("let", in: signature) { return .property }
        if containsWord("var", in: signature) { return .variable }
        return .unknown
    }

    private static func containsWord(_ word: String, in value: String) -> Bool {
        value.containsRegexPattern(#"(?<!\w)\#(word)\b"#)
    }
}

private extension String {
    func containsRegexPattern(_ pattern: String) -> Bool {
        range(of: pattern, options: .regularExpression) != nil
    }
}

private extension Sequence where Element == String {
    func uniquedAndSorted() -> [String] {
        Array(Set(self)).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
}

private extension CGFloat {
    var radians: CGFloat {
        self * .pi / 180
    }
}

private extension BinaryInteger {
    var radians: CGFloat {
        CGFloat(self) * .pi / 180
    }
}

private extension Array where Element == String {
    mutating func appendIfMissing(_ element: String) {
        guard contains(element) == false else {
            return
        }

        append(element)
    }
}
