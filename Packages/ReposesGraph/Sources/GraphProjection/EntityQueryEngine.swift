import Foundation
import ReposesRepositoryModel
import ReposesSemanticGraphModel

public struct EntityQueryEngine {
    public let index: RepositoryIndex

    public init(index: RepositoryIndex) {
        self.index = index
    }

    public func semanticGraph(
        lens: WorkspaceLens,
        focusID: String?,
        searchQuery: String,
        scopeRootURL: URL? = nil
    ) -> SemanticGraph {
        let slice = lensSlice(for: lens)
        let primaryEntities = filteredEntities(slice.entities, scopedTo: scopeRootURL)
        let primaryEntityIDs = Set(primaryEntities.map(\.id))
        guard primaryEntities.isEmpty == false else {
            return .empty
        }

        if lens == .dependencies || lens == .overview {
            let scopedRelations = slice.relations.filter { relation in
                primaryEntityIDs.contains(relation.sourceID) && primaryEntityIDs.contains(relation.targetID)
            }
            let curated = CuratedGraphPipeline(
                index: index,
                config: CuratedGraphConfig(mode: visualMode(for: lens))
            ).build(
                entities: primaryEntities,
                relations: scopedRelations,
                searchQuery: searchQuery
            )
            let defaultFocusID = resolvedDefaultFocusID(
                requestedFocusID: focusID,
                nodes: curated.nodes,
                lens: lens
            )
            return SemanticGraph(
                nodes: curated.nodes,
                edges: curated.edges,
                defaultFocusID: defaultFocusID ?? curated.defaultFocusID
            )
        }

        var visiblePrimaryIDs = primaryEntityIDs
        let matchingPrimaryIDs = matchingGraphEntityIDs(for: searchQuery, lens: lens)

        if matchingPrimaryIDs.isEmpty == false {
            var expandedMatches = matchingPrimaryIDs
            for relation in slice.relations {
                guard
                    let sourcePrimaryID = primaryGraphEntityID(for: relation.sourceID, lens: lens),
                    let targetPrimaryID = primaryGraphEntityID(for: relation.targetID, lens: lens)
                else {
                    continue
                }

                if matchingPrimaryIDs.contains(sourcePrimaryID) {
                    expandedMatches.insert(targetPrimaryID)
                }

                if matchingPrimaryIDs.contains(targetPrimaryID) {
                    expandedMatches.insert(sourcePrimaryID)
                }
            }

            visiblePrimaryIDs = primaryEntityIDs.intersection(expandedMatches)
        }

        let nodes = primaryEntities
            .filter { visiblePrimaryIDs.contains($0.id) }
            .map(makeSemanticNode)

        let nodeIDs = Set(nodes.map(\.id))
        let edges = makeSemanticEdges(
            from: slice.relations,
            lens: lens,
            allowedNodeIDs: nodeIDs
        )

        let defaultFocusID = resolvedDefaultFocusID(
            requestedFocusID: focusID,
            nodes: nodes,
            lens: lens
        )

        return SemanticGraph(
            nodes: nodes.sorted(by: nodeOrdering),
            edges: edges.sorted(by: edgeOrdering),
            defaultFocusID: defaultFocusID
        )
    }

    private func visualMode(for lens: WorkspaceLens) -> VisualGraphMode {
        switch lens {
        case .dependencies:
            return .containment
        case .overview, .swiftUI, .protocols, .concurrency:
            return .containment
        }
    }

    public func semanticNode(id: String?) -> SemanticNode? {
        guard let id else {
            return nil
        }

        guard let entity = graphEntity(forNodeID: id) else {
            return nil
        }

        return makeSemanticNode(from: entity)
    }

    public func preferredGraphEntityID(forFileURL fileURL: URL?, lens: WorkspaceLens) -> String? {
        guard let fileURL else {
            return nil
        }

        let fileEntityID = "file:\(fileURL.standardizedFileURL.path)"
        let descendants = index.descendantEntities(of: fileEntityID)
        for entity in descendants {
            if graphable(entity, in: lens) {
                return graphNodeID(for: entity, lens: lens)
            }
        }

        if lens == .dependencies, let fileEntity = index.entity(id: fileEntityID), graphable(fileEntity, in: lens) {
            return graphNodeID(for: fileEntity, lens: lens)
        }

        return nil
    }

    public func preferredGraphEntityID(forScopeURL scopeURL: URL, lens: WorkspaceLens) -> String? {
        let standardizedScopeURL = scopeURL.standardizedFileURL
        let graphableEntities = lensSlice(for: lens).entities.filter { graphable($0, in: lens) }
        let scopedEntities = graphableEntities
            .filter { $0.fileURL.standardizedFileURL.path.hasPrefix(standardizedScopeURL.path) }
            .sorted { lhs, rhs in
                if lhs.roles.contains(.app) != rhs.roles.contains(.app) {
                    return lhs.roles.contains(.app)
                }

                if lhs.roles.contains(.view) != rhs.roles.contains(.view) {
                    return lhs.roles.contains(.view)
                }

                return lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
            }

        guard let entity = scopedEntities.first else {
            return nil
        }

        return graphNodeID(for: entity, lens: lens)
    }

    private func lensSlice(for lens: WorkspaceLens) -> LensSlice {
        let entities = index.entities
        let relations = index.relations

        switch lens {
        case .overview:
            let typeEntities = entities.filter { entity in
                entity.kind.isTypeLike && isSDKConceptEntity(entity) == false
            }
            let architectural = entities.filter { entity in
                entity.kind == .repository || entity.kind == .folder || isGraphFileEntity(entity)
            }
            let filteredEntities = deduplicatedEntities(typeEntities + architectural)
            let allowedIDs = Set(filteredEntities.map(\.id))
            let filteredRelations = liftedRelations(from: relations, allowedIDs: allowedIDs)
            return LensSlice(entities: filteredEntities, relations: filteredRelations)

        case .swiftUI:
            let relationKinds = EntityQueryLensPolicy.swiftUIRelationKinds
            let filteredEntities = entities.filter { isSwiftUIEntity($0, relations: relations) }
            let allowedIDs = Set(filteredEntities.map(\.id))
            let filteredRelations = relations.filter { relation in
                relationKinds.contains(relation.kind) &&
                    (allowedIDs.contains(relation.sourceID) && allowedIDs.contains(relation.targetID))
            }
            return LensSlice(entities: filteredEntities, relations: filteredRelations)

        case .protocols:
            let relationKinds = EntityQueryLensPolicy.protocolRelationKinds
            let filteredEntities = entities.filter { isProtocolEntity($0, relations: relations) }
            let allowedIDs = Set(filteredEntities.map(\.id))
            let filteredRelations = relations.filter { relation in
                relationKinds.contains(relation.kind) &&
                    (allowedIDs.contains(relation.sourceID) && allowedIDs.contains(relation.targetID))
            }
            return LensSlice(entities: filteredEntities, relations: filteredRelations)

        case .concurrency:
            let relationKinds = EntityQueryLensPolicy.concurrencyRelationKinds
            let candidateEntities = entities.filter { isConcurrencyEntity($0, relations: relations) }
            let candidateIDs = Set(candidateEntities.map(\.id))
            let filteredEntities = candidateEntities.filter { entity in
                guard isStandaloneConcurrencyNode(entity) else {
                    return false
                }
                guard entity.kind == .method || entity.kind == .property || entity.kind == .initializer || entity.kind == .function else {
                    return true
                }
                guard let parentID = entity.parentID, candidateIDs.contains(parentID) else {
                    return true
                }
                return false
            }
            let allowedIDs = Set(filteredEntities.map(\.id))
            let filteredRelations = relations.filter { relationKinds.contains($0.kind) && allowedIDs.contains($0.sourceID) && allowedIDs.contains($0.targetID) }
            return LensSlice(entities: filteredEntities, relations: filteredRelations)

        case .dependencies:
            let filteredEntities = entities.filter { entity in
                entity.kind == .repository ||
                    entity.kind == .folder ||
                    isGraphFileEntity(entity) ||
                    entity.kind == .moduleImport ||
                    ((entity.kind.isTypeLike || entity.kind == .typealiasDecl) && isSDKConceptEntity(entity) == false)
            }
            let allowedIDs = Set(filteredEntities.map(\.id))
            let filteredRelations = liftedRelations(
                from: relations.filter { EntityQueryLensPolicy.dependencyRelationKinds.contains($0.kind) },
                allowedIDs: allowedIDs
            )
            return LensSlice(entities: filteredEntities, relations: filteredRelations)
        }
    }

    private func liftedRelations(from relations: [CodeRelation], allowedIDs: Set<String>) -> [CodeRelation] {
        var seen = Set<String>()
        var result: [CodeRelation] = []

        for relation in effectiveRelations(from: relations) {
            let sourceID = liftToAllowed(relation.sourceID, allowedIDs: allowedIDs)
            let targetID = liftToAllowed(relation.targetID, allowedIDs: allowedIDs)
            guard let sourceID, let targetID, sourceID != targetID else { continue }

            let lifted: CodeRelation
            if sourceID == relation.sourceID && targetID == relation.targetID {
                lifted = relation
            } else {
                lifted = CodeRelation(
                    sourceID: sourceID,
                    targetID: targetID,
                    kind: relation.kind,
                    confidence: relation.confidence,
                    rationale: relation.rationale,
                    evidence: relation.evidence
                )
            }

            guard seen.insert(lifted.id).inserted else { continue }
            result.append(lifted)
        }

        return result
    }

    private func liftToAllowed(_ entityID: String, allowedIDs: Set<String>) -> String? {
        if allowedIDs.contains(entityID) { return entityID }
        var current = entityID
        while let entity = index.entity(id: current) {
            if entity.kind == .extensionDecl,
               let targetID = index.extensionTargetEntityID(for: entity.id),
               allowedIDs.contains(targetID) {
                return targetID
            }

            guard let parentID = entity.parentID else {
                break
            }
            if allowedIDs.contains(parentID) { return parentID }
            current = parentID
        }
        return nil
    }

    private func effectiveRelations(from relations: [CodeRelation]) -> [CodeRelation] {
        var synthesized: [CodeRelation] = []

        for relation in relations where relation.kind == .addsConformanceTo || relation.kind == .extendsType {
            guard
                let sourceEntity = index.entity(id: relation.sourceID),
                sourceEntity.kind == .extensionDecl,
                let extendedEntityID = index.extensionTargetEntityID(for: sourceEntity.id),
                extendedEntityID != relation.targetID
            else {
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

    private func filteredEntities(_ entities: [CodeEntity], scopedTo scopeRootURL: URL?) -> [CodeEntity] {
        guard let scopeRootURL else {
            return entities
        }

        let scopedPath = scopeRootURL.standardizedFileURL.path
        let scopedEntities = entities.filter { entity in
            entity.fileURL.standardizedFileURL.path.hasPrefix(scopedPath)
        }

        return scopedEntities.isEmpty ? entities : scopedEntities
    }

    private func deduplicatedEntities(_ entities: [CodeEntity]) -> [CodeEntity] {
        var seen: Set<String> = []
        var result: [CodeEntity] = []
        result.reserveCapacity(entities.count)

        for entity in entities where seen.insert(entity.id).inserted {
            result.append(entity)
        }

        return result
    }

    private func matchingGraphEntityIDs(for query: String, lens: WorkspaceLens) -> Set<String> {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedQuery.isEmpty == false else {
            return []
        }

        let loweredQuery = trimmedQuery.localizedLowercase
        let matchingEntityIDs = index.entities.compactMap { entity -> String? in
            let haystack = [
                entity.name,
                entity.displayName,
                entity.relativePath,
                entity.signature ?? "",
                entity.annotations.joined(separator: " "),
                entity.roles.map(\.rawValue).joined(separator: " "),
                entity.evidence.map(\.rationale).joined(separator: " ")
            ]
            .joined(separator: " ")
            .localizedLowercase

            return haystack.contains(loweredQuery) ? entity.id : nil
        }

        var primaryIDs: Set<String> = []
        for entityID in matchingEntityIDs {
            if let primaryID = primaryGraphEntityID(for: entityID, lens: lens) {
                primaryIDs.insert(primaryID)
                continue
            }

            for ancestor in index.parentChain(for: entityID) {
                if graphable(ancestor, in: lens) {
                    primaryIDs.insert(ancestor.id)
                    break
                }
            }

            if let entity = index.entity(id: entityID),
               [.repository, .folder, .file].contains(entity.kind) {
                for descendant in index.descendantEntities(of: entity.id) where graphable(descendant, in: lens) {
                    primaryIDs.insert(descendant.id)
                }
            }
        }

        return primaryIDs
    }

    private func primaryGraphEntityID(for entityID: String, lens: WorkspaceLens) -> String? {
        guard let entity = index.entity(id: entityID) else {
            return nil
        }

        if graphable(entity, in: lens) {
            return entity.id
        }

        for ancestor in index.parentChain(for: entityID).dropFirst() where graphable(ancestor, in: lens) {
            return ancestor.id
        }

        return nil
    }

    private func graphable(_ entity: CodeEntity, in lens: WorkspaceLens) -> Bool {
        let relations = index.relations

        switch lens {
        case .overview:
            return entity.kind.isTypeLike && isSDKConceptEntity(entity) == false
        case .swiftUI:
            return isSwiftUIEntity(entity, relations: relations)
        case .protocols:
            return isProtocolEntity(entity, relations: relations)
        case .concurrency:
            return isConcurrencyEntity(entity, relations: relations)
        case .dependencies:
            return entity.kind == .repository ||
                entity.kind == .folder ||
                isGraphFileEntity(entity) ||
                entity.kind == .moduleImport ||
                ((entity.kind.isTypeLike || entity.kind == .typealiasDecl) && isSDKConceptEntity(entity) == false)
        }
    }

    private func isGraphFileEntity(_ entity: CodeEntity) -> Bool {
        entity.kind == .file && entity.id.hasPrefix("file:")
    }

    private func isSDKConceptEntity(_ entity: CodeEntity) -> Bool {
        entity.id.hasPrefix("sdk:")
    }

    private func isSwiftUIEntity(_ entity: CodeEntity, relations: [CodeRelation]) -> Bool {
        if entity.kind == .repository { return true }
        let relatedIDs = Set(relations.filter { EntityQueryLensPolicy.swiftUIRelationKinds.contains($0.kind) }.flatMap { [$0.sourceID, $0.targetID] })
        if entity.roles.isDisjoint(with: GraphEntityClassificationPolicy.swiftUIRoles) == false {
            return true
        }
        if entity.annotations.contains(where: { GraphEntityClassificationPolicy.swiftUIAnnotations.contains($0) }) {
            return true
        }
        if entity.signature?.contains("some View") == true || entity.signature?.contains("ViewModifier") == true || entity.signature?.contains("DynamicProperty") == true {
            return true
        }
        if entity.kind == .moduleImport {
            return ["SwiftUI", "Observation", "Combine"].contains(entity.name)
        }
        return relatedIDs.contains(entity.id)
    }

    private func isProtocolEntity(_ entity: CodeEntity, relations: [CodeRelation]) -> Bool {
        if entity.kind == .repository { return true }
        let relatedIDs = Set(relations.filter { EntityQueryLensPolicy.protocolRelationKinds.contains($0.kind) }.flatMap { [$0.sourceID, $0.targetID] })
        if entity.kind == .protocolDecl || entity.kind == .associatedTypeDecl {
            return isSDKConceptEntity(entity) == false
        }
        if entity.roles.contains(.protocolRequirement) || entity.roles.contains(.defaultImplementation) || entity.roles.contains(.extensionProvider) {
            return true
        }
        return isSDKConceptEntity(entity) == false && relatedIDs.contains(entity.id)
    }

    private func isConcurrencyEntity(_ entity: CodeEntity, relations: [CodeRelation]) -> Bool {
        if hasDirectConcurrencySignal(entity, relations: relations) {
            return true
        }

        if entity.kind.isTypeLike || entity.kind == .extensionDecl {
            let childEntities = index.childEntities(of: entity.id)
            if childEntities.contains(where: { hasDirectConcurrencySignal($0, relations: relations) }) {
                return true
            }
        }

        return false
    }

    private func hasDirectConcurrencySignal(_ entity: CodeEntity, relations: [CodeRelation]) -> Bool {
        if entity.kind == .repository { return true }
        let relatedIDs = Set(relations.filter { EntityQueryLensPolicy.concurrencyRelationKinds.contains($0.kind) }.flatMap { [$0.sourceID, $0.targetID] })
        if entity.roles.isDisjoint(with: GraphEntityClassificationPolicy.concurrencyRoles) == false {
            return true
        }
        if entity.kind == .actorDecl {
            return true
        }
        if entity.annotations.contains(where: { GraphEntityClassificationPolicy.concurrencyAnnotations.contains($0) }) {
            return true
        }
        if entity.signature?.contains("async") == true || entity.signature?.contains("Async") == true || entity.signature?.contains("Task") == true || entity.signature?.contains("Sendable") == true {
            return true
        }
        if entity.kind == .moduleImport {
            return entity.name == "_Concurrency"
        }
        return relatedIDs.contains(entity.id)
    }

    private func isStandaloneConcurrencyNode(_ entity: CodeEntity) -> Bool {
        switch entity.kind {
        case .genericParameter, .closureExpr, .macroReference, .subscriptDecl, .associatedTypeDecl, .enumCase:
            return false
        case .file:
            return false
        default:
            break
        }

        if entity.id.hasPrefix("effect:") {
            return false
        }

        let trimmedDisplayName = entity.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedDisplayName.isEmpty {
            return false
        }

        return true
    }

    private func graphEntity(forNodeID nodeID: String) -> CodeEntity? {
        if let entity = index.entity(id: nodeID) {
            return entity
        }

        return index.entities.first { entity in
            canonicalGraphNodeID(for: entity) == nodeID
        }
    }

    private func graphNodeID(for entity: CodeEntity, lens: WorkspaceLens) -> String {
        switch lens {
        case .overview, .dependencies:
            return canonicalGraphNodeID(for: entity)
        case .swiftUI, .protocols, .concurrency:
            return entity.id
        }
    }

    private func canonicalGraphNodeID(for entity: CodeEntity) -> String {
        if entity.kind == .repository {
            return "pkg:\(index.manifest.rootURL.standardizedFileURL.path)"
        }

        if entity.kind == .folder {
            return "folder:\(entity.fileURL.standardizedFileURL.path)"
        }

        if isGraphFileEntity(entity) {
            return "file:\(entity.fileURL.standardizedFileURL.path)"
        }

        let line = entity.location?.line ?? 0
        return "decl:\(entity.relativePath):\(entity.kind.rawValue):\(entity.name):\(line)"
    }

    private func makeSemanticNode(from entity: CodeEntity) -> SemanticNode {
        let declarations = declarationSummaries(for: entity)
        let properties = effectivePropertyEntities(for: entity).map(formattedPropertyDeclaration)
        let methods = effectiveCallableEntities(for: entity)
            .map(formattedCallableDeclaration)

        return SemanticNode(
            id: entity.id,
            title: entity.displayName,
            kind: semanticNodeKind(for: entity),
            relativePath: entity.relativePath,
            fileURL: entity.fileURL,
            location: entity.location,
            signature: entity.signature,
            badges: Array(nodeBadges(for: entity).prefix(4)),
            declarations: declarations.lines,
            declarationSectionTitle: declarations.title,
            properties: properties,
            methods: methods,
            evidence: entity.evidence
        )
    }

    private func declarationSummaries(for entity: CodeEntity) -> (title: String?, lines: [String]) {
        let declarationChildren = effectiveDeclarationChildren(for: entity)
            .filter(isDeclarationSummaryChild)

        guard declarationChildren.isEmpty == false else {
            return (nil, [])
        }

        let lines = declarationChildren.map(formattedDeclarationSummary)
        let title: String
        if declarationChildren.allSatisfy({ $0.kind == .enumCase }) {
            title = "Enum Cases"
        } else if entity.kind == .file {
            title = "Declarations"
        } else {
            title = "Members"
        }

        return (title, lines)
    }

    private func isDeclarationSummaryChild(_ entity: CodeEntity) -> Bool {
        entity.kind == .enumCase ||
            entity.kind == .precedenceGroupDecl ||
            entity.kind == .operatorDecl ||
            entity.kind.isTypeLike ||
            entity.kind == .extensionDecl ||
            entity.kind == .typealiasDecl ||
            entity.kind == .associatedTypeDecl ||
            entity.kind == .subscriptDecl
    }

    private func formattedDeclarationSummary(_ entity: CodeEntity) -> String {
        let trimmedSignature = entity.signature?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if trimmedSignature.isEmpty == false {
            return trimmedSignature
        }

        switch entity.kind {
        case .enumCase:
            return "case \(entity.displayName)"
        case .precedenceGroupDecl, .operatorDecl:
            return trimmedSignature.isEmpty ? entity.displayName : trimmedSignature
        case .extensionDecl:
            return "extension \(entity.displayName)"
        case .typealiasDecl:
            return "typealias \(entity.displayName)"
        case .associatedTypeDecl:
            return "associatedtype \(entity.displayName)"
        case .subscriptDecl:
            return entity.signature ?? "subscript \(entity.displayName)"
        default:
            return entity.displayName
        }
    }

    private func formattedPropertyDeclaration(_ entity: CodeEntity) -> String {
        let trimmedSignature = entity.signature?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if trimmedSignature.hasPrefix("@") || trimmedSignature.hasPrefix("let ") || trimmedSignature.hasPrefix("var ") {
            if entity.roles.contains(.staticProperty) && trimmedSignature.contains(" static ") == false && trimmedSignature.hasPrefix("static ") == false {
                return "static \(trimmedSignature)"
            }
            return trimmedSignature
        }

        let annotationPrefix = entity.annotations.map { "@\($0)" }.joined(separator: " ")
        let staticPrefix = entity.roles.contains(.staticProperty) ? "static " : ""
        let typeSuffix = trimmedSignature.isEmpty ? "" : ": \(trimmedSignature)"
        let base = "\(staticPrefix)var \(entity.displayName)\(typeSuffix)"
        return annotationPrefix.isEmpty ? base : "\(annotationPrefix) \(base)"
    }

    private func formattedCallableDeclaration(_ entity: CodeEntity) -> String {
        let trimmedSignature = entity.signature?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmedSignature.isEmpty ? entity.displayName : trimmedSignature
    }

    private func makeSemanticEdges(
        from relations: [CodeRelation],
        lens: WorkspaceLens,
        allowedNodeIDs: Set<String>
    ) -> [SemanticEdge] {
        var edgesByPair: [EdgePair: SemanticEdge] = [:]

        for relation in relations {
            guard
                let sourceID = primaryGraphEntityID(for: relation.sourceID, lens: lens),
                let targetID = primaryGraphEntityID(for: relation.targetID, lens: lens),
                sourceID != targetID,
                allowedNodeIDs.contains(sourceID),
                allowedNodeIDs.contains(targetID)
            else {
                continue
            }

            let edgeKind = semanticEdgeKind(for: relation)
            let candidate = SemanticEdge(
                sourceID: sourceID,
                targetID: targetID,
                kind: edgeKind,
                label: edgeKind == .structural ? nil : edgeKind.title,
                weight: relation.confidence,
                rationale: relation.rationale,
                evidence: relation.evidence
            )
            let pair = EdgePair(sourceID: sourceID, targetID: targetID)

            if let existing = edgesByPair[pair] {
                if shouldReplace(existing: existing, with: candidate) {
                    edgesByPair[pair] = candidate
                }
            } else {
                edgesByPair[pair] = candidate
            }
        }

        addConnectivityAnchors(
            to: &edgesByPair,
            lens: lens,
            allowedNodeIDs: allowedNodeIDs
        )

        return Array(edgesByPair.values)
    }

    private func addConnectivityAnchors(
        to edgesByPair: inout [EdgePair: SemanticEdge],
        lens: WorkspaceLens,
        allowedNodeIDs: Set<String>
    ) {
        var connectedNodeIDs = Set(edgesByPair.values.flatMap { [$0.sourceID, $0.targetID] })
        let orphanNodeIDs = allowedNodeIDs
            .filter { nodeID in
                guard connectedNodeIDs.contains(nodeID) == false else {
                    return false
                }

                guard let entity = index.entity(id: nodeID) else {
                    return false
                }

                return entity.kind == .repository || entity.kind == .folder || isGraphFileEntity(entity)
            }
            .sorted { lhs, rhs in
                let lhsDepth = index.parentChain(for: lhs).count
                let rhsDepth = index.parentChain(for: rhs).count
                if lhsDepth != rhsDepth {
                    return lhsDepth > rhsDepth
                }

                let lhsName = index.entity(id: lhs)?.displayName ?? lhs
                let rhsName = index.entity(id: rhs)?.displayName ?? rhs
                return lhsName.localizedStandardCompare(rhsName) == .orderedAscending
            }

        for orphanID in orphanNodeIDs where connectedNodeIDs.contains(orphanID) == false {
            guard
                let anchorID = connectivityAnchorID(
                    for: orphanID,
                    lens: lens,
                    allowedNodeIDs: allowedNodeIDs,
                    connectedNodeIDs: connectedNodeIDs
                ),
                anchorID != orphanID
            else {
                continue
            }

            let pair = EdgePair(sourceID: anchorID, targetID: orphanID)
            guard edgesByPair[pair] == nil else {
                connectedNodeIDs.insert(anchorID)
                connectedNodeIDs.insert(orphanID)
                continue
            }

            edgesByPair[pair] = SemanticEdge(
                sourceID: anchorID,
                targetID: orphanID,
                kind: .structural,
                label: nil,
                weight: 0.22,
                rationale: "Structural anchor keeps disconnected symbol connected in graph view.",
                evidence: []
            )
            connectedNodeIDs.insert(anchorID)
            connectedNodeIDs.insert(orphanID)
        }
    }

    private func connectivityAnchorID(
        for nodeID: String,
        lens: WorkspaceLens,
        allowedNodeIDs: Set<String>,
        connectedNodeIDs: Set<String>
    ) -> String? {
        let ancestorAnchors = index.parentChain(for: nodeID)
            .dropFirst()
            .compactMap { ancestor -> String? in
                guard let primaryID = primaryGraphEntityID(for: ancestor.id, lens: lens) else {
                    return nil
                }

                guard
                    allowedNodeIDs.contains(primaryID),
                    isStructuralGraphNodeID(primaryID)
                else {
                    return nil
                }

                return primaryID
            }
            .filter { $0 != nodeID }

        if let connectedAncestor = ancestorAnchors.first(where: { connectedNodeIDs.contains($0) }) {
            return connectedAncestor
        }

        if let directAncestor = ancestorAnchors.first {
            return directAncestor
        }

        if let entity = index.entity(id: nodeID) {
            let siblingAnchors = index.entitiesByFilePath[entity.fileURL.standardizedFileURL.path, default: []]
                .filter { candidate in
                    candidate.id != nodeID &&
                    candidate.fileURL.standardizedFileURL == entity.fileURL.standardizedFileURL
                }
                .compactMap { candidate -> String? in
                    guard let primaryID = primaryGraphEntityID(for: candidate.id, lens: lens) else {
                        return nil
                    }

                    guard
                        allowedNodeIDs.contains(primaryID),
                        isStructuralGraphNodeID(primaryID)
                    else {
                        return nil
                    }

                    return primaryID
                }
                .filter { $0 != nodeID }

            if let connectedSibling = siblingAnchors.first(where: { connectedNodeIDs.contains($0) }) {
                return connectedSibling
            }

            if let sibling = siblingAnchors.first {
                return sibling
            }
        }

        let sortedConnected = connectedNodeIDs
            .filter(isStructuralGraphNodeID)
            .sorted()
        if let connected = sortedConnected.first(where: { $0 != nodeID }) {
            return connected
        }

        let sortedAllowed = allowedNodeIDs
            .filter(isStructuralGraphNodeID)
            .sorted()
        return sortedAllowed.first(where: { $0 != nodeID })
    }

    private func isStructuralGraphNodeID(_ nodeID: String) -> Bool {
        guard let entity = index.entity(id: nodeID) else {
            return false
        }

        return entity.kind == .repository || entity.kind == .folder || isGraphFileEntity(entity)
    }

    private func resolvedDefaultFocusID(
        requestedFocusID: String?,
        nodes: [SemanticNode],
        lens: WorkspaceLens
    ) -> String? {
        let nodeIDs = Set(nodes.map(\.id))
        if let requestedFocusID, nodeIDs.contains(requestedFocusID) {
            return requestedFocusID
        }

        let preferredKinds: [SemanticNodeKind]
        switch lens {
        case .overview:
            preferredKinds = [.app, .view, .store, .service, .actor, .protocolKind, .model]
        case .swiftUI:
            preferredKinds = [.app, .view, .store, .service, .model]
        case .protocols:
            preferredKinds = [.protocolKind, .view, .store, .service, .model]
        case .concurrency:
            preferredKinds = [.actor, .service, .store, .app, .view]
        case .dependencies:
            preferredKinds = [.file, .app, .view, .store, .service, .model]
        }

        for kind in preferredKinds {
            if let node = nodes.first(where: { $0.kind == kind }) {
                return node.id
            }
        }

        return nodes.sorted(by: nodeOrdering).first?.id
    }

    private func semanticNodeKind(for entity: CodeEntity) -> SemanticNodeKind {
        GraphEntityClassificationPolicy.semanticNodeKind(for: entity)
    }

    private func effectiveDeclarationChildren(for entity: CodeEntity) -> [CodeEntity] {
        index.effectiveChildEntities(
            of: entity.id,
            kinds: [.enumCase, .precedenceGroupDecl, .operatorDecl, .structDecl, .classDecl, .enumDecl, .protocolDecl, .actorDecl, .extensionDecl, .typealiasDecl, .associatedTypeDecl, .subscriptDecl]
        )
    }

    private func effectivePropertyEntities(for entity: CodeEntity) -> [CodeEntity] {
        index.effectiveChildEntities(of: entity.id, kinds: [.property])
    }

    private func effectiveCallableEntities(for entity: CodeEntity) -> [CodeEntity] {
        index.effectiveChildEntities(of: entity.id, kinds: [.method, .initializer, .function])
    }

    private func nodeBadges(for entity: CodeEntity) -> [String] {
        let primaryKindBadge = semanticNodeKind(for: entity).title.localizedLowercase
        let roleBadges = entity.roles
            .map(\.rawValue)
            .filter {
                $0 != CodeEntityRole.repositoryRoot.rawValue &&
                $0.localizedLowercase != primaryKindBadge
            }
        return orderedUnique(entity.annotations.map { "@\($0)" } + roleBadges)
    }

    private func orderedUnique(_ values: [String]) -> [String] {
        var seen: Set<String> = []
        var result: [String] = []

        for value in values {
            let key = value.localizedLowercase
            guard seen.insert(key).inserted else {
                continue
            }
            result.append(value)
        }

        return result
    }

    private func semanticEdgeKind(for relation: CodeRelation) -> SemanticEdgeKind {
        switch relation.kind {
        case .contains:
            return .contains
        case .declares:
            return .declares
        case .hasMember, .containsNestedType:
            return .hasMember
        case .imports:
            return .imports
        case .usesType, .referencesType, .referencesTypeInSignature, .dependsOnModule, .returnsType,
             .acceptsType, .specializesGeneric, .aliasesType, .callsFunction, .readsProperty,
             .writesProperty, .captures:
            return .usesType
        case .bindingTo, .bindsToProperty:
            return .binding
        case .stateFlow, .initializesType, .usesWrapper, .observesObject, .publishesChanges,
             .injectsEnvironment, .consumesEnvironment, .ownsState, .composesView, .appliesModifier,
             .previewsView, .navigatesTo, .presentsView,
             .modifiesView:
            return .state
        case .conformsTo, .addsConformanceTo, .implementsRequirement, .defaultImplements, .requiresAssociatedType,
             .specializesAssociatedType, .existentialUses, .opaqueReturns, .delegatesTo:
            return .protocolConformance
        case .extendsType, .overrides:
            return .extends
        case .asyncBoundary, .declaresAsync, .declaresThrows, .isActor, .spawnsTask, .detachedTask,
             .awaitsResult, .iteratesAsyncSequence, .usesContinuation, .isolatedToActor,
             .mainActorHop, .sendableConformance, .crossesIsolationBoundary, .cancellableOperation:
            return .async
        case .inheritsFrom where relation.rationale.contains("protocol"):
            return .protocolConformance
        case .inheritsFrom:
            return .inheritsFrom
        default:
            return .structural
        }
    }


    private func shouldReplace(existing: SemanticEdge, with candidate: SemanticEdge) -> Bool {
        if existing.weight != candidate.weight {
            return candidate.weight > existing.weight
        }

        if existing.kind != candidate.kind {
            return existing.kind == .structural && candidate.kind != .structural
        }

        return candidate.targetID.localizedStandardCompare(existing.targetID) == .orderedAscending
    }

    private func nodeOrdering(lhs: SemanticNode, rhs: SemanticNode) -> Bool {
        lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
    }

    private func edgeOrdering(lhs: SemanticEdge, rhs: SemanticEdge) -> Bool {
        if lhs.weight != rhs.weight {
            return lhs.weight > rhs.weight
        }

        if lhs.sourceID != rhs.sourceID {
            return lhs.sourceID.localizedStandardCompare(rhs.sourceID) == .orderedAscending
        }

        return lhs.targetID.localizedStandardCompare(rhs.targetID) == .orderedAscending
    }
}

private struct LensSlice {
    let entities: [CodeEntity]
    let relations: [CodeRelation]
}

private struct EdgePair: Hashable {
    let sourceID: String
    let targetID: String
}
