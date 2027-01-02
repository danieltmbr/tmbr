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
    /// - Parameter images: What to show for images, by their address in the text, see `imageSources(in:)`.
    public static func html(
        citationPlacement: CitationPlacement = .endOfDocument,
        images: [String: PageImage] = [:]
    ) -> MarkdownFormatter {
        let formatter = CitationMarkdownFormatter(placement: citationPlacement, images: images)
        return MarkdownFormatter { markdown in formatter.format(markdown) }
    }

    /// The addresses of the images in the text.
    public static func imageSources(in markdown: String) -> [String] {
        guard markdown.contains("![") else { return [] }
        var collector = ImageSourceCollector()
        collector.visit(Document(parsing: markdown))
        return collector.sources
    }

    /// The descriptions of the images in the text, by their address. Images without one are left out.
    public static func imageDescriptions(in markdown: String) -> [String: String] {
        guard markdown.contains("![") else { return [:] }
        var collector = ImageSourceCollector()
        collector.visit(Document(parsing: markdown))
        return collector.descriptions
    }

    /// Renders markdown to HTML for RSS readers: it keeps its line breaks without our stylesheet, and
    /// images of this site, which posts refer to by their path, get their full address.
    /// - Parameter siteURL: Public origin of the site, without a slash at the end.
    public static func feed(siteURL: String) -> MarkdownFormatter {
        let formatter = CitationMarkdownFormatter(hardLineBreaks: true)
        return MarkdownFormatter { markdown in
            formatter.format(markdown).replacing(#/<img src="(?=/[^/])/#, with: "<img src=\"\(siteURL)")
        }
    }

    /// The opening of the text as a single plain line: no formatting, images or citations.
    /// Longer texts are cut after `maxLines` lines, or between words, and end with an ellipsis.
    public static func excerpt(maxLength: Int = 160, maxLines: Int = .max) -> MarkdownFormatter {
        MarkdownFormatter { markdown in
            var collector = PlainTextCollector()
            collector.visit(Document(parsing: markdown))
            let lines = collector.text
                .split(whereSeparator: \.isNewline)
                .map { $0.split(whereSeparator: \.isWhitespace).joined(separator: " ") }
                .filter { !$0.isEmpty }
            let text = lines.prefix(maxLines).joined(separator: " ")
            guard text.count > maxLength || lines.count > maxLines else { return text }

            var opening = text
            if text.count >= maxLength {
                let clipped = text.prefix(maxLength - 1)
                let endsAtWord = clipped.endIndex == text.endIndex || text[clipped.endIndex] == " "
                opening = String(endsAtWord ? clipped : clipped[..<(clipped.lastIndex(of: " ") ?? clipped.endIndex)])
            }
            while let last = opening.last, !last.isLetter, !last.isNumber { opening.removeLast() }
            return opening + "…"
        }
    }
}

private struct ImageSourceCollector: MarkupWalker {

    private(set) var sources: [String] = []

    /// The first one counts when an image is in the text more than once.
    private(set) var descriptions: [String: String] = [:]

    mutating func visitImage(_ node: Image) {
        guard let source = node.source else { return }
        sources.append(source)
        if descriptions[source] == nil { descriptions[source] = node.writtenDescription }
    }
}

private struct PlainTextCollector: MarkupWalker {

    private(set) var text = ""

    mutating func visitText(_ node: Text) { text += node.string }

    mutating func visitInlineCode(_ node: InlineCode) { text += node.code }

    mutating func visitSoftBreak(_ node: SoftBreak) { text += "\n" }

    mutating func visitLineBreak(_ node: LineBreak) { text += "\n" }

    mutating func visitParagraph(_ node: Paragraph) {
        descendInto(node)
        text += "\n"
    }

    mutating func visitHeading(_ node: Heading) {
        descendInto(node)
        text += "\n"
    }

    mutating func visitImage(_ node: Image) {}

    /// Skips citations, both `cite:` spans and the legacy hand-written reference markers.
    mutating func visitInlineAttributes(_ node: InlineAttributes) {
        guard !node.attributes.contains("cite"), !node.attributes.contains("reference") else { return }
        descendInto(node)
    }
}
