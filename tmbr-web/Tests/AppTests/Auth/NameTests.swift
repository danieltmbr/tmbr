@testable import Backend
import VaporTesting
import Testing
import Fluent
import FluentSQL
import Foundation
import Vapor
import WebAuth
import TmbrCore

/// The display name is public, the full name is not, and nobody can pass for the site's author.
@Suite("Auth — names", .serialized)
struct NameTests {

    // MARK: - Full name

    @Test("The full name survives a second sign-in and a new display name")
    func fullNameNeverChanges() async throws {
        try await withTestApp { app in
            func signIn(_ first: String?, _ last: String?) async throws -> User {
                try await User.findOrCreate(in: app.db, appleID: "apple-1", email: nil, firstName: first, lastName: last)
            }
            let user = try await signIn("Jane", "Doe")
            #expect(user.displayName == nil)
            let headers = try await sessionHeaders(for: user, on: app)
            #expect(try await rename(to: "Night Owl", as: headers, app: app) == .ok)

            let again = try await signIn("Someone", "Else")
            #expect(again.id == user.id)
            #expect(again.fullName == "Jane Doe")
            #expect(again.displayName == "Night Owl")
        }
    }

    @Test("Apple's name is shortened and cleaned before it is stored")
    func appleNameIsCleaned() async throws {
        try await withTestApp { app in
            let user = try await User.findOrCreate(
                in: app.db, appleID: "apple-1", email: nil,
                firstName: "Ja\u{0}ne\n\u{202E}Ann", lastName: String(repeating: "x", count: 5_000)
            )
            #expect(user.firstName == "Jane Ann")
            #expect(user.lastName?.count == 100)
        }
    }

    @Test("A reader's full name is only on the pending comments page and their own profile")
    func fullNameIsPrivate() async throws {
        try await withTestApp { app in
            let (author, authorHeaders) = try await makeTestUser(role: .admin, firstName: "Site", lastName: "Owner", displayName: "Owner", on: app)
            let (_, reader) = try await makeTestUser(firstName: "Secretia", lastName: "Hidden", displayName: "Night Owl", on: app)
            let post = try await makePost(by: author, on: app)
            let id = try await comment(on: post, as: reader, app: app).id

            try await app.testing().test(.GET, "/comments/pending", headers: authorHeaders) { res async in
                #expect(res.body.string.contains("Night Owl (full name: Secretia Hidden)"))
            }
            try await approve(id, as: authorHeaders, app: app)

            for path in ["/posts/\(post)", "/api/posts/\(post)/comments", "/api/posts"] {
                try await app.testing().test(.GET, path) { res async in
                    #expect(res.status == .ok)
                    #expect(!res.body.string.contains("Secretia"))
                    #expect(!res.body.string.contains("Hidden"))
                }
            }
        }
    }

    @Test("A reader's own account response leaves the full name out; an author's name stays public")
    func userResponseHidesReaders() async throws {
        try await withTestApp { app in
            let (reader, _) = try await makeTestUser(on: app)
            let (author, _) = try await makeTestUser(role: .author, on: app)
            #expect(UserResponse(user: reader).firstName == nil)
            #expect(UserResponse(user: reader).lastName == nil)
            #expect(UserResponse(user: author).firstName == "Test")
        }
    }

    // MARK: - Author mark

    @Test("Only the role marks an author, not a name")
    func authorMark() async throws {
        try await withTestApp { app in
            let (author, authorHeaders) = try await makeTestUser(role: .admin, displayName: "Daniel Tombor", on: app)
            let (_, reader) = try await makeTestUser(displayName: nil, on: app)
            #expect(try await rename(to: "Daniel Tombor", as: reader, app: app) == .ok)
            let post = try await makePost(by: author, on: app)

            let id = try await comment(on: post, as: reader, app: app).id
            try await approve(id, as: authorHeaders, app: app)
            try await app.testing().test(.GET, "/posts/\(post)") { res async in
                #expect(res.body.string.contains("<span>Daniel Tombor</span>"))
                #expect(!res.body.string.contains("Daniel Tombor, author"))
            }
            _ = try await comment(on: post, as: authorHeaders, app: app)
            try await app.testing().test(.GET, "/posts/\(post)") { res async in
                #expect(res.body.string.contains("<span>Daniel Tombor, author</span>"))
            }
        }
    }

    @Test("A display name can't contain a comma or something that looks like one", arguments: [
        "Daniel Tombor, author", "Daniel Tombor， author", "Daniel Tombor‚ author"
    ])
    func commaIsRejected(name: String) async throws {
        try await withAuthenticatedApp { app, headers in
            let status = try await rename(to: name, as: headers, app: app)
            #expect(status == .badRequest)
        }
    }

    // MARK: - Approval after a new name

    @Test("After a new name the next comment waits; once approved, the following one doesn't")
    func newNameNeedsApproval() async throws {
        try await withTestApp { app in
            let (author, admin) = try await makeTestUser(role: .admin, on: app)
            let (_, reader) = try await makeTestUser(displayName: "First", on: app)
            let post = try await makePost(by: author, on: app)
            try await approve(try await comment(on: post, as: reader, app: app).id, as: admin, app: app)
            #expect(try await comment(on: post, as: reader, app: app).status == .published)

            #expect(try await rename(to: "First", as: reader, app: app) == .ok)
            #expect(try await comment(on: post, as: reader, app: app).status == .published, "Same name: nothing changes")

            #expect(try await rename(to: "Second", as: reader, app: app) == .ok)
            try await app.testing().test(.GET, "/posts/\(post)", headers: reader) { res async in
                #expect(res.body.string.contains("You changed your name, so your next comment will be reviewed"))
                #expect(!res.body.string.contains("Your first comment will be reviewed"))
            }
            let held = try await comment(on: post, as: reader, app: app)
            #expect(held.status == .pending)
            try await approve(held.id, as: admin, app: app)
            #expect(try await comment(on: post, as: reader, app: app).status == .published)
        }
    }

    @Test("The author changes their name without needing approval")
    func authorIsTrusted() async throws {
        try await withTestApp { app in
            let (author, headers) = try await makeTestUser(role: .author, on: app)
            let post = try await makePost(by: author, on: app)
            #expect(try await rename(to: "Another Name", as: headers, app: app) == .ok)
            #expect(try await comment(on: post, as: headers, app: app).status == .published)
        }
    }

    // MARK: - Migration

    @Test("The migration copies the full name into empty display names, without commas")
    func migrationKeepsNames() async throws {
        try await withTestApp { app in
            let (unnamed, _) = try await makeTestUser(firstName: "Jane", lastName: "Doe, Jr.", displayName: nil, on: app)
            let (nameless, _) = try await makeTestUser(firstName: nil, lastName: nil, displayName: nil, on: app)
            let (named, _) = try await makeTestUser(firstName: "John", displayName: "Night Owl", on: app)
            let (posing, _) = try await makeTestUser(displayName: "Daniel Tombor, author", on: app)

            // In a transaction that is rolled back, so the shared schema never changes.
            struct Rollback: Error {}
            var names: [String?] = []
            do {
                try await app.db.transaction { database in
                    let migration = AddUserDisplayNameChangedAt()
                    try await migration.revert(on: database)
                    try await migration.prepare(on: database)
                    for user in [unnamed, nameless, named, posing] {
                        let stored = try #require(try await User.find(user.requireID(), on: database))
                        #expect(stored.displayNameChangedAt == nil)
                        names.append(stored.displayName)
                    }
                    throw Rollback()
                }
            } catch is Rollback {}
            #expect(names == ["Jane Doe Jr.", nil, "Night Owl", "Daniel Tombor author"])
        }
    }

    // MARK: - Helpers

    private func makePost(by author: User, on app: Application) async throws -> PostID {
        let post = Post(authorID: try author.requireID(), content: "Body", state: .published, title: "A post", type: .essay)
        try await post.save(on: app.db)
        return try post.requireID()
    }

    private func comment(on post: PostID, as headers: HTTPHeaders, app: Application) async throws -> CommentResponse {
        var response: CommentResponse?
        try await app.testing().test(.POST, "/api/posts/\(post)/comments", headers: headers, beforeRequest: { req in
            try req.content.encode(CommentPayload(body: "Hello"))
        }) { res async throws in
            #expect(res.status == .created, "\(res.body.string)")
            response = try res.content.decode(CommentResponse.self)
        }
        return try #require(response)
    }

    private func approve(_ id: CommentID, as headers: HTTPHeaders, app: Application) async throws {
        try await app.testing().test(.POST, "/api/comments/\(id)/moderate", headers: headers, beforeRequest: { req in
            try req.content.encode(CommentModerationPayload(status: .published))
        }) { res async in
            #expect(res.status == .ok)
        }
    }

    private func rename(to name: String, as headers: HTTPHeaders, app: Application) async throws -> HTTPStatus {
        var status = HTTPStatus.internalServerError
        try await app.testing().test(.PUT, "/api/account/display-name", headers: headers, beforeRequest: { req in
            try req.content.encode(DisplayNamePayload(displayName: name))
        }) { res async in
            status = res.status
        }
        return status
    }
}
