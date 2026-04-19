import Foundation
import ReposesRepositoryModel

enum EntityQueryLensPolicy {
    static let swiftUIRelationKinds: Set<CodeRelationKind> = [
        .bindingTo, .stateFlow, .initializesType, .usesType, .referencesType,
        .referencesTypeInSignature, .usesWrapper, .observesObject, .publishesChanges,
        .injectsEnvironment, .consumesEnvironment, .ownsState, .navigatesTo,
        .presentsView, .modifiesView, .bindsToProperty, .dependsOnModule
    ]

    static let protocolRelationKinds: Set<CodeRelationKind> = [
        .conformsTo, .extendsType, .inheritsFrom, .implementsRequirement,
        .defaultImplements, .requiresAssociatedType, .specializesAssociatedType,
        .existentialUses, .opaqueReturns, .overrides, .delegatesTo
    ]

    static let concurrencyRelationKinds: Set<CodeRelationKind> = [
        .asyncBoundary, .declaresAsync, .isActor, .initializesType, .usesType,
        .referencesTypeInSignature, .acceptsType, .returnsType, .spawnsTask,
        .detachedTask, .awaitsResult, .iteratesAsyncSequence, .usesContinuation,
        .isolatedToActor, .mainActorHop, .sendableConformance,
        .crossesIsolationBoundary, .cancellableOperation
    ]

    static let dependencyRelationKinds: Set<CodeRelationKind> = [
        .declares, .hasMember, .contains, .containsNestedType, .conformsTo,
        .inheritsFrom, .extendsType, .addsConformanceTo, .usesType, .referencesType,
        .referencesTypeInSignature, .initializesType, .bindingTo, .stateFlow,
        .asyncBoundary, .usesWrapper, .annotatedWith, .declaresAsync, .declaresThrows,
        .isActor, .imports, .dependsOnModule, .callsFunction, .readsProperty,
        .writesProperty, .acceptsType, .returnsType, .implementsRequirement,
        .defaultImplements, .requiresAssociatedType, .specializesAssociatedType,
        .existentialUses, .opaqueReturns, .spawnsTask, .detachedTask,
        .iteratesAsyncSequence, .usesContinuation, .injectsEnvironment,
        .consumesEnvironment, .navigatesTo, .presentsView, .modifiesView, .bindsToProperty
    ]

}
