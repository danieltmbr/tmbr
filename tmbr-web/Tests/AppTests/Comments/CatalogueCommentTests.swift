@testable import Backend
import VaporTesting
import Testing
import Fluent
import TmbrCore
import Vapor
import WebAuth

@Suite("Comments — catalogue pages", .serialized)
struct CatalogueCommentTests {

    @Test("Every kind of item shows its comments and the form on its own page", arguments: ["songs", "albums", "books", "movies", "podcasts", "playlists"])
    func itemPages(route: String) async throws {
        try await withTestApp { app in
            let (owner, ownerHeaders) = try await makeTestUser(role: .author, on: app)
            let item = try await makeItem(route, ownerID: try owner.requireID(), access: .public, on: app)
            try await post("From the owner", on: item.previewID, headers: ownerHeaders, app: app)

            let visitor = try await get(item.path, on: app)
            #expect(visitor.status == .ok)
            #expect(visitor.body.string.contains("From the owner"))
            #expect(visitor.body.string.contains("Sign in to comment"))

            let page = try await get(item.path, headers: ownerHeaders, on: app)
            #expect(page.body.string.contains("action=\"/catalogue/item/\(item.previewID.uuidString)/comments\""))
            #expect(page.body.string.contains("/Scripts/Comments/comments.js"))
        }
    }

    @Test("Posting from a book's page leads back to that page, through the item's address")
    func postingReturnsToPage() async throws {
        try await withTestApp { app in
            let (owner, headers) = try await makeTestUser(role: .author, on: app)
            let book = try await makeItem("books", ownerID: try owner.requireID(), access: .public, on: app)
            let page = try await get(book.path, headers: headers, on: app)
            let field = try #require(page.body.string.firstMatch(of: #/name="_csrf" value="([^"]+)"/#))

            struct Form: Content {
                let _csrf: String
                let body: String
            }
            let form = Form(_csrf: String(field.1), body: "What a book")
            var location = ""
            try await app.testing().test(.POST, "/catalogue/item/\(book.previewID)/comments", headers: headers, beforeRequest: { req in
                try req.content.encode(form, as: .urlEncodedForm)
            }) { res async in
                #expect(res.status == .seeOther)
                location = res.headers.first(name: .location) ?? ""
            }
            // The browser carries the fragment over to the next redirect.
            let parts = location.split(separator: "#", maxSplits: 1)
            try #require(parts.count == 2)
            let next = try await get(String(parts[0]), headers: headers, on: app)
            #expect(next.headers.first(name: .location) == book.path)
            let updated = try await get(book.path, headers: headers, on: app)
            #expect(updated.body.string.contains("id=\"\(parts[1])\""))
            #expect(updated.body.string.contains("What a book"))
        }
    }

    @Test("The item's address doesn't reveal a private item's page")
    func privateItem() async throws {
        try await withTestApp { app in
            let (owner, ownerHeaders) = try await makeTestUser(role: .author, on: app)
            let (_, stranger) = try await makeTestUser(on: app)
            let book = try await makeItem("books", ownerID: try owner.requireID(), access: .private, on: app)
            let address = "/catalogue/item/\(book.previewID)"

            #expect(try await get(address, headers: ownerHeaders, on: app).headers.first(name: .location) == book.path)
            for headers in [HTTPHeaders(), stranger] {
                let response = try await get(address, headers: headers, on: app)
                #expect(response.status != .ok)
                #expect(response.headers.first(name: .location)?.contains(book.path) != true)
            }
        }
    }

    @Test("Items without a page of their own take comments at the item's address; tracks don't take any")
    func previewOnlyItems() async throws {
        try await withTestApp { app in
            let (owner, headers) = try await makeTestUser(role: .author, on: app)
            let ownerID = try owner.requireID()
            let orphan = try await get("/catalogue/item/\(makePreview(.orphan, ownerID: ownerID, on: app))", headers: headers, on: app)
            #expect(orphan.status == .ok)
            #expect(orphan.body.string.contains("id=\"comment-form\""))

            let track = try await get("/catalogue/item/\(makePreview(.promotable, ownerID: ownerID, on: app))", headers: headers, on: app)
            #expect(track.status == .ok)
            #expect(!track.body.string.contains("id=\"comments\""))
        }
    }

    // MARK: - Helpers

    private func makeItem(_ route: String, ownerID: UserID, access: Access, on app: Application) async throws -> (path: String, previewID: PreviewID) {
        switch route {
        case "songs":
            try await create(Song(access: access, album: nil, artist: "Someone", artwork: nil, genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], title: "An item"), route: route, on: app)
        case "albums":
            try await create(Album(access: access, artist: "Someone", artwork: nil, genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], title: "An item"), route: route, on: app)
        case "books":
            try await create(Book(access: access, author: "Someone", cover: nil, genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], title: "An item"), route: route, on: app)
        case "movies":
            try await create(Movie(access: access, cover: nil, director: nil, genre: nil, owner: ownerID, releaseDate: .now, resourceURLs: [], title: "An item"), route: route, on: app)
        case "podcasts":
            try await create(Podcast(access: access, artwork: nil, episodeNumber: nil, episodeTitle: "An item", genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], seasonNumber: nil, title: "A show"), route: route, on: app)
        default:
            try await create(Playlist(access: access, artwork: nil, description: nil, owner: ownerID, resourceURLs: [], title: "An item"), route: route, on: app)
        }
    }

    /// The item and its preview reference each other through deferred foreign keys.
    private func create(_ item: some Previewable, route: String, on app: Application) async throws -> (path: String, previewID: PreviewID) {
        try await app.db.transaction { database in try await item.save(on: database) }
        let previewID = try #require(try await Preview.query(on: app.db).first()).requireID()
        return ("/\(route)/\(try item.requireID())", previewID)
    }

    private func makePreview(_ kind: CatalogueCategoryKind, ownerID: UserID, on app: Application) async throws -> PreviewID {
        let category = try #require(try await CatalogueCategory.query(on: app.db).filter(\.$kind == kind).first())
        let preview = Preview(id: UUID(), parentID: nil, parentAccess: .public, parentOwner: ownerID, categoryID: try category.requireID())
        preview.primaryInfo = "An item"
        preview.externalLinks = []
        try await preview.create(on: app.db)
        return try preview.requireID()
    }

    private func post(_ body: String, on previewID: PreviewID, headers: HTTPHeaders, app: Application) async throws {
        try await app.testing().test(.POST, "/api/catalogue/item/\(previewID)/comments", headers: headers, beforeRequest: { req in
            try req.content.encode(CommentPayload(body: body))
        }) { res async in
            #expect(res.status == .created, "\(res.body.string)")
        }
    }

    private func get(_ path: String, headers: HTTPHeaders = [:], on app: Application) async throws -> TestingHTTPResponse {
        try await app.testing().sendRequest(.GET, path, headers: headers)
    }
}
