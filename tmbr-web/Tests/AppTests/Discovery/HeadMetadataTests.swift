@testable import Backend
import VaporTesting
import Testing
import Fluent
import Vapor
import WebAuth
import TmbrCore
import Foundation

@Suite("Discovery — page metadata", .serialized)
struct HeadMetadataTests {

    @Test("A post page has its language, title, description, canonical URL and preview tags")
    func postMetadata() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let post = try await makePost(by: author, content: "Rabul ejtetted szívemet,\nDe nem tartottad fogva.\nElengedted két kezem,", language: .hu, title: "Szabadság", on: app)
            let url = "https://tmbr.me/posts/\(try post.requireID())"

            // The host of the request must not leak into the canonical URL.
            let page = try await fetch("/posts/\(try post.requireID())?utm=1", headers: ["Host": "evil.example"], on: app)
            #expect(page.contains("<html lang=\"hu\">"))
            #expect(page.contains("<title>Szabadság | tmbr</title>"))
            #expect(page.contains("<meta name=\"description\" content=\"Rabul ejtetted szívemet, De nem tartottad fogva…\">"))
            #expect(page.contains("<link rel=\"canonical\" href=\"\(url)\">"))
            #expect(page.contains("<meta property=\"og:title\" content=\"Szabadság\">"))
            #expect(page.contains("<meta property=\"og:locale\" content=\"hu_HU\">"))
            #expect(page.contains("<meta property=\"og:image\" content=\"https://tmbr.me/Assets/Images/share-default.png\">"))
            #expect(page.contains("<meta name=\"twitter:card\" content=\"summary_large_image\">"))

            let data = try structuredData(in: page)
            #expect(data["@type"] as? String == "BlogPosting")
            #expect(data["inLanguage"] as? String == "hu")
            #expect((data["author"] as? [String: Any])?["name"] as? String == "Test User")
            #expect(data["datePublished"] != nil && data["dateModified"] != nil)
        }
    }

    @Test("The author's own description wins, and markup in it or the title can't break the page")
    func manualDescriptionAndEscaping() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let title = "A \"quote\" </script><script>alert(1)</script>"
            let post = try await makePost(by: author, content: "Opening", summary: "My \"own\" <b>words</b>", title: title, on: app)

            let page = try await fetch("/posts/\(try post.requireID())", on: app)
            #expect(page.contains("content=\"My &quot;own&quot; &lt;b&gt;words&lt;/b&gt;\""))
            #expect(!page.contains("<script>alert(1)"))
            #expect(try structuredData(in: page)["headline"] as? String == title)
        }
    }

    @Test("A draft has no metadata, even for its author")
    func draftHasNoMetadata() async throws {
        try await withTestApp { app in
            let (author, headers) = try await makeTestUser(role: .author, on: app)
            let post = try await makePost(by: author, state: .draft, title: "Draft", on: app)
            expectNoMetadata(in: try await fetch("/posts/\(try post.requireID())", headers: headers, on: app))
            expectNoMetadata(in: try await fetch("/drafts", headers: headers, on: app))
        }
    }

    @Test("Home answers at two addresses but has one canonical URL", arguments: ["/", "/posts", "/posts?term=a"])
    func home(path: String) async throws {
        try await withTestApp { app in
            let page = try await fetch(path, on: app)
            #expect(page.contains("<html lang=\"en\">"))
            #expect(page.contains("<title>tmbr – Poems and essays by Daniel Tombor</title>"))
            #expect(page.contains("<link rel=\"canonical\" href=\"https://tmbr.me/\">"))
            for feed in ["/rss.xml", "/rss-hu.xml", "/rss-en.xml"] { #expect(page.contains("href=\"\(feed)\"")) }
        }
    }

    @Test("Every public section has a title, description and canonical URL", arguments: [
        ("/catalogue", "Catalogue"), ("/quotes", "Quotes"), ("/albums", "Albums"), ("/books", "Books"), ("/movies", "Movies"),
        ("/music", "Music"), ("/playlists", "Playlists"), ("/podcasts", "Podcasts"), ("/songs", "Songs")
    ])
    func sections(path: String, title: String) async throws {
        try await withTestApp { app in
            let page = try await fetch(path, on: app)
            #expect(page.contains("<title>\(title) | tmbr</title>"))
            #expect(page.contains("<meta name=\"description\""))
            #expect(page.contains("<link rel=\"canonical\" href=\"https://tmbr.me\(path)\">"))
        }
    }

    @Test("A public catalogue item is described without its notes; a private one isn't described at all")
    func catalogueItems() async throws {
        try await withTestApp { app in
            let (owner, headers) = try await makeTestUser(role: .author, on: app)
            func makeBook(_ access: Access) async throws -> Book {
                let book = Book(access: access, author: "Writer", cover: nil, genre: nil, owner: try owner.requireID(), releaseDate: nil, resourceURLs: [], title: "A Book")
                try await app.db.transaction { database in try await book.save(on: database) }
                try await Note(attachmentID: book.$preview.id, authorID: try owner.requireID(), access: .private, body: "Private note").save(on: app.db)
                return book
            }
            let visible = try await makeBook(.public)
            let canonical = "<link rel=\"canonical\" href=\"https://tmbr.me/books/\(try visible.requireID())\">"
            for path in ["/books/\(try visible.requireID())", "/catalogue/item/\(visible.$preview.id)"] {
                let page = try await fetch(path, headers: headers, on: app)
                #expect(page.contains(canonical))
                #expect(page.contains("<meta name=\"description\" content=\"A Book – by Writer\">"))
                #expect(!head(of: page).contains("Private note"))
            }
            let hidden = try await makeBook(.private)
            for path in ["/books/\(try hidden.requireID())", "/catalogue/item/\(hidden.$preview.id)"] {
                expectNoMetadata(in: try await fetch(path, headers: headers, on: app))
            }
        }
    }

    @Test("Editing without a summary keeps it, an empty one clears it")
    func editingSummary() async throws {
        try await withTestApp { app in
            let (author, headers) = try await makeTestUser(role: .author, on: app)
            let id = try await makePost(by: author, summary: "Mine", title: "Post", on: app).requireID()

            func edit(_ json: String) async throws -> String? {
                var headers = headers
                headers.contentType = .json
                try await app.testing().test(.PUT, "/api/posts/\(id)", headers: headers, body: ByteBuffer(string: json)) { res async in
                    #expect(res.status == .ok)
                }
                return try await Post.find(id, on: app.db)?.summary
            }
            #expect(try await edit(#"{"title":"Post","body":"B","language":"en","state":"published"}"#) == "Mine")
            #expect(try await edit(#"{"title":"Post","body":"B","language":"en","state":"published","summary":" New "}"#) == "New")
            #expect(try await edit(#"{"title":"Post","body":"B","language":"en","state":"published","summary":""}"#) == nil)
        }
    }

    @Test("The web editor shows the summary, saves it and can clear it")
    func editorForm() async throws {
        struct PostForm: Content { let _csrf, title, body, language, state, summary: String }
        try await withTestApp { app in
            let (author, headers) = try await makeTestUser(role: .author, on: app)
            let id = try await makePost(by: author, summary: "Mine", title: "Post", on: app).requireID()

            for summary in ["Changed", ""] {
                let editor = try await fetch("/posts/\(id)/edit", headers: headers, on: app)
                #expect(editor.contains("name=\"summary\""))
                expectNoMetadata(in: editor)
                let csrf = try #require(editor.components(separatedBy: "name=\"_csrf\" value=\"").dropFirst().first?.components(separatedBy: "\"").first)
                try await app.testing().test(.POST, "/posts/\(id)", headers: headers, beforeRequest: { req in
                    try req.content.encode(PostForm(_csrf: csrf, title: "Post", body: "B", language: "en", state: "published", summary: summary), as: .urlEncodedForm)
                }) { res async in
                    #expect(res.status == .seeOther)
                }
                #expect(try await Post.find(id, on: app.db)?.summary == (summary.isEmpty ? nil : summary))
            }
        }
    }

    @Test("GET /api/posts/:id doesn't embed the author's account")
    func apiStaysWithoutAccountDetails() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let post = try await makePost(by: author, title: "Post", on: app)
            let body = try await fetch("/api/posts/\(try post.requireID())", on: app)
            #expect(!body.contains("test@example.com"))
        }
    }

    // MARK: Helpers

    private func fetch(_ path: String, headers: HTTPHeaders = [:], on app: Application) async throws -> String {
        var body = ""
        try await app.testing().test(.GET, path, headers: headers) { res async in
            #expect(res.status == .ok)
            body = res.body.string
        }
        return body
    }

    private func head(of page: String) -> String {
        page.components(separatedBy: "</head>")[0]
    }

    private func expectNoMetadata(in page: String) {
        for tag in ["rel=\"canonical\"", "name=\"description\" content", "og:", "ld+json"] {
            #expect(!head(of: page).contains(tag))
        }
    }

    private func structuredData(in page: String) throws -> [String: Any] {
        let script = try #require(page.components(separatedBy: "<script type=\"application/ld+json\">").dropFirst().first?.components(separatedBy: "</script>").first)
        return try #require(try JSONSerialization.jsonObject(with: Data(script.utf8)) as? [String: Any])
    }
}
