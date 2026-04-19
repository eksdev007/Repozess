import SwiftUI
import ReposesSemanticGraphModel

public typealias SemanticCardEmphasis = GraphEmphasis

public enum SemanticTokenStyle: String, Sendable, CaseIterable, Hashable {
    case badge
    case property
    case method
    case evidence
}

public enum SemanticVisualKind: String, Sendable, CaseIterable, Hashable {
    case app
    case view
    case store
    case model
    case classDecl
    case structDecl
    case enumDecl
    case protocolType
    case actor
    case extensionDecl
    case functionDecl
    case initializerDecl
    case propertyDecl
    case variableDecl
    case service
    case folder
    case file
    case dependency
    case inheritance
    case state
    case binding
    case async
    case warning
    case structural
    case neutral

    public var title: String {
        switch self {
        case .app:
            return "App"
        case .view:
            return "View"
        case .store:
            return "Store"
        case .model:
            return "Model"
        case .classDecl:
            return "Class"
        case .structDecl:
            return "Struct"
        case .enumDecl:
            return "Enum"
        case .protocolType:
            return "Protocol"
        case .actor:
            return "Actor"
        case .extensionDecl:
            return "Extension"
        case .functionDecl:
            return "Function"
        case .initializerDecl:
            return "Initializer"
        case .propertyDecl:
            return "Property"
        case .variableDecl:
            return "Variable"
        case .service:
            return "Service"
        case .folder:
            return "Folder"
        case .file:
            return "File"
        case .dependency:
            return "Dependency"
        case .inheritance:
            return "Inheritance"
        case .state:
            return "State"
        case .binding:
            return "Binding"
        case .async:
            return "Async"
        case .warning:
            return "Warning"
        case .structural:
            return "Structural"
        case .neutral:
            return "Neutral"
        }
    }
}

public extension SemanticVisualKind {
    init(_ kind: SemanticNodeKind) {
        switch kind {
        case .app:
            self = .app
        case .view:
            self = .view
        case .store:
            self = .store
        case .model:
            self = .model
        case .protocolKind:
            self = .protocolType
        case .actor:
            self = .actor
        case .service:
            self = .service
        case .module:
            self = .dependency
        case .folder:
            self = .folder
        case .file:
            self = .file
        }
    }

    init(_ kind: SemanticEdgeKind) {
        switch kind {
        case .contains, .declares, .hasMember, .structural:
            self = .structural
        case .imports, .usesType:
            self = .dependency
        case .inheritsFrom, .extends:
            self = .inheritance
        case .state:
            self = .state
        case .binding:
            self = .binding
        case .protocolConformance:
            self = .protocolType
        case .async:
            self = .async
        }
    }

    init(_ accent: GraphCardAccentKind) {
        switch accent {
        case .classDecl:
            self = .classDecl
        case .structDecl:
            self = .structDecl
        case .enumDecl:
            self = .enumDecl
        case .protocolDecl:
            self = .protocolType
        case .actorDecl:
            self = .actor
        case .extensionDecl:
            self = .extensionDecl
        case .functionDecl:
            self = .functionDecl
        case .initializerDecl:
            self = .initializerDecl
        case .propertyDecl:
            self = .propertyDecl
        case .variableDecl:
            self = .variableDecl
        }
    }
}

public struct SemanticCardConfiguration: Sendable, Hashable {
    public var title: String
    public var subtitle: String?
    public var kind: SemanticVisualKind
    public var accentLabel: String?
    public var accentKind: SemanticVisualKind?
    public var emphasis: SemanticCardEmphasis
    public var badges: [String]
    public var details: [String]
    public var declarationTitle: String?
    public var declarations: [String]
    public var properties: [String]
    public var methods: [String]
    public var evidence: [String]
    public var zoomScale: CGFloat

    public init(
        title: String,
        subtitle: String? = nil,
        kind: SemanticVisualKind,
        accentLabel: String? = nil,
        accentKind: SemanticVisualKind? = nil,
        emphasis: SemanticCardEmphasis = .context,
        badges: [String] = [],
        details: [String] = [],
        declarationTitle: String? = nil,
        declarations: [String] = [],
        properties: [String] = [],
        methods: [String] = [],
        evidence: [String] = [],
        zoomScale: CGFloat = 1
    ) {
        self.title = title
        self.subtitle = subtitle
        self.kind = kind
        self.accentLabel = accentLabel
        self.accentKind = accentKind
        self.emphasis = emphasis
        self.badges = badges
        self.details = details
        self.declarationTitle = declarationTitle
        self.declarations = declarations
        self.properties = properties
        self.methods = methods
        self.evidence = evidence
        self.zoomScale = zoomScale
    }
}

public struct SemanticShadowStyle: Sendable, Hashable {
    public let colorOpacity: Double
    public let radius: CGFloat
    public let y: CGFloat

    public init(colorOpacity: Double, radius: CGFloat, y: CGFloat) {
        self.colorOpacity = colorOpacity
        self.radius = radius
        self.y = y
    }
}

public enum SemanticStyleTokens {
    public static let focusCornerRadius: CGFloat = 22
    public static let cardCornerRadius: CGFloat = 18
    public static let compactCornerRadius: CGFloat = 14
    public static let borderWidth: CGFloat = 0.9
    public static let tokenSpacing: CGFloat = 6
    public static let tokenHorizontalPadding: CGFloat = 8
    public static let tokenVerticalPadding: CGFloat = 4

    public static func tint(for kind: SemanticVisualKind) -> Color {
        switch kind {
        case .app:
            return Color(nsColor: .systemIndigo)
        case .view:
            return Color(nsColor: .systemBlue)
        case .store:
            return Color(nsColor: .systemGreen)
        case .model:
            return Color(nsColor: .systemPurple)
        case .classDecl:
            return Color(nsColor: .systemIndigo)
        case .structDecl:
            return Color(nsColor: .systemTeal)
        case .enumDecl:
            return Color(nsColor: .systemPurple)
        case .protocolType:
            return Color(nsColor: .systemPink)
        case .actor:
            return Color(nsColor: .systemOrange)
        case .extensionDecl:
            return Color(nsColor: .systemGray)
        case .functionDecl:
            return Color(nsColor: .systemCyan)
        case .initializerDecl:
            return Color(nsColor: .systemMint)
        case .propertyDecl:
            return Color(nsColor: .systemGreen)
        case .variableDecl:
            return Color(nsColor: .systemYellow)
        case .service:
            return Color(nsColor: .systemTeal)
        case .folder:
            return Color(nsColor: .systemOrange)
        case .file:
            return Color(nsColor: .systemBlue)
        case .dependency:
            return Color(nsColor: .systemIndigo)
        case .inheritance:
            return Color(nsColor: .systemPink)
        case .state:
            return Color(nsColor: .systemGreen)
        case .binding:
            return Color(nsColor: .systemBlue)
        case .async:
            return Color(nsColor: .systemOrange)
        case .warning:
            return Color(nsColor: .systemRed)
        case .structural:
            return Color(nsColor: .systemGray)
        case .neutral:
            return Color(nsColor: .systemGray)
        }
    }

    public static func borderColor(for kind: SemanticVisualKind, emphasis: SemanticCardEmphasis) -> Color {
        tint(for: kind).opacity(borderOpacity(for: emphasis))
    }

    public static func textColor(for emphasis: SemanticCardEmphasis) -> Color {
        switch emphasis {
        case .focus:
            return Color.white.opacity(0.97)
        case .related:
            return Color.white.opacity(0.9)
        case .context:
            return Color.white.opacity(0.76)
        }
    }

    public static func shadow(for emphasis: SemanticCardEmphasis) -> SemanticShadowStyle {
        switch emphasis {
        case .focus:
            return SemanticShadowStyle(colorOpacity: 0.045, radius: 8, y: 3)
        case .related:
            return SemanticShadowStyle(colorOpacity: 0.022, radius: 4, y: 2)
        case .context:
            return SemanticShadowStyle(colorOpacity: 0.012, radius: 2, y: 1)
        }
    }

    public static func borderOpacity(for emphasis: SemanticCardEmphasis) -> Double {
        switch emphasis {
        case .focus:
            return 0.3
        case .related:
            return 0.2
        case .context:
            return 0.14
        }
    }

    public static func cardBaseFill(for emphasis: SemanticCardEmphasis) -> Color {
        switch emphasis {
        case .focus:
            return Color(red: 0.115, green: 0.12, blue: 0.135).opacity(0.98)
        case .related:
            return Color(red: 0.12, green: 0.125, blue: 0.14).opacity(0.94)
        case .context:
            return Color(red: 0.13, green: 0.135, blue: 0.15).opacity(0.88)
        }
    }

    public static func cardHighlightFill(for kind: SemanticVisualKind, emphasis: SemanticCardEmphasis) -> LinearGradient {
        let tint = tint(for: kind)
        let opacity: Double

        switch emphasis {
        case .focus:
            opacity = 0.04
        case .related:
            opacity = 0.024
        case .context:
            opacity = 0.014
        }

        return LinearGradient(
            colors: [
                tint.opacity(opacity),
                tint.opacity(opacity * 0.45),
                Color.white.opacity(0.012)
            ],
            startPoint: .topLeading,
            endPoint: .bottom
        )
    }
}

public enum SemanticCardLayoutMetrics {
    public static func size(for emphasis: SemanticCardEmphasis, scale: CGFloat = 1.0) -> CGSize {
        SemanticGraphCardMetrics.size(for: emphasis, cardScale: scale)
    }
}
