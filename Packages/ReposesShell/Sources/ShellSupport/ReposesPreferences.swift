import Foundation
import Observation
import ReposesSemanticGraphModel

@MainActor
@Observable
public final class ReposesPreferences {
    private enum Keys {
        static let usesThemeBackgrounds = "\(AppBrand.defaultsPrefix).usesThemeBackgrounds"
        static let backgroundTheme = "\(AppBrand.defaultsPrefix).backgroundTheme"
        static let xcodeThemeGridLineOpacity = "\(AppBrand.defaultsPrefix).xcodeThemeGridLineOpacity"
        static let xcodeThemeNodeOpacity = "\(AppBrand.defaultsPrefix).xcodeThemeNodeOpacity"
        static let showsCanvasGrid = "\(AppBrand.defaultsPrefix).showsCanvasGrid"
        static let canvasGridSpacing = "\(AppBrand.defaultsPrefix).canvasGridSpacing"
        static let canvasGridMinorOpacity = "\(AppBrand.defaultsPrefix).canvasGridMinorOpacity"
        static let initialGraphZoom = "\(AppBrand.defaultsPrefix).initialGraphZoom"
        static let autoShowSidebarOnOpen = "\(AppBrand.defaultsPrefix).autoShowSidebarOnOpen"
        static let autoShowInspectorOnOpen = "\(AppBrand.defaultsPrefix).autoShowInspectorOnOpen"
        static let defaultGraphPresentationMode = "\(AppBrand.defaultsPrefix).defaultGraphPresentationMode"
        static let defaultGraphLayoutStyle = "\(AppBrand.defaultsPrefix).defaultGraphLayoutStyle"
        static let showsGraphLegend = "\(AppBrand.defaultsPrefix).showsGraphLegend"
        static let showsGraphStatusPanel = "\(AppBrand.defaultsPrefix).showsGraphStatusPanel"
        static let graphSpreadScale = "\(AppBrand.defaultsPrefix).graphSpreadScale"
        static let mindMapSpreadScale = "\(AppBrand.defaultsPrefix).mindMapSpreadScale"
        static let graphCardScale = "\(AppBrand.defaultsPrefix).graphCardScale"
        static let showsAssistantComposer = "\(AppBrand.defaultsPrefix).showsAssistantComposer"
        static let showsToolbarSearch = "\(AppBrand.defaultsPrefix).showsToolbarSearch"
        static let usesDogfoodGraphMode = "\(AppBrand.defaultsPrefix).usesDogfoodGraphMode"
    }

    public var showsCanvasGrid: Bool {
        didSet { userDefaults.set(showsCanvasGrid, forKey: Keys.showsCanvasGrid) }
    }

    public var usesThemeBackgrounds: Bool {
        didSet { userDefaults.set(usesThemeBackgrounds, forKey: Keys.usesThemeBackgrounds) }
    }

    public var backgroundTheme: AppTheme {
        didSet { userDefaults.set(backgroundTheme.rawValue, forKey: Keys.backgroundTheme) }
    }

    public var xcodeThemeGridLineOpacity: Double {
        didSet {
            let clamped = Self.clampUnitInterval(xcodeThemeGridLineOpacity)
            if xcodeThemeGridLineOpacity != clamped {
                xcodeThemeGridLineOpacity = clamped
                return
            }
            userDefaults.set(xcodeThemeGridLineOpacity, forKey: Keys.xcodeThemeGridLineOpacity)
        }
    }

    public var xcodeThemeNodeOpacity: Double {
        didSet {
            let clamped = Self.clampUnitInterval(xcodeThemeNodeOpacity)
            if xcodeThemeNodeOpacity != clamped {
                xcodeThemeNodeOpacity = clamped
                return
            }
            userDefaults.set(xcodeThemeNodeOpacity, forKey: Keys.xcodeThemeNodeOpacity)
        }
    }

    public var activeThemeConfiguration: AppThemeConfiguration? {
        guard usesThemeBackgrounds else {
            return nil
        }
        return themeConfiguration
    }

    public var themeConfiguration: AppThemeConfiguration {
        AppThemeConfiguration(
            theme: backgroundTheme,
            xcodeGridLineOpacity: xcodeThemeGridLineOpacity,
            xcodeNodeOpacity: xcodeThemeNodeOpacity
        )
    }

    public var canvasGridSpacing: Double {
        didSet { userDefaults.set(canvasGridSpacing, forKey: Keys.canvasGridSpacing) }
    }

    public var canvasGridMinorOpacity: Double {
        didSet { userDefaults.set(canvasGridMinorOpacity, forKey: Keys.canvasGridMinorOpacity) }
    }

    public var initialGraphZoom: Double {
        didSet {
            let clamped = Self.clampInitialGraphZoom(initialGraphZoom)
            if initialGraphZoom != clamped {
                initialGraphZoom = clamped
                return
            }

            userDefaults.set(initialGraphZoom, forKey: Keys.initialGraphZoom)
        }
    }

    public var autoShowSidebarOnOpen: Bool {
        didSet { userDefaults.set(autoShowSidebarOnOpen, forKey: Keys.autoShowSidebarOnOpen) }
    }

    public var autoShowInspectorOnOpen: Bool {
        didSet { userDefaults.set(autoShowInspectorOnOpen, forKey: Keys.autoShowInspectorOnOpen) }
    }

    public var defaultGraphPresentationMode: GraphPresentationMode {
        didSet { userDefaults.set(defaultGraphPresentationMode.rawValue, forKey: Keys.defaultGraphPresentationMode) }
    }

    public var defaultGraphLayoutStyle: GraphLayoutStyle {
        didSet { userDefaults.set(defaultGraphLayoutStyle.rawValue, forKey: Keys.defaultGraphLayoutStyle) }
    }

    public var showsGraphLegend: Bool {
        didSet { userDefaults.set(showsGraphLegend, forKey: Keys.showsGraphLegend) }
    }

    public var showsGraphStatusPanel: Bool {
        didSet { userDefaults.set(showsGraphStatusPanel, forKey: Keys.showsGraphStatusPanel) }
    }

    public var graphSpreadScale: Double {
        didSet {
            let clamped = Self.clampGraphSpreadScale(graphSpreadScale)
            if graphSpreadScale != clamped {
                graphSpreadScale = clamped
                return
            }
            userDefaults.set(graphSpreadScale, forKey: Keys.graphSpreadScale)
        }
    }

    public var mindMapSpreadScale: Double {
        didSet {
            let clamped = Self.clampMindMapSpreadScale(mindMapSpreadScale)
            if mindMapSpreadScale != clamped {
                mindMapSpreadScale = clamped
                return
            }
            userDefaults.set(mindMapSpreadScale, forKey: Keys.mindMapSpreadScale)
        }
    }

    public var graphCardScale: Double {
        didSet {
            let clamped = Self.clampGraphCardScale(graphCardScale)
            if graphCardScale != clamped {
                graphCardScale = clamped
                return
            }
            userDefaults.set(graphCardScale, forKey: Keys.graphCardScale)
        }
    }

    public var showsAssistantComposer: Bool {
        didSet { userDefaults.set(showsAssistantComposer, forKey: Keys.showsAssistantComposer) }
    }

    public var showsToolbarSearch: Bool {
        didSet { userDefaults.set(showsToolbarSearch, forKey: Keys.showsToolbarSearch) }
    }

    public var usesDogfoodGraphMode: Bool {
        didSet { userDefaults.set(usesDogfoodGraphMode, forKey: Keys.usesDogfoodGraphMode) }
    }

    @ObservationIgnored
    private let userDefaults: UserDefaults

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults

        self.usesThemeBackgrounds = userDefaults.object(forKey: Keys.usesThemeBackgrounds) as? Bool ?? false
        let rawBackgroundTheme = userDefaults.string(forKey: Keys.backgroundTheme) ?? AppTheme.midnight.rawValue
        self.backgroundTheme = AppTheme(rawValue: rawBackgroundTheme) ?? .midnight
        self.xcodeThemeGridLineOpacity = Self.clampUnitInterval(
            userDefaults.object(forKey: Keys.xcodeThemeGridLineOpacity) as? Double ?? 1.0
        )
        self.xcodeThemeNodeOpacity = Self.clampUnitInterval(
            userDefaults.object(forKey: Keys.xcodeThemeNodeOpacity) as? Double ?? 1.0
        )
        self.showsCanvasGrid = userDefaults.object(forKey: Keys.showsCanvasGrid) as? Bool ?? true
        self.canvasGridSpacing = userDefaults.object(forKey: Keys.canvasGridSpacing) as? Double ?? 24
        self.canvasGridMinorOpacity = userDefaults.object(forKey: Keys.canvasGridMinorOpacity) as? Double ?? 0.08
        let storedInitialGraphZoom = userDefaults.object(forKey: Keys.initialGraphZoom) as? Double ?? 1.0
        self.initialGraphZoom = Self.clampInitialGraphZoom(storedInitialGraphZoom)
        self.autoShowSidebarOnOpen = userDefaults.object(forKey: Keys.autoShowSidebarOnOpen) as? Bool ?? true
        self.autoShowInspectorOnOpen = userDefaults.object(forKey: Keys.autoShowInspectorOnOpen) as? Bool ?? true
        let rawPresentationMode = userDefaults.string(forKey: Keys.defaultGraphPresentationMode) ?? GraphPresentationMode.directExpanded.rawValue
        self.defaultGraphPresentationMode = (GraphPresentationMode(rawValue: rawPresentationMode) ?? .directExpanded).surfacedMode
        let rawGraphLayoutStyle = userDefaults.string(forKey: Keys.defaultGraphLayoutStyle) ?? GraphLayoutStyle.topDown.rawValue
        self.defaultGraphLayoutStyle = GraphLayoutStyle(rawValue: rawGraphLayoutStyle) ?? .topDown
        self.showsGraphLegend = userDefaults.object(forKey: Keys.showsGraphLegend) as? Bool ?? false
        self.showsGraphStatusPanel = userDefaults.object(forKey: Keys.showsGraphStatusPanel) as? Bool ?? false
        let storedSpreadScale = userDefaults.object(forKey: Keys.graphSpreadScale) as? Double ?? 1.0
        self.graphSpreadScale = Self.clampGraphSpreadScale(storedSpreadScale)
        let storedMindMapSpreadScale = userDefaults.object(forKey: Keys.mindMapSpreadScale) as? Double ?? 3.2
        self.mindMapSpreadScale = Self.clampMindMapSpreadScale(storedMindMapSpreadScale)
        let storedCardScale = userDefaults.object(forKey: Keys.graphCardScale) as? Double ?? 1.0
        self.graphCardScale = Self.clampGraphCardScale(storedCardScale)
        self.showsAssistantComposer = userDefaults.object(forKey: Keys.showsAssistantComposer) as? Bool ?? false
        self.showsToolbarSearch = userDefaults.object(forKey: Keys.showsToolbarSearch) as? Bool ?? true
        self.usesDogfoodGraphMode = userDefaults.object(forKey: Keys.usesDogfoodGraphMode) as? Bool ?? false
    }

    private static func clampInitialGraphZoom(_ value: Double) -> Double {
        min(max(value, 0.4), 2.5)
    }

    private static func clampGraphSpreadScale(_ value: Double) -> Double {
        min(max(value, 0.6), 6.0)
    }

    private static func clampGraphCardScale(_ value: Double) -> Double {
        min(max(value, 0.7), 2.2)
    }

    private static func clampMindMapSpreadScale(_ value: Double) -> Double {
        min(max(value, 0.8), 12.0)
    }

    private static func clampUnitInterval(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}
