import Foundation

public struct SemanticNodeSourceSection: Hashable, Sendable {
    public let title: String
    public let lines: [String]

    public init(title: String, lines: [String]) {
        self.title = title
        self.lines = lines
    }
}

public extension SemanticNode {
    var sourceSections: [SemanticNodeSourceSection] {
        [
            sourceSection(title: declarationSectionTitle ?? "Declarations", lines: declarations),
            sourceSection(title: "Properties", lines: properties),
            sourceSection(title: "Methods", lines: methods)
        ]
        .compactMap { $0 }
    }

    private func sourceSection(title: String, lines: [String]) -> SemanticNodeSourceSection? {
        guard lines.isEmpty == false else {
            return nil
        }

        return SemanticNodeSourceSection(title: title, lines: lines)
    }
}
