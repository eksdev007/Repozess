import AppKit
import ReposesGeometry
import ReposesSemanticGraphModel
import ReposesScene
import ReposesShellSupport
import ReposesWorkspaceFeature
import SwiftUI
import UniformTypeIdentifiers

package struct GraphStageChrome: View {
    let workspaceTitle: String
    let scopeLabel: String?
    let lens: WorkspaceLens
    let presentationMode: GraphPresentationMode
    let layoutStyle: GraphLayoutStyle
    let overviewOverlayCandidates: [WorkspaceLens]
    let overviewOverlayLenses: Set<WorkspaceLens>
    let selectedNode: SemanticNode?
    let expandedBranchCount: Int
    let searchQuery: String
    let visibleNodeCount: Int
    let visibleEdgeCount: Int
    let totalNodeCount: Int
    let zoomScale: CGFloat
    let minimapScene: SemanticCanvasScene?
    let viewport: CanvasViewport
    let floors: [FloorRecord]
    let activeFloorID: String
    let floorOverviewVisible: Bool
    let hiddenEdgeKinds: Set<SemanticEdgeKind>
    let showsStatusPanel: Bool
    let workspaceDiagnostics: WorkspaceDiagnostics
    @Binding var showsLegend: Bool
    let onFit: () -> Void
    let onZoomIn: () -> Void
    let onZoomOut: () -> Void
    let onToggleEdgeKind: (SemanticEdgeKind) -> Void
    let onShowAllEdgeKinds: () -> Void
    let onToggleOverviewOverlay: (WorkspaceLens) -> Void
    let onToggleFloorOverview: () -> Void
    let onSelectFloor: (String) -> Void
    let onDeleteFloor: (String) -> Void
    let onCreateFloor: () -> Void
    let onMinimapNavigate: (CGPoint) -> Void

    @State private var statusPinned = false
    @State private var statusHovered = false
    @State private var minimapPresented = false

    package var body: some View {
        StageGlassContainer {
            Color.clear
                .overlay(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 10) {
                        focusTrail

                        if showsStatusPanel {
                            diagnosticsHUD
                        }
                    }
                    .padding(16)
                }
                .overlay(alignment: .bottomLeading) {
                    if #available(macOS 26.0, *) {
                        zoomControls
                            .padding(.leading, 10)
                            .padding(.bottom, 10)
                    } else {
                        zoomControls
                            .padding(.leading, 14)
                            .padding(.bottom, 14)
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    trailingCluster
                        .padding(16)
                }
        }
        .onChange(of: minimapAvailable) { _, isAvailable in
            if isAvailable == false {
                minimapPresented = false
            }
        }
        .animation(.easeOut(duration: 0.16), value: statusHovered)
        .animation(.easeOut(duration: 0.16), value: statusPinned)
        .animation(.easeOut(duration: 0.16), value: showsLegend)
    }

    private var minimapAvailable: Bool {
        guard let minimapScene else {
            return false
        }
        return minimapWorldBounds(for: minimapScene, viewport: viewport) != nil
    }

    private var statusExpanded: Bool {
        statusHovered || statusPinned
    }

    private var focusTrail: some View {
        HStack(spacing: 8) {
            focusTrailItem(workspaceTitle, emphasis: .primary)
            focusTrailSeparator
            focusTrailItem(scopeLabel ?? lens.title, emphasis: .secondary)

            if let selectedNode {
                focusTrailSeparator
                focusTrailItem(selectedNode.title, emphasis: .secondary)
            }
        }
        .lineLimit(1)
        .modifier(StageSurface(cornerRadius: 14, padding: 10))
    }

    private func focusTrailItem(_ label: String, emphasis: Color) -> some View {
        Text(label)
            .font(.caption.weight(.semibold))
            .foregroundStyle(emphasis)
            .lineLimit(1)
    }

    private var focusTrailSeparator: some View {
        Image(systemName: "chevron.right")
            .font(.caption2.weight(.bold))
            .foregroundStyle(.tertiary)
    }

    private var diagnosticsHUD: some View {
        Button {
            statusPinned.toggle()
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    Label("Diagnostics", systemImage: "waveform.path.ecg")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)

                    Spacer(minLength: 8)

                    Text(presentationMode.shortTitle)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)

                    Text(layoutStyle.shortTitle)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)

                    Text("\(visibleNodeCount)")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                }

                if statusExpanded {
                    VStack(alignment: .leading, spacing: 6) {
                        statusDetailRow(title: "Focus", value: selectedNode?.title ?? "Repository overview")
                        statusDetailRow(title: "Visible", value: "\(visibleNodeCount) of \(totalNodeCount) items")
                        statusDetailRow(title: "Links", value: "\(visibleEdgeCount) active relationships")
                        statusDetailRow(title: "Branches", value: "\(expandedBranchCount)")
                        statusDetailRow(title: "Cache", value: workspaceDiagnostics.load.cacheStatus.rawValue.capitalized)

                        if let cachedApply = workspaceDiagnostics.load.cachedApplyMilliseconds {
                            statusDetailRow(title: "Cached Open", value: timingLabel(cachedApply))
                        }
                        if let freshIndex = workspaceDiagnostics.load.freshIndexMilliseconds {
                            statusDetailRow(title: "Fresh Index", value: timingLabel(freshIndex))
                        }
                        if let graphBuild = workspaceDiagnostics.graph.semanticGraphMilliseconds {
                            statusDetailRow(title: "Graph", value: timingLabel(graphBuild, suffix: workspaceDiagnostics.graph.semanticGraphCacheHit ? "hit" : "build"))
                        }
                        if let projectionBuild = workspaceDiagnostics.graph.graphProjectionMilliseconds {
                            statusDetailRow(title: "Projection", value: timingLabel(projectionBuild, suffix: workspaceDiagnostics.graph.graphProjectionCacheHit ? "hit" : "build"))
                        }
                        if let sceneBuild = workspaceDiagnostics.graph.canvasSceneMilliseconds {
                            statusDetailRow(title: "Scene", value: timingLabel(sceneBuild, suffix: workspaceDiagnostics.graph.canvasSceneCacheHit ? "hit" : "build"))
                        }

                        if searchQuery.isEmpty == false {
                            statusDetailRow(title: "Search", value: searchQuery)
                        }

                        if workspaceDiagnostics.issues.isEmpty == false {
                            issueSection
                        }

                        if lens == .overview && presentationMode != .simple {
                            overviewOverlaySection
                        }
                    }
                }
            }
            .frame(maxWidth: statusExpanded ? 320 : 240, alignment: .leading)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            statusHovered = hovering
        }
        .modifier(StageSurface(cornerRadius: statusExpanded ? 18 : 16, padding: 14))
    }

    private func statusDetailRow(title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .tracking(0.6)
                .foregroundStyle(.tertiary)

            Spacer(minLength: 8)

            Text(value)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private var issueSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("STATUS")
                .font(.caption2.weight(.semibold))
                .tracking(0.6)
                .foregroundStyle(.tertiary)

            ForEach(workspaceDiagnostics.issues) { issue in
                VStack(alignment: .leading, spacing: 3) {
                    Text(issue.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(issueColor(for: issue.severity))
                    Text(issue.message)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.top, 4)
    }

    private func timingLabel(_ milliseconds: Double, suffix: String? = nil) -> String {
        let base = String(format: "%.1f ms", milliseconds)
        guard let suffix else {
            return base
        }
        return "\(base) \(suffix)"
    }

    private func issueColor(for severity: WorkspaceIssueSeverity) -> Color {
        switch severity {
        case .info:
            return .secondary
        case .warning:
            return .yellow
        case .error:
            return .red
        }
    }

    @ViewBuilder
    private var overviewOverlaySection: some View {
        if overviewOverlayCandidates.isEmpty == false {
            VStack(alignment: .leading, spacing: 8) {
                Text("ADDITIONAL VIEWS")
                    .font(.caption2.weight(.semibold))
                    .tracking(0.6)
                    .foregroundStyle(.tertiary)

                FlexibleTagWrap(spacing: 8, rowSpacing: 8) {
                    ForEach(overviewOverlayCandidates) { overlayLens in
                        overviewOverlayButton(for: overlayLens)
                    }
                }
            }
            .padding(.top, 4)
        }
    }

    private func overviewOverlayButton(for overlayLens: WorkspaceLens) -> some View {
        let isSelected = overviewOverlayLenses.contains(overlayLens)
        return Button {
            onToggleOverviewOverlay(overlayLens)
        } label: {
            Label(overlayLens.shortTitle, systemImage: overlayLens.symbolName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isSelected ? Color.accentColor : Color.primary.opacity(0.06))
                )
        }
        .buttonStyle(.plain)
    }

    private var zoomControls: some View {
        HStack(spacing: 0) {
            controlButton(systemImage: "arrow.up.left.and.arrow.down.right", helpText: "Fit graph to viewport") {
                onFit()
            }
        }
    }

    private func controlButton(
        systemImage: String,
        helpText: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .frame(width: 18, height: 18)
            .font(.caption.weight(.semibold))
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .help(helpText)
        .accessibilityLabel(helpText)
    }

    private var legendCluster: some View {
        VStack(alignment: .trailing, spacing: 10) {
            if showsLegend {
                GraphLegendPanel(showsLegend: $showsLegend)
                    .frame(width: 220)
            }
        }
    }

    private var trailingCluster: some View {
        VStack(alignment: .trailing, spacing: 10) {
            legendCluster
            RelationshipFilterStrip(
                hiddenEdgeKinds: hiddenEdgeKinds,
                onToggleEdgeKind: onToggleEdgeKind,
                onShowAll: onShowAllEdgeKinds
            )
            if minimapPresented, minimapAvailable {
                CanvasMinimapPanel(
                    scene: minimapScene,
                    viewport: viewport,
                    layoutStyle: layoutStyle,
                    onNavigate: onMinimapNavigate
                )
                .frame(
                    width: CanvasMinimapPanel.Layout.defaultSize.width,
                    height: CanvasMinimapPanel.Layout.defaultSize.height
                )
                .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .bottomTrailing)))
            }
            FloorSwitcherCluster(
                floors: floors,
                activeFloorID: activeFloorID,
                isExpanded: floorOverviewVisible,
                minimapPresented: minimapPresented,
                minimapAvailable: minimapAvailable,
                visibleNodeCount: visibleNodeCount,
                totalNodeCount: totalNodeCount,
                onToggleExpanded: onToggleFloorOverview,
                onToggleMinimap: {
                    guard minimapAvailable else {
                        return
                    }
                    withAnimation(.easeOut(duration: 0.16)) {
                        minimapPresented.toggle()
                    }
                },
                onSelectFloor: onSelectFloor,
                onDeleteFloor: onDeleteFloor,
                onCreateFloor: onCreateFloor,
                zoomScale: zoomScale,
                onZoomIn: onZoomIn,
                onZoomOut: onZoomOut
            )
        }
    }
}

private struct FloorSwitcherCluster: View {
    let floors: [FloorRecord]
    let activeFloorID: String
    let isExpanded: Bool
    let minimapPresented: Bool
    let minimapAvailable: Bool
    let visibleNodeCount: Int
    let totalNodeCount: Int
    let onToggleExpanded: () -> Void
    let onToggleMinimap: () -> Void
    let onSelectFloor: (String) -> Void
    let onDeleteFloor: (String) -> Void
    let onCreateFloor: () -> Void
    let zoomScale: CGFloat
    let onZoomIn: () -> Void
    let onZoomOut: () -> Void

    package var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            if isExpanded {
                Button {
                    onCreateFloor()
                } label: {
                    Label("New Floor", systemImage: "plus")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Create a new floor")

                ForEach(displayedFloors, id: \.id) { floor in
                    floorButton(for: floor)
                }
            }

            HStack(spacing: 8) {
                Button {
                    onToggleExpanded()
                } label: {
                    Label("Semantic Floors", systemImage: "square.stack.3d.down.right")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(isExpanded ? "Hide floor list" : "Show floor list")
                .accessibilityLabel(isExpanded ? "Hide floors" : "Show floors")

                Text("\(floors.count)")
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Total floors")
                    .accessibilityValue("\(floors.count)")
            }

            Text(floorRelevanceText)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .accessibilityLabel("Floor relevance")
                .accessibilityValue(floorRelevanceText)

            HStack(spacing: 8) {
                let minimapButton = Button(action: onToggleMinimap) {
                    Label("Minimap", systemImage: minimapPresented ? "map.fill" : "map")
                        .labelStyle(.iconOnly)
                }
                if minimapPresented {
                    minimapButton
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .help("Hide minimap")
                        .accessibilityLabel("Hide minimap")
                } else {
                    minimapButton
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help(minimapAvailable ? "Show minimap" : "Minimap is available when the graph canvas is visible")
                        .accessibilityLabel("Show minimap")
                        .disabled(minimapAvailable == false)
                }

                ControlGroup {
                    Button(action: onZoomOut) {
                        Image(systemName: "minus")
                    }
                    .help("Zoom out")
                    .accessibilityLabel("Zoom out")

                    Button(action: onZoomIn) {
                        Image(systemName: "plus")
                    }
                    .help("Zoom in")
                    .accessibilityLabel("Zoom in")
                }
                .controlSize(.small)

                Text(zoomText)
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Current zoom")
                    .accessibilityValue(zoomText)
            }
        }
        .modifier(StageSurface(cornerRadius: 14, padding: 10))
        .animation(.easeOut(duration: 0.18), value: isExpanded)
    }

    private var displayedFloors: [FloorRecord] {
        floors.sorted(by: { $0.order > $1.order })
    }

    private var zoomText: String {
        "\(Int((zoomScale * 100).rounded()))%"
    }

    private var floorRelevanceText: String {
        guard totalNodeCount > 0 else {
            return "No symbols"
        }
        return "\(visibleNodeCount) of \(totalNodeCount) visible"
    }

    @ViewBuilder
    private func floorButton(for floor: FloorRecord) -> some View {
        let isActive = floor.id == activeFloorID
        let floorColor = floorTint(for: floor)
        HStack(spacing: 6) {
            Button {
                onSelectFloor(floor.id)
            } label: {
                Label(floor.name, systemImage: isActive ? "checkmark.circle.fill" : "circle.fill")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
            .buttonStyle(.plain)
            .help("Switch to \(floor.name)")
            .accessibilityLabel("Switch to \(floor.name)")

            if floors.count > 1 {
                Button {
                    onDeleteFloor(floor.id)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .frame(width: 14, height: 14)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(isActive ? Color.white.opacity(0.92) : .secondary)
                .help("Delete \(floor.name)")
                .accessibilityLabel("Delete \(floor.name)")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background {
            Capsule(style: .continuous)
                .fill(isActive ? floorColor : Color.white.opacity(0.08))
        }
        .overlay {
            Capsule(style: .continuous)
                .strokeBorder(
                    isActive ? floorColor.opacity(0.4) : Color.white.opacity(0.08),
                    lineWidth: 1
                )
        }
        .foregroundStyle(isActive ? Color.white : .primary)
    }

    private func floorTint(for floor: FloorRecord) -> Color {
        let palette: [Color] = [
            .blue,
            .mint,
            .cyan,
            .teal,
            .indigo,
            .green
        ]
        let seed = "\(floor.id)|\(floor.name)"
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in seed.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return palette[Int(hash % UInt64(palette.count))]
    }
}

private struct RelationshipFilterStrip: View {
    let hiddenEdgeKinds: Set<SemanticEdgeKind>
    let onToggleEdgeKind: (SemanticEdgeKind) -> Void
    let onShowAll: () -> Void

    private let primaryKinds: [SemanticEdgeKind] = [
        .state,
        .binding,
        .async,
        .protocolConformance,
        .usesType,
        .structural
    ]

    package var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            HStack(spacing: 6) {
                ForEach(primaryKinds, id: \.self) { kind in
                    filterButton(for: kind)
                }

                if hiddenEdgeKinds.isEmpty == false {
                    Button("All", action: onShowAll)
                        .font(.caption2.weight(.semibold))
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .help("Show all relationship types")
                }
            }
        }
        .modifier(StageSurface(cornerRadius: 14, padding: 8))
    }

    private func filterButton(for kind: SemanticEdgeKind) -> some View {
        let isVisible = hiddenEdgeKinds.contains(kind) == false
        return Button {
            onToggleEdgeKind(kind)
        } label: {
            Label(kind.title, systemImage: kind.filterSymbolName)
                .labelStyle(.iconOnly)
                .font(.caption.weight(.semibold))
                .frame(width: 22, height: 22)
                .foregroundStyle(isVisible ? kind.filterColor : .secondary)
                .opacity(isVisible ? 1 : 0.42)
        }
        .buttonStyle(.plain)
        .help("\(isVisible ? "Hide" : "Show") \(kind.title) relationships")
        .accessibilityLabel("\(isVisible ? "Hide" : "Show") \(kind.title) relationships")
    }
}

private struct CanvasMinimapPanel: View {
    enum Layout {
        static let defaultSize = CGSize(width: 218, height: 156)
        static let cornerRadius: CGFloat = 13
        static let contentInset: CGFloat = 8
        static let shareButtonInset: CGFloat = 8
    }

    let scene: SemanticCanvasScene?
    let viewport: CanvasViewport
    let layoutStyle: GraphLayoutStyle
    let onNavigate: (CGPoint) -> Void

    private var canExport: Bool {
        guard let scene else {
            return false
        }
        return minimapWorldBounds(for: scene, viewport: viewport) != nil
    }

    package var body: some View {
        GeometryReader { proxy in
            ZStack {
                WindowDragBlocker()

                VisualEffectGlassBackground(material: .hudWindow, blendingMode: .behindWindow)
                    .clipShape(RoundedRectangle(cornerRadius: Layout.cornerRadius, style: .continuous))

                CanvasMinimapPanelBackground()
                    .clipShape(RoundedRectangle(cornerRadius: Layout.cornerRadius, style: .continuous))

                CanvasMinimapContent(
                    scene: scene,
                    viewport: viewport,
                    layoutStyle: layoutStyle,
                    onNavigate: onNavigate
                )
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: Layout.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Layout.cornerRadius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
        .overlay(alignment: .bottomTrailing) {
            Button(action: exportMinimapPNG) {
                Image(systemName: "square.and.arrow.up")
                    .font(.caption.weight(.semibold))
                    .frame(width: 28, height: 28)
                    .background(.regularMaterial, in: Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
                    )
            }
            .buttonStyle(.plain)
            .help("Export minimap as PNG")
            .accessibilityLabel("Export minimap as PNG")
            .disabled(canExport == false)
            .padding(Layout.shareButtonInset)
        }
        .shadow(color: .black.opacity(0.22), radius: 14, y: 8)
    }

    @MainActor
    private func exportMinimapPNG() {
        guard let scene, minimapWorldBounds(for: scene, viewport: viewport) != nil else {
            return
        }

        let exportView = CanvasMinimapExportSurface(
            scene: scene,
            viewport: viewport,
            layoutStyle: layoutStyle
        )
            .frame(width: Layout.defaultSize.width, height: Layout.defaultSize.height)

        let renderer = ImageRenderer(content: exportView)
        renderer.scale = NSScreen.main?.backingScaleFactor ?? 2

        guard
            let image = renderer.nsImage,
            let tiffData = image.tiffRepresentation,
            let rep = NSBitmapImageRep(data: tiffData),
            let pngData = rep.representation(using: .png, properties: [:])
        else {
            let error = NSError(
                domain: "ReposesShell.GraphChromeOverlays",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Failed to render the minimap image for export."]
            )
            NSAlert(error: error).runModal()
            return
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.nameFieldStringValue = "graph-minimap.png"
        panel.title = "Export Minimap as PNG"
        panel.prompt = "Export"

        guard panel.runModal() == .OK, let url = panel.url else {
            return
        }

        do {
            try pngData.write(to: url, options: .atomic)
        } catch {
            NSAlert(error: error).runModal()
        }
    }

}

private extension SemanticEdgeKind {
    var filterSymbolName: String {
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
            return "arrow.up"
        case .extends:
            return "point.3.connected.trianglepath.dotted"
        case .async:
            return "clock.arrow.trianglehead.counterclockwise.rotate.90"
        case .structural:
            return "square.split.2x2"
        }
    }

    var filterColor: Color {
        switch self {
        case .state, .binding:
            return .green
        case .async:
            return .orange
        case .protocolConformance, .inheritsFrom, .extends:
            return .purple
        case .usesType, .imports:
            return .blue
        case .contains, .declares, .hasMember, .structural:
            return .secondary
        }
    }
}

private struct CanvasMinimapContent: View {
    let scene: SemanticCanvasScene?
    let viewport: CanvasViewport
    let layoutStyle: GraphLayoutStyle
    let onNavigate: ((CGPoint) -> Void)?
    var showsViewportFrame: Bool = true

    package var body: some View {
        GeometryReader { proxy in
            if let scene, let worldBounds = minimapWorldBounds(for: scene, viewport: viewport) {
                let mapRect = CGRect(origin: .zero, size: proxy.size)
                let drawableRect = mapRect.insetBy(
                    dx: CanvasMinimapPanel.Layout.contentInset,
                    dy: CanvasMinimapPanel.Layout.contentInset
                )
                let transform = minimapTransform(
                    worldBounds: worldBounds,
                    targetRect: drawableRect,
                    layoutStyle: layoutStyle
                )

                Canvas { context, _ in
                    var edgePath = Path()
                    for edge in scene.edges {
                        edgePath.move(to: minimapPoint(edge.start, transform: transform))
                        edgePath.addQuadCurve(
                            to: minimapPoint(edge.end, transform: transform),
                            control: minimapPoint(edge.control, transform: transform)
                        )
                    }
                    context.stroke(edgePath, with: .color(Color.white.opacity(0.22)), lineWidth: 1)

                    for node in scene.nodes {
                        let rect = minimapRect(node.worldRect, transform: transform)
                        let shape = RoundedRectangle(cornerRadius: 1.8, style: .continuous).path(in: rect)
                        context.fill(shape, with: .color(Color.white.opacity(node.emphasis == .focus ? 0.58 : 0.34)))
                    }

                    if showsViewportFrame {
                        let viewportRect = minimapViewportRect(
                            viewport.worldVisibleRect() ?? .zero,
                            transform: transform
                        )
                        let viewportPath = RoundedRectangle(cornerRadius: 2.2, style: .continuous).path(in: viewportRect)
                        context.stroke(viewportPath, with: .color(Color.accentColor.opacity(0.98)), lineWidth: 1.6)
                        context.fill(viewportPath, with: .color(Color.accentColor.opacity(0.12)))
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard let onNavigate else {
                                return
                            }
                            let worldPoint = worldPointForMinimapLocation(
                                value.location,
                                transform: transform
                            )
                            onNavigate(worldPoint)
                        }
                )
            } else {
                VStack(spacing: 4) {
                    Image(systemName: "map")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Minimap unavailable")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

private struct CanvasMinimapExportSurface: View {
    let scene: SemanticCanvasScene
    let viewport: CanvasViewport
    let layoutStyle: GraphLayoutStyle

    package var body: some View {
        ZStack {
            CanvasMinimapPanelBackground()
            CanvasMinimapContent(
                scene: scene,
                viewport: viewport,
                layoutStyle: layoutStyle,
                onNavigate: nil,
                showsViewportFrame: false
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: CanvasMinimapPanel.Layout.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CanvasMinimapPanel.Layout.cornerRadius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        )
    }
}

private struct CanvasMinimapPanelBackground: View {
    package var body: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.34, green: 0.42, blue: 0.72),
                        Color(red: 0.28, green: 0.36, blue: 0.66)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                RadialGradient(
                    colors: [
                        Color.white.opacity(0.08),
                        Color.clear
                    ],
                    center: UnitPoint(x: 0.22, y: 0.18),
                    startRadius: 6,
                    endRadius: 180
                )
            )
            .overlay(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.03),
                        Color.clear,
                        Color.black.opacity(0.08)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
    }
}

private func minimapWorldBounds(for scene: SemanticCanvasScene, viewport: CanvasViewport) -> CGRect? {
    let sceneBounds = scene.nodeWorldBounds ?? scene.worldBounds
    let viewportBounds = viewport.worldVisibleRect()
    let combined: CGRect?
    switch (sceneBounds, viewportBounds) {
    case let (lhs?, rhs?):
        combined = lhs.union(rhs)
    case let (lhs?, nil):
        combined = lhs
    case let (nil, rhs?):
        combined = rhs
    default:
        combined = nil
    }
    guard var combined else { return nil }
    if combined.width < 1 { combined.size.width = 1 }
    if combined.height < 1 { combined.size.height = 1 }
    return combined.insetBy(dx: -80, dy: -64)
}

private func minimapTransform(
    worldBounds: CGRect,
    targetRect: CGRect,
    layoutStyle: GraphLayoutStyle
) -> (
    scale: CGFloat,
    x: CGFloat,
    y: CGFloat,
    yCompression: CGFloat,
    minX: CGFloat,
    minY: CGFloat,
    maxX: CGFloat,
    maxY: CGFloat
) {
    let sx = targetRect.width / max(worldBounds.width, 1)
    let yCompression = minimapDepthCompression(for: layoutStyle)
    let compressedHeight = max(worldBounds.height * yCompression, 1)
    let sy = targetRect.height / compressedHeight
    let scale = min(sx, sy)
    let fittedWidth = worldBounds.width * scale
    let fittedHeight = compressedHeight * scale
    let x = targetRect.minX + ((targetRect.width - fittedWidth) * 0.5)
    let y = targetRect.minY + ((targetRect.height - fittedHeight) * 0.5)
    return (
        scale: scale,
        x: x,
        y: y,
        yCompression: yCompression,
        minX: worldBounds.minX,
        minY: worldBounds.minY,
        maxX: x + fittedWidth,
        maxY: y + fittedHeight
    )
}

private func minimapPoint(
    _ world: CGPoint,
    transform: (
        scale: CGFloat,
        x: CGFloat,
        y: CGFloat,
        yCompression: CGFloat,
        minX: CGFloat,
        minY: CGFloat,
        maxX: CGFloat,
        maxY: CGFloat
    )
) -> CGPoint {
    CGPoint(
        x: transform.x + ((world.x - transform.minX) * transform.scale),
        y: transform.y + ((world.y - transform.minY) * transform.yCompression * transform.scale)
    )
}

private func minimapRect(
    _ world: CGRect,
    transform: (
        scale: CGFloat,
        x: CGFloat,
        y: CGFloat,
        yCompression: CGFloat,
        minX: CGFloat,
        minY: CGFloat,
        maxX: CGFloat,
        maxY: CGFloat
    )
) -> CGRect {
    CGRect(
        x: transform.x + ((world.minX - transform.minX) * transform.scale),
        y: transform.y + ((world.minY - transform.minY) * transform.yCompression * transform.scale),
        width: max(world.width * transform.scale, 1.2),
        height: max(world.height * transform.yCompression * transform.scale, 1.2)
    )
}

private func minimapViewportRect(
    _ world: CGRect,
    transform: (
        scale: CGFloat,
        x: CGFloat,
        y: CGFloat,
        yCompression: CGFloat,
        minX: CGFloat,
        minY: CGFloat,
        maxX: CGFloat,
        maxY: CGFloat
    )
) -> CGRect {
    guard world.isEmpty == false, world.isNull == false else {
        return .zero
    }

    let raw = minimapRect(world, transform: transform)
    let minSize = CGSize(width: 12, height: 10)
    let width = max(raw.width, minSize.width)
    let height = max(raw.height, minSize.height)

    return CGRect(
        x: raw.midX - (width / 2),
        y: raw.midY - (height / 2),
        width: width,
        height: height
    )
}

private func worldPointForMinimapLocation(
    _ location: CGPoint,
    transform: (
        scale: CGFloat,
        x: CGFloat,
        y: CGFloat,
        yCompression: CGFloat,
        minX: CGFloat,
        minY: CGFloat,
        maxX: CGFloat,
        maxY: CGFloat
    )
) -> CGPoint {
    let px = min(max(location.x, transform.x), transform.maxX)
    let py = min(max(location.y, transform.y), transform.maxY)
    return CGPoint(
        x: ((px - transform.x) / transform.scale) + transform.minX,
        y: ((py - transform.y) / (transform.scale * transform.yCompression)) + transform.minY
    )
}

private func minimapDepthCompression(for layoutStyle: GraphLayoutStyle) -> CGFloat {
    switch layoutStyle {
    case .topDown:
        return 0.72
    case .mindMap:
        return 1
    }
}

private struct WindowDragBlocker: NSViewRepresentable {
    package func makeNSView(context: Context) -> NSView {
        DragBlockingView()
    }

    package func updateNSView(_ nsView: NSView, context: Context) {}

    private final class DragBlockingView: NSView {
        override var mouseDownCanMoveWindow: Bool {
            false
        }
    }
}

private struct VisualEffectGlassBackground: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    package func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .followsWindowActiveState
        view.isEmphasized = false
        return view
    }

    package func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = .followsWindowActiveState
        nsView.isEmphasized = false
    }
}


private struct FlexibleTagWrap: Layout {
    let spacing: CGFloat
    let rowSpacing: CGFloat

    init(spacing: CGFloat = 8, rowSpacing: CGFloat = 8) {
        self.spacing = spacing
        self.rowSpacing = rowSpacing
    }

    package func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .greatestFiniteMagnitude
        var currentX: CGFloat = 0
        var currentRowHeight: CGFloat = 0
        var totalHeight: CGFloat = 0
        var maxRowWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX > 0, currentX + size.width > maxWidth {
                totalHeight += currentRowHeight + rowSpacing
                maxRowWidth = max(maxRowWidth, currentX - spacing)
                currentX = 0
                currentRowHeight = 0
            }

            currentX += size.width + spacing
            currentRowHeight = max(currentRowHeight, size.height)
        }

        if currentRowHeight > 0 {
            totalHeight += currentRowHeight
            maxRowWidth = max(maxRowWidth, currentX - spacing)
        }

        return CGSize(width: min(maxWidth, maxRowWidth), height: totalHeight)
    }

    package func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var origin = CGPoint(x: bounds.minX, y: bounds.minY)
        var currentRowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if origin.x > bounds.minX, origin.x + size.width > bounds.maxX {
                origin.x = bounds.minX
                origin.y += currentRowHeight + rowSpacing
                currentRowHeight = 0
            }

            subview.place(
                at: origin,
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )
            origin.x += size.width + spacing
            currentRowHeight = max(currentRowHeight, size.height)
        }
    }
}

private struct GraphLegendPanel: View {
    @Binding var showsLegend: Bool

    package var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Relationship Key")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                Spacer(minLength: 8)

                Button {
                    showsLegend = false
                } label: {
                    Image(systemName: "pin.slash")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .help("Hide relationship key")
            }

            legendRows
        }
    }

    private var legendRows: some View {
        VStack(alignment: .leading, spacing: 8) {
            LegendRow(title: "State", color: .green)
            LegendRow(title: "Binding", color: .blue)
            LegendRow(title: "Protocol", color: .pink)
            LegendRow(title: "Async", color: .orange)
            LegendRow(title: "Structural", color: .gray)
        }
    }
}

private struct LegendRow: View {
    let title: String
    let color: Color

    package var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 10, height: 10)

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

private struct StageGlassContainer<Content: View>: View {
    @ViewBuilder var content: Content

    package var body: some View {
        if #available(macOS 26.0, *) {
            content
        } else {
            content
        }
    }
}

private struct StageSurface: ViewModifier {
    let cornerRadius: CGFloat
    let padding: CGFloat

    package func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        content
            .padding(padding)
            .background {
                if #available(macOS 26.0, *) {
                    shape
                        .fill(.clear)
                } else {
                    shape
                        .fill(.regularMaterial)
                }
            }
            .overlay {
                shape
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.8)
            }
            .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
    }
}
