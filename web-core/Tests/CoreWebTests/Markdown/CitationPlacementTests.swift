import Testing
import WebCore

@Suite("Citation markers stay on the line of the word they cite")
struct CitationPlacementTests {

    @Test("A cite span on its own quote line renders as a marker right after the quote text")
    func markerFollowsQuoteText() {
        let markdown = """
        > No half-truths, just naked minds.
        > ^[Someone, A Book](cite: book)
        """

        let html = MarkdownFormatter.html.format(markdown)

        #expect(html.contains("""
        <p>No half-truths, just naked minds.<sup  class="reference-id"><a href="#reference-1">1</a></sup></p>
        """))
        #expect(html.contains("<li id=\"reference-1\">Someone, A Book</li>"))
    }

    @Test("Multi-line quotes keep their line breaks and still attach the marker to the last line")
    func multiLineQuote() {
        let markdown = """
        > first line,
        > second line.
        > ^[Someone](cite: book)
        """

        let html = MarkdownFormatter.html.format(markdown)

        #expect(html.contains("<p>first line,\nsecond line.<sup  class=\"reference-id\">"))
    }

    @Test("A cite span after a blank quote line stays in its own paragraph")
    func separateParagraph() {
        let markdown = """
        > the quote.
        >
        > ^[Someone](cite: book)
        """

        let html = MarkdownFormatter.html.format(markdown)

        #expect(html.contains("<p>the quote.</p>\n<p><sup  class=\"reference-id\">"))
    }

    @Test("Inline placement (quote pages) leaves the citation on its own line")
    func inlinePlacement() {
        // `Quote.body` is stored with hard breaks and the cite span already converted to
        // `class: citation` (see `QuoteExtractor`); this is what the quote pages render.
        let body = "> the quote.\\\n> ^[Someone](class: citation)"

        let html = MarkdownFormatter.html(citationPlacement: .inline).format(body)

        #expect(html.contains("<p>the quote.<br /><span  class=\"citation\">Someone</span></p>"))
    }

    @Test("Hard breaks are not followed by a newline, so pre-wrap shows a single break")
    func hardBreakWithoutNewline() {
        let html = MarkdownFormatter.html.format("one\\\ntwo  \nthree")
        #expect(html == "<p>one<br />two<br />three</p>\n")
    }
}
