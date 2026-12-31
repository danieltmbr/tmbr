@testable import Backend
import VaporTesting
import Testing
import Fluent
import Foundation
import TmbrCore
import Vapor
import WebAuth

/// Search terms and addresses are values, never a part of the query.
@Suite("Search — special characters", .serialized)
struct SearchTermTests {

    private static let routes = ["albums", "books", "movies", "playlists", "podcasts", "songs"]

    /// Each term matches only the title or note that contains it as it is.
    private static let terms = ["it's", "100%", "a_b", #"c\d"#, "'; --"]

    private struct Item: Content {
        struct Note: Content {
            var body: String
            var access = Access.public
            var language = Language.en
        }
        var access = Access.public
        var artist = "Someone"
        var author = "Someone"
        var episodeTitle = "Episode"
        var notes: [Note] = []
        var releaseDate = Date(timeIntervalSince1970: 0)
        var resourceURLs: [String] = []
        var title: String
    }

    private func create(_ item: Item, in route: String, headers: HTTPHeaders, app: Application) async throws {
        try await app.testing().test(.POST, "/api/\(route)", headers: headers, beforeRequest: { req in
            try req.content.encode(item, as: .json)
        }) { res async in #expect(res.status == .ok) }
    }

    private func get(_ path: String, _ name: String, _ value: String, app: Application) async throws -> (status: HTTPStatus, body: String) {
        let encoded = try #require(value.addingPercentEncoding(withAllowedCharacters: .alphanumerics))
        var result = (status: HTTPStatus.ok, body: "")
        try await app.testing().test(.GET, "\(path)?\(name)=\(encoded)") { res async in
            result = (res.status, res.body.string)
        }
        return result
    }

    @Test("Catalogue titles and notes", arguments: routes)
    func catalogue(route: String) async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            try await create(Item(title: "PlainTitle axb 100 cd its"), in: route, headers: headers, app: app)
            for (index, term) in Self.terms.enumerated() {
                try await create(Item(title: "Title\(index)X \(term)"), in: route, headers: headers, app: app)
                try await create(Item(notes: [.init(body: "Note \(term)")], title: "Noted\(index)X"), in: route, headers: headers, app: app)
            }
            for (index, term) in Self.terms.enumerated() {
                let page = try await get("/\(route)", "term", term, app: app)
                #expect(page.status == .ok)
                #expect(page.body.contains("Title\(index)X"), "\(term)")
                #expect(page.body.contains("Noted\(index)X"), "\(term)")
                #expect(!page.body.contains("PlainTitle"), "\(term)")
            }
        }
    }

    @Test("Finding an item by its address", arguments: routes.filter { $0 != "playlists" })
    func lookup(route: String) async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            let address = "https://example.com/it's%20a_b"
            try await create(Item(resourceURLs: [address], title: "An item"), in: route, headers: headers, app: app)
            #expect(try await get("/\(route)/lookup", "url", address, app: app).status == .ok)
            #expect(try await get("/\(route)/lookup", "url", "' OR '1'='1", app: app).status == .notFound)
        }
    }

    @Test("Posts, quotes and the whole catalogue")
    func postsQuotesAndPreviews() async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            let author = try #require(try await User.query(on: app.db).first())
            let texts = ["PlainTitle axb 100 cd its"] + Self.terms.enumerated().map { "Title\($0.offset)X \($0.element)" }
            for text in texts {
                try await create(Item(title: text), in: "books", headers: headers, app: app)
                let post = Post(authorID: try author.requireID(), content: "> \(text)", state: .published, title: "A post", type: .essay)
                try await post.save(on: app.db)
            }
            for (index, term) in Self.terms.enumerated() {
                for path in ["/api/posts", "/api/quotes", "/catalogue"] {
                    let result = try await get(path, "term", term, app: app)
                    #expect(result.status == .ok, "\(path) \(term)")
                    // Quotes are stored with a typographic dash in place of "--", which doesn't match it.
                    if path != "/api/quotes" || !term.contains("--") {
                        #expect(result.body.contains("Title\(index)X"), "\(path) \(term)")
                    }
                    #expect(!result.body.contains("PlainTitle"), "\(path) \(term)")
                }
            }
        }
    }

    /// Accents don't matter on either side, however they are encoded.
    private static let accentedTerms = ["sziv", "szív", "SZÍV", "szi\u{301}v", "turo", "TŰRŐ"]

    @Test("Accents are ignored in catalogue titles and notes", arguments: routes)
    func accentsInCatalogue(route: String) async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            try await create(Item(title: "PlainTitle szov"), in: route, headers: headers, app: app)
            try await create(Item(title: "TitleX Szív tűrő"), in: route, headers: headers, app: app)
            try await create(Item(notes: [.init(body: "A szív tűrő", language: .hu)], title: "NotedX"), in: route, headers: headers, app: app)
            for term in Self.accentedTerms {
                let page = try await get("/\(route)", "term", term, app: app)
                #expect(page.status == .ok)
                #expect(page.body.contains("TitleX"), "\(term)")
                #expect(page.body.contains("NotedX"), "\(term)")
                #expect(!page.body.contains("PlainTitle"), "\(term)")
            }
        }
    }

    @Test("Accents are ignored in posts, quotes and the whole catalogue")
    func accentsInPostsQuotesAndPreviews() async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            let author = try #require(try await User.query(on: app.db).first())
            // The last one is stored with separate accents.
            let texts = ["PlainTitle szov", "TitleX Szív tűrő", "SplitX " + "szív tűrő".decomposedStringWithCanonicalMapping]
            for text in texts {
                try await create(Item(title: text), in: "books", headers: headers, app: app)
                let post = Post(authorID: try author.requireID(), content: "> \(text)", state: .published, title: "A post", type: .essay)
                try await post.save(on: app.db)
            }
            for term in Self.accentedTerms {
                for path in ["/api/posts", "/api/quotes", "/catalogue"] {
                    let result = try await get(path, "term", term, app: app)
                    #expect(result.status == .ok, "\(path) \(term)")
                    #expect(result.body.contains("TitleX"), "\(path) \(term)")
                    #expect(result.body.contains("SplitX"), "\(path) \(term)")
                    #expect(!result.body.contains("PlainTitle"), "\(path) \(term)")
                }
            }
        }
    }
}
