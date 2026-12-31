@testable import Backend
import VaporTesting
import Testing
import Fluent
import TmbrCore
import Vapor
import WebAuth

@Suite("Posts — types", .serialized)
struct PostTypeTests {

    private struct Payload: Content {
        var _csrf: String?
        var title = "A post"
        var body = "The body"
        var language = Language.en
        var state = PostState.draft
        var type: String?
    }

    @Test("The list keeps only the selected types, on the web and in the API", arguments: ["/", "/posts", "/api/posts"])
    func filter(path: String) async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            try await makePost(by: author, title: "Rainy verse", type: .poem, on: app)
            try await makePost(by: author, title: "Sunny verse", type: .poem, on: app)
            try await makePost(by: author, title: "Rainy prose", type: .essay, on: app)
            try await makePost(by: author, state: .draft, title: "Hidden verse", type: .poem, on: app)

            // Unknown types are ignored, like in the catalogue.
            let expectations: [(query: String, titles: Set<String>)] = [
                ("", ["Rainy verse", "Sunny verse", "Rainy prose"]),
                ("?types=poem", ["Rainy verse", "Sunny verse"]),
                ("?types=essay", ["Rainy prose"]),
                ("?types=poem&types=essay", ["Rainy verse", "Sunny verse", "Rainy prose"]),
                ("?types=poem&term=rainy", ["Rainy verse"]),
                ("?types=other", ["Rainy verse", "Sunny verse", "Rainy prose"]),
            ]
            for (query, titles) in expectations {
                try await app.testing().test(.GET, path + query) { res async in
                    #expect(res.status == .ok, "\(query)")
                    let body = res.body.string
                    let found = ["Rainy verse", "Sunny verse", "Rainy prose", "Hidden verse"].filter(body.contains)
                    #expect(Set(found) == titles, "\(query)")
                }
            }
        }
    }

    @Test("A page of one type is filled with that type")
    func pagination() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            for index in 0..<3 {
                try await makePost(by: author, title: "Verse \(index)", type: .poem, on: app)
                try await makePost(by: author, title: "Prose \(index)", type: .essay, on: app)
            }
            try await app.testing().test(.GET, "/api/posts?types=poem&limit=2") { res async throws in
                let page = try res.content.decode(PageResult<PostResponse>.self)
                #expect(page.items.map(\.type) == [.poem, .poem])
                #expect(page.nextCursor != nil)
            }
        }
    }

    @Test("The API needs a known type for a new post, and keeps it when an edit leaves it out")
    func api() async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            for type in [nil, "novel"] {
                try await app.testing().test(.POST, "/api/posts", headers: headers, beforeRequest: { req in
                    try req.content.encode(Payload(type: type), as: .json)
                }) { res async in
                    #expect(res.status == .badRequest)
                    #expect(res.body.string.contains("reason"))
                }
            }
            #expect(try await Post.query(on: app.db).count() == 0)

            var id: PostID?
            try await app.testing().test(.POST, "/api/posts", headers: headers, beforeRequest: { req in
                try req.content.encode(Payload(type: "poem"), as: .json)
            }) { res async throws in
                let post = try res.content.decode(PostResponse.self)
                #expect(post.type == .poem)
                id = post.id
            }
            for (type, expected) in [(nil, PostType.poem), ("essay", .essay)] {
                try await app.testing().test(.PUT, "/api/posts/\(try #require(id))", headers: headers, beforeRequest: { req in
                    try req.content.encode(Payload(type: type), as: .json)
                }) { res async throws in
                    #expect(try res.content.decode(PostResponse.self).type == expected)
                }
            }
        }
    }

    @Test("The web editor starts with an essay, and a failed save keeps the text and the type")
    func editor() async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            var csrf = ""
            func readToken(_ body: String) {
                csrf = body.components(separatedBy: "name=\"_csrf\" value=\"").dropFirst().first?
                    .components(separatedBy: "\"").first ?? ""
            }
            try await app.testing().test(.GET, "/posts/new", headers: headers) { res async in
                #expect(res.body.string.contains("<option value=\"essay\" selected>"))
                readToken(res.body.string)
            }
            try await app.testing().test(.POST, "/posts", headers: headers, beforeRequest: { req in
                try req.content.encode(Payload(_csrf: csrf, title: "Empty", body: "", state: .published, type: "poem"), as: .urlEncodedForm)
            }) { res async in
                #expect(res.body.string.contains("publish an empty post"))
                #expect(res.body.string.contains("value=\"Empty\""))
                #expect(res.body.string.contains("<option value=\"poem\" selected>"))
                readToken(res.body.string)
            }
            try await app.testing().test(.POST, "/posts", headers: headers, beforeRequest: { req in
                try req.content.encode(Payload(_csrf: csrf, title: "Typed", type: "poem"), as: .urlEncodedForm)
            }) { res async in #expect(res.status == .seeOther) }

            let post = try #require(try await Post.query(on: app.db).first())
            #expect(post.type == .poem)
            try await app.testing().test(.GET, "/posts/\(try post.requireID())/edit", headers: headers) { res async in
                #expect(res.body.string.contains("<option value=\"poem\" selected>"))
            }
        }
    }
}
