import Foundation
import ReposesRepositoryModel
import ReposesRepositoryScanning
import ReposesSwiftSyntaxIndexing

package struct WorkspaceOpenPreparation: Sendable {
    package let scope: RepositoryScope
    package let cachedIndex: RepositoryIndex?
    package let diagnostics: WorkspaceLoadDiagnostics
}

package enum WorkspaceSnapshotSource: Sendable {
    case cached
    case progressive
    case fresh
}

package struct WorkspaceLoader {
    package init() {}

    package func prepareWorkspaceOpen(from entryURL: URL) async throws -> WorkspaceOpenPreparation {
        try await Task.detached(priority: .utility) {
            let scopeStart = CFAbsoluteTimeGetCurrent()
            let scope = try RepositoryScopeResolver().resolve(from: entryURL)
            let scopeResolutionMilliseconds = (CFAbsoluteTimeGetCurrent() - scopeStart) * 1_000

            let cacheStart = CFAbsoluteTimeGetCurrent()
            RepositoryIndexStore.shared.prewarmFromDisk(for: scope.manifest)
            let cachedIndex = RepositoryIndexStore.shared.cachedIndex(for: scope.manifest)
            let cacheLookupMilliseconds = (CFAbsoluteTimeGetCurrent() - cacheStart) * 1_000

            var diagnostics = WorkspaceLoadDiagnostics()
            diagnostics.scopeResolutionMilliseconds = scopeResolutionMilliseconds
            diagnostics.cacheLookupMilliseconds = cacheLookupMilliseconds
            diagnostics.cacheStatus = cachedIndex == nil ? .miss : .hit

            return WorkspaceOpenPreparation(
                scope: scope,
                cachedIndex: cachedIndex,
                diagnostics: diagnostics
            )
        }.value
    }

    package func refreshWorkspaceSnapshot(
        for scope: RepositoryScope,
        progress: (@Sendable (RepositoryIndexingProgress) -> Void)? = nil,
        progressiveIndex: (@Sendable (RepositoryIndex) -> Void)? = nil
    ) async throws -> WorkspaceLoadSnapshot {
        try await Task.detached(priority: .utility) {
            let buildStart = CFAbsoluteTimeGetCurrent()
            let index = try RepositoryIndexStore.shared.refreshIndex(for: scope) {
                try SwiftSyntaxRepositoryIndexer().buildIndex(
                    for: scope,
                    progress: progress,
                    progressiveIndex: progressiveIndex
                )
            }
            let buildMilliseconds = (CFAbsoluteTimeGetCurrent() - buildStart) * 1_000

            var diagnostics = WorkspaceLoadDiagnostics()
            diagnostics.cacheStatus = .miss
            diagnostics.freshIndexMilliseconds = buildMilliseconds

            return WorkspaceLoadSnapshot(
                scope: scope,
                index: index,
                source: .fresh,
                diagnostics: diagnostics
            )
        }.value
    }
}
