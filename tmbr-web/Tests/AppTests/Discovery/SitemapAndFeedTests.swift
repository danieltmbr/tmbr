@testable import Backend
import VaporTesting
import Testing
import Fluent
import Vapor
import WebAuth
import TmbrCore
import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

@Suite("Discovery — sitemap and feeds", .serialized)
struct SitemapAndFeedTests {

    private static let paths = ["/sitemap.xml", "/rss.xml", "/rss-hu.xml", "/rss-en.xml"]

    @Test("Drafts never appear, not even for their signed-in author", arguments: paths)
    func draftsAreAbsent(path: String) async throws {
        try await withTestApp { app in
            let (author, headers) = try await makeTestUser(role: .admin, on: app)
            for language in Language.allCases {
                try await makePost(by: author, language: language, title: "Public \(language)", on: app)
                try await makePost(by: author, content: "Hidden body", language: language, state: .draft, summary: "Hidden summary", title: "Hidden title", on: app)
            }
            let drafts = try await Post.query(on: app.db).filter(\.$state == .draft).all().map { try $0.requireID() }
            #expect(drafts.count == 2)

            for headers in [HTTPHeaders(), headers] {
                let body = try await fetchXML(path, headers: headers, on: app)
                #expect(!body.contains("Hidden"))
                for id in drafts {
                    #expect(!body.contains("/posts/\(id)<"))
                }
            }
        }
    }

    @Test("Unpublishing a post removes it", arguments: paths)
    func unpublishedPostDisappears(path: String) async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let posts = [
                try await makePost(by: author, language: .hu, title: "Magyar", on: app),
                try await makePost(by: author, language: .en, title: "English", on: app)
            ]
            let before = try await fetchXML(path, on: app)
            #expect(before.contains("/posts/"))
            for post in posts {
                post.state = .draft
                try await post.save(on: app.db)
            }
            let after = try await fetchXML(path, on: app)
            #expect(!after.contains("/posts/"))
        }
    }

    // MARK: Sitemap

    @Test("The sitemap lists the home page and published posts with their last change")
    func sitemapEntries() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let post = try await makePost(by: author, title: "One", on: app)
            let modified = try #require(post.updatedAt).ISO8601Format()

            let body = try await fetchXML("/sitemap.xml", on: app)
            #expect(body.contains("<loc>https://tmbr.me/</loc>\n    <lastmod>\(modified)</lastmod>"))
            let id = try post.requireID()
            #expect(body.contains("<loc>https://tmbr.me/posts/\(id)</loc>\n    <lastmod>\(modified)</lastmod>"))
            #expect(body.components(separatedBy: "<url>").count == 3)
        }
    }

    @Test("An empty site still has a valid sitemap")
    func emptySitemap() async throws {
        try await withTestApp { app in
            let body = try await fetchXML("/sitemap.xml", on: app)
            #expect(body.contains("<loc>https://tmbr.me/</loc>"))
        }
    }

    @Test("robots.txt announces the sitemap")
    func robots() async throws {
        try await withTestApp { app in
            try await app.testing().test(.GET, "/robots.txt") { res async in
                #expect(res.status == .ok)
                #expect(res.body.string.contains("Sitemap: https://tmbr.me/sitemap.xml"))
            }
        }
    }

    // MARK: Feeds

    @Test("Language feeds hold one language, and the language cookie doesn't affect any feed")
    func languages() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            try await makePost(by: author, language: .hu, title: "Magyar vers", on: app)
            try await makePost(by: author, language: .en, title: "English essay", on: app)

            for cookie in [nil, "lang_pref=en", "lang_pref=hu"] {
                var headers = HTTPHeaders()
                if let cookie { headers.add(name: .cookie, value: cookie) }

                let all = try await fetchXML("/rss.xml", headers: headers, on: app)
                #expect(all.contains("Magyar vers") && all.contains("English essay"))
                #expect(!all.contains("<language>"))

                let hungarian = try await fetchXML("/rss-hu.xml", headers: headers, on: app)
                #expect(hungarian.contains("Magyar vers") && !hungarian.contains("English essay"))
                #expect(hungarian.contains("<language>hu</language>"))

                let english = try await fetchXML("/rss-en.xml", headers: headers, on: app)
                #expect(!english.contains("Magyar vers") && english.contains("English essay"))
                #expect(english.contains("<language>en</language>"))
            }
        }
    }

    @Test("Feeds carry the full poem with its lines, stanzas and indentation")
    func fullText() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let post = try await makePost(
                by: author,
                content: "Első sor,\r\n   második sor & <vége>.\r\n\r\nÚj \u{08}versszak\r\n^[Valaki](cite: book)",
                language: .hu,
                title: "Cím & <jel>",
                on: app
            )
            let body = try await fetchXML("/rss-hu.xml", on: app)
            let item = try #require(try XMLDocument(xmlString: body).nodes(forXPath: "//item").first as? XMLElement)
            func text(_ name: String) -> String? { item.elements(forName: name).first?.stringValue }

            let content = try #require(text("content:encoded"))
            #expect(content.contains("<p>Első sor,<br />\u{00A0}\u{00A0}\u{00A0}második sor"))
            #expect(content.components(separatedBy: "<p>").count == 3)
            #expect(content.contains("Új versszak<sup"))
            #expect(!content.contains("\\"))
            #expect(text("title") == "Cím & <jel>")
            #expect(text("dc:creator") == "Test User")
            // Unchanged from the previous feed, so subscribers don't get every post again.
            let id = try post.requireID()
            #expect(text("guid") == "https://tmbr.me/posts/\(id)")
        }
    }

    // MARK: Helpers

    /// Fetches the document and requires it to be well-formed XML.
    private func fetchXML(_ path: String, headers: HTTPHeaders = [:], on app: Application) async throws -> String {
        var body = ""
        try await app.testing().test(.GET, path, headers: headers) { res async in
            #expect(res.status == .ok)
            #expect(res.headers.contentType?.subType.hasSuffix("xml") == true)
            body = res.body.string
        }
        _ = try XMLDocument(xmlString: body)
        return body
    }
}

@discardableResult
func makePost(
    by author: User,
    content: String = "Body",
    language: Language = .en,
    state: PostState = .published,
    summary: String? = nil,
    title: String,
    type: PostType = .essay,
    on app: Application
) async throws -> Post {
    let post = Post(
        authorID: try author.requireID(),
        content: content,
        language: language,
        state: state,
        summary: summary,
        title: title,
        type: type
    )
    if state == .published { post.publishedAt = .now }
    try await post.save(on: app.db)
    return post
}
