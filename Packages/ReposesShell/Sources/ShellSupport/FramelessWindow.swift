import AppKit
import SwiftUI

package struct FramelessWindow<Content: View>: Scene {
    package typealias WindowInitializer = (NSWindow) -> Void

    let titleKey: LocalizedStringKey
    let id: String
    let content: () -> Content
    let windowInitializer: WindowInitializer

    package var body: some Scene {
        Window(titleKey, id: id) {
            WindowReference(withId: id, andWindowInitializer: modify(window:)) {
                content()
            }
            .ignoresSafeArea()
        }
        .windowStyle(.hiddenTitleBar)
    }

    package init(
        _ title: LocalizedStringKey,
        id: String,
        windowInitializer: WindowInitializer? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.titleKey = title
        self.id = id
        self.content = content
        self.windowInitializer = windowInitializer ?? { _ in }
    }

    private func modify(window: NSWindow) {
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.isExcludedFromWindowsMenu = true
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        windowInitializer(window)
    }
}
