import SwiftUI
import ReposesSemanticGraphModel

public struct SemanticHighlightedSnippetGroup: View {
    public let title: String
    public let lines: [String]
    public let kind: SemanticVisualKind
    public let emphasis: SemanticCardEmphasis
    public let lineLimit: Int
    public let zoomScale: CGFloat

    public init(
        title: String,
        lines: [String],
        kind: SemanticVisualKind,
        emphasis: SemanticCardEmphasis = .related,
        lineLimit: Int = 2,
        zoomScale: CGFloat = 1
    ) {
        self.title = title
        self.lines = lines
        self.kind = kind
        self.emphasis = emphasis
        self.lineLimit = lineLimit
        self.zoomScale = zoomScale
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: metrics.groupSpacing) {
            Text(title)
                .font(.system(size: metrics.groupTitleFontSize, weight: .semibold))
                .foregroundStyle(.tertiary)
                .tracking(0.7)
                .textCase(.uppercase)

            VStack(alignment: .leading, spacing: metrics.groupSpacing) {
                ForEach(SemanticStableText.elements(from: lines)) { line in
                    SemanticHighlightedSnippet(
                        line: line.value,
                        kind: kind,
                        emphasis: emphasis,
                        lineLimit: lineLimit,
                        zoomScale: zoomScale
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var metrics: SemanticHighlightedSnippetMetrics {
        SemanticHighlightedSnippetMetrics(emphasis: emphasis, zoomScale: zoomScale)
    }
}

public struct SemanticHighlightedSnippet: View {
    public let line: String
    public let kind: SemanticVisualKind
    public let emphasis: SemanticCardEmphasis
    public let lineLimit: Int
    public let zoomScale: CGFloat

    public init(
        line: String,
        kind: SemanticVisualKind,
        emphasis: SemanticCardEmphasis = .related,
        lineLimit: Int = 2,
        zoomScale: CGFloat = 1
    ) {
        self.line = line
        self.kind = kind
        self.emphasis = emphasis
        self.lineLimit = lineLimit
        self.zoomScale = zoomScale
    }

    public var body: some View {
        Text(attributedLine)
            .font(.system(size: metrics.codeFontSize, weight: .medium, design: .monospaced))
            .lineLimit(metrics.resolvedLineLimit(lineLimit: lineLimit))
            .truncationMode(.tail)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, metrics.horizontalPadding)
            .padding(.vertical, metrics.verticalPadding)
            .background(
                RoundedRectangle(cornerRadius: metrics.cornerRadius, style: .continuous)
                    .fill(Color.white.opacity(emphasis == .focus ? 0.05 : 0.036))
            )
            .overlay {
                RoundedRectangle(cornerRadius: metrics.cornerRadius, style: .continuous)
                    .strokeBorder(SemanticStyleTokens.tint(for: kind).opacity(emphasis == .focus ? 0.18 : 0.1), lineWidth: 0.7)
            }
    }

    private var attributedLine: AttributedString {
        SemanticSnippetHighlighter.highlight(
            line: line,
            kind: kind,
            emphasis: emphasis
        )
    }

    private var metrics: SemanticHighlightedSnippetMetrics {
        SemanticHighlightedSnippetMetrics(emphasis: emphasis, zoomScale: zoomScale)
    }
}

struct SemanticHighlightedSnippetMetrics {
    let groupSpacing: CGFloat
    let groupTitleFontSize: CGFloat
    let codeFontSize: CGFloat
    let horizontalPadding: CGFloat
    let verticalPadding: CGFloat
    let cornerRadius: CGFloat
    let minimumLineLimit: Int

    init(emphasis: SemanticCardEmphasis, zoomScale: CGFloat) {
        let scale = SemanticScaledMetric.scale(for: zoomScale)
        switch emphasis {
        case .focus:
            groupSpacing = 8 * scale
            groupTitleFontSize = 12 * scale
            codeFontSize = 11 * scale
            horizontalPadding = 10 * scale
            verticalPadding = 7 * scale
            cornerRadius = 10 * scale
            minimumLineLimit = 3
        case .related:
            groupSpacing = 8 * scale
            groupTitleFontSize = 11 * scale
            codeFontSize = 10 * scale
            horizontalPadding = 10 * scale
            verticalPadding = 6 * scale
            cornerRadius = 10 * scale
            minimumLineLimit = 0
        case .context:
            groupSpacing = 6 * scale
            groupTitleFontSize = 10 * scale
            codeFontSize = 9 * scale
            horizontalPadding = 8 * scale
            verticalPadding = 5 * scale
            cornerRadius = 8 * scale
            minimumLineLimit = 0
        }
    }

    func resolvedLineLimit(lineLimit: Int) -> Int {
        max(lineLimit, minimumLineLimit)
    }
}

enum SemanticSnippetHighlighter {
    static func highlight(
        line: String,
        kind: SemanticVisualKind,
        emphasis: SemanticCardEmphasis
    ) -> AttributedString {
        let baseColor = baseTextColor(for: emphasis)
        var result = AttributedString()

        for token in tokenize(line) {
            var segment = AttributedString(token)
            segment.foregroundColor = color(
                for: classification(of: token),
                token: token,
                kind: kind,
                emphasis: emphasis,
                fallback: baseColor
            )
            result.append(segment)
        }

        if result.characters.isEmpty {
            var fallback = AttributedString(line)
            fallback.foregroundColor = baseColor
            return fallback
        }

        return result
    }

    private static func baseTextColor(for emphasis: SemanticCardEmphasis) -> Color {
        SemanticStyleTokens.textColor(for: emphasis).opacity(emphasis == .focus ? 0.98 : 0.84)
    }

    private static func color(
        for classification: HighlightClassification,
        token: String,
        kind: SemanticVisualKind,
        emphasis: SemanticCardEmphasis,
        fallback: Color
    ) -> Color {
        switch classification {
        case .attribute:
            return Color(nsColor: .systemPurple).opacity(0.96)
        case .comment:
            return Color.white.opacity(0.48)
        case .identifier, .none:
            if swiftKeywords.contains(token.trimmingCharacters(in: .whitespacesAndNewlines)) {
                return SemanticStyleTokens.tint(for: kind).opacity(0.96)
            }
            return fallback
        case .number:
            return Color(nsColor: .systemOrange).opacity(0.92)
        case .keyword:
            return SemanticStyleTokens.tint(for: kind).opacity(0.96)
        case .operatorToken:
            return Color.white.opacity(emphasis == .focus ? 0.7 : 0.6)
        case .stringLiteral:
            return Color(nsColor: .systemGreen).opacity(0.92)
        case .type:
            return Color(nsColor: .systemTeal).opacity(0.92)
        case .argumentLabel:
            return Color(nsColor: .systemBlue).opacity(0.92)
        }
    }

    private static func tokenize(_ line: String) -> [String] {
        var tokens: [String] = []
        var index = line.startIndex

        while index < line.endIndex {
            let current = line[index]
            let next = line.index(after: index)

            if current == "/", next < line.endIndex, line[next] == "/" {
                tokens.append(String(line[index...]))
                break
            }

            if current == "\"" {
                let end = consumeString(in: line, from: index)
                tokens.append(String(line[index..<end]))
                index = end
                continue
            }

            if current == "@" {
                let end = consumeIdentifier(in: line, from: next)
                tokens.append(String(line[index..<end]))
                index = end
                continue
            }

            if current.isNumber {
                let end = consumeNumber(in: line, from: next)
                tokens.append(String(line[index..<end]))
                index = end
                continue
            }

            if current.isLetter || current == "_" {
                let end = consumeIdentifier(in: line, from: next)
                let token = String(line[index..<end])
                let trailing = line[end...]
                if trailing.first == ":" {
                    tokens.append(token + ":")
                    index = line.index(after: end)
                } else {
                    tokens.append(token)
                    index = end
                }
                continue
            }

            if current.isWhitespace {
                let end = consumeWhitespace(in: line, from: next)
                tokens.append(String(line[index..<end]))
                index = end
                continue
            }

            tokens.append(String(current))
            index = next
        }

        return tokens
    }

    private static func classification(of token: String) -> HighlightClassification {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else {
            return .none
        }

        if trimmed.hasPrefix("//") {
            return .comment
        }
        if trimmed.hasPrefix("@") {
            return .attribute
        }
        if trimmed.hasPrefix("\""), trimmed.hasSuffix("\"") {
            return .stringLiteral
        }
        if Double(trimmed) != nil {
            return .number
        }
        if isArgumentLabel(trimmed) {
            return .argumentLabel
        }
        if swiftKeywords.contains(trimmed) {
            return .keyword
        }
        if trimmed.unicodeScalars.allSatisfy(operatorCharacters.contains) {
            return .operatorToken
        }
        if trimmed.first?.isUppercase == true {
            return .type
        }
        return .identifier
    }

    private static func isArgumentLabel(_ token: String) -> Bool {
        token.hasSuffix(":") &&
            token.dropLast().first?.isLowercase == true
    }

    private static func consumeString(in line: String, from start: String.Index) -> String.Index {
        var index = line.index(after: start)
        var isEscaped = false

        while index < line.endIndex {
            let character = line[index]
            if character == "\"" && isEscaped == false {
                return line.index(after: index)
            }
            if character == "\\" && isEscaped == false {
                isEscaped = true
            } else {
                isEscaped = false
            }
            index = line.index(after: index)
        }

        return line.endIndex
    }

    private static func consumeWhitespace(in line: String, from start: String.Index) -> String.Index {
        var index = start
        while index < line.endIndex, line[index].isWhitespace {
            index = line.index(after: index)
        }
        return index
    }

    private static func consumeIdentifier(in line: String, from start: String.Index) -> String.Index {
        var index = start
        while index < line.endIndex {
            let character = line[index]
            if character.isLetter || character.isNumber || character == "_" {
                index = line.index(after: index)
            } else {
                break
            }
        }
        return index
    }

    private static func consumeNumber(in line: String, from start: String.Index) -> String.Index {
        var index = start
        var consumedDecimalSeparator = false

        while index < line.endIndex {
            let character = line[index]
            if character.isNumber {
                index = line.index(after: index)
                continue
            }
            if character == ".", consumedDecimalSeparator == false {
                consumedDecimalSeparator = true
                index = line.index(after: index)
                continue
            }
            break
        }

        return index
    }

    private static let operatorCharacters = CharacterSet(charactersIn: "=+-*/%<>!&|^~?.:")

    private enum HighlightClassification {
        case argumentLabel
        case attribute
        case comment
        case identifier
        case keyword
        case none
        case number
        case operatorToken
        case stringLiteral
        case type
    }

    private static let swiftKeywords: Set<String> = [
        "Any", "Protocol", "Self", "Sendable", "Type",
        "_BridgeObject", "_Class", "_NativeClass", "_NativeRefCountedObject", "_PackageDescription",
        "_RefCountedObject", "_Trivial", "_TrivialAtMost", "_TrivialStride", "_UnknownLayout",
        "__consuming", "__owned", "__setter_access", "__shared",
        "_backDeploy", "_borrow", "_borrowing", "_compilerInitialized", "_const", "_consuming",
        "_documentation", "_dynamicReplacement", "_effects", "_forward", "_implements", "_linear",
        "_local", "_modify", "_move", "_mutating", "_noMetadata", "_opaqueReturnTypeOf",
        "_originallyDefinedIn", "_read", "_specialize", "_spi_available", "_underlyingVersion", "_version",
        "abi", "accesses", "actor", "addressWithNativeOwner", "addressWithOwner", "any", "as",
        "assignment", "associatedtype", "associativity", "async", "attached", "autoclosure",
        "availability", "available", "await", "backDeployed", "before", "block", "borrow",
        "borrowing", "break", "canImport", "case", "catch", "class", "compiler", "consume",
        "consuming", "continue", "convenience", "convention", "copy", "default", "defer",
        "deinit", "dependsOn", "deprecated", "derivative", "didSet", "differentiable", "discard",
        "distributed", "do", "dynamic", "each", "else", "enum", "escaping", "exported", "extension",
        "fallthrough", "false", "file", "fileprivate", "final", "for", "forward", "freestanding",
        "func", "get", "guard", "higherThan", "if", "import", "in", "indirect", "infix", "init",
        "initializes", "inout", "internal", "introduced", "is", "isolated", "kind", "lazy", "left",
        "let", "line", "linear", "lowerThan", "macro", "message", "metadata", "modify", "module",
        "mutableAddressWithNativeOwner", "mutableAddressWithOwner", "mutate", "mutating", "nil",
        "noDerivative", "noasync", "noescape", "none", "nonisolated", "nonmutating", "nonsending",
        "objc", "obsoleted", "of", "open", "operator", "optional", "override", "package", "postfix",
        "precedencegroup", "preconcurrency", "prefix", "private", "protocol", "public", "read",
        "reasync", "renamed", "repeat", "required", "rethrows", "retroactive", "return", "reverse",
        "right", "safe", "scoped", "self", "sending", "set", "some", "specialized", "spi",
        "spiModule", "static", "struct", "subscript", "super", "swift", "switch", "target", "then",
        "throw", "throws", "transpose", "true", "try", "typealias", "unavailable", "unchecked",
        "unowned", "unsafe", "unsafeAddress", "unsafeMutableAddress", "using", "var", "visibility",
        "weak", "where", "while", "willSet", "wrt", "yield", "yielding"
    ]
}
