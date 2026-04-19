import Foundation
import ReposesRepositoryModel
import ReposesSemanticGraphModel

enum GraphEntityClassificationPolicy {
    static let swiftUIRoles: Set<CodeEntityRole> = [
        .app, .view, .store, .swiftUI, .observableModel, .environmentProvider,
        .bindingOwner, .navigationDestination, .viewModifier, .appEntry, .sceneRoot
    ]

    static let swiftUIAnnotations: Set<String> = [
        "State", "Binding", "Bindable", "Environment", "EnvironmentObject", "Observable"
    ]

    static let concurrencyRoles: Set<CodeEntityRole> = [
        .concurrencyBoundary, .asyncFunctionOwner, .mainActorIsolated, .sendableType,
        .taskProducer, .streamProducer, .continuationBoundary, .publisherBridge, .backgroundWorker
    ]

    static let concurrencyAnnotations: Set<String> = [
        "MainActor", "Sendable", "preconcurrency", "globalActor"
    ]

    static func semanticNodeKind(for entity: CodeEntity) -> SemanticNodeKind {
        if entity.kind == .repository || entity.kind == .moduleImport {
            return .module
        }

        if entity.kind == .folder {
            return .folder
        }

        if entity.kind == .file {
            return .file
        }

        if entity.kind == .protocolDecl {
            return .protocolKind
        }

        if entity.kind == .actorDecl {
            return .actor
        }

        if entity.roles.contains(.app) || entity.roles.contains(.appEntry) {
            return .app
        }

        if isViewLike(entity) {
            return .view
        }

        if isStoreLike(entity) {
            return .store
        }

        if isProtocolLike(entity) {
            return .protocolKind
        }

        if isServiceLike(entity) {
            return .service
        }

        return .model
    }

    static func isViewLike(_ entity: CodeEntity) -> Bool {
        if entity.roles.contains(.view) || entity.roles.contains(.viewModifier) || entity.roles.contains(.navigationDestination) || entity.roles.contains(.sceneRoot) {
            return true
        }

        if entity.signature?.contains("ViewModifier") == true || entity.signature?.contains("PreviewProvider") == true || entity.signature?.contains("some View") == true {
            return true
        }

        return entity.name.hasSuffix("View") || entity.name.hasSuffix("Modifier") || entity.name.hasSuffix("Preview")
    }

    static func isStoreLike(_ entity: CodeEntity) -> Bool {
        entity.roles.contains(.store) ||
            entity.roles.contains(.observableModel) ||
            entity.roles.contains(.bindingOwner)
    }

    static func isProtocolLike(_ entity: CodeEntity) -> Bool {
        entity.kind == .protocolDecl || entity.kind == .associatedTypeDecl
    }

    static func isServiceLike(_ entity: CodeEntity) -> Bool {
        if entity.roles.contains(.service) ||
            entity.roles.contains(.coordinator) ||
            entity.roles.contains(.router) ||
            entity.roles.contains(.factory) ||
            entity.roles.contains(.repository) ||
            entity.roles.contains(.adapter) ||
            entity.roles.contains(.delegate) ||
            entity.roles.contains(.datasource) ||
            entity.roles.contains(.extensionProvider) ||
            entity.roles.contains(.sdkType) {
            return true
        }

        return entity.name.hasSuffix("Coordinator") ||
            entity.name.hasSuffix("Router") ||
            entity.name.hasSuffix("Factory") ||
            entity.name.hasSuffix("Repository") ||
            entity.name.hasSuffix("Adapter")
    }
}
