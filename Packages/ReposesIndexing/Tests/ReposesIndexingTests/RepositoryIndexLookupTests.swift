import Foundation
import Testing
@testable import ReposesRepositoryModel

@Suite("Repository Index Lookups")
struct RepositoryIndexLookupTests {
    @Test
    func precomputesEntityAndRelationTablesAndRebuildsThemAfterDecoding() throws {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-index-lookups", isDirectory: true)
        let manifest = RepositoryIndexManifest(rootURL: rootURL, fingerprint: "lookup-fixture", swiftFileCount: 1)

        let repository = makeEntity(
            id: "repository:\(rootURL.path)",
            kind: .repository,
            name: "Reposes",
            displayName: "Reposes",
            parentID: nil,
            fileURL: rootURL,
            relativePath: ""
        )
        let fileURL = rootURL.appending(path: "Sources/Feature.swift")
        let file = makeEntity(
            id: "file:\(fileURL.path)",
            kind: .file,
            name: "Feature.swift",
            displayName: "Feature.swift",
            parentID: repository.id,
            fileURL: fileURL,
            relativePath: "Sources/Feature.swift"
        )
        let type = makeEntity(
            id: "decl:Sources/Feature.swift:structDecl:FeatureView:3",
            kind: .structDecl,
            name: "FeatureView",
            displayName: "FeatureView",
            parentID: file.id,
            fileURL: fileURL,
            relativePath: "Sources/Feature.swift",
            line: 3
        )
        let method = makeEntity(
            id: "decl:Sources/Feature.swift:method:render:5",
            kind: .method,
            name: "render",
            displayName: "render",
            parentID: type.id,
            fileURL: fileURL,
            relativePath: "Sources/Feature.swift",
            line: 5
        )

        let relations: [CodeRelation] = [
            .init(sourceID: repository.id, targetID: file.id, kind: .contains, confidence: 1, rationale: "", evidence: []),
            .init(sourceID: file.id, targetID: type.id, kind: .declares, confidence: 1, rationale: "", evidence: []),
            .init(sourceID: type.id, targetID: method.id, kind: .hasMember, confidence: 1, rationale: "", evidence: [])
        ]

        let original = RepositoryIndex(
            manifest: manifest,
            entities: [repository, file, type, method],
            relations: relations
        )

        #expect(original.entitiesByID[type.id]?.displayName == "FeatureView")
        #expect(original.childEntitiesByParentID[file.id]?.map(\.id) == [type.id])
        #expect(original.outgoingRelationsBySourceID[type.id]?.map(\.targetID) == [method.id])
        #expect(original.incomingRelationsByTargetID[type.id]?.map(\.sourceID) == [file.id])
        #expect(original.entitiesByFilePath[fileURL.standardizedFileURL.path]?.count == 3)
        #expect(original.parentChain(for: method.id).map(\.id) == [method.id, type.id, file.id, repository.id])

        let encoded = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(RepositoryIndex.self, from: encoded)

        #expect(decoded.entitiesByID[type.id]?.displayName == "FeatureView")
        #expect(decoded.childEntities(of: file.id, kind: .structDecl).map(\.id) == [type.id])
        #expect(decoded.outgoingRelations(from: type.id, kind: .hasMember).map(\.targetID) == [method.id])
        #expect(decoded.entitiesByFilePath[fileURL.standardizedFileURL.path]?.map(\.id) == [file.id, method.id, type.id])
    }

    private func makeEntity(
        id: String,
        kind: CodeEntityKind,
        name: String,
        displayName: String,
        parentID: String?,
        fileURL: URL,
        relativePath: String,
        line: Int = 1
    ) -> CodeEntity {
        CodeEntity(
            id: id,
            kind: kind,
            name: name,
            displayName: displayName,
            parentID: parentID,
            fileURL: fileURL,
            relativePath: relativePath,
            location: SemanticSourceLocation(fileURL: fileURL, line: line, column: 1),
            roles: [],
            annotations: [],
            signature: nil,
            evidence: []
        )
    }
}
