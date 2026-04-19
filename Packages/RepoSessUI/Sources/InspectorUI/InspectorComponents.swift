import Foundation
import ReposesSemanticStyle
import SwiftUI

public struct SemanticInspectorCallout: View {
    public let title: String
    public let message: String
    public let tokens: [String]
    public let kind: SemanticVisualKind

    public init(
        title: String,
        message: String,
        tokens: [String] = [],
        kind: SemanticVisualKind
    ) {
        self.title = title
        self.message = message
        self.tokens = tokens
        self.kind = kind
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 999, style: .continuous)
                .fill(SemanticStyleTokens.tint(for: kind).opacity(0.92))
                .frame(width: 3)

            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(SemanticStyleTokens.tint(for: kind).opacity(0.9))
                    .textCase(.uppercase)
                    .tracking(0.5)

                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.primary.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)

                if tokens.isEmpty == false {
                    SemanticTokenRow(
                        tokens: tokens,
                        style: .badge,
                        kind: kind,
                        emphasis: .related
                    )
                }
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
