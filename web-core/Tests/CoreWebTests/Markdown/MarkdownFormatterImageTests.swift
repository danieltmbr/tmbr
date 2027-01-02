import Testing
import WebCore

@Suite("MarkdownFormatter renders images")
struct MarkdownFormatterImageTests {

    @Test("The description is kept for screen readers")
    func description() {
        #expect(MarkdownFormatter.html.format("![Fog over *the* hills](/a.jpg \"Morning\")")
            == "<p><img src=\"/a.jpg\" alt=\"Fog over the hills\" title=\"Morning\" /></p>\n")
    }

    @Test("Special characters don't break the HTML")
    func escaping() {
        #expect(MarkdownFormatter.html.format(#"![6\" wide & 1 < 2 > 0](/a.jpg?b=1&c=2)"#)
            .contains(#"<img src="/a.jpg?b=1&amp;c=2" alt="6&quot; wide &amp; 1 &lt; 2 &gt; 0" />"#))
    }

    @Test("File names are not descriptions", arguments: [
        "", "109D4472-B184.jpg", "IMG_2881", "IMG_E2881", "IMG_2881.HEIC", "DSC01234", "PXL_20260101_101112"
    ])
    func fileName(description: String) {
        #expect(MarkdownFormatter.html.format("![\(description)](https://tmbr.me/gallery/data/109D4472-B184.jpg)")
            .contains(" alt=\"\" />"))
    }

    @Test("Short descriptions with numbers are kept", arguments: ["1984", "Budapest 2026", "Route 66", "Room101 door"])
    func numbers(description: String) {
        #expect(MarkdownFormatter.html.format("![\(description)](/a.jpg)").contains(" alt=\"\(description)\" />"))
    }

    @Test("Images in links, galleries, quotes and the feed have their description too")
    func nested() {
        let source = "[![One](/a.jpg)](/b)\n\n^[![Two](/a.jpg)\n![Three](/b.jpg)](gallery: 2)\n\n> ![Four](/a.jpg)\n> ^[Someone](cite: book)"
        for formatter in [MarkdownFormatter.html, .feed(siteURL: "https://tmbr.test")] {
            let html = formatter.format(source)
            for description in ["One", "Two", "Three", "Four"] {
                #expect(html.contains("alt=\"\(description)\""))
            }
            #expect(html.contains("<a href=\"/b\"><img"))
            #expect(html.contains("gallery=\"2\"><img"))
            #expect(html.contains("class=\"reference-id\""))
        }
    }
}
