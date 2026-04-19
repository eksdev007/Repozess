import SwiftUI
import ReposesSemanticGraphModel
import ReposesShellSupport

package struct SettingsView: View {
    @Bindable var preferences: ReposesPreferences

    package init(preferences: ReposesPreferences) {
        self.preferences = preferences
    }

    package var body: some View {
        TabView {
            Form {
                Section("Window Style") {
                    Toggle("Use themed backgrounds instead of transparent glass", isOn: $preferences.usesThemeBackgrounds)

                    Picker("Theme", selection: $preferences.backgroundTheme) {
                        ForEach(AppTheme.allCases) { theme in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(theme.title)
                                Text(theme.subtitle)
                            }
                            .tag(theme)
                        }
                    }
                    .disabled(preferences.usesThemeBackgrounds == false)
                }

                Section("Preview") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(preferences.usesThemeBackgrounds ? "The selected theme replaces the current `NSVisualEffectView` window glass." : "Transparent macOS materials remain active until themed backgrounds are enabled.")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(.clear)
                            .overlay {
                                AppThemeSurface(
                                    configuration: preferences.themeConfiguration,
                                    role: .preview
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            }
                            .overlay(alignment: .topLeading) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(preferences.backgroundTheme.title)
                                        .font(.headline)
                                    Text(preferences.backgroundTheme.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(16)
                            }
                            .frame(height: 140)
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                            )
                            .opacity(preferences.usesThemeBackgrounds ? 1 : 0.72)
                    }
                }
            }
            .formStyle(.grouped)
            .padding(20)
            .tabItem {
                Label("Appearance", systemImage: "paintpalette")
            }

            Form {
                Toggle("Show canvas dot grid", isOn: $preferences.showsCanvasGrid)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Dot Density")
                    Slider(value: $preferences.canvasGridSpacing, in: 16...40, step: 2)
                    Text(gridDensityLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Dot Opacity")
                    Slider(value: $preferences.canvasGridMinorOpacity, in: 0.04...0.24, step: 0.01)
                    Text(opacityLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .padding(20)
            .tabItem {
                Label("Canvas", systemImage: "square.grid.3x3.topleft.filled")
            }

            Form {
                Toggle("Auto-open sidebar when opening a repository", isOn: $preferences.autoShowSidebarOnOpen)
                Toggle("Auto-open context panel when opening a repository", isOn: $preferences.autoShowInspectorOnOpen)

                Picker("Default graph mode", selection: $preferences.defaultGraphPresentationMode) {
                    ForEach(GraphPresentationMode.surfacedModes) { mode in
                        Text(mode.title)
                            .tag(mode)
                    }
                }

                Picker("Graph layout", selection: $preferences.defaultGraphLayoutStyle) {
                    ForEach(GraphLayoutStyle.allCases) { layoutStyle in
                        Text(layoutStyle.title)
                            .tag(layoutStyle)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Initial Graph Zoom")
                    Slider(value: $preferences.initialGraphZoom, in: 0.4...2.5, step: 0.05)
                    Text(initialGraphZoomLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Toggle("Show relationship key by default", isOn: $preferences.showsGraphLegend)
                Toggle("Show toolbar search", isOn: $preferences.showsToolbarSearch)
            }
            .formStyle(.grouped)
            .padding(20)
            .tabItem {
                Label("Workspace", systemImage: "sidebar.leading")
            }

            Form {
                Section("Diagnostics") {
                    Toggle("Use dogfood graph mode", isOn: $preferences.usesDogfoodGraphMode)
                    Toggle("Show diagnostics overlay", isOn: $preferences.showsGraphStatusPanel)
                    Toggle("Show relationship key by default", isOn: $preferences.showsGraphLegend)
                    Toggle("Show toolbar search", isOn: $preferences.showsToolbarSearch)
                    Toggle("Show notebook composer", isOn: $preferences.showsAssistantComposer)
                }

                Section("Graph Tuning") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Graph Spread")
                        Slider(value: $preferences.graphSpreadScale, in: 0.6...6.0, step: 0.05)
                        Text(graphSpreadLabel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Mind Map Spread")
                        Slider(value: $preferences.mindMapSpreadScale, in: 0.8...12.0, step: 0.05)
                        Text(mindMapSpreadLabel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Card Size")
                        Slider(value: $preferences.graphCardScale, in: 0.7...2.2, step: 0.05)
                        Text(cardSizeLabel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Xcode Theme") {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Grid Line Opacity")
                        Slider(value: $preferences.xcodeThemeGridLineOpacity, in: 0...1, step: 0.01)
                        Text(xcodeGridLineOpacityLabel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Grid Node Opacity")
                        Slider(value: $preferences.xcodeThemeNodeOpacity, in: 0...1, step: 0.01)
                        Text(xcodeNodeOpacityLabel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .formStyle(.grouped)
            .padding(20)
            .tabItem {
                Label("Debug", systemImage: "ladybug")
            }
        }
        .frame(width: 560, height: 420)
    }

    private var gridDensityLabel: String {
        "Spacing: \(Int(preferences.canvasGridSpacing.rounded())) pt"
    }

    private var opacityLabel: String {
        "Minor dots: \(Int((preferences.canvasGridMinorOpacity * 100).rounded()))% opacity"
    }

    private var initialGraphZoomLabel: String {
        "\(Int((preferences.initialGraphZoom * 100).rounded()))%"
    }

    private var graphSpreadLabel: String {
        "\(Int((preferences.graphSpreadScale * 100).rounded()))% spacing"
    }

    private var mindMapSpreadLabel: String {
        "\(Int((preferences.mindMapSpreadScale * 100).rounded()))% spacing"
    }

    private var cardSizeLabel: String {
        "\(Int((preferences.graphCardScale * 100).rounded()))% size"
    }

    private var xcodeGridLineOpacityLabel: String {
        "\(Int((preferences.xcodeThemeGridLineOpacity * 100).rounded()))% opacity"
    }

    private var xcodeNodeOpacityLabel: String {
        "\(Int((preferences.xcodeThemeNodeOpacity * 100).rounded()))% opacity"
    }
}
