import AppKit
import ReposesCanvasRendering
import ReposesExportFeature
import ReposesGeometry
import ReposesSemanticGraphModel
import ReposesScene
import ReposesShellSupport
import ReposesWorkspaceFeature
import SwiftUI

package enum FloorTransitionPhase: Equatable {
    case idle
    case opening
    case open
    case closing
}

package struct FloorTransitionStyle {
    static let `default` = FloorTransitionStyle()

    let openDuration: TimeInterval = 0.34
    let closeDuration: TimeInterval = 0.26
    let heroMotionStart: CGFloat = 0.02
    let closingSettleThreshold: CGFloat = 0.18
    let layerRevealStart: CGFloat = 0.22
    let detailRevealStart: CGFloat = 0.58
    let surfaceChromeRevealStart: CGFloat = 0.18
    let openingSnapshotScale: CGFloat = 0.68
    let refreshSnapshotScale: CGFloat = 0.7
    let snapshotRefreshDelay: TimeInterval = 0.18
    let visibleDepthRange: ClosedRange<Int> = -3...3
    let previewImageDepthRange: ClosedRange<Int> = -1...1

    var openAnimation: Animation {
        .linear(duration: openDuration)
    }

    var closeAnimation: Animation {
        .linear(duration: closeDuration)
    }
}

func floorOverviewOpeningSnapshot(
    liveSnapshot: NSImage?,
    floorSnapshot: NSImage?,
    canvasSnapshot: NSImage?
) -> NSImage? {
    liveSnapshot ?? floorSnapshot ?? canvasSnapshot
}

package struct FloorTransitionVisualState {
    let phase: FloorTransitionPhase
    let progress: CGFloat
    let style: FloorTransitionStyle

    init(
        phase: FloorTransitionPhase,
        progress: CGFloat,
        style: FloorTransitionStyle = .default
    ) {
        self.phase = phase
        self.progress = min(max(progress, 0), 1)
        self.style = style
    }

    var overlayProgress: CGFloat {
        switch phase {
        case .idle:
            0
        case .opening, .closing:
            progress
        case .open:
            1
        }
    }

    var overlayOpacity: CGFloat {
        switch phase {
        case .closing:
            return overlayProgress > 0 ? 1 : 0
        default:
            return Self.easeInOut(overlayProgress)
        }
    }

    var stackOpacity: CGFloat {
        phase == .idle ? 0 : 1
    }

    var heroProgress: CGFloat {
        let normalized: CGFloat
        switch phase {
        case .closing:
            normalized = Self.remap(
                overlayProgress,
                lowerBound: style.closingSettleThreshold,
                upperBound: 1
            )
        default:
            normalized = Self.remap(
                overlayProgress,
                lowerBound: style.heroMotionStart,
                upperBound: 1
            )
        }
        return Self.easeInOut(normalized)
    }

    var layerRevealProgress: CGFloat {
        let normalized = Self.remap(
            overlayProgress,
            lowerBound: style.layerRevealStart,
            upperBound: 1
        )
        return Self.easeInOut(normalized)
    }

    var detailRevealProgress: CGFloat {
        if phase == .closing {
            return 1
        }
        let normalized = Self.remap(
            overlayProgress,
            lowerBound: style.detailRevealStart,
            upperBound: 1
        )
        return Self.easeInOut(normalized)
    }

    var surfaceChromeProgress: CGFloat {
        if phase == .closing {
            return 0
        }
        let normalized: CGFloat
        normalized = Self.remap(
            overlayProgress,
            lowerBound: style.surfaceChromeRevealStart,
            upperBound: 1
        )
        return Self.easeInOut(normalized)
    }

    var backdropOpacity: CGFloat {
        0
    }

    var showsBackdropEffects: Bool {
        false
    }

    var canvasOpacity: CGFloat {
        switch phase {
        case .idle:
            return 1
        case .opening:
            return 0
        case .open:
            return 0
        case .closing:
            return 0
        }
    }

    var isOverlayVisible: Bool {
        phase != .idle
    }

    private static func remap(_ value: CGFloat, lowerBound: CGFloat, upperBound: CGFloat) -> CGFloat {
        guard upperBound > lowerBound else {
            return value >= upperBound ? 1 : 0
        }
        return min(max((value - lowerBound) / (upperBound - lowerBound), 0), 1)
    }

    private static func easeInOut(_ value: CGFloat) -> CGFloat {
        let clamped = min(max(value, 0), 1)
        return clamped * clamped * (3 - (2 * clamped))
    }

}

package struct FloorOverviewDisplayItem: Equatable {
    let floorID: String
    let isHero: Bool
    let isActive: Bool
    let showsPreviewImage: Bool
    let relativeDepth: Int
    let visualDepth: Int
    let size: CGSize
    let offsetY: CGFloat
    let scale: CGFloat
    let opacity: CGFloat
    let blur: CGFloat
    let projectionAngle: CGFloat
    let shadowOpacity: Double
    let shadowRadius: CGFloat
    let shadowOffsetY: CGFloat
    let zIndex: Double
}

package enum FloorOverviewDisplayItemBuilder {
    package static func makeDisplayItems(
        floors: [FloorRecord],
        activeFloorID: String,
        anchorFloorID: String?,
        availableSize: CGSize,
        transition: FloorTransitionVisualState,
        style: FloorTransitionStyle = .default
    ) -> [FloorOverviewDisplayItem] {
        let ordered = floors.sorted(by: { $0.order < $1.order })
        guard ordered.isEmpty == false else {
            return []
        }

        let activeOrder = ordered.first(where: { $0.id == activeFloorID })?.order ?? 0
        let anchorOrder = ordered.first(where: { $0.id == anchorFloorID })?.order ?? activeOrder
        let heroFloorID = anchorFloorID ?? activeFloorID
        let metrics = FloorOverviewPlaneMetrics(for: availableSize)
        let openingMetrics = FloorOverviewOpeningMetrics(for: availableSize)

        return ordered.compactMap { floor in
            let relativeDepth = floor.order - anchorOrder
            let shouldRender =
                style.visibleDepthRange.contains(relativeDepth) ||
                floor.id == heroFloorID ||
                floor.id == activeFloorID
            guard shouldRender else {
                return nil
            }

            let visualDepth = min(max(relativeDepth, style.visibleDepthRange.lowerBound), style.visibleDepthRange.upperBound)
            let isHero = floor.id == heroFloorID
            let isActive = floor.id == activeFloorID
            let showsPreviewImage =
                isHero ||
                isActive ||
                style.previewImageDepthRange.contains(visualDepth)

            let targetOffsetY = metrics.baseYOffset - (CGFloat(visualDepth) * metrics.depthStep)
            let offsetY = isHero
                ? interpolate(openingMetrics.baseYOffset, targetOffsetY, transition.heroProgress)
                : interpolate(
                    openingMetrics.baseYOffset - (CGFloat(visualDepth) * 12),
                    targetOffsetY,
                    transition.layerRevealProgress
                )

            let scale = isHero
                ? interpolate(1.0, 1.0, transition.heroProgress)
                : interpolate(
                    0.97,
                    max(0.9, 1 - (CGFloat(abs(visualDepth)) * 0.03)),
                    transition.layerRevealProgress
                )

            let opacity = isHero
                ? 1.0
                : max(0.2, 0.56 - (CGFloat(abs(visualDepth)) * 0.1)) * transition.layerRevealProgress

            let blur: CGFloat
            if abs(visualDepth) >= 3 {
                blur = interpolate(0.1, 0.45, transition.layerRevealProgress)
            } else {
                blur = 0
            }

            let size = CGSize(
                width: isHero
                    ? interpolate(openingMetrics.size.width, metrics.size.width, transition.heroProgress)
                    : metrics.size.width,
                height: isHero
                    ? interpolate(openingMetrics.size.height, metrics.size.height, transition.heroProgress)
                    : metrics.size.height
            )

            let projectionAngle = isHero
                ? interpolate(0, 42, transition.heroProgress)
                : interpolate(
                    42,
                    min(50, 42 + (CGFloat(abs(visualDepth)) * 2)),
                    transition.layerRevealProgress
                )

            let shadowOpacity = isHero
                ? Double(0.14 * transition.surfaceChromeProgress)
                : Double(max(0.02, 0.07 - (CGFloat(abs(visualDepth)) * 0.012)) * transition.layerRevealProgress)
            let shadowRadius = isHero
                ? interpolate(0, 14, transition.surfaceChromeProgress)
                : max(4, 8 - CGFloat(abs(visualDepth)))
            let shadowOffsetY = isHero ? interpolate(0, 6, transition.surfaceChromeProgress) : 3

            let zIndex: Double
            if isHero {
                zIndex = 1_000
            } else if isActive {
                zIndex = 900
            } else {
                zIndex = Double(100 - (abs(visualDepth) * 10)) + (relativeDepth < 0 ? 0.25 : 0)
            }

            return FloorOverviewDisplayItem(
                floorID: floor.id,
                isHero: isHero,
                isActive: isActive,
                showsPreviewImage: showsPreviewImage,
                relativeDepth: relativeDepth,
                visualDepth: visualDepth,
                size: size,
                offsetY: offsetY,
                scale: scale,
                opacity: opacity,
                blur: blur,
                projectionAngle: projectionAngle,
                shadowOpacity: shadowOpacity,
                shadowRadius: shadowRadius,
                shadowOffsetY: shadowOffsetY,
                zIndex: zIndex
            )
        }
    }

    private static func interpolate(_ start: CGFloat, _ end: CGFloat, _ progress: CGFloat) -> CGFloat {
        start + ((end - start) * progress)
    }
}

package struct CanvasStageView: View {
    let state: WorkspaceState
    let exportRegistry: CanvasExportRegistry

    @State private var cachedVisibleNodeCount = 0
    @State private var cachedVisibleEdgeCount = 0
    @State private var cachedTotalNodeCount = 0
    @State private var cachedHasGraphNodes = false
    @State private var cachedCanvasSnapshotImage: NSImage?
    @State private var cachedFloorSnapshotImages: [String: NSImage] = [:]
    @State private var cachedLiveScene: SemanticCanvasScene?
    @State private var cachedLiveFitWorldRect: CGRect?
    @State private var snapshotRefreshTask: DispatchWorkItem?
    @State private var pendingFloorActivationID: String?
    @State private var needsDeferredActiveFloorRestore = false
    @State private var floorOverviewAnchorFloorID: String?
    @State private var floorTransitionToken = 0
    @State private var floorTransitionPhase: FloorTransitionPhase = .idle
    @State private var floorTransitionProgress: CGFloat = 0

    private let floorTransitionStyle = FloorTransitionStyle.default

    package var body: some View {
        @Bindable var state = state
        @Bindable var preferences = state.preferences

        let transition = FloorTransitionVisualState(
            phase: floorTransitionPhase,
            progress: floorTransitionProgress,
            style: floorTransitionStyle
        )
        let floorOverlayVisible = transition.isOverlayVisible
        let sortedFloors = state.sortedFloors
        let floorIDs = sortedFloors.map(\.id)
        let scene = currentScene(usingOverlayCache: floorOverlayVisible)
        let fitWorldRect = floorOverlayVisible
            ? cachedLiveFitWorldRect
            : (scene.nodeWorldBounds ?? scene.worldBounds)
        let visibleNodeCount = floorOverlayVisible ? cachedVisibleNodeCount : state.graphProjection.nodes.count
        let visibleEdgeCount = floorOverlayVisible ? cachedVisibleEdgeCount : state.graphProjection.edges.count
        let totalNodeCount = floorOverlayVisible ? cachedTotalNodeCount : state.semanticGraph.nodes.count
        let hasGraphNodes = floorOverlayVisible
            ? cachedHasGraphNodes
            : state.semanticGraph.nodes.isEmpty == false
        let themeConfiguration = preferences.activeThemeConfiguration
        let floorOverviewViewports: [String: CanvasViewport] = Dictionary(
            uniqueKeysWithValues: sortedFloors.map { floor in
                let viewport = state.viewportSnapshot(forFloorID: floor.id)
                    ?? (floor.id == state.activeFloorID ? state.viewport : .empty)
                return (floor.id, viewport)
            }
        )
        let legendBinding = $state.graphLegendVisible
        let presentationMode = state.displayedPresentationMode
        let metadataDensity: GraphMetadataDensity = (presentationMode == .guided || presentationMode == .simple || presentationMode == .dogfood) ? .concise : .full

        stageContent(
            state: state,
            preferences: preferences,
            transition: transition,
            floorOverlayVisible: floorOverlayVisible,
            sortedFloors: sortedFloors,
            scene: scene,
            fitWorldRect: fitWorldRect,
            visibleNodeCount: visibleNodeCount,
            visibleEdgeCount: visibleEdgeCount,
            totalNodeCount: totalNodeCount,
            hasGraphNodes: hasGraphNodes,
            themeConfiguration: themeConfiguration,
            floorOverviewViewports: floorOverviewViewports,
            legendBinding: legendBinding,
            metadataDensity: metadataDensity,
            presentationMode: presentationMode
        )
        .animation(.easeOut(duration: 0.16), value: state.isIndexingWorkspace)
        .animation(.easeOut(duration: 0.18), value: preferences.showsAssistantComposer)
        .onAppear {
            refreshCachedLivePresentation(force: true)
            scheduleSnapshotRefresh()
        }
        .onChange(of: state.canvasContentToken) { _, _ in
            refreshCachedLivePresentation()
            scheduleSnapshotRefresh()
        }
        .onChange(of: state.floorOverviewVisible) { _, isVisible in
            guard isVisible == false else {
                return
            }
            guard floorTransitionPhase != .closing else {
                return
            }
            completeFloorOverviewClose()
        }
        .onChange(of: floorIDs) { _, newFloorIDs in
            pruneCachedFloorSnapshots(keeping: Set(newFloorIDs))
        }
    }

    @ViewBuilder
    private func stageContent(
        state: WorkspaceState,
        preferences: ReposesPreferences,
        transition: FloorTransitionVisualState,
        floorOverlayVisible: Bool,
        sortedFloors: [FloorRecord],
        scene: SemanticCanvasScene,
        fitWorldRect: CGRect?,
        visibleNodeCount: Int,
        visibleEdgeCount: Int,
        totalNodeCount: Int,
        hasGraphNodes: Bool,
        themeConfiguration: AppThemeConfiguration?,
        floorOverviewViewports: [String: CanvasViewport],
        legendBinding: Binding<Bool>,
        metadataDensity: GraphMetadataDensity,
        presentationMode: GraphPresentationMode
    ) -> some View {
        ZStack {
            stageBackdrop
                .ignoresSafeArea()

            if floorOverlayVisible {
                FloorOverviewStack(
                    floors: sortedFloors,
                    activeFloorID: state.activeFloorID,
                    anchorFloorID: floorOverviewAnchorFloorID,
                    previewImages: cachedFloorSnapshotImages,
                    fallbackImage: cachedCanvasSnapshotImage,
                    viewports: floorOverviewViewports,
                    theme: themeConfiguration,
                    transition: transition,
                    style: floorTransitionStyle
                )
                .allowsHitTesting(false)
                .ignoresSafeArea(.container, edges: .top)
            }

            CanvasEngineView(
                exportRegistry: exportRegistry,
                contentToken: state.canvasContentToken,
                scene: scene,
                metadataDensity: metadataDensity,
                cardScale: CGFloat(preferences.graphCardScale),
                zoomScale: state.zoomScale,
                zoomRequestToken: state.zoomRequestToken,
                fitWorldRect: fitWorldRect,
                fitZoomScale: state.cameraFitZoomOverride,
                fitToken: state.cameraFitToken,
                centerPoint: state.cameraCenterRequestPoint,
                centerRequestToken: state.cameraCenterRequestToken,
                focusedNodeID: state.selectedSemanticNodeID,
                focusRevealToken: state.focusRevealToken,
                gridVisible: preferences.showsCanvasGrid,
                gridSpacing: preferences.canvasGridSpacing,
                gridMinorOpacity: min(preferences.canvasGridMinorOpacity * 0.55, 0.12),
                isPaused: floorOverlayVisible,
                addToContextModeEnabled: state.assistantContextCaptureMode,
                onViewportChanged: state.applyViewport,
                onNodeSelected: state.selectSemanticNode,
                onNodeContextRequested: state.addAssistantContextNode,
                onBackgroundSelected: state.clearSemanticHighlight
            )
            .ignoresSafeArea(.container, edges: .top)
            .modifier(FloorGroundPlaneModifier(isActive: false))
            .opacity(transition.canvasOpacity)
            .allowsHitTesting(floorOverlayVisible == false)

            if floorOverlayVisible {
                FloorOverviewScrollCaptureView(
                    isEnabled: state.floorOverviewVisible && floorTransitionPhase == .open,
                    onStep: previewFloorSwitch
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }

            if hasGraphNodes == false, state.isIndexingWorkspace == false {
                ContentUnavailableView(
                    "No Swift Symbols Available Yet",
                    systemImage: "point.3.connected.trianglepath.dotted",
                    description: Text("\(AppBrand.displayName) opened this workspace, but it has not found indexable Swift declarations in the current scope yet.")
                )
            } else {
                GraphStageChrome(
                    workspaceTitle: state.workspaceTitle,
                    scopeLabel: state.graphScopeLabel,
                    lens: state.activeLens,
                    presentationMode: presentationMode,
                    layoutStyle: state.graphLayoutStyle,
                    overviewOverlayCandidates: state.overviewOverlayCandidates,
                    overviewOverlayLenses: state.overviewOverlayLenses,
                    selectedNode: state.selectedSemanticNode,
                    expandedBranchCount: state.expandedSemanticNodeIDs.count,
                    searchQuery: state.searchQuery,
                    visibleNodeCount: visibleNodeCount,
                    visibleEdgeCount: visibleEdgeCount,
                    totalNodeCount: totalNodeCount,
                    zoomScale: state.zoomScale,
                    minimapScene: floorOverlayVisible ? nil : scene,
                    viewport: state.viewport,
                    floors: sortedFloors,
                    activeFloorID: state.activeFloorID,
                    floorOverviewVisible: state.floorOverviewVisible,
                    hiddenEdgeKinds: state.hiddenEdgeKinds,
                    showsStatusPanel: preferences.showsGraphStatusPanel,
                    workspaceDiagnostics: state.diagnostics,
                    showsLegend: legendBinding,
                    onFit: state.resetViewport,
                    onZoomIn: state.zoomIn,
                    onZoomOut: state.zoomOut,
                    onToggleEdgeKind: state.toggleEdgeKindVisibility,
                    onShowAllEdgeKinds: state.setAllEdgeKindsVisible,
                    onToggleOverviewOverlay: state.toggleOverviewOverlay,
                    onToggleFloorOverview: toggleFloorOverviewWithTransition,
                    onSelectFloor: selectFloorWithTransition,
                    onDeleteFloor: { _ = state.deleteFloor(id: $0) },
                    onCreateFloor: createFloorWithTransitionSupport,
                    onMinimapNavigate: state.centerViewport(on:)
                )
            }

            if state.isIndexingWorkspace {
                IndexingStatusOverlay(message: state.indexingStatusMessage ?? "Indexing Swift symbols…")
                    .padding(.top, 12)
                    .padding(.trailing, 14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .allowsHitTesting(false)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }

            if preferences.showsAssistantComposer {
                WorkspaceAssistantComposer(
                    attachments: state.assistantContextNodes,
                    isCaptureModeEnabled: state.assistantContextCaptureMode,
                    onToggleCaptureMode: state.toggleAssistantContextCaptureMode,
                    onRemoveAttachment: { state.removeAssistantContextNode(id: $0) }
                )
                .padding(.horizontal, 24)
                .padding(.bottom, 22)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    @ViewBuilder
    private var stageBackdrop: some View {
        if let themeConfiguration = state.preferences.activeThemeConfiguration {
            ZStack {
                AppThemeSurface(
                    configuration: themeConfiguration,
                    role: .canvas,
                    viewport: state.viewport
                )

                StageBackdropGlass(isVisible: floorTransitionPhase != .idle)
            }
        } else {
            StageBackdropGlass(isVisible: true)
        }
    }

    private func currentScene(usingOverlayCache floorOverlayVisible: Bool) -> SemanticCanvasScene {
        if floorOverlayVisible {
            return cachedLiveScene ?? .empty
        }
        return state.canvasScene
    }

    private func refreshCachedLivePresentation(force: Bool = false) {
        guard force || floorTransitionPhase == .idle else {
            return
        }

        let graph = state.semanticGraph
        let projection = state.graphProjection
        let scene = state.canvasScene

        cachedVisibleNodeCount = projection.nodes.count
        cachedVisibleEdgeCount = projection.edges.count
        cachedTotalNodeCount = graph.nodes.count
        cachedHasGraphNodes = graph.nodes.isEmpty == false
        cachedLiveScene = scene
        cachedLiveFitWorldRect = scene.nodeWorldBounds ?? scene.worldBounds
    }

    private func toggleFloorOverviewWithTransition() {
        if state.floorOverviewVisible {
            closeFloorOverviewWithTransition()
        } else {
            openFloorOverviewWithTransition()
        }
    }

    private func selectFloorWithTransition(_ floorID: String) {
        guard state.floorOverviewVisible else {
            state.activateFloor(id: floorID)
            return
        }
        closeFloorOverviewWithTransition(activateFloorID: floorID)
    }

    private func previewFloorSwitch(_ delta: Int) -> Bool {
        let switched = state.switchActiveFloorInDisplayOrder(
            by: delta,
            dismissOverview: false,
            restoreSnapshot: false,
            captureSnapshot: false
        )
        guard switched else {
            return false
        }

        needsDeferredActiveFloorRestore = true
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        return true
    }

    private func createFloorWithTransitionSupport() {
        if state.floorOverviewVisible {
            _ = state.createFloor(captureSnapshot: false)
            return
        }

        _ = state.createFloor()
    }

    private func openFloorOverviewWithTransition() {
        floorTransitionToken &+= 1
        let transitionToken = floorTransitionToken
        snapshotRefreshTask?.cancel()
        pendingFloorActivationID = nil
        needsDeferredActiveFloorRestore = false
        if cachedLiveScene == nil {
            refreshCachedLivePresentation(force: true)
        }
        floorOverviewAnchorFloorID = state.activeFloorID

        let snapshot = floorOverviewOpeningSnapshot(
            liveSnapshot: captureCurrentCanvasSnapshot(snapshotScale: floorTransitionStyle.openingSnapshotScale),
            floorSnapshot: cachedFloorSnapshotImages[state.activeFloorID],
            canvasSnapshot: cachedCanvasSnapshotImage
        )
        if let snapshot {
            cachedCanvasSnapshotImage = snapshot
            cachedFloorSnapshotImages[state.activeFloorID] = snapshot
        }

        floorTransitionPhase = .opening
        floorTransitionProgress = 0
        state.setFloorOverviewVisible(true)

        withAnimation(floorTransitionStyle.openAnimation) {
            floorTransitionProgress = 1
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + floorTransitionStyle.openDuration) {
            guard transitionToken == floorTransitionToken else {
                return
            }
            guard floorTransitionPhase == .opening else {
                return
            }
            floorTransitionPhase = .open
            floorTransitionProgress = 1
        }

        if snapshot == nil {
            scheduleOpeningSnapshotCapture(for: state.activeFloorID, transitionToken: transitionToken)
        }
    }

    private func closeFloorOverviewWithTransition(activateFloorID: String? = nil) {
        floorTransitionToken &+= 1
        let transitionToken = floorTransitionToken
        snapshotRefreshTask?.cancel()

        if let activateFloorID, state.activeFloorID != activateFloorID {
            pendingFloorActivationID = activateFloorID
        }

        floorTransitionPhase = .closing
        floorTransitionProgress = min(max(floorTransitionProgress, 0), 1)
        prepareCanvasForClosingTransition()

        withAnimation(floorTransitionStyle.closeAnimation) {
            floorTransitionProgress = 0
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + floorTransitionStyle.closeDuration) {
            guard transitionToken == floorTransitionToken else {
                return
            }
            state.setFloorOverviewVisible(false)
            needsDeferredActiveFloorRestore = false
            self.pendingFloorActivationID = nil
            completeFloorOverviewClose()
        }
    }

    private func prepareCanvasForClosingTransition() {
        if let pendingFloorActivationID {
            state.activateFloor(
                id: pendingFloorActivationID,
                dismissOverview: false,
                restoreSnapshot: true,
                captureSnapshot: false
            )
            return
        }

        if needsDeferredActiveFloorRestore {
            state.restoreSnapshotForActiveFloor()
        }
    }

    private func completeFloorOverviewClose() {
        floorTransitionPhase = .idle
        floorTransitionProgress = 0
        floorOverviewAnchorFloorID = nil
        refreshCachedLivePresentation(force: true)
        scheduleSnapshotRefresh(delay: floorTransitionStyle.snapshotRefreshDelay)
    }

    private func captureCurrentCanvasSnapshot(snapshotScale: CGFloat) -> NSImage? {
        exportRegistry.exportViewportSnapshotImage(snapshotScale: snapshotScale)
    }

    private func scheduleOpeningSnapshotCapture(for floorID: String, transitionToken: Int) {
        let deadline = DispatchTime.now() + floorTransitionStyle.openDuration + 0.18
        DispatchQueue.main.asyncAfter(deadline: deadline) {
            guard transitionToken == floorTransitionToken else {
                return
            }
            guard floorTransitionPhase == .open else {
                return
            }

            if let snapshot = captureCurrentCanvasSnapshot(snapshotScale: floorTransitionStyle.openingSnapshotScale) {
                cachedCanvasSnapshotImage = snapshot
                cachedFloorSnapshotImages[floorID] = snapshot
            }
        }
    }

    private func scheduleSnapshotRefresh(delay: TimeInterval? = nil) {
        guard state.floorOverviewVisible == false, floorTransitionPhase == .idle else {
            return
        }
        snapshotRefreshTask?.cancel()

        let work = DispatchWorkItem { [state] in
            guard state.floorOverviewVisible == false else {
                return
            }
            let snapshot = captureCurrentCanvasSnapshot(snapshotScale: floorTransitionStyle.refreshSnapshotScale)
            cachedCanvasSnapshotImage = snapshot
            if let snapshot {
                cachedFloorSnapshotImages[state.activeFloorID] = snapshot
            }
        }
        snapshotRefreshTask = work
        let deadline = DispatchTime.now() + (delay ?? floorTransitionStyle.snapshotRefreshDelay)
        DispatchQueue.main.asyncAfter(deadline: deadline, execute: work)
    }

    private func pruneCachedFloorSnapshots(keeping floorIDs: Set<String>) {
        cachedFloorSnapshotImages = cachedFloorSnapshotImages.filter { floorIDs.contains($0.key) }
    }
}

private struct FloorOverviewStack: View {
    let floors: [FloorRecord]
    let activeFloorID: String
    let anchorFloorID: String?
    let previewImages: [String: NSImage]
    let fallbackImage: NSImage?
    let viewports: [String: CanvasViewport]
    let theme: AppThemeConfiguration?
    let transition: FloorTransitionVisualState
    let style: FloorTransitionStyle

    package var body: some View {
        GeometryReader { proxy in
            let items = FloorOverviewDisplayItemBuilder.makeDisplayItems(
                floors: floors,
                activeFloorID: activeFloorID,
                anchorFloorID: anchorFloorID,
                availableSize: proxy.size,
                transition: transition,
                style: style
            )
            let stackTranslations = FloorOverviewStackTranslations(
                availableSize: proxy.size,
                transition: transition
            )

            ZStack {
                ForEach(items, id: \.floorID) { item in
                    let verticalTranslation = item.offsetY
                        + (item.isHero ? stackTranslations.heroLift : stackTranslations.layerLift)
                    FloorOverviewPlane(
                        image: planeImage(for: item),
                        isActive: item.isActive,
                        isDetailed: item.showsPreviewImage,
                        viewport: viewports[item.floorID] ?? .empty,
                        theme: theme,
                        chromeOpacity: item.isHero ? transition.surfaceChromeProgress : transition.layerRevealProgress,
                        projectionAngle: item.projectionAngle,
                        projectionPerspective: 0.82
                    )
                    .frame(width: item.size.width, height: item.size.height)
                    .scaleEffect(item.scale, anchor: .center)
                    .offset(y: verticalTranslation)
                    .opacity(item.opacity)
                    .blur(radius: item.blur)
                    .shadow(
                        color: .black.opacity(item.shadowOpacity),
                        radius: item.shadowRadius,
                        y: item.shadowOffsetY
                    )
                    .zIndex(item.zIndex)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .opacity(transition.stackOpacity)
    }

    private func planeImage(for item: FloorOverviewDisplayItem) -> NSImage? {
        guard item.showsPreviewImage else {
            return nil
        }
        if item.isActive {
            return previewImages[item.floorID] ?? fallbackImage
        }
        return previewImages[item.floorID]
    }
}

private struct FloorOverviewPlane: View {
    let image: NSImage?
    let isActive: Bool
    let isDetailed: Bool
    let viewport: CanvasViewport
    let theme: AppThemeConfiguration?
    let chromeOpacity: CGFloat
    let projectionAngle: CGFloat
    let projectionPerspective: CGFloat

    package var body: some View {
        let cornerRadius = 14 * chromeOpacity
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let usesSnapshotPreview = image != nil

        ZStack {
            if let theme, usesSnapshotPreview {
                AppThemeSurface(
                    configuration: theme,
                    role: .canvas,
                    viewport: viewport
                )
            }

            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(isDetailed ? .medium : .low)
                    .scaledToFill()
            } else {
                FloorGroundFallbackTexture(isActive: isActive)
            }
        }
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                isActive ? Color.white.opacity(0.1 * chromeOpacity) : Color.white.opacity(0.05 * chromeOpacity),
                lineWidth: isActive ? 0.85 : 0.7
            )
        )
        .rotation3DEffect(
            .degrees(projectionAngle),
            axis: (x: 1, y: 0, z: 0),
            anchor: .bottom,
            perspective: projectionPerspective
        )
    }
}

package struct FloorOverviewPlaneMetrics {
    let size: CGSize
    let baseYOffset: CGFloat
    let depthStep: CGFloat

    init(for availableSize: CGSize) {
        self.size = CGSize(
            width: min(availableSize.width * 0.78, 1_100),
            height: min(availableSize.height * 0.62, 680)
        )
        self.baseYOffset = 0
        self.depthStep = min(availableSize.height * 0.22, 144)
    }
}

package struct FloorOverviewStackTranslations {
    let heroLift: CGFloat
    let layerLift: CGFloat

    init(
        availableSize: CGSize,
        transition: FloorTransitionVisualState
    ) {
        let centeredStackLift = min(availableSize.height * 0.18, 160)
        heroLift = -centeredStackLift * transition.heroProgress
        layerLift = -centeredStackLift * transition.layerRevealProgress
    }
}

package struct FloorOverviewOpeningMetrics {
    let size: CGSize
    let baseYOffset: CGFloat

    init(for availableSize: CGSize) {
        self.size = CGSize(
            width: availableSize.width,
            height: availableSize.height
        )
        self.baseYOffset = 0
    }
}

private struct FloorOverviewScrollCaptureView: NSViewRepresentable {
    let isEnabled: Bool
    let onStep: (Int) -> Bool

    package func makeCoordinator() -> Coordinator {
        Coordinator(onStep: onStep)
    }

    package func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        view.postsFrameChangedNotifications = true
        context.coordinator.attach(to: view)
        return view
    }

    package func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.onStep = onStep
        context.coordinator.isEnabled = isEnabled
        context.coordinator.attach(to: nsView)
    }

    package static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.detach()
    }

    @MainActor
    final class Coordinator {
        var onStep: (Int) -> Bool
        var isEnabled = false

        private weak var view: NSView?
        private var monitor: LocalEventMonitor?
        private var accumulatedDelta: CGFloat = 0
        private var lastSwitchTime: TimeInterval = 0

        init(onStep: @escaping (Int) -> Bool) {
            self.onStep = onStep
        }

        func attach(to view: NSView) {
            self.view = view
            guard monitor == nil else { return }

            monitor = LocalEventMonitor(matching: .scrollWheel) { [weak self] event in
                self?.handle(event) ?? event
            }
        }

        func detach() {
            monitor?.remove()
            monitor = nil
            accumulatedDelta = 0
        }

        private func handle(_ event: NSEvent) -> NSEvent? {
            guard isEnabled, let view, let window = view.window, event.window === window else {
                return event
            }

            let location = view.convert(event.locationInWindow, from: nil)
            guard view.bounds.contains(location) else {
                return event
            }

            let horizontal = event.scrollingDeltaX
            let vertical = event.scrollingDeltaY
            guard horizontal != 0 || vertical != 0 else {
                return nil
            }

            let dominantDelta: CGFloat
            if abs(horizontal) > abs(vertical) {
                dominantDelta = horizontal
            } else {
                dominantDelta = -vertical
            }

            if event.phase == .began {
                accumulatedDelta = 0
            }

            accumulatedDelta += dominantDelta

            let threshold: CGFloat = event.hasPreciseScrollingDeltas ? 44 : 1
            let now = ProcessInfo.processInfo.systemUptime
            if now - lastSwitchTime >= 0.11 {
                while abs(accumulatedDelta) >= threshold {
                    let step = accumulatedDelta > 0 ? 1 : -1
                    guard onStep(step) else {
                        accumulatedDelta = 0
                        break
                    }
                    lastSwitchTime = now
                    accumulatedDelta -= threshold * CGFloat(step)
                }
            }

            if event.phase == .ended || event.phase == .cancelled || event.momentumPhase == .ended {
                accumulatedDelta = 0
            }

            return nil
        }
    }
}

private struct FloorGroundFallbackTexture: View {
    let isActive: Bool

    package var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 12
            var path = Path()
            var x: CGFloat = 0
            while x <= size.width {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                x += spacing
            }
            var y: CGFloat = 0
            while y <= size.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                y += spacing
            }

            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .linearGradient(
                    Gradient(colors: [
                        Color.white.opacity(isActive ? 0.1 : 0.06),
                        Color.black.opacity(isActive ? 0.18 : 0.14),
                        Color.black.opacity(isActive ? 0.28 : 0.2)
                    ]),
                    startPoint: CGPoint(x: size.width * 0.5, y: 0),
                    endPoint: CGPoint(x: size.width * 0.5, y: size.height)
                )
            )
            context.stroke(
                path,
                with: .color(Color.white.opacity(isActive ? 0.06 : 0.034)),
                lineWidth: 0.6
            )
        }
    }
}

private struct FloorGroundPlaneModifier: ViewModifier {
    let isActive: Bool

    package func body(content: Content) -> some View {
        if isActive {
            content
                .saturation(0.86)
                .contrast(0.92)
                .brightness(-0.02)
                .opacity(0.96)
        } else {
            content
        }
    }
}

private struct StageBackdropGlass: NSViewRepresentable {
    let isVisible: Bool

    package func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        updateView(view)
        return view
    }

    package func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        updateView(nsView)
    }

    private func updateView(_ view: NSVisualEffectView) {
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        view.isEmphasized = false
        view.isHidden = isVisible == false
    }
}

private struct IndexingStatusOverlay: View {
    let message: String
    @State private var isAnimating = false

    package var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.caption.weight(.semibold))
                .rotationEffect(.degrees(isAnimating ? 360 : 0))
                .animation(.linear(duration: 0.9).repeatForever(autoreverses: false), value: isAnimating)
            Text(message)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 10)
        .background(.regularMaterial, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.16), radius: 10, y: 4)
        .onAppear {
            isAnimating = true
        }
    }
}

private extension SemanticCanvasScene {
    static let empty = SemanticCanvasScene(nodes: [], edges: [], focusID: nil)
}
