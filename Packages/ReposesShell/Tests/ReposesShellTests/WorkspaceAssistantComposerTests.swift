import Foundation
import Testing
import ReposesSemanticGraphModel
import ReposesSemanticStyle
@testable import ReposesExportFeature

@Suite("Workspace Assistant Composer")
struct WorkspaceAssistantComposerTests {
    @Test
    func attachmentCardConfigurationPromotesDeclarationAccentWhenItDiffersFromSemanticKind() {
        let node = makeNode(
            id: "session-store",
            title: "SessionStore",
            kind: .store,
            signature: "final class SessionStore",
            badges: ["Observable", "MainActor", "Store", "Extra"],
            declarations: [
                "final class SessionStore",
                "typealias ID = String",
                "enum State { case idle }",
                "func hidden()",
                "func extra()"
            ],
            properties: ["var repositories: [Repository]", "var selectedID: String?", "var filters: [String]"],
            methods: ["func load() async", "func persist()", "func reset()"]
        )

        let configuration = WorkspaceAssistantAttachmentCardFactory.configuration(for: node)

        #expect(configuration.title == "SessionStore")
        #expect(configuration.subtitle == "Sources/SessionStore.swift")
        #expect(configuration.kind == .classDecl)
        #expect(configuration.accentLabel == nil)
        #expect(configuration.accentKind == nil)
        #expect(configuration.badges == ["Observable", "MainActor", "Store"])
        #expect(configuration.details.count <= 2)
        #expect(configuration.declarations.count == 4)
        #expect(configuration.properties.count == 2)
        #expect(configuration.methods.count == 2)
        #expect(configuration.zoomScale == 0.72)
    }

    @Test
    func attachmentCardConfigurationKeepsAccentChipWhenAccentMatchesSemanticKind() {
        let node = makeNode(
            id: "worker",
            title: "RepositoryActor",
            kind: .actor,
            signature: "actor RepositoryActor",
            badges: ["ConcurrencyBoundary", "Actor"],
            declarations: ["actor RepositoryActor"]
        )

        let configuration = WorkspaceAssistantAttachmentCardFactory.configuration(for: node)

        #expect(configuration.kind == .actor)
        #expect(configuration.accentLabel == "actor")
        #expect(configuration.accentKind == .actor)
    }

    @Test
    func promotedKindFallsBackToSemanticKindWhenThereIsNoAccent() {
        let folderNode = makeNode(
            id: "stores-folder",
            title: "Stores",
            kind: .folder,
            relativePath: "Stores",
            signature: nil
        )

        #expect(WorkspaceAssistantAttachmentCardFactory.promotedKind(for: folderNode, accent: nil) == .folder)
        #expect(WorkspaceAssistantAttachmentCardFactory.accentLabel(for: folderNode, accent: nil) == nil)
    }

    private func makeNode(
        id: String,
        title: String,
        kind: SemanticNodeKind,
        relativePath: String? = nil,
        signature: String?,
        badges: [String] = [],
        declarations: [String] = [],
        properties: [String] = [],
        methods: [String] = []
    ) -> SemanticNode {
        let root = URL(fileURLWithPath: "/tmp/reposes-assistant-composer", isDirectory: true)
        let path = relativePath ?? "Sources/\(title).swift"
        return SemanticNode(
            id: id,
            title: title,
            kind: kind,
            relativePath: path,
            fileURL: root.appending(path: path),
            location: nil,
            signature: signature,
            badges: badges,
            declarations: declarations,
            declarationSectionTitle: nil,
            properties: properties,
            methods: methods,
            evidence: []
        )
    }
}
