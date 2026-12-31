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

    @Test("Accented letters, emoji and other multi-byte characters around the span don't break it", arguments: [
        ("Már mióta ötösbe hajtok ^[Someone](cite: book) végre.", "Someone", "<p>Már mióta ötösbe hajtok <sup", "</sup> végre.</p>"),
        ("> Hazafelé mikor érek én?\n> ^[Weöres Sándor, Őszi éj](cite: book)", "Weöres Sándor, Őszi éj", "én?<sup", "</sup></p>"),
        ("Be brave 👩‍👩‍👧 — always ^[Someone](cite: book)", "Someone", "— always <sup", "</sup></p>"),
    ])
    func multiByteCharacters(markdown: String, reference: String, before: String, after: String) {
        let html = MarkdownFormatter.html.format(markdown)

        #expect(html.contains("<li id=\"reference-1\">\(reference)</li>"), "\(html)")
        #expect(html.contains(before), "\(html)")
        #expect(html.contains(after), "\(html)")
        #expect(!html.contains("cite:"), "\(html)")
    }

    @Test("Two citations on one accented line keep their own text")
    func twoCitationsOnAccentedLine() {
        let html = MarkdownFormatter.html.format("Én ^[Első](cite: book) és ő ^[Második](cite: song) is.")

        #expect(html.contains("<li id=\"reference-1\">Első</li><li id=\"reference-2\">Második</li>"), "\(html)")
        #expect(html.contains("</sup> és ő <sup"), "\(html)")
        #expect(html.contains("</sup> is.</p>"), "\(html)")
    }

    @Test("Inline placement keeps the citation text on an accented line")
    func inlinePlacementOnAccentedLine() {
        let html = MarkdownFormatter.html(citationPlacement: .inline).format("Én és ő ^[Őszi éj](cite: book)")

        #expect(html.contains("<p>Én és ő <span  class=\"citation\">Őszi éj</span></p>"), "\(html)")
    }
}
