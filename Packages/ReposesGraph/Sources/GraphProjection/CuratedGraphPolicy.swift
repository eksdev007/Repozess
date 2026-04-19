import Foundation
import ReposesRepositoryModel
import ReposesSemanticGraphModel

enum CuratedGraphPolicy {
    static func curatedKind(for entity: CodeEntity) -> CuratedNodeKind {
        if entity.kind == .repository { return .packageRoot }
        if entity.kind == .folder { return .folder }
        if entity.kind == .file { return .file }
        if entity.kind == .moduleImport { return .module }
        if entity.kind == .protocolDecl { return .protocolType }
        if entity.kind == .actorDecl { return .actor }
        if entity.roles.contains(.store) { return .store }
        if entity.relativePath.hasPrefix("Tests/") { return .test }
        if entity.relativePath.hasPrefix("Resources/") { return .resource }
        if GraphEntityClassificationPolicy.isServiceLike(entity) { return .utility }
        return .type
    }

    static func tags(for entity: CodeEntity) -> Set<String> {
        var result: Set<String> = []
        if entity.relativePath.hasPrefix("Tests/") { result.insert("test") }
        if entity.id.contains("generated") { result.insert("generated") }
        if entity.roles.contains(.service) { result.insert("service") }
        if entity.roles.contains(.store) { result.insert("store") }
        if entity.kind == .protocolDecl { result.insert("shared-abstraction") }
        if entity.relativePath.hasPrefix("Sources/") { result.insert("sources") }
        if entity.relativePath.hasPrefix("Resources/") { result.insert("resources") }
        return result
    }

    static func importance(for entity: CodeEntity, kind: CuratedNodeKind) -> Double {
        let base: Double
        switch kind {
        case .packageRoot: base = 100
        case .topGroup: base = 95
        case .module, .folder: base = 70
        case .file: base = 60
        case .store: base = 56
        case .actor: base = 55
        case .protocolType: base = 54
        case .type: base = 50
        case .test, .resource: base = 42
        case .utility: base = 40
        }
        return base + Double(entity.roles.count) + Double(entity.annotations.count) * 0.1
    }

    static func layer(for kind: CuratedNodeKind, relativePath: String) -> Int {
        switch kind {
        case .packageRoot:
            return 0
        case .topGroup:
            return 1
        case .module:
            return 2
        case .folder:
            let components = relativePath.split(separator: "/")
            return min(4, max(2, 1 + components.count))
        case .file:
            let components = relativePath.split(separator: "/")
            return min(4, max(3, components.count + 1))
        case .protocolType, .store, .actor, .type, .test, .resource, .utility:
            return 4
        }
    }

    static func curatedEdgeKind(for relationKind: CodeRelationKind) -> CuratedEdgeKind {
        switch relationKind {
        case .contains: return .contains
        case .declares: return .declares
        case .hasMember, .containsNestedType: return .hasMember
        case .imports, .usesType, .initializesType, .referencesType, .referencesTypeInSignature,
             .dependsOnModule, .returnsType, .acceptsType, .specializesGeneric, .aliasesType,
             .callsFunction, .readsProperty, .writesProperty, .captures:
            return .dependsOn
        case .conformsTo, .addsConformanceTo, .inheritsFrom, .extendsType, .implementsRequirement,
             .defaultImplements, .requiresAssociatedType, .specializesAssociatedType,
             .existentialUses, .opaqueReturns, .overrides, .delegatesTo:
            return .conformsTo
        case .bindingTo, .stateFlow, .usesWrapper, .annotatedWith, .observesObject,
             .publishesChanges, .injectsEnvironment, .consumesEnvironment, .ownsState,
             .composesView, .appliesModifier, .previewsView, .navigatesTo,
             .presentsView, .modifiesView, .bindsToProperty:
            return .references
        case .asyncBoundary, .declaresAsync, .declaresThrows, .isActor, .spawnsTask,
             .detachedTask, .awaitsResult, .iteratesAsyncSequence, .usesContinuation,
             .isolatedToActor, .mainActorHop, .sendableConformance,
             .crossesIsolationBoundary, .cancellableOperation:
            return .calls
        }
    }

    static func canDriveHierarchy(edgeKind: CuratedEdgeKind, mode: VisualGraphMode) -> Bool {
        switch mode {
        case .containment:
            return edgeKind == .contains || edgeKind == .declares || edgeKind == .hasMember || edgeKind == .defines
        case .dependency:
            return edgeKind == .dependsOn
        case .abstraction:
            return edgeKind == .conformsTo
        case .runtime:
            return edgeKind == .calls
        }
    }

    static func semanticEdgeKind(for relationKind: CodeRelationKind) -> SemanticEdgeKind {
        switch relationKind {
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
        case .stateFlow, .usesWrapper, .annotatedWith, .initializesType, .observesObject,
             .publishesChanges, .injectsEnvironment, .consumesEnvironment, .ownsState,
             .composesView, .appliesModifier, .previewsView, .navigatesTo,
             .presentsView, .modifiesView:
            return .state
        case .conformsTo, .addsConformanceTo, .implementsRequirement, .defaultImplements,
             .requiresAssociatedType, .specializesAssociatedType, .existentialUses,
             .opaqueReturns, .delegatesTo:
            return .protocolConformance
        case .inheritsFrom:
            return .inheritsFrom
        case .extendsType, .overrides:
            return .extends
        case .asyncBoundary, .declaresAsync, .declaresThrows, .isActor, .spawnsTask,
             .detachedTask, .awaitsResult, .iteratesAsyncSequence, .usesContinuation,
             .isolatedToActor, .mainActorHop, .sendableConformance,
             .crossesIsolationBoundary, .cancellableOperation:
            return .async
        }
    }

    static func semanticNodeKind(from curatedKind: CuratedNodeKind, entity: CodeEntity) -> SemanticNodeKind {
        switch curatedKind {
        case .packageRoot, .topGroup, .module:
            return .module
        case .folder:
            return .folder
        case .file:
            return .file
        case .protocolType:
            return .protocolKind
        case .actor:
            return .actor
        case .store:
            return .store
        case .type:
            return GraphEntityClassificationPolicy.semanticNodeKind(for: entity)
        case .test, .resource, .utility:
            return GraphEntityClassificationPolicy.isServiceLike(entity) ? .service : .model
        }
    }
}
