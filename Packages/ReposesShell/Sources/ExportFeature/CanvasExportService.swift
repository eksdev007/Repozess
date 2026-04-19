import AppKit
import ReposesCanvasRendering
import UniformTypeIdentifiers

package enum CanvasExportError: LocalizedError {
    case noCanvasAvailable
    case failedToGenerateExportData
    case userCancelled

    package var errorDescription: String? {
        switch self {
        case .noCanvasAvailable:
            return "No canvas view is currently available to export."
        case .failedToGenerateExportData:
            return "Failed to generate the canvas export."
        case .userCancelled:
            return "Export was cancelled."
        }
    }
}

@MainActor
package enum CanvasExportService {
    package static func exportCurrentCanvasPNG(
        registry: CanvasExportRegistry,
        defaultName: String
    ) throws -> URL {
        guard let data = registry.exportFullGraphPNGData() else {
            throw CanvasExportError.failedToGenerateExportData
        }

        let panel = makeSavePanel(
            type: .png,
            filename: sanitizedFilename(defaultName) + ".png",
            title: "Export Canvas as PNG"
        )

        guard panel.runModal() == .OK, let url = panel.url else {
            throw CanvasExportError.userCancelled
        }

        try data.write(to: url, options: .atomic)
        return url
    }

    package static func exportCurrentCanvasSVG(
        registry: CanvasExportRegistry,
        defaultName: String
    ) throws -> URL {
        guard let data = registry.exportFullGraphSVGData() else {
            throw CanvasExportError.failedToGenerateExportData
        }

        let panel = makeSavePanel(
            type: UTType(filenameExtension: "svg") ?? .xml,
            filename: sanitizedFilename(defaultName) + ".svg",
            title: "Export Canvas as SVG"
        )

        guard panel.runModal() == .OK, let url = panel.url else {
            throw CanvasExportError.userCancelled
        }

        try data.write(to: url, options: .atomic)
        return url
    }

    private static func makeSavePanel(type: UTType, filename: String, title: String) -> NSSavePanel {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [type]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.nameFieldStringValue = filename
        panel.title = title
        panel.prompt = "Export"
        return panel
    }

    private static func sanitizedFilename(_ value: String) -> String {
        let invalid = CharacterSet(charactersIn: "/:\\?%*|\"<>")
        let parts = value.components(separatedBy: invalid)
        let joined = parts.joined(separator: "-").trimmingCharacters(in: .whitespacesAndNewlines)
        return joined.isEmpty ? "canvas-export" : joined
    }
}
