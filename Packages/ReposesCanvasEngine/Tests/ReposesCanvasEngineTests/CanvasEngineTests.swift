import AppKit
import CoreGraphics
import Foundation
import Testing
import ReposesSemanticGraphModel
import ReposesSemanticStyle
import ReposesScene
@testable import ReposesCanvasModel
@testable import ReposesCanvasRendering

@Suite("Canvas Engine")
struct CanvasEngineTests {
    private static let minimumZoom: CGFloat = 0.01
    private static let maximumZoom: CGFloat = 4.0

    @Test
    @MainActor
    func zoomKeepsAnchorWorldPointStable() {
        var camera = CanvasCamera(
            center: CGPoint(x: 120, y: -40),
            zoomScale: 1.0,
            viewportSize: CGSize(width: 1200, height: 800)
        )
        let anchor = CGPoint(x: 900, y: 200)
        let worldPointBefore = camera.worldPoint(fromScreen: anchor)

        camera.setZoom(
            2.5,
            anchoredAt: anchor,
            minimumZoom: Self.minimumZoom,
            maximumZoom: Self.maximumZoom
        )

        #expect(camera.worldPoint(fromScreen: anchor).x == worldPointBefore.x)
        #expect(camera.worldPoint(fromScreen: anchor).y == worldPointBefore.y)
    }

    @Test
    @MainActor
    func fitCentersRequestedWorldRect() {
        var camera = CanvasCamera(
            center: .zero,
            zoomScale: 1.0,
            viewportSize: CGSize(width: 1440, height: 900)
        )
        let target = CGRect(x: -300, y: -120, width: 600, height: 240)

        camera.fit(
            to: target,
            minimumZoom: Self.minimumZoom,
            maximumZoom: Self.maximumZoom
        )

        #expect(camera.center == CGPoint(x: target.midX, y: target.midY))
        #expect(camera.zoomScale >= Self.minimumZoom)
        #expect(camera.zoomScale <= Self.maximumZoom)
        #expect(camera.visibleWorldRect.contains(target))
    }

    @Test
    func sceneSnapshotCarriesCardAndLabelRenderInputs() throws {
        let projection = SemanticGraphProjection(
            nodes: [
                makePlacement(id: "focus", title: "WorkspaceState", position: .zero, emphasis: .focus),
                makePlacement(id: "related", title: "CanvasStageView", position: CGPoint(x: 320, y: 120), emphasis: .related)
            ],
            edges: [
                makeEdgePlacement(
                    sourceID: "focus",
                    targetID: "related",
                    source: .zero,
                    target: CGPoint(x: 320, y: 120),
                    emphasis: .focus,
                    label: "State"
                )
            ],
            focusID: "focus"
        )

        let scene = SemanticCanvasSceneBuilder().build(from: projection)
        let snapshot = CanvasSceneSnapshot(scene: scene, scale: 2, density: .full, cardScale: 1.0)

        #expect(snapshot.nodes.count == 2)
        #expect(snapshot.nodes.first?.cardConfiguration.title == "WorkspaceState")
        #expect(snapshot.edges.count == 1)
        #expect(snapshot.edges.first?.label?.text == "State")
    }

    @Test
    func sceneSnapshotUsesBalancedCardDisclosureByEmphasis() throws {
        let projection = SemanticGraphProjection(
            nodes: [
                SemanticNodePlacement(
                    node: makeNode(
                        id: "focus",
                        title: "WorkspaceState",
                        kind: .store,
                        signature: "struct WorkspaceState",
                        badges: ["Store", "Observable", "@MainActor", "Cache"],
                        properties: ["zoomScale", "viewport", "graphLegendVisible"],
                        methods: ["selectSemanticNode", "resetViewport", "closeWorkspace"]
                    ),
                    position: .zero,
                    emphasis: .focus
                ),
                SemanticNodePlacement(
                    node: makeNode(
                        id: "related",
                        title: "CanvasStageView",
                        kind: .view,
                        signature: "struct CanvasStageView: View",
                        badges: ["View", "SwiftUI", "Graph"]
                    ),
                    position: CGPoint(x: 320, y: 0),
                    emphasis: .related
                ),
                makePlacement(id: "context", title: "Support", position: CGPoint(x: 640, y: 0), emphasis: .context, kind: .module)
            ],
            edges: [],
            focusID: "focus"
        )

        let scene = SemanticCanvasSceneBuilder().build(from: projection)
        let snapshot = CanvasSceneSnapshot(scene: scene, scale: 2, density: .full, cardScale: 1)

        let nodesByID = Dictionary(uniqueKeysWithValues: snapshot.nodes.map { ($0.id, $0.cardConfiguration) })
        let focus = try #require(nodesByID["focus"])
        let related = try #require(nodesByID["related"])
        let context = try #require(nodesByID["context"])

        #expect(focus.subtitle == "Sources/WorkspaceState.swift")
        #expect(focus.badges.count == 3)
        #expect(focus.details.count <= 3)
        #expect(focus.properties.count == 2)
        #expect(focus.methods.count == 2)
        #expect(focus.evidence.isEmpty)

        #expect(related.subtitle == nil)
        #expect(related.badges.count == 2)
        #expect(related.details.isEmpty)
        #expect(related.properties.isEmpty)
        #expect(related.methods.isEmpty)
        #expect(related.accentLabel == nil)

        #expect(context.subtitle == nil)
        #expect(context.badges.isEmpty)
        #expect(context.details.isEmpty)
        #expect(context.properties.isEmpty)
        #expect(context.methods.isEmpty)
        #expect(context.accentLabel == nil)
    }

    @Test
    func sceneSnapshotCullingKeepsViewportNeighborhoodAndFocusedNode() {
        let projection = SemanticGraphProjection(
            nodes: [
                makePlacement(id: "focus", title: "Focus", position: CGPoint(x: 2_400, y: 0), emphasis: .focus),
                makePlacement(id: "near", title: "Near", position: .zero, emphasis: .related),
                makePlacement(id: "far", title: "Far", position: CGPoint(x: 4_800, y: 0), emphasis: .context)
            ],
            edges: [
                makeEdgePlacement(
                    sourceID: "near",
                    targetID: "focus",
                    source: .zero,
                    target: CGPoint(x: 2_400, y: 0),
                    emphasis: .related,
                    label: "NearFocus"
                ),
                makeEdgePlacement(
                    sourceID: "focus",
                    targetID: "far",
                    source: CGPoint(x: 2_400, y: 0),
                    target: CGPoint(x: 4_800, y: 0),
                    emphasis: .context,
                    label: "FocusFar"
                )
            ],
            focusID: "focus"
        )

        let scene = SemanticCanvasSceneBuilder().build(from: projection)
        let snapshot = CanvasSceneSnapshot(scene: scene, scale: 2, density: .full, cardScale: 1.0)
        let culled = snapshot.culled(to: CGRect(x: -500, y: -400, width: 1_000, height: 800), padding: 120)

        #expect(Set(culled.nodes.map(\.id)) == ["near", "focus", "far"])
        #expect(Set(culled.edges.map(\.id)) == ["near->focus:state", "focus->far:state"])
    }

    @Test
    func sceneSnapshotCullingRetainsCardsForVisibleEdgeEndpoints() {
        let projection = SemanticGraphProjection(
            nodes: [
                makePlacement(id: "source", title: "Source", position: CGPoint(x: -260, y: 0), emphasis: .related),
                makePlacement(id: "target", title: "Target", position: CGPoint(x: 220, y: 0), emphasis: .related)
            ],
            edges: [
                makeEdgePlacement(
                    sourceID: "source",
                    targetID: "target",
                    source: CGPoint(x: -260, y: 0),
                    target: CGPoint(x: 220, y: 0),
                    emphasis: .related
                )
            ],
            focusID: nil
        )

        let scene = SemanticCanvasSceneBuilder().build(from: projection)
        let snapshot = CanvasSceneSnapshot(scene: scene, scale: 2, density: .full, cardScale: 1.0)
        let culled = snapshot.culled(to: CGRect(x: -80, y: -180, width: 160, height: 360), padding: 0)

        #expect(Set(culled.nodes.map(\.id)) == ["source", "target"])
        #expect(Set(culled.edges.map(\.id)) == ["source->target:state"])
    }

    @Test
    func visibleLabelIDsPromoteHoveredNeighborhoodWithinCap() {
        let edges: [CanvasEdgeRenderItem] = [
            makeEdgeRenderItem(label: "A", sourceID: "focus", targetID: "alpha", emphasis: .focus, weight: 0.9),
            makeEdgeRenderItem(label: "B", sourceID: "focus", targetID: "beta", emphasis: .focus, weight: 0.86),
            makeEdgeRenderItem(label: "C", sourceID: "gamma", targetID: "delta", emphasis: .related, weight: 0.84),
            makeEdgeRenderItem(label: "D", sourceID: "hover", targetID: "theta", emphasis: .related, weight: 0.52)
        ]

        let visible = canvasVisibleLabelIDs(
            edges: edges,
            hoveredNodeID: "hover",
            focusID: "focus",
            baseCap: 2
        )

        #expect(visible.contains("hover->theta:state"))
        #expect(visible.contains("focus->alpha:state"))
        #expect(visible.count <= 4)
    }

    @Test
    func visibleLabelIDsKeepFocusedNeighborhoodVisibleWithoutHover() {
        let edges: [CanvasEdgeRenderItem] = [
            makeEdgeRenderItem(label: "A", sourceID: "selected", targetID: "alpha", emphasis: .focus, weight: 0.9),
            makeEdgeRenderItem(label: "B", sourceID: "selected", targetID: "beta", emphasis: .focus, weight: 0.86),
            makeEdgeRenderItem(label: "C", sourceID: "gamma", targetID: "delta", emphasis: .related, weight: 0.84)
        ]

        let visible = canvasVisibleLabelIDs(
            edges: edges,
            hoveredNodeID: nil,
            focusID: "selected",
            baseCap: 2
        )

        #expect(visible.contains("selected->alpha:state"))
        #expect(visible.contains("selected->beta:state"))
        #expect(visible.count <= 2)
    }

    @Test
    func fullSnapshotRenderingTurnsOnAtExtremeZoomOut() {
        #expect(
            canvasShouldRenderFullSnapshot(
                visibleRect: CGRect(x: -32_000, y: -32_000, width: 64_000, height: 64_000),
                zoomScale: 0.01
            )
        )

        #expect(
            canvasShouldRenderFullSnapshot(
                visibleRect: CGRect(x: -10_000, y: -10_000, width: 12_000, height: 8_000),
                zoomScale: 0.4
            ) == false
        )
    }

    @Test
    func postZoomTextureResolutionUsesBucketedScale() {
        #expect(canvasTextureZoomResolutionMultiplier(for: 1.0) == 1)
        #expect(canvasTextureZoomResolutionMultiplier(for: 1.4) == 1.5)
        #expect(canvasTextureZoomResolutionMultiplier(for: 2.2) == 2)
        #expect(canvasTextureZoomResolutionMultiplier(for: 3.4) == 3)
        #expect(
            canvasTextureZoomResolutionMultiplier(
                for: 7.5,
                maximumMultiplier: 4
            ) == 4
        )
    }

    @Test
    @MainActor
    func snapshotCacheKeepsDistinctTexturesForDifferentRenderScales() throws {
        let projection = SemanticGraphProjection(
            nodes: [
                makePlacement(id: "focus", title: "WorkspaceState", position: .zero, emphasis: .focus)
            ],
            edges: [],
            focusID: "focus"
        )
        let scene = SemanticCanvasSceneBuilder().build(from: projection)
        let snapshot = CanvasSceneSnapshot(scene: scene, scale: 2, density: .full, cardScale: 1.0)
        let node = try #require(snapshot.nodes.first)
        let cache = CanvasSnapshotCache()
        let appearance = try #require(NSAppearance(named: .darkAqua))

        let baseTexture = try #require(cache.texture(for: node, scale: 2, appearance: appearance))
        let zoomedTexture = try #require(cache.texture(for: node, scale: 4, appearance: appearance))

        #expect(baseTexture.logicalSize == zoomedTexture.logicalSize)
        #expect(baseTexture.cgImage.width < zoomedTexture.cgImage.width)
        #expect(baseTexture.cgImage.height < zoomedTexture.cgImage.height)
    }

    @Test
    @MainActor
    func snapshotCacheEvictsLeastRecentlyUsedTextures() {
        let cache = CanvasSnapshotCache()
        let appearance = NSAppearance(named: .darkAqua)!

        for index in 0..<420 {
            let configuration = SemanticCardConfiguration(
                title: "Node \(index)",
                kind: .view,
                emphasis: .related
            )
            let texture = cache.texture(
                forCardID: "node-\(index)",
                worldSize: CGSize(width: 240, height: 120),
                configuration: configuration,
                scale: 2,
                appearance: appearance
            )
            #expect(texture != nil)
        }

        #expect(cache.textureCount == 384)
    }

    @Test
    @MainActor
    func revealedCenterOnlyChangesWhenNodeLeavesSafeFrame() {
        let camera = CanvasCamera(
            center: .zero,
            zoomScale: 1.0,
            viewportSize: CGSize(width: 1_200, height: 800)
        )

        #expect(camera.revealedCenter(for: CGRect(x: -80, y: -40, width: 120, height: 80)) == nil)

        let revealedCenter = camera.revealedCenter(for: CGRect(x: 640, y: 0, width: 180, height: 120))
        #expect(revealedCenter != nil)
        #expect(revealedCenter?.x ?? 0 > 0)
    }

    private func makePlacement(
        id: String,
        title: String,
        position: CGPoint,
        emphasis: GraphEmphasis,
        kind: SemanticNodeKind = .view
    ) -> SemanticNodePlacement {
        SemanticNodePlacement(
            node: makeNode(id: id, title: title, kind: kind),
            position: position,
            emphasis: emphasis
        )
    }

    private func makeEdgePlacement(
        sourceID: String,
        targetID: String,
        source: CGPoint,
        target: CGPoint,
        emphasis: GraphEmphasis,
        label: String? = nil,
        weight: Double = 0.9,
        kind: SemanticEdgeKind = .state
    ) -> SemanticEdgePlacement {
        SemanticEdgePlacement(
            edge: SemanticEdge(
                sourceID: sourceID,
                targetID: targetID,
                kind: kind,
                label: label,
                weight: weight
            ),
            source: source,
            target: target,
            emphasis: emphasis
        )
    }

    private func makeNode(
        id: String,
        title: String,
        kind: SemanticNodeKind,
        signature: String? = nil,
        badges: [String] = [],
        properties: [String] = [],
        methods: [String] = [],
        root: URL = URL(fileURLWithPath: "/tmp/reposes-canvas-tests", isDirectory: true)
    ) -> SemanticNode {
        let fileURL = root.appending(path: "\(title).swift")
        return SemanticNode(
            id: id,
            title: title,
            kind: kind,
            relativePath: "Sources/\(title).swift",
            fileURL: fileURL,
            location: nil,
            signature: signature,
            badges: badges,
            declarations: [],
            declarationSectionTitle: nil,
            properties: properties,
            methods: methods,
            evidence: []
        )
    }

    private func makeEdgeRenderItem(
        label: String,
        sourceID: String,
        targetID: String,
        emphasis: GraphEmphasis,
        weight: Double
    ) -> CanvasEdgeRenderItem {
        CanvasEdgeRenderItem(
            edge: SemanticCanvasScene.EdgeItem(
                placement: SemanticEdgePlacement(
                    edge: SemanticEdge(
                        sourceID: sourceID,
                        targetID: targetID,
                        kind: .state,
                        label: label,
                        weight: weight
                    ),
                    source: .zero,
                    target: CGPoint(x: 240, y: 0),
                    emphasis: emphasis
                ),
                sourceRect: CGRect(x: -40, y: -20, width: 80, height: 40),
                targetRect: CGRect(x: 200, y: -20, width: 80, height: 40),
                start: .zero,
                end: CGPoint(x: 240, y: 0),
                control: CGPoint(x: 120, y: -40),
                labelWorldPoint: CGPoint(x: 120, y: -20)
            ),
            scale: 2,
            density: .full
        )
    }
}
