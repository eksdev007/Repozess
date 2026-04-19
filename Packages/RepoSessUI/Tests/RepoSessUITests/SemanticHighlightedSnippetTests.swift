import Testing
@testable import ReposesSemanticStyle

@Suite("Semantic Highlighted Snippet")
struct SemanticHighlightedSnippetTests {
    @Test
    func focusSnippetMetricsScaleAndExpandLineLimit() {
        let metrics = SemanticHighlightedSnippetMetrics(emphasis: .focus, zoomScale: 1.4)

        expectEqual(metrics.groupSpacing, 11.2)
        expectEqual(metrics.groupTitleFontSize, 16.8)
        expectEqual(metrics.codeFontSize, 15.4)
        expectEqual(metrics.horizontalPadding, 14)
        expectEqual(metrics.verticalPadding, 9.8)
        expectEqual(metrics.cornerRadius, 14)
        #expect(metrics.resolvedLineLimit(lineLimit: 2) == 3)
        #expect(metrics.resolvedLineLimit(lineLimit: 5) == 5)
    }

    @Test
    func nonFocusSnippetMetricsKeepRequestedLineLimitAndClampZoom() {
        let metrics = SemanticHighlightedSnippetMetrics(emphasis: .context, zoomScale: 0.4)

        expectEqual(metrics.groupSpacing, 4.2)
        expectEqual(metrics.groupTitleFontSize, 7)
        expectEqual(metrics.codeFontSize, 6.3)
        expectEqual(metrics.horizontalPadding, 5.6)
        expectEqual(metrics.verticalPadding, 3.5)
        expectEqual(metrics.cornerRadius, 5.6)
        #expect(metrics.resolvedLineLimit(lineLimit: 2) == 2)
    }
}
