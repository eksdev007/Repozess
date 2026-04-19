import AppKit
import ReposesCanvasRendering
import ReposesSemanticGraphModel
import ReposesShellSupport
import ReposesWorkspaceFeature
import SwiftUI

package struct WorkspaceShellView: View {
    let state: WorkspaceState
    let exportRegistry: CanvasExportRegistry
    let welcomeWindowID: String
    let workspaceWindowID: String

    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    package init(
        state: WorkspaceState,
        exportRegistry: CanvasExportRegistry,
        welcomeWindowID: String,
        workspaceWindowID: String
    ) {
        self.state = state
        self.exportRegistry = exportRegistry
        self.welcomeWindowID = welcomeWindowID
        self.workspaceWindowID = workspaceWindowID
    }

    package var body: some View {
        if state.workspaceRoot != nil {
            loadedWorkspace
        } else {
            Color.clear
        }
    }

    private var loadedWorkspace: some View {
        @Bindable var state = state
        @Bindable var preferences = state.preferences
        
        return searchableWorkspaceContent(using: preferences)
            .onAppear {
                WindowSceneRouter.showWelcome = showWelcomeWindow
            }
            .background(DebugShortcutMonitorView(onTrigger: state.presentDebugEdgeSheet))
            .inspector(isPresented: $state.inspectorVisible) {
                WorkspaceInspectorView(state: state)
                    .inspectorColumnWidth(min: 320, ideal: 420, max: 560)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .sheet(isPresented: $state.debugEdgeSheetPresented) {
                DebugEdgeSheet(state: state)
            }
            .toolbar(id: "workspace-toolbar") {
                if #available(macOS 26.0, *) {
                    ToolbarItem(id: "brand-title", placement: .principal) {
                        WorkspaceToolbarTitle(
                            title: AppBrand.displayName,
                            subtitle: state.workspaceTitle
                        )
                    }
                    .sharedBackgroundVisibility(.hidden)
                } else {
                    ToolbarItem(id: "brand-title", placement: .principal) {
                        WorkspaceToolbarTitle(
                            title: AppBrand.displayName,
                            subtitle: state.workspaceTitle
                        )
                    }
                }

                ToolbarItem(id: "symbol-search", placement: .primaryAction) {
                    WorkspaceToolbarSearchField(
                        text: Binding(
                            get: { state.searchText },
                            set: { state.searchText = $0 }
                        )
                    )
                }

                ToolbarItem(id: "view-controls", placement: .primaryAction) {
                    Menu {
                        Picker("Graph Layout", selection: $state.graphLayoutStyle) {
                            ForEach(GraphLayoutStyle.allCases) { layoutStyle in
                                Text(layoutStyle.title)
                                    .tag(layoutStyle)
                            }
                        }

                        Divider()

                        Toggle("Show Relationship Key", isOn: $state.graphLegendVisible)
                        
                        if state.activeLens == .overview && state.presentationMode != .simple {
                            Divider()
                            Text("Additional Relationship Views")
                            
                            ForEach(state.overviewOverlayCandidates) { overlayLens in
                                Toggle(
                                    overlayLens.shortTitle,
                                    isOn: Binding(
                                        get: { state.overviewOverlayLenses.contains(overlayLens) },
                                        set: { isEnabled in
                                            if isEnabled != state.overviewOverlayLenses.contains(overlayLens) {
                                                state.toggleOverviewOverlay(overlayLens)
                                            }
                                        }
                                    )
                                )
                            }
                        }
                        
                        Divider()
                        
                        Button("Open Backing File", action: openBackingFile)
                            .disabled(state.selectedNode == nil && state.selectedSemanticNode == nil)
                        
                        Button("Reveal in Finder", action: revealSelectionInFinder)
                            .disabled(state.selectedNode == nil && state.selectedSemanticNode == nil)
                        
                        Divider()
                        
                        Button("Zoom In") { state.zoomIn() }
                        Button("Zoom Out") { state.zoomOut() }
                        Button("Actual Size") { state.resetZoom() }
                        Button("Reset Viewport") { state.resetViewport() }
                        
                        Divider()

                        Button("Open Debug Menu…") {
                            state.presentDebugEdgeSheet()
                        }

                        Divider()
                        
                        Button("Close Repository") {
                            closeRepository()
                        }
                    } label: {
                        Label("View Options", systemImage: "slider.horizontal.3")
                            .labelStyle(.iconOnly)
                    }
                }
                
                ToolbarItem(id: "inspector-control", placement: .primaryAction) {
                    Button {
                        state.toggleInspector()
                    } label: {
                        Label("Toggle Context Panel", systemImage: "sidebar.right")
                            .labelStyle(.iconOnly)
                    }
                }
            }
    }

    @ViewBuilder
    private func searchableWorkspaceContent(using preferences: ReposesPreferences) -> some View {
        if preferences.showsToolbarSearch {
            workspaceContent
                .searchable(
                    text: Binding(
                        get: { state.searchText },
                        set: { state.searchText = $0 }
                    ),
                    placement: .sidebar,
                    prompt: "Search symbols, files, and paths"
                )
        } else {
            workspaceContent
        }
    }

    @ViewBuilder
    private var workspaceContent: some View {
        let splitView = NavigationSplitView(columnVisibility: splitVisibilityBinding) {
            WorkspaceSidebarView(state: state)
                .navigationSplitViewColumnWidth(min: 220, ideal: 280, max: 360)
        } detail: {
            CanvasStageView(state: state, exportRegistry: exportRegistry)
        }

        if #available(macOS 15.0, *) {
            splitView
                .navigationSplitViewStyle(.balanced)
                .toolbarRole(.editor)
                .toolbarBackground(.hidden, for: .windowToolbar)
                .toolbar(removing: .title)
        } else {
            splitView
                .navigationSplitViewStyle(.balanced)
                .toolbarRole(.editor)
                .toolbarBackground(.hidden, for: .windowToolbar)
        }
    }

    private var splitVisibilityBinding: Binding<NavigationSplitViewVisibility> {
        Binding(
            get: { state.sidebarVisible ? .all : .detailOnly },
            set: { visibility in
                state.setSidebarVisibility(visibility != .detailOnly)
            }
        )
    }

    private func revealSelectionInFinder() {
        if let fileURL = state.selectedSemanticNode?.fileURL ?? state.selectedNode?.url {
            NSWorkspace.shared.activateFileViewerSelecting([fileURL])
        }
    }

    private func openBackingFile() {
        if let fileURL = state.selectedSemanticNode?.fileURL ?? state.selectedNode?.url {
            NSWorkspace.shared.open(fileURL)
        }
    }

    @MainActor
    private func closeRepository() {
        state.closeWorkspace()
        showWelcomeWindow()
    }

    @MainActor
    private func showWelcomeWindow() {
        openWindow(id: welcomeWindowID)
        dismissWindow(id: workspaceWindowID)
    }
}

private struct WorkspaceToolbarSearchField: View {
    @Binding var text: String

    package var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            TextField("Search graph", text: $text)
                .textFieldStyle(.plain)
                .font(.callout)

            if text.isEmpty == false {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Clear search")
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .frame(width: 210)
        .background(.regularMaterial, in: Capsule())
        .overlay {
            Capsule()
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        }
    }
}

private struct WorkspaceToolbarTitle: View {
    let title: String
    let subtitle: String

    package var body: some View {
        VStack(spacing: 1) {
            Text(title)
                .font(.system(size: 15, weight: .black, design: .rounded))
                .tracking(0.15)

            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: 240)
    }
}

private struct DebugShortcutMonitorView: NSViewRepresentable {
    let onTrigger: () -> Void

    package func makeNSView(context: Context) -> DebugShortcutMonitorHostView {
        let view = DebugShortcutMonitorHostView()
        view.onTrigger = onTrigger
        return view
    }

    package func updateNSView(_ nsView: DebugShortcutMonitorHostView, context: Context) {
        nsView.onTrigger = onTrigger
    }
}

@MainActor
private final class DebugShortcutMonitorHostView: NSView {
    var onTrigger: (() -> Void)?

    private var eventMonitor: LocalEventMonitor?
    private var semicolonStreak = 0
    private var lastSemicolonAt: TimeInterval = 0

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            removeMonitorIfNeeded()
        } else {
            installMonitorIfNeeded()
        }
    }

    private func installMonitorIfNeeded() {
        guard eventMonitor == nil else {
            return
        }

        eventMonitor = LocalEventMonitor(matching: .keyDown) { [weak self] event in
            guard let self else {
                return event
            }

            guard self.window != nil, event.window === self.window else {
                return event
            }

            if self.window?.firstResponder is NSTextView {
                self.resetSemicolonStreak()
                return event
            }

            guard event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty else {
                self.resetSemicolonStreak()
                return event
            }

            guard event.charactersIgnoringModifiers == ";" else {
                self.resetSemicolonStreak()
                return event
            }

            let now = ProcessInfo.processInfo.systemUptime
            if now - self.lastSemicolonAt > 0.6 {
                self.semicolonStreak = 0
            }

            self.lastSemicolonAt = now
            self.semicolonStreak += 1

            if self.semicolonStreak >= 2 {
                self.resetSemicolonStreak()
                self.onTrigger?()
            }

            return nil
        }
    }

    private func removeMonitorIfNeeded() {
        guard let eventMonitor else {
            return
        }

        eventMonitor.remove()
        self.eventMonitor = nil
    }

    private func resetSemicolonStreak() {
        semicolonStreak = 0
        lastSemicolonAt = 0
    }
}

private struct DebugEdgeSheet: View {
    let state: WorkspaceState
    @Environment(\.dismiss) private var dismiss

    package var body: some View {
        @Bindable var state = state
        @Bindable var preferences = state.preferences

        NavigationStack {
            List {
                Section {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Debug Menu")
                                .font(.headline)

                            Text("Inspect graph diagnostics, tune rendering, and filter relationship families without leaving the workspace.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }

                        Spacer(minLength: 12)

                        Button {
                            dismiss()
                        } label: {
                            Label("Close", systemImage: "xmark")
                        }
                        .buttonStyle(.bordered)
                    }

                    HStack(spacing: 10) {
                        Button("Show All") {
                            state.setAllEdgeKindsVisible()
                        }

                        Button("Hide All") {
                            state.hideAllEdgeKinds()
                        }
                    }
                    .buttonStyle(.bordered)
                }

                Section("Diagnostics") {
                    Toggle("Show diagnostics overlay", isOn: $preferences.showsGraphStatusPanel)
                    Toggle("Show relationship key", isOn: $state.graphLegendVisible)
                    Toggle("Show toolbar search", isOn: $preferences.showsToolbarSearch)
                    Toggle("Show notebook composer", isOn: $preferences.showsAssistantComposer)
                }

                Section("Graph Tuning") {
                    DebugSliderRow(
                        title: "Graph Spread",
                        value: $preferences.graphSpreadScale,
                        range: 0.6...6.0,
                        step: 0.05,
                        valueLabel: "\(Int((preferences.graphSpreadScale * 100).rounded()))% spacing"
                    )

                    DebugSliderRow(
                        title: "Mind Map Spread",
                        value: $preferences.mindMapSpreadScale,
                        range: 0.8...12.0,
                        step: 0.05,
                        valueLabel: "\(Int((preferences.mindMapSpreadScale * 100).rounded()))% spacing"
                    )

                    DebugSliderRow(
                        title: "Card Size",
                        value: $preferences.graphCardScale,
                        range: 0.7...2.2,
                        step: 0.05,
                        valueLabel: "\(Int((preferences.graphCardScale * 100).rounded()))% size"
                    )
                }

                Section("Relationship Types") {
                    ForEach(SemanticEdgeKind.allCases, id: \.self) { kind in
                        Toggle(isOn: Binding(
                            get: { state.hiddenEdgeKinds.contains(kind) == false },
                            set: { isVisible in
                                let isCurrentlyVisible = state.hiddenEdgeKinds.contains(kind) == false
                                guard isVisible != isCurrentlyVisible else {
                                    return
                                }
                                state.toggleEdgeKindVisibility(kind)
                            }
                        )) {
                            DebugEdgeRow(kind: kind)
                        }
                        .toggleStyle(.switch)
                    }
                }
            }
            .navigationTitle("Debug Menu")
        }
        .frame(minWidth: 420, idealWidth: 520, minHeight: 420, idealHeight: 560)
    }
}

private struct DebugSliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let valueLabel: String

    package var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
            Slider(value: $value, in: range, step: step)
            Text(valueLabel)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

private struct DebugEdgeRow: View {
    let kind: SemanticEdgeKind

    package var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(kind.debugColor.opacity(0.16))
                    .frame(width: 30, height: 30)

                Image(systemName: kind.debugSymbolName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(kind.debugColor)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(kind.title)
                    .font(.body.weight(.medium))

                Text(kind.debugSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

private extension SemanticEdgeKind {
    var debugSymbolName: String {
        switch self {
        case .contains:
            return "folder"
        case .declares:
            return "text.badge.plus"
        case .hasMember:
            return "square.stack.3d.down.right"
        case .imports:
            return "square.and.arrow.down"
        case .usesType:
            return "arrow.triangle.branch"
        case .state:
            return "waveform.path.ecg"
        case .binding:
            return "link"
        case .protocolConformance:
            return "checkmark.seal"
        case .inheritsFrom:
            return "arrow.up.left.and.arrow.down.right"
        case .extends:
            return "point.3.connected.trianglepath.dotted"
        case .async:
            return "clock.arrow.trianglehead.counterclockwise.rotate.90"
        case .structural:
            return "square.split.2x2"
        }
    }

    var debugSubtitle: String {
        switch self {
        case .contains:
            return "Shows which folders and files contain this item."
        case .declares:
            return "Shows declarations defined inside a parent scope."
        case .hasMember:
            return "Shows properties and methods attached to a type."
        case .imports:
            return "Shows imported modules."
        case .usesType:
            return "Shows referenced types and dependencies."
        case .state:
            return "Shows state and observation relationships."
        case .binding:
            return "Shows bindings and value flow."
        case .protocolConformance:
            return "Shows protocol conformances."
        case .inheritsFrom:
            return "Shows inheritance."
        case .extends:
            return "Shows extensions and related code."
        case .async:
            return "Shows async and concurrency relationships."
        case .structural:
            return "Shows broader file and type grouping."
        }
    }

    var debugColor: Color {
        switch self {
        case .contains, .declares, .hasMember, .structural:
            return .gray
        case .imports:
            return .cyan
        case .usesType:
            return .indigo
        case .state:
            return .green
        case .binding:
            return .blue
        case .protocolConformance, .inheritsFrom, .extends:
            return .pink
        case .async:
            return .orange
        }
    }
}
