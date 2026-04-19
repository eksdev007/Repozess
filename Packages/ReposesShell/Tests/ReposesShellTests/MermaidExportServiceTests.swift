import Foundation
import Testing
import ReposesGraphProjection
import ReposesSemanticGraphModel
@testable import ReposesExportFeature

@Suite("Mermaid Export Service")
struct MermaidExportServiceTests {
    @Test
    @MainActor
    func exporterRendersBasicRelationshipFamilies() {
        let root = URL(fileURLWithPath: "/tmp/reposes-mermaid", isDirectory: true)
        let app = makeNode(id: "app", title: "DemoApp", kind: .app, root: root, relativePath: "Sources/App.swift", signature: "@main struct DemoApp: App", badges: ["appEntry", "@MainActor"], properties: ["var body: some Scene"], methods: ["func makeWindow()"])
        let view = makeNode(id: "view", title: "DashboardView", kind: .view, root: root, relativePath: "Sources/DashboardView.swift", signature: "struct DashboardView: View", badges: ["swiftUI"], properties: ["@State private var store = SessionStore()"], methods: ["var body: some View"])
        let store = makeNode(id: "store", title: "SessionStore", kind: .store, root: root, relativePath: "Sources/SessionStore.swift", signature: "@Observable final class SessionStore", badges: ["observableModel"], properties: ["var repositories: [Repository]"], methods: ["func load() async"])
        let service = makeNode(id: "service", title: "RepositoryService", kind: .service, root: root, relativePath: "Sources/RepositoryService.swift")
        let proto = makeNode(id: "proto", title: "Loadable", kind: .protocolKind, root: root, relativePath: "Sources/Loadable.swift")
        let actor = makeNode(id: "actor", title: "RepositoryActor", kind: .actor, root: root, relativePath: "Sources/RepositoryActor.swift")

        let graph = SemanticGraph(
            nodes: [app, view, store, service, proto, actor],
            edges: [
                .init(sourceID: app.id, targetID: view.id, kind: .structural, label: "Declares", weight: 1),
                .init(sourceID: view.id, targetID: store.id, kind: .binding, label: "Binding", weight: 0.94),
                .init(sourceID: store.id, targetID: service.id, kind: .usesType, label: "Uses", weight: 0.82),
                .init(sourceID: service.id, targetID: proto.id, kind: .protocolConformance, label: "Protocol", weight: 0.78),
                .init(sourceID: store.id, targetID: actor.id, kind: .async, label: "Async", weight: 0.8),
            ],
            defaultFocusID: app.id
        )

        let mermaid = MermaidExportService.mermaid(from: graph)

        #expect(mermaid.contains("flowchart LR"))
        #expect(mermaid.contains("subgraph sg_sources[\"Sources\"]"))
        #expect(mermaid.contains("App • Sources/App.swift"))
        #expect(mermaid.contains("View • Sources/DashboardView.swift"))
        #expect(mermaid.contains("@main struct DemoApp: App"))
        #expect(mermaid.contains("Properties: @State private var store = SessionStore()"))
        #expect(mermaid.contains("Methods: func load() async"))
        #expect(mermaid.contains("-->|\"Declares\"|"))
        #expect(mermaid.contains("-. \"Binding\" .->"))
        #expect(mermaid.contains("-. \"Uses\" .->"))
        #expect(mermaid.contains("-. \"Protocol\" .->"))
        #expect(mermaid.contains("-. \"Async\" .->"))
    }

    @Test
    @MainActor
    func exporterEscapesLabelsAndSkipsDanglingEdges() {
        let root = URL(fileURLWithPath: "/tmp/reposes-mermaid-escape", isDirectory: true)
        let file = makeNode(id: "file", title: "Quote \" Pipe | Demo", kind: .file, root: root, relativePath: "Sources/Demo.swift")
        let model = makeNode(id: "model", title: "Model", kind: .model, root: root, relativePath: "Sources/Demo.swift")

        let graph = SemanticGraph(
            nodes: [file, model],
            edges: [
                .init(sourceID: file.id, targetID: model.id, kind: .structural, label: "Has | Quote \" Label", weight: 1),
                .init(sourceID: file.id, targetID: "missing", kind: .usesType, label: "Missing", weight: 0.5),
            ],
            defaultFocusID: file.id
        )

        let mermaid = MermaidExportService.mermaid(from: graph)

        #expect(mermaid.contains("Quote \\\" Pipe \\| Demo"))
        #expect(mermaid.contains("Has \\| Quote \\\" Label"))
        #expect(mermaid.contains("Missing") == false)
    }

    @Test
    @MainActor
    func projectionExportPrefersVisibleProjectionEdgesAndAddsEmphasisMetadata() {
        let root = URL(fileURLWithPath: "/tmp/reposes-mermaid-projection", isDirectory: true)
        let view = makeNode(id: "view", title: "DashboardView", kind: .view, root: root, signature: "struct DashboardView: View")
        let store = makeNode(id: "store", title: "SessionStore", kind: .store, root: root, properties: ["var repositories: [Repository]"])
        let actor = makeNode(id: "actor", title: "RepositoryActor", kind: .actor, root: root)

        let projection = SemanticGraphProjection(
            nodes: [
                .init(node: view, position: .zero, emphasis: .focus),
                .init(node: store, position: .zero, emphasis: .related),
                .init(node: actor, position: .zero, emphasis: .related),
            ],
            edges: [
                .init(
                    edge: .init(sourceID: view.id, targetID: store.id, kind: .binding, label: "Binding", weight: 0.9),
                    source: .zero,
                    target: .zero,
                    emphasis: .focus
                ),
                .init(
                    edge: .init(sourceID: store.id, targetID: actor.id, kind: .async, label: "Async", weight: 0.8),
                    source: .zero,
                    target: .zero,
                    emphasis: .related
                )
            ],
            focusID: view.id
        )

        let backingGraph = SemanticGraph(
            nodes: [view, store, actor],
            edges: [
                .init(sourceID: view.id, targetID: store.id, kind: .binding, label: "Binding", weight: 0.9),
                .init(sourceID: store.id, targetID: actor.id, kind: .async, label: "Async", weight: 0.8),
            ],
            defaultFocusID: view.id
        )

        let mermaid = MermaidExportService.mermaid(from: projection, backingGraph: backingGraph)

        #expect(mermaid.contains("Focus"))
        #expect(mermaid.contains("Related"))
        #expect(mermaid.contains("struct DashboardView: View"))
        #expect(mermaid.contains("Properties: var repositories: [Repository]"))
        #expect(mermaid.contains("-. \"Binding\" .->"))
        #expect(mermaid.contains("-. \"Async\" .->"))
        #expect(mermaid.contains("-->|\"Structure\"|") == false)
    }

    @Test
    @MainActor
    func projectionExportFallsBackToBackingGraphWhenProjectionEdgesAreEmpty() {
        let root = URL(fileURLWithPath: "/tmp/reposes-mermaid-fallback", isDirectory: true)
        let overview = makeNode(id: "overview", title: "OverviewGroup", kind: .folder, root: root, relativePath: ".graph/overview")
        let workspaceFile = makeNode(id: "workspace", title: "Package.swift", kind: .file, root: root, relativePath: ".")
        let store = makeNode(
            id: "store",
            title: "SessionStore",
            kind: .store,
            root: root,
            signature: "final class SessionStore",
            badges: ["Observable", "Observable", "Store"],
            properties: ["var repositories: [Repository]", "var selectedID: String?", "var filters: [String]"],
            methods: ["func load()", "func reload()", "func reset()", "func persist()"]
        )

        let projection = SemanticGraphProjection(
            nodes: [
                .init(node: overview, position: .zero, emphasis: .context),
                .init(node: workspaceFile, position: .zero, emphasis: .related),
                .init(node: store, position: .zero, emphasis: .focus),
            ],
            edges: [],
            focusID: store.id
        )
        let backingGraph = SemanticGraph(
            nodes: [overview, workspaceFile, store],
            edges: [
                .init(sourceID: workspaceFile.id, targetID: store.id, kind: .structural, label: nil, weight: 1),
                .init(sourceID: overview.id, targetID: store.id, kind: .contains, label: "Contains", weight: 0.8),
            ],
            defaultFocusID: store.id
        )

        let mermaid = MermaidExportService.mermaid(from: projection, backingGraph: backingGraph)

        #expect(mermaid.contains("subgraph sg_groups[\"Groups\"]"))
        #expect(mermaid.contains("subgraph sg_workspace[\"Workspace\"]"))
        #expect(mermaid.contains("Context"))
        #expect(mermaid.contains("Related"))
        #expect(mermaid.contains("Focus"))
        #expect(mermaid.contains("-->|\"Structure\"|"))
        #expect(mermaid.contains("-. \"Contains\" .->"))
        #expect(mermaid.contains("Properties: var repositories: [Repository] \\| var selectedID: String? \\| var filters: [String]"))
        #expect(mermaid.contains("Methods: func load() \\| func reload() \\| func reset() +1 more"))
    }

    @Test
    @MainActor
    func exporterNormalizesWhitespaceAndDeduplicatesBadgeTokens() {
        let root = URL(fileURLWithPath: "/tmp/reposes-mermaid-normalize", isDirectory: true)
        let service = makeNode(
            id: "service",
            title: "Repository Service",
            kind: .service,
            root: root,
            relativePath: "Sources/RepositoryService.swift",
            signature: "final   class\nRepositoryService  : Sendable",
            badges: ["Sendable", "Sendable", "Core"],
            declarations: ["final class RepositoryService", "typealias Output = Repository"],
            declarationSectionTitle: "Surface",
            properties: ["let client: APIClient", "let cache: Cache", "let logger: Logger", "let monitor: Monitor"],
            methods: []
        )

        let mermaid = MermaidExportService.mermaid(
            from: SemanticGraph(nodes: [service], edges: [], defaultFocusID: service.id)
        )

        #expect(mermaid.contains("<code>final class RepositoryService : Sendable</code>"))
        #expect(mermaid.contains("Sendable • Core"))
        #expect(mermaid.contains("Surface: final class RepositoryService \\| typealias Output = Repository"))
        #expect(mermaid.contains("Properties: let client: APIClient \\| let cache: Cache \\| let logger: Logger +1 more"))
    }

    private func makeNode(
        id: String,
        title: String,
        kind: SemanticNodeKind,
        root: URL,
        relativePath: String? = nil,
        signature: String? = nil,
        badges: [String] = [],
        declarations: [String] = [],
        declarationSectionTitle: String? = nil,
        properties: [String] = [],
        methods: [String] = []
    ) -> SemanticNode {
        let resolvedRelativePath = relativePath ?? "Sources/\(title).swift"
        let fileURL = root.appending(path: resolvedRelativePath.isEmpty ? "\(title).swift" : resolvedRelativePath)
        return SemanticNode(
            id: id,
            title: title,
            kind: kind,
            relativePath: resolvedRelativePath,
            fileURL: fileURL,
            location: nil,
            signature: signature,
            badges: badges,
            declarations: declarations,
            declarationSectionTitle: declarationSectionTitle,
            properties: properties,
            methods: methods,
            evidence: []
        )
    }
}
