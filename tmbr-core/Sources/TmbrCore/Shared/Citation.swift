/// A single collected citation, ready to render as a numbered reference.
///
/// Produced by ``CitationCollector`` as markdown is walked. Both the web formatter and the
/// native `MarkdownView` operate on the same `Citation` values so numbering and anchor names
/// are identical on every platform.
public struct Citation: Codable, Sendable {

    /// 1-based sequential number assigned at collection time.
    public let number: Int

    /// Stable fragment anchor, e.g. `"reference-1"`. Used as the `id` on the reference block
    /// and as the fragment of the link on the superscript marker.
    public let anchorID: String

    /// The citation content as raw markdown. May contain inline formatting or links
    /// (e.g. `Andy Puddicombe, [Headspace](https://headspace.com)`). Each platform
    /// re-parses it with its own renderer so rich content is preserved.
    public let content: String

    /// Optional category drawn from the `cite:` attribute value (`podcast`, `song`, `album`,
    /// `book`, …). Carried through for future icon/label rendering; not yet rendered.
    public let kind: String?
}

public extension Citation {
    /// Canonical anchor identifier for a given citation number.
    /// Single source of truth — used by both web and native to ensure marker links and
    /// reference block IDs agree.
    static func anchorID(forNumber number: Int) -> String {
        "reference-\(number)"
    }
}

// MARK: - CitationCollector

/// Accumulates citations in document order and assigns sequential 1-based numbers.
///
/// Usage:
/// ```swift
/// var collector = CitationCollector()
/// let citation = collector.append(content: "Andy Puddicombe, Headspace", kind: "podcast")
/// // citation.number == 1, citation.anchorID == "reference-1"
/// let references = collector.references  // [citation]
/// ```
///
/// The collector owns the numbering policy. Callers walk the document (AST or attributed runs)
/// and call ``append(content:kind:)`` for each `cite`-attributed span in document order.
public struct CitationCollector: Sendable {

    private var items: [Citation] = []

    public init() {}

    /// Records a new citation and returns it with its assigned number and anchor.
    @discardableResult
    public mutating func append(content: String, kind: String?) -> Citation {
        let number = items.count + 1
        let citation = Citation(
            number: number,
            anchorID: Citation.anchorID(forNumber: number),
            content: content,
            kind: kind
        )
        items.append(citation)
        return citation
    }

    /// All collected citations in document order.
    public var references: [Citation] { items }

    /// `true` when no citations have been collected.
    public var isEmpty: Bool { items.isEmpty }
}

// MARK: - CitationPlacement

/// Where citations are rendered relative to the prose that cites them.
///
/// Injected via `@Environment` on native (see `MarkdownEnvironment`) or as a formatter
/// option on web, so the same markdown source can render two ways without modification.
public enum CitationPlacement: String, Codable, Sendable, CaseIterable {

    /// Citations are extracted from their inline position and gathered into a numbered
    /// references section at the end of the document. A superscript marker is left in place.
    /// This is the default and matches the visual convention of academic footnotes.
    case endOfDocument

    /// Citations are left where they appear and styled as an inline attribution
    /// (e.g. "— Andy Puddicombe, *Headspace*"), with no separate references section.
    /// Useful when the citation is a short attribution line that reads naturally in context.
    case inline
}

// MARK: - Marker placement

public extension String {

    /// Widens the range of a `^[…](cite: …)` span so that replacing it with a reference marker
    /// attaches the marker to the word it cites instead of leaving it on a line of its own.
    ///
    /// The authoring convention puts the cite span on its own line, usually inside a block quote:
    /// ```markdown
    /// > No half-truths, just naked minds.
    /// > ^[Someone](cite: book)
    /// ```
    /// Historically the line break between the two lines collapsed to a space. Now that both
    /// platforms keep single newlines visible, the marker would start a new line. When the span is
    /// the first thing on its line and the previous line has content, the returned range also
    /// covers the line break, the quote markers and indentation before the span, and any hard
    /// break marker (`\` or trailing spaces) at the end of the previous line. Spans that share a
    /// line with other text, or that follow a blank line, are returned unchanged.
    func rangeAttachingCitation(at range: Range<Index>) -> Range<Index> {
        func isSpace(_ character: Character) -> Bool { character == " " || character == "\t" }

        // Walk back over this line's quote markers and indentation to the line break.
        var lineStart = range.lowerBound
        while lineStart > startIndex {
            let previous = self[index(before: lineStart)]
            guard isSpace(previous) || previous == ">" else { break }
            formIndex(before: &lineStart)
        }
        guard lineStart > startIndex, self[index(before: lineStart)].isNewline else { return range }
        let lineBreak = index(before: lineStart)

        // Walk back over the previous line's hard break marker and trailing whitespace.
        var contentEnd = lineBreak
        while contentEnd > startIndex, isSpace(self[index(before: contentEnd)]) {
            formIndex(before: &contentEnd)
        }
        if contentEnd > startIndex, self[index(before: contentEnd)] == "\\" {
            formIndex(before: &contentEnd)
            while contentEnd > startIndex, isSpace(self[index(before: contentEnd)]) {
                formIndex(before: &contentEnd)
            }
        }

        // The previous line must carry text; a blank or marker-only line starts a new paragraph.
        guard contentEnd > startIndex else { return range }
        let last = self[index(before: contentEnd)]
        guard !last.isNewline, last != ">" else { return range }

        return contentEnd..<range.upperBound
    }
}
