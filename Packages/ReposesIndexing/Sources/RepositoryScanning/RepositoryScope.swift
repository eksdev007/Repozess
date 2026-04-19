import Foundation
import ReposesRepositoryModel
import ReposesWorkspaceModel

public struct RepositoryScope: Sendable {
    public let rootURL: URL
    public let rootNode: FileTreeNode
    public let swiftFiles: [URL]
    public let manifest: RepositoryIndexManifest
    public let ignoreMatcher: IgnoreMatcher

    public init(
        rootURL: URL,
        rootNode: FileTreeNode,
        swiftFiles: [URL],
        manifest: RepositoryIndexManifest,
        ignoreMatcher: IgnoreMatcher
    ) {
        self.rootURL = rootURL
        self.rootNode = rootNode
        self.swiftFiles = swiftFiles
        self.manifest = manifest
        self.ignoreMatcher = ignoreMatcher
    }
}

public struct RepositoryScopeResolver {
    public init() {}

    public func resolve(from entryURL: URL) throws -> RepositoryScope {
        let standardizedURL = entryURL.standardizedFileURL
        let entryIsDirectory = isDirectoryURL(standardizedURL)
        let candidate = entryIsDirectory ? standardizedURL : standardizedURL.deletingLastPathComponent()
        let rootURL: URL
        if entryIsDirectory {
            rootURL = standardizedURL
        } else {
            rootURL = repositoryRoot(startingAt: candidate) ?? candidate
        }
        let ignoreMatcher = IgnoreMatcher(
            rootURL: rootURL,
            rules: loadIgnoreRules(rootURL: rootURL)
        )
        let rootNode = try FileTreeLoader(ignoreMatcher: ignoreMatcher).loadTree(at: rootURL)
        let swiftFiles = collectSwiftFiles(in: rootNode)
        let manifest = makeManifest(rootURL: rootURL, swiftFiles: swiftFiles)

        return RepositoryScope(
            rootURL: rootURL.standardizedFileURL,
            rootNode: rootNode,
            swiftFiles: swiftFiles,
            manifest: manifest,
            ignoreMatcher: ignoreMatcher
        )
    }

    private func isDirectoryURL(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
        if exists {
            return isDirectory.boolValue
        }

        if let values = try? url.resourceValues(forKeys: [.isDirectoryKey]),
           let value = values.isDirectory {
            return value
        }

        return url.hasDirectoryPath
    }

    private func repositoryRoot(startingAt startURL: URL) -> URL? {
        var currentURL = startURL

        while true {
            if containsRepositoryMarker(at: currentURL) {
                return currentURL
            }

            let parentURL = currentURL.deletingLastPathComponent()
            if parentURL == currentURL {
                return nil
            }

            currentURL = parentURL
        }
    }

    private func containsRepositoryMarker(at url: URL) -> Bool {
        let fileManager = FileManager.default
        let gitURL = url.appending(path: ".git", directoryHint: .isDirectory)
        let packageURL = url.appending(path: "Package.swift")

        if fileManager.fileExists(atPath: gitURL.path) || fileManager.fileExists(atPath: packageURL.path) {
            return true
        }

        guard let children = try? fileManager.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey]) else {
            return false
        }

        return children.contains { childURL in
            let name = childURL.lastPathComponent
            return name.hasSuffix(".xcodeproj") || name.hasSuffix(".xcworkspace")
        }
    }

    private func loadIgnoreRules(rootURL: URL) -> [IgnoreRule] {
        [".gitignore", ".ignore"].flatMap { fileName in
            let fileURL = rootURL.appendingPathComponent(fileName)
            guard let content = try? String(contentsOf: fileURL) else {
                return [IgnoreRule]()
            }

            return content
                .split(whereSeparator: \.isNewline)
                .compactMap { rawLine in
                    let line = String(rawLine).trimmingCharacters(in: .whitespaces)
                    guard line.isEmpty == false, line.hasPrefix("#") == false else {
                        return nil
                    }

                    return IgnoreRule(pattern: line)
                }
        }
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

    private func makeManifest(
        rootURL: URL,
        swiftFiles: [URL]
    ) -> RepositoryIndexManifest {
        return RepositoryIndexManifest(
            rootURL: rootURL.standardizedFileURL,
            fingerprint: RepositoryIndexFingerprint.make(
                rootURL: rootURL,
                swiftFiles: swiftFiles
            ),
            swiftFileCount: swiftFiles.count
        )
    }
}

public struct IgnoreMatcher: Sendable {
    private let rootURL: URL
    private let rules: [IgnoreRule]
    private let defaultExcludedNames: Set<String> = [
        ".DS_Store",
        ".build",
        ".graph",
        ".git",
        ".swiftpm",
        "DerivedData",
        "Pods",
        "node_modules"
    ]

    public init(rootURL: URL, rules: [IgnoreRule]) {
        self.rootURL = rootURL.standardizedFileURL
        self.rules = rules
    }

    public func shouldIgnore(_ url: URL, isDirectory: Bool) -> Bool {
        let standardizedURL = url.standardizedFileURL
        let name = standardizedURL.lastPathComponent
        if defaultExcludedNames.contains(name) {
            return true
        }

        guard standardizedURL.path.hasPrefix(rootURL.path) else {
            return false
        }

        let relativePath = relativePath(for: standardizedURL)
        guard relativePath.isEmpty == false else {
            return false
        }

        var isIgnored = false
        for rule in rules where rule.matches(relativePath: relativePath, basename: name, isDirectory: isDirectory) {
            isIgnored = rule.isNegated == false
        }

        return isIgnored
    }

    public func relativePath(for url: URL) -> String {
        let rootPath = rootURL.path
        let filePath = url.standardizedFileURL.path

        guard filePath.hasPrefix(rootPath) else {
            return url.lastPathComponent
        }

        return String(filePath.dropFirst(rootPath.count))
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
}

public struct IgnoreRule: Sendable {
    public let originalPattern: String
    public let isNegated: Bool
    public let directoryOnly: Bool
    public let anchoredToRoot: Bool
    public let regex: NSRegularExpression?
    public let basenameRegex: NSRegularExpression?

    public init?(pattern: String) {
        let trimmed = pattern.trimmingCharacters(in: .whitespaces)
        guard trimmed.isEmpty == false else {
            return nil
        }

        let isNegated = trimmed.hasPrefix("!")
        let unwrapped = isNegated ? String(trimmed.dropFirst()) : trimmed
        let directoryOnly = unwrapped.hasSuffix("/")
        let anchoredToRoot = unwrapped.hasPrefix("/")
        let normalized = unwrapped
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        guard normalized.isEmpty == false else {
            return nil
        }

        self.originalPattern = normalized
        self.isNegated = isNegated
        self.directoryOnly = directoryOnly
        self.anchoredToRoot = anchoredToRoot
        self.regex = IgnoreRule.makePathRegex(pattern: normalized, anchoredToRoot: anchoredToRoot)
        self.basenameRegex = normalized.contains("/") ? nil : IgnoreRule.makeBasenameRegex(pattern: normalized)
    }

    func matches(relativePath: String, basename: String, isDirectory: Bool) -> Bool {
        if directoryOnly && isDirectory == false {
            return false
        }

        let pathRange = NSRange(relativePath.startIndex..<relativePath.endIndex, in: relativePath)
        if let regex, regex.firstMatch(in: relativePath, range: pathRange) != nil {
            return true
        }

        guard let basenameRegex else {
            return false
        }

        let basenameRange = NSRange(basename.startIndex..<basename.endIndex, in: basename)
        return basenameRegex.firstMatch(in: basename, range: basenameRange) != nil
    }

    private static func makePathRegex(pattern: String, anchoredToRoot: Bool) -> NSRegularExpression? {
        let escaped = regexPattern(from: pattern)
        let prefix = anchoredToRoot ? "^" : "(^|.*/)"
        let expression = "\(prefix)\(escaped)$"
        return try? NSRegularExpression(pattern: expression)
    }

    private static func makeBasenameRegex(pattern: String) -> NSRegularExpression? {
        try? NSRegularExpression(pattern: "^\(regexPattern(from: pattern))$")
    }

    private static func regexPattern(from glob: String) -> String {
        var result = ""
        var index = glob.startIndex

        while index < glob.endIndex {
            let character = glob[index]
            let nextIndex = glob.index(after: index)

            switch character {
            case "*":
                if nextIndex < glob.endIndex && glob[nextIndex] == "*" {
                    result.append(".*")
                    index = glob.index(after: nextIndex)
                    continue
                }

                result.append("[^/]*")
            case "?":
                result.append("[^/]")
            case ".":
                result.append("\\.")
            default:
                if "\\+()^${}|[]".contains(character) {
                    result.append("\\")
                }
                result.append(character)
            }

            index = nextIndex
        }

        return result
    }
}
