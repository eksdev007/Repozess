import Foundation
import Testing
import ReposesGraphProjection
import ReposesRepositoryModel
import ReposesRepositoryScanning
import ReposesSwiftSyntaxIndexing

@Suite("Swift Syntax Repository Indexer")
struct SwiftSyntaxRepositoryIndexerTests {
    @Test
    func swiftSyntaxIndexerBuildsDeterministicSyntaxEdges() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/Feature.swift",
            content: """
            import SwiftUI

            protocol RepoProtocol {}
            class BaseClass {}
            struct MyModel {}
            struct MyService {}
            struct MyResult {}

            @MainActor
            actor Worker {}

            struct FeatureView: View, RepoProtocol {
                @State var count: Int = 0
                @Binding var text: String
                @Published var model: MyModel

                func load(service: MyService) async throws -> MyResult {
                    MyResult()
                }
            }

            extension FeatureView: Sendable {}
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)

        let featureView = try #require(index.entities.first { $0.kind == .structDecl && $0.name == "FeatureView" })
        let worker = try #require(index.entities.first { $0.kind == .actorDecl && $0.name == "Worker" })
        let loadMethod = try #require(index.entities.first { $0.kind == .method && $0.name == "load" })
        let stateProperty = try #require(index.entities.first { $0.kind == .property && $0.name == "count" })
        let bindingProperty = try #require(index.entities.first { $0.kind == .property && $0.name == "text" })

        #expect(index.relations.contains { $0.sourceID == featureView.id && $0.targetID == loadMethod.id && $0.kind == .hasMember })
        #expect(index.relations.contains { $0.sourceID == stateProperty.id && $0.kind == .usesWrapper })
        #expect(index.relations.contains { $0.sourceID == bindingProperty.id && $0.kind == .usesWrapper })
        #expect(index.relations.contains { $0.sourceID == stateProperty.id && ($0.kind == .bindingTo || $0.kind == .stateFlow) })
        #expect(index.relations.contains { $0.sourceID == loadMethod.id && $0.kind == .referencesTypeInSignature })
        #expect(index.relations.contains { $0.sourceID == loadMethod.id && $0.kind == .declaresAsync })
        #expect(index.relations.contains { $0.sourceID == loadMethod.id && $0.kind == .declaresThrows })
        #expect(index.relations.contains { $0.sourceID == worker.id && $0.kind == .isActor })
        #expect(index.relations.contains { $0.sourceID == featureView.id && ($0.kind == .annotatedWith || $0.kind == .conformsTo) })
        #expect(bindingProperty.signature == "@Binding var text: String")
        #expect(loadMethod.signature == "func load(service: MyService) async throws -> MyResult")
    }

    @Test
    func swiftSyntaxIndexerSynthesizesSDKConceptsForStateFlowAndConcurrency() throws {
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
                let subject = PassthroughSubject<Int, Never>()

                init(output: AnyPublisher<Int, Never>) {
                    self.output = output
                }

                func refresh() async -> AsyncStream<Int> {
                    Task {
                        subject.send(1)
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

        let viewModel = try #require(index.entities.first { $0.kind == .classDecl && $0.name == "FlowViewModel" })
        let outputProperty = try #require(index.entities.first { $0.kind == .property && $0.name == "output" })
        let countProperty = try #require(index.entities.first { $0.kind == .property && $0.name == "count" })
        let refreshMethod = try #require(index.entities.first { $0.kind == .method && $0.name == "refresh" })

        #expect(index.entities.contains { $0.id == "sdk:combine:AnyPublisher" })
        #expect(index.entities.contains { $0.id == "sdk:combine:PassthroughSubject" })
        #expect(index.entities.contains { $0.id == "sdk:combine:Published" })
        #expect(index.entities.contains { $0.id == "sdk:_concurrency:Task" })
        #expect(index.entities.contains { $0.id == "sdk:_concurrency:AsyncStream" })
        #expect(index.entities.contains { $0.id == "sdk:_concurrency:MainActor" })

        #expect(index.relations.contains {
            $0.sourceID == outputProperty.id &&
                $0.kind == .stateFlow &&
                index.entity(id: $0.targetID)?.name == "AnyPublisher"
        })
        #expect(index.relations.contains {
            $0.sourceID == countProperty.id &&
                $0.kind == .usesWrapper &&
                index.entity(id: $0.targetID)?.name == "Published"
        })
        #expect(index.relations.contains {
            $0.sourceID == refreshMethod.id &&
                $0.kind == .asyncBoundary &&
                index.entity(id: $0.targetID)?.name == "Task"
        })
        #expect(index.relations.contains {
            $0.sourceID == refreshMethod.id &&
                $0.kind == .asyncBoundary &&
                index.entity(id: $0.targetID)?.name == "AsyncStream"
        })
        #expect(index.relations.contains {
            $0.sourceID == viewModel.id &&
                $0.kind == .asyncBoundary &&
                index.entity(id: $0.targetID)?.name == "MainActor"
        })
        #expect(outputProperty.signature == "let output: AnyPublisher<Int, Never>")
        #expect(countProperty.signature == "@Published var count")
        #expect(refreshMethod.signature == "func refresh() async -> AsyncStream<Int>")
    }

    @Test
    func swiftSyntaxIndexerSynthesizesRegistryBackedAppleFrameworkConcepts() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/AppleFrameworks.swift",
            content: """
            import SwiftData
            import CoreData
            import StoreKit
            import CloudKit
            import MapKit
            import CoreLocation
            import AVFoundation

            struct AppleFrameworksSurface {
                let modelContext: ModelContext
                let persistentContainer: NSPersistentContainer
                let product: Product
                let record: CKRecord
                let region: MKCoordinateRegion
                let locationManager: CLLocationManager
                let player: AVPlayer
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)

        #expect(index.entities.contains { $0.kind == .moduleImport && $0.name == "SwiftData" && $0.roles.contains(.repository) })
        #expect(index.entities.contains { $0.kind == .moduleImport && $0.name == "CoreData" && $0.roles.contains(.repository) })
        #expect(index.entities.contains { $0.kind == .moduleImport && $0.name == "StoreKit" && $0.roles.contains(.service) })
        #expect(index.entities.contains { $0.kind == .moduleImport && $0.name == "CloudKit" && $0.roles.contains(.service) })
        #expect(index.entities.contains { $0.kind == .moduleImport && $0.name == "MapKit" && $0.roles.contains(.service) })
        #expect(index.entities.contains { $0.kind == .moduleImport && $0.name == "CoreLocation" && $0.roles.contains(.service) })
        #expect(index.entities.contains { $0.kind == .moduleImport && $0.name == "AVFoundation" && $0.roles.contains(.service) })

        #expect(index.entities.contains { $0.id == "sdk:swiftdata:ModelContext" })
        #expect(index.entities.contains { $0.id == "sdk:coredata:NSPersistentContainer" })
        #expect(index.entities.contains { $0.id == "sdk:storekit:Product" })
        #expect(index.entities.contains { $0.id == "sdk:cloudkit:CKRecord" })
        #expect(index.entities.contains { $0.id == "sdk:mapkit:MKCoordinateRegion" })
        #expect(index.entities.contains { $0.id == "sdk:corelocation:CLLocationManager" })
        #expect(index.entities.contains { $0.id == "sdk:avfoundation:AVPlayer" })

        #expect(index.relations.contains {
            $0.kind == .referencesTypeInSignature &&
                index.entity(id: $0.targetID)?.name == "ModelContext"
        })
        #expect(index.relations.contains {
            $0.kind == .referencesTypeInSignature &&
                index.entity(id: $0.targetID)?.name == "NSPersistentContainer"
        })
        #expect(index.relations.contains {
            $0.sourceID.contains("product") &&
                index.entity(id: $0.targetID)?.name == "Product"
        })
        #expect(index.relations.contains {
            $0.kind == .referencesTypeInSignature &&
                index.entity(id: $0.targetID)?.name == "CKRecord"
        })
    }

    @Test
    func swiftSyntaxIndexerExtractsEnumCasesForCardDeclarations() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/Status.swift",
            content: """
            enum Status {
                case idle
                case loaded(URL)
                case failed(message: String, code: Int)
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)
        let status = try #require(index.entities.first { $0.kind == .enumDecl && $0.name == "Status" })
        let cases = index.childEntities(of: status.id, kind: .enumCase)

        #expect(cases.map(\.name) == ["failed", "idle", "loaded"])
        #expect(cases.contains { $0.signature == "case idle" })
        #expect(cases.contains { $0.signature == "case loaded(URL)" })
        #expect(cases.contains { $0.signature == "case failed(message: String, code: Int)" })
        #expect(index.relations.contains { $0.sourceID == status.id && $0.kind == .hasMember && cases.map(\.id).contains($0.targetID) })
    }

    @Test
    func swiftSyntaxIndexerExtractsExpandedSchemaSignals() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/Expanded.swift",
            content: """
            import SwiftUI
            import Observation
            import _Concurrency

            protocol Provider {
                associatedtype Output: Sendable
                subscript(safe index: Int) -> Output? { get }
                func stream() -> AsyncStream<Output>
                func render(output: Output) -> any View
            }

            extension Provider {
                func makeView(output: Output) -> some View {
                    Text(String(describing: output))
                }
            }

            typealias Handler<T> = @Sendable (T) async -> AsyncStream<String>

            @Observable
            final class DemoStore: Sendable {
                var selected: String = ""
            }

            struct PanelModifier: ViewModifier {
                @Binding var isPresented: Bool
                @EnvironmentObject var store: DemoStore
                var sourceStream: AsyncStream<String>

                var body: some View {
                    Text("Body")
                        .sheet(isPresented: $isPresented) {
                            Text("Sheet")
                        }
                        .environmentObject(store)
                        .task {
                            Task.detached {
                                #warning("background")
                            }
                            _ = await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                                continuation.resume(returning: ())
                            }
                            for await value in sourceStream {
                                print(value)
                            }
                        }
                }
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)

        let handler = try #require(index.entities.first { $0.kind == .typealiasDecl && $0.name == "Handler" })
        let associatedType = try #require(index.entities.first { $0.kind == .associatedTypeDecl && $0.name == "Output" })
        let genericParameter = try #require(index.entities.first { $0.kind == .genericParameter && $0.name == "T" })
        let subscriptEntity = try #require(index.entities.first { $0.kind == .subscriptDecl })
        let closureEntity = try #require(index.entities.first { $0.kind == .closureExpr })
        let macroEntity = try #require(index.entities.first { $0.kind == .macroReference && $0.name == "warning" })
        let panelModifier = try #require(index.entities.first { $0.kind == .structDecl && $0.name == "PanelModifier" })
        let makeView = try #require(index.entities.first { $0.kind == .method && $0.name == "makeView" })
        let bodyProperty = try #require(index.entities.first { $0.kind == .property && $0.name == "body" })
        let storeProperty = try #require(index.entities.first { $0.kind == .property && $0.name == "store" })

        #expect(index.entities.contains { $0.kind == .moduleImport && $0.name == "SwiftUI" })
        #expect(handler.signature == "typealias Handler = @Sendable (T) async -> AsyncStream<String>")
        #expect(associatedType.roles.contains(.protocolRequirement))
        #expect(genericParameter.parentID == handler.id)
        #expect(subscriptEntity.roles.contains(.protocolRequirement))
        #expect(closureEntity.parentID == bodyProperty.id)
        #expect(macroEntity.parentID == bodyProperty.id)
        #expect(panelModifier.roles.contains(.viewModifier))
        #expect(makeView.roles.contains(.defaultImplementation))
        #expect(bodyProperty.roles.contains(.computedProperty))
        #expect(storeProperty.roles.contains(.environmentProvider))

        #expect(index.relations.contains {
            $0.sourceID == handler.id &&
                $0.kind == .aliasesType &&
                index.entity(id: $0.targetID)?.name == "AsyncStream"
        })
        #expect(index.relations.contains {
            $0.kind == .dependsOnModule &&
                index.entity(id: $0.targetID)?.name == "SwiftUI"
        })
        #expect(index.relations.contains {
            $0.sourceID == bodyProperty.id &&
                $0.kind == .detachedTask &&
                index.entity(id: $0.targetID)?.name == "Task"
        })
        #expect(index.relations.contains {
            $0.sourceID == bodyProperty.id &&
                $0.kind == .usesContinuation &&
                index.entity(id: $0.targetID)?.name == "CheckedContinuation"
        })
        #expect(index.relations.contains {
            $0.sourceID == bodyProperty.id &&
                $0.kind == .iteratesAsyncSequence &&
                index.entity(id: $0.targetID)?.name == "sourceStream"
        })
        #expect(index.relations.contains {
            $0.sourceID == bodyProperty.id &&
                $0.kind == .injectsEnvironment &&
                index.entity(id: $0.targetID)?.name == "store"
        })
        #expect(index.relations.contains {
            $0.sourceID == bodyProperty.id &&
                $0.kind == .bindsToProperty &&
                index.entity(id: $0.targetID)?.name == "isPresented"
        })
        #expect(index.relations.contains {
            $0.sourceID == panelModifier.id &&
                $0.kind == .conformsTo &&
                index.entity(id: $0.targetID)?.name == "ViewModifier"
        })
        #expect(index.relations.contains {
            $0.kind == .sendableConformance &&
                index.entity(id: $0.targetID)?.name == "Sendable"
        })

        let concurrencyTitles = Set(EntityQueryEngine(index: index).semanticGraph(lens: .concurrency, focusID: nil, searchQuery: "").nodes.map(\.title))
        #expect(concurrencyTitles.contains("T") == false)
        #expect(concurrencyTitles.contains("closure") == false)
        #expect(concurrencyTitles.contains("async") == false)
    }

    @Test
    func indexerCanonicalizesImportedModulesAcrossFiles() throws {
        let rootURL = try makeRepositoryFixture()
        let firstFileURL = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/First.swift",
            content: """
            import Foundation
            import SwiftUI

            struct FirstView: View {
                var body: some View { Text("First") }
            }
            """
        )
        let secondFileURL = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/Second.swift",
            content: """
            import Foundation
            import SwiftUI

            struct SecondView: View {
                var body: some View { Text("Second") }
            }
            """
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let index = try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)
        let foundationModules = index.entities.filter { $0.kind == .moduleImport && $0.name == "Foundation" }
        let swiftUIModules = index.entities.filter { $0.kind == .moduleImport && $0.name == "SwiftUI" }
        let firstFileID = "file:\(firstFileURL.standardizedFileURL.path)"
        let secondFileID = "file:\(secondFileURL.standardizedFileURL.path)"

        #expect(foundationModules.count == 1)
        #expect(swiftUIModules.count == 1)
        #expect(foundationModules.first?.relativePath == ".synthetic-modules/Foundation.swiftmodule")
        #expect(swiftUIModules.first?.relativePath == ".synthetic-modules/SwiftUI.swiftmodule")
        #expect(index.relations.contains {
            $0.sourceID == firstFileID &&
            $0.kind == .imports &&
            index.entity(id: $0.targetID)?.name == "Foundation"
        })
        #expect(index.relations.contains {
            $0.sourceID == secondFileID &&
            $0.kind == .imports &&
            index.entity(id: $0.targetID)?.name == "Foundation"
        })
        #expect(index.relations.contains {
            $0.sourceID == firstFileID &&
            $0.kind == .imports &&
            index.entity(id: $0.targetID)?.name == "SwiftUI"
        })
        #expect(index.relations.contains {
            $0.sourceID == secondFileID &&
            $0.kind == .imports &&
            index.entity(id: $0.targetID)?.name == "SwiftUI"
        })
    }
}
