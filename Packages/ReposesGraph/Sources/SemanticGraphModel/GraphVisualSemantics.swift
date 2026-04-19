import CoreGraphics

public enum GraphCardAccentKind: String, Hashable, Sendable {
    case classDecl
    case structDecl
    case enumDecl
    case protocolDecl
    case actorDecl
    case extensionDecl
    case functionDecl
    case initializerDecl
    case propertyDecl
    case variableDecl
}

public struct GraphCardAccent: Hashable, Sendable {
    public let label: String
    public let kind: GraphCardAccentKind

    public init(label: String, kind: GraphCardAccentKind) {
        self.label = label
        self.kind = kind
    }
}

public struct GraphEdgeGlowStyle: Hashable, Sendable {
    public let opacity: Double
    public let blurRadius: CGFloat
    public let lineWidthExtra: CGFloat

    public init(opacity: Double, blurRadius: CGFloat, lineWidthExtra: CGFloat) {
        self.opacity = opacity
        self.blurRadius = blurRadius
        self.lineWidthExtra = lineWidthExtra
    }
}

public func graphCardAccent(for node: SemanticNode) -> GraphCardAccent? {
    switch node.swiftDetails.declaration {
    case .class:
        return GraphCardAccent(label: "class", kind: .classDecl)
    case .struct:
        return GraphCardAccent(label: "struct", kind: .structDecl)
    case .enum:
        return GraphCardAccent(label: "enum", kind: .enumDecl)
    case .protocol:
        return GraphCardAccent(label: "protocol", kind: .protocolDecl)
    case .actor:
        return GraphCardAccent(label: "actor", kind: .actorDecl)
    case .extension:
        return GraphCardAccent(label: "extension", kind: .extensionDecl)
    case .function:
        return GraphCardAccent(label: "func", kind: .functionDecl)
    case .initializer:
        return GraphCardAccent(label: "init", kind: .initializerDecl)
    case .property:
        return GraphCardAccent(label: "property", kind: .propertyDecl)
    case .variable:
        return GraphCardAccent(label: "variable", kind: .variableDecl)
    case .unknown:
        return nil
    }
}

public func graphCardDetailTokens(
    for node: SemanticNode,
    emphasis: GraphEmphasis,
    density: GraphMetadataDensity
) -> [String] {
    guard emphasis == .focus else {
        return []
    }

    let options: SemanticSwiftDetailOptions = density == .full
        ? [.effects, .typeGrammar, .literalGrammar]
        : [.effects, .typeGrammar]
    let limit = density == .full ? 2 : 1
    return node.cardDetailTokens(options: options, limit: limit)
}

public func graphCardBadgeTokens(for node: SemanticNode, emphasis: GraphEmphasis) -> [String] {
    let limit: Int

    switch emphasis {
    case .focus:
        limit = 3
    case .related:
        limit = 2
    case .context:
        limit = 0
    }

    guard limit > 0 else {
        return []
    }

    return Array(node.badges.prefix(limit))
}

public func graphCardPropertyTokens(for node: SemanticNode, emphasis: GraphEmphasis) -> [String] {
    guard emphasis == .focus else {
        return []
    }

    return Array(node.properties.prefix(2))
}

public func graphCardDeclarationTokens(for node: SemanticNode, emphasis: GraphEmphasis) -> [String] {
    guard emphasis == .focus else {
        return []
    }

    return Array(node.declarations.prefix(4))
}

public func graphCardDeclarationTitle(for node: SemanticNode) -> String? {
    node.declarationSectionTitle
}

public func graphCardMethodTokens(for node: SemanticNode, emphasis: GraphEmphasis) -> [String] {
    guard emphasis == .focus else {
        return []
    }

    return Array(node.methods.prefix(2))
}

public func graphEdgeWidthMultiplier(for kind: SemanticEdgeKind) -> CGFloat {
    switch kind {
    case .async:
        return 1.3
    case .state, .binding:
        return 1.18
    case .protocolConformance, .inheritsFrom, .extends:
        return 1.1
    case .imports, .usesType:
        return 1.04
    case .contains, .declares, .hasMember, .structural:
        return 1.0
    }
}

public func graphEdgeOpacityMultiplier(for kind: SemanticEdgeKind, emphasis: GraphEmphasis) -> Double {
    switch (kind, emphasis) {
    case (.async, .focus):
        return 1.18
    case (.async, _):
        return 1.32
    case (.state, _), (.binding, _):
        return 1.22
    case (.protocolConformance, _), (.inheritsFrom, _), (.extends, _):
        return 1.14
    case (.imports, _), (.usesType, _):
        return 1.06
    case (.contains, _), (.declares, _), (.hasMember, _), (.structural, _):
        return 1.0
    }
}

public func graphEdgeGlowStyle(for kind: SemanticEdgeKind, emphasis: GraphEmphasis) -> GraphEdgeGlowStyle? {
    switch (kind, emphasis) {
    case (.async, .focus):
        return GraphEdgeGlowStyle(opacity: 0.46, blurRadius: 8, lineWidthExtra: 3.2)
    case (.async, .related):
        return GraphEdgeGlowStyle(opacity: 0.18, blurRadius: 4, lineWidthExtra: 2)
    case (.state, .focus), (.binding, .focus):
        return GraphEdgeGlowStyle(opacity: 0.26, blurRadius: 6, lineWidthExtra: 2.4)
    case (.state, .related), (.binding, .related):
        return GraphEdgeGlowStyle(opacity: 0.12, blurRadius: 3, lineWidthExtra: 1.4)
    case (.protocolConformance, .focus), (.inheritsFrom, .focus), (.extends, .focus):
        return GraphEdgeGlowStyle(opacity: 0.2, blurRadius: 5, lineWidthExtra: 1.8)
    case (.protocolConformance, .related), (.inheritsFrom, .related), (.extends, .related):
        return GraphEdgeGlowStyle(opacity: 0.1, blurRadius: 2, lineWidthExtra: 1.1)
    default:
        return nil
    }
}

public func graphEdgeDashPattern(for kind: SemanticEdgeKind) -> [CGFloat] {
    switch kind {
    case .contains, .declares, .hasMember, .structural:
        return []
    case .imports:
        return [5, 4]
    case .usesType:
        return [8, 4]
    case .state:
        return [10, 5]
    case .binding:
        return [3, 3]
    case .protocolConformance:
        return [2, 4]
    case .inheritsFrom:
        return [12, 4]
    case .extends:
        return [9, 3, 2, 3]
    case .async:
        return [14, 6]
    }
}

public func graphEdgeLabelText(
    for edge: SemanticEdge,
    emphasis: GraphEmphasis,
    density: GraphMetadataDensity
) -> String? {
    switch emphasis {
    case .focus:
        break
    case .related:
        guard density == .full else {
            return nil
        }
    case .context:
        return nil
    }

    let minimumWeight: Double
    switch emphasis {
    case .focus:
        minimumWeight = density == .full ? 0.52 : 0.68
    case .related:
        minimumWeight = 0.5
    case .context:
        minimumWeight = 1
    }
    guard edge.weight >= minimumWeight else {
        return nil
    }

    if let label = edge.label, label.isEmpty == false {
        return label
    }

    switch edge.kind {
    case .contains, .declares, .hasMember, .structural:
        return nil
    case .imports, .usesType, .state, .binding, .protocolConformance, .inheritsFrom, .extends, .async:
        return edge.kind.title
    }
}
