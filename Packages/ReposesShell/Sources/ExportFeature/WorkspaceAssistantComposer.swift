import AppKit
import ReposesCanvasRendering
import ReposesSemanticGraphModel
import ReposesSemanticStyle
import SwiftUI

package struct WorkspaceAssistantComposer: View {
    let attachments: [SemanticNode]
    let isCaptureModeEnabled: Bool
    let onToggleCaptureMode: () -> Void
    let onRemoveAttachment: (String) -> Void

    @State private var prompt = ""

    package init(
        attachments: [SemanticNode],
        isCaptureModeEnabled: Bool,
        onToggleCaptureMode: @escaping () -> Void,
        onRemoveAttachment: @escaping (String) -> Void
    ) {
        self.attachments = attachments
        self.isCaptureModeEnabled = isCaptureModeEnabled
        self.onToggleCaptureMode = onToggleCaptureMode
        self.onRemoveAttachment = onRemoveAttachment
    }

    private var canDeleteAttachment: Bool {
        prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && attachments.isEmpty == false
    }

    package var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if attachments.isEmpty == false {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(attachments) { node in
                            attachmentView(node)
                        }
                    }
                    .padding(.bottom, 2)
                }
            }

            TextField("", text: $prompt, prompt: Text("Add a note or question").foregroundStyle(.secondary.opacity(0.85)))
                .textFieldStyle(.plain)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(height: 20)

            HStack(alignment: .center, spacing: 10) {
                composerAction(
                    symbol: "cursorarrow.click.2",
                    isActive: isCaptureModeEnabled,
                    action: onToggleCaptureMode
                )
                composerAction(symbol: "hammer")

                Text("Notebook")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.88))

                Spacer(minLength: 10)

                composerAction(symbol: "mic")

                Button(action: trailingAction) {
                    Image(systemName: canDeleteAttachment ? "trash" : "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Color.black.opacity(0.78))
                        .frame(width: 28, height: 28)
                        .background(Color.white.opacity(0.22), in: Circle())
                }
                .buttonStyle(.plain)
            }
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: 360)
        .background(composerBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.9)
        )
        .shadow(color: .black.opacity(0.24), radius: 18, y: 8)
    }

    private func composerAction(
        symbol: String,
        isActive: Bool = false,
        action: @escaping () -> Void = {}
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .frame(width: 18, height: 18)
                .padding(4)
                .background(
                    Circle()
                        .fill(isActive ? Color.accentColor.opacity(0.22) : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .foregroundStyle(isActive ? Color.accentColor : .secondary.opacity(0.95))
    }

    private var composerBackground: some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(Color.white.opacity(0.035))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.03),
                                Color.black.opacity(0.22)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }
    }

    private func attachmentView(_ node: SemanticNode) -> some View {
        Button(action: { onRemoveAttachment(node.id) }) {
            WorkspaceAssistantAttachmentPreview(node: node)
                .frame(width: 92, height: 88)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.8)
                )
                .overlay(alignment: .topTrailing) {
                    removeAttachmentBadge
                        .padding(3)
                }
                .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove \(node.title) attachment")
    }

    private var removeAttachmentBadge: some View {
        ZStack {
            Circle()
                .fill(Color.black.opacity(0.68))
                .frame(width: 20, height: 20)

            Image(systemName: "xmark")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white.opacity(0.95))
        }
        .frame(width: 28, height: 28)
        .contentShape(Circle())
        .allowsHitTesting(false)
    }

    private func trailingAction() {
        guard canDeleteAttachment, let lastAttachment = attachments.last else {
            return
        }

        onRemoveAttachment(lastAttachment.id)
    }
}

private struct WorkspaceAssistantAttachmentPreview: View {
    private static let previewCache = CanvasSnapshotCache()

    let node: SemanticNode
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.035))

            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(4)
                    .allowsHitTesting(false)
            }
        }
        .onAppear {
            if image == nil {
                image = renderedPreview()
            }
        }
    }

    private func renderedPreview() -> NSImage? {
        let configuration = WorkspaceAssistantAttachmentCardFactory.configuration(for: node)
        let worldSize = CGSize(width: 220 * 0.72, height: 150 * 0.72)
        guard let texture = Self.previewCache.texture(
            forCardID: "assistant-context-\(node.id)",
            worldSize: worldSize,
            configuration: configuration,
            scale: 2,
            appearance: NSApp.effectiveAppearance
        ) else {
            return nil
        }

        return NSImage(cgImage: texture.cgImage, size: texture.logicalSize)
    }
}

package enum WorkspaceAssistantAttachmentCardFactory {
    package static func configuration(for node: SemanticNode) -> SemanticCardConfiguration {
        let accent = graphCardAccent(for: node)
        let accentLabel = accentLabel(for: node, accent: accent)
        let accentKind = accentLabel == nil ? nil : accent.map { SemanticVisualKind($0.kind) }

        return SemanticCardConfiguration(
            title: node.title,
            subtitle: node.relativePath,
            kind: promotedKind(for: node, accent: accent),
            accentLabel: accentLabel,
            accentKind: accentKind,
            emphasis: .focus,
            badges: Array(node.badges.prefix(3)),
            details: Array(node.cardDetailTokens(options: [.effects, .typeGrammar], limit: 2)),
            declarationTitle: graphCardDeclarationTitle(for: node),
            declarations: Array(node.declarations.prefix(4)),
            properties: Array(node.properties.prefix(2)),
            methods: Array(node.methods.prefix(2)),
            evidence: [],
            zoomScale: 0.72
        )
    }

    package static func accentLabel(for node: SemanticNode, accent: GraphCardAccent?) -> String? {
        guard let accent else {
            return nil
        }

        let baseKind = SemanticVisualKind(node.kind)
        let accentKind = SemanticVisualKind(accent.kind)
        guard accentKind == baseKind else {
            return nil
        }

        return accent.label
    }

    package static func promotedKind(for node: SemanticNode, accent: GraphCardAccent?) -> SemanticVisualKind {
        guard let accent else {
            return SemanticVisualKind(node.kind)
        }

        let baseKind = SemanticVisualKind(node.kind)
        let accentKind = SemanticVisualKind(accent.kind)
        return accentKind == baseKind ? baseKind : accentKind
    }
}
