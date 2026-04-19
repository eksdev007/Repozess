import AppKit
import Foundation

@MainActor
package enum OpenPanelService {
    package static func chooseFolder() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.prompt = "Open Folder"
        panel.message = "Choose a folder to explore in \(AppBrand.displayName)."

        return panel.runModal() == .OK ? panel.url : nil
    }

    package static func chooseFile() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.prompt = "Open File"
        panel.message = "Choose a file to reveal in its containing folder."

        return panel.runModal() == .OK ? panel.url : nil
    }
}
