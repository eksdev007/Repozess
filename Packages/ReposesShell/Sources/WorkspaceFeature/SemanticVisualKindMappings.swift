import ReposesSemanticGraphModel
import ReposesSemanticStyle

extension SemanticNodeKind {
    package var visualKind: SemanticVisualKind {
        SemanticVisualKind(self)
    }
}

extension WorkspaceLens {
    package var visualKind: SemanticVisualKind {
        switch self {
        case .overview:
            return .neutral
        case .swiftUI:
            return .state
        case .protocols:
            return .protocolType
        case .concurrency:
            return .async
        case .dependencies:
            return .dependency
        }
    }
}
