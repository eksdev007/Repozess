import CoreGraphics
import Foundation
import QuartzCore
import ReposesGeometry

package struct FloorCameraResetState {
    package let zoomScale: CGFloat
    package let viewport: CanvasViewport
    package let cameraFitZoomOverride: CGFloat?
}

package struct FloorCameraRestoreState {
    package let zoomScale: CGFloat
    package let viewport: CanvasViewport
    package let selectedNodeID: String?
    package let expandedNodeIDs: Set<String>
}

package struct FloorCameraStore {
    package init() {}

    package func makeResetState(initialZoom: CGFloat) -> FloorCameraResetState {
        FloorCameraResetState(
            zoomScale: initialZoom,
            viewport: CanvasViewport.empty.withZoom(initialZoom),
            cameraFitZoomOverride: initialZoom
        )
    }

    package func centeredViewport(
        from viewport: CanvasViewport,
        on worldPoint: CGPoint
    ) -> CanvasViewport {
        let currentVisible = viewport.visibleRect
        let visibleSize = currentVisible.size
        let documentSize = viewport.documentSize
        let documentCenter = CGPoint(x: documentSize.width / 2, y: documentSize.height / 2)
        let nextVisibleRect = CGRect(
            x: documentCenter.x + worldPoint.x - (visibleSize.width / 2),
            y: documentCenter.y + worldPoint.y - (visibleSize.height / 2),
            width: visibleSize.width,
            height: visibleSize.height
        )
        return CanvasViewport(
            zoomScale: viewport.zoomScale,
            visibleRect: nextVisibleRect,
            logicalOrigin: worldPoint,
            documentSize: documentSize
        )
    }

    package func captureSnapshot(
        zoomScale: CGFloat,
        viewport: CanvasViewport,
        selectedNodeID: String?,
        expandedNodeIDs: Set<String>
    ) -> FloorSnapshot {
        FloorSnapshot(
            zoomScale: zoomScale,
            viewport: viewport,
            selectedNodeID: selectedNodeID,
            expandedNodeIDs: Array(expandedNodeIDs)
        )
    }

    package func shouldCaptureSnapshot(
        lastCaptureAt: CFTimeInterval,
        interval: CFTimeInterval,
        force: Bool
    ) -> (shouldCapture: Bool, timestamp: CFTimeInterval) {
        let now = CACurrentMediaTime()
        let shouldCapture = force || (now - lastCaptureAt) >= interval
        return (shouldCapture, now)
    }

    package func restoreState(
        from snapshot: FloorSnapshot,
        keepingValidNodeIDs validNodeIDs: Set<String>
    ) -> FloorCameraRestoreState {
        FloorCameraRestoreState(
            zoomScale: snapshot.zoomScale,
            viewport: snapshot.viewport,
            selectedNodeID: snapshot.selectedNodeID.flatMap { validNodeIDs.contains($0) ? $0 : nil },
            expandedNodeIDs: Set(snapshot.expandedNodeIDs.filter { validNodeIDs.contains($0) })
        )
    }
}
