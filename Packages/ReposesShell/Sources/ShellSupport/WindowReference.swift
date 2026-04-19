import AppKit
import SwiftUI

package struct WindowReference<Content: View>: View {
    @State private var window: NSWindow?

    let id: String?
    let content: () -> Content
    let windowInitializer: (NSWindow) -> Void

    package var body: some View {
        content()
            .onAppear(perform: setWindowReference)
            .addWindowToEnvironment(window)
    }

    package init(
        withId id: String,
        andWindowInitializer windowInitializer: @escaping (NSWindow) -> Void = { _ in },
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.id = id
        self.content = content
        self.windowInitializer = windowInitializer
    }

    package init(
        withWindowInitializer windowInitializer: @escaping (NSWindow) -> Void = { _ in },
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.id = nil
        self.content = content
        self.windowInitializer = windowInitializer
    }

    private func setWindowReference() {
        guard let window = getWindow() else {
            return
        }

        windowInitializer(window)
        self.window = window
    }

    private func getWindow() -> NSWindow? {
        guard let id else {
            return NSApplication.shared.keyWindow ?? NSApplication.shared.windows.first(where: \.isVisible)
        }

        return NSApplication.shared.windows.first {
            $0.identifier?.rawValue == id
        }
    }
}
