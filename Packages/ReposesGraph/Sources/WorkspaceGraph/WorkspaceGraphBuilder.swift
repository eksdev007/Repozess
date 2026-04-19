import Foundation
import ReposesGraphProjection
import ReposesRepositoryModel
import ReposesRepositoryScanning
import ReposesSemanticGraphModel
import ReposesSwiftSyntaxIndexing
import ReposesWorkspaceModel

public struct WorkspaceGraphBuilder {
    public init() {}

    public func build(from root: FileTreeNode) throws -> SemanticGraph {
        let scope = makeScope(from: root)
        let index = try RepositoryIndexStore.shared.index(for: scope, build: {
            try SwiftSyntaxRepositoryIndexer().buildIndex(for: scope)
        })

        return EntityQueryEngine(index: index).semanticGraph(
            lens: .overview,
            focusID: nil,
            searchQuery: ""
        )
    }

    private func makeScope(from root: FileTreeNode) -> RepositoryScope {
        let rootURL = root.url.standardizedFileURL
        let swiftFiles = collectSwiftFiles(in: root)
        let ignoreMatcher = IgnoreMatcher(rootURL: rootURL, rules: [])
        let manifest = RepositoryIndexManifest(
            rootURL: rootURL,
            fingerprint: RepositoryIndexFingerprint.make(
                rootURL: rootURL,
                swiftFiles: swiftFiles
            ),
            swiftFileCount: swiftFiles.count
        )

        return RepositoryScope(
            rootURL: rootURL,
            rootNode: root,
            swiftFiles: swiftFiles,
            manifest: manifest,
            ignoreMatcher: ignoreMatcher
        )
    }

    private func collectSwiftFiles(in node: FileTreeNode) -> [URL] {
        if node.isDirectory == false {
            guard node.url.pathExtension.lowercased() == "swift" else {
                return []
            }

            if node.url.lastPathComponent == "Package.swift" {
                return []
            }

            return [node.url.standardizedFileURL]
        }

        return (node.children ?? []).flatMap(collectSwiftFiles(in:))
    }
}
