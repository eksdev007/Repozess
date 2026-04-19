import Foundation
import Testing
import ReposesRepositoryModel
@testable import ReposesGraphProjection

@Suite("Curated Graph Pipeline")
struct CuratedGraphPipelineTests {
    @Test
    func containmentModeUsesSingleParentHierarchyAndDemotesConformanceToOverlay() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-curated-1", isDirectory: true)
        let sourcesURL = rootURL.appending(path: "Sources", directoryHint: .isDirectory)
        let fileURL = sourcesURL.appending(path: "AnyDropKit.swift")
        let protocolFileURL = sourcesURL.appending(path: "API.swift")
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "fixture-1", swiftFileCount: 2)

        let repository = makeEntity(
            id: "repository:\(rootURL.path)",
            kind: .repository,
            name: "AnyDropKit",
            displayName: "AnyDropKit",
            parentID: nil,
            fileURL: rootURL,
            relativePath: "."
        )
        let sourcesFolder = makeEntity(
            id: "folder:\(sourcesURL.path)",
            kind: .folder,
            name: "Sources",
            displayName: "Sources",
            parentID: repository.id,
            fileURL: sourcesURL,
            relativePath: "Sources"
        )
        let file = makeEntity(
            id: "file:\(fileURL.path)",
            kind: .file,
            name: "AnyDropKit.swift",
            displayName: "AnyDropKit.swift",
            parentID: sourcesFolder.id,
            fileURL: fileURL,
            relativePath: "Sources/AnyDropKit.swift"
        )
        let apiFile = makeEntity(
            id: "file:\(protocolFileURL.path)",
            kind: .file,
            name: "API.swift",
            displayName: "API.swift",
            parentID: sourcesFolder.id,
            fileURL: protocolFileURL,
            relativePath: "Sources/API.swift"
        )

        let concrete = makeEntity(
            id: "struct:AnyDropKit",
            kind: .structDecl,
            name: "AnyDropKit",
            displayName: "AnyDropKit",
            parentID: file.id,
            fileURL: fileURL,
            relativePath: "Sources/AnyDropKit.swift"
        )
        let server = makeEntity(
            id: "class:AnyDropServerControlling",
            kind: .classDecl,
            name: "AnyDropServerControlling",
            displayName: "AnyDropServerControlling",
            parentID: file.id,
            fileURL: fileURL,
            relativePath: "Sources/AnyDropKit.swift"
        )
        let proto = makeEntity(
            id: "protocol:StringSecretStoring",
            kind: .protocolDecl,
            name: "StringSecretStoring",
            displayName: "StringSecretStoring",
            parentID: apiFile.id,
            fileURL: protocolFileURL,
            relativePath: "Sources/API.swift"
        )

        let index = RepositoryIndex(
            manifest: manifest,
            entities: [repository, sourcesFolder, file, apiFile, concrete, server, proto],
            relations: [
                .init(sourceID: repository.id, targetID: sourcesFolder.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: sourcesFolder.id, targetID: file.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: sourcesFolder.id, targetID: apiFile.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: file.id, targetID: concrete.id, kind: .declares, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: file.id, targetID: server.id, kind: .declares, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: server.id, targetID: proto.id, kind: .conformsTo, confidence: 0.95, rationale: "", evidence: [])
            ]
        )

        let result = CuratedGraphPipeline(index: index).build(
            entities: index.entities,
            relations: index.relations,
            searchQuery: ""
        )

        let structuralEdges = result.edges.filter { $0.kind == .structural }
        var incomingStructuralByTarget: [String: Int] = [:]
        for edge in structuralEdges {
            incomingStructuralByTarget[edge.targetID, default: 0] += 1
        }

        #expect(incomingStructuralByTarget.values.allSatisfy { $0 <= 1 })

        let nodeIDs = Set(result.nodes.map(\.id))
        let overlayConformance = result.edges.contains { edge in
            edge.kind == .protocolConformance &&
            nodeIDs.contains(edge.sourceID) &&
            nodeIDs.contains(edge.targetID)
        }
        #expect(overlayConformance)
    }

    @Test
    func deduplicatesCanonicalNodeIdentityBeforeLayout() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-curated-2", isDirectory: true)
        let fileURL = rootURL.appending(path: "Sources/AnyDropKit.swift")
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "fixture-2", swiftFileCount: 1)

        let repository = makeEntity(
            id: "repository:\(rootURL.path)",
            kind: .repository,
            name: "AnyDropKit",
            displayName: "AnyDropKit",
            parentID: nil,
            fileURL: rootURL,
            relativePath: "."
        )
        let file = makeEntity(
            id: "file:\(fileURL.path)",
            kind: .file,
            name: "AnyDropKit.swift",
            displayName: "AnyDropKit.swift",
            parentID: repository.id,
            fileURL: fileURL,
            relativePath: "Sources/AnyDropKit.swift"
        )

        let duplicateA = makeEntity(
            id: "struct:AnyDropKit:1",
            kind: .structDecl,
            name: "AnyDropKit",
            displayName: "AnyDropKit",
            parentID: file.id,
            fileURL: fileURL,
            relativePath: "Sources/AnyDropKit.swift",
            line: 10
        )
        let duplicateB = makeEntity(
            id: "struct:AnyDropKit:2",
            kind: .structDecl,
            name: "AnyDropKit",
            displayName: "AnyDropKit",
            parentID: file.id,
            fileURL: fileURL,
            relativePath: "Sources/AnyDropKit.swift",
            line: 10
        )

        let index = RepositoryIndex(
            manifest: manifest,
            entities: [repository, file, duplicateA, duplicateB],
            relations: [
                .init(sourceID: file.id, targetID: duplicateA.id, kind: .declares, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: file.id, targetID: duplicateB.id, kind: .declares, confidence: 0.9, rationale: "", evidence: [])
            ]
        )

        let result = CuratedGraphPipeline(index: index).build(
            entities: index.entities,
            relations: index.relations,
            searchQuery: ""
        )

        let anyDropKitNodes = result.nodes.filter {
            $0.title == "AnyDropKit" &&
            $0.relativePath == "Sources/AnyDropKit.swift"
        }
        #expect(anyDropKitNodes.count == 1)
        #expect(result.diagnostics.warnings.contains(where: {
            if case .duplicateCanonicalIdentities = $0 { return true }
            return false
        }))
    }

    @Test
    func searchFilterMatchesLabelsAndKeepsAncestorContext() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-curated-3", isDirectory: true)
        let sourcesURL = rootURL.appending(path: "Sources", directoryHint: .isDirectory)
        let fileURL = sourcesURL.appending(path: "SessionStore.swift")
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "fixture-3", swiftFileCount: 1)

        let repository = makeEntity(
            id: "repository:\(rootURL.path)",
            kind: .repository,
            name: "Reposes",
            displayName: "Reposes",
            parentID: nil,
            fileURL: rootURL,
            relativePath: "."
        )
        let folder = makeEntity(
            id: "folder:\(sourcesURL.path)",
            kind: .folder,
            name: "Sources",
            displayName: "Sources",
            parentID: repository.id,
            fileURL: sourcesURL,
            relativePath: "Sources"
        )
        let file = makeEntity(
            id: "file:\(fileURL.path)",
            kind: .file,
            name: "SessionStore.swift",
            displayName: "SessionStore.swift",
            parentID: folder.id,
            fileURL: fileURL,
            relativePath: "Sources/SessionStore.swift"
        )
        let sessionStore = makeEntity(
            id: "struct:SessionStore",
            kind: .structDecl,
            name: "SessionStore",
            displayName: "SessionStore",
            parentID: file.id,
            fileURL: fileURL,
            relativePath: "Sources/SessionStore.swift"
        )
        let other = makeEntity(
            id: "struct:Unrelated",
            kind: .structDecl,
            name: "UnrelatedThing",
            displayName: "UnrelatedThing",
            parentID: file.id,
            fileURL: fileURL,
            relativePath: "Sources/SessionStore.swift",
            line: 40
        )

        let index = RepositoryIndex(
            manifest: manifest,
            entities: [repository, folder, file, sessionStore, other],
            relations: [
                .init(sourceID: repository.id, targetID: folder.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: folder.id, targetID: file.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: file.id, targetID: sessionStore.id, kind: .declares, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: file.id, targetID: other.id, kind: .declares, confidence: 1, rationale: "", evidence: [])
            ]
        )

        let result = CuratedGraphPipeline(index: index).build(
            entities: index.entities,
            relations: index.relations,
            searchQuery: "session"
        )

        let titles = Set(result.nodes.map(\.title))
        #expect(titles.contains("SessionStore"))
        #expect(titles.contains("SessionStore.swift"))
        #expect(titles.contains("Sources"))
        #expect(titles.contains("UnrelatedThing") == false)
    }

    @Test
    func nestedFoldersRemainFoldersInHierarchy() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-curated-4", isDirectory: true)
        let sourcesURL = rootURL.appending(path: "Sources", directoryHint: .isDirectory)
        let featureURL = sourcesURL.appending(path: "Feature", directoryHint: .isDirectory)
        let fileURL = featureURL.appending(path: "Widget.swift")
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "fixture-4", swiftFileCount: 1)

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
        let feature = makeEntity(
            id: "folder:\(featureURL.path)",
            kind: .folder,
            name: "Feature",
            displayName: "Feature",
            parentID: sources.id,
            fileURL: featureURL,
            relativePath: "Sources/Feature"
        )
        let file = makeEntity(
            id: "file:\(fileURL.path)",
            kind: .file,
            name: "Widget.swift",
            displayName: "Widget.swift",
            parentID: feature.id,
            fileURL: fileURL,
            relativePath: "Sources/Feature/Widget.swift"
        )

        let index = RepositoryIndex(
            manifest: manifest,
            entities: [repository, sources, feature, file],
            relations: [
                .init(sourceID: repository.id, targetID: sources.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: sources.id, targetID: feature.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: feature.id, targetID: file.id, kind: .contains, confidence: 1, rationale: "", evidence: [])
            ]
        )

        let result = CuratedGraphPipeline(index: index).build(
            entities: index.entities,
            relations: index.relations,
            searchQuery: ""
        )

        let structural = result.edges.filter { $0.kind == .structural }
        #expect(result.nodes.contains { $0.id == sources.id } == false)
        #expect(result.nodes.contains { $0.id == "group:top:sources" && $0.relativePath == "Sources" })
        #expect(structural.contains { $0.sourceID == "group:top:sources" && $0.targetID == feature.id })
    }

    @Test
    func topLevelGroupDoesNotDuplicateMatchingRootFolderCard() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-curated-dup", isDirectory: true)
        let sourcesURL = rootURL.appending(path: "Sources", directoryHint: .isDirectory)
        let fileURL = sourcesURL.appending(path: "SessionStore.swift")
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "fixture-dup", swiftFileCount: 1)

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
        let file = makeEntity(
            id: "file:\(fileURL.path)",
            kind: .file,
            name: "SessionStore.swift",
            displayName: "SessionStore.swift",
            parentID: sources.id,
            fileURL: fileURL,
            relativePath: "Sources/SessionStore.swift"
        )

        let result = CuratedGraphPipeline(index: RepositoryIndex(
            manifest: manifest,
            entities: [repository, sources, file],
            relations: [
                .init(sourceID: repository.id, targetID: sources.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: sources.id, targetID: file.id, kind: .contains, confidence: 1, rationale: "", evidence: [])
            ]
        )).build(
            entities: [repository, sources, file],
            relations: [
                .init(sourceID: repository.id, targetID: sources.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: sources.id, targetID: file.id, kind: .contains, confidence: 1, rationale: "", evidence: [])
            ],
            searchQuery: ""
        )

        let sourceNodes = result.nodes.filter { $0.title == "Sources" }
        #expect(sourceNodes.count == 1)
        #expect(sourceNodes.first?.id == "group:top:sources")
        #expect(sourceNodes.first?.relativePath == "Sources")
    }

    @Test
    func unusedSyntheticTopGroupsAreNotInjected() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-curated-unused-groups", isDirectory: true)
        let sourcesURL = rootURL.appending(path: "Sources", directoryHint: .isDirectory)
        let fileURL = sourcesURL.appending(path: "App.swift")
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "fixture-unused-groups", swiftFileCount: 1)

        let repository = makeEntity(
            id: "repository:\(rootURL.path)",
            kind: .repository,
            name: "Repo",
            displayName: "Repo",
            parentID: nil,
            fileURL: rootURL,
            relativePath: "."
        )
        let file = makeEntity(
            id: "file:\(fileURL.path)",
            kind: .file,
            name: "App.swift",
            displayName: "App.swift",
            parentID: repository.id,
            fileURL: fileURL,
            relativePath: "Sources/App.swift"
        )

        let result = CuratedGraphPipeline(index: RepositoryIndex(
            manifest: manifest,
            entities: [repository, file],
            relations: [
                .init(sourceID: repository.id, targetID: file.id, kind: .contains, confidence: 1, rationale: "", evidence: [])
            ]
        )).build(
            entities: [repository, file],
            relations: [
                .init(sourceID: repository.id, targetID: file.id, kind: .contains, confidence: 1, rationale: "", evidence: [])
            ],
            searchQuery: ""
        )

        let topGroupIDs = Set(result.nodes.map(\.id).filter { $0.hasPrefix("group:top:") })
        #expect(topGroupIDs == ["group:top:sources"])
    }

    @Test
    func rootFilesDoNotRouteThroughSyntheticSupportGroup() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-curated-root-file", isDirectory: true)
        let fileURL = rootURL.appending(path: "PackageHelpers.swift")
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "fixture-root-file", swiftFileCount: 1)

        let repository = makeEntity(
            id: "repository:\(rootURL.path)",
            kind: .repository,
            name: "Repo",
            displayName: "Repo",
            parentID: nil,
            fileURL: rootURL,
            relativePath: "."
        )
        let file = makeEntity(
            id: "file:\(fileURL.path)",
            kind: .file,
            name: "PackageHelpers.swift",
            displayName: "PackageHelpers.swift",
            parentID: repository.id,
            fileURL: fileURL,
            relativePath: "PackageHelpers.swift"
        )

        let result = CuratedGraphPipeline(index: RepositoryIndex(
            manifest: manifest,
            entities: [repository, file],
            relations: [
                .init(sourceID: repository.id, targetID: file.id, kind: .contains, confidence: 1, rationale: "", evidence: [])
            ]
        )).build(
            entities: [repository, file],
            relations: [
                .init(sourceID: repository.id, targetID: file.id, kind: .contains, confidence: 1, rationale: "", evidence: [])
            ],
            searchQuery: ""
        )

        #expect(result.nodes.contains { $0.id == "group:top:support" } == false)
        #expect(result.edges.contains { $0.sourceID == "pkg:\(rootURL.path)" && $0.targetID == "file:\(fileURL.path)" && $0.kind == .structural })
    }

    @Test
    func foldersDoNotInsertSyntheticFilesGroup() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-curated-files-group", isDirectory: true)
        let featureURL = rootURL.appending(path: "Sources/Feature", directoryHint: .isDirectory)
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "fixture-files-group", swiftFileCount: 4)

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
            id: "folder:\(featureURL.path)",
            kind: .folder,
            name: "Feature",
            displayName: "Feature",
            parentID: repository.id,
            fileURL: featureURL,
            relativePath: "Sources/Feature"
        )
        let files = (1...4).map { index in
            let fileURL = featureURL.appending(path: "File\(index).swift")
            return makeEntity(
                id: "file:\(fileURL.path)",
                kind: .file,
                name: "File\(index).swift",
                displayName: "File\(index).swift",
                parentID: folder.id,
                fileURL: fileURL,
                relativePath: "Sources/Feature/File\(index).swift"
            )
        }
        let relations = files.map { file in
            CodeRelation(sourceID: folder.id, targetID: file.id, kind: .contains, confidence: 1, rationale: "", evidence: [])
        }

        let result = CuratedGraphPipeline(index: RepositoryIndex(
            manifest: manifest,
            entities: [repository, folder] + files,
            relations: relations
        )).build(
            entities: [repository, folder] + files,
            relations: relations,
            searchQuery: ""
        )

        #expect(result.nodes.contains { $0.title == "Files" } == false)
        for file in files {
            #expect(result.edges.contains { $0.sourceID == folder.id && $0.targetID == file.id && $0.kind == .structural })
        }
    }

    @Test
    func foldersDoNotInsertSyntheticTypesGroup() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-curated-types-group", isDirectory: true)
        let fileURL = rootURL.appending(path: "Sources/Feature/FeatureModels.swift")
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "fixture-types-group", swiftFileCount: 1)

        let repository = makeEntity(
            id: "repository:\(rootURL.path)",
            kind: .repository,
            name: "Repo",
            displayName: "Repo",
            parentID: nil,
            fileURL: rootURL,
            relativePath: "."
        )
        let file = makeEntity(
            id: "file:\(fileURL.path)",
            kind: .file,
            name: "FeatureModels.swift",
            displayName: "FeatureModels.swift",
            parentID: repository.id,
            fileURL: fileURL,
            relativePath: "Sources/Feature/FeatureModels.swift"
        )
        let types = (1...4).map { ordinal -> CodeEntity in
            let ordinalText = String(ordinal)
            return makeEntity(
                id: "decl:Sources/Feature/FeatureModels.swift:structDecl:FeatureType\(ordinalText):\(ordinalText)",
                kind: .structDecl,
                name: "FeatureType\(ordinalText)",
                displayName: "FeatureType\(ordinalText)",
                parentID: file.id,
                fileURL: fileURL,
                relativePath: "Sources/Feature/FeatureModels.swift",
                line: ordinal
            )
        }
        let relations = types.map { type in
            CodeRelation(sourceID: file.id, targetID: type.id, kind: .declares, confidence: 1, rationale: "", evidence: [])
        }

        let result = CuratedGraphPipeline(index: RepositoryIndex(
            manifest: manifest,
            entities: [repository, file] + types,
            relations: relations
        )).build(
            entities: [repository, file] + types,
            relations: relations,
            searchQuery: ""
        )

        #expect(result.nodes.contains { $0.title == "Types" } == false)
        #expect(result.nodes.contains { $0.id.contains("group:kind:") } == false)
    }

    @Test
    func fileCannotBecomeParentOfFoldersOrModules() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-curated-5", isDirectory: true)
        let sourcesURL = rootURL.appending(path: "Sources", directoryHint: .isDirectory)
        let fileURL = rootURL.appending(path: "AnyDropKit.swift")
        let nestedFileURL = sourcesURL.appending(path: "Node.swift")
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "fixture-5", swiftFileCount: 2)

        let repository = makeEntity(
            id: "repository:\(rootURL.path)",
            kind: .repository,
            name: "Repo",
            displayName: "Repo",
            parentID: nil,
            fileURL: rootURL,
            relativePath: "."
        )
        let rootFile = makeEntity(
            id: "file:\(fileURL.path)",
            kind: .file,
            name: "AnyDropKit.swift",
            displayName: "AnyDropKit.swift",
            parentID: repository.id,
            fileURL: fileURL,
            relativePath: "AnyDropKit.swift"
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
        let nestedFile = makeEntity(
            id: "file:\(nestedFileURL.path)",
            kind: .file,
            name: "Node.swift",
            displayName: "Node.swift",
            parentID: sources.id,
            fileURL: nestedFileURL,
            relativePath: "Sources/Node.swift"
        )

        let index = RepositoryIndex(
            manifest: manifest,
            entities: [repository, rootFile, sources, nestedFile],
            relations: [
                .init(sourceID: repository.id, targetID: rootFile.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: repository.id, targetID: sources.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
                .init(sourceID: sources.id, targetID: nestedFile.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
                // Invalid structural candidate: root file should not become folder parent.
                .init(sourceID: rootFile.id, targetID: sources.id, kind: .contains, confidence: 1, rationale: "", evidence: [])
            ]
        )

        let result = CuratedGraphPipeline(index: index).build(
            entities: index.entities,
            relations: index.relations,
            searchQuery: ""
        )

        let structural = result.edges.filter { $0.kind == .structural }
        #expect(structural.contains { $0.sourceID == rootFile.id && $0.targetID == sources.id } == false)
    }

    private func makeEntity(
        id: String,
        kind: CodeEntityKind,
        name: String,
        displayName: String,
        parentID: String?,
        fileURL: URL,
        relativePath: String,
        line: Int? = nil
    ) -> CodeEntity {
        CodeEntity(
            id: id,
            kind: kind,
            name: name,
            displayName: displayName,
            parentID: parentID,
            fileURL: fileURL,
            relativePath: relativePath,
            location: line.map { SemanticSourceLocation(fileURL: fileURL, line: $0, column: 1) },
            roles: [],
            annotations: [],
            signature: nil,
            evidence: []
        )
    }
}
