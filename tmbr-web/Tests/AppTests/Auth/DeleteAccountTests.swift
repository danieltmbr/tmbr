@testable import Backend
import VaporTesting
import Testing
import Fluent
import SQLKit
import Foundation
import Vapor
import WebAuth
import TmbrCore

@Suite("Auth — delete account", .serialized)
struct DeleteAccountTests {

    @Test("An author or admin can't delete their account, and nothing is lost", arguments: [User.Role.author, .admin])
    func authorIsRefused(role: User.Role) async throws {
        try await withTestApp { app in
            let (author, headers) = try await makeTestUser(role: role, on: app)
            let post = try await makePost(by: author, on: app)
            try await makeComment(by: author, on: post, app: app)
            try await app.testing().test(.GET, "/profile", headers: headers) { res async in
                #expect(!res.body.string.contains("/profile/delete"))
            }
            #expect(try await delete(comments: "delete", as: headers, app: app) == .forbidden)
            #expect(try await User.query(on: app.db).count() == 1)
            #expect(try await Post.query(on: app.db).count() == 1)
            #expect(try await Comment.query(on: app.db).count() == 1)
        }
    }

    @Test("A standard account that owns content is refused, and nothing is lost", arguments: Content.allCases)
    func ownerIsRefused(content: Content) async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let (user, headers) = try await makeTestUser(on: app)
            let post = try await makePost(by: author, on: app)
            try await makeComment(by: user, on: post, app: app)
            try await content.make(ownedBy: user.requireID(), on: app.db)

            #expect(try await delete(comments: "delete", as: headers, app: app) == .forbidden)
            #expect(try await User.query(on: app.db).count() == 2)
            #expect(try await Comment.query(on: app.db).count() == 1)
            #expect(try await content.count(on: app.db) > 0)
        }
    }

    @Test("Deleting an account with its comments leaves other people's alone")
    func deletesComments() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let (user, headers) = try await makeTestUser(on: app)
            let (other, _) = try await makeTestUser(on: app)
            let post = try await makePost(by: author, on: app)
            try await makeComment(by: user, on: post, app: app)
            try await makeComment(by: other, on: post, app: app)

            #expect(try await delete(comments: "delete", as: headers, app: app) == .seeOther)
            #expect(try await User.find(user.requireID(), on: app.db) == nil)
            let left = try await Comment.query(on: app.db).all()
            #expect(left.map(\.$author.id) == [try other.requireID()])
            #expect(try await Post.query(on: app.db).count() == 1)
        }
    }

    @Test("Kept comments show \"Deleted user\"; ones that were never public go")
    func keepsComments() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let (user, headers) = try await makeTestUser(displayName: "Night Owl", on: app)
            let post = try await makePost(by: author, on: app)
            try await makeComment("Still here", by: user, on: post, app: app)
            try await makeComment("Waiting", by: user, status: .pending, on: post, app: app)
            try await makeComment("Rejected", by: user, status: .hidden, on: post, app: app)

            #expect(try await delete(comments: "keep", as: headers, app: app) == .seeOther)
            #expect(try await Comment.query(on: app.db).all().map(\.body) == ["Still here"])

            try await app.testing().test(.GET, "/posts/\(post)") { res async in
                #expect(res.body.string.contains("<span>Deleted user</span>"))
                #expect(res.body.string.contains("Still here"))
                #expect(!res.body.string.contains("Night Owl"))
            }
            try await app.testing().test(.GET, "/api/posts/\(post)/comments") { res async throws in
                let comments = try res.content.decode(PageResult<CommentResponse>.self).items
                #expect(comments.count == 1)
                #expect(comments.first?.author == nil)
            }
        }
    }

    @Test("Without the page's token, or without a choice, nothing is deleted")
    func incompleteFormIsRefused() async throws {
        try await withTestApp { app in
            let (_, headers) = try await makeTestUser(on: app)
            try await app.testing().test(.POST, "/profile/delete", headers: headers, beforeRequest: { req in
                try req.content.encode(["comments": "delete"], as: .urlEncodedForm)
            }) { res async in
                #expect(res.status == .forbidden)
            }
            #expect(try await delete(comments: nil, as: headers, app: app) == .badRequest)
            #expect(try await User.query(on: app.db).count() == 1)
        }
    }

    @Test("Every session ends, and signing in again creates a new account")
    func signsOutEverywhere() async throws {
        try await withTestApp { app in
            let (user, headers) = try await makeTestUser(on: app)
            let otherDevice = try await sessionHeaders(for: user, on: app)
            #expect(try await delete(comments: "delete", as: headers, app: app) == .seeOther)
            for session in [headers, otherDevice] {
                try await app.testing().test(.GET, "/profile", headers: session) { res async in
                    #expect(res.status == .seeOther)
                }
            }
            let returning = try await User.findOrCreate(
                in: app.db, appleID: user.appleID, email: nil, firstName: nil, lastName: nil
            )
            #expect(returning.id != user.id)
            #expect(returning.publicName == nil)
        }
    }

    // MARK: - Helpers

    /// One case per table with an owner.
    enum Content: CaseIterable {
        case post, note, image, preview, book

        func make(ownedBy userID: UserID, on database: Database) async throws {
            switch self {
            case .post:
                try await Post(authorID: userID, content: "Body", state: .draft, title: "Mine", type: .essay).save(on: database)
            case .note:
                let preview = try await Self.makePreview(ownedBy: userID, on: database)
                try await Note(attachmentID: preview, authorID: userID, access: .private, body: "Mine").save(on: database)
            case .image:
                try await Self.makeImage(ownedBy: userID, on: database)
            case .preview:
                _ = try await Self.makePreview(ownedBy: userID, on: database)
            case .book:
                let book = Book(
                    access: .private, author: "Someone", cover: nil, genre: nil, owner: userID,
                    releaseDate: nil, resourceURLs: [], title: "Mine"
                )
                // The book and its preview reference each other through deferred foreign keys.
                try await database.transaction { try await book.save(on: $0) }
            }
        }

        func count(on database: Database) async throws -> Int {
            switch self {
            case .post: try await Post.query(on: database).filter(\.$title == "Mine").count()
            case .note: try await Note.query(on: database).count()
            case .image: try await Image.query(on: database).count()
            case .preview: try await Preview.query(on: database).count()
            case .book: try await Book.query(on: database).count()
            }
        }

        private static func makeImage(ownedBy userID: UserID, on database: Database) async throws {
            let sql = try #require(database as? any SQLDatabase)
            try await sql.raw("INSERT INTO gallery (owner_id, key) VALUES (\(bind: userID), 'mine')").run()
        }

        private static func makePreview(ownedBy userID: UserID, on database: Database) async throws -> PreviewID {
            let category = try #require(try await CatalogueCategory.query(on: database).filter(\.$kind == .orphan).first())
            let preview = Preview(
                id: UUID(), parentID: nil, parentAccess: .private, parentOwner: userID,
                categoryID: try category.requireID()
            )
            preview.primaryInfo = "Mine"
            preview.externalLinks = []
            try await preview.create(on: database)
            return try preview.requireID()
        }
    }

    private func makePost(by author: User, on app: Application) async throws -> PostID {
        let post = Post(authorID: try author.requireID(), content: "Body", state: .published, title: "A post", type: .essay)
        try await post.save(on: app.db)
        return try post.requireID()
    }

    private func makeComment(
        _ body: String = "Hello", by user: User, status: CommentStatus = .published, on post: PostID, app: Application
    ) async throws {
        let comment = Comment(target: .post(post), authorID: try user.requireID(), body: body, status: status)
        try await comment.save(on: app.db)
    }

    private func delete(comments: String?, as headers: HTTPHeaders, app: Application) async throws -> HTTPStatus {
        var form = ["_csrf": try await profileToken(as: headers, app: app)]
        form["comments"] = comments
        var status = HTTPStatus.internalServerError
        try await app.testing().test(.POST, "/profile/delete", headers: headers, beforeRequest: { req in
            try req.content.encode(form, as: .urlEncodedForm)
        }) { res async in
            status = res.status
        }
        return status
    }
}
