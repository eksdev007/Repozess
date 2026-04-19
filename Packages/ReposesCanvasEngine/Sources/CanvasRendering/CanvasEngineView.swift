import AppKit
import OSLog
import QuartzCore
import ReposesCanvasModel
import ReposesGeometry
import ReposesSemanticGraphModel
import ReposesScene
import SwiftUI

private enum CanvasEngineDependencies {
    static let loggerSubsystem = "com.repozess.app"
    static let minimumZoom: CGFloat = 0.01
    static let maximumZoom: CGFloat = 4.0
}

@MainActor
public final class CanvasExportRegistry {
    weak var sceneView: CanvasSceneView?

    public init() {}

    func bind(sceneView: CanvasSceneView?) {
        self.sceneView = sceneView
    }

    public func exportFullGraphPNGData() -> Data? {
        sceneView?.exportFullGraphPNGData()
    }

    public func exportFullGraphSVGData() -> Data? {
        sceneView?.exportFullGraphSVGData()
    }

    public func exportViewportSnapshotImage(snapshotScale: CGFloat = 0.75) -> NSImage? {
        sceneView?.exportViewportSnapshotImage(snapshotScale: snapshotScale)
    }
}

public struct CanvasEngineView: NSViewRepresentable {
    let exportRegistry: CanvasExportRegistry
    let contentToken: Int
    let scene: SemanticCanvasScene
    let metadataDensity: GraphMetadataDensity
    let cardScale: CGFloat
    let zoomScale: CGFloat
    let zoomRequestToken: Int
    let fitWorldRect: CGRect?
    let fitZoomScale: CGFloat?
    let fitToken: Int
    let centerPoint: CGPoint?
    let centerRequestToken: Int
    let focusedNodeID: String?
    let focusRevealToken: Int
    let gridVisible: Bool
    let gridSpacing: Double
    let gridMinorOpacity: Double
    let isPaused: Bool
    let addToContextModeEnabled: Bool
    let onViewportChanged: (CanvasViewport) -> Void
    let onNodeSelected: (String) -> Void
    let onNodeContextRequested: (String) -> Void
    let onBackgroundSelected: () -> Void

    public init(
        exportRegistry: CanvasExportRegistry,
        contentToken: Int,
        scene: SemanticCanvasScene,
        metadataDensity: GraphMetadataDensity,
        cardScale: CGFloat,
        zoomScale: CGFloat,
        zoomRequestToken: Int,
        fitWorldRect: CGRect?,
        fitZoomScale: CGFloat?,
        fitToken: Int,
        centerPoint: CGPoint?,
        centerRequestToken: Int,
        focusedNodeID: String?,
        focusRevealToken: Int,
        gridVisible: Bool,
        gridSpacing: Double,
        gridMinorOpacity: Double,
        isPaused: Bool,
        addToContextModeEnabled: Bool,
        onViewportChanged: @escaping (CanvasViewport) -> Void,
        onNodeSelected: @escaping (String) -> Void,
        onNodeContextRequested: @escaping (String) -> Void,
        onBackgroundSelected: @escaping () -> Void
    ) {
        self.exportRegistry = exportRegistry
        self.contentToken = contentToken
        self.scene = scene
        self.metadataDensity = metadataDensity
        self.cardScale = cardScale
        self.zoomScale = zoomScale
        self.zoomRequestToken = zoomRequestToken
        self.fitWorldRect = fitWorldRect
        self.fitZoomScale = fitZoomScale
        self.fitToken = fitToken
        self.centerPoint = centerPoint
        self.centerRequestToken = centerRequestToken
        self.focusedNodeID = focusedNodeID
        self.focusRevealToken = focusRevealToken
        self.gridVisible = gridVisible
        self.gridSpacing = gridSpacing
        self.gridMinorOpacity = gridMinorOpacity
        self.isPaused = isPaused
        self.addToContextModeEnabled = addToContextModeEnabled
        self.onViewportChanged = onViewportChanged
        self.onNodeSelected = onNodeSelected
        self.onNodeContextRequested = onNodeContextRequested
        self.onBackgroundSelected = onBackgroundSelected
    }

    public func makeNSView(context: Context) -> NSView {
        let view = CanvasSceneView()
        view.exportRegistry = exportRegistry
        view.onViewportChanged = onViewportChanged
        view.onNodeSelected = onNodeSelected
        view.onNodeContextRequested = onNodeContextRequested
        view.onBackgroundSelected = onBackgroundSelected
        view.setPaused(isPaused)
        view.update(
            contentToken: contentToken,
            scene: scene,
            metadataDensity: metadataDensity,
            cardScale: cardScale,
            desiredZoomScale: zoomScale,
            zoomRequestToken: zoomRequestToken,
            fitWorldRect: fitWorldRect,
            fitZoomScale: fitZoomScale,
            fitToken: fitToken,
            centerPoint: centerPoint,
            centerRequestToken: centerRequestToken,
            focusedNodeID: focusedNodeID,
            focusRevealToken: focusRevealToken,
            gridStyle: CanvasGridStyle(
                isVisible: gridVisible,
                spacing: CGFloat(gridSpacing),
                minorOpacity: gridMinorOpacity
            ),
            addToContextModeEnabled: addToContextModeEnabled
        )
        return view
    }

    public func updateNSView(_ nsView: NSView, context: Context) {
        guard let nsView = nsView as? CanvasSceneView else {
            return
        }

        nsView.exportRegistry = exportRegistry
        nsView.onViewportChanged = onViewportChanged
        nsView.onNodeSelected = onNodeSelected
        nsView.onNodeContextRequested = onNodeContextRequested
        nsView.onBackgroundSelected = onBackgroundSelected
        nsView.setPaused(isPaused)
        nsView.update(
            contentToken: contentToken,
            scene: scene,
            metadataDensity: metadataDensity,
            cardScale: cardScale,
            desiredZoomScale: zoomScale,
            zoomRequestToken: zoomRequestToken,
            fitWorldRect: fitWorldRect,
            fitZoomScale: fitZoomScale,
            fitToken: fitToken,
            centerPoint: centerPoint,
            centerRequestToken: centerRequestToken,
            focusedNodeID: focusedNodeID,
            focusRevealToken: focusRevealToken,
            gridStyle: CanvasGridStyle(
                isVisible: gridVisible,
                spacing: CGFloat(gridSpacing),
                minorOpacity: gridMinorOpacity
            ),
            addToContextModeEnabled: addToContextModeEnabled
        )
    }
}

final class CanvasSceneView: NSView {
    private enum PerformanceMode {
        case full
        case reduced
        case minimal

        init(snapshot: CanvasSceneSnapshot) {
            if snapshot.edges.count >= 900 || snapshot.nodes.count >= 320 {
                self = .minimal
            } else if snapshot.edges.count >= 320 || snapshot.nodes.count >= 160 {
                self = .reduced
            } else {
                self = .full
            }
        }

        var allowsEdgeGlow: Bool {
            self == .full
        }

        var allowsLabels: Bool {
            self != .minimal
        }

        var allowsHoverEffects: Bool {
            self != .minimal
        }
    }

    private let logger = Logger(subsystem: CanvasEngineDependencies.loggerSubsystem, category: "CanvasEngine")
    private let metalLayer = CAMetalLayer()
    private let edgeContainerLayer = CALayer()
    private let labelContainerLayer = CALayer()
    private let cardContainerLayer = CALayer()
    private let snapshotCache = CanvasSnapshotCache()
    private let gridRenderer = CanvasGridMetalRenderer()
    private lazy var displayLink = CanvasDisplayLinkDriver { [weak self] in
        DispatchQueue.main.async {
            self?.displayLinkDidTick()
        }
    }

    private var camera = CanvasCamera()
    private var sceneSnapshot = CanvasSceneSnapshot.empty
    private var edgeLayers: [String: CAShapeLayer] = [:]
    private var labelLayers: [String: CALayer] = [:]
    private var cardLayers: [String: CALayer] = [:]
    private var labelTextureSizes: [String: CGSize] = [:]
    private var cardTextureSizes: [String: CGSize] = [:]
    private var metalEdgeSegments: [CanvasMetalEdgeSegment] = []

    private var desiredZoomScale: CGFloat = 1.0
    private var desiredZoomRequestToken: Int = 0
    private var desiredFitZoomScale: CGFloat?
    private var gridStyle = CanvasGridStyle()
    private var lastAppliedFitToken: Int?
    private var lastAppliedZoomRequestToken: Int?
    private var lastAppliedCenterRequestToken: Int?
    private var pendingFitToken: Int?
    private var pendingFitWorldRect: CGRect?
    private var pendingCenterRequestToken: Int?
    private var pendingCenterPoint: CGPoint?
    private var lastRenderedContentToken: Int?
    private var lastRenderedMetadataDensity: GraphMetadataDensity?
    private var lastRenderedCardScale: CGFloat?
    private var lastRenderedSnapshotScale: CGFloat?
    private var lastPublishedViewport: CanvasViewport?
    private var lastPublishedAt: CFTimeInterval = 0
    private var needsGridRedraw = true
    private let gestureRecognizer = CanvasViewportGestureRecognizer(
        minimumZoom: CanvasEngineDependencies.minimumZoom,
        maximumZoom: CanvasEngineDependencies.maximumZoom
    )
    private var trackingArea: NSTrackingArea?
    private var hoveredNodeID: String?
    private var focusedNodeID: String?
    private var lastAppliedFocusRevealToken: Int?
    private var pendingFocusRevealToken: Int?
    private var pendingFocusedNodeID: String?
    private var addToContextModeEnabled = false
    private var currentRenderSnapshot: CanvasSceneSnapshot = .empty
    private var renderSnapshotCache: (key: RenderSnapshotKey, value: CanvasSceneSnapshot)?
    private var lastAppliedUpdateSignature: CanvasUpdateSignature?
    private var isPausedForOverview = false
    private var isMagnifyGestureActive = false
    private var textureZoomResolutionMultiplier: CGFloat = 1
    weak var exportRegistry: CanvasExportRegistry?

    var onViewportChanged: ((CanvasViewport) -> Void)?
    var onNodeSelected: ((String) -> Void)?
    var onNodeContextRequested: ((String) -> Void)?
    var onBackgroundSelected: (() -> Void)?

    override var isFlipped: Bool {
        true
    }

    override var mouseDownCanMoveWindow: Bool {
        false
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupLayers()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            exportRegistry?.bind(sceneView: nil)
            displayLink.stop()
        } else {
            exportRegistry?.bind(sceneView: self)
            displayLink.start()
            invalidateVisualCaches()
        }
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        updateHostBackground()
        invalidateVisualCaches()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateHostBackground()
        invalidateVisualCaches()
    }

    override func layout() {
        super.layout()

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer?.frame = bounds
        metalLayer.frame = bounds
        edgeContainerLayer.frame = bounds
        labelContainerLayer.frame = bounds
        cardContainerLayer.frame = bounds
        CATransaction.commit()

        camera.viewportSize = bounds.size
        updateMetalDrawableSize()
        applyPendingFitOrZoomIfNeeded()
        revealFocusedNodeIfNeeded()
        updatePresentationDetailed(forceViewportPublish: true)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()

        if let trackingArea {
            removeTrackingArea(trackingArea)
        }

        let trackingArea = NSTrackingArea(
            rect: bounds,
            options: [.activeInKeyWindow, .mouseMoved, .mouseEnteredAndExited, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(trackingArea)
        self.trackingArea = trackingArea
    }

    func update(
        contentToken: Int,
        scene: SemanticCanvasScene,
        metadataDensity: GraphMetadataDensity,
        cardScale: CGFloat,
        desiredZoomScale: CGFloat,
        zoomRequestToken: Int,
        fitWorldRect: CGRect?,
        fitZoomScale: CGFloat?,
        fitToken: Int,
        centerPoint: CGPoint?,
        centerRequestToken: Int,
        focusedNodeID: String?,
        focusRevealToken: Int,
        gridStyle: CanvasGridStyle,
        addToContextModeEnabled: Bool
    ) {
        guard isPausedForOverview == false else {
            return
        }

        let updateSignature = CanvasUpdateSignature(
            contentToken: contentToken,
            metadataDensity: metadataDensity,
            cardScale: cardScale,
            desiredZoomScale: desiredZoomScale,
            zoomRequestToken: zoomRequestToken,
            fitToken: fitToken,
            centerRequestToken: centerRequestToken,
            focusedNodeID: focusedNodeID,
            focusRevealToken: focusRevealToken,
            gridStyle: gridStyle,
            addToContextModeEnabled: addToContextModeEnabled
        )
        if lastAppliedUpdateSignature == updateSignature {
            return
        }
        lastAppliedUpdateSignature = updateSignature

        self.desiredZoomScale = desiredZoomScale
        self.desiredZoomRequestToken = zoomRequestToken
        self.desiredFitZoomScale = fitZoomScale
        self.focusedNodeID = focusedNodeID
        if self.gridStyle != gridStyle {
            self.gridStyle = gridStyle
            needsGridRedraw = true
        }
        self.addToContextModeEnabled = addToContextModeEnabled

        let scale = currentSnapshotScale
        let shouldRebuildSnapshot =
            lastRenderedContentToken != contentToken ||
            lastRenderedMetadataDensity != metadataDensity ||
            lastRenderedCardScale != cardScale ||
            lastRenderedSnapshotScale != scale

        if shouldRebuildSnapshot {
            let startTime = CACurrentMediaTime()
            sceneSnapshot = CanvasSceneSnapshot(scene: scene, scale: scale, density: metadataDensity, cardScale: cardScale)
            logger.debug("scene snapshot rebuilt in \(CACurrentMediaTime() - startTime, format: .fixed(precision: 4))s")
            renderSnapshotCache = nil
            rebuildRenderableLayers(
                scale: scale,
                renderSnapshot: nil,
                refreshExistingTextures: true,
                pruneMissingLayers: true
            )
            lastRenderedContentToken = contentToken
            lastRenderedMetadataDensity = metadataDensity
            lastRenderedCardScale = cardScale
            lastRenderedSnapshotScale = scale
        }

        pendingFitToken = fitToken
        pendingFitWorldRect = fitWorldRect
        pendingCenterRequestToken = centerRequestToken
        pendingCenterPoint = centerPoint

        if lastAppliedFocusRevealToken != focusRevealToken {
            pendingFocusRevealToken = focusRevealToken
            pendingFocusedNodeID = focusedNodeID
        }

        applyPendingFitOrZoomIfNeeded()
        revealFocusedNodeIfNeeded()
        updatePresentationDetailed(forceViewportPublish: true)
    }

    func setPaused(_ paused: Bool) {
        guard paused != isPausedForOverview else {
            return
        }

        isPausedForOverview = paused
        if paused {
            displayLink.stop()
            return
        }

        if window != nil {
            displayLink.start()
        }
        invalidateVisualCaches()
        updatePresentationDetailed(forceViewportPublish: true)
    }

    override func mouseDown(with event: NSEvent) {
        gestureRecognizer.handleMouseDown(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseMoved(with event: NSEvent) {
        guard performanceMode.allowsHoverEffects else {
            updateHoveredNode(to: nil)
            return
        }

        let point = convert(event.locationInWindow, from: nil)
        updateHoveredNode(to: hitTestNodeID(atScreenPoint: point))
    }

    override func mouseExited(with event: NSEvent) {
        updateHoveredNode(to: nil)
    }

    override func mouseDragged(with event: NSEvent) {
        let currentPoint = convert(event.locationInWindow, from: nil)
        if gestureRecognizer.handleMouseDragged(to: currentPoint, camera: &camera) {
            updatePresentationDetailed(forceViewportPublish: false)
        }
    }

    override func mouseUp(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        gestureRecognizer.handleMouseUp(
            at: point,
            modifiers: event.modifierFlags,
            addToContextModeEnabled: addToContextModeEnabled,
            hitTestNodeID: { [weak self] p in self?.hitTestNodeID(atScreenPoint: p) },
            onNodeSelected: onNodeSelected,
            onNodeContextRequested: onNodeContextRequested,
            onBackgroundSelected: onBackgroundSelected
        )
        publishViewportIfNeeded(force: true)
        updatePresentationDetailed(forceViewportPublish: true)
    }

    override func scrollWheel(with event: NSEvent) {
        if gestureRecognizer.handleScrollWheel(event, camera: &camera) {
            updatePresentationDetailed(forceViewportPublish: false)
        } else {
            super.scrollWheel(with: event)
        }
    }

    override func magnify(with event: NSEvent) {
        if event.phase == .began {
            isMagnifyGestureActive = true
        }

        let eventPoint = convert(event.locationInWindow, from: nil)
        if gestureRecognizer.handleMagnify(event, at: eventPoint, camera: &camera) {
            updatePresentationDetailed(forceViewportPublish: false)
        }

        if event.phase == .ended || event.phase == .cancelled {
            let didFinishMagnifyInteraction = isMagnifyGestureActive
            isMagnifyGestureActive = false
            guard didFinishMagnifyInteraction else {
                return
            }
            refreshTextureResolutionAfterZoomIfNeeded()
        }
    }

    private func setupLayers() {
        wantsLayer = true

        let rootLayer = CALayer()
        rootLayer.masksToBounds = true
        layer = rootLayer
        updateHostBackground()

        if let metalDevice = gridRenderer?.metalDevice {
            metalLayer.device = metalDevice
        }
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.framebufferOnly = true
        metalLayer.isOpaque = false
        metalLayer.contentsScale = currentSnapshotScale

        edgeContainerLayer.actions = ["path": NSNull(), "position": NSNull(), "bounds": NSNull()]
        labelContainerLayer.actions = ["position": NSNull(), "bounds": NSNull()]
        cardContainerLayer.actions = ["position": NSNull(), "bounds": NSNull()]

        rootLayer.addSublayer(metalLayer)
        rootLayer.addSublayer(edgeContainerLayer)
        rootLayer.addSublayer(labelContainerLayer)
        rootLayer.addSublayer(cardContainerLayer)
    }

    private func updateHostBackground() {
        layer?.backgroundColor = canvasBackgroundColor.cgColor
    }

    private func updateMetalDrawableSize() {
        let scale = currentSnapshotScale
        metalLayer.contentsScale = scale

        guard bounds.width > 0, bounds.height > 0, scale > 0 else {
            metalLayer.drawableSize = .zero
            return
        }

        metalLayer.drawableSize = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        needsGridRedraw = true
    }

    private func rebuildRenderableLayers(
        scale: CGFloat,
        renderSnapshot: CanvasSceneSnapshot? = nil,
        refreshExistingTextures: Bool,
        pruneMissingLayers: Bool
    ) {
        let renderSnapshot = renderSnapshot ?? renderSnapshotForCurrentViewport()

        CATransaction.begin()
        CATransaction.setDisableActions(true)

        let performanceMode = performanceMode
        let rendersEdgesWithMetal = rendersEdgesWithMetal(for: performanceMode)
        var liveCardIDs = Set<String>()
        var liveLabelIDs = Set<String>()
        var liveEdgeIDs = Set<String>()

        for node in renderSnapshot.nodes {
            if pruneMissingLayers {
                liveCardIDs.insert(node.id)
            }
            let layer = cardLayers[node.id] ?? CALayer()
            if cardLayers[node.id] == nil {
                layer.contentsGravity = .resize
                layer.minificationFilter = CALayerContentsFilter.trilinear
                layer.magnificationFilter = CALayerContentsFilter.trilinear
                cardContainerLayer.addSublayer(layer)
                cardLayers[node.id] = layer
            }

            if refreshExistingTextures || cardTextureSizes[node.id] == nil {
                if let texture = snapshotCache.texture(for: node, scale: scale, appearance: effectiveAppearance) {
                    layer.contents = texture.cgImage
                    cardTextureSizes[node.id] = texture.logicalSize
                }
            }
        }

        for edge in renderSnapshot.edges {
            if pruneMissingLayers, rendersEdgesWithMetal == false {
                liveEdgeIDs.insert(edge.id)
            }
            if rendersEdgesWithMetal == false {
                let layer = edgeLayers[edge.id] ?? CAShapeLayer()
                if edgeLayers[edge.id] == nil {
                    layer.fillColor = nil
                    layer.lineCap = CAShapeLayerLineCap.round
                    layer.lineJoin = CAShapeLayerLineJoin.round
                    layer.shadowOffset = .zero
                    edgeContainerLayer.addSublayer(layer)
                    edgeLayers[edge.id] = layer
                }

                layer.strokeColor = canvasEdgeColor(for: edge.kind, emphasis: edge.emphasis).cgColor
                layer.shadowRadius = performanceMode.allowsEdgeGlow ? edge.glowRadius : 0
                layer.shadowOpacity = 0
            }

            if performanceMode.allowsLabels, let label = edge.label {
                if pruneMissingLayers {
                    liveLabelIDs.insert(label.id)
                }
                let labelLayer = labelLayers[label.id] ?? CALayer()
                if labelLayers[label.id] == nil {
                    labelLayer.contentsGravity = .resize
                    labelLayer.minificationFilter = CALayerContentsFilter.trilinear
                    labelLayer.magnificationFilter = CALayerContentsFilter.trilinear
                    labelContainerLayer.addSublayer(labelLayer)
                    labelLayers[label.id] = labelLayer
                }

                if refreshExistingTextures || labelTextureSizes[label.id] == nil {
                    if let texture = snapshotCache.texture(for: label, scale: scale, appearance: effectiveAppearance) {
                        labelLayer.contents = texture.cgImage
                        labelTextureSizes[label.id] = texture.logicalSize
                    }
                }
            }
        }

        if pruneMissingLayers {
            removeMissingLayers(from: &cardLayers, keeping: liveCardIDs)
            removeMissingLayers(from: &labelLayers, keeping: liveLabelIDs)
            removeMissingLayers(from: &edgeLayers, keeping: liveEdgeIDs)
            cardTextureSizes = cardTextureSizes.filter { liveCardIDs.contains($0.key) }
            labelTextureSizes = labelTextureSizes.filter { liveLabelIDs.contains($0.key) }
        }

        CATransaction.commit()
    }

    private func removeMissingLayers<Layer: CALayer>(from dictionary: inout [String: Layer], keeping ids: Set<String>) {
        for key in dictionary.keys where ids.contains(key) == false {
            dictionary[key]?.removeFromSuperlayer()
            dictionary.removeValue(forKey: key)
        }
    }

    private func applyPendingFitOrZoomIfNeeded() {
        if
            let pendingFitToken,
            lastAppliedFitToken != pendingFitToken,
            let pendingFitWorldRect,
            pendingFitWorldRect.isNull == false,
            pendingFitWorldRect.isEmpty == false,
            camera.viewportSize.width > 0,
            camera.viewportSize.height > 0
        {
            camera.fit(
                to: pendingFitWorldRect,
                minimumZoom: CanvasEngineDependencies.minimumZoom,
                maximumZoom: CanvasEngineDependencies.maximumZoom
            )
            if let desiredFitZoomScale {
                camera.setZoom(
                    desiredFitZoomScale,
                    anchoredAt: CGPoint(x: bounds.midX, y: bounds.midY),
                    minimumZoom: CanvasEngineDependencies.minimumZoom,
                    maximumZoom: CanvasEngineDependencies.maximumZoom
                )
            }
            lastAppliedFitToken = pendingFitToken
            return
        }

        if
            let pendingCenterRequestToken,
            lastAppliedCenterRequestToken != pendingCenterRequestToken,
            let pendingCenterPoint
        {
            camera.center = pendingCenterPoint
            lastAppliedCenterRequestToken = pendingCenterRequestToken
            return
        }

        applyZoomRequestIfNeeded()
    }

    private func revealFocusedNodeIfNeeded() {
        guard
            let revealToken = pendingFocusRevealToken,
            lastAppliedFocusRevealToken != revealToken
        else {
            return
        }

        defer {
            lastAppliedFocusRevealToken = revealToken
            pendingFocusRevealToken = nil
        }

        guard let pendingFocusedNodeID else {
            self.pendingFocusedNodeID = nil
            return
        }

        self.pendingFocusedNodeID = nil

        guard
            let node = sceneSnapshot.nodes.first(where: { $0.id == pendingFocusedNodeID }),
            let nextCenter = camera.revealedCenter(for: effectiveWorldRect(for: node))
        else {
            return
        }

        camera.center = nextCenter
    }

    private func applyZoomRequestIfNeeded() {
        guard lastAppliedZoomRequestToken != desiredZoomRequestToken else {
            return
        }

        guard abs(camera.zoomScale - desiredZoomScale) > CanvasEngineConstants.viewportEpsilon else {
            lastAppliedZoomRequestToken = desiredZoomRequestToken
            return
        }

        camera.setZoom(
            desiredZoomScale,
            anchoredAt: CGPoint(x: bounds.midX, y: bounds.midY),
            minimumZoom: CanvasEngineDependencies.minimumZoom,
            maximumZoom: CanvasEngineDependencies.maximumZoom
        )
        lastAppliedZoomRequestToken = desiredZoomRequestToken
    }

    private func updatePresentationDetailed(forceViewportPublish: Bool) {
        let renderSnapshot = renderSnapshotForCurrentViewport()
        rebuildRenderableLayers(
            scale: resolvedTextureRenderScale,
            renderSnapshot: renderSnapshot,
            refreshExistingTextures: false,
            pruneMissingLayers: forceViewportPublish
        )
        currentRenderSnapshot = renderSnapshot

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        metalLayer.setAffineTransform(.identity)
        let performanceMode = performanceMode
        let rendersEdgesWithMetal = rendersEdgesWithMetal(for: performanceMode)
        let activeHighlightNodeID = resolvedActiveHighlightNodeID(for: renderSnapshot, performanceMode: performanceMode)
        edgeContainerLayer.setAffineTransform(.identity)
        edgeContainerLayer.isHidden = rendersEdgesWithMetal
        labelContainerLayer.setAffineTransform(.identity)
        cardContainerLayer.setAffineTransform(.identity)
        var nextMetalEdgeSegments: [CanvasMetalEdgeSegment] = []

        let paddedVisibleRect = camera.visibleWorldRect.insetBy(dx: -240 / camera.zoomScale, dy: -240 / camera.zoomScale)
        let effectiveWorldRectsByNodeID = Dictionary(uniqueKeysWithValues: renderSnapshot.nodes.map { ($0.id, effectiveWorldRect(for: $0)) })

        for node in renderSnapshot.nodes {
            guard let layer = cardLayers[node.id] else {
                continue
            }

            let worldRect = effectiveWorldRectsByNodeID[node.id] ?? node.worldRect
            let frame = camera.screenRect(fromWorld: worldRect)
            let isVisible = worldRect.intersects(paddedVisibleRect)
            layer.isHidden = isVisible == false
            if isVisible, let logicalSize = cardTextureSizes[node.id] {
                let size = CGSize(
                    width: logicalSize.width * camera.zoomScale,
                    height: logicalSize.height * camera.zoomScale
                )
                let center = CGPoint(x: frame.midX, y: frame.midY)
                layer.frame = CGRect(
                    x: center.x - (size.width / 2),
                    y: center.y - (size.height / 2),
                    width: size.width,
                    height: size.height
                )
            }
        }

        for edge in renderSnapshot.edges {
            let sourceWorldRect = effectiveWorldRectsByNodeID[edge.sourceID] ?? edge.sourceWorldRect
            let targetWorldRect = effectiveWorldRectsByNodeID[edge.targetID] ?? edge.targetWorldRect
            let startWorld: CGPoint
            let endWorld: CGPoint
            let controlWorld: CGPoint

            let sourceCenter = CGPoint(x: sourceWorldRect.midX, y: sourceWorldRect.midY)
            let targetCenter = CGPoint(x: targetWorldRect.midX, y: targetWorldRect.midY)
            startWorld = canvasBoundaryPoint(
                of: sourceWorldRect,
                toward: targetCenter,
                fallbackDirection: CGVector(dx: targetCenter.x - sourceCenter.x, dy: targetCenter.y - sourceCenter.y),
                defaultDirection: CGVector(dx: 1, dy: 0)
            )
            endWorld = canvasBoundaryPoint(
                of: targetWorldRect,
                toward: sourceCenter,
                fallbackDirection: CGVector(dx: sourceCenter.x - targetCenter.x, dy: sourceCenter.y - targetCenter.y),
                defaultDirection: CGVector(dx: -1, dy: 0)
            )
            controlWorld = canvasControlPoint(start: startWorld, end: endWorld, emphasis: edge.emphasis, weight: edge.weight)

            let start = camera.screenPoint(fromWorld: startWorld)
            let control = camera.screenPoint(fromWorld: controlWorld)
            let end = camera.screenPoint(fromWorld: endWorld)
            let worldBounds = canvasRect(containing: [startWorld, controlWorld, endWorld])
            let isVisible = worldBounds.intersects(paddedVisibleRect)

            if rendersEdgesWithMetal {
                if isVisible {
                    nextMetalEdgeSegments.append(
                        contentsOf: metalEdgeSegments(
                            for: edge,
                            start: start,
                            control: control,
                            end: end,
                            activeHighlightNodeID: activeHighlightNodeID,
                            performanceMode: performanceMode
                        )
                    )
                }
            } else if let layer = edgeLayers[edge.id] {
                layer.isHidden = isVisible == false
                if isVisible {
                    let path = CGMutablePath()
                    path.move(to: start)
                    path.addQuadCurve(to: end, control: control)
                    layer.path = path
                    layer.lineWidth = edge.lineWidth * camera.zoomScale
                    layer.lineDashPattern = edge.dashPattern.isEmpty
                        ? nil
                        : edge.dashPattern.map { NSNumber(value: Double($0 * camera.zoomScale)) }
                    layer.shadowColor = canvasEdgeColor(for: edge.kind, emphasis: edge.emphasis).cgColor
                    layer.shadowRadius = performanceMode.allowsEdgeGlow ? edge.glowRadius : 0
                }
            }

            if
                performanceMode.allowsLabels,
                let label = edge.label,
                let labelLayer = labelLayers[label.id],
                let logicalSize = labelTextureSizes[label.id]
            {
                let size = CGSize(width: logicalSize.width * camera.zoomScale, height: logicalSize.height * camera.zoomScale)
                let labelWorldPoint = canvasQuadraticPoint(start: startWorld, control: controlWorld, end: endWorld, t: 0.52)
                let center = camera.screenPoint(fromWorld: labelWorldPoint)
                labelLayer.isHidden = isVisible == false
                if isVisible {
                    labelLayer.frame = CGRect(
                        x: center.x - (size.width / 2),
                        y: center.y - (size.height / 2),
                        width: size.width,
                        height: size.height
                    )
                }
            }
        }

        metalEdgeSegments = nextMetalEdgeSegments
        if performanceMode.allowsLabels == false {
            for layer in labelLayers.values {
                layer.isHidden = true
            }
        }

        CATransaction.commit()

        applyVisualState(using: renderSnapshot)
        needsGridRedraw = true
        publishViewportIfNeeded(force: forceViewportPublish)
    }

    private func publishViewportIfNeeded(force: Bool) {
        let viewport = camera.viewport

        if let lastPublishedViewport,
           lastPublishedViewport.isApproximatelyEqual(to: viewport, tolerance: CanvasEngineConstants.viewportEpsilon),
           force == false {
            return
        }

        let now = CACurrentMediaTime()
        if force == false, now - lastPublishedAt < CanvasEngineConstants.interactionViewportPublishInterval {
            return
        }

        lastPublishedViewport = viewport
        lastPublishedAt = now
        onViewportChanged?(viewport)
    }

    private func displayLinkDidTick() {
        guard isPausedForOverview == false, needsGridRedraw, window != nil else {
            return
        }

        gridRenderer?.draw(
            on: metalLayer,
            camera: camera,
            appearance: effectiveAppearance,
            style: gridStyle,
            edgeSegments: metalEdgeSegments
        )
        needsGridRedraw = false
    }

    private func invalidateVisualCaches() {
        snapshotCache.invalidateAll()
        updateMetalDrawableSize()
        renderSnapshotCache = nil
        currentRenderSnapshot = .empty
        rebuildRenderableLayers(
            scale: resolvedTextureRenderScale,
            renderSnapshot: nil,
            refreshExistingTextures: true,
            pruneMissingLayers: true
        )
        updatePresentationDetailed(forceViewportPublish: true)
    }

    private func applyVisualState(using renderSnapshot: CanvasSceneSnapshot) {
        let performanceMode = performanceMode
        let activeHighlightNodeID = resolvedActiveHighlightNodeID(for: renderSnapshot, performanceMode: performanceMode)
        let hoveredNeighborhood = hoveredNeighborhood(
            for: activeHighlightNodeID,
            performanceMode: performanceMode,
            edges: renderSnapshot.edges
        )
        let visibleLabelIDs = resolvedVisibleLabelIDs(
            for: renderSnapshot,
            activeHighlightNodeID: activeHighlightNodeID,
            performanceMode: performanceMode
        )

        CATransaction.begin()
        CATransaction.setAnimationDuration(0.1)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))

        for node in renderSnapshot.nodes {
            guard let layer = cardLayers[node.id] else {
                continue
            }

            let state = resolvedNodeVisualState(
                for: node,
                activeHighlightNodeID: activeHighlightNodeID,
                hoveredNeighborhood: hoveredNeighborhood
            )
            layer.opacity = state.opacity
            layer.transform = CATransform3DMakeScale(state.scale, state.scale, 1)
            layer.zPosition = state.zPosition
        }

        for edge in renderSnapshot.edges {
            guard let layer = edgeLayers[edge.id] else {
                continue
            }

            let state = resolvedEdgeVisualState(
                for: edge,
                activeHighlightNodeID: activeHighlightNodeID,
                performanceMode: performanceMode
            )
            layer.opacity = state.opacity
            layer.shadowOpacity = state.shadowOpacity
            layer.lineWidth = state.lineWidth * camera.zoomScale
        }

        for edge in renderSnapshot.edges {
            guard let label = edge.label, let layer = labelLayers[label.id] else {
                continue
            }

            let shouldShow = shouldShowLabel(
                for: edge,
                activeHighlightNodeID: activeHighlightNodeID,
                performanceMode: performanceMode,
                visibleLabelIDs: visibleLabelIDs
            )
            layer.opacity = shouldShow ? 1 : 0
        }

        CATransaction.commit()
    }

    private func resolvedActiveHighlightNodeID(
        for renderSnapshot: CanvasSceneSnapshot,
        performanceMode: PerformanceMode
    ) -> String? {
        performanceMode.allowsHoverEffects
            ? (hoveredNodeID ?? focusedNodeID ?? renderSnapshot.focusID)
            : (focusedNodeID ?? renderSnapshot.focusID)
    }

    private func rendersEdgesWithMetal(for performanceMode: PerformanceMode) -> Bool {
        gridRenderer != nil && performanceMode != .full
    }

    private func hoveredNeighborhood(
        for activeHighlightNodeID: String?,
        performanceMode: PerformanceMode,
        edges: [CanvasEdgeRenderItem]
    ) -> Set<String> {
        guard let activeHighlightNodeID else {
            return []
        }
        if performanceMode.allowsHoverEffects {
            return canvasHoveredNeighborhood(hoveredNodeID: activeHighlightNodeID, edges: edges)
        }
        return [activeHighlightNodeID]
    }

    private func resolvedVisibleLabelIDs(
        for renderSnapshot: CanvasSceneSnapshot,
        activeHighlightNodeID: String?,
        performanceMode: PerformanceMode
    ) -> Set<String> {
        guard performanceMode.allowsLabels else {
            return []
        }
        return canvasVisibleLabelIDs(
            edges: renderSnapshot.edges,
            hoveredNodeID: activeHighlightNodeID,
            focusID: focusedNodeID ?? renderSnapshot.focusID,
            baseCap: renderSnapshot.labelVisibilityCap
        )
    }

    private func resolvedNodeVisualState(
        for node: CanvasNodeRenderItem,
        activeHighlightNodeID: String?,
        hoveredNeighborhood: Set<String>
    ) -> (opacity: Float, scale: CGFloat, zPosition: CGFloat) {
        let isHovered = node.id == hoveredNodeID
        let isInHoveredNeighborhood = hoveredNeighborhood.contains(node.id)

        guard activeHighlightNodeID != nil else {
            return (Float(node.opacity), 1, CGFloat(canvasEmphasisRank(node.emphasis)))
        }
        if isHovered {
            return (1, 1.035, 24)
        }
        if isInHoveredNeighborhood {
            return (Float(max(node.opacity, 0.9)), 1.01, 16)
        }
        return (Float(max(node.opacity * 0.68, 0.18)), 1, 4)
    }

    private func resolvedEdgeVisualState(
        for edge: CanvasEdgeRenderItem,
        activeHighlightNodeID: String?,
        performanceMode: PerformanceMode
    ) -> (opacity: Float, shadowOpacity: Float, lineWidth: CGFloat) {
        let allowsEdgeGlow = performanceMode.allowsEdgeGlow
        let isHoveredEdge = activeHighlightNodeID != nil &&
            (edge.sourceID == activeHighlightNodeID || edge.targetID == activeHighlightNodeID)

        guard activeHighlightNodeID != nil else {
            return (
                Float(edge.opacity),
                allowsEdgeGlow ? Float(edge.glowOpacity) : 0,
                edge.lineWidth
            )
        }
        if isHoveredEdge {
            return (
                0.96,
                allowsEdgeGlow ? Float(min(edge.glowOpacity + 0.08, 0.56)) : 0,
                edge.lineWidth * 1.08
            )
        }
        return (
            Float(max(edge.opacity * 0.22, 0.03)),
            allowsEdgeGlow ? Float(edge.glowOpacity * 0.35) : 0,
            edge.lineWidth
        )
    }

    private func metalEdgeSegments(
        for edge: CanvasEdgeRenderItem,
        start: CGPoint,
        control: CGPoint,
        end: CGPoint,
        activeHighlightNodeID: String?,
        performanceMode: PerformanceMode
    ) -> [CanvasMetalEdgeSegment] {
        let state = resolvedEdgeVisualState(
            for: edge,
            activeHighlightNodeID: activeHighlightNodeID,
            performanceMode: performanceMode
        )
        let color = canvasEdgeColor(for: edge.kind, emphasis: edge.emphasis)
            .metalRGBA(alpha: CGFloat(state.opacity))
        let lineWidth = max(state.lineWidth * camera.zoomScale, 0.75)
        let samples = performanceMode == .minimal ? 6 : 10
        let points = stride(from: 0, through: samples, by: 1).map { index in
            canvasQuadraticPoint(
                start: start,
                control: control,
                end: end,
                t: CGFloat(index) / CGFloat(samples)
            )
        }

        return zip(points, points.dropFirst()).map { segmentStart, segmentEnd in
            CanvasMetalEdgeSegment(
                start: segmentStart,
                end: segmentEnd,
                width: lineWidth,
                color: color
            )
        }
    }

    private func shouldShowLabel(
        for edge: CanvasEdgeRenderItem,
        activeHighlightNodeID: String?,
        performanceMode: PerformanceMode,
        visibleLabelIDs: Set<String>
    ) -> Bool {
        performanceMode.allowsLabels &&
            visibleLabelIDs.contains(edge.id) &&
            (activeHighlightNodeID == nil || edge.sourceID == activeHighlightNodeID || edge.targetID == activeHighlightNodeID)
    }

    private func hitTestNodeID(atScreenPoint screenPoint: CGPoint) -> String? {
        let worldPoint = camera.worldPoint(fromScreen: screenPoint)
        return renderSnapshotForCurrentViewport(paddingScreenPoints: 120).nodes
            .enumerated()
            .filter { _, node in
                effectiveWorldRect(for: node).contains(worldPoint)
            }
            .max(by: { canvasEmphasisRank($0.element.emphasis) < canvasEmphasisRank($1.element.emphasis) })?
            .element
            .id
    }

    private func updateHoveredNode(to nodeID: String?) {
        guard hoveredNodeID != nodeID else {
            return
        }

        hoveredNodeID = nodeID
        if rendersEdgesWithMetal(for: performanceMode) {
            updatePresentationDetailed(forceViewportPublish: false)
            return
        }
        let snapshot = (currentRenderSnapshot.nodes.isEmpty && currentRenderSnapshot.edges.isEmpty)
            ? renderSnapshotForCurrentViewport()
            : currentRenderSnapshot
        applyVisualState(using: snapshot)
    }

    private func effectiveWorldRect(for node: CanvasNodeRenderItem) -> CGRect {
        guard let logicalSize = cardTextureSizes[node.id] else {
            return node.worldRect
        }

        let center = CGPoint(x: node.worldRect.midX, y: node.worldRect.midY)
        return CGRect(
            x: center.x - (logicalSize.width / 2),
            y: center.y - (logicalSize.height / 2),
            width: logicalSize.width,
            height: logicalSize.height
        )
    }

    private var currentSnapshotScale: CGFloat {
        window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
    }

    private var resolvedTextureRenderScale: CGFloat {
        currentSnapshotScale * textureZoomResolutionMultiplier
    }

    private var canvasBackgroundColor: NSColor {
        NSColor.clear
    }

    private var performanceMode: PerformanceMode {
        PerformanceMode(snapshot: sceneSnapshot)
    }

    private func refreshTextureResolutionAfterZoomIfNeeded() {
        let updatedMultiplier = canvasTextureZoomResolutionMultiplier(for: camera.zoomScale)
        guard abs(updatedMultiplier - textureZoomResolutionMultiplier) > 0.001 else {
            return
        }

        textureZoomResolutionMultiplier = updatedMultiplier
        let snapshot = currentRenderSnapshot.nodes.isEmpty && currentRenderSnapshot.edges.isEmpty
            ? renderSnapshotForCurrentViewport()
            : currentRenderSnapshot
        rebuildRenderableLayers(
            scale: resolvedTextureRenderScale,
            renderSnapshot: snapshot,
            refreshExistingTextures: true,
            pruneMissingLayers: false
        )
        updatePresentationDetailed(forceViewportPublish: true)
    }

    private func renderSnapshotForCurrentViewport(paddingScreenPoints: CGFloat = 480) -> CanvasSceneSnapshot {
        guard
            camera.viewportSize.width > 0,
            camera.viewportSize.height > 0,
            camera.zoomScale > CanvasEngineConstants.viewportEpsilon
        else {
            return sceneSnapshot
        }

        if canvasShouldRenderFullSnapshot(
            visibleRect: camera.visibleWorldRect,
            zoomScale: camera.zoomScale,
            documentSize: camera.documentSize
        ) {
            let key = RenderSnapshotKey(
                visibleRect: camera.visibleWorldRect,
                zoomScale: camera.zoomScale,
                paddingScreenPoints: paddingScreenPoints,
                viewportSize: camera.viewportSize,
                sceneNodeCount: sceneSnapshot.nodes.count,
                sceneEdgeCount: sceneSnapshot.edges.count,
                fullSnapshot: true
            )
            renderSnapshotCache = (key, sceneSnapshot)
            return sceneSnapshot
        }

        let worldPadding = paddingScreenPoints / camera.zoomScale
        let key = RenderSnapshotKey(
            visibleRect: camera.visibleWorldRect,
            zoomScale: camera.zoomScale,
            paddingScreenPoints: paddingScreenPoints,
            viewportSize: camera.viewportSize,
            sceneNodeCount: sceneSnapshot.nodes.count,
            sceneEdgeCount: sceneSnapshot.edges.count,
            fullSnapshot: false
        )

        if let renderSnapshotCache, renderSnapshotCache.key.isApproximatelyEqual(to: key) {
            return renderSnapshotCache.value
        }

        let snapshot = sceneSnapshot.culled(to: camera.visibleWorldRect, padding: worldPadding)
        renderSnapshotCache = (key, snapshot)
        return snapshot
    }

    func exportPNGData() -> Data? {
        guard bounds.width > 0, bounds.height > 0 else {
            return nil
        }

        layoutSubtreeIfNeeded()
        displayIfNeeded()

        guard let rep = bitmapImageRepForCachingDisplay(in: bounds) else {
            return nil
        }

        cacheDisplay(in: bounds, to: rep)
        return rep.representation(using: .png, properties: [:])
    }

    /// Fast viewport snapshot for transition effects.
    /// Avoids forcing layout passes and PNG compression on the main thread.
    func exportViewportSnapshotImage(snapshotScale: CGFloat = 0.75) -> NSImage? {
        guard bounds.width > 0, bounds.height > 0 else {
            return nil
        }
        guard let rootLayer = layer else {
            guard
                let data = exportPNGData(),
                let image = NSImage(data: data)
            else {
                return nil
            }
            return image
        }

        let backingScale = max(window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2, 1)
        let scale = max(backingScale * max(snapshotScale, 0.35), 1)
        let pixelWidth = max(Int(ceil(bounds.width * scale)), 1)
        let pixelHeight = max(Int(ceil(bounds.height * scale)), 1)

        guard
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: pixelWidth,
                pixelsHigh: pixelHeight,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            ),
            let context = NSGraphicsContext(bitmapImageRep: rep)
        else {
            return nil
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context

        let cgContext = context.cgContext
        cgContext.saveGState()
        // CALayer renders into an unflipped CoreGraphics space. Flip once so
        // the captured image matches the on-screen (flipped) canvas orientation.
        cgContext.translateBy(x: 0, y: CGFloat(pixelHeight))
        cgContext.scaleBy(x: scale, y: -scale)
        rootLayer.render(in: cgContext)
        cgContext.restoreGState()

        NSGraphicsContext.restoreGraphicsState()
        guard let cgImage = rep.cgImage else {
            return nil
        }
        return NSImage(cgImage: cgImage, size: bounds.size)
    }

    func exportFullGraphPNGData() -> Data? {
        guard sceneSnapshot.nodes.isEmpty == false else {
            return nil
        }

        let nodeRects = sceneSnapshot.nodes.map(\.worldRect)
        let edgeRects = sceneSnapshot.edges.map { canvasRect(containing: [$0.start, $0.control, $0.end]) }
        guard let worldBounds = (nodeRects + edgeRects).reduce(CGRect?.none, { partial, rect in
            guard rect.isNull == false, rect.isEmpty == false else { return partial }
            if let partial {
                return partial.union(rect)
            }
            return rect
        }) else {
            return nil
        }

        let padding: CGFloat = 120
        let exportRect = worldBounds.insetBy(dx: -padding, dy: -padding)
        let maxPixels: CGFloat = 12_000
        let baseScale: CGFloat = max(window?.backingScaleFactor ?? 2, 1)
        let largestWorldDimension = max(exportRect.width, exportRect.height)
        let scaleDown = largestWorldDimension > 0 ? min(1, maxPixels / (largestWorldDimension * baseScale)) : 1
        let renderScale = max(baseScale * scaleDown, 0.5)

        let pixelWidth = max(Int(ceil(exportRect.width * renderScale)), 1)
        let pixelHeight = max(Int(ceil(exportRect.height * renderScale)), 1)
        guard
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: pixelWidth,
                pixelsHigh: pixelHeight,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            )
        else {
            return nil
        }

        rep.size = CGSize(width: exportRect.width, height: exportRect.height)
        guard let graphicsContext = NSGraphicsContext(bitmapImageRep: rep) else {
            return nil
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphicsContext
        let context = graphicsContext.cgContext
        context.setAllowsAntialiasing(true)
        context.setShouldAntialias(true)
        context.interpolationQuality = CGInterpolationQuality.high

        let backgroundColor = NSColor.windowBackgroundColor.cgColor
        context.setFillColor(backgroundColor)
        context.fill(CGRect(x: 0, y: 0, width: exportRect.width, height: exportRect.height))

        func imagePoint(from worldPoint: CGPoint) -> CGPoint {
            CGPoint(
                x: worldPoint.x - exportRect.minX,
                y: exportRect.maxY - worldPoint.y
            )
        }

        for edge in sceneSnapshot.edges {
            let start = imagePoint(from: edge.start)
            let control = imagePoint(from: edge.control)
            let end = imagePoint(from: edge.end)
            let path = CGMutablePath()
            path.move(to: start)
            path.addQuadCurve(to: end, control: control)
            context.addPath(path)
            if edge.glowOpacity > 0 {
                context.saveGState()
                context.addPath(path)
                context.setStrokeColor(canvasEdgeColor(for: edge.kind, emphasis: edge.emphasis).cgColor)
                context.setLineWidth(edge.lineWidth + edge.glowLineWidthExtra)
                context.setLineCap(CGLineCap.round)
                context.setLineJoin(CGLineJoin.round)
                context.setLineDash(phase: 0, lengths: edge.dashPattern)
                context.setAlpha(CGFloat(edge.glowOpacity))
                context.strokePath()
                context.restoreGState()
                context.addPath(path)
            }
            context.setStrokeColor(canvasEdgeColor(for: edge.kind, emphasis: edge.emphasis).cgColor)
            context.setLineWidth(edge.lineWidth)
            context.setLineCap(CGLineCap.round)
            context.setLineJoin(CGLineJoin.round)
            context.setLineDash(phase: 0, lengths: edge.dashPattern)
            context.setAlpha(CGFloat(edge.opacity))
            context.strokePath()
        }

        for edge in sceneSnapshot.edges {
            guard let label = edge.label, let texture = snapshotCache.texture(for: label, scale: renderScale, appearance: effectiveAppearance) else {
                continue
            }

            let center = imagePoint(from: label.worldPoint)
            let rect = CGRect(
                x: center.x - (texture.logicalSize.width / 2),
                y: center.y - (texture.logicalSize.height / 2),
                width: texture.logicalSize.width,
                height: texture.logicalSize.height
            )
            context.setAlpha(1)
            context.draw(texture.cgImage, in: rect)
        }

        let sortedNodes = sceneSnapshot.nodes.sorted { lhs, rhs in
            canvasEmphasisRank(lhs.emphasis) < canvasEmphasisRank(rhs.emphasis)
        }
        for node in sortedNodes {
            guard let texture = snapshotCache.texture(for: node, scale: renderScale, appearance: effectiveAppearance) else {
                continue
            }
            let rect = CGRect(
                x: node.worldRect.minX - exportRect.minX,
                y: exportRect.maxY - node.worldRect.maxY,
                width: node.worldRect.width,
                height: node.worldRect.height
            )
            context.setAlpha(CGFloat(node.opacity))
            context.draw(texture.cgImage, in: rect)
        }

        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: NSBitmapImageRep.FileType.png, properties: [:])
    }

    func exportFullGraphSVGData() -> Data? {
        guard sceneSnapshot.nodes.isEmpty == false else {
            return nil
        }

        let nodeRects = sceneSnapshot.nodes.map(\.worldRect)
        let edgeRects = sceneSnapshot.edges.map { canvasRect(containing: [$0.start, $0.control, $0.end]) }
        guard let worldBounds = (nodeRects + edgeRects).reduce(CGRect?.none, { partial, rect in
            guard rect.isNull == false, rect.isEmpty == false else { return partial }
            if let partial {
                return partial.union(rect)
            }
            return rect
        }) else {
            return nil
        }

        let padding: CGFloat = 120
        let exportRect = worldBounds.insetBy(dx: -padding, dy: -padding)
        let renderScale = max(window?.backingScaleFactor ?? 2, 1)
        let backgroundColor = svgColorString(for: NSColor.windowBackgroundColor, opacity: 1)

        var lines: [String] = []
        lines.append(#"<?xml version="1.0" encoding="UTF-8"?>"#)
        lines.append(
            #"<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="\#(svgNumber(exportRect.width))" height="\#(svgNumber(exportRect.height))" viewBox="0 0 \#(svgNumber(exportRect.width)) \#(svgNumber(exportRect.height))">"#
        )
        lines.append(#"  <defs><filter id="edge-glow"><feGaussianBlur stdDeviation="3"/></filter></defs>"#)
        lines.append(#"  <rect width="100%" height="100%" fill="\#(backgroundColor)"/>"#)

        for edge in sceneSnapshot.edges {
            let stroke = svgColorString(for: canvasEdgeColor(for: edge.kind, emphasis: edge.emphasis), opacity: edge.opacity)
            let glowStroke = svgColorString(for: canvasEdgeColor(for: edge.kind, emphasis: edge.emphasis), opacity: edge.glowOpacity)
            let dash = edge.dashPattern.isEmpty ? nil : edge.dashPattern.map(svgNumber).joined(separator: ",")
            let path = svgQuadraticPath(
                start: svgPoint(from: edge.start, origin: exportRect.origin),
                control: svgPoint(from: edge.control, origin: exportRect.origin),
                end: svgPoint(from: edge.end, origin: exportRect.origin)
            )

            if edge.glowOpacity > 0 {
                lines.append(
                    #"  <path d="\#(path)" fill="none" stroke="\#(glowStroke)" stroke-width="\#(svgNumber(edge.lineWidth + edge.glowLineWidthExtra))" stroke-linecap="round" stroke-linejoin="round"\#(dash.map { #" stroke-dasharray="\#($0)""# } ?? "") filter="url(#edge-glow)"/>"#
                )
            }

            lines.append(
                #"  <path d="\#(path)" fill="none" stroke="\#(stroke)" stroke-width="\#(svgNumber(edge.lineWidth))" stroke-linecap="round" stroke-linejoin="round"\#(dash.map { #" stroke-dasharray="\#($0)""# } ?? "")/>"#
            )
        }

        let visibleLabels = sceneSnapshot.edges.compactMap(\.label)
        for label in visibleLabels {
            guard
                let texture = snapshotCache.texture(for: label, scale: renderScale, appearance: effectiveAppearance),
                let imageData = pngData(for: texture.cgImage)
            else {
                continue
            }

            let center = svgPoint(from: label.worldPoint, origin: exportRect.origin)
            let x = center.x - (texture.logicalSize.width / 2)
            let y = center.y - (texture.logicalSize.height / 2)
            lines.append(
                #"  <image x="\#(svgNumber(x))" y="\#(svgNumber(y))" width="\#(svgNumber(texture.logicalSize.width))" height="\#(svgNumber(texture.logicalSize.height))" xlink:href="data:image/png;base64,\#(imageData.base64EncodedString())"/>"#
            )
        }

        let sortedNodes = sceneSnapshot.nodes.sorted { lhs, rhs in
            canvasEmphasisRank(lhs.emphasis) < canvasEmphasisRank(rhs.emphasis)
        }
        for node in sortedNodes {
            guard
                let texture = snapshotCache.texture(for: node, scale: renderScale, appearance: effectiveAppearance),
                let imageData = pngData(for: texture.cgImage)
            else {
                continue
            }

            lines.append(
                #"  <image x="\#(svgNumber(node.worldRect.minX - exportRect.minX))" y="\#(svgNumber(node.worldRect.minY - exportRect.minY))" width="\#(svgNumber(node.worldRect.width))" height="\#(svgNumber(node.worldRect.height))" opacity="\#(svgNumber(node.opacity))" xlink:href="data:image/png;base64,\#(imageData.base64EncodedString())"/>"#
            )
        }

        lines.append("</svg>")
        return lines.joined(separator: "\n").data(using: .utf8)
    }
}

private struct RenderSnapshotKey {
    let visibleRect: CGRect
    let zoomScale: CGFloat
    let paddingScreenPoints: CGFloat
    let viewportSize: CGSize
    let sceneNodeCount: Int
    let sceneEdgeCount: Int
    let fullSnapshot: Bool

    func isApproximatelyEqual(to other: RenderSnapshotKey, tolerance: CGFloat = 0.001) -> Bool {
        abs(visibleRect.minX - other.visibleRect.minX) <= tolerance &&
            abs(visibleRect.minY - other.visibleRect.minY) <= tolerance &&
            abs(visibleRect.width - other.visibleRect.width) <= tolerance &&
            abs(visibleRect.height - other.visibleRect.height) <= tolerance &&
            abs(zoomScale - other.zoomScale) <= tolerance &&
            abs(paddingScreenPoints - other.paddingScreenPoints) <= tolerance &&
            abs(viewportSize.width - other.viewportSize.width) <= tolerance &&
            abs(viewportSize.height - other.viewportSize.height) <= tolerance &&
            sceneNodeCount == other.sceneNodeCount &&
            sceneEdgeCount == other.sceneEdgeCount &&
            fullSnapshot == other.fullSnapshot
    }
}

private struct CanvasUpdateSignature: Equatable {
    let contentToken: Int
    let metadataDensity: GraphMetadataDensity
    let cardScale: CGFloat
    let desiredZoomScale: CGFloat
    let zoomRequestToken: Int
    let fitToken: Int
    let centerRequestToken: Int
    let focusedNodeID: String?
    let focusRevealToken: Int
    let gridStyle: CanvasGridStyle
    let addToContextModeEnabled: Bool
}

struct CanvasGridStyle: Equatable {
    var isVisible = true
    var spacing: CGFloat = 24
    var minorOpacity: Double = 0.08

    var majorOpacity: Double {
        min(minorOpacity * 1.6, 0.24)
    }
}

private func canvasEmphasisRank(_ emphasis: GraphEmphasis) -> Int {
    switch emphasis {
    case .focus:
        return 3
    case .related:
        return 2
    case .context:
        return 1
    }
}

private func canvasEdgeColor(for kind: SemanticEdgeKind, emphasis: GraphEmphasis) -> NSColor {
    switch kind {
    case .contains, .declares, .hasMember:
        return emphasis == .focus ? .systemGray : .systemGray.blended(withFraction: 0.15, of: .systemBlue) ?? .systemGray
    case .imports:
        return .systemCyan
    case .usesType:
        return .systemIndigo
    case .state:
        return .systemGreen
    case .binding:
        return .systemBlue
    case .protocolConformance:
        return .systemPink
    case .inheritsFrom, .extends:
        return .systemPink
    case .async:
        return .systemOrange
    case .structural:
        return .systemGray
    }
}

private func svgPoint(from worldPoint: CGPoint, origin: CGPoint) -> CGPoint {
    CGPoint(x: worldPoint.x - origin.x, y: worldPoint.y - origin.y)
}

private func svgQuadraticPath(start: CGPoint, control: CGPoint, end: CGPoint) -> String {
    "M \(svgNumber(start.x)) \(svgNumber(start.y)) Q \(svgNumber(control.x)) \(svgNumber(control.y)) \(svgNumber(end.x)) \(svgNumber(end.y))"
}

private func svgNumber(_ value: CGFloat) -> String {
    String(format: "%.3f", value)
}

private func svgNumber(_ value: Double) -> String {
    String(format: "%.3f", value)
}

private func svgColorString(for color: NSColor, opacity: Double) -> String {
    let resolved = color.usingColorSpace(.extendedSRGB) ?? color.usingColorSpace(.deviceRGB) ?? color
    let red = Int((resolved.redComponent * 255).rounded())
    let green = Int((resolved.greenComponent * 255).rounded())
    let blue = Int((resolved.blueComponent * 255).rounded())
    let alpha = max(0, min(opacity * Double(resolved.alphaComponent), 1))
    return "rgba(\(red),\(green),\(blue),\(svgNumber(alpha)))"
}

private extension NSColor {
    func metalRGBA(alpha: CGFloat) -> SIMD4<Float> {
        let rgb = usingColorSpace(.extendedSRGB) ?? usingColorSpace(.deviceRGB) ?? self
        let resolvedAlpha = max(0, min(alpha * rgb.alphaComponent, 1))
        return SIMD4(
            Float(rgb.redComponent),
            Float(rgb.greenComponent),
            Float(rgb.blueComponent),
            Float(resolvedAlpha)
        )
    }
}

private func pngData(for cgImage: CGImage) -> Data? {
    let rep = NSBitmapImageRep(cgImage: cgImage)
    return rep.representation(using: .png, properties: [:])
}

private func canvasRect(containing points: [CGPoint]) -> CGRect {
    guard let first = points.first else {
        return .null
    }

    var minX = first.x
    var minY = first.y
    var maxX = first.x
    var maxY = first.y

    for point in points.dropFirst() {
        minX = min(minX, point.x)
        minY = min(minY, point.y)
        maxX = max(maxX, point.x)
        maxY = max(maxY, point.y)
    }

    return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
}
