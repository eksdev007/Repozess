import Testing
@testable import ReposesSemanticStyle

@Suite("Semantic Card Behavior")
struct SemanticCardBehaviorTests {
    @Test
    func stableTextElementsPreserveDuplicateOrderWithUniqueIDs() {
        let elements = SemanticStableText.elements(from: [
            "Tag",
            "Tag",
            "Trait",
            "Tag",
            "Trait"
        ])

        #expect(elements.map(\.value) == ["Tag", "Tag", "Trait", "Tag", "Trait"])
        #expect(elements.map(\.id) == ["Tag#0", "Tag#1", "Trait#0", "Tag#2", "Trait#1"])
    }

    @Test
    func cardMetricsScaleTypographyPaddingAndRadius() {
        let metrics = SemanticCardMetrics(emphasis: .focus, zoomScale: 1.5)

        #expect(metrics.width == SemanticCardLayoutMetrics.size(for: .focus, scale: 1.5).width)
        expectEqual(metrics.padding, 27)
        expectEqual(metrics.cornerRadius, 33)
        expectEqual(metrics.titleFontSize, 27)
        expectEqual(metrics.kindBadgeHorizontalPadding, 15)
        expectEqual(metrics.accentChipVerticalPadding, 3)
    }

    @Test
    func cardMetricsClampOversizedZoomScale() {
        let metrics = SemanticCardMetrics(emphasis: .context, zoomScale: 4)

        #expect(metrics.width == SemanticCardLayoutMetrics.size(for: .context, scale: 4).width)
        expectEqual(metrics.scale, 2.2)
        expectEqual(metrics.padding, 22)
        expectEqual(metrics.cornerRadius, 30.8)
        expectEqual(metrics.titleFontSize, 26.4)
    }
}
