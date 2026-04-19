import Foundation

public struct RecentWorkspace: Codable, Hashable, Identifiable {
    public let url: URL

    public init(url: URL) {
        self.url = url.standardizedFileURL
    }

    public var id: String { url.path }
    public var displayName: String { url.lastPathComponent }
}
