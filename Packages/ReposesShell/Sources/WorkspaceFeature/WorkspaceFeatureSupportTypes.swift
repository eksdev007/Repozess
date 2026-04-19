import CoreGraphics
import Foundation
import ReposesRepositoryModel
import ReposesRepositoryScanning
import ReposesScene
import ReposesSemanticGraphModel

package struct WorkspaceLoadSnapshot: @unchecked Sendable {
    package let scope: RepositoryScope
    package let index: RepositoryIndex
    package let source: WorkspaceSnapshotSource
    package let diagnostics: WorkspaceLoadDiagnostics
}

package struct WorkspacePreparedPresentation: @unchecked Sendable {
    package let semanticGraphKey: SemanticGraphCacheKey
    package let semanticGraph: SemanticGraph
    package let graphProjectionKey: GraphProjectionCacheKey
    package let graphProjection: SemanticGraphProjection
    package let canvasSceneToken: Int
    package let canvasScene: SemanticCanvasScene
    package let diagnostics: WorkspaceGraphDiagnostics
}

package struct SemanticGraphCacheKey: Hashable {
    package let revision: Int
    package let lens: WorkspaceLens
    package let overviewOverlayLenses: Set<WorkspaceLens>
    package let visibleEdgeKinds: Set<SemanticEdgeKind>?
    package let focusID: String?
    package let searchQuery: String
    package let scopePath: String?
    package let hiddenEdgeKinds: Set<SemanticEdgeKind>
}

package struct OverviewFloorGraphCacheKey: Hashable {
    package let revision: Int
    package let overviewOverlayLenses: Set<WorkspaceLens>
    package let focusID: String?
    package let searchQuery: String
    package let scopePath: String?
}

package struct GraphProjectionCacheKey: Hashable {
    package let semanticGraphKey: SemanticGraphCacheKey
    package let presentationMode: GraphPresentationMode
    package let expandedNodeIDs: Set<String>
    package let layoutStyle: GraphLayoutStyle
    package let layoutScale: CGFloat
}
