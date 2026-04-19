import Foundation
import Testing
import ReposesRepositoryModel
import ReposesRepositoryScanning

@Suite("Repository Scanning")
struct RepositoryScanningTests {
    @Test
    func resolverUsesNearestRepositoryMarker() throws {
        let rootURL = try makeRepositoryFixture()
        let nestedPackageURL = rootURL.appending(path: "Packages/Feature", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: nestedPackageURL, withIntermediateDirectories: true)
        FileManager.default.createFile(
            atPath: nestedPackageURL.appending(path: "Package.swift").path,
            contents: Data("import PackageDescription\n".utf8)
        )

        let nestedSourceURL = nestedPackageURL.appending(path: "Sources/FeatureView.swift")
        try FileManager.default.createDirectory(
            at: nestedSourceURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        FileManager.default.createFile(
            atPath: nestedSourceURL.path,
            contents: Data("struct FeatureView {}\n".utf8)
        )

        let scope = try RepositoryScopeResolver().resolve(from: nestedSourceURL)

        #expect(scope.rootURL == nestedPackageURL.standardizedFileURL)
        #expect(scope.swiftFiles == [nestedSourceURL.standardizedFileURL])
    }

    @Test
    func resolverAppliesIgnoreRulesAndDefaultExclusions() throws {
        let rootURL = try makeRepositoryFixture()
        FileManager.default.createFile(
            atPath: rootURL.appending(path: ".gitignore").path,
            contents: Data("Generated/\n".utf8)
        )
        let appURL = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/App.swift",
            content: "struct App {}\n"
        )
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Generated/Generated.swift",
            content: "struct Generated {}\n"
        )
        _ = try createFile(
            rootURL: rootURL,
            relativePath: ".build/Cache.swift",
            content: "struct Cache {}\n"
        )
        _ = try createFile(
            rootURL: rootURL,
            relativePath: ".graph/Types/Internal.swift",
            content: "struct Internal {}\n"
        )

        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        let relativePaths = scope.swiftFiles.map(scope.ignoreMatcher.relativePath(for:)).sorted()
        let childNames = scope.rootNode.children?.map(\.displayName) ?? []

        #expect(relativePaths == [scope.ignoreMatcher.relativePath(for: appURL)])
        #expect(childNames.contains("Generated") == false)
        #expect(childNames.contains(".build") == false)
        #expect(childNames.contains(".graph") == false)
    }

    @Test
    @MainActor
    func indexStoreCachesByManifest() throws {
        let rootURL = try makeRepositoryFixture()
        _ = try createFile(
            rootURL: rootURL,
            relativePath: "Sources/App.swift",
            content: "struct App {}\n"
        )
        let scope = try RepositoryScopeResolver().resolve(from: rootURL)
        RepositoryIndexStore.shared.clear()
        defer { RepositoryIndexStore.shared.clear() }

        var buildCount = 0
        let first = try RepositoryIndexStore.shared.index(for: scope) {
            buildCount += 1
            return RepositoryIndex(manifest: scope.manifest, entities: [], relations: [])
        }
        let second = try RepositoryIndexStore.shared.index(for: scope) {
            buildCount += 1
            return RepositoryIndex(manifest: scope.manifest, entities: [.init(
                id: "unexpected",
                kind: .structDecl,
                name: "Unexpected",
                displayName: "Unexpected",
                parentID: nil,
                fileURL: rootURL,
                relativePath: "Unexpected.swift",
                location: nil,
                roles: [],
                annotations: [],
                signature: nil,
                evidence: []
            )], relations: [])
        }

        #expect(buildCount == 1)
        #expect(first.entities == second.entities)
    }
}
