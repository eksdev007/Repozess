import CoreGraphics
import Foundation
import Testing
@testable import ReposesGeometry
@testable import ReposesWorkspaceModel

@Suite("Reposes Core")
struct ReposesCoreSmokeTests {
    @Test
    func canvasViewportEmptyUsesZeroedDefaults() {
        #expect(CanvasViewport.empty.zoomScale == 1)
        #expect(CanvasViewport.empty.visibleRect == .zero)
        #expect(CanvasViewport.empty.logicalOrigin == .zero)
        #expect(CanvasViewport.empty.documentSize == .zero)
    }

    @Test
    func canvasViewportWorldConversionsUseDocumentCenterAndWorldSizedVisibleRect() {
        let viewport = CanvasViewport(
            zoomScale: 2,
            visibleRect: CGRect(x: 4_000, y: 3_000, width: 800, height: 600),
            logicalOrigin: CGPoint(x: 400, y: 150),
            documentSize: CGSize(width: 8_000, height: 6_000)
        )

        #expect(viewport.documentCenter == CGPoint(x: 4_000, y: 3_000))
        #expect(viewport.worldPoint(fromDocument: CGPoint(x: 4_200, y: 3_150)) == CGPoint(x: 200, y: 150))
        #expect(viewport.worldVisibleRect() == CGRect(x: 0, y: 0, width: 800, height: 600))
    }

    @Test
    func canvasViewportApproximateEqualityIncludesLogicalOriginAndDocumentSize() {
        let baseline = CanvasViewport(
            zoomScale: 1.2,
            visibleRect: CGRect(x: 100, y: 200, width: 400, height: 320),
            logicalOrigin: CGPoint(x: 30, y: 45),
            documentSize: CGSize(width: 2_000, height: 1_400)
        )
        let withinTolerance = CanvasViewport(
            zoomScale: 1.2004,
            visibleRect: CGRect(x: 100.0003, y: 200.0004, width: 400.0004, height: 320.0002),
            logicalOrigin: CGPoint(x: 30.0001, y: 45.0001),
            documentSize: CGSize(width: 2_000.0002, height: 1_400.0002)
        )
        let outsideTolerance = CanvasViewport(
            zoomScale: 1.2,
            visibleRect: CGRect(x: 100, y: 200, width: 400, height: 320),
            logicalOrigin: CGPoint(x: 31, y: 45),
            documentSize: CGSize(width: 2_000, height: 1_400)
        )

        #expect(baseline.isApproximatelyEqual(to: withinTolerance, tolerance: 0.001))
        #expect(baseline.isApproximatelyEqual(to: outsideTolerance, tolerance: 0.001) == false)
    }

    @Test
    func fileTreeNodeMatchingNormalizesStandardizedURLs() {
        let rootURL = URL(fileURLWithPath: "/tmp/reposes-core-fixture", isDirectory: true)
        let childURL = rootURL.appending(path: "Sources/App.swift")
        let root = FileTreeNode(
            url: rootURL,
            isDirectory: true,
            isPackage: false,
            children: [
                FileTreeNode(
                    url: rootURL.appending(path: "Sources", directoryHint: .isDirectory),
                    isDirectory: true,
                    isPackage: false,
                    children: [
                        FileTreeNode(
                            url: childURL,
                            isDirectory: false,
                            isPackage: false,
                            children: nil
                        ),
                    ]
                ),
            ]
        )

        let noisyURL = rootURL
            .appending(path: "Sources", directoryHint: .isDirectory)
            .appending(path: "..")
            .appending(path: "Sources/App.swift")

        #expect(root.node(matching: noisyURL)?.url == childURL.standardizedFileURL)
    }
}
