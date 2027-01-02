import Testing
import TmbrCore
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

    @Test("Images with a known size keep their place and load when needed")
    func sizes() {
        let formatter = MarkdownFormatter.html(images: [
            "/a.jpg": PageImage(source: "/a.jpg", size: ImageSize(width: 3024, height: 4032)),
            "/empty.svg": PageImage(source: "/empty.svg", size: ImageSize(width: 0, height: 0)),
        ])
        let html = formatter.format("^[![](/a.jpg)\n![](/b.jpg)\n![](/empty.svg)](gallery: 3)")
        #expect(html.contains("<img src=\"/a.jpg\" alt=\"\" width=\"3024\" height=\"4032\" style=\"--ratio: 3024 / 4032\" loading=\"lazy\" />"))
        #expect(html.contains("<img src=\"/b.jpg\" alt=\"\" />"))
        #expect(html.contains("<img src=\"/empty.svg\" alt=\"\" />"))
    }

    @Test("A smaller version is shown, and the original stays known")
    func pageVersion() {
        let formatter = MarkdownFormatter.html(images: [
            "/a.jpg": PageImage(source: "/page.jpg", size: ImageSize(width: 3024, height: 4032))
        ])
        #expect(formatter.format("![Fog](/a.jpg)").contains(
            "<img src=\"/page.jpg\" alt=\"Fog\" width=\"3024\" height=\"4032\" style=\"--ratio: 3024 / 4032\" loading=\"lazy\" data-original=\"/a.jpg\" />"
        ))
    }

    @Test("Finds the addresses of images wherever they are")
    func sources() {
        let sources = MarkdownFormatter.imageSources(in: "![](/a.jpg)\n\n^[![](/b.jpg)](gallery: row)\n\n> [![](/c.jpg)](/link)\n\n`![](/d.jpg)`")
        #expect(sources == ["/a.jpg", "/b.jpg", "/c.jpg"])
    }

    @Test("Finds the descriptions writers gave, and the first one of an image")
    func descriptions() {
        let text = "![Fog](/a.jpg)\n\n^[![ Two *boats* ](/b.jpg)\n![](/c.jpg)](gallery: 2)\n\n![IMG_2881](/d.jpg)\n\n![e.jpg](/e.jpg)\n\n![Rain](/a.jpg)"
        #expect(MarkdownFormatter.imageDescriptions(in: text) == ["/a.jpg": "Fog", "/b.jpg": "Two boats"])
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
