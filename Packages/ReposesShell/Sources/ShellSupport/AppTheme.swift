import AppKit
import ReposesGeometry
import SwiftUI

public enum AppTheme: String, CaseIterable, Codable, Identifiable, Sendable {
    case light
    case midnight
    case highContrast
    case xcode

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .light:
            return "Light"
        case .midnight:
            return "Dark (Midnight)"
        case .highContrast:
            return "Dark (High Contrast)"
        case .xcode:
            return "Xcode"
        }
    }

    public var subtitle: String {
        switch self {
        case .light:
            return "Soft paper and graphite surfaces."
        case .midnight:
            return "Deep slate blues with low-glare contrast."
        case .highContrast:
            return "Sharper dark surfaces with brighter edges."
        case .xcode:
            return "Architect-paper grid with Xcode-style blues."
        }
    }

    public var previewColorScheme: ColorScheme {
        switch self {
        case .light:
            return .light
        case .midnight, .highContrast, .xcode:
            return .dark
        }
    }
}

package enum AppThemeSurfaceRole {
    case preview
    case canvas
}

public struct AppThemeConfiguration: Equatable, Sendable {
    public let theme: AppTheme
    public let xcodeGridLineOpacity: Double
    public let xcodeNodeOpacity: Double

    public init(
        theme: AppTheme,
        xcodeGridLineOpacity: Double = 1.0,
        xcodeNodeOpacity: Double = 1.0
    ) {
        self.theme = theme
        self.xcodeGridLineOpacity = xcodeGridLineOpacity
        self.xcodeNodeOpacity = xcodeNodeOpacity
    }
}

package struct AppThemeSurface: View {
    let configuration: AppThemeConfiguration
    let role: AppThemeSurfaceRole
    package var viewport: CanvasViewport = .empty

    package init(
        theme: AppTheme,
        role: AppThemeSurfaceRole,
        viewport: CanvasViewport = .empty,
        xcodeGridLineOpacity: Double = 1.0,
        xcodeNodeOpacity: Double = 1.0
    ) {
        self.configuration = AppThemeConfiguration(
            theme: theme,
            xcodeGridLineOpacity: xcodeGridLineOpacity,
            xcodeNodeOpacity: xcodeNodeOpacity
        )
        self.role = role
        self.viewport = viewport
    }

    package init(
        configuration: AppThemeConfiguration,
        role: AppThemeSurfaceRole,
        viewport: CanvasViewport = .empty
    ) {
        self.configuration = configuration
        self.role = role
        self.viewport = viewport
    }

    package var body: some View {
        ZStack {
            Rectangle()
                .fill(baseColor)

            ThemePatternOverlay(
                configuration: configuration,
                role: role,
                viewport: viewport
            )
        }
        .clipped()
    }

    private var baseColor: Color {
        switch configuration.theme {
        case .light:
            return Color(red: 0.88, green: 0.91, blue: 0.96)
        case .midnight:
            return Color(red: 0.04, green: 0.06, blue: 0.10)
        case .highContrast:
            return Color(red: 0.02, green: 0.03, blue: 0.05)
        case .xcode:
            return Color(red: 0.05, green: 0.10, blue: 0.18)
        }
    }
}

private struct ThemePatternOverlay: View {
    let configuration: AppThemeConfiguration
    let role: AppThemeSurfaceRole
    let viewport: CanvasViewport

    package var body: some View {
        GeometryReader { proxy in
            Canvas { context, size in
                let visibleRect = resolvedVisibleRect(for: size)
                switch configuration.theme {
                case .light:
                    drawDotField(in: &context, size: size, visibleRect: visibleRect, minorStep: 28, majorStep: 112, dotColor: Color.black.opacity(0.08), majorDotColor: Color(red: 0.24, green: 0.39, blue: 0.64).opacity(0.16))
                case .midnight:
                    drawGrid(in: &context, size: size, visibleRect: visibleRect, minorStep: 44, majorStep: 176, minorColor: Color(red: 0.22, green: 0.34, blue: 0.56).opacity(0.14), majorColor: Color(red: 0.29, green: 0.48, blue: 0.82).opacity(0.22))
                    drawCrosshairBeacons(in: &context, size: size, visibleRect: visibleRect, step: 352, color: Color(red: 0.36, green: 0.60, blue: 1.0).opacity(0.10))
                case .highContrast:
                    drawGrid(in: &context, size: size, visibleRect: visibleRect, minorStep: 40, majorStep: 160, minorColor: Color.white.opacity(0.10), majorColor: Color(red: 0.52, green: 0.78, blue: 1.0).opacity(0.26))
                    drawDotField(in: &context, size: size, visibleRect: visibleRect, minorStep: 160, majorStep: 320, dotColor: Color.white.opacity(0.06), majorDotColor: Color(red: 0.54, green: 0.80, blue: 1.0).opacity(0.18))
                case .xcode:
                    drawGrid(
                        in: &context,
                        size: size,
                        visibleRect: visibleRect,
                        minorStep: 24,
                        majorStep: 96,
                        minorColor: Color(red: 0.66, green: 0.82, blue: 1.0).opacity(0.17 * configuration.xcodeGridLineOpacity),
                        majorColor: Color(red: 0.32, green: 0.63, blue: 1.0).opacity(0.34 * configuration.xcodeGridLineOpacity)
                    )
                    drawBlueprintNodes(
                        in: &context,
                        size: size,
                        visibleRect: visibleRect,
                        step: 192,
                        color: Color(red: 0.72, green: 0.88, blue: 1.0).opacity(0.16 * configuration.xcodeNodeOpacity)
                    )
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func resolvedVisibleRect(for size: CGSize) -> CGRect {
        if let worldRect = viewport.worldVisibleRect(), role == .canvas {
            return worldRect
        }

        return CGRect(
            x: -size.width / 2,
            y: -size.height / 2,
            width: size.width,
            height: size.height
        )
    }

    private func drawGrid(
        in context: inout GraphicsContext,
        size: CGSize,
        visibleRect: CGRect,
        minorStep: CGFloat,
        majorStep: CGFloat,
        minorColor: Color,
        majorColor: Color
    ) {
        var minor = Path()
        var x = firstAligned(atOrBefore: visibleRect.minX, step: minorStep)
        while x <= visibleRect.maxX {
            let screenX = (x - visibleRect.minX) * screenScale(for: visibleRect, size: size)
            minor.move(to: CGPoint(x: screenX, y: 0))
            minor.addLine(to: CGPoint(x: screenX, y: size.height))
            x += minorStep
        }

        var y = firstAligned(atOrBefore: visibleRect.minY, step: minorStep)
        while y <= visibleRect.maxY {
            let screenY = (y - visibleRect.minY) * screenScale(for: visibleRect, size: size)
            minor.move(to: CGPoint(x: 0, y: screenY))
            minor.addLine(to: CGPoint(x: size.width, y: screenY))
            y += minorStep
        }

        context.stroke(minor, with: .color(minorColor), lineWidth: 0.9)

        var major = Path()
        x = firstAligned(atOrBefore: visibleRect.minX, step: majorStep)
        while x <= visibleRect.maxX {
            let screenX = (x - visibleRect.minX) * screenScale(for: visibleRect, size: size)
            major.move(to: CGPoint(x: screenX, y: 0))
            major.addLine(to: CGPoint(x: screenX, y: size.height))
            x += majorStep
        }

        y = firstAligned(atOrBefore: visibleRect.minY, step: majorStep)
        while y <= visibleRect.maxY {
            let screenY = (y - visibleRect.minY) * screenScale(for: visibleRect, size: size)
            major.move(to: CGPoint(x: 0, y: screenY))
            major.addLine(to: CGPoint(x: size.width, y: screenY))
            y += majorStep
        }

        context.stroke(major, with: .color(majorColor), lineWidth: 1.2)
    }

    private func drawDotField(
        in context: inout GraphicsContext,
        size: CGSize,
        visibleRect: CGRect,
        minorStep: CGFloat,
        majorStep: CGFloat,
        dotColor: Color,
        majorDotColor: Color
    ) {
        let scale = screenScale(for: visibleRect, size: size)
        let minorRadius: CGFloat = role == .canvas ? 1.1 : 1.4
        let majorRadius: CGFloat = role == .canvas ? 1.8 : 2.2

        var x = firstAligned(atOrBefore: visibleRect.minX, step: minorStep)
        while x <= visibleRect.maxX {
            var y = firstAligned(atOrBefore: visibleRect.minY, step: minorStep)
            while y <= visibleRect.maxY {
                let screenX = (x - visibleRect.minX) * scale
                let screenY = (y - visibleRect.minY) * scale
                let isMajorX = abs(x.truncatingRemainder(dividingBy: majorStep)) < 0.001
                let isMajorY = abs(y.truncatingRemainder(dividingBy: majorStep)) < 0.001
                let radius = (isMajorX && isMajorY) ? majorRadius : minorRadius
                let color = (isMajorX && isMajorY) ? majorDotColor : dotColor
                let rect = CGRect(x: screenX - radius, y: screenY - radius, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(color))
                y += minorStep
            }
            x += minorStep
        }
    }

    private func drawCrosshairBeacons(
        in context: inout GraphicsContext,
        size: CGSize,
        visibleRect: CGRect,
        step: CGFloat,
        color: Color
    ) {
        let scale = screenScale(for: visibleRect, size: size)
        var x = firstAligned(atOrBefore: visibleRect.minX, step: step)
        while x <= visibleRect.maxX {
            var y = firstAligned(atOrBefore: visibleRect.minY, step: step)
            while y <= visibleRect.maxY {
                let screenX = (x - visibleRect.minX) * scale
                let screenY = (y - visibleRect.minY) * scale
                var path = Path()
                path.move(to: CGPoint(x: screenX - 8, y: screenY))
                path.addLine(to: CGPoint(x: screenX + 8, y: screenY))
                path.move(to: CGPoint(x: screenX, y: screenY - 8))
                path.addLine(to: CGPoint(x: screenX, y: screenY + 8))
                context.stroke(path, with: .color(color), lineWidth: 1)
                y += step
            }
            x += step
        }
    }

    private func drawBlueprintNodes(
        in context: inout GraphicsContext,
        size: CGSize,
        visibleRect: CGRect,
        step: CGFloat,
        color: Color
    ) {
        let scale = screenScale(for: visibleRect, size: size)
        var x = firstAligned(atOrBefore: visibleRect.minX, step: step)
        while x <= visibleRect.maxX {
            var y = firstAligned(atOrBefore: visibleRect.minY, step: step)
            while y <= visibleRect.maxY {
                let screenX = (x - visibleRect.minX) * scale
                let screenY = (y - visibleRect.minY) * scale
                let rect = CGRect(x: screenX - 3, y: screenY - 3, width: 6, height: 6)
                context.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(color))
                y += step
            }
            x += step
        }
    }

    private func screenScale(for visibleRect: CGRect, size: CGSize) -> CGFloat {
        guard visibleRect.width > 0 else {
            return 1
        }
        return size.width / visibleRect.width
    }

    private func firstAligned(atOrBefore value: CGFloat, step: CGFloat) -> CGFloat {
        floor(value / step) * step
    }
}

package struct ThemeAwareVisualEffectBackground: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode
    package var preferences: ReposesPreferences?

    package init(
        material: NSVisualEffectView.Material,
        blendingMode: NSVisualEffectView.BlendingMode,
        preferences: ReposesPreferences? = nil
    ) {
        self.material = material
        self.blendingMode = blendingMode
        self.preferences = preferences
    }

    package func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        updateView(view)
        return view
    }

    package func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        updateView(nsView)
    }

    private func updateView(_ view: NSVisualEffectView) {
        view.material = material
        view.blendingMode = blendingMode
        view.state = .followsWindowActiveState
        view.isEmphasized = false
        view.isHidden = preferences?.usesThemeBackgrounds == true
    }
}
