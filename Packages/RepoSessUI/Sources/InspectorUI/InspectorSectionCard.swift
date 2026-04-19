import ReposesSemanticStyle
import SwiftUI

public struct InspectorSectionCard<Content: View>: View {
    public let title: String
    public let subtitle: String?
    public let kind: SemanticVisualKind?
    private let content: Content

    public init(
        title: String,
        subtitle: String? = nil,
        kind: SemanticVisualKind? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.kind = kind
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                if kind != nil {
                    RoundedRectangle(cornerRadius: 999, style: .continuous)
                        .fill(accentColor.opacity(0.9))
                        .frame(width: 3, height: 34)
                        .padding(.top, 1)
                }

                VStack(alignment: .leading, spacing: 6) {
                    if let kind {
                        Text(kind.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(SemanticStyleTokens.tint(for: kind).opacity(0.88))
                            .tracking(0.5)
                            .textCase(.uppercase)
                    }

                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)

                    if let subtitle, subtitle.isEmpty == false {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 8)
            }

            content

            Divider()
                .overlay(.primary.opacity(0.05))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
    }

    private var accentColor: Color {
        SemanticStyleTokens.tint(for: kind ?? .neutral)
    }
}
