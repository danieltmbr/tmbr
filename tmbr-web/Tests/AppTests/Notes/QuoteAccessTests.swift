@testable import Backend
import VaporTesting
import Testing
import Fluent
import Vapor
import WebAuth
import TmbrCore

@Suite("Quotes — access", .serialized)
struct QuoteAccessTests {

    // Several post quotes, because the visibility filter used to let every one of them through
    // regardless of the query's other conditions.
    @Test("A quote's link opens that quote, and an unknown one is not found")
    func permalink_opensItsQuote() async throws {
        try await withTestApp { app in
            let quotes = try await makeQuotes(["First words", "Second words", "Third words"], state: .published, on: app)

            for quote in quotes {
                let id = try quote.requireID()
                try await app.testing().test(.GET, "/quotes/\(id)") { res async in
                    #expect(res.status == .ok)
                    #expect(res.body.string.contains("data-quote-id=\"\(id)\""))
                }
            }
            try await app.testing().test(.GET, "/quotes/\(UUID())") { res async in
                #expect(res.status == .notFound)
            }
        }
    }

    @Test("Search only lists quotes that match")
    func search_listsOnlyMatches() async throws {
        try await withTestApp { app in
            _ = try await makeQuotes(["First words", "Second words"], state: .published, on: app)

            try await app.testing().test(.GET, "/quotes?term=second") { res async in
                #expect(res.body.string.contains("Second words"))
                #expect(!res.body.string.contains("First words"))
            }
            try await app.testing().test(.GET, "/quotes?term=nonsense") { res async in
                #expect(!res.body.string.contains("<li data-quote-id"))
            }
        }
    }

    @Test("Quotes of a draft post stay hidden from visitors")
    func draftQuotes_areHidden() async throws {
        try await withTestApp { app in
            let quote = try #require(try await makeQuotes(["Secret words"], state: .draft, on: app).first)

            try await app.testing().test(.GET, "/quotes/\(try quote.requireID())") { res async in
                #expect(res.status == .notFound)
            }
            try await app.testing().test(.GET, "/quotes") { res async in
                #expect(!res.body.string.contains("Secret words"))
            }
        }
    }

    // MARK: - Helpers

    /// One post per quote. Saving a post extracts its quotes.
    private func makeQuotes(_ bodies: [String], state: PostState, on app: Application) async throws -> [Quote] {
        let (author, _) = try await makeTestUser(role: .author, on: app)
        for body in bodies {
            let post = Post(authorID: try author.requireID(), content: "> \(body)", state: state, title: "A post", type: .essay)
            try await post.save(on: app.db)
        }
        let quotes = try await Quote.query(on: app.db).all()
        try #require(quotes.count == bodies.count)
        return quotes
    }
}
