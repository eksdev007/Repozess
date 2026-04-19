import AppKit
import ReposesCanvasModel

/// Centralized canvas input recognizer: keep gesture baseline stable and drive camera directly from raw AppKit events.
final class CanvasViewportGestureRecognizer {
    private let minimumZoom: CGFloat
    private let maximumZoom: CGFloat
    private let dragThreshold: CGFloat = 4

    private var dragStartPoint: CGPoint?
    private var lastDragPoint: CGPoint?
    private var hasExceededTapThreshold = false

    private var magnifyAnchorPoint: CGPoint?
    private var pinchBaselineCenter: CGPoint?
    private var pinchBaselineZoom: CGFloat?
    private var pinchAccumulatedScale: CGFloat = 1

    init(minimumZoom: CGFloat, maximumZoom: CGFloat) {
        self.minimumZoom = minimumZoom
        self.maximumZoom = maximumZoom
    }

    func handleMouseDown(at point: CGPoint) {
        dragStartPoint = point
        lastDragPoint = point
        hasExceededTapThreshold = false
    }

    @discardableResult
    func handleMouseDragged(to point: CGPoint, camera: inout CanvasCamera) -> Bool {
        guard let dragStartPoint else {
            return false
        }

        let totalDelta = CGPoint(x: point.x - dragStartPoint.x, y: point.y - dragStartPoint.y)
        if hasExceededTapThreshold == false {
            let distanceSquared = (totalDelta.x * totalDelta.x) + (totalDelta.y * totalDelta.y)
            guard distanceSquared > dragThreshold * dragThreshold else {
                return false
            }
            hasExceededTapThreshold = true
        }

        let referencePoint = lastDragPoint ?? dragStartPoint
        camera.pan(byScreenDelta: CGPoint(x: point.x - referencePoint.x, y: point.y - referencePoint.y))
        lastDragPoint = point
        return true
    }

    func handleMouseUp(
        at point: CGPoint,
        modifiers: NSEvent.ModifierFlags,
        addToContextModeEnabled: Bool,
        hitTestNodeID: (CGPoint) -> String?,
        onNodeSelected: ((String) -> Void)?,
        onNodeContextRequested: ((String) -> Void)?,
        onBackgroundSelected: (() -> Void)?
    ) {
        let shouldSelect = dragStartPoint != nil && hasExceededTapThreshold == false
        dragStartPoint = nil
        lastDragPoint = nil
        hasExceededTapThreshold = false

        guard shouldSelect else {
            return
        }

        if let nodeID = hitTestNodeID(point) {
            if modifiers.contains(.command) || addToContextModeEnabled {
                onNodeContextRequested?(nodeID)
            } else {
                onNodeSelected?(nodeID)
            }
        } else {
            onBackgroundSelected?()
        }
    }

    @discardableResult
    func handleScrollWheel(_ event: NSEvent, camera: inout CanvasCamera) -> Bool {
        if event.phase == .changed || event.momentumPhase == .changed || event.hasPreciseScrollingDeltas {
            camera.pan(byScreenDelta: CGPoint(x: event.scrollingDeltaX, y: event.scrollingDeltaY))
            return true
        }

        return false
    }

    @discardableResult
    func handleMagnify(_ event: NSEvent, at point: CGPoint, camera: inout CanvasCamera) -> Bool {
        if event.phase == .began || magnifyAnchorPoint == nil {
            magnifyAnchorPoint = point
            pinchBaselineCenter = camera.center
            pinchBaselineZoom = camera.zoomScale
            pinchAccumulatedScale = 1
        }

        let anchorPoint = magnifyAnchorPoint ?? point

        guard abs(event.magnification) > 0.0005 else {
            if event.phase == .ended || event.phase == .cancelled {
                magnifyAnchorPoint = nil
                pinchBaselineCenter = nil
                pinchBaselineZoom = nil
                pinchAccumulatedScale = 1
            }
            return false
        }

        pinchAccumulatedScale *= (1 + event.magnification)
        pinchAccumulatedScale = min(max(pinchAccumulatedScale, 0.02), 50)

        if let pinchBaselineCenter, let pinchBaselineZoom {
            camera.center = pinchBaselineCenter
            camera.zoomScale = pinchBaselineZoom
        } else {
            pinchBaselineCenter = camera.center
            pinchBaselineZoom = camera.zoomScale
        }

        camera.setZoom(
            (pinchBaselineZoom ?? camera.zoomScale) * pinchAccumulatedScale,
            anchoredAt: anchorPoint,
            minimumZoom: minimumZoom,
            maximumZoom: maximumZoom
        )

        if event.phase == .ended || event.phase == .cancelled {
            magnifyAnchorPoint = nil
            pinchBaselineCenter = nil
            pinchBaselineZoom = nil
            pinchAccumulatedScale = 1
        }

        return true
    }
}
