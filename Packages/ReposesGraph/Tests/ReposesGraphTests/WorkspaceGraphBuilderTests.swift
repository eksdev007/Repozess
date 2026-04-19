import Foundation
import Testing
import ReposesRepositoryModel
import ReposesRepositoryScanning
import ReposesSemanticGraphModel
@testable import ReposesWorkspaceGraph

@Suite("Workspace Graph Builder")
struct WorkspaceGraphBuilderTests {
    @Test
    func builderAssignsHigherWeightToRepeatedNearbyReferences() throws {
        let rootURL = try makeWorkspace(
            files: [
                "Sources/DashboardView.swift": """
                import SwiftUI

                struct DashboardView: View {
                    @Binding var sessionStore: SessionStore

                    var body: some View {
                        Text(sessionStore.repositories.joined())
                    }

                    func connect() {
                        _ = SessionStore.self
                        _ = SessionStore.self
                    }
                }
                """,
                "Sources/SessionStore.swift": """
                @Observable
                final class SessionStore {
                    var repositories: [String] = []
                }
                """
            ]
        )

        let graph = try WorkspaceGraphBuilder().build(from: try FileTreeLoader().loadTree(at: rootURL))
        let dashboardNode = try #require(graph.nodes.first { $0.title == "DashboardView" })
        let sessionNode = try #require(graph.nodes.first { $0.title == "SessionStore" })
        let edge = try #require(graph.edges.first {
            $0.sourceID == dashboardNode.id && $0.targetID == sessionNode.id
        })

        #expect(edge.kind == .binding)
        #expect(edge.weight > 0.9)
    }

    @Test
    func builderEmitsDeterministicSingleEdgePerSourceTargetPair() throws {
        let rootURL = try makeWorkspace(
            files: [
                "Sources/SessionStore.swift": """
                @Observable
                final class SessionStore {
                    var service: RepositoryService?
                }
                """,
                "Sources/RepositoryService.swift": """
                actor RepositoryService {
                    func load() async {}
                }
                """,
                "Sources/DashboardView.swift": """
                import SwiftUI

                struct DashboardView: View {
                    @State private var store = SessionStore()

                    var body: some View {
                        Text(\"Demo\")
                    }

                    func refresh() async {
                        await RepositoryService().load()
                        _ = SessionStore.self
                    }
                }
                """
            ]
        )

        let graph = try WorkspaceGraphBuilder().build(from: try FileTreeLoader().loadTree(at: rootURL))
        let dashboardNode = try #require(graph.nodes.first { $0.title == "DashboardView" })
        let outgoingEdges = graph.edges.filter { $0.sourceID == dashboardNode.id }
        let uniqueTargetIDs = Set(outgoingEdges.map(\.targetID))

        #expect(uniqueTargetIDs.count == 2)
        #expect(outgoingEdges == outgoingEdges.sorted { lhs, rhs in
            if lhs.kind != rhs.kind {
                return lhs.kind.rawValue.localizedStandardCompare(rhs.kind.rawValue) == .orderedAscending
            }

            return lhs.targetID.localizedStandardCompare(rhs.targetID) == .orderedAscending
        })
    }

    @Test
    func builderSkipsAmbiguousTargetTitles() throws {
        let rootURL = try makeWorkspace(
            files: [
                "Sources/Feature/SharedStore.swift": """
                final class SharedStore {
                    var repositories: [String] = []
                }
                """,
                "Sources/Support/SharedStore.swift": """
                final class SharedStore {
                    var selection: String = ""
                }
                """,
                "Sources/DashboardView.swift": """
                import SwiftUI

                struct DashboardView: View {
                    var body: some View {
                        Text("Demo")
                    }

                    func open() {
                        _ = SharedStore.self
                    }
                }
                """
            ]
        )

        let graph = try WorkspaceGraphBuilder().build(from: try FileTreeLoader().loadTree(at: rootURL))
        let dashboardNode = try #require(graph.nodes.first { $0.title == "DashboardView" })

        #expect(graph.edges.contains(where: { $0.sourceID == dashboardNode.id }) == false)
    }

    @Test
    func builderProducesInsightOrientedEvidence() throws {
        let rootURL = try makeWorkspace(
            files: [
                "Sources/DashboardView.swift": """
                import SwiftUI

                @MainActor
                struct DashboardView: View {
                    @State private var query = ""

                    var body: some View {
                        Text(query)
                    }

                    func refresh() async {}
                }
                """
            ]
        )

        let graph = try WorkspaceGraphBuilder().build(from: try FileTreeLoader().loadTree(at: rootURL))
        let dashboardNode = try #require(graph.nodes.first { $0.title == "DashboardView" })

        #expect(dashboardNode.evidence.isEmpty == false)
        #expect(dashboardNode.evidence.allSatisfy { $0.extractor == "swift-syntax" })
        #expect(dashboardNode.evidence.contains(where: { $0.rationale.contains("DashboardView is declared in") }))
        #expect(dashboardNode.evidence.contains(where: { $0.rationale.contains("@MainActor") }))
    }

    private func makeWorkspace(files: [String: String]) throws -> URL {
        let rootURL = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString, directoryHint: .isDirectory)

        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)

        for (relativePath, content) in files {
            let fileURL = rootURL.appending(path: relativePath)
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            FileManager.default.createFile(
                atPath: fileURL.path,
                contents: Data(content.utf8)
            )
        }

        return rootURL
    }
}
