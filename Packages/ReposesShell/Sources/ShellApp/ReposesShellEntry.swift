import AppKit
import ReposesCanvasRendering
import ReposesExportFeature
import ReposesSemanticGraphModel
import ReposesShellSupport
import ReposesWorkspaceFeature
import ReposesWorkspaceUI
import SwiftUI

public struct ReposesShellEntry: Scene {
    private enum AppWindowID {
        static let welcome = "welcome-window"
        static let workspace = "workspace-window"
    }

    @State private var preferences = ReposesPreferences()
    @State private var workspace: WorkspaceState
    @State private var canvasExportRegistry = CanvasExportRegistry()

    public init() {
        let preferences = ReposesPreferences()
        _preferences = State(initialValue: preferences)
        _workspace = State(initialValue: WorkspaceState(preferences: preferences))
        NSWindow.allowsAutomaticWindowTabbing = false
    }

    public var body: some Scene {
        FramelessWindow(
            "Welcome",
            id: AppWindowID.welcome,
            windowInitializer: configureWelcomeWindow
        ) {
            WelcomeShellView(
                state: workspace,
                welcomeWindowID: AppWindowID.welcome,
                workspaceWindowID: AppWindowID.workspace
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 840, height: 540)

        Window("Workspace", id: AppWindowID.workspace) {
            WindowReference(withId: AppWindowID.workspace, andWindowInitializer: configureWorkspaceWindow) {
                WorkspaceShellView(
                    state: workspace,
                    exportRegistry: canvasExportRegistry,
                    welcomeWindowID: AppWindowID.welcome,
                    workspaceWindowID: AppWindowID.workspace
                )
                .frame(minWidth: 960, minHeight: 640)
            }
        }
        .defaultSize(width: 1360, height: 860)

        Settings {
            SettingsView(preferences: preferences)
        }
        .commands {
            ToolbarCommands()
            SidebarCommands()

            CommandGroup(replacing: .newItem) {
                Button("Open File…") {
                    openFile()
                }
                .keyboardShortcut("o", modifiers: [.command])

                Button("Open Folder…") {
                    openFolder()
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])
            }

            CommandGroup(after: .newItem) {
                Button("Export Canvas as PNG…") {
                    exportCanvas()
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(workspace.workspaceRoot == nil)

                Button("Export Canvas as SVG…") {
                    exportCanvasSVG()
                }
                .disabled(workspace.workspaceRoot == nil)

                Button("Export Graph as Mermaid…") {
                    exportMermaid()
                }
                .disabled(workspace.workspaceRoot == nil)

                Button("Export Full Graph as Mermaid…") {
                    exportFullMermaid()
                }
                .disabled(workspace.workspaceRoot == nil)
            }

            CommandMenu("Repository") {
                ForEach(workspace.recentWorkspaces.prefix(8)) { recentWorkspace in
                    Button(recentWorkspace.displayName) {
                        dispatchWorkspaceAction {
                            WindowSceneRouter.showWorkspace?()
                            workspace.openRecentWorkspace(recentWorkspace)
                        }
                    }
                }

                if workspace.recentWorkspaces.isEmpty == false {
                    Divider()
                }

                Button("Clear Recent") {
                    workspace.clearRecentWorkspaces()
                }
                .disabled(workspace.recentWorkspaces.isEmpty)

                Button("Close Repository") {
                    dispatchWorkspaceAction {
                        workspace.closeWorkspace()
                        WindowSceneRouter.showWelcome?()
                    }
                }
                .disabled(workspace.workspaceRoot == nil)
            }

            CommandMenu("Graph") {
                Picker("Presentation Mode", selection: $workspace.presentationMode) {
                    ForEach(GraphPresentationMode.surfacedModes) { mode in
                        Text(mode.title)
                            .tag(mode)
                    }
                }

                Picker("Layout", selection: $workspace.graphLayoutStyle) {
                    ForEach(GraphLayoutStyle.allCases) { layoutStyle in
                        Text(layoutStyle.title)
                            .tag(layoutStyle)
                    }
                }

                Toggle("Show Legend", isOn: $workspace.graphLegendVisible)

                Divider()

                Button("Collapse Branches") {
                    workspace.resetGraphFocus()
                }
                .disabled(workspace.expandedSemanticNodeIDs.isEmpty)

                Button("Reset Viewport") {
                    workspace.resetViewport()
                }

                Divider()

                Button("Export Canvas as PNG…") {
                    exportCanvas()
                }
                .disabled(workspace.workspaceRoot == nil)

                Button("Export Canvas as SVG…") {
                    exportCanvasSVG()
                }
                .disabled(workspace.workspaceRoot == nil)

                Button("Export Graph as Mermaid…") {
                    exportMermaid()
                }
                .disabled(workspace.workspaceRoot == nil)

                Button("Export Full Graph as Mermaid…") {
                    exportFullMermaid()
                }
                .disabled(workspace.workspaceRoot == nil)
            }

            CommandGroup(after: .sidebar) {
                Button("Zoom In") {
                    workspace.zoomIn()
                }
                .keyboardShortcut("=", modifiers: [.command])

                Button("Zoom Out") {
                    workspace.zoomOut()
                }
                .keyboardShortcut("-", modifiers: [.command])

                Button(workspace.inspectorVisible ? "Hide Context Panel" : "Show Context Panel") {
                    workspace.toggleInspector()
                }
                .keyboardShortcut("i", modifiers: [.command, .option])

                Divider()

                Button("Actual Size") {
                    workspace.resetZoom()
                }
                .keyboardShortcut("0", modifiers: [.command])
            }
        }
    }

    private func openFolder() {
        guard let url = OpenPanelService.chooseFolder() else {
            return
        }

        dispatchWorkspaceAction {
            WindowSceneRouter.showWorkspace?()
            workspace.openFolder(url)
        }
    }

    private func openFile() {
        guard let url = OpenPanelService.chooseFile() else {
            return
        }

        dispatchWorkspaceAction {
            WindowSceneRouter.showWorkspace?()
            workspace.openFile(url)
        }
    }

    private func dispatchWorkspaceAction(_ action: @escaping @MainActor () -> Void) {
        Task { @MainActor in
            action()
        }
    }

    @MainActor
    private func exportCanvas() {
        do {
            _ = try CanvasExportService.exportCurrentCanvasPNG(
                registry: canvasExportRegistry,
                defaultName: "\(workspace.workspaceTitle)-canvas"
            )
        } catch CanvasExportError.userCancelled {
            return
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    @MainActor
    private func exportCanvasSVG() {
        do {
            _ = try CanvasExportService.exportCurrentCanvasSVG(
                registry: canvasExportRegistry,
                defaultName: "\(workspace.workspaceTitle)-canvas"
            )
        } catch CanvasExportError.userCancelled {
            return
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    @MainActor
    private func exportMermaid() {
        do {
            _ = try MermaidExportService.exportProjectionAsMermaid(
                workspace.graphProjection,
                backingGraph: workspace.mermaidExportGraph,
                defaultName: "\(workspace.workspaceTitle)-graph"
            )
        } catch MermaidExportError.userCancelled {
            return
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    @MainActor
    private func exportFullMermaid() {
        do {
            _ = try MermaidExportService.exportSemanticGraphAsMermaid(
                workspace.semanticGraph,
                defaultName: "\(workspace.workspaceTitle)-full-graph"
            )
        } catch MermaidExportError.userCancelled {
            return
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    private func configureWelcomeWindow(_ window: NSWindow) {
        let fixedSize = NSSize(width: 840, height: 540)

        window.styleMask.insert(.fullSizeContentView)
        window.styleMask.remove(.resizable)
        window.minSize = fixedSize
        window.maxSize = fixedSize
        window.setContentSize(fixedSize)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isRestorable = false
        window.isMovableByWindowBackground = true
        window.identifier = NSUserInterfaceItemIdentifier(AppWindowID.welcome)
        if #available(macOS 15.0, *) {
            window.titlebarSeparatorStyle = .none
        }
    }

    private func configureWorkspaceWindow(_ window: NSWindow) {
        window.styleMask.insert(.fullSizeContentView)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isMovableByWindowBackground = true
        window.identifier = NSUserInterfaceItemIdentifier(AppWindowID.workspace)
        if #available(macOS 15.0, *) {
            window.titlebarSeparatorStyle = .none
        }
    }
}
