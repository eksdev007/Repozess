import Foundation

package enum WorkspaceIssueSeverity: String, Hashable, Sendable {
    case info
    case warning
    case error
}

package enum WorkspaceIssueCategory: String, Hashable, Sendable {
    case cache
    case indexing
    case graph
    case scene
}

package struct WorkspaceIssue: Identifiable, Hashable, Sendable {
    package let id: String
    package let category: WorkspaceIssueCategory
    package let severity: WorkspaceIssueSeverity
    package let title: String
    package let message: String

    package init(
        id: String,
        category: WorkspaceIssueCategory,
        severity: WorkspaceIssueSeverity,
        title: String,
        message: String
    ) {
        self.id = id
        self.category = category
        self.severity = severity
        self.title = title
        self.message = message
    }
}

package enum WorkspaceCacheStatus: String, Hashable, Sendable {
    case unavailable
    case hit
    case miss
}

package struct WorkspaceLoadDiagnostics: Hashable, Sendable {
    package var cacheStatus: WorkspaceCacheStatus = .unavailable
    package var scopeResolutionMilliseconds: Double?
    package var cacheLookupMilliseconds: Double?
    package var cachedApplyMilliseconds: Double?
    package var freshIndexMilliseconds: Double?
}

package struct WorkspaceGraphDiagnostics: Hashable, Sendable {
    package var semanticGraphMilliseconds: Double?
    package var semanticGraphCacheHit = false
    package var graphProjectionMilliseconds: Double?
    package var graphProjectionCacheHit = false
    package var canvasSceneMilliseconds: Double?
    package var canvasSceneCacheHit = false
}

package struct WorkspaceDiagnostics: Hashable, Sendable {
    package var load = WorkspaceLoadDiagnostics()
    package var graph = WorkspaceGraphDiagnostics()
    package var issues: [WorkspaceIssue] = []

    package mutating func replaceIssues(
        _ issues: [WorkspaceIssue],
        in category: WorkspaceIssueCategory
    ) {
        self.issues.removeAll { $0.category == category }
        self.issues.append(contentsOf: issues)
    }

    package mutating func clearIssues(in category: WorkspaceIssueCategory) {
        issues.removeAll { $0.category == category }
    }
}
