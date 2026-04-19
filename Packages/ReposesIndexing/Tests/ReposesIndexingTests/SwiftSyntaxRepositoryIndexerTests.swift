import Foundation
import Testing
import ReposesRepositoryModel
import ReposesRepositoryScanning
import ReposesSwiftSyntaxIndexing

@Suite("Swift Syntax Repository Indexer")
struct SwiftSyntaxRepositoryIndexerTests {
    @Test
    func seedIndexContainsOnlyRepositoryHierarchy() throws {
        let rootURL = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: rootURL.appending(path: "Sources", directoryHint: .isDirectory),
            withIntermediateDirectories: true
        )
        let fileURL = rootURL.appending(path: "Sources/App.swift")
        FileManager.default.createFile(
            atPath: fileURL.path,
            contents: Data("struct AppModel {}\n".utf8)
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let seed = SwiftSyntaxRepositoryIndexer().buildSeedIndex(for: scope)

        #expect(seed.entities.contains { $0.kind == .repository })
        #expect(seed.entities.contains { $0.kind == .folder && $0.displayName == "Sources" })
        #expect(seed.entities.contains { $0.kind == .file && $0.displayName == "App.swift" })
        #expect(seed.entities.contains { $0.kind == .structDecl } == false)
        #expect(seed.relations.allSatisfy { $0.kind == .contains })
    }
}
