import Testing
import WebCore

@Suite("MarkdownFormatter renders photo galleries")
struct MarkdownFormatterGalleryTests {

    @Test("The photos of a gallery are in one span", arguments: [" ", "\n", "\r\n"])
    func grid(separator: String) {
        let html = MarkdownFormatter.html.format("^[![](/a.jpg)\(separator)![](/b.jpg)](gallery: 2)")
        #expect(html.components(separatedBy: "<span").count == 2)
        #expect(html.contains("gallery=\"2\"><img src=\"/a.jpg\" alt=\"\" />"))
        #expect(html.contains("<img src=\"/b.jpg\" alt=\"\" /></span></p>"))
    }

    @Test("A gallery can have another layout on a phone")
    func phone() throws {
        let html = MarkdownFormatter.html.format("^[![](/a.jpg) ![](/b.jpg)](gallery: 4, phone: row)")
        // The attributes come in any order.
        let tag = try #require(html.firstMatch(of: #/<span [^>]*>/#)).output
        #expect(tag.contains("gallery=\"4\""))
        #expect(tag.contains("phone=\"row\""))
    }

    @Test("The feed keeps the photos of a gallery")
    func feed() {
        let html = MarkdownFormatter.feed(siteURL: "https://tmbr.test").format("^[![](/a.jpg)\n![](/b.jpg)](gallery: row)")
        #expect(html.contains("<img src=\"https://tmbr.test/a.jpg\" alt=\"\" />"))
        #expect(html.contains("<img src=\"https://tmbr.test/b.jpg\" alt=\"\" />"))
        #expect(!html.contains("\\"))
    }
}
