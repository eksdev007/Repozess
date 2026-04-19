import Foundation
import Testing
import ReposesRepositoryModel
import ReposesSemanticGraphModel
@testable import ReposesWorkspaceFeature

@Suite("Inspector Context Builder")
struct InspectorContextBuilderTests {
    @Test
    func workspaceContextUsesLensSpecificPrompts() {
        let context = InspectorContextBuilder(lens: .dependencies).makeWorkspaceContext(workspaceTitle: "Repozess")

        #expect(context.title == "Repozess")
        #expect(context.lens == .dependencies)
        #expect(context.lensTitle == "Dependencies")
        #expect(context.prompts == [
            "Which modules, services, or types does this symbol depend on?",
            "Which boundaries would change if this symbol moved?"
        ])
    }

    @Test
    func stateLensProducesStateFocusedSummaryAndSignals() {
        let root = URL(fileURLWithPath: "/tmp/reposes-inspector", isDirectory: true)
        let view = makeNode(
            id: "view",
            title: "DashboardView",
            kind: .view,
            root: root,
            signature: "struct DashboardView: View",
            badges: ["SwiftUI"],
            declarations: ["struct DashboardView: View"],
            properties: ["@State private var query = \"\"", "@EnvironmentObject var store: SessionStore"],
            methods: ["func refresh()"]
        )
        let store = makeNode(id: "store", title: "SessionStore", kind: .store, root: root)
        let graph = SemanticGraph(
            nodes: [view, store],
            edges: [
                .init(
                    sourceID: view.id,
                    targetID: store.id,
                    kind: .binding,
                    label: nil,
                    weight: 0.91,
                    rationale: "DashboardView binds SessionStore into its body.",
                    evidence: [makeEvidence(fileURL: root.appending(path: "Sources/DashboardView.swift"), rationale: "DashboardView binds SessionStore into its body.")]
                )
            ],
            defaultFocusID: view.id
        )

        let context = InspectorContextBuilder(lens: .swiftUI).makeNodeContext(node: view, graph: graph)

        #expect(context.signalGroups.first?.category == .state)
        #expect(context.signalGroups.first?.tokens.contains(where: { $0.contains("Binding") }) == true)
        #expect(context.sourceGroups.first?.title == "Declarations")
    }

    @Test
    func concurrencyLensProducesConcurrencyFocusedSummary() {
        let root = URL(fileURLWithPath: "/tmp/reposes-inspector", isDirectory: true)
        let worker = makeNode(
            id: "worker",
            title: "RepositoryWorker",
            kind: .actor,
            root: root,
            signature: "actor RepositoryWorker",
            badges: ["ConcurrencyBoundary"],
            declarations: ["actor RepositoryWorker"],
            methods: ["func refresh() async throws"]
        )
        let task = makeNode(id: "task", title: "Task", kind: .service, root: root, relativePath: "SDK/Task.swift")
        let graph = SemanticGraph(
            nodes: [worker, task],
            edges: [
                .init(sourceID: worker.id, targetID: task.id, kind: .async, label: nil, weight: 0.88, rationale: "RepositoryWorker launches Task-based work.")
            ],
            defaultFocusID: worker.id
        )

        let context = InspectorContextBuilder(lens: .concurrency).makeNodeContext(node: worker, graph: graph)

        #expect(context.signalGroups.first?.category == .concurrency)
        #expect(context.signalGroups.first?.tokens.contains(where: { $0.localizedCaseInsensitiveContains("async") || $0.localizedCaseInsensitiveContains("sendable") || $0.localizedCaseInsensitiveContains("throws") }) == true)
    }

    @Test
    func protocolLensProducesProtocolBoundarySummary() {
        let root = URL(fileURLWithPath: "/tmp/reposes-inspector", isDirectory: true)
        let serviceProtocol = makeNode(
            id: "service-protocol",
            title: "RepositoryServiceProtocol",
            kind: .protocolKind,
            root: root,
            signature: "protocol RepositoryServiceProtocol",
            declarations: ["protocol RepositoryServiceProtocol"]
        )
        let service = makeNode(id: "service", title: "RepositoryService", kind: .service, root: root)
        let graph = SemanticGraph(
            nodes: [serviceProtocol, service],
            edges: [
                .init(sourceID: service.id, targetID: serviceProtocol.id, kind: .protocolConformance, label: nil, weight: 0.87, rationale: "RepositoryService conforms to RepositoryServiceProtocol.")
            ],
            defaultFocusID: serviceProtocol.id
        )

        let context = InspectorContextBuilder(lens: .protocols).makeNodeContext(node: serviceProtocol, graph: graph)

        #expect(context.signalGroups.first?.category == .protocols)
        #expect(context.relationshipGroups.first?.category == .protocols)
    }

    @Test
    func relationshipGroupsAreBucketedAndPrioritizedByLens() {
        let root = URL(fileURLWithPath: "/tmp/reposes-inspector", isDirectory: true)
        let store = makeNode(id: "store", title: "AppStore", kind: .store, root: root)
        let actor = makeNode(id: "actor", title: "SyncActor", kind: .actor, root: root)
        let proto = makeNode(id: "proto", title: "StoreProtocol", kind: .protocolKind, root: root)
        let module = makeNode(id: "module", title: "SwiftUI", kind: .module, root: root, relativePath: ".synthetic-modules/SwiftUI.swiftmodule")
        let file = makeNode(id: "file", title: "AppStore.swift", kind: .file, root: root)

        let graph = SemanticGraph(
            nodes: [store, actor, proto, module, file],
            edges: [
                .init(sourceID: store.id, targetID: actor.id, kind: .async, label: nil, weight: 0.92),
                .init(sourceID: store.id, targetID: proto.id, kind: .protocolConformance, label: nil, weight: 0.81),
                .init(sourceID: store.id, targetID: module.id, kind: .imports, label: nil, weight: 0.75),
                .init(sourceID: file.id, targetID: store.id, kind: .declares, label: nil, weight: 0.9)
            ],
            defaultFocusID: store.id
        )

        let context = InspectorContextBuilder(lens: .concurrency).makeNodeContext(node: store, graph: graph)

        #expect(context.relationshipGroups.map(\.category) == [.concurrency, .dependency, .protocols, .structure])
    }

    @Test
    func sourceSurfaceShowsAllMembersWithoutPrioritization() throws {
        let root = URL(fileURLWithPath: "/tmp/reposes-inspector", isDirectory: true)
        let store = makeNode(
            id: "store",
            title: "SessionStore",
            kind: .store,
            root: root,
            signature: "final class SessionStore",
            declarations: ["final class SessionStore"],
            properties: [
                "@State private var query = \"\"",
                "@EnvironmentObject var session: SessionStore",
                "@Published var repositories: [Repository] = []",
                "var title: String"
            ],
            methods: [
                "func refresh() async throws",
                "func attach(task: Task<Void, Never>)",
                "func title() -> String",
                "func clear()"
            ]
        )

        let context = InspectorContextBuilder(lens: .overview).makeNodeContext(
            node: store,
            graph: SemanticGraph(nodes: [store], edges: [], defaultFocusID: store.id)
        )

        let propertyGroup = try #require(context.sourceGroups.first(where: { $0.title == "Properties" }))
        let methodGroup = try #require(context.sourceGroups.first(where: { $0.title == "Methods" }))

        #expect(propertyGroup.lines == [
            "@State private var query = \"\"",
            "@EnvironmentObject var session: SessionStore",
            "@Published var repositories: [Repository] = []",
            "var title: String"
        ])
        #expect(methodGroup.lines == [
            "func refresh() async throws",
            "func attach(task: Task<Void, Never>)",
            "func title() -> String",
            "func clear()"
        ])
    }

    @Test
    func explainabilityIncludesNodeAndConnectionEvidenceWithHumanizedSupport() throws {
        let root = URL(fileURLWithPath: "/tmp/reposes-inspector-explainability", isDirectory: true)
        let storeEvidence = makeEvidence(
            fileURL: root.appending(path: "Stores/SessionStore.swift"),
            rationale: "swift-syntax classified this store as stateful."
        )
        let asyncEvidence = makeEvidence(
            fileURL: root.appending(path: "Actors/RepositoryActor.swift"),
            rationale: "RepositoryActor executes async refresh work."
        )
        let store = makeNode(
            id: "store",
            title: "SessionStore",
            kind: .store,
            root: root,
            badges: ["observableModel"],
            evidence: [storeEvidence]
        )
        let actor = makeNode(id: "actor", title: "RepositoryActor", kind: .actor, root: root)
        let graph = SemanticGraph(
            nodes: [store, actor],
            edges: [
                .init(
                    sourceID: store.id,
                    targetID: actor.id,
                    kind: .async,
                    label: nil,
                    weight: 0.91,
                    rationale: "Included because this code is closely related in the current view.",
                    evidence: [asyncEvidence]
                )
            ],
            defaultFocusID: store.id
        )

        let context = InspectorContextBuilder(lens: .concurrency).makeNodeContext(node: store, graph: graph)

        #expect(context.explainability.count == 2)
        #expect(context.explainability.first?.title == "Classification")
        #expect(context.explainability.first?.message == "Swift syntax classified this store as stateful.")
        #expect(context.explainability.first?.support.contains(where: { $0.contains("SessionStore.swift") }) == true)
        #expect(context.explainability.first?.support.contains("Certain · 94%") == true)

        let asyncItem = try #require(context.explainability.last)
        #expect(asyncItem.title == "Async")
        #expect(asyncItem.message.contains("Hands off async work to RepositoryActor."))
        #expect(asyncItem.message.contains("RepositoryActor executes async refresh work."))
        #expect(asyncItem.support.first == "RepositoryActor")
        #expect(asyncItem.support.contains(where: { $0.contains("RepositoryActor.swift") }))
        #expect(asyncItem.support.last == "Certain · 94%")
    }

    @Test
    func incomingRelationshipsUseInboundSummariesAndStrengthBuckets() throws {
        let root = URL(fileURLWithPath: "/tmp/reposes-inspector-relationships", isDirectory: true)
        let service = makeNode(id: "service", title: "RepositoryService", kind: .service, root: root)
        let module = makeNode(id: "module", title: "Networking", kind: .module, root: root, relativePath: ".synthetic-modules/Networking.swiftmodule")
        let base = makeNode(id: "base", title: "BaseService", kind: .service, root: root)
        let graph = SemanticGraph(
            nodes: [service, module, base],
            edges: [
                .init(sourceID: module.id, targetID: service.id, kind: .imports, label: nil, weight: 0.7),
                .init(sourceID: base.id, targetID: service.id, kind: .inheritsFrom, label: nil, weight: 0.42)
            ],
            defaultFocusID: service.id
        )

        let context = InspectorContextBuilder(lens: .dependencies).makeNodeContext(node: service, graph: graph)
        let dependencyGroup = try #require(context.relationshipGroups.first(where: { $0.category == .dependency }))
        let structureGroup = try #require(context.relationshipGroups.first(where: { $0.category == .structure }))

        #expect(dependencyGroup.items.first?.summary == "Networking is imported as part of this symbol's dependency set.")
        #expect(dependencyGroup.items.first?.support == ["Imports", "Inbound", "Medium"])
        #expect(structureGroup.items.first?.summary == "BaseService derives from this inherited surface.")
        #expect(structureGroup.items.first?.support == ["Inherits", "Inbound", "Light"])
    }

    @Test
    func codeShapeSignalsSurfaceCountsWhenSemanticRelationshipsAreAbsent() {
        let root = URL(fileURLWithPath: "/tmp/reposes-inspector-code-shape", isDirectory: true)
        let model = makeNode(
            id: "model",
            title: "RepositorySnapshot",
            kind: .model,
            root: root,
            declarations: ["struct RepositorySnapshot"],
            properties: ["var repositories: [Repository]"],
            methods: ["func sorted() -> [Repository]"]
        )

        let context = InspectorContextBuilder(lens: .overview).makeNodeContext(
            node: model,
            graph: SemanticGraph(nodes: [model], edges: [], defaultFocusID: model.id)
        )

        #expect(context.signalGroups.map(\.category) == [.codeShape])
        #expect(context.signalGroups.first?.tokens.contains("1 declarations") == true)
        #expect(context.signalGroups.first?.tokens.contains("1 properties") == true)
        #expect(context.signalGroups.first?.tokens.contains("1 methods") == true)
        #expect(context.relationshipGroups.isEmpty)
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
        properties: [String] = [],
        methods: [String] = [],
        evidence: [StructuredEvidence] = []
    ) -> SemanticNode {
        let resolvedRelativePath = relativePath ?? "Sources/\(title).swift"
        let fileURL = root.appending(path: resolvedRelativePath.isEmpty ? "\(title).swift" : resolvedRelativePath)
        return SemanticNode(
            id: id,
            title: title,
            kind: kind,
            relativePath: resolvedRelativePath,
            fileURL: fileURL,
            location: SemanticSourceLocation(fileURL: fileURL, line: 1, column: 1),
            signature: signature,
            badges: badges,
            declarations: declarations,
            declarationSectionTitle: nil,
            properties: properties,
            methods: methods,
            evidence: evidence
        )
    }

    private func makeEvidence(fileURL: URL, rationale: String) -> StructuredEvidence {
        StructuredEvidence(
            location: SemanticSourceLocation(fileURL: fileURL, line: 1, column: 1),
            extractor: "swift-syntax",
            confidence: 0.94,
            rationale: rationale
        )
    }
}
