import SwiftUI

public struct SemanticEdgeLabel: View {
    public let text: String
    public let kind: SemanticVisualKind

    public init(text: String, kind: SemanticVisualKind) {
        self.text = text
        self.kind = kind
    }

    public var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(SemanticStyleTokens.tint(for: kind).opacity(0.92))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Color(nsColor: .controlBackgroundColor).opacity(0.84),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(SemanticStyleTokens.tint(for: kind).opacity(0.18), lineWidth: 0.75)
            }
    }
}
