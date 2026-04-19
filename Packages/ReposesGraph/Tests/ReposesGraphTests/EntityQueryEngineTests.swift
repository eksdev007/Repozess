import Foundation
import Testing
import ReposesGraphProjection
import ReposesRepositoryModel
import ReposesRepositoryScanning
import ReposesSemanticGraphModel
import ReposesSwiftSyntaxIndexing

@Suite("Entity Query Engine")
struct EntityQueryEngineTests {
    @Test
    func queryEngineBuildsDistinctLensSlicesAndSearchExpansion() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-indexing", isDirectory: true)
        let fileURL = rootURL.appending(path: "Sources/DashboardView.swift")
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "fixture", swiftFileCount: 1)

        let file = makeEntity(
            id: "file:\(fileURL.path)",
            kind: .file,
            name: "DashboardView.swift",
            displayName: "DashboardView.swift",
            parentID: nil,
            fileURL: fileURL,
            relativePath: "Sources/DashboardView.swift"
        )
        let view = makeEntity(
            id: "view",
            kind: .structDecl,
            name: "DashboardView",
            displayName: "DashboardView",
            parentID: file.id,
            fileURL: fileURL,
            relativePath: "Sources/DashboardView.swift",
            roles: [.view, .swiftUI]
        )
        let store = makeEntity(
            id: "store",
            kind: .classDecl,
            name: "SessionStore",
            displayName: "SessionStore",
            parentID: file.id,
            fileURL: fileURL,
            relativePath: "Sources/DashboardView.swift",
            roles: [.store]
        )
        let protocolEntity = makeEntity(
            id: "protocol",
            kind: .protocolDecl,
            name: "RepositoryProviding",
            displayName: "RepositoryProviding",
            parentID: file.id,
            fileURL: fileURL,
            relativePath: "Sources/DashboardView.swift"
        )
        let actor = makeEntity(
            id: "actor",
            kind: .actorDecl,
            name: "RepositoryService",
            displayName: "RepositoryService",
            parentID: file.id,
            fileURL: fileURL,
            relativePath: "Sources/DashboardView.swift",
            roles: [.concurrencyBoundary]
        )

        let index = RepositoryIndex(
            manifest: manifest,
            entities: [file, view, store, protocolEntity, actor],
            relations: [
                .init(sourceID: file.id, targetID: view.id, kind: .declares, confidence: 1, rationale: "File declares view.", evidence: []),
                .init(sourceID: view.id, targetID: store.id, kind: .bindingTo, confidence: 0.92, rationale: "View binds to store.", evidence: []),
                .init(sourceID: store.id, targetID: protocolEntity.id, kind: .conformsTo, confidence: 0.88, rationale: "Store conforms to protocol.", evidence: []),
                .init(sourceID: store.id, targetID: actor.id, kind: .asyncBoundary, confidence: 0.81, rationale: "Store crosses async boundary to actor.", evidence: [])
            ]
        )
        let engine = EntityQueryEngine(index: index)

        let swiftUITitles = Set(engine.semanticGraph(lens: .swiftUI, focusID: nil, searchQuery: "").nodes.map(\.title))
        let protocolTitles = Set(engine.semanticGraph(lens: .protocols, focusID: nil, searchQuery: "").nodes.map(\.title))
        let concurrencyTitles = Set(engine.semanticGraph(lens: .concurrency, focusID: nil, searchQuery: "").nodes.map(\.title))
        let dependencyGraph = engine.semanticGraph(lens: .dependencies, focusID: nil, searchQuery: "")
        let dependencyTitles = Set(dependencyGraph.nodes.map(\.title))
        let dependencyKinds = Set(dependencyGraph.edges.map(\.kind))
        let searchTitles = Set(engine.semanticGraph(lens: .dependencies, focusID: nil, searchQuery: "session").nodes.map(\.title))

        #expect(swiftUITitles == Set(["DashboardView", "SessionStore"]))
        #expect(protocolTitles == Set(["RepositoryProviding", "SessionStore"]))
        #expect(concurrencyTitles == Set(["RepositoryService", "SessionStore"]))
        #expect(dependencyTitles == Set(["DashboardView", "DashboardView.swift", "RepositoryProviding", "RepositoryService", "SessionStore"]))
        #expect(dependencyKinds.contains(.binding))
        #expect(dependencyKinds.contains(.protocolConformance))
        #expect(dependencyKinds.contains(.async))
        #expect(searchTitles.contains("DashboardView"))
        #expect(searchTitles.contains("SessionStore"))
    }

    @Test
    func queryEngineSkipsSyntheticImportAndAnnotationNodesFromGraph() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-synthetic", isDirectory: true)
        let fileURL = rootURL.appending(path: "Sources/ContentView.swift")
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "synthetic-fixture", swiftFileCount: 1)

        let file = makeEntity(
            id: "file:\(fileURL.path)",
            kind: .file,
            name: "ContentView.swift",
            displayName: "ContentView.swift",
            parentID: nil,
            fileURL: fileURL,
            relativePath: "Sources/ContentView.swift"
        )
        let view = makeEntity(
            id: "view",
            kind: .structDecl,
            name: "ContentView",
            displayName: "ContentView",
            parentID: file.id,
            fileURL: fileURL,
            relativePath: "Sources/ContentView.swift",
            roles: [.view, .swiftUI]
        )
        let importSwiftUI = makeEntity(
            id: "import:Sources/ContentView.swift:SwiftUI",
            kind: .file,
            name: "SwiftUI",
            displayName: "SwiftUI",
            parentID: file.id,
            fileURL: fileURL,
            relativePath: "Sources/ContentView.swift"
        )
        let annotationState = makeEntity(
            id: "annotation:Sources/ContentView.swift:State",
            kind: .file,
            name: "State",
            displayName: "@State",
            parentID: file.id,
            fileURL: fileURL,
            relativePath: "Sources/ContentView.swift"
        )

        let index = RepositoryIndex(
            manifest: manifest,
            entities: [file, view, importSwiftUI, annotationState],
            relations: [
                .init(sourceID: file.id, targetID: importSwiftUI.id, kind: .imports, confidence: 1, rationale: "File imports SwiftUI.", evidence: []),
                .init(sourceID: view.id, targetID: annotationState.id, kind: .annotatedWith, confidence: 1, rationale: "View is annotated with @State.", evidence: []),
                .init(sourceID: file.id, targetID: view.id, kind: .declares, confidence: 1, rationale: "File declares view.", evidence: [])
            ]
        )
        let engine = EntityQueryEngine(index: index)

        let overviewTitles = Set(engine.semanticGraph(lens: .overview, focusID: nil, searchQuery: "").nodes.map(\.title))
        let dependencyGraph = engine.semanticGraph(lens: .dependencies, focusID: nil, searchQuery: "")
        let dependencyTitles = Set(dependencyGraph.nodes.map(\.title))

        #expect(overviewTitles.contains("ContentView"))
        #expect(dependencyTitles.contains("ContentView"))
        #expect(dependencyTitles.contains("ContentView.swift"))
        #expect(overviewTitles.contains("SwiftUI") == false)
        #expect(dependencyTitles.contains("SwiftUI") == false)
        #expect(overviewTitles.contains("@State") == false)
        #expect(dependencyTitles.contains("@State") == false)
        #expect(dependencyGraph.edges.contains { $0.sourceID == view.id && $0.targetID == file.id } == false)
    }

    @Test
    func queryEngineAddsStructuralAnchorsForOrphanDependencyNodes() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-connectivity", isDirectory: true)
        let folderURL = rootURL.appending(path: "Sources", directoryHint: .isDirectory)
        let fileURL = folderURL.appending(path: "Lonely.swift")
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "connectivity-fixture", swiftFileCount: 1)

        let repository = makeEntity(
            id: "repository:\(rootURL.path)",
            kind: .repository,
            name: "Repo",
            displayName: "Repo",
            parentID: nil,
            fileURL: rootURL,
            relativePath: "."
        )
        let folder = makeEntity(
            id: "folder:\(folderURL.path)",
            kind: .folder,
            name: "Sources",
            displayName: "Sources",
            parentID: repository.id,
            fileURL: folderURL,
            relativePath: "Sources"
        )
        let file = makeEntity(
            id: "file:\(fileURL.path)",
            kind: .file,
            name: "Lonely.swift",
            displayName: "Lonely.swift",
            parentID: folder.id,
            fileURL: fileURL,
            relativePath: "Sources/Lonely.swift",
            roles: [.view]
        )

        let index = RepositoryIndex(
            manifest: manifest,
            entities: [repository, folder, file],
            relations: []
        )
        let engine = EntityQueryEngine(index: index)
        let graph = engine.semanticGraph(lens: .swiftUI, focusID: nil, searchQuery: "")

        let nodeIDs = Set(graph.nodes.map(\.id))
        let connectedNodeIDs = Set(graph.edges.flatMap { [$0.sourceID, $0.targetID] })

        #expect(nodeIDs == Set([repository.id, file.id]))
        #expect(graph.edges.isEmpty == false)
        #expect(nodeIDs.isSubset(of: connectedNodeIDs))
    }

    @Test
    func overviewGraphDoesNotCreateFileHubOverFolders() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-overview-hub", isDirectory: true)
        let sourcesURL = rootURL.appending(path: "Sources", directoryHint: .isDirectory)
        let nestedFileURL = sourcesURL.appending(path: "Node.swift")
        let topLevelFileURL = rootURL.appending(path: "AnyDropKit.swift")
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "overview-hub", swiftFileCount: 2)

        let repository = makeEntity(
            id: "repository:\(rootURL.path)",
            kind: .repository,
            name: "Repo",
            displayName: "Repo",
            parentID: nil,
            fileURL: rootURL,
            relativePath: "."
        )
        let sources = makeEntity(
            id: "folder:\(sourcesURL.path)",
            kind: .folder,
            name: "Sources",
            displayName: "Sources",
            parentID: repository.id,
            fileURL: sourcesURL,
            relativePath: "Sources"
        )
        let topLevelFile = makeEntity(
            id: "file:\(topLevelFileURL.path)",
            kind: .file,
            name: "AnyDropKit.swift",
            displayName: "AnyDropKit.swift",
            parentID: repository.id,
            fileURL: topLevelFileURL,
            relativePath: "AnyDropKit.swift"
        )
        let nestedFile = makeEntity(
            id: "file:\(nestedFileURL.path)",
            kind: .file,
            name: "Node.swift",
            displayName: "Node.swift",
            parentID: sources.id,
            fileURL: nestedFileURL,
            relativePath: "Sources/Node.swift"
        )
        let nodeType = makeEntity(
            id: "struct:Node",
            kind: .structDecl,
            name: "Node",
            displayName: "Node",
            parentID: nestedFile.id,
            fileURL: nestedFileURL,
            relativePath: "Sources/Node.swift"
        )

        let index = RepositoryIndex(
            manifest: manifest,
            entities: [repository, sources, topLevelFile, nestedFile, nodeType],
            relations: [
                .init(sourceID: repository.id, targetID: sources.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: repository.id, targetID: topLevelFile.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: sources.id, targetID: nestedFile.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: nestedFile.id, targetID: nodeType.id, kind: .declares, confidence: 1, rationale: "", evidence: [])
            ]
        )

        let graph = EntityQueryEngine(index: index).semanticGraph(
            lens: .overview,
            focusID: nil,
            searchQuery: ""
        )

        #expect(graph.edges.contains { $0.sourceID == topLevelFile.id && $0.targetID == sources.id } == false)
    }

    @Test
    func queryEngineSurfacesSDKConceptsInStateAndConcurrencyLensesOnly() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/FlowViewModel.swift",
            content: """
            import Combine
            import SwiftUI

            @MainActor
            final class FlowViewModel: ObservableObject {
                @Published var count = 0
                let output: AnyPublisher<Int, Never>

                func refresh() async -> AsyncStream<Int> {
                    Task {
                        _ = count
                    }

                    return AsyncStream { continuation in
                        continuation.finish()
                    }
                }
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)
        let engine = EntityQueryEngine(index: index)

        let swiftUITitles = Set(engine.semanticGraph(lens: .swiftUI, focusID: nil, searchQuery: "").nodes.map(\.title))
        let concurrencyTitles = Set(engine.semanticGraph(lens: .concurrency, focusID: nil, searchQuery: "").nodes.map(\.title))
        let overviewTitles = Set(engine.semanticGraph(lens: .overview, focusID: nil, searchQuery: "").nodes.map(\.title))
        let dependencyTitles = Set(engine.semanticGraph(lens: .dependencies, focusID: nil, searchQuery: "").nodes.map(\.title))

        #expect(swiftUITitles.contains("FlowViewModel"))
        #expect(swiftUITitles.contains("AnyPublisher"))
        #expect(swiftUITitles.contains("Published"))
        #expect(concurrencyTitles.contains("Task"))
        #expect(concurrencyTitles.contains("AsyncStream"))
        #expect(concurrencyTitles.contains("MainActor"))
        #expect(overviewTitles.contains("AnyPublisher") == false)
        #expect(overviewTitles.contains("Task") == false)
        #expect(dependencyTitles.contains("AnyPublisher") == false)
        #expect(dependencyTitles.contains("Task") == false)
    }

    @Test
    func semanticNodeKindsPreferViewServiceStoreAndProtocolHeuristics() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/KindHeuristics.swift",
            content: """
            import SwiftUI
            import Observation
            import AVFoundation

            struct PlaybackChromeModifier: ViewModifier {
                func body(content: Content) -> some View { content }
            }

            struct AppleSDKRegistryShowcasePreview: PreviewProvider {
                static var previews: some View { Text("Preview") }
            }

            struct SavedPlaceNameKey: FocusedValueKey {
                typealias Value = Binding<String>
            }

            @Observable
            final class DemoStore {
                var selected = ""
            }

            final class AppCoordinator {
                let player = AVPlayer()
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)
        let engine = EntityQueryEngine(index: index)

        let modifier = try #require(index.entities.first { $0.name == "PlaybackChromeModifier" })
        let preview = try #require(index.entities.first { $0.name == "AppleSDKRegistryShowcasePreview" })
        let key = try #require(index.entities.first { $0.name == "SavedPlaceNameKey" })
        let store = try #require(index.entities.first { $0.name == "DemoStore" })
        let coordinator = try #require(index.entities.first { $0.name == "AppCoordinator" })
        let avPlayer = try #require(index.entities.first { $0.id == "sdk:avfoundation:AVPlayer" })

        #expect(engine.semanticNode(id: modifier.id)?.kind == .view)
        #expect(engine.semanticNode(id: preview.id)?.kind == .view)
        #expect(engine.semanticNode(id: key.id)?.kind == .model)
        #expect(engine.semanticNode(id: store.id)?.kind == .store)
        #expect(engine.semanticNode(id: coordinator.id)?.kind == .service)
        #expect(engine.semanticNode(id: avPlayer.id)?.kind == .service)
    }

    @Test
    func semanticNodeSummarizesExtensionDeclarationsForFiles() throws {
        let rootURL = try makeRepositoryFixture()
        let fileURL = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/Profile+Formatting.swift",
            content: """
            extension Profile {
                func displayName() -> String { name }
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)
        let engine = EntityQueryEngine(index: index)
        let fileEntity = try #require(index.entities.first {
            $0.kind == .file && $0.fileURL.standardizedFileURL == fileURL.standardizedFileURL
        })
        let semanticNode = try #require(engine.semanticNode(id: fileEntity.id))

        #expect(semanticNode.declarationSectionTitle == "Declarations")
        #expect(semanticNode.declarations == ["extension Profile"])
    }

    @Test
    func semanticNodeSummarizesNestedTypesForContainers() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/Namespace.swift",
            content: """
            indirect enum TerminalNamespace {
                struct Packet {
                    let command: String
                }

                enum Nested {
                    case ready
                }

                final class Container {}
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)
        let engine = EntityQueryEngine(index: index)
        let namespace = try #require(index.entities.first { $0.kind == .enumDecl && $0.name == "TerminalNamespace" })
        let semanticNode = try #require(engine.semanticNode(id: namespace.id))

        #expect(namespace.signature == "indirect enum TerminalNamespace")
        #expect(semanticNode.declarationSectionTitle == "Members")
        #expect(semanticNode.declarations.contains("struct Packet"))
        #expect(semanticNode.declarations.contains("enum Nested"))
        #expect(semanticNode.declarations.contains("final class Container"))
    }

    @Test
    func semanticNodeSummarizesTypealiasMembersForProtocolLikeKeys() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/FocusedKey.swift",
            content: """
            import SwiftUI

            struct SavedPlaceNameKey: FocusedValueKey {
                typealias Value = Binding<String>
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)
        let engine = EntityQueryEngine(index: index)
        let key = try #require(index.entities.first { $0.kind == .structDecl && $0.name == "SavedPlaceNameKey" })
        let semanticNode = try #require(engine.semanticNode(id: key.id))

        #expect(semanticNode.declarationSectionTitle == "Members")
        #expect(semanticNode.declarations.contains("typealias Value = Binding<String>"))
    }

    @Test
    func semanticNodeSummarizesAssociatedTypesAndSubscriptsForProtocols() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/Cacheable.swift",
            content: """
            protocol Cacheable: AnyObject {
                associatedtype Key: Hashable
                associatedtype Value
                subscript(key: Key) -> Value? { get set }
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)
        let engine = EntityQueryEngine(index: index)
        let cacheable = try #require(index.entities.first { $0.kind == .protocolDecl && $0.name == "Cacheable" })
        let semanticNode = try #require(engine.semanticNode(id: cacheable.id))

        #expect(semanticNode.declarationSectionTitle == "Members")
        #expect(semanticNode.declarations.contains("associatedtype Key: Hashable"))
        #expect(semanticNode.declarations.contains("associatedtype Value"))
        #expect(semanticNode.declarations.contains("subscript(key: Key) -> Value?"))
    }

    @Test
    func concurrencyLensExcludesMemberDeclarationsAsStandaloneNodes() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-concurrency-members", isDirectory: true)
        let fileURL = rootURL.appending(path: "Sources/Worker.swift")
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "concurrency-members", swiftFileCount: 1)

        let actorEntity = makeEntity(
            id: "worker",
            kind: .actorDecl,
            name: "Worker",
            displayName: "Worker",
            parentID: nil,
            fileURL: fileURL,
            relativePath: "Sources/Worker.swift",
            roles: [.concurrencyBoundary]
        )
        let methodEntity = CodeEntity(
            id: "refresh",
            kind: .method,
            name: "refresh",
            displayName: "refresh",
            parentID: actorEntity.id,
            fileURL: fileURL,
            relativePath: "Sources/Worker.swift",
            location: nil,
            roles: [.concurrencyBoundary],
            annotations: [],
            signature: "func refresh() async",
            evidence: []
        )
        let propertyEntity = CodeEntity(
            id: "count",
            kind: .property,
            name: "count",
            displayName: "count",
            parentID: actorEntity.id,
            fileURL: fileURL,
            relativePath: "Sources/Worker.swift",
            location: nil,
            roles: [],
            annotations: [],
            signature: "var count: Int",
            evidence: []
        )
        let asyncSDK = CodeEntity(
            id: "sdk:_concurrency:Task",
            kind: .file,
            name: "Task",
            displayName: "Task",
            parentID: nil,
            fileURL: fileURL,
            relativePath: "Sources/Worker.swift",
            location: nil,
            roles: [.concurrencyBoundary],
            annotations: [],
            signature: "_Concurrency.Task",
            evidence: []
        )

        let index = RepositoryIndex(
            manifest: manifest,
            entities: [actorEntity, methodEntity, propertyEntity, asyncSDK],
            relations: [
                .init(sourceID: actorEntity.id, targetID: methodEntity.id, kind: .hasMember, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: methodEntity.id, targetID: asyncSDK.id, kind: .asyncBoundary, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: propertyEntity.id, targetID: asyncSDK.id, kind: .asyncBoundary, confidence: 1, rationale: "", evidence: [])
            ]
        )

        let titles = Set(EntityQueryEngine(index: index).semanticGraph(lens: .concurrency, focusID: nil, searchQuery: "").nodes.map(\.title))
        #expect(titles.contains("Worker"))
        #expect(titles.contains("refresh") == false)
        #expect(titles.contains("count") == false)
    }

    @Test
    func concurrencyLensExcludesSyntaxDebrisNodes() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/Debris.swift",
            content: """
            import _Concurrency

            struct Worker<T: Sendable> {
                let value: T

                func run() async -> AsyncStream<T> {
                    AsyncStream { continuation in
                        continuation.finish()
                    }
                }
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)
        let titles = Set(EntityQueryEngine(index: index).semanticGraph(lens: .concurrency, focusID: nil, searchQuery: "").nodes.map(\.title))

        #expect(titles.contains("Worker"))
        #expect(titles.contains("AsyncStream"))
        #expect(titles.contains("run") == false)
        #expect(titles.contains("value") == false)
        #expect(titles.contains("T") == false)
        #expect(titles.contains("closure") == false)
        #expect(titles.contains("async") == false)
    }

    @Test
    func queryEngineSuppressesBadgesThatRepeatPrimaryKind() throws {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-badge-dedupe", isDirectory: true)
        let fileURL = rootURL.appending(path: "Sources/AppSettings.swift")
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "badge-dedupe", swiftFileCount: 1)

        let entity = makeEntity(
            id: "settings",
            kind: .classDecl,
            name: "AppSettings",
            displayName: "AppSettings",
            parentID: nil,
            fileURL: fileURL,
            relativePath: "Sources/AppSettings.swift",
            roles: [.model]
        )
        let annotated = CodeEntity(
            id: entity.id,
            kind: entity.kind,
            name: entity.name,
            displayName: entity.displayName,
            parentID: entity.parentID,
            fileURL: entity.fileURL,
            relativePath: entity.relativePath,
            location: nil,
            roles: entity.roles,
            annotations: ["MainActor", "MainActor"],
            signature: "class AppSettings",
            evidence: []
        )

        let engine = EntityQueryEngine(index: RepositoryIndex(manifest: manifest, entities: [annotated], relations: []))
        let node = try #require(engine.semanticGraph(lens: .overview, focusID: nil, searchQuery: "").nodes.first)

        #expect(node.badges == ["@MainActor"])
    }

    @Test
    func specializedLensesUseDedicatedSignalsForExpandedEntities() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/Lenses.swift",
            content: """
            import SwiftUI
            import Observation
            import _Concurrency

            protocol Provider {
                associatedtype Output
                subscript(index: Int) -> Output? { get }
                func render(output: Output) -> any View
            }

            extension Provider {
                func makeView(output: Output) -> some View { Text(String(describing: output)) }
            }

            struct ContentModifier: ViewModifier {
                @Binding var isPresented: Bool
                @EnvironmentObject var store: Store
                var sourceStream: AsyncStream<String>

                var body: some View {
                    Text("Demo")
                        .sheet(isPresented: $isPresented) { Text("Sheet") }
                        .environmentObject(store)
                        .task {
                            Task.detached {
                                _ = await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                                    continuation.resume(returning: ())
                                }
                            }
                            for await value in sourceStream {
                                print(value)
                            }
                        }
                }
            }

            @Observable
            final class Store: Sendable {
                var selected = ""
            }

            struct Worker {
                func load() async -> AsyncStream<String> { AsyncStream { continuation in continuation.finish() } }
                func maybeThrow() throws {}
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)
        let engine = EntityQueryEngine(index: index)

        let swiftUITitles = Set(engine.semanticGraph(lens: .swiftUI, focusID: nil, searchQuery: "").nodes.map(\.title))
        let protocolTitles = Set(engine.semanticGraph(lens: .protocols, focusID: nil, searchQuery: "").nodes.map(\.title))
        let concurrencyTitles = Set(engine.semanticGraph(lens: .concurrency, focusID: nil, searchQuery: "").nodes.map(\.title))

        #expect(swiftUITitles.contains("ContentModifier"))
        #expect(swiftUITitles.contains("body"))
        #expect(swiftUITitles.contains("store"))
        #expect(protocolTitles.contains("Provider"))
        #expect(protocolTitles.contains("Output"))
        #expect(protocolTitles.contains("subscript"))
        #expect(protocolTitles.contains("makeView"))
        #expect(concurrencyTitles.contains("Worker"))
        #expect(concurrencyTitles.contains("Task"))
        #expect(concurrencyTitles.contains("CheckedContinuation"))
        #expect(concurrencyTitles.contains("maybeThrow") == false)
    }

    @Test
    func plainActorsDoNotBecomeMainActorIsolatedWithoutAnnotation() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/Worker.swift",
            content: """
            actor Worker {
                func refresh() async {}
            }

            @MainActor
            actor MainWorker {}
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)

        let worker = try #require(index.entities.first { $0.kind == .actorDecl && $0.name == "Worker" })
        let mainWorker = try #require(index.entities.first { $0.kind == .actorDecl && $0.name == "MainWorker" })

        #expect(worker.roles.contains(.concurrencyBoundary))
        #expect(worker.roles.contains(.mainActorIsolated) == false)
        #expect(mainWorker.roles.contains(.mainActorIsolated))
    }

    @Test
    func overviewGraphKeepsFocusedValueKeyConformersAsConcreteTypes() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/FocusedKey.swift",
            content: """
            import SwiftUI

            struct SavedPlaceNameKey: FocusedValueKey {
                typealias Value = Binding<String>
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)
        let graph = EntityQueryEngine(index: index).semanticGraph(lens: .overview, focusID: nil, searchQuery: "")

        let keyNode = try #require(graph.nodes.first { $0.title == "SavedPlaceNameKey" })
        #expect(keyNode.kind == .model)
    }

    @Test
    func semanticNodeSummariesIncludeExtensionMembersAndProtocolConformances() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/Profile.swift",
            content: """
            struct UserModel {
                let name: String
            }

            protocol HumanReadable {
                var humanDescription: String { get }
            }

            extension UserModel: HumanReadable {
                var humanDescription: String { name }
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)
        let engine = EntityQueryEngine(index: index)

        let userModel = try #require(index.entities.first { $0.kind == .structDecl && $0.name == "UserModel" })
        let semanticNode = try #require(engine.semanticNode(id: userModel.id))
        let overview = engine.semanticGraph(lens: .overview, focusID: nil, searchQuery: "")

        #expect(semanticNode.properties.contains("let name: String"))
        #expect(semanticNode.properties.contains("var humanDescription: String"))
        #expect(overview.edges.contains {
            $0.kind == .protocolConformance &&
            overview.node(id: $0.sourceID)?.title == "UserModel" &&
            overview.node(id: $0.targetID)?.title == "HumanReadable"
        })
    }

    @Test
    func semanticNodeSummariesIncludeFullProtocolRequirementSurface() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/TerminalProvider.swift",
            content: """
            protocol TerminalProvider {
                associatedtype Command
                associatedtype Output
                static var providerName: String { get }
                init(commands: [Command])
                subscript(safe index: Int) -> Command? { get }
                func execute(_ command: Command) async throws -> Output
                func map<T>(_ transform: (Output) throws -> T) rethrows -> [T]
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)
        let engine = EntityQueryEngine(index: index)
        let terminalProvider = try #require(index.entities.first { $0.kind == .protocolDecl && $0.name == "TerminalProvider" })
        let semanticNode = try #require(engine.semanticNode(id: terminalProvider.id))

        #expect(semanticNode.declarations.contains("associatedtype Command"))
        #expect(semanticNode.declarations.contains("associatedtype Output"))
        #expect(semanticNode.declarations.contains("subscript(safe index: Int) -> Command?"))
        #expect(semanticNode.properties.contains("static var providerName: String"))
        #expect(semanticNode.methods.contains("init(commands: [Command])"))
        #expect(semanticNode.methods.contains("func execute(_ command: Command) async throws -> Output"))
        #expect(semanticNode.methods.contains("func map<T>(_ transform: (Output) throws -> T) rethrows -> [T]"))
    }

    @Test
    func overviewGraphPreservesNestedTypeHierarchy() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/Nested.swift",
            content: """
            enum TerminalNamespace {
                struct Packet {
                    let command: String
                }
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)
        let overview = EntityQueryEngine(index: index).semanticGraph(lens: .overview, focusID: nil, searchQuery: "")

        #expect(overview.edges.contains {
            $0.kind == .structural &&
            overview.node(id: $0.sourceID)?.title == "TerminalNamespace" &&
            overview.node(id: $0.targetID)?.title == "Packet"
        })
    }
}
