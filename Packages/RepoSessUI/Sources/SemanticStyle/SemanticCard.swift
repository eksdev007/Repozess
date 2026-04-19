import SwiftUI
import ReposesSemanticGraphModel

public struct SemanticCard: View {
    public let configuration: SemanticCardConfiguration

    public init(configuration: SemanticCardConfiguration) {
        self.configuration = configuration
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: metrics.stackSpacing) {
            header

            if hasVisibleContent {
                Divider()
                    .overlay(Color.primary.opacity(0.05))

                VStack(alignment: .leading, spacing: metrics.stackSpacing) {
                    badgeSection
                    detailSection
                    declarationSection
                    propertySection
                    methodSection
                    evidenceSection
                }
            }
        }
        .padding(metrics.padding)
        .frame(width: metrics.width, alignment: .topLeading)
        .background(cardSurface)
        .overlay {
            RoundedRectangle(cornerRadius: metrics.cornerRadius, style: .continuous)
                .strokeBorder(
                    SemanticStyleTokens.borderColor(for: configuration.kind, emphasis: configuration.emphasis),
                    lineWidth: SemanticStyleTokens.borderWidth
                )
        }
        .shadow(
            color: .black.opacity(SemanticStyleTokens.shadow(for: configuration.emphasis).colorOpacity),
            radius: SemanticStyleTokens.shadow(for: configuration.emphasis).radius,
            y: SemanticStyleTokens.shadow(for: configuration.emphasis).y
        )
    }

    private var badgeTokens: [String] {
        configuration.badges
    }

    private var propertyTokens: [String] {
        switch configuration.emphasis {
        case .focus:
            return configuration.properties
        case .related:
            return configuration.properties
        case .context:
            return []
        }
    }

    private var declarationTokens: [String] {
        switch configuration.emphasis {
        case .focus:
            return configuration.declarations
        case .related, .context:
            return []
        }
    }

    private var methodTokens: [String] {
        switch configuration.emphasis {
        case .focus, .related:
            return configuration.methods
        case .context:
            return []
        }
    }

    private var detailTokens: [String] {
        switch configuration.emphasis {
        case .focus, .related:
            return configuration.details
        case .context:
            return []
        }
    }

    private var hasVisibleContent: Bool {
        badgeTokens.isEmpty == false ||
            detailTokens.isEmpty == false ||
            declarationTokens.isEmpty == false ||
            propertyTokens.isEmpty == false ||
            methodTokens.isEmpty == false ||
            configuration.evidence.isEmpty == false
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: metrics.headerSpacing) {
            HStack(alignment: .top, spacing: metrics.headerRowSpacing) {
                Text(configuration.title)
                    .font(titleFont)
                    .foregroundStyle(SemanticStyleTokens.textColor(for: configuration.emphasis))
                    .lineLimit(configuration.emphasis == .context ? 1 : (configuration.emphasis == .focus ? 3 : 2))
                    .minimumScaleFactor(configuration.emphasis == .focus ? 0.92 : 0.9)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: metrics.headerRowSpacing)

                kindBadge
            }

            if showsMetadataRow {
                HStack(alignment: .center, spacing: metrics.metadataSpacing) {
                    if let subtitle = configuration.subtitle, subtitle.isEmpty == false {
                        Text(subtitle)
                            .font(.system(size: metrics.subtitleFontSize, weight: .medium, design: .monospaced))
                            .foregroundStyle(Color.white.opacity(configuration.emphasis == .focus ? 0.62 : 0.54))
                            .lineLimit(2)
                            .truncationMode(.middle)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if showsAccentChip,
                       let accentLabel = configuration.accentLabel,
                       let accentKind = configuration.accentKind {
                        accentChip(text: accentLabel, kind: accentKind)
                    }
                }
            }
        }
    }

    private var titleFont: Font {
        .system(size: metrics.titleFontSize, weight: .semibold)
    }

    private var showsMetadataRow: Bool {
        configuration.emphasis == .focus ||
            (configuration.subtitle?.isEmpty == false) ||
            showsAccentChip
    }

    private var showsAccentChip: Bool {
        configuration.emphasis != .context &&
            configuration.accentLabel?.isEmpty == false &&
            configuration.accentKind != nil
    }

    private var kindBadge: some View {
        Text(configuration.kind.title)
            .font(.system(size: metrics.kindBadgeFontSize, weight: .semibold))
            .padding(.horizontal, metrics.kindBadgeHorizontalPadding)
            .padding(.vertical, metrics.kindBadgeVerticalPadding)
            .foregroundStyle(SemanticStyleTokens.tint(for: configuration.kind).opacity(0.92))
            .background(
                RoundedRectangle(cornerRadius: metrics.kindBadgeCornerRadius, style: .continuous)
                    .fill(SemanticStyleTokens.tint(for: configuration.kind).opacity(configuration.emphasis == .context ? 0.11 : 0.17))
            )
            .overlay(
                RoundedRectangle(cornerRadius: metrics.kindBadgeCornerRadius, style: .continuous)
                    .stroke(SemanticStyleTokens.tint(for: configuration.kind).opacity(configuration.emphasis == .context ? 0.24 : 0.4), lineWidth: 0.9)
            )
    }

    private func accentChip(text: String, kind: SemanticVisualKind) -> some View {
        Text(text)
            .font(.system(size: metrics.accentChipFontSize, weight: .bold, design: .rounded))
            .textCase(.uppercase)
            .padding(.horizontal, metrics.accentChipHorizontalPadding)
            .padding(.vertical, metrics.accentChipVerticalPadding)
            .foregroundStyle(SemanticStyleTokens.tint(for: kind).opacity(0.96))
            .background(
                Capsule(style: .continuous)
                    .fill(SemanticStyleTokens.tint(for: kind).opacity(0.16))
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(SemanticStyleTokens.tint(for: kind).opacity(0.4), lineWidth: 0.9)
            )
    }

    @ViewBuilder
    private var cardSurface: some View {
        let shape = RoundedRectangle(cornerRadius: metrics.cornerRadius, style: .continuous)

        shape
            .fill(SemanticStyleTokens.cardBaseFill(for: configuration.emphasis))
            .overlay {
                shape
                    .fill(SemanticStyleTokens.cardHighlightFill(for: configuration.kind, emphasis: configuration.emphasis))
            }
    }

    private var metrics: SemanticCardMetrics {
        SemanticCardMetrics(
            emphasis: configuration.emphasis,
            zoomScale: configuration.zoomScale
        )
    }

    @ViewBuilder
    private var badgeSection: some View {
        if badgeTokens.isEmpty == false {
            SemanticTokenRow(
                tokens: badgeTokens,
                style: .badge,
                kind: configuration.kind,
                emphasis: configuration.emphasis,
                zoomScale: configuration.zoomScale
            )
        }
    }

    @ViewBuilder
    private var detailSection: some View {
        if detailTokens.isEmpty == false {
            SemanticTokenRow(
                title: "Traits",
                tokens: detailTokens,
                style: .evidence,
                kind: configuration.kind,
                emphasis: configuration.emphasis,
                zoomScale: configuration.zoomScale
            )
        }
    }

    @ViewBuilder
    private var declarationSection: some View {
        if declarationTokens.isEmpty == false {
            SemanticHighlightedSnippetGroup(
                title: configuration.declarationTitle ?? "Declarations",
                lines: declarationTokens,
                kind: configuration.kind,
                emphasis: configuration.emphasis,
                zoomScale: configuration.zoomScale
            )
        }
    }

    @ViewBuilder
    private var propertySection: some View {
        if propertyTokens.isEmpty == false {
            SemanticHighlightedSnippetGroup(
                title: "Properties",
                lines: propertyTokens,
                kind: configuration.kind,
                emphasis: configuration.emphasis,
                zoomScale: configuration.zoomScale
            )
        }
    }

    @ViewBuilder
    private var methodSection: some View {
        if methodTokens.isEmpty == false {
            SemanticHighlightedSnippetGroup(
                title: "Methods",
                lines: methodTokens,
                kind: configuration.kind,
                emphasis: configuration.emphasis,
                zoomScale: configuration.zoomScale
            )
        }
    }

    @ViewBuilder
    private var evidenceSection: some View {
        if configuration.evidence.isEmpty == false {
            VStack(alignment: .leading, spacing: metrics.evidenceSpacing) {
                Text("Evidence")
                    .font(.system(size: metrics.sectionLabelFontSize, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .tracking(0.6)
                    .textCase(.uppercase)

                ForEach(SemanticStableText.elements(from: configuration.evidence)) { line in
                    Text(line.value)
                        .font(.system(size: metrics.evidenceFontSize))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

}

public struct SemanticTokenRow: View {
    public let title: String?
    public let tokens: [String]
    public let style: SemanticTokenStyle
    public let kind: SemanticVisualKind
    public let emphasis: SemanticCardEmphasis
    public let zoomScale: CGFloat

    public init(
        title: String? = nil,
        tokens: [String],
        style: SemanticTokenStyle,
        kind: SemanticVisualKind = .neutral,
        emphasis: SemanticCardEmphasis = .context,
        zoomScale: CGFloat = 1
    ) {
        self.title = title
        self.tokens = tokens
        self.style = style
        self.kind = kind
        self.emphasis = emphasis
        self.zoomScale = zoomScale
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: rowMetrics.verticalSpacing) {
            if let title, title.isEmpty == false {
                Text(title)
                    .font(.system(size: rowMetrics.titleFontSize, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .tracking(0.6)
                    .textCase(.uppercase)
            }

            FlowLayout(spacing: rowMetrics.flowSpacing) {
                ForEach(SemanticStableText.elements(from: tokens)) { token in
                    SemanticToken(
                        text: token.value,
                        style: style,
                        kind: kind,
                        emphasis: emphasis,
                        zoomScale: zoomScale
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var rowMetrics: SemanticTokenRowMetrics {
        SemanticTokenRowMetrics(emphasis: emphasis, zoomScale: zoomScale)
    }
}

public struct SemanticToken: View {
    public let text: String
    public let style: SemanticTokenStyle
    public let kind: SemanticVisualKind
    public let emphasis: SemanticCardEmphasis
    public let zoomScale: CGFloat

    public init(
        text: String,
        style: SemanticTokenStyle,
        kind: SemanticVisualKind = .neutral,
        emphasis: SemanticCardEmphasis = .context,
        zoomScale: CGFloat = 1
    ) {
        self.text = text
        self.style = style
        self.kind = kind
        self.emphasis = emphasis
        self.zoomScale = zoomScale
    }

    public var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(foregroundColor)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .padding(.horizontal, tokenMetrics.horizontalPadding)
            .padding(.vertical, tokenMetrics.verticalPadding)
            .background(tokenBackground, in: RoundedRectangle(cornerRadius: tokenMetrics.cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: tokenMetrics.cornerRadius, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 0.75)
            }
    }

    private var foregroundColor: Color {
        switch style {
        case .badge:
            return SemanticStyleTokens.tint(for: kind).opacity(0.96)
        case .property, .method:
            return SemanticStyleTokens.textColor(for: emphasis).opacity(emphasis == .focus ? 0.96 : 0.88)
        case .evidence:
            return Color.white.opacity(0.72)
        }
    }

    private var borderColor: Color {
        switch style {
        case .badge:
            return SemanticStyleTokens.tint(for: kind).opacity(0.24)
        case .property, .method:
            return SemanticStyleTokens.tint(for: kind).opacity(emphasis == .focus ? 0.22 : 0.16)
        case .evidence:
            return Color.white.opacity(0.12)
        }
    }

    private var tokenBackground: some ShapeStyle {
        switch style {
        case .badge:
            return AnyShapeStyle(SemanticStyleTokens.tint(for: kind).opacity(0.1))
        case .property, .method:
            return AnyShapeStyle(Color.white.opacity(emphasis == .focus ? 0.045 : 0.032))
        case .evidence:
            return AnyShapeStyle(Color.white.opacity(0.028))
        }
    }

    private var font: Font {
        switch style {
        case .badge:
            return .system(size: tokenMetrics.badgeFontSize, weight: .semibold)
        case .property, .method:
            return .system(size: tokenMetrics.codeFontSize, weight: .medium, design: .monospaced)
        case .evidence:
            return .system(size: tokenMetrics.evidenceFontSize)
        }
    }

    private var tokenMetrics: SemanticTokenMetrics {
        SemanticTokenMetrics(emphasis: emphasis, zoomScale: zoomScale)
    }
}

struct SemanticCardMetrics {
    let width: CGFloat
    let padding: CGFloat
    let cornerRadius: CGFloat
    let stackSpacing: CGFloat
    let titleFontSize: CGFloat
    let subtitleFontSize: CGFloat
    let headerSpacing: CGFloat
    let headerRowSpacing: CGFloat
    let metadataSpacing: CGFloat
    let kindBadgeFontSize: CGFloat
    let kindBadgeHorizontalPadding: CGFloat
    let kindBadgeVerticalPadding: CGFloat
    let kindBadgeCornerRadius: CGFloat
    let accentChipFontSize: CGFloat
    let accentChipHorizontalPadding: CGFloat
    let accentChipVerticalPadding: CGFloat
    let sectionLabelFontSize: CGFloat
    let evidenceFontSize: CGFloat
    let evidenceSpacing: CGFloat
    let scale: CGFloat

    init(emphasis: SemanticCardEmphasis, zoomScale: CGFloat) {
        let cardSize = SemanticCardLayoutMetrics.size(for: emphasis, scale: zoomScale)
        scale = SemanticScaledMetric.scale(for: zoomScale)

        switch emphasis {
        case .focus:
            width = cardSize.width
            padding = 18 * scale
            cornerRadius = SemanticStyleTokens.focusCornerRadius * scale
            stackSpacing = 12 * scale
            titleFontSize = 18 * scale
            subtitleFontSize = 11 * scale
            headerSpacing = 4 * scale
            headerRowSpacing = 8 * scale
            metadataSpacing = 8 * scale
            kindBadgeFontSize = 11 * scale
            kindBadgeHorizontalPadding = 10 * scale
            kindBadgeVerticalPadding = 4 * scale
            kindBadgeCornerRadius = 10 * scale
            accentChipFontSize = 9 * scale
            accentChipHorizontalPadding = 6 * scale
            accentChipVerticalPadding = 2 * scale
            sectionLabelFontSize = 11 * scale
            evidenceFontSize = 11 * scale
            evidenceSpacing = 6 * scale
        case .related:
            width = cardSize.width
            padding = 14 * scale
            cornerRadius = SemanticStyleTokens.cardCornerRadius * scale
            stackSpacing = 9 * scale
            titleFontSize = 15 * scale
            subtitleFontSize = 10 * scale
            headerSpacing = 4 * scale
            headerRowSpacing = 8 * scale
            metadataSpacing = 8 * scale
            kindBadgeFontSize = 11 * scale
            kindBadgeHorizontalPadding = 10 * scale
            kindBadgeVerticalPadding = 4 * scale
            kindBadgeCornerRadius = 10 * scale
            accentChipFontSize = 9 * scale
            accentChipHorizontalPadding = 6 * scale
            accentChipVerticalPadding = 2 * scale
            sectionLabelFontSize = 11 * scale
            evidenceFontSize = 11 * scale
            evidenceSpacing = 6 * scale
        case .context:
            width = cardSize.width
            padding = 10 * scale
            cornerRadius = SemanticStyleTokens.compactCornerRadius * scale
            stackSpacing = 6 * scale
            titleFontSize = 12 * scale
            subtitleFontSize = 10 * scale
            headerSpacing = 4 * scale
            headerRowSpacing = 8 * scale
            metadataSpacing = 8 * scale
            kindBadgeFontSize = 10 * scale
            kindBadgeHorizontalPadding = 8 * scale
            kindBadgeVerticalPadding = 3 * scale
            kindBadgeCornerRadius = 8 * scale
            accentChipFontSize = 9 * scale
            accentChipHorizontalPadding = 6 * scale
            accentChipVerticalPadding = 2 * scale
            sectionLabelFontSize = 10 * scale
            evidenceFontSize = 10 * scale
            evidenceSpacing = 6 * scale
        }
    }
}

struct SemanticTokenRowMetrics {
    let titleFontSize: CGFloat
    let verticalSpacing: CGFloat
    let flowSpacing: CGFloat

    init(emphasis: SemanticCardEmphasis, zoomScale: CGFloat) {
        let scale = SemanticScaledMetric.scale(for: zoomScale)
        switch emphasis {
        case .focus, .related:
            titleFontSize = 11 * scale
        case .context:
            titleFontSize = 10 * scale
        }
        verticalSpacing = 6 * scale
        flowSpacing = SemanticStyleTokens.tokenSpacing * scale
    }
}

struct SemanticTokenMetrics {
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat
    let cornerRadius: CGFloat
    let badgeFontSize: CGFloat
    let codeFontSize: CGFloat
    let evidenceFontSize: CGFloat

    init(emphasis: SemanticCardEmphasis, zoomScale: CGFloat) {
        let scale = SemanticScaledMetric.scale(for: zoomScale)
        horizontalPadding = SemanticStyleTokens.tokenHorizontalPadding * scale
        verticalPadding = SemanticStyleTokens.tokenVerticalPadding * scale
        cornerRadius = 8 * scale
        switch emphasis {
        case .focus:
            badgeFontSize = 12 * scale
            codeFontSize = 12 * scale
            evidenceFontSize = 11 * scale
        case .related:
            badgeFontSize = 11 * scale
            codeFontSize = 11 * scale
            evidenceFontSize = 10 * scale
        case .context:
            badgeFontSize = 10 * scale
            codeFontSize = 10 * scale
            evidenceFontSize = 9 * scale
        }
    }
}

struct SemanticStableText: Identifiable, Hashable, Sendable {
    let value: String
    let occurrence: Int

    var id: String {
        "\(value)#\(occurrence)"
    }

    static func elements(from values: [String]) -> [SemanticStableText] {
        var occurrences: [String: Int] = [:]
        return values.map { value in
            let occurrence = occurrences[value, default: 0]
            occurrences[value] = occurrence + 1
            return SemanticStableText(value: value, occurrence: occurrence)
        }
    }
}

enum SemanticScaledMetric {
    static func scale(for zoomScale: CGFloat) -> CGFloat {
        min(max(zoomScale, 0.7), 2.2)
    }
}

private struct FlowLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var lineWidth: CGFloat = 0
        var lineHeight: CGFloat = 0
        var totalHeight: CGFloat = 0
        var maxLineWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if lineWidth + size.width > maxWidth, lineWidth > 0 {
                totalHeight += lineHeight + spacing
                maxLineWidth = max(maxLineWidth, lineWidth - spacing)
                lineWidth = 0
                lineHeight = 0
            }

            lineWidth += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }

        if lineWidth > 0 {
            totalHeight += lineHeight
            maxLineWidth = max(maxLineWidth, lineWidth - spacing)
        }

        return CGSize(width: maxLineWidth, height: totalHeight)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let maxWidth = bounds.width
        var point = bounds.origin
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)

            if point.x + size.width > bounds.minX + maxWidth, point.x > bounds.minX {
                point.x = bounds.minX
                point.y += lineHeight + spacing
                lineHeight = 0
            }

            subview.place(
                at: point,
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )

            point.x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}
