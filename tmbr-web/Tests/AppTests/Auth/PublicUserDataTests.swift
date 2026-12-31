@testable import Backend
import VaporTesting
import Testing
import Fluent
import Vapor
import WebAuth

/// Public API responses embed the author/owner by name only.
@Suite("Auth — public user data", .serialized)
struct PublicUserDataTests {

    @Test("GET /api/posts names the author but not their email or Apple ID")
    func postsHideAccountIdentifiers() async throws {
        try await withTestApp { app in
            let (user, _) = try await makeTestUser(role: .author, on: app)
            let post = Post(authorID: try user.requireID(), content: "Body", state: .published, title: "Public", type: .essay)
            try await post.save(on: app.db)

            try await app.testing().test(.GET, "/api/posts") { res async in
                #expect(res.status == .ok)
                expectNoAccountIdentifiers(of: user, in: res.body.string)
            }
        }
    }

    // This route encodes the `Post` model itself: eager loading `$author` in the fetch command
    // would put the whole `User` in the response.
    @Test("GET /api/posts/:id doesn't embed the author's account")
    func singlePostHidesAccountIdentifiers() async throws {
        try await withTestApp { app in
            let (user, _) = try await makeTestUser(role: .author, on: app)
            let post = Post(authorID: try user.requireID(), content: "Body", state: .published, title: "Public", type: .essay)
            try await post.save(on: app.db)

            try await app.testing().test(.GET, "/api/posts/\(try post.requireID())") { res async in
                #expect(res.status == .ok)
                #expect(!res.body.string.contains("test@example.com"))
                #expect(!res.body.string.contains(user.appleID))
            }
        }
    }

    @Test("GET /api/books/:id hides them for the owner of the item and the author of its notes")
    func catalogueItemAndNotesHideAccountIdentifiers() async throws {
        try await withTestApp { app in
            let (user, _) = try await makeTestUser(role: .author, on: app)
            let userID = try user.requireID()
            let book = Book(
                access: .public,
                author: "Someone",
                cover: nil,
                genre: nil,
                owner: userID,
                releaseDate: nil,
                resourceURLs: [],
                title: "A Book"
            )
            // The book and its preview reference each other through deferred foreign keys.
            try await app.db.transaction { database in try await book.save(on: database) }
            let note = Note(attachmentID: book.$preview.id, authorID: userID, access: .public, body: "Public note")
            try await note.save(on: app.db)

            try await app.testing().test(.GET, "/api/books/\(try book.requireID())") { res async in
                #expect(res.status == .ok)
                let body = res.body.string
                #expect(body.contains("Public note"))
                expectNoAccountIdentifiers(of: user, in: body)
            }
        }
    }

    private func expectNoAccountIdentifiers(of user: User, in body: String) {
        #expect(body.contains("\"firstName\":\"Test\""))
        #expect(!body.contains("test@example.com"))
        #expect(!body.contains(user.appleID))
        #expect(!body.contains("\"appleID\""))
        #expect(!body.contains("\"email\""))
    }
}
