import Foundation
@preconcurrency import Markdown
import TmbrCore

public struct MarkdownFormatter: Sendable {
    typealias Formatter = @Sendable (String) -> String

    private let formatter: Formatter

    init(formatter: @escaping Formatter) {
        self.formatter = formatter
    }

    public func format(_ markdown: String) -> String {
        formatter(markdown)
    }

    /// Renders markdown to HTML with citations relocated to a numbered references section.
    public static let html: MarkdownFormatter = {
        Self.html(citationPlacement: .endOfDocument)
    }()

    /// Renders markdown to HTML with the given citation placement.
    public static func html(citationPlacement: CitationPlacement) -> MarkdownFormatter {
        let formatter = CitationMarkdownFormatter(placement: citationPlacement)
        return MarkdownFormatter { markdown in formatter.format(markdown) }
    }

    /// Renders markdown to HTML that keeps its line breaks without our stylesheet (RSS readers).
    public static let feed: MarkdownFormatter = {
        let formatter = CitationMarkdownFormatter(hardLineBreaks: true)
        return MarkdownFormatter { markdown in formatter.format(markdown) }
    }()

    /// The opening of the text as a single plain line: no formatting, images or citations.
    /// Longer texts are cut between words and end with an ellipsis.
    public static func excerpt(maxLength: Int = 160) -> MarkdownFormatter {
        MarkdownFormatter { markdown in
            var collector = PlainTextCollector()
            collector.visit(Document(parsing: markdown))
            let text = collector.text
                .split(whereSeparator: \.isWhitespace)
                .joined(separator: " ")
            guard text.count > maxLength else { return text }

            let clipped = text.prefix(maxLength - 1)
            let endsAtWord = text[clipped.endIndex] == " "
            let words = endsAtWord ? clipped : clipped[..<(clipped.lastIndex(of: " ") ?? clipped.endIndex)]
            var opening = String(words)
            while let last = opening.last, !last.isLetter, !last.isNumber { opening.removeLast() }
            return opening + "…"
        }
    }
}

private struct PlainTextCollector: MarkupWalker {

    private(set) var text = ""

    mutating func visitText(_ node: Text) { text += node.string }

    mutating func visitInlineCode(_ node: InlineCode) { text += node.code }

    mutating func visitSoftBreak(_ node: SoftBreak) { text += " " }

    mutating func visitLineBreak(_ node: LineBreak) { text += " " }

    mutating func visitParagraph(_ node: Paragraph) {
        descendInto(node)
        text += " "
    }

    mutating func visitHeading(_ node: Heading) {
        descendInto(node)
        text += " "
    }

    mutating func visitImage(_ node: Image) {}

    /// Skips citations, both `cite:` spans and the legacy hand-written reference markers.
    mutating func visitInlineAttributes(_ node: InlineAttributes) {
        guard !node.attributes.contains("cite"), !node.attributes.contains("reference") else { return }
        descendInto(node)
    }
}
