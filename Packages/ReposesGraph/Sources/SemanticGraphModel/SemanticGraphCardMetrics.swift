import CoreGraphics

public enum SemanticGraphCardMetrics {
    private static let focusBase = CGSize(width: 392, height: 272)
    private static let relatedBase = CGSize(width: 284, height: 160)
    private static let contextBase = CGSize(width: 192, height: 82)

    public static func size(for emphasis: GraphEmphasis, cardScale: CGFloat = 1.0) -> CGSize {
        let clampedScale = min(max(cardScale, 0.7), 2.2)
        let baseSize: CGSize

        switch emphasis {
        case .focus:
            baseSize = focusBase
        case .related:
            baseSize = relatedBase
        case .context:
            baseSize = contextBase
        }

        return CGSize(width: baseSize.width * clampedScale, height: baseSize.height * clampedScale)
    }

    public static func size(for node: SemanticNode, emphasis: GraphEmphasis, cardScale: CGFloat = 1.0) -> CGSize {
        let base = size(for: emphasis, cardScale: cardScale)
        guard emphasis == .focus else {
            return base
        }

        let visiblePropertyCount = min(node.properties.count, 2)
        let visibleMethodCount = min(node.methods.count, 2)
        let contentCount = max(0, visiblePropertyCount + visibleMethodCount)
        let extraRows = max(0, contentCount - 2)

        let titleLength = node.title.count
        let subtitleLength = node.relativePath.count
        let declarationLength = node.declarations.prefix(2).map(\.count).max() ?? 0
        let propertyLength = node.properties.prefix(2).map(\.count).max() ?? 0
        let methodLength = node.methods.prefix(2).map(\.count).max() ?? 0
        let longestLine = max(declarationLength, propertyLength, methodLength)

        let widthBoost = CGFloat(max(0, titleLength - 22)) * 2.1
        let contentWidthBoost = CGFloat(max(0, longestLine - 34)) * 1.45
        let subtitleWidthBoost = CGFloat(max(0, subtitleLength - 28)) * 0.7
        let resolvedWidth = min(
            max(base.width + widthBoost + contentWidthBoost + subtitleWidthBoost, base.width),
            540 * cardScale
        )

        let titleRowEstimate = max(0, titleLength - 26) / 16
        let subtitleRowEstimate = max(0, subtitleLength - 42) / 28
        let lineComplexity = max(0, longestLine - 44) / 20
        let extraHeight = CGFloat(extraRows) * max(10, 16 * cardScale) +
            CGFloat(titleRowEstimate + subtitleRowEstimate + lineComplexity) * max(10, 12 * cardScale)

        return CGSize(width: resolvedWidth, height: min(base.height + extraHeight, 980))
    }

    public static func worldRect(
        centeredAt center: CGPoint,
        node: SemanticNode,
        emphasis: GraphEmphasis,
        cardScale: CGFloat = 1.0
    ) -> CGRect {
        let size = size(for: node, emphasis: emphasis, cardScale: cardScale)
        return CGRect(
            x: center.x - (size.width / 2),
            y: center.y - (size.height / 2),
            width: size.width,
            height: size.height
        )
    }
}
