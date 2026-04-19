import Observation
import ReposesGeometry
import ReposesGraphProjection
import ReposesRepositoryModel
import ReposesRepositoryScanning
import ReposesSemanticGraphModel
import ReposesScene
import ReposesSwiftSyntaxIndexing
import ReposesWorkspaceModel
import ReposesShellSupport
import SwiftUI

@MainActor
@Observable
package final class WorkspaceState {
    package static let minimumZoom: CGFloat = 0.01
    package static let maximumZoom: CGFloat = 4.0
    package static let zoomStep: CGFloat = 1.12
    private static let recentsKey = "\(AppBrand.defaultsPrefix).recentWorkspaces"

    package var sidebarVisible = true
    package var inspectorVisible = true
    package var workspaceRoot: FileTreeNode?
    package var selectedItemURL: URL?
    package var graphScopeURL: URL?
    package var loadErrorMessage: String?
    package private(set) var diagnostics = WorkspaceDiagnostics()
    package var zoomScale: CGFloat = 1.0
    package var zoomRequestToken: Int = 0
    package var viewport = CanvasViewport.empty
    package var activeLens: WorkspaceLens = .overview {
        didSet {
            let previousEffectiveLens = Self.effectiveGraphLens(
                presentationMode: effectivePresentationMode
            )
            let currentEffectiveLens = Self.effectiveGraphLens(
                presentationMode: effectivePresentationMode
            )
            guard previousEffectiveLens != currentEffectiveLens else {
                return
            }

            let previousSelection = selectedSemanticNodeID
            let nextGraph = queryEngine.semanticGraph(
                lens: currentEffectiveLens,
                focusID: graphSelectionFocusID(from: previousSelection),
                searchQuery: searchQuery,
                scopeRootURL: graphScopeURL
            )

            if let previousSelection, nextGraph.node(id: previousSelection) != nil {
                selectedSemanticNodeID = previousSelection
            } else {
                selectedSemanticNodeID = queryEngine.preferredGraphEntityID(
                    forFileURL: selectedItemURL,
                    lens: currentEffectiveLens
                )
            }

            expandedSemanticNodeIDs = Set(expandedSemanticNodeIDs.filter { nextGraph.node(id: $0) != nil })
        }
    }
    package var searchText = "" {
        didSet {
            scheduleSearchRefresh()
        }
    }
    package var searchQuery = ""
    package var presentationMode: GraphPresentationMode = .directExpanded {
        didSet {
            let surfacedMode = presentationMode.surfacedMode
            if presentationMode != surfacedMode {
                presentationMode = surfacedMode
                return
            }

            preferences.defaultGraphPresentationMode = surfacedMode
        }
    }
    package var graphLayoutStyle: GraphLayoutStyle = .topDown {
        didSet {
            preferences.defaultGraphLayoutStyle = graphLayoutStyle
        }
    }
    package var graphLegendVisible = false {
        didSet {
            preferences.showsGraphLegend = graphLegendVisible
        }
    }
    package var debugEdgeSheetPresented = false
    package var hiddenEdgeKinds: Set<SemanticEdgeKind> = []
    package var recentWorkspaces: [RecentWorkspace]
    package var repositoryIndex = RepositoryIndex.empty
    package var selectedSemanticNodeID: String?
    package var expandedSemanticNodeIDs: Set<String> = []
    package var assistantContextNodeIDs: [String] = []
    package var assistantContextCaptureMode = false
    package var cameraFitToken: Int = 0
    package var cameraFitZoomOverride: CGFloat?
    package var cameraCenterRequestToken: Int = 0
    package var cameraCenterRequestPoint: CGPoint?
    package var focusRevealToken: Int = 0
    package var semanticGraphRevision: Int = 0
    package var isIndexingWorkspace = false
    package var indexingStatusMessage: String?
    package private(set) var floors: [FloorRecord] = FloorRecord.defaultFloors()
    package private(set) var activeFloorID: String
    package private(set) var floorOverviewVisible = false

    @ObservationIgnored
    private let userDefaults: UserDefaults

    package let preferences: ReposesPreferences

    @ObservationIgnored
    private let viewportEpsilon: CGFloat = 0.001
    @ObservationIgnored
    private let floorSnapshotCaptureInterval: CFTimeInterval = 1.0 / 8.0

    @ObservationIgnored
    private var queryEngine = EntityQueryEngine(index: .empty)
    @ObservationIgnored
    private var lastFloorSnapshotCaptureAt: CFTimeInterval = 0

    @ObservationIgnored
    private var indexingTask: Task<Void, Never>?

    @ObservationIgnored
    private var postIndexSelectionTask: Task<Void, Never>?

    @ObservationIgnored
    private var searchDebounceTask: Task<Void, Never>?

    @ObservationIgnored
    private var currentOpenRequestID = UUID()

    @ObservationIgnored
    private let workspaceLoader = WorkspaceLoader()

    @ObservationIgnored
    private let graphPresentationStore = GraphPresentationStore()

    @ObservationIgnored
    private let floorCameraStore = FloorCameraStore()

    @ObservationIgnored
    private var floorSnapshots: [String: FloorSnapshot] = [:]

    private struct PresentationBuildRequest: Sendable {
        let revision: Int
        let lens: WorkspaceLens
        let overviewOverlayLenses: Set<WorkspaceLens>
        let visibleEdgeKinds: Set<SemanticEdgeKind>?
        let focusID: String?
        let searchQuery: String
        let scopePath: String?
        let scopeRootURL: URL?
        let hiddenEdgeKinds: Set<SemanticEdgeKind>
        let presentationMode: GraphPresentationMode
        let expandedNodeIDs: Set<String>
        let layoutStyle: GraphLayoutStyle
        let layoutScale: CGFloat
        let canvasSceneToken: Int
        let cardScale: CGFloat
    }

    package init(
        userDefaults: UserDefaults = .standard,
        preferences: ReposesPreferences? = nil
    ) {
        let initialFloors = FloorRecord.defaultFloors()
        let initialGroundFloor = initialFloors[0]
        self.userDefaults = userDefaults
        self.preferences = preferences ?? ReposesPreferences(userDefaults: userDefaults)
        self.recentWorkspaces = Self.loadRecents(from: userDefaults)
        self.floors = initialFloors
        self.activeFloorID = initialGroundFloor.id
        self.sidebarVisible = self.preferences.autoShowSidebarOnOpen
        self.inspectorVisible = self.preferences.autoShowInspectorOnOpen
        self.activeLens = initialGroundFloor.focusLens
        self.presentationMode = self.preferences.defaultGraphPresentationMode
        self.graphLayoutStyle = self.preferences.defaultGraphLayoutStyle
        self.graphLegendVisible = self.preferences.showsGraphLegend
        let initialZoom = clampedInitialGraphZoom()
        self.zoomScale = initialZoom
        self.viewport = CanvasViewport.empty.withZoom(initialZoom)
    }

    package var workspaceTitle: String {
        workspaceRoot?.displayName ?? AppBrand.displayName
    }

    package var activeFloor: FloorRecord? {
        floors.first(where: { $0.id == activeFloorID })
    }

    package var sortedFloors: [FloorRecord] {
        floors.sorted { lhs, rhs in
            if lhs.order != rhs.order {
                return lhs.order < rhs.order
            }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    package var selectedNode: FileTreeNode? {
        guard
            let workspaceRoot,
            let selectedItemURL
        else {
            return nil
        }

        return workspaceRoot.node(matching: selectedItemURL)
    }

    package var graphScopeLabel: String? {
        guard let graphScopeURL else {
            return nil
        }

        guard let workspaceRoot else {
            return graphScopeURL.lastPathComponent
        }

        let rootPath = workspaceRoot.url.standardizedFileURL.path
        let scopePath = graphScopeURL.standardizedFileURL.path
        if scopePath.hasPrefix(rootPath) == false {
            return graphScopeURL.lastPathComponent
        }

        let relativeScope = String(scopePath.dropFirst(rootPath.count))
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return relativeScope.isEmpty ? workspaceRoot.displayName : relativeScope
    }

    package var selectedSemanticNode: SemanticNode? {
        if let selectedSemanticNodeID,
           let node = semanticGraph.node(id: selectedSemanticNodeID) {
            return node
        }

        return nil
    }

    package var assistantContextNodes: [SemanticNode] {
        assistantContextNodeIDs.compactMap { queryEngine.semanticNode(id: $0) ?? semanticGraph.node(id: $0) }
    }

    private var effectiveGraphLens: WorkspaceLens {
        Self.effectiveGraphLens(presentationMode: effectivePresentationMode)
    }

    package var displayedPresentationMode: GraphPresentationMode {
        effectivePresentationMode
    }

    private var effectivePresentationMode: GraphPresentationMode {
        preferences.usesDogfoodGraphMode ? .dogfood : presentationMode
    }

    private var graphSelectionFocusID: String? {
        graphSelectionFocusID(from: selectedSemanticNodeID)
    }

    private func graphSelectionFocusID(from selectionID: String?) -> String? {
        effectivePresentationMode == .directExpanded ? nil : selectionID
    }

    private static func effectiveGraphLens(
        presentationMode: GraphPresentationMode
    ) -> WorkspaceLens {
        presentationMode == .simple ? .dependencies : .overview
    }

    private var projectionExpandedNodeIDs: Set<String> {
        effectivePresentationMode == .directExpanded ? [] : expandedSemanticNodeIDs
    }

    package var semanticGraph: SemanticGraph {
        let key = SemanticGraphCacheKey(
            revision: semanticGraphRevision,
            lens: effectiveGraphLens,
            overviewOverlayLenses: groundOverviewOverlayLenses,
            visibleEdgeKinds: activeFloorVisibleEdgeKinds,
            focusID: graphSelectionFocusID,
            searchQuery: searchQuery,
            scopePath: graphScopeURL?.standardizedFileURL.path,
            hiddenEdgeKinds: hiddenEdgeKinds
        )
        let resolution = graphPresentationStore.semanticGraph(for: key) {
            makeSemanticGraph()
        }
        return resolution.value
    }

    package var mermaidExportGraph: SemanticGraph {
        return semanticGraph
    }

    package var graphProjection: SemanticGraphProjection {
        let semanticGraphKey = SemanticGraphCacheKey(
            revision: semanticGraphRevision,
            lens: effectiveGraphLens,
            overviewOverlayLenses: groundOverviewOverlayLenses,
            visibleEdgeKinds: activeFloorVisibleEdgeKinds,
            focusID: graphSelectionFocusID,
            searchQuery: searchQuery,
            scopePath: graphScopeURL?.standardizedFileURL.path,
            hiddenEdgeKinds: hiddenEdgeKinds
        )
        let key = GraphProjectionCacheKey(
            semanticGraphKey: semanticGraphKey,
            presentationMode: effectivePresentationMode,
            expandedNodeIDs: projectionExpandedNodeIDs,
            layoutStyle: graphLayoutStyle,
            layoutScale: graphLayoutScale
        )

        let resolution = graphPresentationStore.graphProjection(for: key) {
            semanticGraph.projection(
                lens: effectiveGraphLens,
                selectedNodeID: graphSelectionFocusID,
                expandedNodeIDs: projectionExpandedNodeIDs,
                presentationMode: effectivePresentationMode,
                layoutStyle: graphLayoutStyle,
                layoutScale: graphLayoutScale
            )
        }
        return resolution.value
    }

    package var canvasScene: SemanticCanvasScene {
        let token = canvasContentToken
        let resolution = graphPresentationStore.canvasScene(for: token) {
            SemanticCanvasSceneBuilder().build(
                from: graphProjection,
                cardScale: CGFloat(preferences.graphCardScale)
            )
        }
        return resolution.value
    }

    package var canvasContentToken: Int {
        var hasher = Hasher()
        hasher.combine(semanticGraphRevision)
        hasher.combine(activeFloorID)
        hasher.combine(activeLens)
        hasher.combine(groundOverviewOverlayLenses)
        hasher.combine(selectedSemanticNodeID)
        hasher.combine(searchQuery)
        hasher.combine(effectivePresentationMode)
        hasher.combine(graphLayoutStyle)
        hasher.combine(expandedSemanticNodeIDs)
        hasher.combine(graphScopeURL?.standardizedFileURL.path)
        hasher.combine(hiddenEdgeKinds)
        hasher.combine(preferences.usesDogfoodGraphMode)
        hasher.combine(preferences.graphSpreadScale)
        hasher.combine(preferences.mindMapSpreadScale)
        hasher.combine(preferences.graphCardScale)
        return hasher.finalize()
    }

    private func preparedCanvasContentToken(
        for revision: Int,
        selectedNodeID: String? = nil
    ) -> Int {
        var hasher = Hasher()
        hasher.combine(revision)
        hasher.combine(activeFloorID)
        hasher.combine(activeLens)
        hasher.combine(groundOverviewOverlayLenses)
        hasher.combine(selectedNodeID ?? selectedSemanticNodeID)
        hasher.combine(searchQuery)
        hasher.combine(effectivePresentationMode)
        hasher.combine(graphLayoutStyle)
        hasher.combine(expandedSemanticNodeIDs)
        hasher.combine(graphScopeURL?.standardizedFileURL.path)
        hasher.combine(hiddenEdgeKinds)
        hasher.combine(preferences.usesDogfoodGraphMode)
        hasher.combine(preferences.graphSpreadScale)
        hasher.combine(preferences.mindMapSpreadScale)
        hasher.combine(preferences.graphCardScale)
        return hasher.finalize()
    }

    private func makePresentationBuildRequest(
        for revision: Int,
        selectedNodeID: String? = nil
    ) -> PresentationBuildRequest {
        let effectiveLens = effectiveGraphLens
        let selectionID = selectedNodeID ?? selectedSemanticNodeID
        let focusID = graphSelectionFocusID(from: selectionID)
        let visibleEdgeKinds = effectiveLens == .overview ? activeFloor?.visibleEdgeKinds : nil
        return PresentationBuildRequest(
            revision: revision,
            lens: effectiveLens,
            overviewOverlayLenses: groundOverviewOverlayLenses,
            visibleEdgeKinds: visibleEdgeKinds,
            focusID: focusID,
            searchQuery: searchQuery,
            scopePath: graphScopeURL?.standardizedFileURL.path,
            scopeRootURL: graphScopeURL,
            hiddenEdgeKinds: hiddenEdgeKinds,
            presentationMode: effectivePresentationMode,
            expandedNodeIDs: projectionExpandedNodeIDs,
            layoutStyle: graphLayoutStyle,
            layoutScale: graphLayoutScale,
            canvasSceneToken: preparedCanvasContentToken(for: revision, selectedNodeID: selectedNodeID),
            cardScale: CGFloat(preferences.graphCardScale)
        )
    }

    private var graphLayoutScale: CGFloat {
        let baseScale = preferences.graphSpreadScale * preferences.graphCardScale
        if graphLayoutStyle == .mindMap {
            return min(max(CGFloat(baseScale * preferences.mindMapSpreadScale), 0.6), 12.0)
        }
        return min(max(CGFloat(baseScale), 0.6), 6.0)
    }

    package func setSidebarVisibility(_ isVisible: Bool) {
        sidebarVisible = isVisible
    }

    package func toggleOverviewOverlay(_ lens: WorkspaceLens) {
        guard overviewOverlayCandidates.contains(lens) else {
            return
        }

        guard let groundIndex = floors.firstIndex(where: { $0.order == 0 }) else {
            return
        }

        guard activeFloor?.focusLens == .overview else {
            return
        }

        if floors[groundIndex].overlayLenses.contains(lens) {
            floors[groundIndex].overlayLenses.remove(lens)
        } else {
            floors[groundIndex].overlayLenses.insert(lens)
        }
    }

    package var overviewOverlayCandidates: [WorkspaceLens] {
        [.swiftUI, .protocols, .concurrency]
    }

    package var overviewOverlayLenses: Set<WorkspaceLens> {
        groundOverviewOverlayLenses
    }

    private var groundOverviewOverlayLenses: Set<WorkspaceLens> {
        guard let groundFloor = floors.first(where: { $0.order == 0 }) else {
            return normalizedOverviewOverlayLenses(Set(overviewOverlayCandidates))
        }
        return normalizedOverviewOverlayLenses(groundFloor.overlayLenses)
    }

    private var activeFloorVisibleEdgeKinds: Set<SemanticEdgeKind>? {
        guard effectiveGraphLens == .overview else {
            return nil
        }
        return activeFloor?.visibleEdgeKinds
    }

    package func toggleInspector() {
        inspectorVisible.toggle()
    }

    package func presentDebugEdgeSheet() {
        debugEdgeSheetPresented = true
    }

    package func toggleEdgeKindVisibility(_ kind: SemanticEdgeKind) {
        if hiddenEdgeKinds.contains(kind) {
            hiddenEdgeKinds.remove(kind)
        } else {
            hiddenEdgeKinds.insert(kind)
        }
    }

    package func setAllEdgeKindsVisible() {
        hiddenEdgeKinds.removeAll()
    }

    package func hideAllEdgeKinds() {
        hiddenEdgeKinds = Set(SemanticEdgeKind.allCases)
    }

    package func zoomIn() {
        setZoom(zoomScale * Self.zoomStep)
    }

    package func zoomOut() {
        setZoom(zoomScale / Self.zoomStep)
    }

    package func resetZoom() {
        setZoom(1.0)
    }

    package func setZoom(_ zoom: CGFloat) {
        let clampedZoom = min(max(zoom, Self.minimumZoom), Self.maximumZoom)
        var issuedZoomRequest = false

        if zoomScale != clampedZoom {
            zoomScale = clampedZoom
            issuedZoomRequest = true
        }

        if viewport.zoomScale != clampedZoom {
            viewport = viewport.withZoom(clampedZoom)
        }

        if issuedZoomRequest {
            zoomRequestToken &+= 1
        }

        captureCurrentFloorSnapshot()
    }

    package func centerViewport(on worldPoint: CGPoint) {
        cameraCenterRequestPoint = worldPoint
        cameraCenterRequestToken &+= 1
        viewport = floorCameraStore.centeredViewport(from: viewport, on: worldPoint)
        captureCurrentFloorSnapshot()
    }

    package func applyViewport(_ viewport: CanvasViewport) {
        let clampedZoom = min(max(viewport.zoomScale, Self.minimumZoom), Self.maximumZoom)
        let normalizedViewport = CanvasViewport(
            zoomScale: clampedZoom,
            visibleRect: viewport.visibleRect,
            logicalOrigin: viewport.logicalOrigin,
            documentSize: viewport.documentSize
        )

        if self.viewport.isApproximatelyEqual(to: normalizedViewport, tolerance: viewportEpsilon) == false {
            self.viewport = normalizedViewport
        }

        if abs(zoomScale - clampedZoom) > viewportEpsilon {
            zoomScale = clampedZoom
        }

        captureCurrentFloorSnapshotIfNeeded()
    }

    package func setFloorOverviewVisible(_ isVisible: Bool) {
        floorOverviewVisible = isVisible
    }

    @discardableResult
    package func createFloor(
        named requestedName: String? = nil,
        captureSnapshot: Bool = true
    ) -> String {
        if captureSnapshot {
            captureCurrentFloorSnapshot()
        }
        let nextName = normalizedFloorName(requestedName) ?? nextFloorName()
        let referenceFloor = activeFloor ?? FloorRecord.defaultFloors()[0]
        let floor = FloorRecord(
            name: nextName,
            order: floors.count,
            focusLens: referenceFloor.focusLens,
            overlayLenses: referenceFloor.overlayLenses,
            visibleEdgeKinds: referenceFloor.visibleEdgeKinds
        )
        floors.append(floor)
        return floor.id
    }

    @discardableResult
    package func activateFloor(
        id: String,
        dismissOverview: Bool = true,
        restoreSnapshot: Bool = true,
        captureSnapshot: Bool = true
    ) -> Bool {
        guard floors.contains(where: { $0.id == id }), activeFloorID != id else {
            return false
        }

        if captureSnapshot {
            captureCurrentFloorSnapshot()
        }
        activeFloorID = id
        activeLens = activeFloor?.focusLens ?? .overview
        if dismissOverview {
            floorOverviewVisible = false
        }
        if restoreSnapshot {
            applySnapshotForActiveFloor()
        }
        return true
    }

    @discardableResult
    package func switchActiveFloorInDisplayOrder(
        by delta: Int,
        dismissOverview: Bool = true,
        restoreSnapshot: Bool = true,
        captureSnapshot: Bool = true
    ) -> Bool {
        guard delta != 0 else {
            return false
        }

        let displayedFloors = orderedFloors(for: .display)
        guard let currentIndex = displayedFloors.firstIndex(where: { $0.id == activeFloorID }) else {
            return false
        }

        let targetIndex = min(max(currentIndex + delta, 0), displayedFloors.count - 1)
        guard targetIndex != currentIndex else {
            return false
        }

        return activateFloor(
            id: displayedFloors[targetIndex].id,
            dismissOverview: dismissOverview,
            restoreSnapshot: restoreSnapshot,
            captureSnapshot: captureSnapshot
        )
    }

    @discardableResult
    package func deleteFloor(id: String) -> Bool {
        guard floors.count > 1 else {
            return false
        }

        guard let index = floors.firstIndex(where: { $0.id == id }) else {
            return false
        }

        let wasActive = activeFloorID == id
        floors.remove(at: index)
        floorSnapshots.removeValue(forKey: id)

        for updatedIndex in floors.indices {
            floors[updatedIndex].order = updatedIndex
        }

        if wasActive {
            let replacementIndex = min(index, floors.count - 1)
            activeFloorID = floors[replacementIndex].id
            activeLens = floors[replacementIndex].focusLens
            applySnapshotForActiveFloor()
        }

        return true
    }

    package func restoreSnapshotForActiveFloor() {
        applySnapshotForActiveFloor()
    }

    package func viewportSnapshot(forFloorID id: String) -> CanvasViewport? {
        floorSnapshots[id]?.viewport
    }

    package func openFolder(_ folderURL: URL) {
        startOpeningWorkspace(
            entryURL: folderURL.standardizedFileURL,
            preferredSelectionURL: nil
        )
    }

    package func openFile(_ fileURL: URL) {
        let standardizedURL = fileURL.standardizedFileURL
        startOpeningWorkspace(
            entryURL: standardizedURL,
            preferredSelectionURL: standardizedURL
        )
    }

    package func openRecentWorkspace(_ workspace: RecentWorkspace) {
        openFolder(workspace.url)
    }

    package func clearRecentWorkspaces() {
        recentWorkspaces.removeAll()
        persistRecents()
    }

    private func makeSemanticGraph(
        overviewOverlayLenses: Set<WorkspaceLens>? = nil,
        visibleEdgeKinds: Set<SemanticEdgeKind>? = nil
    ) -> SemanticGraph {
        if effectiveGraphLens == .overview {
            let baseGraph = overviewFloorBaseGraph(
                overlayLenses: overviewOverlayLenses ?? groundOverviewOverlayLenses
            )
            return filteredSemanticGraph(
                baseGraph,
                visibleEdgeKinds: visibleEdgeKinds ?? activeFloorVisibleEdgeKinds
            )
        }

        let baseGraph = queryEngine.semanticGraph(
            lens: effectiveGraphLens,
            focusID: graphSelectionFocusID,
            searchQuery: searchQuery,
            scopeRootURL: graphScopeURL
        )
        return filteredSemanticGraph(baseGraph, visibleEdgeKinds: visibleEdgeKinds)
    }

    private func overviewFloorBaseGraph(overlayLenses: Set<WorkspaceLens>) -> SemanticGraph {
        let key = OverviewFloorGraphCacheKey(
            revision: semanticGraphRevision,
            overviewOverlayLenses: overlayLenses,
            focusID: graphSelectionFocusID,
            searchQuery: searchQuery,
            scopePath: graphScopeURL?.standardizedFileURL.path
        )
        let resolution = graphPresentationStore.overviewFloorGraph(for: key) {
            let baseGraph = queryEngine.semanticGraph(
                lens: .overview,
                focusID: graphSelectionFocusID,
                searchQuery: searchQuery,
                scopeRootURL: graphScopeURL
            )

            guard overlayLenses.isEmpty == false else {
                return baseGraph
            }

            let allowedNodeIDs = Set(baseGraph.nodes.map(\.id))
            var mergedEdges = Dictionary(uniqueKeysWithValues: baseGraph.edges.map { ($0.id, $0) })

            for overlayLens in overlayLenses.sorted(by: { $0.rawValue < $1.rawValue }) {
                let overlayGraph = queryEngine.semanticGraph(
                    lens: overlayLens,
                    focusID: graphSelectionFocusID,
                    searchQuery: searchQuery,
                    scopeRootURL: graphScopeURL
                )

                for edge in overlayGraph.edges {
                    guard
                        let sourceID = overviewOverlayNodeID(for: edge.sourceID, allowedNodeIDs: allowedNodeIDs),
                        let targetID = overviewOverlayNodeID(for: edge.targetID, allowedNodeIDs: allowedNodeIDs),
                        sourceID != targetID
                    else {
                        continue
                    }

                    let projectedEdge = SemanticEdge(
                        sourceID: sourceID,
                        targetID: targetID,
                        kind: edge.kind,
                        label: edge.label,
                        weight: edge.weight,
                        rationale: edge.rationale,
                        evidence: edge.evidence
                    )

                    if let existing = mergedEdges[projectedEdge.id] {
                        if projectedEdge.weight > existing.weight {
                            mergedEdges[projectedEdge.id] = projectedEdge
                        }
                    } else {
                        mergedEdges[projectedEdge.id] = projectedEdge
                    }
                }
            }

            return SemanticGraph(
                nodes: baseGraph.nodes,
                edges: Array(mergedEdges.values).sorted { lhs, rhs in
                    if lhs.weight != rhs.weight {
                        return lhs.weight > rhs.weight
                    }
                    return lhs.id.localizedStandardCompare(rhs.id) == .orderedAscending
                },
                defaultFocusID: baseGraph.defaultFocusID
            )
        }
        return resolution.value
    }

    private func filteredSemanticGraph(
        _ graph: SemanticGraph,
        visibleEdgeKinds: Set<SemanticEdgeKind>?
    ) -> SemanticGraph {
        let visibleGraph: SemanticGraph
        if let visibleEdgeKinds {
            visibleGraph = SemanticGraph(
                nodes: graph.nodes,
                edges: graph.edges.filter { visibleEdgeKinds.contains($0.kind) },
                defaultFocusID: graph.defaultFocusID
            )
        } else {
            visibleGraph = graph
        }

        guard hiddenEdgeKinds.isEmpty == false else {
            return visibleGraph
        }

        return SemanticGraph(
            nodes: visibleGraph.nodes,
            edges: visibleGraph.edges.filter { hiddenEdgeKinds.contains($0.kind) == false },
            defaultFocusID: visibleGraph.defaultFocusID
        )
    }

    package func closeWorkspace() {
        indexingTask?.cancel()
        indexingTask = nil
        postIndexSelectionTask?.cancel()
        postIndexSelectionTask = nil
        searchDebounceTask?.cancel()
        searchDebounceTask = nil
        currentOpenRequestID = UUID()
        isIndexingWorkspace = false
        indexingStatusMessage = nil
        workspaceRoot = nil
        selectedItemURL = nil
        graphScopeURL = nil
        loadErrorMessage = nil
        repositoryIndex = .empty
        queryEngine = EntityQueryEngine(index: .empty)
        semanticGraphRevision &+= 1
        selectedSemanticNodeID = nil
        expandedSemanticNodeIDs.removeAll()
        assistantContextNodeIDs.removeAll()
        assistantContextCaptureMode = false
        hiddenEdgeKinds.removeAll()
        activeLens = .overview
        searchText = ""
        searchQuery = ""
        diagnostics = WorkspaceDiagnostics()
        graphPresentationStore.invalidateAll()
        resetFloorsToDefaultPresets()
        resetCamera()
    }

    package func selectFileURL(_ url: URL?) {
        let previousSelection = selectedSemanticNodeID
        selectedItemURL = url

        guard let url else {
            graphScopeURL = nil
            selectedSemanticNodeID = nil
            return
        }

        if let node = workspaceRoot?.node(matching: url), node.isDirectory {
            graphScopeURL = node.url.standardizedFileURL
            selectedSemanticNodeID = queryEngine.preferredGraphEntityID(
                forScopeURL: node.url.standardizedFileURL,
                lens: effectiveGraphLens
            )
            expandedSemanticNodeIDs.removeAll()
            bumpFocusRevealToken(from: previousSelection, to: selectedSemanticNodeID)
            return
        }

        graphScopeURL = nil
        selectedSemanticNodeID = queryEngine.preferredGraphEntityID(forFileURL: url, lens: effectiveGraphLens)
        expandedSemanticNodeIDs.removeAll()
        bumpFocusRevealToken(from: previousSelection, to: selectedSemanticNodeID)
    }

    package func selectSemanticNode(id: String) {
        let previousSelection = selectedSemanticNodeID
        if effectivePresentationMode == .dogfood {
            selectedSemanticNodeID = id
            expandedSemanticNodeIDs.insert(id)
            if let fileURL = queryEngine.semanticNode(id: id)?.fileURL {
                selectedItemURL = fileURL
                graphScopeURL = nil
            }
        } else if selectedSemanticNodeID == id {
            selectedSemanticNodeID = nil
            expandedSemanticNodeIDs.removeAll()
        } else {
            selectedSemanticNodeID = id
            if let fileURL = queryEngine.semanticNode(id: id)?.fileURL {
                selectedItemURL = fileURL
                graphScopeURL = nil
            }
            expandedSemanticNodeIDs.removeAll()
        }
        bumpFocusRevealToken(from: previousSelection, to: selectedSemanticNodeID)

        captureCurrentFloorSnapshot()
    }

    package func addAssistantContextNode(id: String) {
        guard assistantContextNodeIDs.contains(id) == false else {
            return
        }

        guard queryEngine.semanticNode(id: id) != nil || semanticGraph.node(id: id) != nil else {
            return
        }

        assistantContextNodeIDs = assistantContextNodeIDs + [id]
    }

    package func removeAssistantContextNode(id: String) {
        assistantContextNodeIDs = assistantContextNodeIDs.filter { $0 != id }
    }

    package func toggleAssistantContextCaptureMode() {
        assistantContextCaptureMode.toggle()
    }

    package func resetGraphFocus() {
        selectedSemanticNodeID = nil
        expandedSemanticNodeIDs.removeAll()
        selectedItemURL = workspaceRoot?.url
        captureCurrentFloorSnapshot()
    }

    package func clearSemanticHighlight() {
        guard effectivePresentationMode == .directExpanded else {
            return
        }

        selectedSemanticNodeID = nil
        captureCurrentFloorSnapshot()
    }

    package func resetViewport() {
        cameraFitZoomOverride = nil
        cameraFitToken &+= 1
    }

    private func startOpeningWorkspace(entryURL: URL, preferredSelectionURL: URL?) {
        indexingTask?.cancel()
        postIndexSelectionTask?.cancel()
        postIndexSelectionTask = nil
        let currentRootURL = workspaceRoot?.url.standardizedFileURL
        let isRefreshOfCurrentWorkspace = currentRootURL == entryURL.standardizedFileURL && repositoryIndex.entities.isEmpty == false

        applyWorkspacePresentationDefaults()
        activeLens = .overview
        searchDebounceTask?.cancel()
        searchDebounceTask = nil
        searchText = ""
        searchQuery = ""
        presentationMode = preferences.defaultGraphPresentationMode
        graphLayoutStyle = preferences.defaultGraphLayoutStyle
        graphLegendVisible = preferences.showsGraphLegend
        assistantContextNodeIDs.removeAll()
        assistantContextCaptureMode = false
        diagnostics = WorkspaceDiagnostics()
        graphPresentationStore.invalidateAll()
        loadErrorMessage = nil
        isIndexingWorkspace = true
        indexingStatusMessage = isRefreshOfCurrentWorkspace ? "Refreshing workspace index…" : "Checking saved index…"

        if isRefreshOfCurrentWorkspace == false {
            resetFloorsToDefaultPresets()
            workspaceRoot = FileTreeNode(
                url: entryURL,
                isDirectory: true,
                isPackage: false,
                children: []
            )
            selectedItemURL = preferredSelectionURL ?? entryURL
            graphScopeURL = nil
            repositoryIndex = .empty
            queryEngine = EntityQueryEngine(index: .empty)
            semanticGraphRevision &+= 1
            selectedSemanticNodeID = nil
            expandedSemanticNodeIDs.removeAll()
            assistantContextNodeIDs.removeAll()
            assistantContextCaptureMode = false
        } else if let preferredSelectionURL {
            selectedItemURL = preferredSelectionURL
        }

        let requestID = UUID()
        currentOpenRequestID = requestID

        indexingTask = Task { [entryURL, preferredSelectionURL] in
            let progressChannel = IndexingProgressChannel()
            do {
                let preparation = try await workspaceLoader.prepareWorkspaceOpen(from: entryURL)
                applyOpenPreparationDiagnostics(preparation.diagnostics, requestID: requestID)

                let preservePresentationOnFinalApply = isRefreshOfCurrentWorkspace

                if let cachedIndex = preparation.cachedIndex {
                    let cachedSnapshot = WorkspaceLoadSnapshot(
                        scope: preparation.scope,
                        index: cachedIndex,
                        source: .cached,
                        diagnostics: preparation.diagnostics
                    )
                    await applyLoadedWorkspace(
                        .success(cachedSnapshot),
                        requestID: requestID,
                        preferredSelectionURL: preferredSelectionURL,
                        preserveCurrentPresentation: isRefreshOfCurrentWorkspace,
                        keepCurrentWorkspaceVisibleOnFailure: false
                    )
                    return
                }

                let progressPumpTask = Task { [weak self] in
                    var lastProgress: RepositoryIndexingProgress?
                    while Task.isCancelled == false {
                        guard let self else {
                            return
                        }

                        if let latestProgress = await progressChannel.latest(),
                           latestProgress != lastProgress {
                            self.applyIndexingProgress(latestProgress, requestID: requestID)
                            lastProgress = latestProgress
                        }

                        do {
                            try await Task.sleep(nanoseconds: 120_000_000)
                        } catch is CancellationError {
                            return
                        } catch {
                            assertionFailure("Unexpected progress pump sleep failure: \(error)")
                            return
                        }
                    }
                }

                let result = await Self.loadFreshWorkspaceSnapshot(
                    loader: workspaceLoader,
                    scope: preparation.scope,
                    progress: { progress in
                        Task {
                            await progressChannel.publish(progress)
                        }
                    },
                    progressiveIndex: { [weak self] index in
                        Task { @MainActor [weak self] in
                            self?.applyProgressiveWorkspaceIndex(
                                index,
                                scope: preparation.scope,
                                requestID: requestID,
                                preferredSelectionURL: preferredSelectionURL,
                                preserveCurrentPresentation: preservePresentationOnFinalApply
                            )
                        }
                    }
                )
                progressPumpTask.cancel()
                if let finalProgress = await progressChannel.latest() {
                    applyIndexingProgress(finalProgress, requestID: requestID)
                }
                await applyLoadedWorkspace(
                    result,
                    requestID: requestID,
                    preferredSelectionURL: preferredSelectionURL,
                    preserveCurrentPresentation: preservePresentationOnFinalApply,
                    keepCurrentWorkspaceVisibleOnFailure: false
                )
            } catch {
                await applyLoadedWorkspace(
                    .failure(error),
                    requestID: requestID,
                    preferredSelectionURL: preferredSelectionURL,
                    preserveCurrentPresentation: isRefreshOfCurrentWorkspace,
                    keepCurrentWorkspaceVisibleOnFailure: false
                )
            }
        }
    }

    private func scheduleSearchRefresh() {
        let trimmedQuery = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        searchDebounceTask?.cancel()

        guard trimmedQuery.isEmpty == false else {
            if searchQuery.isEmpty == false {
                searchQuery = ""
            }
            return
        }

        searchDebounceTask = Task { @MainActor [weak self, trimmedQuery] in
            do {
                try await Task.sleep(nanoseconds: 180_000_000)
            } catch is CancellationError {
                return
            } catch {
                assertionFailure("Unexpected search debounce sleep failure: \(error)")
                return
            }
            guard Task.isCancelled == false else {
                return
            }
            guard let self else {
                return
            }
            self.searchQuery = trimmedQuery
        }
    }

    private func applyIndexingProgress(_ progress: RepositoryIndexingProgress, requestID: UUID) {
        guard requestID == currentOpenRequestID, isIndexingWorkspace else {
            return
        }

        switch progress.phase {
        case .parsingFiles:
            indexingStatusMessage = "Indexing Swift symbols… \(progress.percentage)% (\(progress.processedFileCount)/\(max(progress.totalFileCount, 1)) files)"
        case .resolvingRelations:
            indexingStatusMessage = "Resolving type relations… \(progress.percentage)%"
        case .finalizing:
            indexingStatusMessage = "Finalizing index… \(progress.percentage)%"
        }
    }

    private func applyProgressiveWorkspaceIndex(
        _ index: RepositoryIndex,
        scope: RepositoryScope,
        requestID: UUID,
        preferredSelectionURL: URL?,
        preserveCurrentPresentation: Bool
    ) {
        guard requestID == currentOpenRequestID, isIndexingWorkspace else {
            return
        }

        let isSameVisibleWorkspace = workspaceRoot?.url.standardizedFileURL == scope.rootURL.standardizedFileURL
        let snapshot = WorkspaceLoadSnapshot(
            scope: scope,
            index: index,
            source: .progressive,
            diagnostics: WorkspaceLoadDiagnostics()
        )

        applyWorkspaceSnapshot(
            snapshot,
            requestID: requestID,
            preferredSelectionURL: preferredSelectionURL,
            preserveCurrentPresentation: preserveCurrentPresentation || isSameVisibleWorkspace,
            keepIndexingVisible: true
        )
    }

    private func applyOpenPreparationDiagnostics(
        _ loadDiagnostics: WorkspaceLoadDiagnostics,
        requestID: UUID
    ) {
        guard requestID == currentOpenRequestID else {
            return
        }
        diagnostics.load.scopeResolutionMilliseconds = loadDiagnostics.scopeResolutionMilliseconds
        diagnostics.load.cacheLookupMilliseconds = loadDiagnostics.cacheLookupMilliseconds
        diagnostics.load.cacheStatus = loadDiagnostics.cacheStatus

        if loadDiagnostics.cacheStatus == .miss {
            diagnostics.replaceIssues(
                [
                    WorkspaceIssue(
                        id: "workspace-cache-miss",
                        category: .cache,
                        severity: .info,
                        title: "No saved index available",
                        message: "Opening this workspace requires a fresh Swift index build."
                    ),
                ],
                in: .cache
            )
        } else {
            diagnostics.clearIssues(in: .cache)
        }
    }

    private func applyWorkspaceSnapshot(
        _ snapshot: WorkspaceLoadSnapshot,
        requestID: UUID,
        preferredSelectionURL: URL?,
        preserveCurrentPresentation: Bool,
        keepIndexingVisible: Bool,
        preparedPresentation: WorkspacePreparedPresentation? = nil,
        resolvedInitialSelectionID: String? = nil
    ) {
        guard requestID == currentOpenRequestID else {
            return
        }

        let applyStart = CFAbsoluteTimeGetCurrent()
        let previousSelectionID = selectedSemanticNodeID
        workspaceRoot = snapshot.scope.rootNode
        graphScopeURL = nil
        loadErrorMessage = nil
        registerRecentWorkspace(snapshot.scope.rootURL)

        repositoryIndex = snapshot.index
        queryEngine = EntityQueryEngine(index: repositoryIndex)
        semanticGraphRevision &+= 1
        graphPresentationStore.invalidateAll()
        if let preparedPresentation {
            graphPresentationStore.seed(preparedPresentation)
            diagnostics.graph = preparedPresentation.diagnostics
        }
        if let freshIndexMilliseconds = snapshot.diagnostics.freshIndexMilliseconds {
            diagnostics.load.freshIndexMilliseconds = freshIndexMilliseconds
        }

        let finalSelectionURL = finalSelectionURL(
            in: snapshot,
            preferredSelectionURL: preferredSelectionURL
        )

        selectedItemURL = finalSelectionURL
        if preserveCurrentPresentation,
           let previousSelectionID,
           queryEngine.semanticNode(id: previousSelectionID) != nil {
            selectedSemanticNodeID = previousSelectionID
            expandedSemanticNodeIDs = Set(expandedSemanticNodeIDs.filter { queryEngine.semanticNode(id: $0) != nil })
        } else {
            let priorSelection = selectedSemanticNodeID
            expandedSemanticNodeIDs.removeAll()
            if let resolvedInitialSelectionID {
                selectedSemanticNodeID = resolvedInitialSelectionID
                bumpFocusRevealToken(from: priorSelection, to: resolvedInitialSelectionID)
            } else {
                selectedSemanticNodeID = nil
                let selectionLens = effectiveGraphLens
                let standardizedSelectionURL = finalSelectionURL.standardizedFileURL
                postIndexSelectionTask?.cancel()
                postIndexSelectionTask = Task { [weak self, requestID] in
                    let selectedID = await Self.resolveInitialSelectionID(
                        in: snapshot.index,
                        selectionURL: standardizedSelectionURL,
                        lens: selectionLens
                    )
                    guard let self else {
                        return
                    }
                    defer { self.postIndexSelectionTask = nil }
                    guard Task.isCancelled == false else {
                        return
                    }
                    guard requestID == self.currentOpenRequestID else {
                        return
                    }
                    guard self.selectedSemanticNodeID == nil else {
                        return
                    }
                    guard self.selectedItemURL?.standardizedFileURL == standardizedSelectionURL else {
                        return
                    }
                    self.selectedSemanticNodeID = selectedID
                    self.bumpFocusRevealToken(from: priorSelection, to: selectedID)
                }
            }
        }

        if preserveCurrentPresentation == false {
            resetCamera()
        }

        let applyMilliseconds = (CFAbsoluteTimeGetCurrent() - applyStart) * 1_000
        switch snapshot.source {
        case .cached:
            diagnostics.load.cachedApplyMilliseconds = applyMilliseconds
            diagnostics.replaceIssues(
                [
                    WorkspaceIssue(
                        id: "workspace-cache-refresh",
                        category: .cache,
                        severity: .info,
                        title: "Using saved index",
                        message: "Opened the workspace from the saved index without rebuilding."
                    ),
                ],
                in: .cache
            )
        case .progressive:
            diagnostics.replaceIssues(
                [
                    WorkspaceIssue(
                        id: "workspace-progressive-index",
                        category: .indexing,
                        severity: .info,
                        title: "Showing partial graph",
                        message: "The graph is available with the index data processed so far."
                    ),
                ],
                in: .indexing
            )
        case .fresh:
            diagnostics.clearIssues(in: .cache)
        }

        if keepIndexingVisible == false {
            diagnostics.clearIssues(in: .indexing)
        }
    }

    private func finalSelectionURL(
        in snapshot: WorkspaceLoadSnapshot,
        preferredSelectionURL: URL?
    ) -> URL {
        if let preferredSelectionURL,
           snapshot.scope.rootNode.node(matching: preferredSelectionURL) != nil {
            return preferredSelectionURL
        }

        return snapshot.scope.rootURL
    }

    private func applyLoadedWorkspace(
        _ result: Result<WorkspaceLoadSnapshot, Error>,
        requestID: UUID,
        preferredSelectionURL: URL?,
        preserveCurrentPresentation: Bool,
        keepCurrentWorkspaceVisibleOnFailure: Bool
    ) async {
        guard requestID == currentOpenRequestID else {
            return
        }

        indexingTask = nil
        postIndexSelectionTask?.cancel()
        postIndexSelectionTask = nil

        switch result {
        case let .success(snapshot):
            indexingStatusMessage = "Preparing graph…"
            let nextRevision = semanticGraphRevision + 1
            let finalSelectionURL = finalSelectionURL(
                in: snapshot,
                preferredSelectionURL: preferredSelectionURL
            )
            let resolvedInitialSelectionID: String?
            if preserveCurrentPresentation,
               let selectedSemanticNodeID,
               snapshot.index.entity(id: selectedSemanticNodeID) != nil {
                resolvedInitialSelectionID = selectedSemanticNodeID
            } else {
                resolvedInitialSelectionID = await Self.resolveInitialSelectionID(
                    in: snapshot.index,
                    selectionURL: finalSelectionURL.standardizedFileURL,
                    lens: effectiveGraphLens
                )
            }
            let presentationRequest = makePresentationBuildRequest(
                for: nextRevision,
                selectedNodeID: resolvedInitialSelectionID
            )
            let preparedPresentation = await Self.prepareInitialPresentation(
                index: snapshot.index,
                request: presentationRequest
            )
            guard requestID == currentOpenRequestID else {
                return
            }

            applyWorkspaceSnapshot(
                snapshot,
                requestID: requestID,
                preferredSelectionURL: preferredSelectionURL,
                preserveCurrentPresentation: preserveCurrentPresentation,
                keepIndexingVisible: false,
                preparedPresentation: preparedPresentation,
                resolvedInitialSelectionID: resolvedInitialSelectionID
            )
            isIndexingWorkspace = false
            indexingStatusMessage = nil

        case let .failure(error):
            isIndexingWorkspace = false
            indexingStatusMessage = nil

            if keepCurrentWorkspaceVisibleOnFailure {
                diagnostics.replaceIssues(
                    [
                        WorkspaceIssue(
                            id: "indexing-refresh-failed",
                            category: .indexing,
                            severity: .warning,
                            title: "Showing cached workspace data",
                            message: error.localizedDescription
                        ),
                    ],
                    in: .indexing
                )
                loadErrorMessage = nil
                return
            }

            if preserveCurrentPresentation == false {
                workspaceRoot = nil
                selectedItemURL = nil
                graphScopeURL = nil
                repositoryIndex = .empty
                queryEngine = EntityQueryEngine(index: .empty)
                semanticGraphRevision &+= 1
                graphPresentationStore.invalidateAll()
                selectedSemanticNodeID = nil
                expandedSemanticNodeIDs.removeAll()
                resetCamera()
            }
            loadErrorMessage = error.localizedDescription
        }
    }

    nonisolated private static func resolveInitialSelectionID(
        in index: RepositoryIndex,
        selectionURL: URL,
        lens: WorkspaceLens
    ) async -> String? {
        await Task.detached(priority: .utility) {
            EntityQueryEngine(index: index).preferredGraphEntityID(forFileURL: selectionURL, lens: lens)
        }.value
    }

    nonisolated private static func loadFreshWorkspaceSnapshot(
        loader: WorkspaceLoader,
        scope: RepositoryScope,
        progress: (@Sendable (RepositoryIndexingProgress) -> Void)? = nil,
        progressiveIndex: (@Sendable (RepositoryIndex) -> Void)? = nil
    ) async -> Result<WorkspaceLoadSnapshot, Error> {
        do {
            let snapshot = try await loader.refreshWorkspaceSnapshot(
                for: scope,
                progress: progress,
                progressiveIndex: progressiveIndex
            )
            return .success(snapshot)
        } catch {
            return .failure(error)
        }
    }

    nonisolated private static func prepareInitialPresentation(
        index: RepositoryIndex,
        request: PresentationBuildRequest
    ) async -> WorkspacePreparedPresentation {
        await Task.detached(priority: .userInitiated) {
            let graphStart = CFAbsoluteTimeGetCurrent()
            let semanticGraphKey = SemanticGraphCacheKey(
                revision: request.revision,
                lens: request.lens,
                overviewOverlayLenses: request.overviewOverlayLenses,
                visibleEdgeKinds: request.visibleEdgeKinds,
                focusID: request.focusID,
                searchQuery: request.searchQuery,
                scopePath: request.scopePath,
                hiddenEdgeKinds: request.hiddenEdgeKinds
            )
            let graph = preparedSemanticGraph(index: index, request: request)
            let graphMilliseconds = (CFAbsoluteTimeGetCurrent() - graphStart) * 1_000

            let projectionStart = CFAbsoluteTimeGetCurrent()
            let projectionKey = GraphProjectionCacheKey(
                semanticGraphKey: semanticGraphKey,
                presentationMode: request.presentationMode,
                expandedNodeIDs: request.expandedNodeIDs,
                layoutStyle: request.layoutStyle,
                layoutScale: request.layoutScale
            )
            let projection = graph.projection(
                lens: request.lens,
                selectedNodeID: request.focusID,
                expandedNodeIDs: request.expandedNodeIDs,
                presentationMode: request.presentationMode,
                layoutStyle: request.layoutStyle,
                layoutScale: request.layoutScale
            )
            let projectionMilliseconds = (CFAbsoluteTimeGetCurrent() - projectionStart) * 1_000

            let sceneStart = CFAbsoluteTimeGetCurrent()
            let scene = SemanticCanvasSceneBuilder().build(
                from: projection,
                cardScale: request.cardScale
            )
            let sceneMilliseconds = (CFAbsoluteTimeGetCurrent() - sceneStart) * 1_000

            var diagnostics = WorkspaceGraphDiagnostics()
            diagnostics.semanticGraphMilliseconds = graphMilliseconds
            diagnostics.semanticGraphCacheHit = false
            diagnostics.graphProjectionMilliseconds = projectionMilliseconds
            diagnostics.graphProjectionCacheHit = false
            diagnostics.canvasSceneMilliseconds = sceneMilliseconds
            diagnostics.canvasSceneCacheHit = false

            return WorkspacePreparedPresentation(
                semanticGraphKey: semanticGraphKey,
                semanticGraph: graph,
                graphProjectionKey: projectionKey,
                graphProjection: projection,
                canvasSceneToken: request.canvasSceneToken,
                canvasScene: scene,
                diagnostics: diagnostics
            )
        }.value
    }

    nonisolated private static func preparedSemanticGraph(
        index: RepositoryIndex,
        request: PresentationBuildRequest
    ) -> SemanticGraph {
        let engine = EntityQueryEngine(index: index)
        let graph: SemanticGraph

        if request.lens == .overview {
            graph = preparedOverviewGraph(
                index: index,
                engine: engine,
                request: request
            )
        } else {
            graph = engine.semanticGraph(
                lens: request.lens,
                focusID: request.focusID,
                searchQuery: request.searchQuery,
                scopeRootURL: request.scopeRootURL
            )
        }

        return preparedFilteredGraph(
            graph,
            visibleEdgeKinds: request.visibleEdgeKinds,
            hiddenEdgeKinds: request.hiddenEdgeKinds
        )
    }

    nonisolated private static func preparedOverviewGraph(
        index: RepositoryIndex,
        engine: EntityQueryEngine,
        request: PresentationBuildRequest
    ) -> SemanticGraph {
        let baseGraph = engine.semanticGraph(
            lens: .overview,
            focusID: request.focusID,
            searchQuery: request.searchQuery,
            scopeRootURL: request.scopeRootURL
        )

        guard request.overviewOverlayLenses.isEmpty == false else {
            return baseGraph
        }

        let allowedNodeIDs = Set(baseGraph.nodes.map(\.id))
        var mergedEdges = Dictionary(uniqueKeysWithValues: baseGraph.edges.map { ($0.id, $0) })

        for overlayLens in request.overviewOverlayLenses.sorted(by: { $0.rawValue < $1.rawValue }) {
            let overlayGraph = engine.semanticGraph(
                lens: overlayLens,
                focusID: request.focusID,
                searchQuery: request.searchQuery,
                scopeRootURL: request.scopeRootURL
            )

            for edge in overlayGraph.edges {
                guard
                    let sourceID = preparedOverviewOverlayNodeID(
                        for: edge.sourceID,
                        allowedNodeIDs: allowedNodeIDs,
                        index: index
                    ),
                    let targetID = preparedOverviewOverlayNodeID(
                        for: edge.targetID,
                        allowedNodeIDs: allowedNodeIDs,
                        index: index
                    ),
                    sourceID != targetID
                else {
                    continue
                }

                let projectedEdge = SemanticEdge(
                    sourceID: sourceID,
                    targetID: targetID,
                    kind: edge.kind,
                    label: edge.label,
                    weight: edge.weight,
                    rationale: edge.rationale,
                    evidence: edge.evidence
                )

                if let existing = mergedEdges[projectedEdge.id] {
                    if projectedEdge.weight > existing.weight {
                        mergedEdges[projectedEdge.id] = projectedEdge
                    }
                } else {
                    mergedEdges[projectedEdge.id] = projectedEdge
                }
            }
        }

        return SemanticGraph(
            nodes: baseGraph.nodes,
            edges: Array(mergedEdges.values).sorted { lhs, rhs in
                if lhs.weight != rhs.weight {
                    return lhs.weight > rhs.weight
                }
                return lhs.id.localizedStandardCompare(rhs.id) == .orderedAscending
            },
            defaultFocusID: baseGraph.defaultFocusID
        )
    }

    nonisolated private static func preparedFilteredGraph(
        _ graph: SemanticGraph,
        visibleEdgeKinds: Set<SemanticEdgeKind>?,
        hiddenEdgeKinds: Set<SemanticEdgeKind>
    ) -> SemanticGraph {
        let visibleGraph: SemanticGraph
        if let visibleEdgeKinds {
            visibleGraph = SemanticGraph(
                nodes: graph.nodes,
                edges: graph.edges.filter { visibleEdgeKinds.contains($0.kind) },
                defaultFocusID: graph.defaultFocusID
            )
        } else {
            visibleGraph = graph
        }

        guard hiddenEdgeKinds.isEmpty == false else {
            return visibleGraph
        }

        return SemanticGraph(
            nodes: visibleGraph.nodes,
            edges: visibleGraph.edges.filter { hiddenEdgeKinds.contains($0.kind) == false },
            defaultFocusID: visibleGraph.defaultFocusID
        )
    }

    nonisolated private static func preparedOverviewOverlayNodeID(
        for graphNodeID: String,
        allowedNodeIDs: Set<String>,
        index: RepositoryIndex
    ) -> String? {
        if allowedNodeIDs.contains(graphNodeID) {
            return graphNodeID
        }

        guard let entity = index.entity(id: graphNodeID) else {
            return nil
        }

        let nodeID: String
        if entity.kind == .repository {
            nodeID = "pkg:\(index.manifest.rootURL.standardizedFileURL.path)"
        } else if entity.kind == .folder {
            nodeID = "folder:\(entity.fileURL.standardizedFileURL.path)"
        } else if entity.kind == .file {
            nodeID = "file:\(entity.fileURL.standardizedFileURL.path)"
        } else {
            let line = entity.location?.line ?? 0
            nodeID = "decl:\(entity.relativePath):\(entity.kind.rawValue):\(entity.name):\(line)"
        }

        return allowedNodeIDs.contains(nodeID) ? nodeID : nil
    }

    private func resetCamera() {
        let initialZoom = clampedInitialGraphZoom()
        let resetState = floorCameraStore.makeResetState(initialZoom: initialZoom)
        zoomScale = resetState.zoomScale
        viewport = resetState.viewport
        cameraFitZoomOverride = resetState.cameraFitZoomOverride
        cameraFitToken &+= 1
        captureCurrentFloorSnapshot()
    }

    private func captureCurrentFloorSnapshot() {
        floorSnapshots[activeFloorID] = floorCameraStore.captureSnapshot(
            zoomScale: zoomScale,
            viewport: viewport,
            selectedNodeID: selectedSemanticNodeID,
            expandedNodeIDs: expandedSemanticNodeIDs
        )
    }

    private func captureCurrentFloorSnapshotIfNeeded(force: Bool = false) {
        let captureState = floorCameraStore.shouldCaptureSnapshot(
            lastCaptureAt: lastFloorSnapshotCaptureAt,
            interval: floorSnapshotCaptureInterval,
            force: force
        )
        if captureState.shouldCapture {
            lastFloorSnapshotCaptureAt = captureState.timestamp
            captureCurrentFloorSnapshot()
        }
    }

    private func applySnapshotForActiveFloor() {
        guard let snapshot = floorSnapshots[activeFloorID] else {
            resetCamera()
            selectedSemanticNodeID = nil
            expandedSemanticNodeIDs.removeAll()
            return
        }

        let validNodeIDs = Set(semanticGraph.nodes.map(\.id))
        let restoredState = floorCameraStore.restoreState(from: snapshot, keepingValidNodeIDs: validNodeIDs)
        zoomScale = restoredState.zoomScale
        zoomRequestToken &+= 1
        viewport = restoredState.viewport
        selectedSemanticNodeID = restoredState.selectedNodeID
        expandedSemanticNodeIDs = restoredState.expandedNodeIDs
    }

    private enum FloorOrderMode {
        case standard
        case display
    }

    private func orderedFloors(for mode: FloorOrderMode) -> [FloorRecord] {
        switch mode {
        case .standard:
            return sortedFloors
        case .display:
            return Array(sortedFloors.reversed())
        }
    }

    private func normalizedFloorName(_ name: String?) -> String? {
        guard let name else {
            return nil
        }

        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func resetFloorsToDefaultPresets() {
        floors = FloorRecord.defaultFloors()
        activeFloorID = floors[0].id
        activeLens = floors[0].focusLens
        floorOverviewVisible = false
        floorSnapshots.removeAll()
    }

    private func normalizedOverviewOverlayLenses(_ lenses: Set<WorkspaceLens>) -> Set<WorkspaceLens> {
        lenses.intersection(overviewOverlayCandidates)
    }

    private func overviewOverlayNodeID(for graphNodeID: String, allowedNodeIDs: Set<String>) -> String? {
        if allowedNodeIDs.contains(graphNodeID) {
            return graphNodeID
        }

        guard let entity = repositoryIndex.entity(id: graphNodeID) else {
            return nil
        }

        for ancestor in repositoryIndex.parentChain(for: entity.id) {
            guard overviewGraphable(ancestor) else {
                continue
            }

            let candidate = canonicalOverviewNodeID(for: ancestor)
            if allowedNodeIDs.contains(candidate) {
                return candidate
            }
        }

        return nil
    }

    private func overviewGraphable(_ entity: CodeEntity) -> Bool {
        entity.kind == .repository ||
            entity.kind == .folder ||
            entity.kind == .file ||
            (entity.kind.isTypeLike && entity.id.hasPrefix("sdk:") == false)
    }

    private func canonicalOverviewNodeID(for entity: CodeEntity) -> String {
        if entity.kind == .repository {
            return "pkg:\(repositoryIndex.manifest.rootURL.standardizedFileURL.path)"
        }

        if entity.kind == .folder {
            return "folder:\(entity.fileURL.standardizedFileURL.path)"
        }

        if entity.kind == .file {
            return "file:\(entity.fileURL.standardizedFileURL.path)"
        }

        let line = entity.location?.line ?? 0
        return "decl:\(entity.relativePath):\(entity.kind.rawValue):\(entity.name):\(line)"
    }

    private func nextFloorName() -> String {
        let names = Set(floors.map(\.name))
        if names.contains("Ground") == false {
            return "Ground"
        }
        var candidateIndex = 2
        var candidate = "Floor \(candidateIndex)"
        while names.contains(candidate) {
            candidateIndex += 1
            candidate = "Floor \(candidateIndex)"
        }
        return candidate
    }

    private func clampedInitialGraphZoom() -> CGFloat {
        min(
            max(CGFloat(preferences.initialGraphZoom), Self.minimumZoom),
            Self.maximumZoom
        )
    }

    private func applyWorkspacePresentationDefaults() {
        sidebarVisible = preferences.autoShowSidebarOnOpen
        inspectorVisible = preferences.autoShowInspectorOnOpen
    }

    private func bumpFocusRevealToken(from previousSelection: String?, to nextSelection: String?) {
        guard let nextSelection, nextSelection != previousSelection else {
            return
        }

        focusRevealToken &+= 1
    }

    private func registerRecentWorkspace(_ url: URL) {
        let recent = RecentWorkspace(url: url)
        recentWorkspaces.removeAll { $0.url.standardizedFileURL == recent.url.standardizedFileURL }
        recentWorkspaces.insert(recent, at: 0)
        recentWorkspaces = Array(recentWorkspaces.prefix(8))
        persistRecents()
    }

    private func persistRecents() {
        do {
            let data = try JSONEncoder().encode(recentWorkspaces)
            userDefaults.set(data, forKey: Self.recentsKey)
        } catch {
            assertionFailure("Failed to encode recent workspaces: \(error)")
            return
        }
    }

    private static func loadRecents(from userDefaults: UserDefaults) -> [RecentWorkspace] {
        guard
            let data = userDefaults.data(forKey: recentsKey),
            let recents = try? JSONDecoder().decode([RecentWorkspace].self, from: data)
        else {
            return []
        }

        return recents
    }
}

package struct FloorSnapshot {
    package var zoomScale: CGFloat
    package var viewport: CanvasViewport
    package var selectedNodeID: String?
    package var expandedNodeIDs: [String]
}

private actor IndexingProgressChannel {
    private var current: RepositoryIndexingProgress?

    package func publish(_ progress: RepositoryIndexingProgress) {
        current = progress
    }

    package func latest() -> RepositoryIndexingProgress? {
        current
    }
}
