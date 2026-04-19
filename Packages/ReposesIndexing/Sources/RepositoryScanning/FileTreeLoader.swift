import Foundation
import ReposesWorkspaceModel

public struct FileTreeLoader {
    private let fileManager = FileManager.default
    private let ignoreMatcher: IgnoreMatcher?

    public init(ignoreMatcher: IgnoreMatcher? = nil) {
        self.ignoreMatcher = ignoreMatcher
    }

    public func loadTree(at rootURL: URL) throws -> FileTreeNode {
        try loadNode(at: rootURL.standardizedFileURL)
    }

    private func loadNode(at url: URL) throws -> FileTreeNode {
        let values = try url.resourceValues(forKeys: [
            .isDirectoryKey,
            .isPackageKey,
            .isHiddenKey
        ])

        let isDirectory = values.isDirectory ?? false
        let isPackage = values.isPackage ?? false

        guard isDirectory, isPackage == false else {
            return FileTreeNode(
                url: url,
                isDirectory: isDirectory,
                isPackage: isPackage,
                children: nil
            )
        }

        let childURLs = try fileManager.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey, .isHiddenKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        )
        .filter(shouldInclude)
        .sorted(by: sortOrder)

        let children = try childURLs.map { childURL in
            try loadNode(at: childURL)
        }

        return FileTreeNode(
            url: url,
            isDirectory: true,
            isPackage: false,
            children: children
        )
    }

    private func shouldInclude(_ url: URL) -> Bool {
        guard let ignoreMatcher else {
            return true
        }

        let values = try? url.resourceValues(forKeys: [.isDirectoryKey])
        let isDirectory = values?.isDirectory ?? false
        return ignoreMatcher.shouldIgnore(url, isDirectory: isDirectory) == false
    }

    private func sortOrder(lhs: URL, rhs: URL) -> Bool {
        let lhsValues = try? lhs.resourceValues(forKeys: [.isDirectoryKey])
        let rhsValues = try? rhs.resourceValues(forKeys: [.isDirectoryKey])
        let lhsIsDirectory = lhsValues?.isDirectory ?? false
        let rhsIsDirectory = rhsValues?.isDirectory ?? false

        if lhsIsDirectory != rhsIsDirectory {
            return lhsIsDirectory && rhsIsDirectory == false
        }

        return lhs.lastPathComponent.localizedStandardCompare(rhs.lastPathComponent) == .orderedAscending
    }
}
