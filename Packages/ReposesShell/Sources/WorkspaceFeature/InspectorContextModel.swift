import Foundation
import ReposesRepositoryModel
import ReposesSemanticGraphModel

package struct InspectorContextModel {
    package let workspace: InspectorWorkspaceContext
    package let node: InspectorNodeContext?

    @MainActor
    package init(state: WorkspaceState) {
        let builder = InspectorContextBuilder(lens: state.activeLens)
        self.workspace = builder.makeWorkspaceContext(workspaceTitle: state.workspaceTitle)
        if let selectedNode = state.selectedSemanticNode {
            let semanticGraph: SemanticGraph = state.semanticGraph
            self.node = builder.makeNodeContext(node: selectedNode, graph: semanticGraph)
        } else {
            self.node = nil
        }
    }
}

package struct InspectorWorkspaceContext: Hashable {
    package let title: String
    package let lens: WorkspaceLens
    package let lensTitle: String
    package let prompts: [String]
}

package struct InspectorNodeContext: Hashable {
    package let title: String
    package let kind: SemanticNodeKind
    package let kindTitle: String
    package let relativePath: String
    package let locationLabel: String?
    package let signature: String?
    package let roleBadges: [String]
    package let signalGroups: [InspectorSignalGroup]
    package let sourceGroups: [InspectorSourceGroup]
    package let relationshipGroups: [InspectorRelationshipGroup]
    package let explainability: [InspectorExplainabilityItem]
}

package enum InspectorSemanticCategory: String, CaseIterable, Hashable {
    case state
    case concurrency
    case protocols
    case dependency
    case structure
    case codeShape

    package var title: String {
        switch self {
        case .state:
            return "State"
        case .concurrency:
            return "Concurrency"
        case .protocols:
            return "Protocols"
        case .dependency:
            return "Dependencies"
        case .structure:
            return "Structure"
        case .codeShape:
            return "Code Shape"
        }
    }

    package var relationshipTitle: String {
        switch self {
        case .state:
            return "State Flow"
        case .concurrency:
            return "Async / Concurrency"
        case .protocols:
            return "Protocol Boundaries"
        case .dependency:
            return "Dependencies"
        case .structure, .codeShape:
            return "Structure"
        }
    }
}

package struct InspectorSignalGroup: Identifiable, Hashable {
    package let category: InspectorSemanticCategory
    package let summary: String
    package let tokens: [String]

    package var id: String { category.rawValue }
}

package struct InspectorSourceGroup: Identifiable, Hashable {
    package let title: String
    package let lines: [String]

    package var id: String { title }
}

package struct InspectorRelationshipGroup: Identifiable, Hashable {
    package let category: InspectorSemanticCategory
    package let title: String
    package let items: [InspectorRelationshipItem]

    package var id: String { category.rawValue }
}

package struct InspectorRelationshipItem: Identifiable, Hashable {
    package let connection: SemanticConnection
    package let summary: String
    package let reason: String?
    package let support: [String]

    package var id: String { connection.id }
}

package struct InspectorExplainabilityItem: Identifiable, Hashable {
    package let title: String
    package let message: String
    package let support: [String]
    package let evidence: StructuredEvidence

    package var id: String { evidence.id }
}

package struct InspectorContextBuilder {
    package let lens: WorkspaceLens

    package func makeWorkspaceContext(workspaceTitle: String) -> InspectorWorkspaceContext {
        InspectorWorkspaceContext(
            title: workspaceTitle,
            lens: lens,
            lensTitle: lens.shortTitle,
            prompts: lensPrompts
        )
    }

    package func makeNodeContext(node: SemanticNode, graph: SemanticGraph) -> InspectorNodeContext {
        let connections = graph.connections(for: node.id)
        let roleBadges = prioritizedRoleBadges(for: node)

        return InspectorNodeContext(
            title: node.title,
            kind: node.kind,
            kindTitle: node.kind.title,
            relativePath: node.relativePath,
            locationLabel: node.location?.relativeLabel,
            signature: node.signature,
            roleBadges: roleBadges,
            signalGroups: signalGroups(for: node, connections: connections),
            sourceGroups: sourceGroups(for: node),
            relationshipGroups: relationshipGroups(for: node, connections: connections),
            explainability: explainability(for: node, connections: connections)
        )
    }

    private var lensPrompts: [String] {
        switch lens {
        case .overview:
            return [
                "What role does this symbol play in the repository?",
                "Which adjacent files or types are worth checking next?"
            ]
        case .swiftUI:
            return [
                "Where does state enter or leave this symbol?",
                "Which bindings, wrappers, or view composition paths matter most?"
            ]
        case .protocols:
            return [
                "Which protocol boundaries shape this symbol?",
                "Who implements, extends, or depends on those interfaces?"
            ]
        case .concurrency:
            return [
                "Where does async work begin, cross, or isolate here?",
                "Which adjacent symbols participate in the same concurrency path?"
            ]
        case .dependencies:
            return [
                "Which modules, services, or types does this symbol depend on?",
                "Which boundaries would change if this symbol moved?"
            ]
        }
    }

    private func prioritizedRoleBadges(for node: SemanticNode) -> [String] {
        let preferred = [
            node.kind.title.lowercased(),
            "app",
            "view",
            "store",
            "service",
            "model",
            "swiftui",
            "observable",
            "concurrencyboundary",
            "@mainactor",
            "sendable",
            "actor"
        ]
        let loweredToOriginal = Dictionary(uniqueKeysWithValues: node.badges.map { ($0.lowercased(), $0) })
        var ordered: [String] = []

        for key in preferred {
            if let value = loweredToOriginal[key], ordered.contains(value) == false {
                ordered.append(value)
            }
        }

        for badge in node.badges where ordered.contains(badge) == false {
            ordered.append(badge)
        }

        return Array(ordered.prefix(4))
    }

    private func signalGroups(for node: SemanticNode, connections: [SemanticConnection]) -> [InspectorSignalGroup] {
        let analysis = InspectorSemanticAnalysis(node: node, connections: connections)
        let detailTokens = Set(node.swiftDetailTokens(options: [.declaration, .annotations, .effects, .typeGrammar]))
        var groups: [InspectorSignalGroup] = []

        if analysis.hasStateSemantics {
            let tokens = Array((analysis.tokens(for: .state) + detailTokens.filter { token in
                let lowered = token.lowercased()
                return lowered.contains("state") || lowered.contains("binding") || lowered.contains("observable")
            }).prefixing(4))
            groups.append(.init(
                category: .state,
                summary: "",
                tokens: tokens
            ))
        }

        if analysis.hasConcurrencySemantics {
            let tokens = Array((analysis.tokens(for: .concurrency) + detailTokens.filter { token in
                let lowered = token.lowercased()
                return lowered.contains("async") || lowered.contains("throw") || lowered.contains("sendable")
            }).prefixing(4))
            groups.append(.init(
                category: .concurrency,
                summary: "",
                tokens: tokens
            ))
        }

        if analysis.hasProtocolSemantics {
            groups.append(.init(
                category: .protocols,
                summary: "",
                tokens: analysis.tokens(for: .protocols).prefixing(4)
            ))
        }

        if analysis.hasDependencySemantics {
            groups.append(.init(
                category: .dependency,
                summary: "",
                tokens: analysis.tokens(for: .dependency).prefixing(4)
            ))
        }

        let codeShapeTokens = codeShapeTokens(for: node)
        if codeShapeTokens.isEmpty == false {
            groups.append(.init(
                category: .codeShape,
                summary: "",
                tokens: codeShapeTokens.prefixing(4)
            ))
        }

        return orderedCategories
            .compactMap { category in groups.first(where: { $0.category == category }) }
    }

    private func codeShapeTokens(for node: SemanticNode) -> [String] {
        var tokens = node.swiftDetailTokens(options: [.declaration, .annotations, .effects, .typeGrammar])
        if node.declarations.isEmpty == false {
            tokens.append("\(node.declarations.count) declarations")
        }
        if node.properties.isEmpty == false {
            tokens.append("\(node.properties.count) properties")
        }
        if node.methods.isEmpty == false {
            tokens.append("\(node.methods.count) methods")
        }
        return tokens.uniquedPreservingOrder()
    }

    private func sourceGroups(for node: SemanticNode) -> [InspectorSourceGroup] {
        node.sourceSections.map { InspectorSourceGroup(title: $0.title, lines: $0.lines) }
    }

    private func relationshipGroups(for node: SemanticNode, connections: [SemanticConnection]) -> [InspectorRelationshipGroup] {
        _ = node
        let grouped = Dictionary(grouping: connections) { relationshipCategory(for: $0.edgeKind) }
        let orderedGroups = orderedCategories
            .filter { $0 != .codeShape }
            .compactMap { category -> InspectorRelationshipGroup? in
                guard let members = grouped[category], members.isEmpty == false else {
                    return nil
                }

                let items = members
                    .sorted(by: relationshipPriority)
                    .prefix(4)
                    .map { connection in
                        InspectorRelationshipItem(
                            connection: connection,
                            summary: relationshipSummary(for: connection),
                            reason: cleanedRationale(connection.rationale),
                            support: relationshipSupport(for: connection)
                        )
                    }

                return InspectorRelationshipGroup(
                    category: category,
                    title: category.relationshipTitle,
                    items: Array(items)
                )
            }

        return orderedGroups
    }

    private func explainability(for node: SemanticNode, connections: [SemanticConnection]) -> [InspectorExplainabilityItem] {
        var items: [InspectorExplainabilityItem] = node.evidence.prefix(4).map { evidence in
            InspectorExplainabilityItem(
                title: "Classification",
                message: humanizedEvidenceMessage(evidence.rationale),
                support: [evidence.location.relativeLabel, evidenceConfidenceLabel(evidence)],
                evidence: evidence
            )
        }

        for connection in connections.sorted(by: relationshipPriority) {
            guard let evidence = connection.evidence.first else {
                continue
            }
            items.append(
                InspectorExplainabilityItem(
                    title: connection.edgeKind.title,
                    message: relationshipSummary(for: connection) + " " + humanizedEvidenceMessage(evidence.rationale),
                    support: [connection.nodeTitle, evidence.location.relativeLabel, evidenceConfidenceLabel(evidence)],
                    evidence: evidence
                )
            )
            if items.count >= 6 {
                break
            }
        }

        return items
    }

    private func relationshipCategory(for kind: SemanticEdgeKind) -> InspectorSemanticCategory {
        switch kind {
        case .state, .binding:
            return .state
        case .async:
            return .concurrency
        case .protocolConformance:
            return .protocols
        case .imports, .usesType:
            return .dependency
        case .contains, .declares, .hasMember, .inheritsFrom, .extends, .structural:
            return .structure
        }
    }

    private var orderedCategories: [InspectorSemanticCategory] {
        switch lens {
        case .overview:
            return [.state, .concurrency, .protocols, .dependency, .structure, .codeShape]
        case .swiftUI:
            return [.state, .dependency, .structure, .concurrency, .protocols, .codeShape]
        case .protocols:
            return [.protocols, .dependency, .structure, .state, .concurrency, .codeShape]
        case .concurrency:
            return [.concurrency, .state, .dependency, .protocols, .structure, .codeShape]
        case .dependencies:
            return [.dependency, .state, .protocols, .concurrency, .structure, .codeShape]
        }
    }

    private func relationshipPriority(lhs: SemanticConnection, rhs: SemanticConnection) -> Bool {
        let lhsCategory = relationshipCategory(for: lhs.edgeKind)
        let rhsCategory = relationshipCategory(for: rhs.edgeKind)
        let order = Dictionary(uniqueKeysWithValues: orderedCategories.enumerated().map { ($1, $0) })

        if order[lhsCategory, default: .max] != order[rhsCategory, default: .max] {
            return order[lhsCategory, default: .max] < order[rhsCategory, default: .max]
        }

        if lhs.weight != rhs.weight {
            return lhs.weight > rhs.weight
        }

        return lhs.nodeTitle.localizedStandardCompare(rhs.nodeTitle) == .orderedAscending
    }

    private func relationshipSummary(for connection: SemanticConnection) -> String {
        switch (connection.edgeKind, connection.direction) {
        case (.state, .outgoing):
            return "Pushes or owns state that affects \(connection.nodeTitle)."
        case (.state, .incoming):
            return "\(connection.nodeTitle) supplies state consumed here."
        case (.binding, .outgoing):
            return "Passes a binding or state reference into \(connection.nodeTitle)."
        case (.binding, .incoming):
            return "\(connection.nodeTitle) feeds a binding or projected value into this symbol."
        case (.protocolConformance, .outgoing):
            return "Depends on the protocol boundary defined by \(connection.nodeTitle)."
        case (.protocolConformance, .incoming):
            return "\(connection.nodeTitle) implements or extends this protocol boundary."
        case (.inheritsFrom, .outgoing):
            return "Builds on the inherited behavior exposed by \(connection.nodeTitle)."
        case (.inheritsFrom, .incoming):
            return "\(connection.nodeTitle) derives from this inherited surface."
        case (.extends, .outgoing):
            return "Adds behavior around the existing type \(connection.nodeTitle)."
        case (.extends, .incoming):
            return "\(connection.nodeTitle) extends this symbol with more behavior."
        case (.usesType, .outgoing):
            return "Uses \(connection.nodeTitle) as a concrete dependency."
        case (.usesType, .incoming):
            return "\(connection.nodeTitle) uses this symbol as a concrete dependency."
        case (.imports, .outgoing):
            return "Imports \(connection.nodeTitle) to reach its API surface."
        case (.imports, .incoming):
            return "\(connection.nodeTitle) is imported as part of this symbol's dependency set."
        case (.async, .outgoing):
            return "Hands off async work to \(connection.nodeTitle)."
        case (.async, .incoming):
            return "\(connection.nodeTitle) feeds async work or isolation back into this symbol."
        case (.contains, .outgoing), (.declares, .outgoing), (.hasMember, .outgoing), (.structural, .outgoing):
            return "Contains or groups \(connection.nodeTitle) within the same local structure."
        case (.contains, .incoming), (.declares, .incoming), (.hasMember, .incoming), (.structural, .incoming):
            return "Sits inside the broader structure anchored by \(connection.nodeTitle)."
        }
    }

    private func relationshipSupport(for connection: SemanticConnection) -> [String] {
        var tokens = [connection.edgeKind.title, directionTitle(for: connection.direction), strengthTitle(for: connection.weight)]
        if let evidence = connection.evidence.first {
            tokens.append(evidence.location.relativeLabel)
        }
        return tokens
    }

    private func directionTitle(for direction: SemanticConnectionDirection) -> String {
        switch direction {
        case .incoming:
            return "Inbound"
        case .outgoing:
            return "Outbound"
        }
    }

    private func strengthTitle(for weight: Double) -> String {
        switch weight {
        case 0.85...:
            return "Strong"
        case 0.65...:
            return "Medium"
        default:
            return "Light"
        }
    }

    private func cleanedRationale(_ rationale: String) -> String? {
        let trimmed = rationale.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else {
            return nil
        }

        switch trimmed {
        case "Included because this code is closely related in the current view.",
             "Included as part of the surrounding file or type structure.":
            return nil
        default:
            return humanizedEvidenceMessage(trimmed)
        }
    }

    private func humanizedEvidenceMessage(_ rationale: String) -> String {
        rationale
            .replacingOccurrences(of: "swift-syntax", with: "Swift syntax")
            .replacingOccurrences(of: "SDK", with: "SDK")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private struct InspectorSemanticAnalysis {
    package let node: SemanticNode
    package let connections: [SemanticConnection]

    private var badges: Set<String> {
        Set(node.badges.map { $0.lowercased() })
    }

    private var signature: String {
        node.signature?.lowercased() ?? ""
    }

    package var hasStateSemantics: Bool {
        connections.contains { $0.edgeKind == .state || $0.edgeKind == .binding } ||
            badges.contains("swiftui") ||
            signature.contains("@state") ||
            signature.contains("binding") ||
            signature.contains("@environment") ||
            signature.contains("@observable")
    }

    package var hasConcurrencySemantics: Bool {
        node.kind == .actor ||
            connections.contains { $0.edgeKind == .async } ||
            badges.contains("concurrencyboundary") ||
            badges.contains("@mainactor") ||
            signature.contains("async") ||
            signature.contains("sendable") ||
            signature.contains("task")
    }

    package var hasProtocolSemantics: Bool {
        node.kind == .protocolKind ||
            connections.contains { $0.edgeKind == .protocolConformance } ||
            signature.contains("protocol") ||
            signature.contains("associatedtype")
    }

    package var hasDependencySemantics: Bool {
        node.kind == .service ||
            connections.contains { $0.edgeKind == .usesType || $0.edgeKind == .imports }
    }

    package func tokens(for category: InspectorSemanticCategory) -> [String] {
        let matchingConnections = connections.filter {
            switch category {
            case .state:
                return $0.edgeKind == .state || $0.edgeKind == .binding
            case .concurrency:
                return $0.edgeKind == .async
            case .protocols:
                return $0.edgeKind == .protocolConformance
            case .dependency:
                return $0.edgeKind == .usesType || $0.edgeKind == .imports
            case .structure:
                return $0.edgeKind == .contains || $0.edgeKind == .declares || $0.edgeKind == .hasMember || $0.edgeKind == .inheritsFrom || $0.edgeKind == .extends || $0.edgeKind == .structural
            case .codeShape:
                return false
            }
        }

        let tokens = matchingConnections.map { "\($0.edgeKind.title) → \($0.nodeTitle)" }
        return tokens.uniquedPreservingOrder()
    }
}

private func evidenceConfidenceLabel(_ evidence: StructuredEvidence) -> String {
    let percentage = Int((evidence.confidence * 100).rounded())
    let certainty = evidence.confidence >= 0.9 ? "Certain" : "Likely"
    return "\(certainty) · \(percentage)%"
}

private extension Array {
    func prefixing(_ maxCount: Int) -> [Element] {
        Array(prefix(maxCount))
    }
}

private extension Array where Element: Hashable {
    func uniquedPreservingOrder() -> [Element] {
        var seen: Set<Element> = []
        var ordered: [Element] = []
        ordered.reserveCapacity(count)

        for element in self where seen.insert(element).inserted {
            ordered.append(element)
        }

        return ordered
    }
}
