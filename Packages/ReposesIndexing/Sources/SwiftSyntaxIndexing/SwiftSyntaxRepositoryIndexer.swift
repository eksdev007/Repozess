import Foundation
import ReposesRepositoryModel
import ReposesRepositoryScanning
import ReposesWorkspaceModel
import SwiftParser
import SwiftSyntax

public struct RepositoryIndexingProgress: Sendable, Equatable {
    public enum Phase: Sendable {
        case parsingFiles
        case resolvingRelations
        case finalizing
    }

    public let phase: Phase
    public let processedFileCount: Int
    public let totalFileCount: Int

    public init(phase: Phase, processedFileCount: Int, totalFileCount: Int) {
        self.phase = phase
        self.processedFileCount = processedFileCount
        self.totalFileCount = totalFileCount
    }

    public var percentage: Int {
        let total = max(totalFileCount, 1)
        switch phase {
        case .parsingFiles:
            let clamped = min(max(processedFileCount, 0), total)
            return Int((Double(clamped) / Double(total) * 90).rounded())
        case .resolvingRelations:
            return 95
        case .finalizing:
            return 99
        }
    }
}

public struct SwiftSyntaxRepositoryIndexer {
    private let sdkRegistry = AppleSDKConceptRegistry.default

    public init() {}

    public func buildIndex(
        for scope: RepositoryScope,
        progress: (@Sendable (RepositoryIndexingProgress) -> Void)? = nil,
        progressiveIndex: (@Sendable (RepositoryIndex) -> Void)? = nil
    ) throws -> RepositoryIndex {
        let seed = makeSeedGraph(for: scope)
        progressiveIndex?(index(from: seed, manifest: scope.manifest))
        let declarationPass = try collectDeclarations(for: scope, progress: progress)
        var entities = deduplicatedEntities(seed.entities + declarationPass.entities)
        var relations = seed.relations + declarationPass.relations
        progressiveIndex?(
            RepositoryIndex(
                manifest: scope.manifest,
                entities: entities.sorted(by: entityOrdering),
                relations: deduplicated(relations).sorted(by: relationOrdering)
            )
        )

        progress?(
            RepositoryIndexingProgress(
                phase: .resolvingRelations,
                processedFileCount: scope.swiftFiles.count,
                totalFileCount: scope.swiftFiles.count
            )
        )
        let relationPass = resolveRelations(
            declarationPass.pendingRelations,
            entities: entities,
            repositoryRootURL: scope.rootURL,
            sdkRegistry: sdkRegistry
        )
        entities = relationPass.entities
        relations.append(contentsOf: relationPass.relations)

        progress?(
            RepositoryIndexingProgress(
                phase: .finalizing,
                processedFileCount: scope.swiftFiles.count,
                totalFileCount: scope.swiftFiles.count
            )
        )
        return RepositoryIndex(
            manifest: scope.manifest,
            entities: entities.sorted(by: entityOrdering),
            relations: deduplicated(relations).sorted(by: relationOrdering)
        )
    }

    public func buildSeedIndex(for scope: RepositoryScope) -> RepositoryIndex {
        index(from: makeSeedGraph(for: scope), manifest: scope.manifest)
    }

    private func index(from seed: IndexSeed, manifest: RepositoryIndexManifest) -> RepositoryIndex {
        RepositoryIndex(
            manifest: manifest,
            entities: seed.entities.sorted(by: entityOrdering),
            relations: deduplicated(seed.relations).sorted(by: relationOrdering)
        )
    }

    private func makeSeedGraph(for scope: RepositoryScope) -> IndexSeed {
        var entities: [CodeEntity] = []
        var relations: [CodeRelation] = []

        let repositoryEntity = CodeEntity(
            id: Self.repositoryEntityID(for: scope.rootURL),
            kind: .repository,
            name: scope.rootURL.lastPathComponent,
            displayName: scope.rootURL.lastPathComponent,
            parentID: nil,
            fileURL: scope.rootURL,
            relativePath: "",
            location: syntheticLocation(for: scope.rootURL),
            roles: [.repositoryRoot],
            annotations: [],
            signature: nil,
            evidence: [filesystemEvidence(
                for: scope.rootURL,
                rationale: "Repository root \(scope.rootURL.lastPathComponent) was discovered from the selected workspace."
            )]
        )
        entities.append(repositoryEntity)
        appendTreeEntities(
            node: scope.rootNode,
            parentID: repositoryEntity.id,
            relativePath: "",
            entities: &entities,
            relations: &relations
        )

        return IndexSeed(entities: entities, relations: relations)
    }

    private func collectDeclarations(
        for scope: RepositoryScope,
        progress: (@Sendable (RepositoryIndexingProgress) -> Void)?
    ) throws -> DeclarationPass {
        var entities: [CodeEntity] = []
        var relations: [CodeRelation] = []
        var pendingRelations: [PendingRelation] = []

        progress?(
            RepositoryIndexingProgress(
                phase: .parsingFiles,
                processedFileCount: 0,
                totalFileCount: scope.swiftFiles.count
            )
        )

        for (offset, fileURL) in scope.swiftFiles.enumerated() {
            let source = try String(contentsOf: fileURL)
            let fileSyntax = Parser.parse(source: source)
            let fileEntityID = Self.fileEntityID(for: fileURL)
            let relativePath = scope.ignoreMatcher.relativePath(for: fileURL)
            let collector = FileSyntaxEntityCollector(
                source: source,
                syntax: fileSyntax,
                fileURL: fileURL,
                relativePath: relativePath,
                fileEntityID: fileEntityID,
                repositoryRootURL: scope.rootURL
            )
            collector.walk(fileSyntax)
            entities.append(contentsOf: collector.entities)
            relations.append(contentsOf: collector.relations)
            pendingRelations.append(contentsOf: collector.pendingRelations)

            progress?(
                RepositoryIndexingProgress(
                    phase: .parsingFiles,
                    processedFileCount: offset + 1,
                    totalFileCount: scope.swiftFiles.count
                )
            )
        }

        return DeclarationPass(
            entities: entities,
            relations: relations,
            pendingRelations: pendingRelations
        )
    }

    private func appendTreeEntities(
        node: FileTreeNode,
        parentID: String,
        relativePath: String,
        entities: inout [CodeEntity],
        relations: inout [CodeRelation]
    ) {
        let nextParentID: String
        let nextRelativePath: String

        if relativePath.isEmpty {
            nextParentID = parentID
            nextRelativePath = ""
        } else {
            let standardizedURL = node.url.standardizedFileURL
            let kind: CodeEntityKind = node.isDirectory ? .folder : .file
            let entityID = node.isDirectory ? Self.folderEntityID(for: standardizedURL) : Self.fileEntityID(for: standardizedURL)
            let created = CodeEntity(
                id: entityID,
                kind: kind,
                name: node.displayName,
                displayName: node.displayName,
                parentID: parentID,
                fileURL: standardizedURL,
                relativePath: relativePath,
                location: syntheticLocation(for: standardizedURL),
                roles: [],
                annotations: [],
                signature: nil,
                evidence: [filesystemEvidence(
                    for: standardizedURL,
                    rationale: "\(node.displayName) was discovered during repository structure traversal."
                )]
            )
            nextParentID = created.id
            nextRelativePath = relativePath
            entities.append(created)
            relations.append(
                CodeRelation(
                    sourceID: parentID,
                    targetID: created.id,
                    kind: .contains,
                    confidence: 1,
                    rationale: "\(created.displayName) is contained within its parent scope.",
                    evidence: [filesystemEvidence(
                        for: standardizedURL,
                        rationale: "Containment was derived from filesystem hierarchy."
                    )]
                )
            )
        }

        guard let children = node.children else {
            return
        }

        for child in children {
            let childRelativePath = nextRelativePath.isEmpty
                ? child.displayName
                : "\(nextRelativePath)/\(child.displayName)"
            appendTreeEntities(
                node: child,
                parentID: nextParentID,
                relativePath: childRelativePath,
                entities: &entities,
                relations: &relations
            )
        }
    }

    private func resolveRelations(
        _ pendingRelations: [PendingRelation],
        entities: [CodeEntity],
        repositoryRootURL: URL,
        sdkRegistry: AppleSDKConceptRegistry
    ) -> RelationResolutionPass {
        var synthesizedEntities = entities
        var declarationEntities = entities.filter { entity in
            entity.kind != .repository && entity.kind != .folder && entity.kind != .file
        }
        var entitiesByName = Dictionary(grouping: declarationEntities, by: \.name)
        var entitiesByID = Dictionary(uniqueKeysWithValues: entities.map { ($0.id, $0) })
        var resolvedRelations: [CodeRelation] = []

        for pendingRelation in pendingRelations {
            guard let targetEntity = resolveTargetEntity(
                for: pendingRelation,
                entitiesByName: &entitiesByName,
                entitiesByID: &entitiesByID,
                synthesizedEntities: &synthesizedEntities,
                declarationEntities: &declarationEntities,
                repositoryRootURL: repositoryRootURL,
                sdkRegistry: sdkRegistry
            ) else {
                continue
            }

            guard let resolvedRelation = resolveRelation(
                pendingRelation,
                targetEntity: targetEntity
            ) else {
                continue
            }

            resolvedRelations.append(resolvedRelation)
        }

        return RelationResolutionPass(
            entities: synthesizedEntities,
            relations: resolvedRelations
        )
    }

    private func resolveTargetEntity(
        for pendingRelation: PendingRelation,
        entitiesByName: inout [String: [CodeEntity]],
        entitiesByID: inout [String: CodeEntity],
        synthesizedEntities: inout [CodeEntity],
        declarationEntities: inout [CodeEntity],
        repositoryRootURL: URL,
        sdkRegistry: AppleSDKConceptRegistry
    ) -> CodeEntity? {
        if let candidates = entitiesByName[pendingRelation.targetName] {
            let eligibleCandidates = candidates.filter { $0.id != pendingRelation.sourceID }
            let preferredCandidates = eligibleCandidates.filter { $0.kind != .extensionDecl && $0.kind != .moduleImport }
            let resolvedCandidates = preferredCandidates.isEmpty ? eligibleCandidates : preferredCandidates
            guard resolvedCandidates.count == 1 else {
                return nil
            }
            return resolvedCandidates.first
        }

        guard let descriptor = sdkRegistry.concept(symbolName: pendingRelation.targetName) else {
            return nil
        }

        return synthesizeSDKEntity(
            descriptor: descriptor,
            entitiesByName: &entitiesByName,
            entitiesByID: &entitiesByID,
            synthesizedEntities: &synthesizedEntities,
            declarationEntities: &declarationEntities,
            repositoryRootURL: repositoryRootURL
        )
    }

    private func synthesizeSDKEntity(
        descriptor: AppleSDKConceptDescriptor,
        entitiesByName: inout [String: [CodeEntity]],
        entitiesByID: inout [String: CodeEntity],
        synthesizedEntities: inout [CodeEntity],
        declarationEntities: inout [CodeEntity],
        repositoryRootURL: URL
    ) -> CodeEntity {
        let sdkEntityID = "sdk:\(descriptor.moduleName.lowercased()):\(descriptor.symbolName)"
        if let existing = entitiesByID[sdkEntityID] {
            return existing
        }

        let syntheticFileURL = repositoryRootURL
            .appending(path: "SDK", directoryHint: .isDirectory)
            .appending(path: "\(descriptor.moduleName).swift")
            .standardizedFileURL
        let syntheticLocation = syntheticLocation(for: syntheticFileURL)
        let sdkEntity = CodeEntity(
            id: sdkEntityID,
            kind: descriptor.kind,
            name: descriptor.symbolName,
            displayName: descriptor.symbolName,
            parentID: nil,
            fileURL: syntheticFileURL,
            relativePath: "SDK/\(descriptor.moduleName).swift",
            location: syntheticLocation,
            roles: descriptor.roles,
            annotations: [],
            signature: "\(descriptor.moduleName).\(descriptor.symbolName)",
            evidence: [
                StructuredEvidence(
                    location: syntheticLocation,
                    extractor: "sdk-concept",
                    confidence: 0.82,
                    rationale: "\(descriptor.symbolName) was synthesized from \(descriptor.moduleName) references in source code."
                )
            ]
        )

        synthesizedEntities.append(sdkEntity)
        declarationEntities.append(sdkEntity)
        entitiesByName[descriptor.symbolName, default: []].append(sdkEntity)
        entitiesByID[sdkEntity.id] = sdkEntity
        return sdkEntity
    }

    private func resolveRelation(
        _ pendingRelation: PendingRelation,
        targetEntity: CodeEntity
    ) -> CodeRelation? {
        guard pendingRelation.sourceID != targetEntity.id else {
            return nil
        }

        return CodeRelation(
            sourceID: pendingRelation.sourceID,
            targetID: targetEntity.id,
            kind: resolvedRelationKind(for: pendingRelation.kind, targetKind: targetEntity.kind),
            confidence: pendingRelation.confidence,
            rationale: pendingRelation.rationale,
            evidence: pendingRelation.evidence
        )
    }

    private func resolvedRelationKind(for kind: CodeRelationKind, targetKind: CodeEntityKind) -> CodeRelationKind {
        switch kind {
        case .inheritsFrom where targetKind == .protocolDecl:
            return .conformsTo
        default:
            return kind
        }
    }

    private func deduplicated(_ relations: [CodeRelation]) -> [CodeRelation] {
        var bestRelations: [String: CodeRelation] = [:]

        for relation in relations {
            if let existing = bestRelations[relation.id] {
                if relation.confidence > existing.confidence {
                    bestRelations[relation.id] = relation
                }
            } else {
                bestRelations[relation.id] = relation
            }
        }

        return Array(bestRelations.values)
    }

    private func deduplicatedEntities(_ entities: [CodeEntity]) -> [CodeEntity] {
        var mergedByID: [String: CodeEntity] = [:]

        for entity in entities {
            if let existing = mergedByID[entity.id] {
                mergedByID[entity.id] = mergeEntity(existing, with: entity)
            } else {
                mergedByID[entity.id] = entity
            }
        }

        return Array(mergedByID.values)
    }

    private func mergeEntity(_ lhs: CodeEntity, with rhs: CodeEntity) -> CodeEntity {
        CodeEntity(
            id: lhs.id,
            kind: lhs.kind,
            name: lhs.name,
            displayName: lhs.displayName,
            parentID: lhs.parentID ?? rhs.parentID,
            fileURL: preferredEntityURL(lhs: lhs, rhs: rhs),
            relativePath: preferredEntityRelativePath(lhs: lhs, rhs: rhs),
            location: lhs.location ?? rhs.location,
            roles: lhs.roles.union(rhs.roles),
            annotations: Array(Set(lhs.annotations + rhs.annotations)).sorted { $0.localizedStandardCompare($1) == .orderedAscending },
            signature: lhs.signature ?? rhs.signature,
            evidence: lhs.evidence.isEmpty ? rhs.evidence : lhs.evidence
        )
    }

    private func preferredEntityURL(lhs: CodeEntity, rhs: CodeEntity) -> URL {
        if lhs.kind == .moduleImport,
           lhs.relativePath.hasPrefix(".synthetic-modules/") {
            return lhs.fileURL
        }

        if rhs.kind == .moduleImport,
           rhs.relativePath.hasPrefix(".synthetic-modules/") {
            return rhs.fileURL
        }

        return lhs.fileURL
    }

    private func preferredEntityRelativePath(lhs: CodeEntity, rhs: CodeEntity) -> String {
        if lhs.kind == .moduleImport,
           lhs.relativePath.hasPrefix(".synthetic-modules/") {
            return lhs.relativePath
        }

        if rhs.kind == .moduleImport,
           rhs.relativePath.hasPrefix(".synthetic-modules/") {
            return rhs.relativePath
        }

        return lhs.relativePath
    }

    private func entityOrdering(lhs: CodeEntity, rhs: CodeEntity) -> Bool {
        if lhs.relativePath != rhs.relativePath {
            return lhs.relativePath.localizedStandardCompare(rhs.relativePath) == .orderedAscending
        }

        if lhs.location?.line != rhs.location?.line {
            return (lhs.location?.line ?? 0) < (rhs.location?.line ?? 0)
        }

        return lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
    }

    private func relationOrdering(lhs: CodeRelation, rhs: CodeRelation) -> Bool {
        if lhs.confidence != rhs.confidence {
            return lhs.confidence > rhs.confidence
        }

        if lhs.kind != rhs.kind {
            return lhs.kind.rawValue.localizedStandardCompare(rhs.kind.rawValue) == .orderedAscending
        }

        if lhs.sourceID != rhs.sourceID {
            return lhs.sourceID.localizedStandardCompare(rhs.sourceID) == .orderedAscending
        }

        return lhs.targetID.localizedStandardCompare(rhs.targetID) == .orderedAscending
    }

    private static func repositoryEntityID(for url: URL) -> String {
        "repository:\(url.standardizedFileURL.path)"
    }

    fileprivate static func folderEntityID(for url: URL) -> String {
        "folder:\(url.standardizedFileURL.path)"
    }

    fileprivate static func fileEntityID(for url: URL) -> String {
        "file:\(url.standardizedFileURL.path)"
    }

    private func syntheticLocation(for fileURL: URL) -> SemanticSourceLocation {
        SemanticSourceLocation(fileURL: fileURL.standardizedFileURL, line: 1, column: 1)
    }

    private func filesystemEvidence(for fileURL: URL, rationale: String) -> StructuredEvidence {
        StructuredEvidence(
            location: syntheticLocation(for: fileURL),
            extractor: "filesystem-scan",
            confidence: 1,
            rationale: rationale
        )
    }
}

private struct PendingRelation {
    let sourceID: String
    let targetName: String
    let kind: CodeRelationKind
    let confidence: Double
    let rationale: String
    let evidence: [StructuredEvidence]
}

private struct IndexSeed {
    let entities: [CodeEntity]
    let relations: [CodeRelation]
}

private struct DeclarationPass {
    let entities: [CodeEntity]
    let relations: [CodeRelation]
    let pendingRelations: [PendingRelation]
}

private struct RelationResolutionPass {
    let entities: [CodeEntity]
    let relations: [CodeRelation]
}

private final class FileSyntaxEntityCollector: SyntaxVisitor {
    private let source: String
    private let fileURL: URL
    private let relativePath: String
    private let fileEntityID: String
    private let repositoryRootURL: URL
    private let locationConverter: SourceLocationConverter

    private(set) var entities: [CodeEntity] = []
    private(set) var relations: [CodeRelation] = []
    private(set) var pendingRelations: [PendingRelation] = []

    private var containerStack: [CodeEntity] = []
    private var synthesizedEntityIDs: Set<String> = []
    private var importedModules: Set<String> = []
    private var locallyDeclaredKindsByName: [String: CodeEntityKind] = [:]
    private let sdkRegistry = AppleSDKConceptRegistry.default

    init(
        source: String,
        syntax: SourceFileSyntax,
        fileURL: URL,
        relativePath: String,
        fileEntityID: String,
        repositoryRootURL: URL
    ) {
        self.source = source
        self.fileURL = fileURL.standardizedFileURL
        self.relativePath = relativePath
        self.fileEntityID = fileEntityID
        self.repositoryRootURL = repositoryRootURL.standardizedFileURL
        self.locationConverter = SourceLocationConverter(fileName: fileURL.path, tree: syntax)
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
        pushTypeEntity(
            name: node.name.text,
            kind: .structDecl,
            declarationSyntax: Syntax(node),
            genericParameterClause: node.genericParameterClause,
            inheritanceNames: inheritedTypeNames(from: node.inheritanceClause),
            annotations: attributeNames(from: node.attributes),
            signature: declarationSignature(
                modifiers: node.modifiers,
                keyword: node.structKeyword.text,
                name: node.name.text,
                inheritanceClause: node.inheritanceClause
            )
        )
        return .visitChildren
    }

    override func visitPost(_ node: StructDeclSyntax) {
        popContainer()
    }

    override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
        pushTypeEntity(
            name: node.name.text,
            kind: .classDecl,
            declarationSyntax: Syntax(node),
            genericParameterClause: node.genericParameterClause,
            inheritanceNames: inheritedTypeNames(from: node.inheritanceClause),
            annotations: attributeNames(from: node.attributes),
            signature: declarationSignature(
                modifiers: node.modifiers,
                keyword: node.classKeyword.text,
                name: node.name.text,
                inheritanceClause: node.inheritanceClause
            )
        )
        return .visitChildren
    }

    override func visitPost(_ node: ClassDeclSyntax) {
        popContainer()
    }

    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        pushTypeEntity(
            name: node.name.text,
            kind: .enumDecl,
            declarationSyntax: Syntax(node),
            genericParameterClause: node.genericParameterClause,
            inheritanceNames: inheritedTypeNames(from: node.inheritanceClause),
            annotations: attributeNames(from: node.attributes),
            signature: declarationSignature(
                modifiers: node.modifiers,
                keyword: node.enumKeyword.text,
                name: node.name.text,
                inheritanceClause: node.inheritanceClause
            )
        )
        return .visitChildren
    }

    override func visitPost(_ node: EnumDeclSyntax) {
        popContainer()
    }

    override func visit(_ node: EnumCaseDeclSyntax) -> SyntaxVisitorContinueKind {
        guard containerStack.last?.kind == .enumDecl else {
            return .skipChildren
        }

        let attributes = attributeNames(from: node.attributes)

        for element in node.elements {
            let caseName = element.name.text
            let location = location(for: Syntax(element))
            let evidence = [
                StructuredEvidence(
                    location: location,
                    extractor: "swift-syntax",
                    confidence: 1,
                    rationale: "Extracted enum case \(caseName) from \(currentContainerName)."
                )
            ]
            let annotationPrefix = attributes.map { "@\($0)" }.joined(separator: " ")
            let parameterSuffix = element.parameterClause?.trimmedDescription ?? ""
            let declaration = "case \(caseName)\(parameterSuffix)"
            let signature = annotationPrefix.isEmpty ? declaration : "\(annotationPrefix) \(declaration)"
            let entity = CodeEntity(
                id: makeEntityID(kind: .enumCase, name: caseName, location: location),
                kind: .enumCase,
                name: caseName,
                displayName: caseName,
                parentID: currentContainerID,
                fileURL: fileURL,
                relativePath: relativePath,
                location: location,
                roles: [],
                annotations: attributes,
                signature: signature,
                evidence: evidence
            )
            entities.append(entity)
            appendAnnotationRelations(
                annotations: attributes,
                sourceID: entity.id,
                sourceName: caseName,
                location: location,
                evidence: evidence
            )
            relations.append(
                CodeRelation(
                    sourceID: currentContainerID,
                    targetID: entity.id,
                    kind: memberDeclarationRelationKind(),
                    confidence: 1,
                    rationale: "\(currentContainerName) declares enum case \(caseName).",
                    evidence: evidence
                )
            )

            for typeName in enumCaseParameterTypeNames(element.parameterClause) {
                pendingRelations.append(
                    PendingRelation(
                        sourceID: entity.id,
                        targetName: typeName,
                        kind: .referencesTypeInSignature,
                        confidence: 0.74,
                        rationale: "Enum case \(caseName) references \(typeName) in its payload.",
                        evidence: evidence
                    )
                )
            }
        }

        return .skipChildren
    }

    override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
        pushTypeEntity(
            name: node.name.text,
            kind: .protocolDecl,
            declarationSyntax: Syntax(node),
            genericParameterClause: nil,
            inheritanceNames: inheritedTypeNames(from: node.inheritanceClause),
            annotations: attributeNames(from: node.attributes),
            signature: declarationSignature(
                modifiers: node.modifiers,
                keyword: node.protocolKeyword.text,
                name: node.name.text,
                inheritanceClause: node.inheritanceClause
            )
        )
        return .visitChildren
    }

    override func visitPost(_ node: ProtocolDeclSyntax) {
        popContainer()
    }

    override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind {
        let location = location(for: Syntax(node))
        let annotations = attributeNames(from: node.attributes)
        let name = node.name.text
        let evidence = [
            StructuredEvidence(
                location: location,
                extractor: "swift-syntax",
                confidence: 1,
                rationale: "Extracted typealias \(name) from \(currentContainerName)."
            )
        ]
        let entity = CodeEntity(
            id: makeEntityID(kind: .typealiasDecl, name: name, location: location),
            kind: .typealiasDecl,
            name: name,
            displayName: name,
            parentID: currentContainerID,
            fileURL: fileURL,
            relativePath: relativePath,
            location: location,
            roles: directMemberRoles(base: [], modifiers: node.modifiers),
            annotations: annotations,
            signature: declarationSignature(
                modifiers: node.modifiers,
                keyword: node.typealiasKeyword.text,
                name: name,
                inheritanceClause: nil
            ) + " = \(node.initializer.value.trimmedDescription)",
            evidence: evidence
        )
        entities.append(entity)
        locallyDeclaredKindsByName[name] = .typealiasDecl
        appendAnnotationRelations(
            annotations: annotations,
            sourceID: entity.id,
            sourceName: name,
            location: location,
            evidence: evidence
        )
        appendDeclarationRelation(for: entity, evidence: evidence, rationale: "\(currentContainerName) declares typealias \(name).")
        appendGenericParameterEntities(from: node.genericParameterClause, parent: entity, evidence: evidence)

        let aliasTargets = TypeReferenceCollector.collect(from: node.initializer.value)
        for targetName in aliasTargets {
            pendingRelations.append(
                PendingRelation(
                    sourceID: entity.id,
                    targetName: targetName,
                    kind: .aliasesType,
                    confidence: 0.9,
                    rationale: "Typealias \(name) aliases \(targetName).",
                    evidence: evidence
                )
            )
        }

        return .skipChildren
    }

    override func visit(_ node: AssociatedTypeDeclSyntax) -> SyntaxVisitorContinueKind {
        let location = location(for: Syntax(node))
        let annotations = attributeNames(from: node.attributes)
        let name = node.name.text
        let evidence = [
            StructuredEvidence(
                location: location,
                extractor: "swift-syntax",
                confidence: 1,
                rationale: "Extracted associated type \(name) from \(currentContainerName)."
            )
        ]
        let entity = CodeEntity(
            id: makeEntityID(kind: .associatedTypeDecl, name: name, location: location),
            kind: .associatedTypeDecl,
            name: name,
            displayName: name,
            parentID: currentContainerID,
            fileURL: fileURL,
            relativePath: relativePath,
            location: location,
            roles: directMemberRoles(base: [.protocolRequirement], modifiers: node.modifiers),
            annotations: annotations,
            signature: declarationSignature(
                modifiers: node.modifiers,
                keyword: node.associatedtypeKeyword.text,
                name: name,
                inheritanceClause: node.inheritanceClause
            ),
            evidence: evidence
        )
        entities.append(entity)
        locallyDeclaredKindsByName[name] = .associatedTypeDecl
        appendAnnotationRelations(
            annotations: annotations,
            sourceID: entity.id,
            sourceName: name,
            location: location,
            evidence: evidence
        )
        appendDeclarationRelation(for: entity, evidence: evidence, rationale: "\(currentContainerName) declares associated type \(name).")

        for typeName in inheritedTypeNames(from: node.inheritanceClause) {
            pendingRelations.append(
                PendingRelation(
                    sourceID: entity.id,
                    targetName: typeName,
                    kind: .requiresAssociatedType,
                    confidence: 0.9,
                    rationale: "Associated type \(name) requires \(typeName).",
                    evidence: evidence
                )
            )
        }

        if let initializer = node.initializer {
            for typeName in TypeReferenceCollector.collect(from: initializer.value) {
                pendingRelations.append(
                    PendingRelation(
                        sourceID: entity.id,
                        targetName: typeName,
                        kind: .specializesAssociatedType,
                        confidence: 0.9,
                        rationale: "Associated type \(name) defaults to \(typeName).",
                        evidence: evidence
                    )
                )
            }
        }

        return .skipChildren
    }

    override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
        pushTypeEntity(
            name: node.name.text,
            kind: .actorDecl,
            declarationSyntax: Syntax(node),
            genericParameterClause: node.genericParameterClause,
            inheritanceNames: inheritedTypeNames(from: node.inheritanceClause),
            annotations: attributeNames(from: node.attributes),
            signature: declarationSignature(
                modifiers: node.modifiers,
                keyword: node.actorKeyword.text,
                name: node.name.text,
                inheritanceClause: node.inheritanceClause
            )
        )
        return .visitChildren
    }

    override func visitPost(_ node: ActorDeclSyntax) {
        popContainer()
    }

    override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
        let name = normalizedTypeName(from: node.extendedType.trimmedDescription) ?? "Extension"
        let location = location(for: Syntax(node))
        let evidence = [
            StructuredEvidence(
                location: location,
                extractor: "swift-syntax",
                confidence: 1,
                rationale: "Extracted extension declaration for \(name)."
            )
        ]
        let entity = CodeEntity(
            id: makeEntityID(kind: .extensionDecl, name: name, location: location),
            kind: .extensionDecl,
            name: name,
            displayName: "extension \(name)",
            parentID: currentContainerID,
            fileURL: fileURL,
            relativePath: relativePath,
            location: location,
            roles: [.extensionProvider],
            annotations: attributeNames(from: node.attributes),
            signature: "extension \(name)" + inheritedClauseSuffix(node.inheritanceClause),
            evidence: evidence
        )
        entities.append(entity)
        appendAnnotationRelations(
            annotations: attributeNames(from: node.attributes),
            sourceID: entity.id,
            sourceName: entity.displayName,
            location: location,
            evidence: evidence
        )
        relations.append(
            CodeRelation(
                sourceID: currentContainerID,
                targetID: entity.id,
                kind: .declares,
                confidence: 1,
                rationale: "\(entity.displayName) is declared in \(relativePath).",
                evidence: evidence
            )
        )
        pendingRelations.append(
            PendingRelation(
                sourceID: entity.id,
                targetName: name,
                kind: .extendsType,
                confidence: 0.96,
                rationale: "This extension augments \(name).",
                evidence: evidence
            )
        )
        for inheritedName in inheritedTypeNames(from: node.inheritanceClause) {
            pendingRelations.append(
                PendingRelation(
                    sourceID: entity.id,
                    targetName: inheritedName,
                    kind: .addsConformanceTo,
                    confidence: 0.92,
                    rationale: "The extension declares conformance to \(inheritedName).",
                    evidence: evidence
                )
            )
        }
        containerStack.append(entity)
        return .visitChildren
    }

    override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
        let rawImportPath = node.path.trimmedDescription
        guard rawImportPath.isEmpty == false else {
            return .skipChildren
        }

        let moduleName = rawImportPath.split(separator: ".").first.map(String.init) ?? rawImportPath
        importedModules.insert(moduleName)
        let location = location(for: Syntax(node))
        let evidence = [
            StructuredEvidence(
                location: location,
                extractor: "swift-syntax",
                confidence: 1,
                rationale: "Import declaration references module \(moduleName)."
            )
        ]
        let moduleEntityID = ensureSyntheticEntity(
            kind: .moduleImport,
            id: "module:\(moduleName.lowercased())",
            name: moduleName,
            displayName: moduleName,
            location: location,
            signature: "import \(rawImportPath)",
            evidence: evidence,
            roles: sdkRegistry.moduleImportRoles(for: moduleName)
        )
        relations.append(
            CodeRelation(
                sourceID: fileEntityID,
                targetID: moduleEntityID,
                kind: .imports,
                confidence: 1,
                rationale: "\(relativePath) imports \(moduleName).",
                evidence: evidence
            )
        )
        relations.append(
            CodeRelation(
                sourceID: fileEntityID,
                targetID: moduleEntityID,
                kind: .dependsOnModule,
                confidence: 0.96,
                rationale: "\(relativePath) depends on module \(moduleName).",
                evidence: evidence
            )
        )

        return .skipChildren
    }

    override func visit(_ node: PrecedenceGroupDeclSyntax) -> SyntaxVisitorContinueKind {
        let location = location(for: Syntax(node))
        let signature = node.trimmedDescription
        let name = precedenceGroupName(from: signature)
        let evidence = [
            StructuredEvidence(
                location: location,
                extractor: "swift-syntax",
                confidence: 1,
                rationale: "Extracted precedence group \(name) from \(currentContainerName)."
            )
        ]
        let entity = CodeEntity(
            id: makeEntityID(kind: .precedenceGroupDecl, name: name, location: location),
            kind: .precedenceGroupDecl,
            name: name,
            displayName: name,
            parentID: currentContainerID,
            fileURL: fileURL,
            relativePath: relativePath,
            location: location,
            roles: [],
            annotations: [],
            signature: signature,
            evidence: evidence
        )
        entities.append(entity)
        locallyDeclaredKindsByName[name] = .precedenceGroupDecl
        appendDeclarationRelation(for: entity, evidence: evidence, rationale: "\(currentContainerName) declares precedence group \(name).")
        return .skipChildren
    }

    override func visit(_ node: OperatorDeclSyntax) -> SyntaxVisitorContinueKind {
        let location = location(for: Syntax(node))
        let signature = node.trimmedDescription
        let operatorName = operatorName(from: signature)
        let evidence = [
            StructuredEvidence(
                location: location,
                extractor: "swift-syntax",
                confidence: 1,
                rationale: "Extracted operator declaration \(operatorName) from \(currentContainerName)."
            )
        ]
        let entity = CodeEntity(
            id: makeEntityID(kind: .operatorDecl, name: operatorName, location: location),
            kind: .operatorDecl,
            name: operatorName,
            displayName: operatorName,
            parentID: currentContainerID,
            fileURL: fileURL,
            relativePath: relativePath,
            location: location,
            roles: [],
            annotations: [],
            signature: signature,
            evidence: evidence
        )
        entities.append(entity)
        locallyDeclaredKindsByName[operatorName] = .operatorDecl
        appendDeclarationRelation(for: entity, evidence: evidence, rationale: "\(currentContainerName) declares operator \(operatorName).")

        if let precedenceGroupName = operatorPrecedenceGroupName(from: signature) {
            pendingRelations.append(
                PendingRelation(
                    sourceID: entity.id,
                    targetName: precedenceGroupName,
                    kind: .referencesTypeInSignature,
                    confidence: 0.92,
                    rationale: "Operator \(operatorName) is assigned to precedence group \(precedenceGroupName).",
                    evidence: evidence
                )
            )
        }

        return .skipChildren
    }

    override func visitPost(_ node: ExtensionDeclSyntax) {
        popContainer()
    }

    override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind {
        let location = location(for: Syntax(node))
        let annotations = attributeNames(from: node.attributes)
        let evidence = [
            StructuredEvidence(
                location: location,
                extractor: "swift-syntax",
                confidence: 1,
                rationale: "Extracted subscript from \(currentContainerName)."
            )
        ]
        var roles = directMemberRoles(base: [], modifiers: node.modifiers)
        if isInsideProtocol {
            roles.insert(.protocolRequirement)
        }
        let entity = CodeEntity(
            id: makeEntityID(kind: .subscriptDecl, name: "subscript", location: location),
            kind: .subscriptDecl,
            name: "subscript",
            displayName: "subscript",
            parentID: currentContainerID,
            fileURL: fileURL,
            relativePath: relativePath,
            location: location,
            roles: roles,
            annotations: annotations,
            signature: "subscript\(node.parameterClause.trimmedDescription)\(returnClauseSuffix(node.returnClause))",
            evidence: evidence
        )
        entities.append(entity)
        appendAnnotationRelations(
            annotations: annotations,
            sourceID: entity.id,
            sourceName: "subscript",
            location: location,
            evidence: evidence
        )
        appendDeclarationRelation(for: entity, evidence: evidence, rationale: "\(currentContainerName) declares a subscript.")
        appendGenericParameterEntities(from: node.genericParameterClause, parent: entity, evidence: evidence)

        for parameter in node.parameterClause.parameters {
            for typeName in TypeReferenceCollector.collect(from: parameter.type) {
                pendingRelations.append(
                    PendingRelation(
                        sourceID: entity.id,
                        targetName: typeName,
                        kind: .acceptsType,
                        confidence: 0.84,
                        rationale: "Subscript accepts \(typeName).",
                        evidence: evidence
                    )
                )
            }
        }
        for typeName in TypeReferenceCollector.collect(from: node.returnClause.type) {
            pendingRelations.append(
                PendingRelation(
                    sourceID: entity.id,
                    targetName: typeName,
                    kind: .returnsType,
                    confidence: 0.84,
                    rationale: "Subscript returns \(typeName).",
                    evidence: evidence
                )
            )
        }
        return .skipChildren
    }

    override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
        let attributes = attributeNames(from: node.attributes)
        let modifierNames = modifierNames(from: node.modifiers)

        for binding in node.bindings {
            guard let identifier = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else {
                continue
            }

            let location = location(for: Syntax(binding))
            let rationale = "Extracted property \(identifier) from \(currentContainerName)."
            let evidence = [
                StructuredEvidence(
                    location: location,
                    extractor: "swift-syntax",
                    confidence: 1,
                    rationale: rationale
                )
            ]
            let bindingKeyword = node.bindingSpecifier.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let annotationPrefix = attributes.map { "@\($0)" }.joined(separator: " ")
            let typeSuffix = binding.typeAnnotation.map { ": \($0.type.trimmedDescription)" } ?? ""
            let declaration = "\(bindingKeyword) \(identifier)\(typeSuffix)".trimmingCharacters(in: .whitespacesAndNewlines)
            let signature = annotationPrefix.isEmpty ? declaration : "\(annotationPrefix) \(declaration)"
            let entity = CodeEntity(
                id: makeEntityID(kind: .property, name: identifier, location: location),
                kind: .property,
                name: identifier,
                displayName: identifier,
                parentID: currentContainerID,
                fileURL: fileURL,
                relativePath: relativePath,
                location: location,
                roles: propertyRoles(
                    attributes: attributes,
                    modifiers: modifierNames,
                    binding: binding,
                    identifier: identifier
                ),
                annotations: attributes,
                signature: signature,
                evidence: evidence
            )
            entities.append(entity)
            locallyDeclaredKindsByName[identifier] = .property
            appendAnnotationRelations(
                annotations: attributes,
                sourceID: entity.id,
                sourceName: identifier,
                location: location,
                evidence: evidence
            )
            appendDeclarationRelation(for: entity, evidence: evidence, rationale: "\(currentContainerName) declares property \(identifier).")

            for wrapperName in wrapperTypeNames(from: attributes) {
                let wrapperEntityID = ensureSyntheticEntity(
                    kind: .file,
                    id: "wrapper:\(relativePath):\(wrapperName)",
                    name: wrapperName,
                    displayName: wrapperName,
                    location: location,
                    signature: wrapperName,
                    evidence: evidence
                )
                relations.append(
                    CodeRelation(
                        sourceID: entity.id,
                        targetID: wrapperEntityID,
                        kind: .usesWrapper,
                        confidence: 1,
                        rationale: "Property \(identifier) uses @\(wrapperName).",
                        evidence: evidence
                    )
                )

                if bindingWrapperNames.contains(wrapperName) {
                    relations.append(
                        CodeRelation(
                            sourceID: entity.id,
                            targetID: wrapperEntityID,
                            kind: .bindingTo,
                            confidence: 0.96,
                            rationale: "Property \(identifier) binds through @\(wrapperName).",
                            evidence: evidence
                        )
                    )
                } else if stateWrapperNames.contains(wrapperName) {
                    relations.append(
                        CodeRelation(
                            sourceID: entity.id,
                            targetID: wrapperEntityID,
                            kind: .stateFlow,
                            confidence: 0.92,
                            rationale: "Property \(identifier) drives state through @\(wrapperName).",
                            evidence: evidence
                        )
                    )
                } else if environmentWrapperNames.contains(wrapperName) {
                    relations.append(
                        CodeRelation(
                            sourceID: entity.id,
                            targetID: wrapperEntityID,
                            kind: .consumesEnvironment,
                            confidence: 0.9,
                            rationale: "Property \(identifier) consumes environment through @\(wrapperName).",
                            evidence: evidence
                        )
                    )
                }

                if sdkRegistry.concept(symbolName: wrapperName) != nil {
                    pendingRelations.append(
                        PendingRelation(
                            sourceID: entity.id,
                            targetName: wrapperName,
                            kind: .usesWrapper,
                            confidence: 0.96,
                            rationale: "Property \(identifier) uses SDK wrapper \(wrapperName).",
                            evidence: evidence
                        )
                    )
                }
            }

            appendPropertyTypeRelations(
                for: entity,
                identifier: identifier,
                typeNames: referencedTypeNames(in: binding.typeAnnotation?.type),
                attributes: attributes,
                evidence: evidence
            )

            if let initializer = binding.initializer {
                let signals = ExpressionReferenceCollector.collect(from: initializer.value)
                appendEmbeddedBodyEntities(from: initializer.value, parent: entity)
                appendBodyRelations(
                    source: entity,
                    sourceName: identifier,
                    signals: signals,
                    isAsyncContext: false,
                    evidence: evidence
                )
            }

            if let accessorBlock = binding.accessorBlock {
                let signals = ExpressionReferenceCollector.collect(from: accessorBlock)
                appendEmbeddedBodyEntities(from: accessorBlock, parent: entity)
                appendBodyRelations(
                    source: entity,
                    sourceName: identifier,
                    signals: signals,
                    isAsyncContext: false,
                    evidence: evidence
                )
            }
        }

        return .skipChildren
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        let location = location(for: Syntax(node))
        let isAsync = node.signature.effectSpecifiers?.asyncSpecifier != nil
        let annotations = attributeNames(from: node.attributes)
        let roles = functionRoles(
            name: node.name.text,
            annotations: annotations,
            modifiers: modifierNames(from: node.modifiers),
            isAsync: isAsync,
            bodyDescription: node.body?.trimmedDescription ?? "",
            returnClause: node.signature.returnClause
        )
        let evidence = [
            StructuredEvidence(
                location: location,
                extractor: "swift-syntax",
                confidence: 1,
                rationale: "Extracted method \(node.name.text) from \(currentContainerName)."
            )
        ]
        let entity = CodeEntity(
            id: makeEntityID(kind: containerStack.isEmpty ? .function : .method, name: node.name.text, location: location),
            kind: containerStack.isEmpty ? .function : .method,
            name: node.name.text,
            displayName: node.name.text,
            parentID: currentContainerID,
            fileURL: fileURL,
            relativePath: relativePath,
            location: location,
            roles: roles,
            annotations: annotations,
            signature: "func \(node.name.text)\(genericClauseSuffix(node.genericParameterClause))\(node.signature.parameterClause.trimmedDescription)" +
                effectSuffix(node.signature.effectSpecifiers) +
                returnClauseSuffix(node.signature.returnClause),
            evidence: evidence
        )
        entities.append(entity)
        locallyDeclaredKindsByName[node.name.text] = containerStack.isEmpty ? .function : .method
        appendAnnotationRelations(
            annotations: annotations,
            sourceID: entity.id,
            sourceName: node.name.text,
            location: location,
            evidence: evidence
        )
        appendDeclarationRelation(for: entity, evidence: evidence, rationale: "\(currentContainerName) declares method \(node.name.text).")
        appendGenericParameterEntities(from: node.genericParameterClause, parent: entity, evidence: evidence)

        appendFunctionSignatureRelations(entity: entity, functionName: node.name.text, signature: node.signature, evidence: evidence)
        appendFunctionEffectRelations(
            sourceID: entity.id,
            sourceName: node.name.text,
            effectSpecifiers: node.signature.effectSpecifiers,
            location: location,
            evidence: evidence
        )

        if let body = node.body {
            let signals = ExpressionReferenceCollector.collect(from: body)
            appendEmbeddedBodyEntities(from: body, parent: entity)
            appendBodyRelations(
                source: entity,
                sourceName: node.name.text,
                signals: signals,
                isAsyncContext: isAsync,
                evidence: evidence
            )
        }

        return .skipChildren
    }

    override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
        let location = location(for: Syntax(node))
        let evidence = [
            StructuredEvidence(
                location: location,
                extractor: "swift-syntax",
                confidence: 1,
                rationale: "Extracted initializer from \(currentContainerName)."
            )
        ]
        let entity = CodeEntity(
            id: makeEntityID(kind: .initializer, name: "init", location: location),
            kind: .initializer,
            name: "init",
            displayName: "init",
            parentID: currentContainerID,
            fileURL: fileURL,
            relativePath: relativePath,
            location: location,
            roles: functionRoles(
                name: "init",
                annotations: attributeNames(from: node.attributes),
                modifiers: modifierNames(from: node.modifiers),
                isAsync: node.signature.effectSpecifiers?.asyncSpecifier != nil,
                bodyDescription: node.body?.trimmedDescription ?? "",
                returnClause: nil
            ),
            annotations: attributeNames(from: node.attributes),
            signature: "init\(node.signature.parameterClause.trimmedDescription)" +
                effectSuffix(node.signature.effectSpecifiers),
            evidence: evidence
        )
        entities.append(entity)
        appendAnnotationRelations(
            annotations: attributeNames(from: node.attributes),
            sourceID: entity.id,
            sourceName: "init",
            location: location,
            evidence: evidence
        )
        locallyDeclaredKindsByName["init"] = .initializer
        appendDeclarationRelation(for: entity, evidence: evidence, rationale: "\(currentContainerName) declares an initializer.")

        appendInitializerSignatureRelations(entity: entity, signature: node.signature, evidence: evidence)
        appendFunctionEffectRelations(
            sourceID: entity.id,
            sourceName: "init",
            effectSpecifiers: node.signature.effectSpecifiers,
            location: location,
            evidence: evidence
        )

        if let body = node.body {
            let signals = ExpressionReferenceCollector.collect(from: body)
            appendEmbeddedBodyEntities(from: body, parent: entity)
            appendBodyRelations(
                source: entity,
                sourceName: "init",
                signals: signals,
                isAsyncContext: node.signature.effectSpecifiers?.asyncSpecifier != nil,
                evidence: evidence
            )
        }

        return .skipChildren
    }

    private var currentContainerID: String {
        containerStack.last?.id ?? fileEntityID
    }

    private var currentContainerName: String {
        containerStack.last?.displayName ?? relativePath
    }

    private func pushTypeEntity(
        name: String,
        kind: CodeEntityKind,
        declarationSyntax: Syntax,
        genericParameterClause: GenericParameterClauseSyntax?,
        inheritanceNames: [String],
        annotations: [String],
        signature: String
    ) {
        let location = location(for: declarationSyntax)
        let roles = inferredRoles(
            name: name,
            kind: kind,
            inheritanceNames: inheritanceNames,
            annotations: annotations
        )
        let evidence = declarationEvidence(
            name: name,
            kind: kind,
            location: location,
            roles: roles,
            annotations: annotations,
            inheritanceNames: inheritanceNames
        )
        let entity = CodeEntity(
            id: makeEntityID(kind: kind, name: name, location: location),
            kind: kind,
            name: name,
            displayName: name,
            parentID: currentContainerID,
            fileURL: fileURL,
            relativePath: relativePath,
            location: location,
            roles: roles,
            annotations: annotations,
            signature: signature,
            evidence: evidence
        )
        entities.append(entity)
        locallyDeclaredKindsByName[name] = kind
        appendAnnotationRelations(
            annotations: annotations,
            sourceID: entity.id,
            sourceName: name,
            location: location,
            evidence: evidence
        )
        appendDeclarationRelation(for: entity, evidence: evidence, rationale: "\(name) is declared in \(relativePath).")
        if isNestedDeclaration {
            relations.append(
                CodeRelation(
                    sourceID: currentContainerID,
                    targetID: entity.id,
                    kind: .containsNestedType,
                    confidence: 1,
                    rationale: "\(currentContainerName) textually contains nested type \(name).",
                    evidence: evidence
                )
            )
        }
        appendGenericParameterEntities(from: genericParameterClause, parent: entity, evidence: evidence)

        if kind == .actorDecl {
            let actorRoleEntityID = ensureSyntheticEntity(
                kind: .file,
                id: "role:\(relativePath):actor",
                name: "actor",
                displayName: "ActorRole",
                location: location,
                signature: "actor",
                evidence: evidence
            )
            relations.append(
                CodeRelation(
                    sourceID: entity.id,
                    targetID: actorRoleEntityID,
                    kind: .isActor,
                    confidence: 1,
                    rationale: "\(name) is declared as an actor.",
                    evidence: evidence
                )
            )
        }

        for inheritedName in inheritanceNames {
            let relationKind: CodeRelationKind
            if inheritedName == "Sendable" {
                relationKind = .sendableConformance
            } else {
                relationKind = kind == .classDecl ? .inheritsFrom : .conformsTo
            }
            let rationale: String
            switch relationKind {
            case .inheritsFrom:
                rationale = "\(name) inherits from \(inheritedName)."
            case .sendableConformance:
                rationale = "\(name) conforms to Sendable."
            default:
                rationale = "\(name) conforms to \(inheritedName)."
            }

            pendingRelations.append(
                PendingRelation(
                    sourceID: entity.id,
                    targetName: inheritedName,
                    kind: relationKind,
                    confidence: 0.94,
                    rationale: rationale,
                    evidence: evidence
                )
            )
        }

        containerStack.append(entity)
    }

    private func popContainer() {
        _ = containerStack.popLast()
    }

    private func declarationEvidence(
        name: String,
        kind: CodeEntityKind,
        location: SemanticSourceLocation,
        roles: Set<CodeEntityRole>,
        annotations: [String],
        inheritanceNames: [String]
    ) -> [StructuredEvidence] {
        var evidence = [
            StructuredEvidence(
                location: location,
                extractor: "swift-syntax",
                confidence: 1,
                rationale: "\(name) is declared in \(location.fileURL.lastPathComponent) as a \(kind.rawValue)."
            )
        ]

        if roles.isEmpty == false {
            let roleSummary = roles
                .map(\.rawValue)
                .sorted()
                .joined(separator: ", ")
            evidence.append(
                StructuredEvidence(
                    location: location,
                    extractor: "swift-syntax",
                    confidence: 0.82,
                    rationale: "\(name) was classified with roles: \(roleSummary)."
                )
            )
        }

        if annotations.isEmpty == false {
            evidence.append(
                StructuredEvidence(
                    location: location,
                    extractor: "swift-syntax",
                    confidence: 0.94,
                    rationale: "\(name) is annotated with \(annotations.map { "@\($0)" }.joined(separator: ", "))."
                )
            )
        } else if inheritanceNames.isEmpty == false {
            evidence.append(
                StructuredEvidence(
                    location: location,
                    extractor: "swift-syntax",
                    confidence: 0.94,
                    rationale: "\(name) declares inherited types: \(inheritanceNames.joined(separator: ", "))."
                )
            )
        }

        return Array(evidence.prefix(3))
    }

    private func inferredRoles(
        name: String,
        kind: CodeEntityKind,
        inheritanceNames: [String],
        annotations: [String]
    ) -> Set<CodeEntityRole> {
        var roles: Set<CodeEntityRole> = []

        if inheritanceNames.contains("App") || name.hasSuffix("App") {
            roles.insert(.app)
            roles.insert(.appEntry)
        }

        if inheritanceNames.contains("View") || name.hasSuffix("View") {
            roles.insert(.view)
            roles.insert(.swiftUI)
        }

        if inheritanceNames.contains("Scene") || name.hasSuffix("Scene") {
            roles.insert(.sceneRoot)
            roles.insert(.swiftUI)
        }

        if annotations.contains("Observable") || inheritanceNames.contains("ObservableObject") || name.hasSuffix("Store") || name.hasSuffix("State") {
            roles.insert(.store)
            roles.insert(.observableModel)
            roles.insert(.swiftUI)
        }

        if name.hasSuffix("Service") || name.hasSuffix("Client") || name.hasSuffix("Loader") || name.hasSuffix("Repository") {
            roles.insert(.service)
        }

        if name.hasSuffix("Coordinator") { roles.insert(.coordinator) }
        if name.hasSuffix("Router") { roles.insert(.router) }
        if name.hasSuffix("UseCase") { roles.insert(.useCase) }
        if name.hasSuffix("Adapter") { roles.insert(.adapter) }
        if name.hasSuffix("Factory") { roles.insert(.factory) }
        if name.hasSuffix("Delegate") { roles.insert(.delegate) }
        if name.hasSuffix("DataSource") || name.hasSuffix("Datasource") { roles.insert(.datasource) }
        if name.hasSuffix("Repository") { roles.insert(.repository) }
        if name.hasSuffix("Mock") || name.hasSuffix("Spy") || name.hasSuffix("Stub") { roles.insert(.testDouble) }
        if name.hasSuffix("Fixture") { roles.insert(.fixture) }

        if inheritanceNames.contains("ViewModifier") || name.hasSuffix("Modifier") {
            roles.insert(.viewModifier)
            roles.insert(.swiftUI)
        }

        if inheritanceNames.contains("DynamicProperty") {
            roles.insert(.environmentProvider)
            roles.insert(.swiftUI)
        }

        if inheritanceNames.contains("Sendable") || annotations.contains("Sendable") {
            roles.insert(.sendableType)
            roles.insert(.concurrencyBoundary)
        }

        if kind == .actorDecl {
            roles.insert(.concurrencyBoundary)
        }

        if annotations.contains("MainActor") {
            roles.insert(.concurrencyBoundary)
            roles.insert(.mainActorIsolated)
        }

        if sdkRegistry.hasImportedModule(in: importedModules, family: .swiftUI) {
            if inheritanceNames.contains("View") || inheritanceNames.contains("Scene") || annotations.contains("Observable") || name.hasSuffix("View") || name.hasSuffix("Modifier") {
                roles.insert(.swiftUI)
            }
        }

        if importedModules.contains("Observation") && (annotations.contains("Observable") || name.hasSuffix("Store")) {
            roles.insert(.observableModel)
        }

        if kind.isTypeLike && roles.isEmpty && kind != .protocolDecl && kind != .actorDecl {
            roles.insert(.model)
        } else if kind.isTypeLike && roles.contains(.service) == false && roles.contains(.store) == false && roles.contains(.view) == false && roles.contains(.app) == false && kind != .protocolDecl && kind != .actorDecl {
            roles.insert(.model)
        }

        if kind.isTypeLike && isNestedDeclaration {
            roles.insert(.nestedType)
        }

        if annotations.contains("propertyWrapper") {
            roles.insert(.propertyWrapperType)
        }

        return roles
    }

    private var isInsideProtocol: Bool {
        containerStack.contains { $0.kind == .protocolDecl }
    }

    private var isInsideExtension: Bool {
        containerStack.contains { $0.kind == .extensionDecl }
    }

    private var isNestedDeclaration: Bool {
        containerStack.contains { $0.kind.isTypeLike }
    }

    private func directMemberRoles(base: Set<CodeEntityRole> = [], modifiers: DeclModifierListSyntax?) -> Set<CodeEntityRole> {
        var roles = base
        if isInsideProtocol {
            roles.insert(.protocolRequirement)
        }
        if isInsideExtension {
            roles.insert(.extensionMember)
            if isProtocolExtensionContext {
                roles.insert(.defaultImplementation)
            }
        }
        if isNestedDeclaration {
            roles.insert(.nestedType)
        }
        let modifierNames = Set((modifiers ?? []).map { $0.name.text })
        if modifierNames.contains("static") || modifierNames.contains("class") {
            roles.insert(.staticMethod)
            roles.insert(.staticProperty)
        }
        return roles
    }

    private var isProtocolExtensionContext: Bool {
        guard let extensionEntity = containerStack.last(where: { $0.kind == .extensionDecl }) else {
            return false
        }
        if locallyDeclaredKindsByName[extensionEntity.name] == .protocolDecl {
            return true
        }
        return extensionEntity.name.hasSuffix("Protocol") || extensionEntity.name.hasSuffix("Provider") || extensionEntity.name.hasSuffix("Delegate")
    }

    private func appendDeclarationRelation(for entity: CodeEntity, evidence: [StructuredEvidence], rationale: String) {
        relations.append(
            CodeRelation(
                sourceID: currentContainerID,
                targetID: entity.id,
                kind: memberDeclarationRelationKind(),
                confidence: 1,
                rationale: rationale,
                evidence: evidence
            )
        )
    }

    private func appendGenericParameterEntities(from clause: GenericParameterClauseSyntax?, parent: CodeEntity, evidence: [StructuredEvidence]) {
        guard let clause else {
            return
        }

        for parameter in clause.parameters {
            let location = location(for: Syntax(parameter))
            let entity = CodeEntity(
                id: makeEntityID(kind: .genericParameter, name: parameter.name.text, location: location),
                kind: .genericParameter,
                name: parameter.name.text,
                displayName: parameter.name.text,
                parentID: parent.id,
                fileURL: fileURL,
                relativePath: relativePath,
                location: location,
                roles: directMemberRoles(base: [.nestedType], modifiers: nil),
                annotations: attributeNames(from: parameter.attributes),
                signature: parameter.trimmedDescription,
                evidence: evidence
            )
            entities.append(entity)
            locallyDeclaredKindsByName[parameter.name.text] = .genericParameter
            relations.append(
                CodeRelation(
                    sourceID: parent.id,
                    targetID: entity.id,
                    kind: .hasMember,
                    confidence: 1,
                    rationale: "\(parent.name) declares generic parameter \(parameter.name.text).",
                    evidence: evidence
                )
            )

            if let inheritedType = parameter.inheritedType {
                for typeName in TypeReferenceCollector.collect(from: inheritedType) {
                    pendingRelations.append(
                        PendingRelation(
                            sourceID: entity.id,
                            targetName: typeName,
                            kind: .specializesGeneric,
                            confidence: 0.86,
                            rationale: "Generic parameter \(parameter.name.text) is constrained by \(typeName).",
                            evidence: evidence
                        )
                    )
                }
            }
        }
    }

    private func appendAnnotationRelations(
        annotations: [String],
        sourceID: String,
        sourceName: String,
        location: SemanticSourceLocation,
        evidence: [StructuredEvidence]
    ) {
        for annotation in annotations {
            let annotationEntityID = ensureSyntheticEntity(
                kind: .file,
                id: "annotation:\(relativePath):\(annotation)",
                name: annotation,
                displayName: "@\(annotation)",
                location: location,
                signature: "@\(annotation)",
                evidence: evidence
            )
            relations.append(
                CodeRelation(
                    sourceID: sourceID,
                    targetID: annotationEntityID,
                    kind: .annotatedWith,
                    confidence: 1,
                    rationale: "\(sourceName) is annotated with @\(annotation).",
                    evidence: evidence
                )
            )

            if let sdkConcept = sdkRegistry.concept(symbolName: annotation),
               sdkConcept.families.contains(.concurrency) {
                pendingRelations.append(
                    PendingRelation(
                        sourceID: sourceID,
                        targetName: annotation,
                        kind: .asyncBoundary,
                        confidence: 0.92,
                        rationale: "\(sourceName) is annotated with async runtime \(annotation).",
                        evidence: evidence
                    )
                )
            }
        }
    }

    private func ensureSyntheticEntity(
        kind: CodeEntityKind,
        id: String,
        name: String,
        displayName: String,
        location: SemanticSourceLocation,
        signature: String?,
        evidence: [StructuredEvidence],
        roles: Set<CodeEntityRole> = []
    ) -> String {
        guard synthesizedEntityIDs.contains(id) == false else {
            return id
        }

        synthesizedEntityIDs.insert(id)
        entities.append(
            CodeEntity(
                id: id,
                kind: kind,
                name: name,
                displayName: displayName,
                parentID: kind == .moduleImport ? nil : fileEntityID,
                fileURL: syntheticFileURL(for: kind, name: name),
                relativePath: syntheticRelativePath(for: kind, name: name),
                location: location,
                roles: roles,
                annotations: [],
                signature: signature,
                evidence: evidence
            )
        )
        return id
    }

    private func syntheticFileURL(for kind: CodeEntityKind, name: String) -> URL {
        switch kind {
        case .moduleImport:
            return repositoryRootURL
                .appending(path: ".synthetic-modules", directoryHint: .isDirectory)
                .appending(path: "\(name).swiftmodule")
                .standardizedFileURL
        default:
            return fileURL
        }
    }

    private func syntheticRelativePath(for kind: CodeEntityKind, name: String) -> String {
        switch kind {
        case .moduleImport:
            return ".synthetic-modules/\(name).swiftmodule"
        default:
            return relativePath
        }
    }

    private func attributeNames(from attributes: AttributeListSyntax?) -> [String] {
        guard let attributes else {
            return []
        }

        return attributes.compactMap { element in
            guard let attribute = element.as(AttributeSyntax.self) else {
                return nil
            }

            return normalizedTypeName(from: attribute.attributeName.trimmedDescription)
        }
    }

    private func inheritedTypeNames(from inheritanceClause: InheritanceClauseSyntax?) -> [String] {
        guard let inheritanceClause else {
            return []
        }

        return inheritanceClause.inheritedTypes.compactMap { inheritedType in
            normalizedTypeName(from: inheritedType.type.trimmedDescription)
        }
    }

    private func declarationSignature(
        modifiers: DeclModifierListSyntax?,
        keyword: String,
        name: String,
        inheritanceClause: InheritanceClauseSyntax?
    ) -> String {
        let modifierPrefix = modifiers?.trimmedDescription.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let base = "\(keyword) \(name)\(inheritedClauseSuffix(inheritanceClause))"
        return modifierPrefix.isEmpty ? base : "\(modifierPrefix) \(base)"
    }

    private func referencedTypeNames(in type: TypeSyntax?) -> [String] {
        guard let type else {
            return []
        }

        return Array(TypeReferenceCollector.collect(from: type)).sorted()
    }

    private func enumCaseParameterTypeNames(_ parameterClause: EnumCaseParameterClauseSyntax?) -> [String] {
        guard let parameterClause else {
            return []
        }

        var names: Set<String> = []
        for parameter in parameterClause.parameters {
            names.formUnion(TypeReferenceCollector.collect(from: parameter.type))
        }
        return Array(names).sorted()
    }

    private func wrapperTypeNames(from attributes: [String]) -> [String] {
        Array(Set(attributes.filter { sdkRegistry.isPropertyWrapperLike(symbolName: $0) })).sorted()
    }

    private func modifierNames(from modifiers: DeclModifierListSyntax?) -> Set<String> {
        Set((modifiers ?? []).map { $0.name.text })
    }

    private func propertyRoles(
        attributes: [String],
        modifiers: Set<String>,
        binding: PatternBindingSyntax,
        identifier: String
    ) -> Set<CodeEntityRole> {
        var roles = directMemberRoles(base: [], modifiers: nil)
        if binding.accessorBlock != nil {
            roles.insert(.computedProperty)
        }
        if modifiers.contains("static") || modifiers.contains("class") {
            roles.insert(.staticProperty)
        }
        if attributes.contains("Binding") || attributes.contains("Bindable") || attributes.contains("FocusedBinding") || identifier.hasPrefix("$") {
            roles.insert(.bindingOwner)
        }
        if isStateLikeProperty(attributes: attributes) {
            roles.insert(.observableModel)
            roles.insert(.swiftUI)
        }
        if attributes.contains("Environment") || attributes.contains("EnvironmentObject") || attributes.contains("FocusedValue") || attributes.contains("FocusedBinding") {
            roles.insert(.environmentProvider)
            roles.insert(.swiftUI)
        }
        return roles
    }

    private func functionRoles(
        name: String,
        annotations: [String],
        modifiers: Set<String>,
        isAsync: Bool,
        bodyDescription: String,
        returnClause: ReturnClauseSyntax?
    ) -> Set<CodeEntityRole> {
        var roles = directMemberRoles(base: [], modifiers: nil)
        if modifiers.contains("static") || modifiers.contains("class") {
            roles.insert(.staticMethod)
        }
        if isAsync {
            roles.insert(.asyncFunctionOwner)
            roles.insert(.concurrencyBoundary)
        }
        if annotations.contains("MainActor") {
            roles.insert(.mainActorIsolated)
            roles.insert(.concurrencyBoundary)
        }
        if bodyDescription.contains("Task {") {
            roles.insert(.taskProducer)
        }
        if bodyDescription.contains("Task.detached") {
            roles.insert(.taskProducer)
            roles.insert(.backgroundWorker)
        }
        if bodyDescription.contains("AsyncStream") || bodyDescription.contains("AsyncThrowingStream") {
            roles.insert(.streamProducer)
        }
        if bodyDescription.contains("withCheckedContinuation") || bodyDescription.contains("withCheckedThrowingContinuation") {
            roles.insert(.continuationBoundary)
        }
        if bodyDescription.contains(".navigationDestination") || name.localizedCaseInsensitiveContains("destination") {
            roles.insert(.navigationDestination)
            roles.insert(.swiftUI)
        }
        if let returnClause, returnClause.type.trimmedDescription.contains("some View") {
            roles.insert(.swiftUI)
        }
        return roles
    }

    private func appendPropertyTypeRelations(
        for entity: CodeEntity,
        identifier: String,
        typeNames: [String],
        attributes: [String],
        evidence: [StructuredEvidence]
    ) {
        for typeName in typeNames {
            let relationKind: CodeRelationKind
            let confidence: Double
            let relationRationale: String

            if attributes.contains("Binding") || attributes.contains("FocusedBinding") {
                relationKind = .bindingTo
                confidence = 0.95
                relationRationale = "Property \(identifier) binds to \(typeName) through its binding wrapper."
            } else if isStateLikeProperty(attributes: attributes) {
                relationKind = .stateFlow
                confidence = 0.9
                relationRationale = "Property \(identifier) drives state through \(typeName)."
            } else if attributes.contains(where: { environmentWrapperNames.contains($0) }) {
                relationKind = .consumesEnvironment
                confidence = 0.88
                relationRationale = "Property \(identifier) consumes environment-backed \(typeName)."
            } else if let hintedKind = sdkRegistry.defaultRelationKind(for: typeName) {
                relationKind = hintedKind
                confidence = hintedKind == .asyncBoundary ? 0.82 : 0.86
                relationRationale = hintedKind == .asyncBoundary
                    ? "Property \(identifier) references async runtime type \(typeName)."
                    : "Property \(identifier) references SDK state flow type \(typeName)."
            } else {
                relationKind = .referencesTypeInSignature
                confidence = 0.82
                relationRationale = "Property \(identifier) references \(typeName) in its type annotation."
            }

            pendingRelations.append(
                PendingRelation(
                    sourceID: entity.id,
                    targetName: typeName,
                    kind: relationKind,
                    confidence: confidence,
                    rationale: relationRationale,
                    evidence: evidence
                )
            )

            if isStateLikeProperty(attributes: attributes) {
                pendingRelations.append(
                    PendingRelation(
                        sourceID: entity.id,
                        targetName: typeName,
                        kind: .ownsState,
                        confidence: 0.86,
                        rationale: "Property \(identifier) owns state shaped by \(typeName).",
                        evidence: evidence
                    )
                )
            }
        }
    }

    private func appendFunctionSignatureRelations(
        entity: CodeEntity,
        functionName: String,
        signature: FunctionSignatureSyntax,
        evidence: [StructuredEvidence]
    ) {
        for parameter in signature.parameterClause.parameters {
            for typeName in TypeReferenceCollector.collect(from: parameter.type) {
                pendingRelations.append(
                    PendingRelation(
                        sourceID: entity.id,
                        targetName: typeName,
                        kind: .acceptsType,
                        confidence: 0.84,
                        rationale: "Method \(functionName) accepts \(typeName).",
                        evidence: evidence
                    )
                )
                pendingRelations.append(
                    PendingRelation(
                        sourceID: entity.id,
                        targetName: typeName,
                        kind: .referencesTypeInSignature,
                        confidence: 0.74,
                        rationale: "Method \(functionName) references \(typeName) in its signature.",
                        evidence: evidence
                    )
                )
            }
            let rawType = parameter.type.trimmedDescription
            if rawType.contains("any "), let existentialName = normalizedTypeName(from: rawType) {
                pendingRelations.append(
                    PendingRelation(
                        sourceID: entity.id,
                        targetName: existentialName,
                        kind: .existentialUses,
                        confidence: 0.86,
                        rationale: "Method \(functionName) accepts existential \(existentialName).",
                        evidence: evidence
                    )
                )
            }
        }

        if let returnClause = signature.returnClause {
            let rawType = returnClause.type.trimmedDescription
            for typeName in TypeReferenceCollector.collect(from: returnClause.type) {
                pendingRelations.append(
                    PendingRelation(
                        sourceID: entity.id,
                        targetName: typeName,
                        kind: .returnsType,
                        confidence: 0.84,
                        rationale: "Method \(functionName) returns \(typeName).",
                        evidence: evidence
                    )
                )
            }
            if rawType.contains("some "), let opaqueName = normalizedTypeName(from: rawType) {
                pendingRelations.append(
                    PendingRelation(
                        sourceID: entity.id,
                        targetName: opaqueName,
                        kind: .opaqueReturns,
                        confidence: 0.88,
                        rationale: "Method \(functionName) returns opaque type \(opaqueName).",
                        evidence: evidence
                    )
                )
            }
        }
    }

    private func appendInitializerSignatureRelations(
        entity: CodeEntity,
        signature: FunctionSignatureSyntax,
        evidence: [StructuredEvidence]
    ) {
        for parameter in signature.parameterClause.parameters {
            for typeName in TypeReferenceCollector.collect(from: parameter.type) {
                pendingRelations.append(
                    PendingRelation(
                        sourceID: entity.id,
                        targetName: typeName,
                        kind: .acceptsType,
                        confidence: 0.84,
                        rationale: "Initializer accepts \(typeName).",
                        evidence: evidence
                    )
                )
                pendingRelations.append(
                    PendingRelation(
                        sourceID: entity.id,
                        targetName: typeName,
                        kind: .referencesTypeInSignature,
                        confidence: 0.74,
                        rationale: "Initializer references \(typeName) in its signature.",
                        evidence: evidence
                    )
                )
            }
        }
    }

    private func appendBodyRelations(
        source: CodeEntity,
        sourceName: String,
        signals: ExpressionReferenceSignals,
        isAsyncContext: Bool,
        evidence: [StructuredEvidence]
    ) {
        for targetName in signals.initializationTargets {
            let relationKind: CodeRelationKind
            let confidence: Double
            let rationale: String

            if source.kind == .property, source.name == "body" {
                relationKind = .composesView
                confidence = 0.9
                rationale = "\(sourceName) composes \(targetName) in its view body."
            } else if source.kind == .property, source.name == "previews" {
                relationKind = .previewsView
                confidence = 0.92
                rationale = "\(sourceName) previews \(targetName)."
            } else if let hintedKind = sdkRegistry.defaultRelationKind(for: targetName) {
                relationKind = hintedKind
                confidence = 0.9
                rationale = hintedKind == .asyncBoundary
                    ? "\(sourceName) initializes async runtime type \(targetName)."
                    : "\(sourceName) initializes SDK state flow type \(targetName)."
            } else {
                relationKind = .initializesType
                confidence = 0.88
                rationale = "\(sourceName) initializes \(targetName)."
            }

            pendingRelations.append(
                PendingRelation(
                    sourceID: source.id,
                    targetName: targetName,
                    kind: relationKind,
                    confidence: confidence,
                    rationale: rationale,
                    evidence: evidence
                )
            )
        }

        for targetName in signals.referencedTypeNames.subtracting(signals.initializationTargets) {
            let relationKind: CodeRelationKind
            let confidence: Double
            let rationale: String

            if let hintedKind = sdkRegistry.defaultRelationKind(for: targetName) {
                relationKind = hintedKind
                confidence = hintedKind == .asyncBoundary ? 0.86 : 0.8
                rationale = hintedKind == .asyncBoundary
                    ? "\(sourceName) crosses async runtime \(targetName) in its body."
                    : "\(sourceName) uses SDK state flow type \(targetName) in its body."
            } else {
                relationKind = (isAsyncContext || signals.containsAwait || signals.containsAsyncLet || signals.containsForAwait) ? .asyncBoundary : .usesType
                confidence = relationKind == .asyncBoundary ? 0.84 : 0.72
                rationale = relationKind == .asyncBoundary
                    ? "\(sourceName) crosses async boundaries while using \(targetName)."
                    : "\(sourceName) uses \(targetName) in its body."
            }

            pendingRelations.append(
                PendingRelation(
                    sourceID: source.id,
                    targetName: targetName,
                    kind: relationKind,
                    confidence: confidence,
                    rationale: rationale,
                    evidence: evidence
                )
            )
        }

        appendNamedRelations(kind: .callsFunction, names: signals.callTargets, source: source.id, evidence: evidence, rationalePrefix: "\(sourceName) calls")
        appendNamedRelations(kind: .readsProperty, names: signals.readTargets, source: source.id, evidence: evidence, rationalePrefix: "\(sourceName) reads")
        appendNamedRelations(kind: .writesProperty, names: signals.writtenTargets, source: source.id, evidence: evidence, rationalePrefix: "\(sourceName) writes")
        appendNamedRelations(kind: .captures, names: signals.captureTargets, source: source.id, evidence: evidence, rationalePrefix: "\(sourceName) captures")
        appendNamedRelations(kind: .consumesEnvironment, names: signals.consumedEnvironmentTargets, source: source.id, evidence: evidence, rationalePrefix: "\(sourceName) consumes environment from")
        appendNamedRelations(kind: .injectsEnvironment, names: signals.injectedEnvironmentTargets, source: source.id, evidence: evidence, rationalePrefix: "\(sourceName) injects environment into")
        appendNamedRelations(kind: .bindsToProperty, names: signals.bindingTargets, source: source.id, evidence: evidence, rationalePrefix: "\(sourceName) binds to")
        appendNamedRelations(kind: .appliesModifier, names: signals.appliedModifierTargets, source: source.id, evidence: evidence, rationalePrefix: "\(sourceName) applies modifier")
        appendNamedRelations(kind: .previewsView, names: signals.previewTargets, source: source.id, evidence: evidence, rationalePrefix: "\(sourceName) previews")
        appendNamedRelations(kind: .navigatesTo, names: signals.navigationTargets, source: source.id, evidence: evidence, rationalePrefix: "\(sourceName) navigates to")
        appendNamedRelations(kind: .presentsView, names: signals.presentationTargets, source: source.id, evidence: evidence, rationalePrefix: "\(sourceName) presents")
        appendNamedRelations(kind: .modifiesView, names: signals.modifierTargets, source: source.id, evidence: evidence, rationalePrefix: "\(sourceName) modifies")
        appendNamedRelations(kind: .iteratesAsyncSequence, names: signals.asyncIterationTargets, source: source.id, evidence: evidence, rationalePrefix: "\(sourceName) iterates async sequence")
        appendNamedRelations(kind: .usesContinuation, names: signals.continuationTargets, source: source.id, evidence: evidence, rationalePrefix: "\(sourceName) uses continuation")

        if signals.createsTask {
            pendingRelations.append(
                PendingRelation(
                    sourceID: source.id,
                    targetName: "Task",
                    kind: .spawnsTask,
                    confidence: 0.92,
                    rationale: "\(sourceName) creates a task.",
                    evidence: evidence
                )
            )
        }

        if signals.createsDetachedTask {
            pendingRelations.append(
                PendingRelation(
                    sourceID: source.id,
                    targetName: "Task",
                    kind: .detachedTask,
                    confidence: 0.94,
                    rationale: "\(sourceName) creates a detached task.",
                    evidence: evidence
                )
            )
        }

        if signals.usesMainActorRun {
            pendingRelations.append(
                PendingRelation(
                    sourceID: source.id,
                    targetName: "MainActor",
                    kind: .mainActorHop,
                    confidence: 0.92,
                    rationale: "\(sourceName) hops to MainActor.",
                    evidence: evidence
                )
            )
        }

        if signals.containsAwait {
            for targetName in signals.callTargets {
                pendingRelations.append(
                    PendingRelation(
                        sourceID: source.id,
                        targetName: targetName,
                        kind: .awaitsResult,
                        confidence: 0.8,
                        rationale: "\(sourceName) awaits \(targetName).",
                        evidence: evidence
                    )
                )
            }
        }
    }

    private func appendNamedRelations(
        kind: CodeRelationKind,
        names: Set<String>,
        source: String,
        evidence: [StructuredEvidence],
        rationalePrefix: String
    ) {
        for name in names {
            pendingRelations.append(
                PendingRelation(
                    sourceID: source,
                    targetName: name,
                    kind: kind,
                    confidence: 0.76,
                    rationale: "\(rationalePrefix) \(name).",
                    evidence: evidence
                )
            )
        }
    }

    private func appendEmbeddedBodyEntities(from syntax: some SyntaxProtocol, parent: CodeEntity) {
        let collector = EmbeddedBodyEntityCollector(
            fileURL: fileURL,
            relativePath: relativePath,
            parentID: parent.id,
            locationProvider: { [locationConverter, fileURL] syntax in
                let sourceLocation = syntax.startLocation(converter: locationConverter)
                return SemanticSourceLocation(
                    fileURL: fileURL,
                    line: sourceLocation.line,
                    column: sourceLocation.column
                )
            }
        )
        collector.walk(Syntax(syntax))
        entities.append(contentsOf: collector.entities)
        relations.append(contentsOf: collector.relations)
    }

    private func appendFunctionEffectRelations(
        sourceID: String,
        sourceName: String,
        effectSpecifiers: FunctionEffectSpecifiersSyntax?,
        location: SemanticSourceLocation,
        evidence: [StructuredEvidence]
    ) {
        guard let effectSpecifiers else {
            return
        }

        if effectSpecifiers.asyncSpecifier != nil {
            let asyncEntityID = ensureSyntheticEntity(
                kind: .file,
                id: "effect:\(relativePath):async",
                name: "async",
                displayName: "async",
                location: location,
                signature: "async",
                evidence: evidence
            )
            relations.append(
                CodeRelation(
                    sourceID: sourceID,
                    targetID: asyncEntityID,
                    kind: .declaresAsync,
                    confidence: 1,
                    rationale: "\(sourceName) is declared async.",
                    evidence: evidence
                )
            )
        }

        if effectSpecifiers.throwsClause != nil {
            let throwsEntityID = ensureSyntheticEntity(
                kind: .file,
                id: "effect:\(relativePath):throws",
                name: "throws",
                displayName: "throws",
                location: location,
                signature: "throws",
                evidence: evidence
            )
            relations.append(
                CodeRelation(
                    sourceID: sourceID,
                    targetID: throwsEntityID,
                    kind: .declaresThrows,
                    confidence: 1,
                    rationale: "\(sourceName) is declared throws.",
                    evidence: evidence
                )
            )
        }
    }

    private func memberDeclarationRelationKind() -> CodeRelationKind {
        guard let container = containerStack.last else {
            return .declares
        }

        if container.kind.isTypeLike || container.kind == .extensionDecl {
            return .hasMember
        }

        return .declares
    }

    private func location(for syntax: Syntax) -> SemanticSourceLocation {
        let sourceLocation = syntax.startLocation(converter: locationConverter)
        return SemanticSourceLocation(
            fileURL: fileURL,
            line: sourceLocation.line,
            column: sourceLocation.column
        )
    }

    private func makeEntityID(kind: CodeEntityKind, name: String, location: SemanticSourceLocation) -> String {
        "\(kind.rawValue):\(fileURL.path):\(location.line):\(location.column):\(name)"
    }

    private func effectSuffix(_ effectSpecifiers: FunctionEffectSpecifiersSyntax?) -> String {
        guard let effectSpecifiers else {
            return ""
        }

        var parts: [String] = []
        if effectSpecifiers.asyncSpecifier != nil {
            parts.append("async")
        }
        if let throwsClause = effectSpecifiers.throwsClause {
            parts.append(throwsClause.trimmedDescription)
        }
        return parts.isEmpty ? "" : " " + parts.joined(separator: " ")
    }

    private func genericClauseSuffix(_ genericParameterClause: GenericParameterClauseSyntax?) -> String {
        genericParameterClause?.trimmedDescription ?? ""
    }

    private func returnClauseSuffix(_ returnClause: ReturnClauseSyntax?) -> String {
        guard let returnClause else {
            return ""
        }

        return " -> \(returnClause.type.trimmedDescription)"
    }

    private func inheritedClauseSuffix(_ inheritanceClause: InheritanceClauseSyntax?) -> String {
        guard let inheritanceClause else {
            return ""
        }

        let names = inheritedTypeNames(from: inheritanceClause)
        guard names.isEmpty == false else {
            return ""
        }

        return ": " + names.joined(separator: ", ")
    }

    private func isStateLikeProperty(attributes: [String]) -> Bool {
        attributes.contains { stateWrapperNames.contains($0) }
    }

    private var bindingWrapperNames: Set<String> {
        ["Binding", "Bindable", "FocusedBinding"]
    }

    private var environmentWrapperNames: Set<String> {
        ["Environment", "EnvironmentObject", "FocusedValue"]
    }

    private var stateWrapperNames: Set<String> {
        [
            "State",
            "StateObject",
            "ObservedObject",
            "AppStorage",
            "SceneStorage",
            "FocusState",
            "GestureState",
            "AccessibilityFocusState",
            "Namespace",
            "Query"
        ]
    }

    private func operatorName(from signature: String) -> String {
        let tokens = signature.split(whereSeparator: \.isWhitespace)
        guard let operatorIndex = tokens.firstIndex(of: "operator") else {
            return signature
        }

        let nameIndex = tokens.index(after: operatorIndex)
        guard tokens.indices.contains(nameIndex) else {
            return signature
        }

        return String(tokens[nameIndex].split(separator: ":").first ?? tokens[nameIndex])
    }

    private func precedenceGroupName(from signature: String) -> String {
        let tokens = signature.split(whereSeparator: \.isWhitespace)
        guard let precedenceIndex = tokens.firstIndex(of: "precedencegroup") else {
            return signature
        }

        let nameIndex = tokens.index(after: precedenceIndex)
        guard tokens.indices.contains(nameIndex) else {
            return signature
        }

        return String(tokens[nameIndex])
    }

    private func operatorPrecedenceGroupName(from signature: String) -> String? {
        guard signature.contains(":"),
              let groupName = signature.split(separator: ":", maxSplits: 1).last
        else {
            return nil
        }

        return groupName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace || $0 == "{" })
            .first
            .map(String.init)
    }
}

private final class TypeReferenceCollector: SyntaxVisitor {
    private(set) var names: Set<String> = []

    static func collect(from type: TypeSyntax) -> Set<String> {
        let collector = TypeReferenceCollector(viewMode: .sourceAccurate)
        collector.walk(type)
        return collector.names
    }

    override func visit(_ node: IdentifierTypeSyntax) -> SyntaxVisitorContinueKind {
        if isCandidateTypeIdentifier(node.name.text) {
            names.insert(node.name.text)
        }
        return .visitChildren
    }

    override func visit(_ node: MemberTypeSyntax) -> SyntaxVisitorContinueKind {
        if isCandidateTypeIdentifier(node.name.text) {
            names.insert(node.name.text)
        }
        return .visitChildren
    }

    override func visit(_ node: AttributedTypeSyntax) -> SyntaxVisitorContinueKind {
        for attribute in node.attributes {
            guard let attribute = attribute.as(AttributeSyntax.self),
                  let name = normalizedTypeName(from: attribute.attributeName.trimmedDescription)
            else {
                continue
            }
            names.insert(name)
        }
        return .visitChildren
    }
}

private struct ExpressionReferenceSignals {
    var referencedTypeNames: Set<String> = []
    var initializationTargets: Set<String> = []
    var callTargets: Set<String> = []
    var readTargets: Set<String> = []
    var writtenTargets: Set<String> = []
    var captureTargets: Set<String> = []
    var consumedEnvironmentTargets: Set<String> = []
    var injectedEnvironmentTargets: Set<String> = []
    var bindingTargets: Set<String> = []
    var appliedModifierTargets: Set<String> = []
    var previewTargets: Set<String> = []
    var navigationTargets: Set<String> = []
    var presentationTargets: Set<String> = []
    var modifierTargets: Set<String> = []
    var asyncIterationTargets: Set<String> = []
    var continuationTargets: Set<String> = []
    var containsAwait = false
    var containsAsyncLet = false
    var containsForAwait = false
    var createsTask = false
    var createsDetachedTask = false
    var usesMainActorRun = false
}

private final class ExpressionReferenceCollector: SyntaxVisitor {
    private(set) var signals = ExpressionReferenceSignals()
    private var rootText = ""

    static func collect(from syntax: some SyntaxProtocol) -> ExpressionReferenceSignals {
        let collector = ExpressionReferenceCollector(viewMode: .sourceAccurate)
        collector.rootText = Syntax(syntax).trimmedDescription
        collector.walk(Syntax(syntax))
        collector.signals.writtenTargets.formUnion(textualMutationTargets(in: collector.rootText))
        collector.signals.bindingTargets.formUnion(textualBindingTargets(in: collector.rootText))
        return collector.signals
    }

    override func visit(_ node: AwaitExprSyntax) -> SyntaxVisitorContinueKind {
        signals.containsAwait = true
        return .visitChildren
    }

    override func visit(_ node: ForStmtSyntax) -> SyntaxVisitorContinueKind {
        if node.awaitKeyword != nil {
            signals.containsForAwait = true
            if let target = normalizedReferenceName(from: node.sequence.trimmedDescription) {
                signals.asyncIterationTargets.insert(target)
            }
        }
        return .visitChildren
    }

    override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
        let name = node.baseName.text
        if shouldTrackPropertyName(name) {
            signals.readTargets.insert(name)
        }
        return .visitChildren
    }

    override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
        let memberName = node.declName.baseName.text
        if shouldTrackPropertyName(memberName) {
            signals.readTargets.insert(memberName)
        }

        return .visitChildren
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        let calledText = node.calledExpression.trimmedDescription
        let leafName = normalizedReferenceName(from: calledText)
        if let leafName {
            if isCandidateTypeIdentifier(leafName) {
                signals.initializationTargets.insert(leafName)
                signals.referencedTypeNames.insert(leafName)
            } else {
                signals.callTargets.insert(leafName)
            }
        }
        if let fullName = normalizedCallChain(from: calledText) {
            switch leafName ?? fullName {
            case "Task":
                signals.createsTask = true
            case "Task.detached":
                signals.createsDetachedTask = true
            case "MainActor.run":
                signals.usesMainActorRun = true
            case "withCheckedContinuation", "withCheckedThrowingContinuation", "withUnsafeContinuation", "withUnsafeThrowingContinuation":
                signals.continuationTargets.insert(continuationTarget(for: leafName ?? fullName))
            case "environmentObject", "environment":
                if let target = firstArgumentReference(in: node.arguments) {
                    signals.injectedEnvironmentTargets.insert(target)
                }
            case "modifier":
                if let target = firstArgumentReference(in: node.arguments) {
                    signals.appliedModifierTargets.insert(target)
                }
            case "navigationDestination":
                if let target = firstArgumentReference(in: node.arguments) {
                    signals.navigationTargets.insert(target)
                }
            case "sheet", "fullScreenCover":
                if let target = firstArgumentReference(in: node.arguments) {
                    signals.presentationTargets.insert(target)
                } else {
                    signals.presentationTargets.insert(leafName ?? fullName)
                }
            case "toolbar", "onAppear", "onDisappear", "task":
                signals.modifierTargets.insert(leafName ?? fullName)
            default:
                switch fullName {
                case "Task.detached":
                    signals.createsDetachedTask = true
                case "MainActor.run":
                    signals.usesMainActorRun = true
                default:
                    break
                }
            }
        }

        return .visitChildren
    }

    override func visit(_ node: ReturnStmtSyntax) -> SyntaxVisitorContinueKind {
        if let expression = node.expression,
           let previewTarget = normalizedTypeName(from: expression.trimmedDescription) {
            signals.previewTargets.insert(previewTarget)
        }
        return .visitChildren
    }

    override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind {
        if let capture = node.signature?.capture {
            for item in capture.items {
                let text = item.trimmedDescription
                let candidate = text.split(separator: "=").first.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) } ?? text
                if shouldTrackPropertyName(candidate) {
                    signals.captureTargets.insert(candidate)
                }
            }
        }
        let signatureText = node.signature?.trimmedDescription ?? ""
        if signatureText.contains("@Sendable") {
            signals.referencedTypeNames.insert("Sendable")
        }
        return .visitChildren
    }

    override func visit(_ node: MacroExpansionExprSyntax) -> SyntaxVisitorContinueKind {
        let name = node.macroName.text
        if shouldTrackPropertyName(name) {
            signals.callTargets.insert(name)
        }
        return .visitChildren
    }

    private func normalizedReferenceName(from rawValue: String) -> String? {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let segments = trimmed.split(separator: ".")
        guard let candidate = segments.last.map(String.init) else {
            return nil
        }

        let prefix = candidate
            .split(whereSeparator: { $0 == "<" || $0 == "(" || $0 == " " })
            .first
            .map(String.init) ?? candidate
        return prefix
    }

    private func normalizedCallChain(from rawValue: String) -> String? {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let stripped = trimmed
            .replacingOccurrences(of: "try ", with: "")
            .replacingOccurrences(of: "await ", with: "")
        guard stripped.isEmpty == false else {
            return nil
        }
        let parts = stripped.split(separator: ".").map { segment in
            segment
                .split(whereSeparator: { $0 == "<" || $0 == "(" || $0 == " " })
                .first
                .map(String.init) ?? String(segment)
        }
        return parts.joined(separator: ".")
    }

    private func firstArgumentReference(in arguments: LabeledExprListSyntax) -> String? {
        for argument in arguments {
            let text = argument.expression.trimmedDescription
            if let normalized = normalizedReferenceName(from: text) {
                return normalized
            }
        }
        return nil
    }

    private func continuationTarget(for functionName: String) -> String {
        switch functionName {
        case "withCheckedThrowingContinuation":
            return "CheckedThrowingContinuation"
        case "withUnsafeContinuation":
            return "UnsafeContinuation"
        case "withUnsafeThrowingContinuation":
            return "UnsafeThrowingContinuation"
        default:
            return "CheckedContinuation"
        }
    }
}

private final class EmbeddedBodyEntityCollector: SyntaxVisitor {
    private let fileURL: URL
    private let relativePath: String
    private let parentID: String
    private let locationProvider: (Syntax) -> SemanticSourceLocation
    private var closureCount = 0
    private var macroNames: Set<String> = []

    private(set) var entities: [CodeEntity] = []
    private(set) var relations: [CodeRelation] = []

    init(
        fileURL: URL,
        relativePath: String,
        parentID: String,
        locationProvider: @escaping (Syntax) -> SemanticSourceLocation
    ) {
        self.fileURL = fileURL
        self.relativePath = relativePath
        self.parentID = parentID
        self.locationProvider = locationProvider
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind {
        closureCount += 1
        let location = locationProvider(Syntax(node))
        let signatureText = node.signature?.trimmedDescription ?? ""
        var roles: Set<CodeEntityRole> = []
        if signatureText.contains("@Sendable") {
            roles.insert(.continuationBoundary)
        }
        if signatureText.contains("async") {
            roles.insert(.asyncFunctionOwner)
            roles.insert(.concurrencyBoundary)
        }
        let entity = CodeEntity(
            id: "closureExpr:\(fileURL.path):\(location.line):\(location.column):closure\(closureCount)",
            kind: .closureExpr,
            name: "closure\(closureCount)",
            displayName: "closure",
            parentID: parentID,
            fileURL: fileURL,
            relativePath: relativePath,
            location: location,
            roles: roles,
            annotations: [],
            signature: node.trimmedDescription,
            evidence: [
                StructuredEvidence(
                    location: location,
                    extractor: "swift-syntax",
                    confidence: 0.86,
                    rationale: "Embedded closure was discovered in a body expression."
                )
            ]
        )
        entities.append(entity)
        relations.append(
            CodeRelation(
                sourceID: parentID,
                targetID: entity.id,
                kind: .hasMember,
                confidence: 0.82,
                rationale: "The containing declaration includes a closure expression.",
                evidence: entity.evidence
            )
        )
        return .visitChildren
    }

    override func visit(_ node: MacroExpansionExprSyntax) -> SyntaxVisitorContinueKind {
        let name = node.macroName.text
        guard macroNames.insert(name).inserted else {
            return .visitChildren
        }
        let location = locationProvider(Syntax(node))
        let entity = CodeEntity(
            id: "macroReference:\(fileURL.path):\(location.line):\(location.column):\(name)",
            kind: .macroReference,
            name: name,
            displayName: "#\(name)",
            parentID: parentID,
            fileURL: fileURL,
            relativePath: relativePath,
            location: location,
            roles: [],
            annotations: [],
            signature: node.trimmedDescription,
            evidence: [
                StructuredEvidence(
                    location: location,
                    extractor: "swift-syntax",
                    confidence: 0.88,
                    rationale: "Macro expansion #\(name) was discovered in a body expression."
                )
            ]
        )
        entities.append(entity)
        relations.append(
            CodeRelation(
                sourceID: parentID,
                targetID: entity.id,
                kind: .hasMember,
                confidence: 0.84,
                rationale: "The containing declaration uses macro #\(name).",
                evidence: entity.evidence
            )
        )
        return .visitChildren
    }
}

private func textualMutationTargets(in text: String) -> Set<String> {
    Set(text.matches(of: #/(?:self\.)?([A-Za-z_][A-Za-z0-9_]*)\s*(?:=|\+=|-=|\*=|\/=)/#).map { String($0.1) })
}

private func textualBindingTargets(in text: String) -> Set<String> {
    Set(text.matches(of: #/\$([A-Za-z_][A-Za-z0-9_]*)/#).map { String($0.1) })
}

private func shouldTrackPropertyName(_ name: String) -> Bool {
    guard name.isEmpty == false else {
        return false
    }
    let ignored: Set<String> = ["self", "super", "nil", "true", "false"]
    return ignored.contains(name) == false
}

private func normalizedTypeName(from rawValue: String) -> String? {
    let trimmed = rawValue
        .replacingOccurrences(of: "some ", with: "")
        .replacingOccurrences(of: "any ", with: "")
        .trimmingCharacters(in: .whitespacesAndNewlines)

    guard trimmed.isEmpty == false else {
        return nil
    }

    let head = trimmed
        .split(whereSeparator: { $0 == "<" || $0 == "(" || $0 == "[" || $0 == ":" || $0 == "," || $0 == " " || $0 == "?" || $0 == "!" })
        .first
        .map(String.init)

    guard let head, isCandidateTypeIdentifier(head) else {
        return nil
    }

    return head
}

private func isCandidateTypeIdentifier(_ value: String) -> Bool {
    guard let first = value.first else {
        return false
    }
    return first.isUppercase || first == "_"
}
