import Testing
import WebCore

@Suite("MarkdownFormatter.feed keeps line breaks without a stylesheet")
struct MarkdownFormatterFeedTests {

    @Test("Lines become <br /> and stanzas stay separate paragraphs")
    func poem() {
        let html = MarkdownFormatter.feed(siteURL: "https://tmbr.test").format("""
        Rabul ejtetted szívemet,\u{20}
        De nem tartottad fogva.

        Elengedted két kezem,
           És ezáltal lett életem
        """)
        #expect(html.contains("szívemet, <br />De nem tartottad fogva.</p>"))
        #expect(html.contains("<p>Elengedted két kezem,<br />\u{00A0}\u{00A0}\u{00A0}És ezáltal"))
        #expect(html.components(separatedBy: "<p>").count == 3)
    }

    @Test("Windows line endings, as submitted by the web editor, break lines too")
    func windowsLineEndings() {
        #expect(MarkdownFormatter.feed(siteURL: "https://tmbr.test").format("one\r\ntwo").contains("one<br />two"))
    }

    @Test("A citation on its own line leaves no backslash behind")
    func citation() {
        let html = MarkdownFormatter.feed(siteURL: "https://tmbr.test").format("""
        > First line,
        > second line.
        > ^[Someone, A Book](cite: book)
        """)
        #expect(html.contains("First line,<br />second line.<sup"))
        #expect(!html.contains("\\"))
        #expect(html.contains("Someone, A Book"))
    }
}

@Suite("MarkdownFormatter.excerpt")
struct MarkdownFormatterExcerptTests {

    @Test("Short texts are flattened to one plain line")
    func short() {
        let text = MarkdownFormatter.excerpt().format("_Archive_ from **here**,\n[a link](https://x.y)\n\n![alt](/image.png)\n\nEnd.")
        #expect(text == "Archive from here, a link End.")
    }

    @Test("Citations are left out")
    func citations() {
        let text = MarkdownFormatter.excerpt().format("> Naked minds.\n> ^[Someone](cite: book)\n\nMore^[[1](#reference-1)](class: reference-id, htmltag: sup) text")
        #expect(text == "Naked minds. More text")
    }

    @Test("Long texts are cut between words", arguments: [10, 11, 12, 13, 14, 15])
    func long(maxLength: Int) {
        let text = MarkdownFormatter.excerpt(maxLength: maxLength).format("Száműzött egy, üres szoba")
        #expect(text.count <= maxLength)
        #expect(["Száműzött…", "Száműzött egy…"].contains(text))
    }

    @Test("Texts with more lines than allowed are cut after the last one", arguments: [
        ("Rabul ejtetted szívemet,\nDe nem tartottad fogva.\nElengedted két kezem,", "Rabul ejtetted szívemet, De nem tartottad fogva…"),
        ("Rabul ejtetted szívemet,\r\n\r\nDe nem tartottad fogva.\r\n\r\nElengedted", "Rabul ejtetted szívemet, De nem tartottad fogva…"),
        ("Rabul ejtetted szívemet,\nDe nem tartottad fogva.", "Rabul ejtetted szívemet, De nem tartottad fogva."),
    ])
    func lines(source: String, expected: String) {
        #expect(MarkdownFormatter.excerpt(maxLines: 2).format(source) == expected)
    }

    @Test("The length limit also applies to the lines that are kept", arguments: [16, 17, 18, 19, 20])
    func linesAndLength(maxLength: Int) {
        let text = MarkdownFormatter.excerpt(maxLength: maxLength, maxLines: 1).format("Száműzött egy szoba\nüres")
        #expect(text.count <= maxLength)
        #expect(text == (maxLength == 20 ? "Száműzött egy szoba…" : "Száműzött egy…"))
    }

    @Test("Text without paragraphs has no excerpt")
    func empty() {
        #expect(MarkdownFormatter.excerpt().format("![alt](/image.png)") == "")
    }

    @Test("Images of this site get their full address, others keep theirs", arguments: [
        ("/gallery/data/a.png", "https://tmbr.test/gallery/data/a.png"),
        ("https://tmbr.me/gallery/data/a.png", "https://tmbr.me/gallery/data/a.png"),
        ("//example.com/a.png", "//example.com/a.png"),
    ])
    func imageAddresses(source: String, address: String) {
        let formatter = MarkdownFormatter.feed(siteURL: "https://tmbr.test")
        #expect(formatter.format("![A photo](\(source))").contains("<img src=\"\(address)\""))
        #expect(formatter.format("Text ^[![A photo](\(source))](cite: book)").contains("<img src=\"\(address)\""))
    }
}
