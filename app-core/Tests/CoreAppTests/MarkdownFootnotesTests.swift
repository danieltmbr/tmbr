import Testing
import TmbrCore
@testable import AppCore

@Suite("MarkdownFootnotes marker placement")
struct MarkdownFootnotesTests {

    @Test("A cite span on its own quote line becomes a marker right after the quoted text")
    func markerFollowsQuotedText() {
        let raw = "> No half-truths, just naked minds.\\\n> ^[Someone, A Book](cite: book)"

        let result = MarkdownFootnotes.process(raw, placement: .endOfDocument)

        #expect(result.processed == "> No half-truths, just naked minds.[1](#tmbr-footnote-1)")
        #expect(result.references.map(\.content) == ["Someone, A Book"])
    }

    @Test("The full render pipeline keeps the marker on the quote's line")
    func throughWhitespaceRewrite() {
        // `MarkdownView` runs `MarkdownWhitespace` first, which adds the hard-break backslash
        // that the marker placement then has to swallow.
        let raw = "> first line,\n> second line.\n> ^[Someone](cite: book)"
        let rewritten = MarkdownWhitespace(preserving: [.indentation, .lineBreaks]).rewrite(raw)

        let result = MarkdownFootnotes.process(rewritten, placement: .endOfDocument)

        #expect(result.processed == "> first line,\\\n> second line.[1](#tmbr-footnote-1)")
    }

    @Test("Inline placement keeps the citation on its own line")
    func inlinePlacement() {
        let raw = "> the quote.\n> ^[Someone](cite: book)"

        let result = MarkdownFootnotes.process(raw, placement: .inline)

        #expect(result.processed == "> the quote.\n> Someone")
        #expect(result.references.isEmpty)
    }
}
