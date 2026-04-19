import Foundation
import ReposesRepositoryModel
import ReposesSemanticGraphModel

enum VisualGraphMode: String, CaseIterable, Hashable {
    case containment
    case dependency
    case abstraction
    case runtime
}

enum CuratedNodeKind: String, Hashable {
    case packageRoot
    case topGroup
    case module
    case folder
    case file
    case type
    case protocolType
    case store
    case actor
    case test
    case resource
    case utility
}

enum CuratedEdgeKind: String, Hashable {
    case contains
    case declares
    case hasMember
    case defines
    case dependsOn
    case conformsTo
    case references
    case calls
    case tests
    case ownsResource
}

struct CuratedGraphConfig: Hashable {
    var mode: VisualGraphMode = .containment
    var maxVisibleChildrenBeforeGrouping: Int = 9
    var maxSecondaryEdgesPerNode: Int = 3
    var maxSecondaryEdgesToSharedTarget: Int = 2
    var maxTotalCrossLinks: Int = 120
    var hubWarningThreshold: Int = 20
}

enum CuratedGraphWarning: Hashable {
    case duplicateCanonicalIdentities(count: Int)
    case nodeHasTooManyVisibleChildren(nodeID: String, count: Int)
    case hubNode(nodeID: String, degree: Int)
    case multipleParentCandidates(nodeID: String, count: Int)
    case highCrossLinkRatio(Double)
    case skipLevelEdgeSuppressed(sourceID: String, targetID: String)
    case crossLinksSuppressed(count: Int)
}

struct CuratedGraphDiagnostics: Hashable {
    var warnings: [CuratedGraphWarning] = []
}

struct CuratedGraphResult {
    let nodes: [SemanticNode]
    let edges: [SemanticEdge]
    let defaultFocusID: String?
    let diagnostics: CuratedGraphDiagnostics
}

struct CuratedGraphPipeline {
    let index: RepositoryIndex
    let config: CuratedGraphConfig

    init(index: RepositoryIndex, config: CuratedGraphConfig = CuratedGraphConfig()) {
        self.index = index
        self.config = config
    }

    func build(
        entities: [CodeEntity],
        relations: [CodeRelation],
        searchQuery: String
    ) -> CuratedGraphResult {
        var diagnostics = CuratedGraphDiagnostics()

        let normalized = normalizeNodes(entities)
        let deduped = deduplicate(normalized, diagnostics: &diagnostics)

        let withTopGroups = injectTopLevelGroups(
            nodesByCanonicalID: deduped.nodesByCanonicalID,
            repositoryCanonicalID: deduped.repositoryCanonicalID
        )

        let classifiedEdges = classifyEdges(
            relations: effectiveRelations(from: relations),
            aliasToCanonical: deduped.aliasByRawID
        )

        let parentSelection = chooseCanonicalParents(
            nodesByCanonicalID: withTopGroups.nodesByCanonicalID,
            classifiedEdges: classifiedEdges,
            aliasByRawID: deduped.aliasByRawID,
            forcedParents: withTopGroups.forcedParents,
            repositoryCanonicalID: withTopGroups.repositoryCanonicalID,
            diagnostics: &diagnostics
        )

        let grouped = groupLargeSiblingSets(
            nodesByCanonicalID: withTopGroups.nodesByCanonicalID,
            canonicalParentByNodeID: parentSelection.canonicalParentByNodeID,
            repositoryCanonicalID: withTopGroups.repositoryCanonicalID,
            diagnostics: &diagnostics
        )
        let collapsed = collapseRedundantTopLevelFolders(
            nodesByCanonicalID: grouped.nodesByCanonicalID,
            canonicalParentByNodeID: grouped.canonicalParentByNodeID,
            repositoryCanonicalID: grouped.repositoryCanonicalID
        )

        let visibleNodeIDs = applySearchFilter(
            searchQuery: searchQuery,
            nodesByCanonicalID: collapsed.nodesByCanonicalID,
            canonicalParents: collapsed.canonicalParentByNodeID,
            classifiedEdges: classifiedEdges
        )

        let nodes = buildSemanticNodes(
            canonicalNodeIDs: visibleNodeIDs,
            nodesByCanonicalID: collapsed.nodesByCanonicalID
        )

        let edges = buildSemanticEdges(
            canonicalNodeIDs: visibleNodeIDs,
            canonicalParentByNodeID: collapsed.canonicalParentByNodeID,
            nodesByCanonicalID: collapsed.nodesByCanonicalID,
            classifiedEdges: classifiedEdges,
            diagnostics: &diagnostics
        )

        return CuratedGraphResult(
            nodes: nodes.sorted(by: nodeOrdering),
            edges: edges,
            defaultFocusID: resolveDefaultFocusID(nodes: nodes),
            diagnostics: diagnostics
        )
    }
}

private struct NormalizedNode {
    let canonicalID: String
    let rawID: String
    let label: String
    let kind: CuratedNodeKind
    let namespacePath: String
    let parentCandidateID: String?
    let tags: Set<String>
    let importance: Double
    let layer: Int
    let entity: CodeEntity?
}

private struct DedupedNodes {
    let nodesByCanonicalID: [String: NormalizedNode]
    let aliasByRawID: [String: String]
    let repositoryCanonicalID: String?
}

private struct TopLevelGrouping {
    let nodesByCanonicalID: [String: NormalizedNode]
    let forcedParents: [String: String]
    let repositoryCanonicalID: String?
}

private struct ClassifiedEdge {
    let sourceID: String
    let targetID: String
    let kind: CuratedEdgeKind
    let semanticKind: SemanticEdgeKind
    let weight: Double
}

private struct ParentSelection {
    let canonicalParentByNodeID: [String: String]
}

private struct ParentSelectionWithNodes {
    let nodesByCanonicalID: [String: NormalizedNode]
    let canonicalParentByNodeID: [String: String]
    let repositoryCanonicalID: String?
}

private extension CuratedGraphPipeline {
    func normalizeNodes(_ entities: [CodeEntity]) -> [NormalizedNode] {
        entities.map { entity in
            let kind = CuratedGraphPolicy.curatedKind(for: entity)
            let canonicalID = canonicalIdentity(for: entity, kind: kind)
            return NormalizedNode(
                canonicalID: canonicalID,
                rawID: entity.id,
                label: entity.displayName,
                kind: kind,
                namespacePath: entity.relativePath,
                parentCandidateID: entity.parentID,
                tags: CuratedGraphPolicy.tags(for: entity),
                importance: CuratedGraphPolicy.importance(for: entity, kind: kind),
                layer: CuratedGraphPolicy.layer(for: kind, relativePath: entity.relativePath),
                entity: entity
            )
        }
    }

    func deduplicate(_ nodes: [NormalizedNode], diagnostics: inout CuratedGraphDiagnostics) -> DedupedNodes {
        let grouped = Dictionary(grouping: nodes, by: \.canonicalID)
        var duplicatesMerged = 0
        var nodesByCanonicalID: [String: NormalizedNode] = [:]
        var aliasByRawID: [String: String] = [:]

        for canonicalID in grouped.keys.sorted() {
            guard let candidates = grouped[canonicalID] else { continue }
            if candidates.count > 1 {
                duplicatesMerged += candidates.count - 1
            }

            let winner = candidates.sorted { lhs, rhs in
                if lhs.importance != rhs.importance {
                    return lhs.importance > rhs.importance
                }
                if lhs.layer != rhs.layer {
                    return lhs.layer < rhs.layer
                }
                return lhs.rawID.localizedStandardCompare(rhs.rawID) == .orderedAscending
            }.first!

            nodesByCanonicalID[canonicalID] = winner
            for candidate in candidates {
                aliasByRawID[candidate.rawID] = canonicalID
            }
        }

        if duplicatesMerged > 0 {
            diagnostics.warnings.append(.duplicateCanonicalIdentities(count: duplicatesMerged))
        }

        let repositoryCanonicalID = nodesByCanonicalID.values.first(where: { $0.kind == .packageRoot })?.canonicalID
        return DedupedNodes(
            nodesByCanonicalID: nodesByCanonicalID,
            aliasByRawID: aliasByRawID,
            repositoryCanonicalID: repositoryCanonicalID
        )
    }

    func injectTopLevelGroups(
        nodesByCanonicalID: [String: NormalizedNode],
        repositoryCanonicalID: String?
    ) -> TopLevelGrouping {
        var nodes = nodesByCanonicalID
        var forcedParents: [String: String] = [:]

        guard let repositoryCanonicalID,
              let repositoryNode = nodes[repositoryCanonicalID]
        else {
            return TopLevelGrouping(
                nodesByCanonicalID: nodes,
                forcedParents: forcedParents,
                repositoryCanonicalID: repositoryCanonicalID
            )
        }

        let topGroups: [String: (title: String, tag: String)] = [
            "group:top:sources": ("Sources", "sources"),
            "group:top:tests": ("Tests", "tests"),
            "group:top:resources": ("Resources", "resources")
        ]
        let neededGroupIDs: Set<String> = Set(nodes.values.compactMap { node in
            guard node.kind != .packageRoot && node.kind != .topGroup else {
                return nil
            }
            return topGroupID(for: node)
        })

        for groupID in neededGroupIDs.sorted() {
            guard let group = topGroups[groupID] else {
                continue
            }
            if nodes[groupID] == nil {
                nodes[groupID] = NormalizedNode(
                    canonicalID: groupID,
                    rawID: groupID,
                    label: group.title,
                    kind: .topGroup,
                    namespacePath: group.title,
                    parentCandidateID: repositoryCanonicalID,
                    tags: ["synthetic-group", group.tag],
                    importance: 95,
                    layer: 1,
                    entity: nil
                )
            }
            forcedParents[groupID] = repositoryCanonicalID
        }

        for (nodeID, node) in nodes {
            guard nodeID != repositoryCanonicalID else { continue }
            guard node.kind == .folder || node.kind == .file else { continue }
            let components = pathComponents(for: node.namespacePath)
            guard components.count <= 1 else { continue }

            let groupID = topGroupID(for: node)
            if let groupID, neededGroupIDs.contains(groupID) {
                forcedParents[nodeID] = groupID
            }
        }

        _ = repositoryNode
        return TopLevelGrouping(
            nodesByCanonicalID: nodes,
            forcedParents: forcedParents,
            repositoryCanonicalID: repositoryCanonicalID
        )
    }

    func classifyEdges(relations: [CodeRelation], aliasToCanonical: [String: String]) -> [ClassifiedEdge] {
        var bestByID: [String: ClassifiedEdge] = [:]

        for relation in relations {
            guard
                let sourceCanonicalID = aliasToCanonical[relation.sourceID],
                let targetCanonicalID = aliasToCanonical[relation.targetID],
                sourceCanonicalID != targetCanonicalID
            else {
                continue
            }

            let classified = ClassifiedEdge(
                sourceID: sourceCanonicalID,
                targetID: targetCanonicalID,
                kind: CuratedGraphPolicy.curatedEdgeKind(for: relation.kind),
                semanticKind: CuratedGraphPolicy.semanticEdgeKind(for: relation.kind),
                weight: relation.confidence
            )
            let edgeID = "\(classified.sourceID)->\(classified.targetID):\(classified.semanticKind.rawValue)"
            if let existing = bestByID[edgeID] {
                if classified.weight > existing.weight {
                    bestByID[edgeID] = classified
                }
            } else {
                bestByID[edgeID] = classified
            }
        }

        return bestByID.values.sorted { lhs, rhs in
            if lhs.sourceID != rhs.sourceID {
                return lhs.sourceID.localizedStandardCompare(rhs.sourceID) == .orderedAscending
            }
            if lhs.targetID != rhs.targetID {
                return lhs.targetID.localizedStandardCompare(rhs.targetID) == .orderedAscending
            }
            return lhs.kind.rawValue.localizedStandardCompare(rhs.kind.rawValue) == .orderedAscending
        }
    }

    func chooseCanonicalParents(
        nodesByCanonicalID: [String: NormalizedNode],
        classifiedEdges: [ClassifiedEdge],
        aliasByRawID: [String: String],
        forcedParents: [String: String],
        repositoryCanonicalID: String?,
        diagnostics: inout CuratedGraphDiagnostics
    ) -> ParentSelection {
        var parents: [String: String] = [:]
        let nodes = nodesByCanonicalID.values.sorted { lhs, rhs in
            if lhs.layer != rhs.layer {
                return lhs.layer < rhs.layer
            }
            return lhs.canonicalID.localizedStandardCompare(rhs.canonicalID) == .orderedAscending
        }

        let hierarchyEdges = classifiedEdges.filter { CuratedGraphPolicy.canDriveHierarchy(edgeKind: $0.kind, mode: config.mode) }
        let edgesByTarget = Dictionary(grouping: hierarchyEdges, by: \.targetID)

        for node in nodes {
            guard node.kind != .packageRoot else { continue }

            if let forcedParent = forcedParents[node.canonicalID], nodesByCanonicalID[forcedParent] != nil {
                parents[node.canonicalID] = forcedParent
                continue
            }

            var candidates: [String] = []

            if let inboundEdges = edgesByTarget[node.canonicalID] {
                for edge in inboundEdges where nodesByCanonicalID[edge.sourceID] != nil {
                    candidates.append(edge.sourceID)
                }
            }

            if let rawParentID = node.parentCandidateID,
               let canonicalParent = aliasByRawID[rawParentID],
               canonicalParent != node.canonicalID,
               nodesByCanonicalID[canonicalParent] != nil {
                candidates.append(canonicalParent)
            }

            candidates.append(contentsOf: semanticFallbackParents(for: node, nodesByCanonicalID: nodesByCanonicalID))

            let uniqueCandidates = Array(Set(candidates)).sorted { lhs, rhs in
                let lhsScore = parentScore(
                    parentID: lhs,
                    childID: node.canonicalID,
                    nodesByCanonicalID: nodesByCanonicalID,
                    classifiedEdges: edgesByTarget[node.canonicalID] ?? []
                )
                let rhsScore = parentScore(
                    parentID: rhs,
                    childID: node.canonicalID,
                    nodesByCanonicalID: nodesByCanonicalID,
                    classifiedEdges: edgesByTarget[node.canonicalID] ?? []
                )
                if lhsScore != rhsScore {
                    return lhsScore > rhsScore
                }
                return lhs.localizedStandardCompare(rhs) == .orderedAscending
            }
            .filter { candidateID in
                guard let candidateNode = nodesByCanonicalID[candidateID] else { return false }
                return isAllowedHierarchyParent(candidateNode.kind, forChild: node.kind)
            }

            if uniqueCandidates.count > 1 {
                diagnostics.warnings.append(.multipleParentCandidates(nodeID: node.canonicalID, count: uniqueCandidates.count))
            }

            if let selected = uniqueCandidates.first(where: { candidate in
                candidate != node.canonicalID && formsCycle(parentID: candidate, childID: node.canonicalID, currentParents: parents) == false
            }) {
                parents[node.canonicalID] = selected
                continue
            }

            if let repositoryCanonicalID,
               repositoryCanonicalID != node.canonicalID,
               formsCycle(parentID: repositoryCanonicalID, childID: node.canonicalID, currentParents: parents) == false {
                parents[node.canonicalID] = repositoryCanonicalID
            }
        }

        return ParentSelection(canonicalParentByNodeID: parents)
    }

    func groupLargeSiblingSets(
        nodesByCanonicalID: [String: NormalizedNode],
        canonicalParentByNodeID: [String: String],
        repositoryCanonicalID: String?,
        diagnostics: inout CuratedGraphDiagnostics
    ) -> ParentSelectionWithNodes {
        var nodes = nodesByCanonicalID
        var parents = canonicalParentByNodeID

        let childrenByParent = Dictionary(grouping: parents.keys, by: { parents[$0] ?? "" })

        for parentID in childrenByParent.keys.sorted() {
            let children = childrenByParent[parentID, default: []]
            guard children.count > config.maxVisibleChildrenBeforeGrouping else { continue }

            diagnostics.warnings.append(.nodeHasTooManyVisibleChildren(nodeID: parentID, count: children.count))

            let groupedByKind = Dictionary(grouping: children) { childID in
                nodes[childID]?.kind ?? .type
            }

            for kind in groupedByKind.keys.sorted(by: { $0.rawValue < $1.rawValue }) {
                let kindChildren = groupedByKind[kind, default: []].sorted()
                guard kind != .file, kind != .folder, kind != .type else { continue }
                guard kindChildren.count >= 4 else { continue }

                let groupID = "group:kind:\(parentID):\(kind.rawValue)"
                if nodes[groupID] == nil {
                    nodes[groupID] = NormalizedNode(
                        canonicalID: groupID,
                        rawID: groupID,
                        label: groupLabel(for: kind),
                        kind: .topGroup,
                        namespacePath: nodes[parentID]?.namespacePath ?? "",
                        parentCandidateID: parentID,
                        tags: ["synthetic-group", "kind:\(kind.rawValue)"],
                        importance: 0.2,
                        layer: min((nodes[parentID]?.layer ?? 1) + 1, 5),
                        entity: nil
                    )
                }

                parents[groupID] = parentID
                for childID in kindChildren {
                    parents[childID] = groupID
                }
            }
        }

        return ParentSelectionWithNodes(
            nodesByCanonicalID: nodes,
            canonicalParentByNodeID: parents,
            repositoryCanonicalID: repositoryCanonicalID
        )
    }

    func collapseRedundantTopLevelFolders(
        nodesByCanonicalID: [String: NormalizedNode],
        canonicalParentByNodeID: [String: String],
        repositoryCanonicalID: String?
    ) -> ParentSelectionWithNodes {
        var nodes = nodesByCanonicalID
        var parents = canonicalParentByNodeID

        let redundantFolderIDs = nodes.values.compactMap { node -> String? in
            guard node.kind == .folder else {
                return nil
            }

            let components = pathComponents(for: node.namespacePath)
            guard components.count == 1 else {
                return nil
            }

            guard let groupID = topGroupID(for: node),
                  let parentID = parents[node.canonicalID],
                  parentID == groupID,
                  nodes[groupID] != nil
            else {
                return nil
            }

            return node.canonicalID
        }

        for folderID in redundantFolderIDs {
            guard let groupID = parents[folderID] else {
                continue
            }

            for (childID, parentID) in parents where parentID == folderID {
                parents[childID] = groupID
            }

            parents.removeValue(forKey: folderID)
            nodes.removeValue(forKey: folderID)
        }

        return ParentSelectionWithNodes(
            nodesByCanonicalID: nodes,
            canonicalParentByNodeID: parents,
            repositoryCanonicalID: repositoryCanonicalID
        )
    }

    func applySearchFilter(
        searchQuery: String,
        nodesByCanonicalID: [String: NormalizedNode],
        canonicalParents: [String: String],
        classifiedEdges: [ClassifiedEdge]
    ) -> Set<String> {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else {
            return Set(nodesByCanonicalID.keys)
        }

        let lowered = trimmed.localizedLowercase
        let matches = nodesByCanonicalID.values.filter { node in
            var searchParts = [
                node.label,
                node.tags.sorted().joined(separator: " "),
                node.entity?.signature ?? ""
            ]
            if node.kind == .packageRoot || node.kind == .topGroup || node.kind == .folder || node.kind == .file {
                searchParts.append(node.namespacePath)
            }
            let searchable = searchParts
            .joined(separator: " ")
            .localizedLowercase
            return searchable.contains(lowered)
        }

        let matchedNodeIDs = Set(matches.map(\.canonicalID))
        var visible: Set<String> = matchedNodeIDs

        // Preserve context by keeping ancestors and one-hop overlays.
        for nodeID in Array(visible) {
            var cursor = nodeID
            while let parent = canonicalParents[cursor], visible.contains(parent) == false {
                visible.insert(parent)
                cursor = parent
            }
        }

        let adjacency = Dictionary(grouping: classifiedEdges.flatMap { [($0.sourceID, $0.targetID), ($0.targetID, $0.sourceID)] }, by: { $0.0 })
            .mapValues { pairs in pairs.map { $0.1 } }

        for nodeID in matchedNodeIDs {
            guard let node = nodesByCanonicalID[nodeID] else { continue }
            if node.kind == .packageRoot || node.kind == .topGroup || node.kind == .folder || node.kind == .file {
                continue
            }
            for neighbor in adjacency[nodeID, default: []] where nodesByCanonicalID[neighbor] != nil {
                visible.insert(neighbor)
            }
        }

        return visible
    }

    func buildSemanticNodes(
        canonicalNodeIDs: Set<String>,
        nodesByCanonicalID: [String: NormalizedNode]
    ) -> [SemanticNode] {
        canonicalNodeIDs.compactMap { nodeID in
            guard let node = nodesByCanonicalID[nodeID] else { return nil }

            if let entity = node.entity {
                let declarations = declarationSummary(for: entity)
                let properties = effectivePropertyEntities(for: entity).map { child in
                    let trimmedSignature = child.signature?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    if trimmedSignature.hasPrefix("@") || trimmedSignature.hasPrefix("let ") || trimmedSignature.hasPrefix("var ") {
                        if child.roles.contains(.staticProperty) && trimmedSignature.contains(" static ") == false && trimmedSignature.hasPrefix("static ") == false {
                            return "static \(trimmedSignature)"
                        }
                        return trimmedSignature
                    }

                    let annotationPrefix = child.annotations.map { "@\($0)" }.joined(separator: " ")
                    let staticPrefix = child.roles.contains(.staticProperty) ? "static " : ""
                    let typeSuffix = trimmedSignature.isEmpty ? "" : ": \(trimmedSignature)"
                    let base = "\(staticPrefix)var \(child.displayName)\(typeSuffix)"
                    return annotationPrefix.isEmpty ? base : "\(annotationPrefix) \(base)"
                }
                let methods = effectiveCallableEntities(for: entity)
                    .map { child in
                        let trimmedSignature = child.signature?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                        return trimmedSignature.isEmpty ? child.displayName : trimmedSignature
                    }

                return SemanticNode(
                    id: node.canonicalID,
                    title: node.label,
                    kind: semanticNodeKind(from: node.kind, entity: entity),
                    relativePath: entity.relativePath,
                    fileURL: entity.fileURL,
                    location: entity.location,
                    signature: entity.signature,
                    badges: Array(curatedNodeBadges(for: entity, kind: semanticNodeKind(from: node.kind, entity: entity)).prefix(4)),
                    declarations: declarations.lines,
                    declarationSectionTitle: declarations.title,
                    properties: properties,
                    methods: methods,
                    evidence: entity.evidence
                )
            }

            let syntheticURL = index.manifest.rootURL.appending(path: ".graph/\(node.canonicalID)")
            return SemanticNode(
                id: node.canonicalID,
                title: node.label,
                kind: .module,
                relativePath: semanticRelativePath(for: node),
                fileURL: syntheticURL,
                location: SemanticSourceLocation(fileURL: syntheticURL, line: 1, column: 1),
                signature: nil,
                badges: ["group"],
                declarations: [],
                declarationSectionTitle: nil,
                properties: [],
                methods: [],
                evidence: []
            )
        }
    }

    private func declarationSummary(for entity: CodeEntity) -> (title: String?, lines: [String]) {
        let declarationKinds: Set<CodeEntityKind> = [
            .enumCase,
            .precedenceGroupDecl,
            .operatorDecl,
            .structDecl,
            .classDecl,
            .enumDecl,
            .protocolDecl,
            .actorDecl,
            .extensionDecl,
            .typealiasDecl,
            .associatedTypeDecl,
            .subscriptDecl
        ]
        let children = index.effectiveChildEntities(of: entity.id, kinds: declarationKinds)
            .filter(isDeclarationSummaryChild)
        guard children.isEmpty == false else {
            return (nil, [])
        }

        let lines = children.map(declarationSummaryLine(for:))
        if children.allSatisfy({ $0.kind == .enumCase }) {
            return ("Enum Cases", lines)
        }

        return (entity.kind == .file ? "Declarations" : "Members", lines)
    }

    private func isDeclarationSummaryChild(_ child: CodeEntity) -> Bool {
        child.kind == .enumCase ||
            child.kind == .precedenceGroupDecl ||
            child.kind == .operatorDecl ||
            child.kind.isTypeLike ||
            child.kind == .extensionDecl ||
            child.kind == .typealiasDecl ||
            child.kind == .associatedTypeDecl ||
            child.kind == .subscriptDecl
    }

    private func declarationSummaryLine(for child: CodeEntity) -> String {
        let trimmedSignature = child.signature?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if trimmedSignature.isEmpty == false {
            return trimmedSignature
        }

        switch child.kind {
        case .enumCase:
            return "case \(child.displayName)"
        case .extensionDecl:
            return "extension \(child.displayName)"
        case .typealiasDecl:
            return "typealias \(child.displayName)"
        case .associatedTypeDecl:
            return "associatedtype \(child.displayName)"
        case .subscriptDecl:
            return "subscript \(child.displayName)"
        case .precedenceGroupDecl, .operatorDecl:
            return child.displayName
        default:
            return child.displayName
        }
    }

    func semanticRelativePath(for node: NormalizedNode) -> String {
        if node.canonicalID.hasPrefix("group:top:") {
            return node.namespacePath
        }

        return ".graph/\(node.label)"
    }

    private func curatedNodeBadges(for entity: CodeEntity, kind: SemanticNodeKind) -> [String] {
        let primaryKindBadge = kind.title.localizedLowercase
        let roleBadges = entity.roles
            .map(\.rawValue)
            .filter {
                $0 != CodeEntityRole.repositoryRoot.rawValue &&
                $0.localizedLowercase != primaryKindBadge
            }

        var seen: Set<String> = []
        var result: [String] = []
        for value in entity.annotations.map({ "@\($0)" }) + roleBadges {
            let key = value.localizedLowercase
            guard seen.insert(key).inserted else {
                continue
            }
            result.append(value)
        }
        return result
    }

    func buildSemanticEdges(
        canonicalNodeIDs: Set<String>,
        canonicalParentByNodeID: [String: String],
        nodesByCanonicalID: [String: NormalizedNode],
        classifiedEdges: [ClassifiedEdge],
        diagnostics: inout CuratedGraphDiagnostics
    ) -> [SemanticEdge] {
        var edges: [SemanticEdge] = []
        var degree: [String: Int] = [:]

        for (childID, parentID) in canonicalParentByNodeID.sorted(by: { $0.key < $1.key }) {
            guard canonicalNodeIDs.contains(childID), canonicalNodeIDs.contains(parentID) else { continue }
            edges.append(
                SemanticEdge(
                    sourceID: parentID,
                    targetID: childID,
                    kind: .structural,
                    label: nil,
                    weight: 1,
                    rationale: "Included as part of the surrounding file or type structure.",
                    evidence: []
                )
            )
            degree[parentID, default: 0] += 1
            degree[childID, default: 0] += 1
        }

        let primarySet = Set(edges.map { "\($0.sourceID)->\($0.targetID)" })

        var secondaryBySource: [String: [ClassifiedEdge]] = [:]
        for edge in classifiedEdges where CuratedGraphPolicy.canDriveHierarchy(edgeKind: edge.kind, mode: config.mode) == false {
            guard canonicalNodeIDs.contains(edge.sourceID), canonicalNodeIDs.contains(edge.targetID) else { continue }
            guard primarySet.contains("\(edge.sourceID)->\(edge.targetID)") == false else { continue }
            guard edge.sourceID != edge.targetID else { continue }

            let sourceLayer = nodesByCanonicalID[edge.sourceID]?.layer ?? 0
            let targetLayer = nodesByCanonicalID[edge.targetID]?.layer ?? 0
            if abs(sourceLayer - targetLayer) > 3 {
                diagnostics.warnings.append(.skipLevelEdgeSuppressed(sourceID: edge.sourceID, targetID: edge.targetID))
                continue
            }

            secondaryBySource[edge.sourceID, default: []].append(edge)
        }

        var sharedTargetUsage: [String: Int] = [:]
        var suppressedCrossLinks = 0
        var renderedCrossLinks = 0

        for sourceID in secondaryBySource.keys.sorted() {
            let sourceEdges = secondaryBySource[sourceID, default: []]
                .sorted { lhs, rhs in
                    if lhs.weight != rhs.weight {
                        return lhs.weight > rhs.weight
                    }
                    if lhs.kind != rhs.kind {
                        return lhs.kind.rawValue.localizedStandardCompare(rhs.kind.rawValue) == .orderedAscending
                    }
                    if lhs.semanticKind != rhs.semanticKind {
                        return lhs.semanticKind.rawValue.localizedStandardCompare(rhs.semanticKind.rawValue) == .orderedAscending
                    }
                    return lhs.targetID.localizedStandardCompare(rhs.targetID) == .orderedAscending
                }

            var emittedForSource = 0
            for edge in sourceEdges {
                guard emittedForSource < config.maxSecondaryEdgesPerNode else {
                    suppressedCrossLinks += 1
                    continue
                }
                guard renderedCrossLinks < config.maxTotalCrossLinks else {
                    suppressedCrossLinks += 1
                    continue
                }

                let targetNode = nodesByCanonicalID[edge.targetID]
                if targetNode?.tags.contains("shared-abstraction") == true {
                    let usage = sharedTargetUsage[edge.targetID, default: 0]
                    guard usage < config.maxSecondaryEdgesToSharedTarget else {
                        suppressedCrossLinks += 1
                        continue
                    }
                    sharedTargetUsage[edge.targetID] = usage + 1
                }

                let semanticKind = edge.semanticKind
                edges.append(
                    SemanticEdge(
                        sourceID: sourceID,
                        targetID: edge.targetID,
                        kind: semanticKind,
                        label: semanticKind.title,
                        weight: max(0.2, edge.weight),
                        rationale: "Included because this code is closely related in the current view.",
                        evidence: []
                    )
                )
                emittedForSource += 1
                renderedCrossLinks += 1
                degree[sourceID, default: 0] += 1
                degree[edge.targetID, default: 0] += 1
            }
        }

        if suppressedCrossLinks > 0 {
            diagnostics.warnings.append(.crossLinksSuppressed(count: suppressedCrossLinks))
        }

        let nodeCount = max(canonicalNodeIDs.count, 1)
        let crossLinkRatio = Double(renderedCrossLinks) / Double(nodeCount)
        if crossLinkRatio > 1.2 {
            diagnostics.warnings.append(.highCrossLinkRatio(crossLinkRatio))
        }

        for (nodeID, nodeDegree) in degree where nodeDegree > config.hubWarningThreshold {
            diagnostics.warnings.append(.hubNode(nodeID: nodeID, degree: nodeDegree))
        }

        return edges.sorted(by: edgeOrdering)
    }

    func resolveDefaultFocusID(nodes: [SemanticNode]) -> String? {
        let preference: [SemanticNodeKind] = [.file, .module, .app, .view, .store, .service, .model]
        for preferred in preference {
            if let node = nodes.first(where: { $0.kind == preferred }) {
                return node.id
            }
        }
        return nodes.first?.id
    }
}

private extension CuratedGraphPipeline {
    func canonicalIdentity(for entity: CodeEntity, kind: CuratedNodeKind) -> String {
        switch kind {
        case .packageRoot:
            return "pkg:\(index.manifest.rootURL.standardizedFileURL.path)"
        case .folder:
            return "folder:\(entity.fileURL.standardizedFileURL.path)"
        case .file:
            return "file:\(entity.fileURL.standardizedFileURL.path)"
        case .protocolType, .store, .actor, .type, .utility, .test, .resource:
            let line = entity.location?.line ?? 0
            return "decl:\(entity.relativePath):\(entity.kind.rawValue):\(entity.name):\(line)"
        case .topGroup, .module:
            return "\(kind.rawValue):\(entity.relativePath):\(entity.name)"
        }
    }

    func semanticNodeKind(from curatedKind: CuratedNodeKind, entity: CodeEntity) -> SemanticNodeKind {
        CuratedGraphPolicy.semanticNodeKind(from: curatedKind, entity: entity)
    }

    func groupLabel(for kind: CuratedNodeKind) -> String {
        switch kind {
        case .protocolType: return "Protocols"
        case .store: return "Stores"
        case .actor: return "Actors"
        case .file: return "Files"
        case .folder: return "Folders"
        case .type: return "Types"
        case .test: return "Tests"
        case .resource: return "Resources"
        case .packageRoot, .topGroup, .module, .utility:
            return "Group"
        }
    }

    func isAllowedHierarchyParent(_ parentKind: CuratedNodeKind, forChild childKind: CuratedNodeKind) -> Bool {
        switch (parentKind, childKind) {
        case (.packageRoot, .topGroup), (.packageRoot, .folder), (.packageRoot, .file):
            return true
        case (.topGroup, .folder), (.topGroup, .file), (.topGroup, .topGroup):
            return true
        case (.folder, .folder), (.folder, .file):
            return true
        case (.file, .type), (.file, .protocolType), (.file, .store), (.file, .actor),
             (.file, .utility), (.file, .test), (.file, .resource):
            return true
        case (.type, .type), (.type, .protocolType), (.type, .store), (.type, .actor):
            return true
        default:
            return false
        }
    }

    func topGroupID(for node: NormalizedNode) -> String? {
        let components = pathComponents(for: node.namespacePath)
        guard let first = components.first else { return nil }
        switch first {
        case "Sources": return "group:top:sources"
        case "Tests": return "group:top:tests"
        case "Resources": return "group:top:resources"
        default: return nil
        }
    }

    func semanticFallbackParents(for node: NormalizedNode, nodesByCanonicalID _: [String: NormalizedNode]) -> [String] {
        switch node.kind {
        case .topGroup:
            return []
        case .folder:
            guard let parentPath = parentPath(of: node.namespacePath) else {
                return topGroupID(for: node).map { [$0] } ?? []
            }
            let folderParent = "folder:\(index.manifest.rootURL.appending(path: parentPath).standardizedFileURL.path)"
            return [folderParent, topGroupID(for: node)].compactMap { $0 }
        case .file:
            let parentFolder = node.entity.map {
                "folder:\($0.fileURL.deletingLastPathComponent().standardizedFileURL.path)"
            }
            return [parentFolder, topGroupID(for: node)].compactMap { $0 }
        case .protocolType, .store, .actor, .type, .test, .resource, .utility:
            guard let entity = node.entity else { return [] }
            let fileID = "file:\(entity.fileURL.standardizedFileURL.path)"
            return [fileID]
        case .packageRoot, .module:
            return []
        }
    }

    func parentScore(
        parentID: String,
        childID: String,
        nodesByCanonicalID: [String: NormalizedNode],
        classifiedEdges: [ClassifiedEdge]
    ) -> Double {
        guard
            let parent = nodesByCanonicalID[parentID],
            let child = nodesByCanonicalID[childID]
        else {
            return -.infinity
        }

        var score = 0.0

        if parent.layer == child.layer - 1 {
            score += 12
        } else if parent.layer < child.layer {
            score += 6
        } else {
            score -= 4
        }

        if parent.kind == .file && [.type, .protocolType, .store, .actor, .utility, .test, .resource].contains(child.kind) {
            score += 15
        }
        if parent.kind == .type && [.type, .protocolType, .store, .actor].contains(child.kind) {
            score += 20
        }
        if parent.kind == .folder && child.kind == .file {
            score += 12
        }
        if parent.kind == .packageRoot && child.kind == .topGroup {
            score += 10
        }
        if parent.kind == .topGroup && (child.kind == .folder || child.kind == .file) {
            score += 10
        }

        if child.namespacePath.hasPrefix(parent.namespacePath) {
            score += 2
        }

        for edge in classifiedEdges where edge.sourceID == parentID {
            switch edge.kind {
            case .contains: score += 30 + edge.weight
            case .declares: score += 24 + edge.weight
            case .hasMember:
                score += 18 + edge.weight
                if parent.kind == .type && [.type, .protocolType, .store, .actor].contains(child.kind) {
                    score += 20
                }
            case .defines: score += 12 + edge.weight
            default: break
            }
        }

        return score
    }

    private func effectiveRelations(from relations: [CodeRelation]) -> [CodeRelation] {
        var synthesized: [CodeRelation] = []

        for relation in relations where relation.kind == .addsConformanceTo || relation.kind == .extendsType {
            guard let sourceEntity = index.entitiesByID[relation.sourceID],
                  sourceEntity.kind == .extensionDecl,
                  let extendedEntityID = index.extensionTargetEntityID(for: sourceEntity.id),
                  extendedEntityID != relation.targetID else {
                continue
            }

            synthesized.append(
                CodeRelation(
                    sourceID: extendedEntityID,
                    targetID: relation.targetID,
                    kind: relation.kind,
                    confidence: relation.confidence,
                    rationale: relation.rationale,
                    evidence: relation.evidence
                )
            )
        }

        return relations + synthesized
    }

    private func effectivePropertyEntities(for entity: CodeEntity) -> [CodeEntity] {
        index.effectiveChildEntities(of: entity.id, kinds: [.property])
    }

    private func effectiveCallableEntities(for entity: CodeEntity) -> [CodeEntity] {
        index.effectiveChildEntities(of: entity.id, kinds: [.method, .initializer, .function])
    }

    func formsCycle(parentID: String, childID: String, currentParents: [String: String]) -> Bool {
        var cursor = parentID
        var visited: Set<String> = [childID]

        while let next = currentParents[cursor] {
            if visited.contains(next) {
                return true
            }
            visited.insert(next)
            cursor = next
        }

        return false
    }

    func pathComponents(for relativePath: String) -> [String] {
        relativePath.split(separator: "/").map(String.init)
    }

    func parentPath(of relativePath: String) -> String? {
        let components = pathComponents(for: relativePath)
        guard components.count > 1 else { return nil }
        return components.dropLast().joined(separator: "/")
    }

    func nodeOrdering(lhs: SemanticNode, rhs: SemanticNode) -> Bool {
        if lhs.kind != rhs.kind {
            return lhs.kind.rawValue.localizedStandardCompare(rhs.kind.rawValue) == .orderedAscending
        }
        if lhs.relativePath != rhs.relativePath {
            return lhs.relativePath.localizedStandardCompare(rhs.relativePath) == .orderedAscending
        }
        return lhs.id.localizedStandardCompare(rhs.id) == .orderedAscending
    }

    func edgeOrdering(lhs: SemanticEdge, rhs: SemanticEdge) -> Bool {
        if lhs.kind != rhs.kind {
            return lhs.kind.rawValue.localizedStandardCompare(rhs.kind.rawValue) == .orderedAscending
        }
        if lhs.sourceID != rhs.sourceID {
            return lhs.sourceID.localizedStandardCompare(rhs.sourceID) == .orderedAscending
        }
        return lhs.targetID.localizedStandardCompare(rhs.targetID) == .orderedAscending
    }
}
