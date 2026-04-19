import Foundation
import ReposesSemanticGraphModel

package struct FloorRecord: Identifiable, Hashable {
    package let id: String
    package var name: String
    package var order: Int
    package var focusLens: WorkspaceLens
    package var overlayLenses: Set<WorkspaceLens>
    package var visibleEdgeKinds: Set<SemanticEdgeKind>?

    package init(
        id: String = UUID().uuidString,
        name: String,
        order: Int,
        focusLens: WorkspaceLens = .overview,
        overlayLenses: Set<WorkspaceLens> = [],
        visibleEdgeKinds: Set<SemanticEdgeKind>? = nil
    ) {
        self.id = id
        self.name = name
        self.order = order
        self.focusLens = focusLens
        self.overlayLenses = overlayLenses
        self.visibleEdgeKinds = visibleEdgeKinds
    }
}

extension FloorRecord {
    package static let structuralVisibleEdgeKinds: Set<SemanticEdgeKind> = [
        .contains,
        .declares,
        .hasMember,
        .structural
    ]

    package static let defaultDomainOverlays: Set<WorkspaceLens> = [
        .swiftUI,
        .protocols,
        .concurrency
    ]

    package static func defaultFloors() -> [FloorRecord] {
        [
            FloorRecord(
                name: "Ground",
                order: 0,
                focusLens: .overview,
                overlayLenses: defaultDomainOverlays,
                visibleEdgeKinds: nil
            ),
            FloorRecord(
                name: "State Flow",
                order: 1,
                focusLens: .swiftUI,
                overlayLenses: [.swiftUI],
                visibleEdgeKinds: structuralVisibleEdgeKinds.union([.state, .binding])
            ),
            FloorRecord(
                name: "Protocols",
                order: 2,
                focusLens: .protocols,
                overlayLenses: [.protocols],
                visibleEdgeKinds: structuralVisibleEdgeKinds.union([.protocolConformance, .inheritsFrom, .extends])
            ),
            FloorRecord(
                name: "Concurrency",
                order: 3,
                focusLens: .concurrency,
                overlayLenses: [.concurrency],
                visibleEdgeKinds: structuralVisibleEdgeKinds.union([.async])
            )
        ]
    }
}
