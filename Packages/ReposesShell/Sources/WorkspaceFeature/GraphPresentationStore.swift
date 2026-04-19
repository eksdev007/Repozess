import Foundation
import ReposesScene
import ReposesSemanticGraphModel

package struct CacheResolution<Value> {
    package let value: Value
    package let cacheHit: Bool
    package let elapsedMilliseconds: Double
}

package final class GraphPresentationStore {
    private var semanticGraphCache = SemanticGraphCache()
    private var overviewFloorGraphCache = OverviewFloorGraphCache()
    private var graphProjectionCache = GraphProjectionCache()
    private var canvasSceneCache = CanvasSceneCache()

    package init() {}

    package func invalidateAll() {
        semanticGraphCache.invalidate()
        overviewFloorGraphCache.invalidate()
        graphProjectionCache.invalidate()
        canvasSceneCache.invalidate()
    }

    package func seed(_ presentation: WorkspacePreparedPresentation) {
        semanticGraphCache.seed(
            key: presentation.semanticGraphKey,
            value: presentation.semanticGraph
        )
        graphProjectionCache.seed(
            key: presentation.graphProjectionKey,
            value: presentation.graphProjection
        )
        canvasSceneCache.seed(
            token: presentation.canvasSceneToken,
            value: presentation.canvasScene
        )
    }

    package func semanticGraph(
        for key: SemanticGraphCacheKey,
        build: () -> SemanticGraph
    ) -> CacheResolution<SemanticGraph> {
        semanticGraphCache.resolve(for: key, build: build)
    }

    package func overviewFloorGraph(
        for key: OverviewFloorGraphCacheKey,
        build: () -> SemanticGraph
    ) -> CacheResolution<SemanticGraph> {
        overviewFloorGraphCache.resolve(for: key, build: build)
    }

    package func graphProjection(
        for key: GraphProjectionCacheKey,
        build: () -> SemanticGraphProjection
    ) -> CacheResolution<SemanticGraphProjection> {
        graphProjectionCache.resolve(for: key, build: build)
    }

    package func canvasScene(
        for token: Int,
        build: () -> SemanticCanvasScene
    ) -> CacheResolution<SemanticCanvasScene> {
        canvasSceneCache.resolve(for: token, build: build)
    }
}

private struct SemanticGraphCacheEntry {
    let key: SemanticGraphCacheKey
    let value: SemanticGraph
}

private struct OverviewFloorGraphCacheEntry {
    let key: OverviewFloorGraphCacheKey
    let value: SemanticGraph
}

private struct GraphProjectionCacheEntry {
    let key: GraphProjectionCacheKey
    let value: SemanticGraphProjection
}

private struct CanvasSceneCacheEntry {
    let token: Int
    let value: SemanticCanvasScene
}

private struct SemanticGraphCache {
    private var entry: SemanticGraphCacheEntry?

    mutating func invalidate() {
        entry = nil
    }

    mutating func resolve(
        for key: SemanticGraphCacheKey,
        build: () -> SemanticGraph
    ) -> CacheResolution<SemanticGraph> {
        let start = CFAbsoluteTimeGetCurrent()
        if let entry, entry.key == key {
            return CacheResolution(
                value: entry.value,
                cacheHit: true,
                elapsedMilliseconds: (CFAbsoluteTimeGetCurrent() - start) * 1_000
            )
        }

        let value = build()
        entry = SemanticGraphCacheEntry(key: key, value: value)
        return CacheResolution(
            value: value,
            cacheHit: false,
            elapsedMilliseconds: (CFAbsoluteTimeGetCurrent() - start) * 1_000
        )
    }

    mutating func seed(key: SemanticGraphCacheKey, value: SemanticGraph) {
        entry = SemanticGraphCacheEntry(key: key, value: value)
    }
}

private struct OverviewFloorGraphCache {
    private var entry: OverviewFloorGraphCacheEntry?

    mutating func invalidate() {
        entry = nil
    }

    mutating func resolve(
        for key: OverviewFloorGraphCacheKey,
        build: () -> SemanticGraph
    ) -> CacheResolution<SemanticGraph> {
        let start = CFAbsoluteTimeGetCurrent()
        if let entry, entry.key == key {
            return CacheResolution(
                value: entry.value,
                cacheHit: true,
                elapsedMilliseconds: (CFAbsoluteTimeGetCurrent() - start) * 1_000
            )
        }

        let value = build()
        entry = OverviewFloorGraphCacheEntry(key: key, value: value)
        return CacheResolution(
            value: value,
            cacheHit: false,
            elapsedMilliseconds: (CFAbsoluteTimeGetCurrent() - start) * 1_000
        )
    }
}

private struct GraphProjectionCache {
    private var entry: GraphProjectionCacheEntry?

    mutating func invalidate() {
        entry = nil
    }

    mutating func resolve(
        for key: GraphProjectionCacheKey,
        build: () -> SemanticGraphProjection
    ) -> CacheResolution<SemanticGraphProjection> {
        let start = CFAbsoluteTimeGetCurrent()
        if let entry, entry.key == key {
            return CacheResolution(
                value: entry.value,
                cacheHit: true,
                elapsedMilliseconds: (CFAbsoluteTimeGetCurrent() - start) * 1_000
            )
        }

        let value = build()
        entry = GraphProjectionCacheEntry(key: key, value: value)
        return CacheResolution(
            value: value,
            cacheHit: false,
            elapsedMilliseconds: (CFAbsoluteTimeGetCurrent() - start) * 1_000
        )
    }

    mutating func seed(key: GraphProjectionCacheKey, value: SemanticGraphProjection) {
        entry = GraphProjectionCacheEntry(key: key, value: value)
    }
}

private struct CanvasSceneCache {
    private var entry: CanvasSceneCacheEntry?

    mutating func invalidate() {
        entry = nil
    }

    mutating func resolve(
        for token: Int,
        build: () -> SemanticCanvasScene
    ) -> CacheResolution<SemanticCanvasScene> {
        let start = CFAbsoluteTimeGetCurrent()
        if let entry, entry.token == token {
            return CacheResolution(
                value: entry.value,
                cacheHit: true,
                elapsedMilliseconds: (CFAbsoluteTimeGetCurrent() - start) * 1_000
            )
        }

        let value = build()
        entry = CanvasSceneCacheEntry(token: token, value: value)
        return CacheResolution(
            value: value,
            cacheHit: false,
            elapsedMilliseconds: (CFAbsoluteTimeGetCurrent() - start) * 1_000
        )
    }

    mutating func seed(token: Int, value: SemanticCanvasScene) {
        entry = CanvasSceneCacheEntry(token: token, value: value)
    }
}
