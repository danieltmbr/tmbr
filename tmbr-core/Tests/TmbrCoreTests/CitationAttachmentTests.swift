import Testing
import TmbrCore

@Suite("String.rangeAttachingCitation(at:)")
struct CitationAttachmentTests {

    private let span = "^[Someone](cite: book)"

    /// Replaces the span in `source` with `#` using the attached range.
    private func attach(_ source: String) -> String {
        let range = source.range(of: span)!
        var result = source
        result.replaceSubrange(source.rangeAttachingCitation(at: range), with: "#")
        return result
    }

    @Test("A span on its own quote line attaches to the previous line's last word")
    func ownLineInBlockQuote() {
        #expect(attach("> No half-truths, just naked minds.\n> \(span)") == "> No half-truths, just naked minds.#")
    }

    @Test("Hard break markers before the span are removed too")
    func hardBreaks() {
        #expect(attach("> minds.\\\n> \(span)") == "> minds.#")
        #expect(attach("> minds.  \n> \(span)") == "> minds.#")
        #expect(attach("minds. \\ \n\(span)") == "minds.#")
    }

    @Test("Nested quote markers and indentation are skipped")
    func nestedMarkers() {
        #expect(attach("> > minds.\n> >   \(span)") == "> > minds.#")
    }

    @Test("Windows line endings are handled")
    func crlf() {
        #expect(attach("minds.\r\n\(span)") == "minds.#")
    }

    @Test("A span sharing a line with text is left where it is")
    func inlineSpan() {
        #expect(attach("naked minds. \(span)") == "naked minds. #")
        #expect(attach("> minds.\n> and \(span)") == "> minds.\n> and #")
    }

    @Test("A span after a blank or marker-only line starts its own paragraph")
    func afterBlankLine() {
        #expect(attach("minds.\n\n\(span)") == "minds.\n\n#")
        #expect(attach("> minds.\n>\n> \(span)") == "> minds.\n>\n> #")
        #expect(attach("> minds.\n> \n> \(span)") == "> minds.\n> \n> #")
    }

    @Test("A span at the very start of the document is unchanged")
    func documentStart() {
        #expect(attach("\(span) opens") == "# opens")
        #expect(attach("\n\(span)") == "\n#")
    }
}
