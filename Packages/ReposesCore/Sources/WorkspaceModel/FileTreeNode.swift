import Foundation

public struct FileTreeNode: Identifiable, Hashable, Sendable {
    public let url: URL
    public let isDirectory: Bool
    public let isPackage: Bool
    public let children: [FileTreeNode]?

    public init(url: URL, isDirectory: Bool, isPackage: Bool, children: [FileTreeNode]?) {
        self.url = url
        self.isDirectory = isDirectory
        self.isPackage = isPackage
        self.children = children
    }

    public var id: URL { url }

    public var displayName: String {
        let name = url.lastPathComponent
        return name.isEmpty ? url.path : name
    }

    public var symbolName: String {
        if isDirectory {
            return isPackage ? "archivebox.fill" : "folder.fill"
        }

        switch url.pathExtension.lowercased() {
        case "swift":
            return "swift"
        case "md", "txt", "rtf":
            return "doc.text"
        case "json", "yml", "yaml":
            return "curlybraces"
        case "plist":
            return "list.bullet.rectangle"
        case "png", "jpg", "jpeg", "gif", "heic", "pdf":
            return "photo"
        default:
            return "doc"
        }
    }

    public func node(matching targetURL: URL) -> FileTreeNode? {
        if url.standardizedFileURL == targetURL.standardizedFileURL {
            return self
        }

        guard let children else {
            return nil
        }

        for child in children {
            if let match = child.node(matching: targetURL) {
                return match
            }
        }

        return nil
    }
}
