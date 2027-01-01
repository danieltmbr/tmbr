@testable import Backend
import VaporTesting
import Testing
import Fluent
import TmbrCore
import Vapor
import WebAuth

/// The modules share generic fetch and delete commands: each has to pass its own permission to them.
@Suite("Commands — fetch and delete", .serialized)
struct FetchAndDeleteTests {

    private struct ErrorBody: Content {
        let reason: String
    }

    private func savePost(by author: User, state: Post.State = .draft, app: Application) async throws -> PostID {
        let post = Post(authorID: try author.requireID(), content: "Body", state: state, title: "A post", type: .essay)
        try await post.save(on: app.db)
        return try post.requireID()
    }

    private func saveNote(by author: User, app: Application) async throws -> NoteID {
        let authorID = try author.requireID()
        let category = try #require(try await CatalogueCategory.query(on: app.db).filter(\.$slug == "song").first())
        let preview = Preview(id: UUID(), parentID: nil, parentAccess: .public, parentOwner: authorID, categoryID: try category.requireID())
        preview.primaryInfo = "A song"
        preview.externalLinks = []
        try await preview.create(on: app.db)
        let note = Note(attachmentID: try preview.requireID(), authorID: authorID, access: .public, body: "A note", language: .en)
        try await note.save(on: app.db)
        return try note.requireID()
    }

    private func expect(
        _ method: HTTPMethod,
        _ path: String,
        as headers: HTTPHeaders = [:],
        returns status: HTTPStatus,
        reason: String? = nil,
        app: Application
    ) async throws {
        try await app.testing().test(method, path, headers: headers) { res async throws in
            #expect(res.status == status, "\(method) \(path)")
            if let reason {
                #expect(try res.content.decode(ErrorBody.self).reason == reason)
            }
        }
    }

    @Test("A draft is only readable by its author and admins, a published post by everyone")
    func fetchPost() async throws {
        try await withTestApp { app in
            let (author, authorHeaders) = try await makeTestUser(role: .author, on: app)
            let (_, otherHeaders) = try await makeTestUser(role: .author, on: app)
            let (_, adminHeaders) = try await makeTestUser(role: .admin, on: app)
            let draft = "/api/posts/\(try await savePost(by: author, app: app))"
            let published = "/api/posts/\(try await savePost(by: author, state: .published, app: app))"

            try await expect(.GET, draft, as: authorHeaders, returns: .ok, app: app)
            try await expect(.GET, draft, as: adminHeaders, returns: .ok, app: app)
            try await expect(.GET, draft, as: otherHeaders, returns: .forbidden, app: app)
            try await expect(.GET, draft, returns: .unauthorized, app: app)
            try await expect(.GET, published, returns: .ok, app: app)
            // Reading a published post doesn't mean being able to edit it.
            try await expect(.GET, "/posts/\(published.split(separator: "/").last!)/edit", as: otherHeaders, returns: .forbidden, app: app)
        }
    }

    @Test("Only its author or an admin can delete a post")
    func deletePost() async throws {
        try await withTestApp { app in
            let (author, authorHeaders) = try await makeTestUser(role: .author, on: app)
            let (_, otherHeaders) = try await makeTestUser(role: .author, on: app)
            let (_, adminHeaders) = try await makeTestUser(role: .admin, on: app)
            let first = "/api/posts/\(try await savePost(by: author, app: app))"
            let second = "/api/posts/\(try await savePost(by: author, app: app))"

            try await expect(.DELETE, first, returns: .unauthorized, app: app)
            try await expect(.DELETE, first, as: otherHeaders, returns: .forbidden, app: app)
            #expect(try await Post.query(on: app.db).count() == 2)

            try await expect(.DELETE, first, as: authorHeaders, returns: .noContent, app: app)
            try await expect(.DELETE, second, as: adminHeaders, returns: .noContent, app: app)
            #expect(try await Post.query(on: app.db).count() == 0)
            try await expect(.DELETE, first, as: authorHeaders, returns: .notFound, reason: "Post not found", app: app)
        }
    }

    @Test("Only its author or an admin can delete a note")
    func deleteNote() async throws {
        try await withTestApp { app in
            let (author, authorHeaders) = try await makeTestUser(role: .author, on: app)
            let (_, otherHeaders) = try await makeTestUser(role: .author, on: app)
            let note = "/api/notes/\(try await saveNote(by: author, app: app))"

            try await expect(.DELETE, note, returns: .unauthorized, app: app)
            try await expect(.DELETE, note, as: otherHeaders, returns: .forbidden, app: app)
            #expect(try await Note.query(on: app.db).count() == 1)

            try await app.testing().test(.DELETE, note, headers: authorHeaders) { res async in
                #expect(res.status.code < 300)
            }
            #expect(try await Note.query(on: app.db).count() == 0)
            try await expect(.DELETE, note, as: authorHeaders, returns: .notFound, reason: "Note not found", app: app)
        }
    }

    @Test("A missing catalogue item isn't called a post")
    func missingPreview() async throws {
        try await withTestApp { app in
            try await expect(
                .GET, "/api/catalogue/item/\(UUID())",
                returns: .notFound, reason: "Catalogue item not found", app: app
            )
        }
    }
}
