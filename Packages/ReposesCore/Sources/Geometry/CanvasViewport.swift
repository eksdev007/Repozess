import CoreGraphics

public struct CanvasViewport: Equatable, Sendable {
    public var zoomScale: CGFloat
    public var visibleRect: CGRect
    public var logicalOrigin: CGPoint
    public var documentSize: CGSize

    public static let empty = CanvasViewport(
        zoomScale: 1.0,
        visibleRect: .zero,
        logicalOrigin: .zero,
        documentSize: .zero
    )

    public init(zoomScale: CGFloat, visibleRect: CGRect, logicalOrigin: CGPoint, documentSize: CGSize) {
        self.zoomScale = zoomScale
        self.visibleRect = visibleRect
        self.logicalOrigin = logicalOrigin
        self.documentSize = documentSize
    }

    public var documentCenter: CGPoint {
        CGPoint(x: documentSize.width / 2, y: documentSize.height / 2)
    }

    public var hasValidVisibleRect: Bool {
        visibleRect.width > 0
            && visibleRect.height > 0
            && documentSize.width > 0
            && documentSize.height > 0
    }

    public func worldPoint(fromDocument point: CGPoint) -> CGPoint {
        CGPoint(
            x: point.x - documentCenter.x,
            y: point.y - documentCenter.y
        )
    }

    public func worldVisibleRect() -> CGRect? {
        guard hasValidVisibleRect else {
            return nil
        }

        return CGRect(
            origin: worldPoint(fromDocument: visibleRect.origin),
            size: visibleRect.size
        )
    }

    public func withZoom(_ zoomScale: CGFloat) -> CanvasViewport {
        CanvasViewport(
            zoomScale: zoomScale,
            visibleRect: visibleRect,
            logicalOrigin: logicalOrigin,
            documentSize: documentSize
        )
    }

    public func isApproximatelyEqual(to other: CanvasViewport, tolerance: CGFloat = 0.001) -> Bool {
        zoomScale.isApproximatelyEqual(to: other.zoomScale, tolerance: tolerance)
            && visibleRect.isApproximatelyEqual(to: other.visibleRect, tolerance: tolerance)
            && logicalOrigin.isApproximatelyEqual(to: other.logicalOrigin, tolerance: tolerance)
            && documentSize.isApproximatelyEqual(to: other.documentSize, tolerance: tolerance)
    }
}

private extension CGFloat {
    func isApproximatelyEqual(to other: CGFloat, tolerance: CGFloat) -> Bool {
        abs(self - other) <= Swift.max(tolerance, 0)
    }
}

private extension CGPoint {
    func isApproximatelyEqual(to other: CGPoint, tolerance: CGFloat) -> Bool {
        x.isApproximatelyEqual(to: other.x, tolerance: tolerance)
            && y.isApproximatelyEqual(to: other.y, tolerance: tolerance)
    }
}

private extension CGSize {
    func isApproximatelyEqual(to other: CGSize, tolerance: CGFloat) -> Bool {
        width.isApproximatelyEqual(to: other.width, tolerance: tolerance)
            && height.isApproximatelyEqual(to: other.height, tolerance: tolerance)
    }
}

private extension CGRect {
    func isApproximatelyEqual(to other: CGRect, tolerance: CGFloat) -> Bool {
        origin.isApproximatelyEqual(to: other.origin, tolerance: tolerance)
            && size.isApproximatelyEqual(to: other.size, tolerance: tolerance)
    }
}
