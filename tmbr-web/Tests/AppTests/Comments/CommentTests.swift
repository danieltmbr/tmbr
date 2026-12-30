@testable import Backend
import VaporTesting
import Testing
import Fluent
import SQLKit
import Vapor
import WebAuth
import TmbrCore

@Suite("Comments", .serialized)
struct CommentTests {

    // MARK: - Approval

    @Test("A user's first comment is pending; once approved, later comments publish instantly")
    func firstCommentNeedsApproval() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let (_, admin) = try await makeTestUser(role: .admin, on: app)
            let (_, reader) = try await makeTestUser(on: app)
            let post = try await makePost(by: author, on: app)

            let first = try await comment("First!", on: .post(post), as: reader, app: app)
            #expect(first.status == .pending)

            try await moderate(first.id, to: .published, as: admin, app: app)

            let second = try await comment("Second", on: .post(post), as: reader, app: app)
            #expect(second.status == .published)
        }
    }

    @Test("The target's owner and admins skip approval")
    func ownerAndAdminSkipApproval() async throws {
        try await withTestApp { app in
            let (author, authorHeaders) = try await makeTestUser(role: .author, on: app)
            let (_, admin) = try await makeTestUser(role: .admin, on: app)
            let post = try await makePost(by: author, on: app)

            #expect(try await comment("Thanks for reading", on: .post(post), as: authorHeaders, app: app).status == .published)
            #expect(try await comment("Admin here", on: .post(post), as: admin, app: app).status == .published)
        }
    }

    @Test("Approval on a post comment trusts the user on catalogue items too")
    func trustIsGlobal() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let (_, admin) = try await makeTestUser(role: .admin, on: app)
            let (_, reader) = try await makeTestUser(on: app)
            let post = try await makePost(by: author, on: app)
            let item = try await makePreview(owner: author, access: .public, kind: .orphan, on: app)

            let first = try await comment("On a post", on: .post(post), as: reader, app: app)
            try await moderate(first.id, to: .published, as: admin, app: app)

            let onItem = try await comment("On an item", on: .catalogueItem(item), as: reader, app: app)
            #expect(onItem.status == .published)
        }
    }

    @Test("Pending comments are visible to their author and admins; hidden ones to nobody")
    func pendingAndHiddenVisibility() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let (_, admin) = try await makeTestUser(role: .admin, on: app)
            let (_, reader) = try await makeTestUser(on: app)
            let (_, other) = try await makeTestUser(on: app)
            let post = try await makePost(by: author, on: app)
            let pending = try await comment("Waiting", on: .post(post), as: reader, app: app)

            #expect(try await list(.post(post), as: reader, app: app).count == 1)
            #expect(try await list(.post(post), as: admin, app: app).map(\.id) == [pending.id])
            #expect(try await list(.post(post), as: other, app: app).isEmpty)
            #expect(try await list(.post(post), as: HTTPHeaders(), app: app).isEmpty)

            try await moderate(pending.id, to: .hidden, as: admin, app: app)
            #expect(try await list(.post(post), as: reader, app: app).isEmpty)
            #expect(try await list(.post(post), as: admin, app: app).isEmpty)
        }
    }

    @Test("Admins approve pending comments in place on the post page")
    func inlineModeration() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let (_, admin) = try await makeTestUser(role: .admin, on: app)
            let (_, reader) = try await makeTestUser(on: app)
            let (_, other) = try await makeTestUser(on: app)
            let post = try await makePost(by: author, on: app)
            let pending = try await comment("Please approve", on: .post(post), as: reader, app: app)
            let moderateAction = "action=\"/comments/\(pending.id)/moderate\""

            try await app.testing().test(.GET, "/posts/\(post)", headers: reader) { res async in
                let body = res.body.string
                #expect(body.contains("This is only needed for your first comment"))
                #expect(!body.contains(moderateAction), "Only admins moderate")
            }

            var csrf = ""
            try await app.testing().test(.GET, "/posts/\(post)", headers: admin) { res async in
                let body = res.body.string
                #expect(body.contains("Please approve"))
                #expect(body.contains(moderateAction))
                #expect(body.contains("name=\"returnPath\" value=\"/posts/\(post)#comments\""))
                #expect(!body.contains("This is only needed for your first comment"), "That notice is for the commenter")
                csrf = formToken(in: body)
            }
            #expect(!csrf.isEmpty)

            try await app.testing().test(.POST, "/comments/\(pending.id)/moderate", headers: admin, beforeRequest: { req in
                struct ModerationForm: Content { let _csrf: String; let status: String; let returnPath: String }
                try req.content.encode(
                    ModerationForm(_csrf: csrf, status: "published", returnPath: "/posts/\(post)#comments"),
                    as: .urlEncodedForm
                )
            }) { res async in
                #expect(res.status == .seeOther)
                #expect(res.headers.first(name: "Location") == "/posts/\(post)#comments")
            }

            #expect(try await list(.post(post), as: other, app: app).map(\.id) == [pending.id])
        }
    }

    @Test("The moderation queue lists pending comments on every target, oldest first, for admins only")
    func moderationQueue() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let (_, admin) = try await makeTestUser(role: .admin, on: app)
            let (_, reader) = try await makeTestUser(on: app)
            let post = try await makePost(by: author, on: app)
            let item = try await makePreview(owner: author, access: .public, kind: .orphan, on: app)
            let first = try await comment("On the post", on: .post(post), as: reader, app: app)
            let second = try await comment("On the item", on: .catalogueItem(item), as: reader, app: app)

            try await app.testing().test(.GET, "/api/comments/pending", headers: reader) { res async in
                #expect(res.status == .forbidden)
            }
            try await app.testing().test(.GET, "/api/comments/pending", headers: admin) { res async throws in
                #expect(res.status == .ok)
                let queue = try res.content.decode([CommentResponse].self)
                #expect(queue.map(\.id) == [first.id, second.id])
            }
        }
    }

    @Test("The post page explains that approval is a one-time step")
    func pageExplainsOneTimeApproval() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let (_, admin) = try await makeTestUser(role: .admin, on: app)
            let (_, reader) = try await makeTestUser(on: app)
            let post = try await makePost(by: author, on: app)
            let firstNotice = "Your first comment will be reviewed before it appears."
            let pendingNotice = "This is only needed for your first comment"

            try await app.testing().test(.GET, "/posts/\(post)", headers: reader) { res async in
                #expect(res.status == .ok)
                #expect(res.body.string.contains(firstNotice))
            }

            let first = try await comment("Hello", on: .post(post), as: reader, app: app)
            try await app.testing().test(.GET, "/posts/\(post)", headers: reader) { res async in
                #expect(res.body.string.contains(pendingNotice))
            }

            try await moderate(first.id, to: .published, as: admin, app: app)
            try await app.testing().test(.GET, "/posts/\(post)", headers: reader) { res async in
                let body = res.body.string
                #expect(!body.contains(firstNotice))
                #expect(!body.contains(pendingNotice))
                #expect(body.contains("Hello"))
            }
        }
    }

    @Test("Own comments edit inline: the edit form re-renders the page with the updated comment under the same anchor")
    func inlineEditRoundTrip() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let post = try await makePost(by: author, on: app)
            let (_, reader) = try await makeTestUser(on: app)
            let created = try await comment("First draft", on: .post(post), as: reader, app: app)
            let anchor = "comment-\(created.id.uuidString)"

            var csrf = ""
            try await app.testing().test(.GET, "/posts/\(post)", headers: reader) { res async in
                let body = res.body.string
                #expect(body.contains("<span>1 comment</span>"))
                #expect(body.contains("<details id=\"comments\" >"), "The section starts closed")
                #expect(body.contains("<li id=\"\(anchor)\">"))
                #expect(body.contains("<span class=\"published-date\">"))
                #expect(body.contains("aria-label=\"Edit comment\""))
                #expect(body.contains("action=\"/comments/\(created.id)/edit\""))
                #expect(body.contains("aria-label=\"Post comment\""))
                csrf = formToken(in: body)
            }
            #expect(!csrf.isEmpty)

            var location = ""
            try await app.testing().test(.POST, "/comments/\(created.id)/edit", headers: reader, beforeRequest: { req in
                struct EditForm: Content { let _csrf: String; let body: String }
                try req.content.encode(EditForm(_csrf: csrf, body: "Second thought"), as: .urlEncodedForm)
            }) { res async in
                #expect(res.status == .seeOther)
                location = res.headers.first(name: "Location") ?? ""
            }
            #expect(location == "/posts/\(post)#\(anchor)")

            try await app.testing().test(.GET, "/posts/\(post)", headers: reader) { res async in
                let body = res.body.string
                #expect(body.contains("<li id=\"\(anchor)\">"))
                #expect(body.contains("Second thought"))
                #expect(body.contains("· edited"))
            }
        }
    }

    @Test("The closed section says how many comments there are, or invites the first one")
    func sectionSummary() async throws {
        try await withTestApp { app in
            let (author, authorHeaders) = try await makeTestUser(role: .author, on: app)
            let post = try await makePost(by: author, on: app)

            for expected in ["Add a comment", "1 comment", "2 comments"] {
                try await app.testing().test(.GET, "/posts/\(post)") { res async in
                    #expect(res.body.string.contains("<span>\(expected)</span>"))
                }
                _ = try await comment("Hello", on: .post(post), as: authorHeaders, app: app)
            }
        }
    }

    @Test("Signed-out visitors see a sign-in link that returns to the comments")
    func signedOutSeesSignInLink() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let post = try await makePost(by: author, on: app)
            try await app.testing().test(.GET, "/posts/\(post)") { res async in
                let body = res.body.string
                #expect(body.contains("Sign in to comment"))
                #expect(body.contains("redirectReturn=/posts/\(post)%23comments"))
            }
        }
    }

    // MARK: - Abuse limits

    @Test("Commenting too quickly is rate limited")
    func rateLimit() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let (_, reader) = try await makeTestUser(on: app)
            let post = try await makePost(by: author, on: app)
            for index in 1...5 {
                _ = try await comment("Comment \(index)", on: .post(post), as: reader, app: app)
            }
            try await app.testing().test(.POST, "/api/posts/\(post)/comments", headers: reader, beforeRequest: { req in
                try req.content.encode(CommentPayload(body: "One too many"))
            }) { res async in
                #expect(res.status == .tooManyRequests)
            }
        }
    }

    @Test("Empty and overlong comments are rejected")
    func bodyValidation() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let (_, reader) = try await makeTestUser(on: app)
            let post = try await makePost(by: author, on: app)
            for body in ["   \n ", String(repeating: "a", count: 2_001)] {
                try await app.testing().test(.POST, "/api/posts/\(post)/comments", headers: reader, beforeRequest: { req in
                    try req.content.encode(CommentPayload(body: body))
                }) { res async in
                    #expect(res.status == .badRequest)
                }
            }
        }
    }

    @Test("A user without any name must choose a display name first")
    func displayNameRequired() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let (_, nameless) = try await makeTestUser(firstName: nil, lastName: nil, on: app)
            let post = try await makePost(by: author, on: app)

            try await app.testing().test(.POST, "/api/posts/\(post)/comments", headers: nameless, beforeRequest: { req in
                try req.content.encode(CommentPayload(body: "Hi"))
            }) { res async in
                #expect(res.status == .forbidden)
            }

            try await app.testing().test(.PUT, "/api/account/display-name", headers: nameless, beforeRequest: { req in
                try req.content.encode(DisplayNamePayload(displayName: "  Night   Owl "))
            }) { res async throws in
                #expect(res.status == .ok)
                #expect(try res.content.decode(UserResponse.self).displayName == "Night Owl")
            }

            let created = try await comment("Hi", on: .post(post), as: nameless, app: app)
            #expect(created.author.displayName == "Night Owl")
        }
    }

    // MARK: - Target access

    @Test("Draft posts don't accept comments")
    func draftPostRejected() async throws {
        try await withTestApp { app in
            let (author, authorHeaders) = try await makeTestUser(role: .author, on: app)
            let post = try await makePost(by: author, state: .draft, on: app)
            try await app.testing().test(.POST, "/api/posts/\(post)/comments", headers: authorHeaders, beforeRequest: { req in
                try req.content.encode(CommentPayload(body: "Too early"))
            }) { res async in
                #expect(res.status == .forbidden)
            }
        }
    }

    @Test("Private catalogue items accept comments only from people who can see them")
    func privateCatalogueItem() async throws {
        try await withTestApp { app in
            let (owner, ownerHeaders) = try await makeTestUser(on: app)
            let (_, stranger) = try await makeTestUser(on: app)
            let item = try await makePreview(owner: owner, access: .private, kind: .orphan, on: app)

            try await app.testing().test(.POST, "/api/catalogue/item/\(item)/comments", headers: stranger, beforeRequest: { req in
                try req.content.encode(CommentPayload(body: "Let me in"))
            }) { res async in
                #expect(res.status == .forbidden)
            }
            #expect(try await comment("My own item", on: .catalogueItem(item), as: ownerHeaders, app: app).status == .published)
        }
    }

    @Test("Shallow (promotable) catalogue items don't accept comments")
    func shallowItemRejected() async throws {
        try await withTestApp { app in
            let (owner, ownerHeaders) = try await makeTestUser(on: app)
            let track = try await makePreview(owner: owner, access: .public, kind: .promotable, on: app)
            try await app.testing().test(.POST, "/api/catalogue/item/\(track)/comments", headers: ownerHeaders, beforeRequest: { req in
                try req.content.encode(CommentPayload(body: "Placeholder"))
            }) { res async in
                #expect(res.status == .badRequest)
            }
        }
    }

    // MARK: - Ownership

    @Test("Only the author edits; the page owner can delete; only admins moderate")
    func ownershipRules() async throws {
        try await withTestApp { app in
            let (author, authorHeaders) = try await makeTestUser(role: .author, on: app)
            let (_, reader) = try await makeTestUser(on: app)
            let (_, other) = try await makeTestUser(on: app)
            let post = try await makePost(by: author, on: app)
            let created = try await comment("Original", on: .post(post), as: reader, app: app)

            try await app.testing().test(.PATCH, "/api/comments/\(created.id)", headers: other, beforeRequest: { req in
                try req.content.encode(CommentPayload(body: "Hijacked"))
            }) { res async in
                #expect(res.status == .forbidden)
            }

            try await app.testing().test(.PATCH, "/api/comments/\(created.id)", headers: reader, beforeRequest: { req in
                try req.content.encode(CommentPayload(body: "Fixed a typo"))
            }) { res async throws in
                #expect(res.status == .ok)
                let edited = try res.content.decode(CommentResponse.self)
                #expect(edited.body == "Fixed a typo")
                #expect(edited.edited != nil)
            }

            try await app.testing().test(.POST, "/api/comments/\(created.id)/moderate", headers: authorHeaders, beforeRequest: { req in
                try req.content.encode(CommentModerationPayload(status: .published))
            }) { res async in
                #expect(res.status == .forbidden)
            }

            try await app.testing().test(.DELETE, "/api/comments/\(created.id)", headers: other) { res async in
                #expect(res.status == .forbidden)
            }
            try await app.testing().test(.DELETE, "/api/comments/\(created.id)", headers: authorHeaders) { res async in
                #expect(res.status == .noContent)
            }
        }
    }

    // MARK: - Schema

    @Test("Deleting a post or catalogue item deletes its comments")
    func cascadeDelete() async throws {
        try await withTestApp { app in
            let (author, authorHeaders) = try await makeTestUser(role: .author, on: app)
            let post = try await makePost(by: author, on: app)
            let item = try await makePreview(owner: author, access: .public, kind: .orphan, on: app)
            _ = try await comment("On post", on: .post(post), as: authorHeaders, app: app)
            _ = try await comment("On item", on: .catalogueItem(item), as: authorHeaders, app: app)
            #expect(try await Comment.query(on: app.db).count() == 2)

            try await Post.find(post, on: app.db)?.delete(on: app.db)
            #expect(try await Comment.query(on: app.db).count() == 1)

            try await Preview.find(item, on: app.db)?.delete(on: app.db)
            #expect(try await Comment.query(on: app.db).count() == 0)
        }
    }

    @Test("The database rejects a comment with no target or two targets")
    func singleTargetConstraint() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let post = try await makePost(by: author, on: app)
            let item = try await makePreview(owner: author, access: .public, kind: .orphan, on: app)
            let sql = try #require(app.db as? SQLDatabase)
            let authorID = try author.requireID()

            await #expect(throws: (any Error).self) {
                try await sql.raw("""
                    INSERT INTO comments (id, author_id, body, status, created_at)
                    VALUES (\(bind: UUID()), \(bind: authorID), 'x', 'published', now())
                    """).run()
            }
            await #expect(throws: (any Error).self) {
                try await sql.raw("""
                    INSERT INTO comments (id, post_id, preview_id, author_id, body, status, created_at)
                    VALUES (\(bind: UUID()), \(bind: post), \(bind: item), \(bind: authorID), 'x', 'published', now())
                    """).run()
            }
        }
    }

    // MARK: - Helpers

    private func makePost(by author: User, state: PostState = .published, on app: Application) async throws -> PostID {
        let post = Post(authorID: try author.requireID(), content: "Body", state: state, title: "A post")
        try await post.save(on: app.db)
        return try post.requireID()
    }

    private func makePreview(owner: User, access: Access, kind: CatalogueCategoryKind, on app: Application) async throws -> PreviewID {
        let category = try #require(try await CatalogueCategory.query(on: app.db).filter(\.$kind == kind).first())
        let preview = Preview(
            id: UUID(),
            parentID: nil,
            parentAccess: access,
            parentOwner: try owner.requireID(),
            categoryID: try category.requireID()
        )
        preview.primaryInfo = "An item"
        preview.externalLinks = []
        try await preview.create(on: app.db)
        return try preview.requireID()
    }

    private func path(for target: CommentTarget) -> String {
        switch target {
        case .post(let id): "/api/posts/\(id)/comments"
        case .catalogueItem(let id): "/api/catalogue/item/\(id)/comments"
        }
    }

    private func comment(_ body: String, on target: CommentTarget, as headers: HTTPHeaders, app: Application) async throws -> CommentResponse {
        var response: CommentResponse?
        try await app.testing().test(.POST, path(for: target), headers: headers, beforeRequest: { req in
            try req.content.encode(CommentPayload(body: body))
        }) { res async throws in
            #expect(res.status == .created, "\(res.body.string)")
            response = try res.content.decode(CommentResponse.self)
        }
        return try #require(response)
    }

    private func list(_ target: CommentTarget, as headers: HTTPHeaders, app: Application) async throws -> [CommentResponse] {
        var items: [CommentResponse] = []
        try await app.testing().test(.GET, path(for: target), headers: headers) { res async throws in
            #expect(res.status == .ok)
            items = try res.content.decode(PageResult<CommentResponse>.self).items
        }
        return items
    }

    /// The CSRF token of the first form on a rendered page.
    private func formToken(in body: String) -> String {
        guard let range = body.range(of: "name=\"_csrf\" value=\"") else { return "" }
        let end = body[range.upperBound...].firstIndex(of: "\"") ?? body.endIndex
        return String(body[range.upperBound..<end])
    }

    private func moderate(_ id: CommentID, to status: CommentStatus, as headers: HTTPHeaders, app: Application) async throws {
        try await app.testing().test(.POST, "/api/comments/\(id)/moderate", headers: headers, beforeRequest: { req in
            try req.content.encode(CommentModerationPayload(status: status))
        }) { res async in
            #expect(res.status == .ok)
        }
    }
}
