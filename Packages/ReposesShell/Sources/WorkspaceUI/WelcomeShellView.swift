import AppKit
import ReposesShellSupport
import ReposesWorkspaceFeature
import SwiftUI

package struct WelcomeShellView: View {
    private let recentsPaneWidth: CGFloat = 320

    let state: WorkspaceState
    let welcomeWindowID: String
    let workspaceWindowID: String

    @State private var highlightedRecentURL: URL?
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    package init(
        state: WorkspaceState,
        welcomeWindowID: String,
        workspaceWindowID: String
    ) {
        self.state = state
        self.welcomeWindowID = welcomeWindowID
        self.workspaceWindowID = workspaceWindowID
    }

    package var body: some View {
        HStack(spacing: 0) {
            heroPanel
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(leftPaneBackground)

            recentsPanel
                .frame(width: recentsPaneWidth)
                .frame(maxHeight: .infinity)
                .background(rightPaneBackground)
                .overlay(alignment: .leading) {
                    Rectangle()
                        .fill(Color.white.opacity(0.18))
                        .frame(width: 1)
                        .allowsHitTesting(false)
                }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .onAppear {
            highlightedRecentURL = effectiveHighlightedURL
            WindowSceneRouter.showWorkspace = showWorkspaceWindow
        }
    }

    private var startWindowModel: StartWindowModel {
        StartWindowModel.make(recentWorkspaces: state.recentWorkspaces)
    }

    private var leftPaneBackground: some View {
        ZStack {
            ThemeAwareVisualEffectBackground(
                material: .hudWindow,
                blendingMode: .behindWindow
            )

            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.08, blue: 0.09).opacity(0.48),
                    Color(red: 0.10, green: 0.10, blue: 0.11).opacity(0.40)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var rightPaneBackground: some View {
        Color(red: 0.18, green: 0.17, blue: 0.19)
    }

    private var heroPanel: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 36)

            VStack(spacing: 22) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 98, height: 98)
                    .shadow(color: .black.opacity(0.28), radius: 20, y: 12)

                VStack(spacing: 6) {
                    Text(startWindowModel.appName)
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(.white)

                    Text(startWindowModel.versionLabel)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.55))
                }
            }
            .padding(.top, 12)

            Spacer(minLength: 56)

            VStack(spacing: 18) {
                WelcomeActionButton(
                    title: "Open Folder…",
                    systemImage: "folder.badge.plus",
                    action: openFolder
                )

                WelcomeActionButton(
                    title: "Open File…",
                    systemImage: "doc",
                    action: openFile
                )
            }
            .frame(maxWidth: 340)
            .padding(.horizontal, 44)

            if let errorMessage = state.loadErrorMessage {
                Text(errorMessage)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color(red: 1.0, green: 0.53, blue: 0.53))
                    .padding(.top, 18)
                    .padding(.horizontal, 44)
            }

            Spacer(minLength: 54)
        }
    }

    private var recentsPanel: some View {
        Group {
            if startWindowModel.recentProjectURLs.isEmpty {
                ContentUnavailableView(
                    "No Recent Workspaces",
                    systemImage: "folder",
                    description: Text("Open a Swift package, app, or repository to pick up where you left off.")
                )
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.white.opacity(0.72))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(selection: $highlightedRecentURL) {
                    ForEach(startWindowModel.recentProjectURLs, id: \.self) { projectURL in
                        RecentWorkspaceRow(url: projectURL)
                            .tag(Optional(projectURL))
                            .listRowInsets(EdgeInsets(top: 8, leading: 14, bottom: 8, trailing: 14))
                            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .onHover { hovering in
                                if hovering {
                                    highlightedRecentURL = projectURL
                                }
                            }
                            .onTapGesture(count: 2) {
                                highlightedRecentURL = projectURL
                                openRecentWorkspace(for: projectURL)
                            }
                    }
                }
                .listStyle(.sidebar)
                .scrollContentBackground(.hidden)
                .environment(\.defaultMinListRowHeight, 52)
            }
        }
    }

    private var effectiveHighlightedURL: URL? {
        highlightedRecentURL ?? startWindowModel.recentProjectURLs.first
    }

    private func openRecentWorkspace(for url: URL) {
        guard let workspace = recentWorkspaces.first(where: { $0.url == url }) else {
            return
        }

        guard FileManager.default.fileExists(atPath: workspace.url.path()) else {
            state.loadErrorMessage = "The recent workspace could not be found."
            return
        }

        dispatchWorkspaceAction {
            showWorkspaceWindow()
            state.openRecentWorkspace(workspace)
        }
    }

    private var recentWorkspaces: [RecentWorkspace] {
        state.recentWorkspaces
    }

    private func openFolder() {
        guard let url = OpenPanelService.chooseFolder() else {
            return
        }

        dispatchWorkspaceAction {
            showWorkspaceWindow()
            state.openFolder(url)
        }
    }

    private func openFile() {
        guard let url = OpenPanelService.chooseFile() else {
            return
        }

        dispatchWorkspaceAction {
            showWorkspaceWindow()
            state.openFile(url)
        }
    }

    @MainActor
    private func showWorkspaceWindow() {
        openWindow(id: workspaceWindowID)
        dismissWindow(id: welcomeWindowID)
    }

    private func dispatchWorkspaceAction(_ action: @escaping @MainActor () -> Void) {
        Task { @MainActor in
            action()
        }
    }
}

private struct WelcomeActionButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    package var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.72))
                    .frame(width: 20)

                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18)
            .frame(height: 37)
            .background(buttonSurface)
        }
        .buttonStyle(.plain)
    }

    private var buttonSurface: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Color.white.opacity(0.055))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.035), lineWidth: 1)
            }
    }
}

private struct RecentWorkspaceRow: View {
    let url: URL

    package var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path()))
                .resizable()
                .interpolation(.high)
                .frame(width: 28, height: 28)
                .frame(width: 34, height: 34, alignment: .topLeading)

            VStack(alignment: .leading, spacing: 2) {
                Text(url.lastPathComponent)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.96))
                    .lineLimit(1)

                Text(url.path())
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.48))
                    .lineLimit(2)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }
}
