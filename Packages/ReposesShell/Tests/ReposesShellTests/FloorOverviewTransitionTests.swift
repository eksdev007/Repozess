import AppKit
import CoreGraphics
import Foundation
import Testing
import ReposesWorkspaceFeature
@testable import ReposesWorkspaceUI

@Suite("Floor Overview Transition")
struct FloorOverviewTransitionTests {
    @Test
    func heroAndActiveFloorsRemainVisible() {
        let floors = makeFloors(count: 8)
        let items = FloorOverviewDisplayItemBuilder.makeDisplayItems(
            floors: floors,
            activeFloorID: floors[7].id,
            anchorFloorID: floors[0].id,
            availableSize: CGSize(width: 1_440, height: 900),
            transition: FloorTransitionVisualState(phase: .open, progress: 1)
        )

        let visibleIDs = Set(items.map(\.floorID))
        #expect(visibleIDs.contains(floors[0].id))
        #expect(visibleIDs.contains(floors[7].id))
    }

    @Test
    func distantFloorsAreCulledOutsideVisibleDepthWindow() {
        let floors = makeFloors(count: 9)
        let items = FloorOverviewDisplayItemBuilder.makeDisplayItems(
            floors: floors,
            activeFloorID: floors[2].id,
            anchorFloorID: floors[2].id,
            availableSize: CGSize(width: 1_440, height: 900),
            transition: FloorTransitionVisualState(phase: .open, progress: 1)
        )

        let visibleIDs = Set(items.map(\.floorID))
        #expect(visibleIDs == Set([floors[0].id, floors[1].id, floors[2].id, floors[3].id, floors[4].id, floors[5].id]))
        #expect(visibleIDs.contains(floors[6].id) == false)
        #expect(visibleIDs.contains(floors[7].id) == false)
        #expect(visibleIDs.contains(floors[8].id) == false)
    }

    @Test
    func zOrderStaysDeterministic() throws {
        let floors = makeFloors(count: 6)
        let first = FloorOverviewDisplayItemBuilder.makeDisplayItems(
            floors: floors,
            activeFloorID: floors[4].id,
            anchorFloorID: floors[1].id,
            availableSize: CGSize(width: 1_280, height: 820),
            transition: FloorTransitionVisualState(phase: .open, progress: 1)
        )
        let second = FloorOverviewDisplayItemBuilder.makeDisplayItems(
            floors: floors,
            activeFloorID: floors[4].id,
            anchorFloorID: floors[1].id,
            availableSize: CGSize(width: 1_280, height: 820),
            transition: FloorTransitionVisualState(phase: .open, progress: 1)
        )

        #expect(first == second)

        let hero = try #require(first.first(where: { $0.isHero }))
        let active = try #require(first.first(where: { $0.isActive }))
        let highestNonHero = try #require(first.filter { $0.isHero == false }.map(\.zIndex).max())

        #expect(hero.zIndex > highestNonHero)
        #expect(active.zIndex >= highestNonHero)
    }

    @Test
    func openingGeometryProgressesMonotonically() throws {
        let floors = makeFloors(count: 4)
        let early = try #require(heroItem(
            floors: floors,
            phase: .opening,
            progress: 0.2
        ))
        let late = try #require(heroItem(
            floors: floors,
            phase: .opening,
            progress: 0.8
        ))

        #expect(early.size.width > late.size.width)
        #expect(early.size.height > late.size.height)
        #expect(early.projectionAngle < late.projectionAngle)
        #expect(early.opacity == late.opacity)
    }

    @Test
    func closingGeometryProgressesMonotonically() throws {
        let floors = makeFloors(count: 4)
        let early = try #require(heroItem(
            floors: floors,
            phase: .closing,
            progress: 0.8
        ))
        let late = try #require(heroItem(
            floors: floors,
            phase: .closing,
            progress: 0.2
        ))

        #expect(early.size.width < late.size.width)
        #expect(early.size.height < late.size.height)
        #expect(early.projectionAngle > late.projectionAngle)
        #expect(early.opacity == late.opacity)
    }

    @Test
    func openingHidesLiveCanvasImmediately() {
        let transition = FloorTransitionVisualState(phase: .opening, progress: 0.001)

        #expect(transition.canvasOpacity == 0)
        #expect(transition.stackOpacity == 1)
    }

    @Test
    func openingFinishesCanvasFadeBeforeMidTransition() {
        let transition = FloorTransitionVisualState(phase: .opening, progress: 0.2)

        #expect(transition.canvasOpacity == 0)
    }

    @Test
    func closingKeepsCanvasHiddenUntilSurfaceNearlyFlat() {
        let transition = FloorTransitionVisualState(phase: .closing, progress: 0.85)

        #expect(transition.canvasOpacity == 0)
    }

    @Test
    func closingKeepsCanvasHiddenUntilTransitionEnds() {
        let transition = FloorTransitionVisualState(phase: .closing, progress: 0.05)

        #expect(transition.canvasOpacity == 0)
    }

    @Test
    func closingDropsBackdropDimmingImmediately() {
        let transition = FloorTransitionVisualState(phase: .closing, progress: 0.95)

        #expect(transition.overlayOpacity == 1)
        #expect(transition.backdropOpacity == 0)
        #expect(transition.showsBackdropEffects == false)
        #expect(transition.surfaceChromeProgress == 0)
        #expect(transition.detailRevealProgress == 1)
    }

    @Test
    func transitionEndpointsUseFullWindowHeroGeometry() throws {
        let floors = makeFloors(count: 3)
        let availableSize = CGSize(width: 1_400, height: 880)

        let openingStart = try #require(
            FloorOverviewDisplayItemBuilder.makeDisplayItems(
                floors: floors,
                activeFloorID: floors[1].id,
                anchorFloorID: floors[1].id,
                availableSize: availableSize,
                transition: FloorTransitionVisualState(phase: .opening, progress: 0)
            ).first(where: { $0.isHero })
        )
        let closingEnd = try #require(
            FloorOverviewDisplayItemBuilder.makeDisplayItems(
                floors: floors,
                activeFloorID: floors[1].id,
                anchorFloorID: floors[1].id,
                availableSize: availableSize,
                transition: FloorTransitionVisualState(phase: .closing, progress: 0)
            ).first(where: { $0.isHero })
        )

        #expect(openingStart.size == availableSize)
        #expect(closingEnd.size == availableSize)
        #expect(openingStart.offsetY == 0)
        #expect(closingEnd.offsetY == 0)
    }

    @Test
    func closingSettlesToFlatHeroBeforeTransitionCompletes() throws {
        let floors = makeFloors(count: 3)
        let availableSize = CGSize(width: 1_400, height: 880)
        let settled = try #require(
            FloorOverviewDisplayItemBuilder.makeDisplayItems(
                floors: floors,
                activeFloorID: floors[1].id,
                anchorFloorID: floors[1].id,
                availableSize: availableSize,
                transition: FloorTransitionVisualState(phase: .closing, progress: 0.12)
            ).first(where: { $0.isHero })
        )

        #expect(settled.size == availableSize)
        #expect(settled.projectionAngle == 0)
        #expect(settled.offsetY == 0)
    }

    @Test
    func heroMotionStartsBeforeDetailOverlayFullyAppears() {
        let transition = FloorTransitionVisualState(phase: .opening, progress: 0.5)

        #expect(transition.heroProgress > 0)
        #expect(transition.detailRevealProgress < transition.heroProgress)
        #expect(transition.surfaceChromeProgress < transition.heroProgress)
    }

    @Test
    func distantFloorsPreferFallbackTexturesOverPreviewImages() throws {
        let floors = makeFloors(count: 8)
        let items = FloorOverviewDisplayItemBuilder.makeDisplayItems(
            floors: floors,
            activeFloorID: floors[3].id,
            anchorFloorID: floors[3].id,
            availableSize: CGSize(width: 1_440, height: 900),
            transition: FloorTransitionVisualState(phase: .open, progress: 1)
        )

        let distant = try #require(items.first(where: { $0.relativeDepth == 3 }))
        let near = try #require(items.first(where: { $0.relativeDepth == 1 }))

        #expect(distant.showsPreviewImage == false)
        #expect(near.showsPreviewImage)
    }

    @Test
    func openingLayerMotionStaysMonotonicAcrossDepths() throws {
        let floors = makeFloors(count: 7)
        let availableSize = CGSize(width: 1_440, height: 900)
        let samples = try stride(from: 0.0, through: 1.0, by: 0.1).map { progress in
            try layerPosition(
                floors: floors,
                relativeDepth: -1,
                phase: .opening,
                progress: CGFloat(progress),
                availableSize: availableSize
            )
        }
        let distantSamples = try stride(from: 0.0, through: 1.0, by: 0.1).map { progress in
            try layerPosition(
                floors: floors,
                relativeDepth: 2,
                phase: .opening,
                progress: CGFloat(progress),
                availableSize: availableSize
            )
        }

        assertMonotonic(samples)
        assertMonotonic(distantSamples)
    }

    @Test
    func closingLayerMotionStaysMonotonicAcrossDepths() throws {
        let floors = makeFloors(count: 7)
        let availableSize = CGSize(width: 1_440, height: 900)
        let samples = try stride(from: 1.0, through: 0.0, by: -0.1).map { progress in
            try layerPosition(
                floors: floors,
                relativeDepth: -1,
                phase: .closing,
                progress: CGFloat(progress),
                availableSize: availableSize
            )
        }
        let distantSamples = try stride(from: 1.0, through: 0.0, by: -0.1).map { progress in
            try layerPosition(
                floors: floors,
                relativeDepth: 2,
                phase: .closing,
                progress: CGFloat(progress),
                availableSize: availableSize
            )
        }

        assertMonotonic(samples)
        assertMonotonic(distantSamples)
    }

    @Test
    func openingSnapshotPrefersLiveCanvasOverCachedImages() {
        let live = NSImage(size: CGSize(width: 10, height: 10))
        let floor = NSImage(size: CGSize(width: 10, height: 10))
        let canvas = NSImage(size: CGSize(width: 10, height: 10))

        #expect(
            floorOverviewOpeningSnapshot(
                liveSnapshot: live,
                floorSnapshot: floor,
                canvasSnapshot: canvas
            ) === live
        )
        #expect(
            floorOverviewOpeningSnapshot(
                liveSnapshot: nil,
                floorSnapshot: floor,
                canvasSnapshot: canvas
            ) === floor
        )
        #expect(
            floorOverviewOpeningSnapshot(
                liveSnapshot: nil,
                floorSnapshot: nil,
                canvasSnapshot: canvas
            ) === canvas
        )
        #expect(
            floorOverviewOpeningSnapshot(
                liveSnapshot: nil,
                floorSnapshot: nil,
                canvasSnapshot: nil
            ) == nil
        )
    }

    @Test
    func transitionStateClampsProgressAndExposesStableIdleAndOpenStates() {
        let idle = FloorTransitionVisualState(phase: .idle, progress: -1)
        let open = FloorTransitionVisualState(phase: .open, progress: 2)

        #expect(idle.progress == 0)
        #expect(idle.overlayProgress == 0)
        #expect(idle.overlayOpacity == 0)
        #expect(idle.stackOpacity == 0)
        #expect(idle.canvasOpacity == 1)
        #expect(idle.isOverlayVisible == false)

        #expect(open.progress == 1)
        #expect(open.overlayProgress == 1)
        #expect(open.overlayOpacity == 1)
        #expect(open.stackOpacity == 1)
        #expect(open.canvasOpacity == 0)
        #expect(open.isOverlayVisible)
    }

    @Test
    func stackTranslationsTrackHeroAndLayerRevealProgressIndependently() {
        let availableSize = CGSize(width: 1_440, height: 900)
        let opening = FloorTransitionVisualState(phase: .opening, progress: 0.5)
        let closing = FloorTransitionVisualState(phase: .closing, progress: 0.9)

        let openingTranslations = FloorOverviewStackTranslations(
            availableSize: availableSize,
            transition: opening
        )
        let closingTranslations = FloorOverviewStackTranslations(
            availableSize: availableSize,
            transition: closing
        )

        #expect(openingTranslations.heroLift < openingTranslations.layerLift)
        #expect(openingTranslations.heroLift < 0)
        #expect(openingTranslations.layerLift < 0)
        #expect(closingTranslations.heroLift < closingTranslations.layerLift)
        #expect(closingTranslations.heroLift < 0)
        #expect(closingTranslations.layerLift < 0)
    }

    @Test
    func planeAndOpeningMetricsUseExpectedWindowScalingRules() {
        let capped = FloorOverviewPlaneMetrics(for: CGSize(width: 2_000, height: 1_400))
        let compact = FloorOverviewPlaneMetrics(for: CGSize(width: 900, height: 600))
        let opening = FloorOverviewOpeningMetrics(for: CGSize(width: 900, height: 600))

        #expect(capped.size == CGSize(width: 1_100, height: 680))
        #expect(capped.depthStep == 144)
        #expect(compact.size == CGSize(width: 702, height: 372))
        #expect(compact.depthStep == 132)
        #expect(opening.size == CGSize(width: 900, height: 600))
        #expect(opening.baseYOffset == 0)
    }

    private func heroItem(
        floors: [FloorRecord],
        phase: FloorTransitionPhase,
        progress: CGFloat
    ) -> FloorOverviewDisplayItem? {
        FloorOverviewDisplayItemBuilder.makeDisplayItems(
            floors: floors,
            activeFloorID: floors[1].id,
            anchorFloorID: floors[1].id,
            availableSize: CGSize(width: 1_400, height: 880),
            transition: FloorTransitionVisualState(phase: phase, progress: progress)
        )
        .first(where: { $0.isHero })
    }

    private func layerPosition(
        floors: [FloorRecord],
        relativeDepth: Int,
        phase: FloorTransitionPhase,
        progress: CGFloat,
        availableSize: CGSize
    ) throws -> CGFloat {
        let transition = FloorTransitionVisualState(phase: phase, progress: progress)
        let item = try #require(
            FloorOverviewDisplayItemBuilder.makeDisplayItems(
                floors: floors,
                activeFloorID: floors[3].id,
                anchorFloorID: floors[3].id,
                availableSize: availableSize,
                transition: transition
            ).first(where: {
                $0.isHero == false && $0.relativeDepth == relativeDepth
            })
        )
        let translations = FloorOverviewStackTranslations(
            availableSize: availableSize,
            transition: transition
        )

        return item.offsetY + translations.layerLift
    }

    private func assertMonotonic(
        _ values: [CGFloat],
        tolerance: CGFloat = 0.000_1
    ) {
        let deltas = zip(values, values.dropFirst()).map { current, next in
            next - current
        }
        let nonZeroDeltas = deltas.filter { abs($0) > tolerance }
        guard let first = nonZeroDeltas.first else {
            Issue.record("Expected motion samples to vary")
            return
        }
        let expectedSign = first.sign == .minus ? -1 : 1

        for delta in nonZeroDeltas {
            let sign = delta.sign == .minus ? -1 : 1
            #expect(sign == expectedSign)
        }
    }

    private func makeFloors(count: Int) -> [FloorRecord] {
        (0..<count).map { index in
            FloorRecord(
                id: "floor-\(index)",
                name: "Floor \(index)",
                order: index
            )
        }
    }
}
