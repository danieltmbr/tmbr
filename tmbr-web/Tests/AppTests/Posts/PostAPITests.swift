@testable import Backend
import VaporTesting
import Testing
import Fluent
import TmbrCore
import Vapor
import WebAuth

@Suite("Posts — API", .serialized)
struct PostAPITests {

    private struct Payload: Content {
        var title = "A post"
        var body = "Before\n\n> A quote\n\nAfter"
        var language = Language.en
        var state = PostState.draft
        var type: PostType? = .essay
    }

    @Test("Creating, editing and reading a post return the same shape as the list")
    func singlePostReturnsPostResponse() async throws {
        try await withTestApp { app in
            let (user, headers) = try await makeTestUser(role: .author, on: app)
            var id: PostID?

            try await app.testing().test(.POST, "/api/posts", headers: headers, beforeRequest: { req in
                try req.content.encode(Payload(), as: .json)
            }) { res async throws in
                #expect(res.status == .ok)
                let post = try res.content.decode(PostResponse.self)
                expectAuthor(user, of: post, in: res.body.string)
                #expect(post.quotes.count == 1)
                id = post.id
            }

            let path = "/api/posts/\(try #require(id))"
            try await app.testing().test(.PUT, path, headers: headers, beforeRequest: { req in
                try req.content.encode(Payload(title: "Edited"), as: .json)
            }) { res async throws in
                #expect(res.status == .ok)
                let post = try res.content.decode(PostResponse.self)
                expectAuthor(user, of: post, in: res.body.string)
                #expect(post.title == "Edited")
            }

            try await app.testing().test(.GET, path, headers: headers) { res async throws in
                #expect(res.status == .ok)
                let post = try res.content.decode(PostResponse.self)
                expectAuthor(user, of: post, in: res.body.string)
                #expect(post.title == "Edited")
                #expect(post.quotes.count == 1)
            }
        }
    }

    @Test("An empty draft can be saved, an empty post can't be published")
    func emptyBody() async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            for (state, status) in [(PostState.draft, HTTPStatus.ok), (.published, .badRequest)] {
                try await app.testing().test(.POST, "/api/posts", headers: headers, beforeRequest: { req in
                    try req.content.encode(Payload(body: " ", state: state), as: .json)
                }) { res async in
                    #expect(res.status == status, "\(state)")
                }
            }
        }
    }

    @Test("A post's attachment is included")
    func includesAttachment() async throws {
        try await withTestApp { app in
            let (user, _) = try await makeTestUser(role: .author, on: app)
            let userID = try user.requireID()
            let category = try #require(try await CatalogueCategory.query(on: app.db).filter(\.$slug == "song").first())
            let preview = Preview(id: UUID(), parentID: nil, parentAccess: .public, parentOwner: userID, categoryID: try category.requireID())
            preview.primaryInfo = "A song"
            preview.externalLinks = []
            try await preview.create(on: app.db)
            let post = Post(attachmentID: preview.id, authorID: userID, content: "Body", state: .published, title: "A post", type: .essay)
            try await post.save(on: app.db)

            try await app.testing().test(.GET, "/api/posts/\(try post.requireID())") { res async throws in
                let attachment = try res.content.decode(PostResponse.self).attachment
                #expect(attachment?.primaryInfo == "A song")
                #expect(attachment?.source.type == "song")
            }
        }
    }

    private func expectAuthor(_ user: User, of post: PostResponse, in body: String) {
        #expect(post.author.id == user.id)
        #expect(!body.contains("test@example.com"))
        #expect(!body.contains(user.appleID))
    }
}
