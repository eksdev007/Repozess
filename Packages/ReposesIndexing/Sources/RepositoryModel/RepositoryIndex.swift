import Foundation

public struct SemanticSourceLocation: Hashable, Codable, Sendable {
    public let fileURL: URL
    public let line: Int
    public let column: Int

    public init(fileURL: URL, line: Int, column: Int) {
        self.fileURL = fileURL
        self.line = line
        self.column = column
    }

    public var relativeLabel: String {
        "\(fileURL.lastPathComponent):\(line):\(column)"
    }
}

public struct StructuredEvidence: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let location: SemanticSourceLocation
    public let extractor: String
    public let confidence: Double
    public let rationale: String

    public init(
        id: String = UUID().uuidString,
        location: SemanticSourceLocation,
        extractor: String,
        confidence: Double,
        rationale: String
    ) {
        self.id = id
        self.location = location
        self.extractor = extractor
        self.confidence = min(max(confidence, 0), 1)
        self.rationale = rationale
    }
}

public enum CodeEntityKind: String, Codable, Hashable, Sendable {
    case repository
    case folder
    case file
    case moduleImport
    case precedenceGroupDecl
    case operatorDecl
    case structDecl
    case classDecl
    case enumDecl
    case enumCase
    case protocolDecl
    case actorDecl
    case extensionDecl
    case typealiasDecl
    case associatedTypeDecl
    case genericParameter
    case subscriptDecl
    case closureExpr
    case macroReference
    case property
    case method
    case initializer
    case function

    public var isTypeLike: Bool {
        switch self {
        case .structDecl, .classDecl, .enumDecl, .protocolDecl, .actorDecl:
            return true
        default:
            return false
        }
    }
}

public enum CodeEntityRole: String, Codable, Hashable, Sendable {
    case app
    case view
    case store
    case model
    case service
    case swiftUI
    case concurrencyBoundary
    case protocolRequirement
    case defaultImplementation
    case extensionMember
    case nestedType
    case propertyWrapperType
    case computedProperty
    case staticProperty
    case staticMethod
    case enumCasePayloadMember
    case asyncFunctionOwner
    case mainActorIsolated
    case sendableType
    case taskProducer
    case streamProducer
    case continuationBoundary
    case publisherBridge
    case backgroundWorker
    case observableModel
    case environmentProvider
    case bindingOwner
    case navigationDestination
    case viewModifier
    case appEntry
    case sceneRoot
    case delegate
    case datasource
    case coordinator
    case router
    case useCase
    case repository
    case adapter
    case factory
    case externalModule
    case sdkType
    case testDouble
    case fixture
    case extensionProvider
    case repositoryRoot
}

public enum CodeRelationKind: String, Codable, Hashable, Sendable {
    case contains
    case declares
    case hasMember
    case imports
    case containsNestedType
    case conformsTo
    case inheritsFrom
    case extendsType
    case addsConformanceTo
    case usesType
    case referencesType
    case referencesTypeInSignature
    case initializesType
    case bindingTo
    case stateFlow
    case asyncBoundary
    case annotatedWith
    case usesWrapper
    case declaresAsync
    case declaresThrows
    case isActor
    case callsFunction
    case readsProperty
    case writesProperty
    case captures
    case dependsOnModule
    case returnsType
    case acceptsType
    case specializesGeneric
    case aliasesType
    case delegatesTo
    case implementsRequirement
    case defaultImplements
    case requiresAssociatedType
    case specializesAssociatedType
    case existentialUses
    case opaqueReturns
    case overrides
    case observesObject
    case publishesChanges
    case injectsEnvironment
    case consumesEnvironment
    case ownsState
    case composesView
    case appliesModifier
    case previewsView
    case navigatesTo
    case presentsView
    case modifiesView
    case bindsToProperty
    case spawnsTask
    case detachedTask
    case awaitsResult
    case iteratesAsyncSequence
    case usesContinuation
    case isolatedToActor
    case mainActorHop
    case sendableConformance
    case crossesIsolationBoundary
    case cancellableOperation
}

public struct CodeEntity: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let kind: CodeEntityKind
    public let name: String
    public let displayName: String
    public let parentID: String?
    public let fileURL: URL
    public let relativePath: String
    public let location: SemanticSourceLocation?
    public let roles: Set<CodeEntityRole>
    public let annotations: [String]
    public let signature: String?
    public let evidence: [StructuredEvidence]

    public init(
        id: String,
        kind: CodeEntityKind,
        name: String,
        displayName: String,
        parentID: String?,
        fileURL: URL,
        relativePath: String,
        location: SemanticSourceLocation?,
        roles: Set<CodeEntityRole>,
        annotations: [String],
        signature: String?,
        evidence: [StructuredEvidence]
    ) {
        self.id = id
        self.kind = kind
        self.name = name
        self.displayName = displayName
        self.parentID = parentID
        self.fileURL = fileURL
        self.relativePath = relativePath
        self.location = location
        self.roles = roles
        self.annotations = annotations
        self.signature = signature
        self.evidence = evidence
    }
}

public struct CodeRelation: Identifiable, Hashable, Codable, Sendable {
    public let sourceID: String
    public let targetID: String
    public let kind: CodeRelationKind
    public let confidence: Double
    public let rationale: String
    public let evidence: [StructuredEvidence]

    public init(
        sourceID: String,
        targetID: String,
        kind: CodeRelationKind,
        confidence: Double,
        rationale: String,
        evidence: [StructuredEvidence]
    ) {
        self.sourceID = sourceID
        self.targetID = targetID
        self.kind = kind
        self.confidence = confidence
        self.rationale = rationale
        self.evidence = evidence
    }

    public var id: String {
        "\(sourceID)->\(targetID):\(kind.rawValue)"
    }
}

public struct RepositoryIndexManifest: Hashable, Codable, Sendable {
    public let rootURL: URL
    public let fingerprint: String
    public let swiftFileCount: Int

    public init(rootURL: URL, fingerprint: String, swiftFileCount: Int) {
        self.rootURL = rootURL
        self.fingerprint = fingerprint
        self.swiftFileCount = swiftFileCount
    }
}

public struct RepositoryIndex: Codable, Sendable {
    public static let empty = RepositoryIndex(
        manifest: RepositoryIndexManifest(rootURL: URL(fileURLWithPath: "/"), fingerprint: "empty", swiftFileCount: 0),
        entities: [],
        relations: []
    )

    public let manifest: RepositoryIndexManifest
    public let entities: [CodeEntity]
    public let relations: [CodeRelation]
    public let entitiesByID: [String: CodeEntity]
    public let childEntitiesByParentID: [String: [CodeEntity]]
    public let outgoingRelationsBySourceID: [String: [CodeRelation]]
    public let incomingRelationsByTargetID: [String: [CodeRelation]]
    public let entitiesByFilePath: [String: [CodeEntity]]

    public init(manifest: RepositoryIndexManifest, entities: [CodeEntity], relations: [CodeRelation]) {
        self.manifest = manifest
        self.entities = entities
        self.relations = relations
        self.entitiesByID = Dictionary(uniqueKeysWithValues: entities.map { ($0.id, $0) })
        self.childEntitiesByParentID = Dictionary(grouping: entities.compactMap { entity in
            entity.parentID.map { ($0, entity) }
        }, by: \.0).mapValues { pairs in
            pairs.map(\.1).sorted(by: Self.entityOrdering)
        }
        self.outgoingRelationsBySourceID = Dictionary(grouping: relations, by: \.sourceID)
            .mapValues { $0.sorted(by: Self.relationOrdering) }
        self.incomingRelationsByTargetID = Dictionary(grouping: relations, by: \.targetID)
            .mapValues { $0.sorted(by: Self.relationOrdering) }
        self.entitiesByFilePath = Dictionary(grouping: entities, by: { $0.fileURL.standardizedFileURL.path })
            .mapValues { $0.sorted(by: Self.entityOrdering) }
    }

    enum CodingKeys: String, CodingKey {
        case manifest
        case entities
        case relations
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let manifest = try container.decode(RepositoryIndexManifest.self, forKey: .manifest)
        let entities = try container.decode([CodeEntity].self, forKey: .entities)
        let relations = try container.decode([CodeRelation].self, forKey: .relations)
        self.init(manifest: manifest, entities: entities, relations: relations)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(manifest, forKey: .manifest)
        try container.encode(entities, forKey: .entities)
        try container.encode(relations, forKey: .relations)
    }

    public func entity(id: String?) -> CodeEntity? {
        guard let id else {
            return nil
        }

        return entitiesByID[id]
    }

    public func childEntities(of parentID: String, kind: CodeEntityKind? = nil) -> [CodeEntity] {
        let children = childEntitiesByParentID[parentID, default: []]
        guard let kind else {
            return children
        }
        return children.filter { $0.kind == kind }
    }

    public func outgoingRelations(from sourceID: String, kind: CodeRelationKind? = nil) -> [CodeRelation] {
        let outgoing = outgoingRelationsBySourceID[sourceID, default: []]
        guard let kind else {
            return outgoing
        }
        return outgoing.filter { $0.kind == kind }
    }

    public func incomingRelations(to targetID: String, kind: CodeRelationKind? = nil) -> [CodeRelation] {
        let incoming = incomingRelationsByTargetID[targetID, default: []]
        guard let kind else {
            return incoming
        }
        return incoming.filter { $0.kind == kind }
    }

    public func extensionTargetEntityID(for extensionEntityID: String) -> String? {
        outgoingRelations(from: extensionEntityID, kind: .extendsType)
            .first?
            .targetID
    }

    public func extensionEntities(extending entityID: String) -> [CodeEntity] {
        incomingRelations(to: entityID, kind: .extendsType)
            .compactMap { relation in
                guard let entity = entity(id: relation.sourceID), entity.kind == .extensionDecl else {
                    return nil
                }
                return entity
            }
            .sorted(by: Self.entityOrdering)
    }

    public func effectiveChildEntities(
        of parentID: String,
        kinds: Set<CodeEntityKind>,
        includeExtensionMembers: Bool = true
    ) -> [CodeEntity] {
        var combined = childEntities(of: parentID)
            .filter { kinds.contains($0.kind) }

        if includeExtensionMembers {
            for extensionEntity in extensionEntities(extending: parentID) {
                combined.append(
                    contentsOf: childEntities(of: extensionEntity.id)
                        .filter { kinds.contains($0.kind) }
                )
            }
        }

        return combined.sorted(by: Self.entityOrdering)
    }

    public func descendantEntities(of parentID: String) -> [CodeEntity] {
        var descendants: [CodeEntity] = []
        var queue = childEntities(of: parentID)

        while let entity = queue.first {
            queue.removeFirst()
            descendants.append(entity)
            queue.append(contentsOf: childEntities(of: entity.id))
        }

        return descendants
    }

    public func parentChain(for entityID: String) -> [CodeEntity] {
        var chain: [CodeEntity] = []
        var current = entity(id: entityID)

        while let value = current {
            chain.append(value)
            current = value.parentID.flatMap(entity(id:))
        }

        return chain
    }

    private static func entityOrdering(lhs: CodeEntity, rhs: CodeEntity) -> Bool {
        if lhs.kind != rhs.kind {
            return lhs.kind.rawValue.localizedStandardCompare(rhs.kind.rawValue) == .orderedAscending
        }

        return lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
    }

    private static func relationOrdering(lhs: CodeRelation, rhs: CodeRelation) -> Bool {
        if lhs.kind != rhs.kind {
            return lhs.kind.rawValue.localizedStandardCompare(rhs.kind.rawValue) == .orderedAscending
        }

        if lhs.sourceID != rhs.sourceID {
            return lhs.sourceID.localizedStandardCompare(rhs.sourceID) == .orderedAscending
        }

        return lhs.targetID.localizedStandardCompare(rhs.targetID) == .orderedAscending
    }
}
