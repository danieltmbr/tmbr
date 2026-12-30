@testable import Backend
import VaporTesting
import Testing
import Fluent
import SQLKit
import TmbrCore
import Vapor
import WebAuth

/// `Preview.parentAccess` is a copy of the item's access, and what the catalogue filters by.
@Suite("Catalogue — item access", .serialized)
struct ItemAccessTests {

    @Test("The preview follows the item's access", arguments: ["song", "album", "book", "movie", "podcast", "playlist"])
    func previewFollowsItem(type: String) async throws {
        try await withTestApp { app in
            let (owner, _) = try await makeTestUser(role: .author, on: app)
            let ownerID = try owner.requireID()
            switch type {
            case "song":
                let song = Song(access: .public, album: nil, artist: "Someone", artwork: nil, genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], title: "An item")
                try await expectPreviewFollows(song, setAccess: { song.access = $0 }, on: app)
            case "album":
                let album = makeAlbum(ownerID: ownerID)
                try await expectPreviewFollows(album, setAccess: { album.access = $0 }, on: app)
            case "book":
                let book = makeBook(ownerID: ownerID)
                try await expectPreviewFollows(book, setAccess: { book.access = $0 }, on: app)
            case "movie":
                let movie = Movie(access: .public, cover: nil, director: nil, genre: nil, owner: ownerID, releaseDate: .now, resourceURLs: [], title: "An item")
                try await expectPreviewFollows(movie, setAccess: { movie.access = $0 }, on: app)
            case "podcast":
                let podcast = Podcast(access: .public, artwork: nil, episodeNumber: nil, episodeTitle: "An item", genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], seasonNumber: nil, title: "A show")
                try await expectPreviewFollows(podcast, setAccess: { podcast.access = $0 }, on: app)
            default:
                let playlist = Playlist(access: .public, artwork: nil, description: nil, owner: ownerID, resourceURLs: [], title: "An item")
                try await expectPreviewFollows(playlist, setAccess: { playlist.access = $0 }, on: app)
            }
        }
    }

    @Test("Making a book private in the editor hides it from everyone but its owner")
    func editorHidesPrivateItem() async throws {
        try await withTestApp { app in
            let (owner, headers) = try await makeTestUser(role: .author, on: app)
            let book = makeBook(ownerID: try owner.requireID())
            try await create(book, on: app)
            let path = "/catalogue/item/\(book.$preview.id)"
            let api = "/api/catalogue/item/\(book.$preview.id)"

            #expect(try await status(of: path, on: app) == .ok)
            #expect(try await catalogue(on: app).contains("An item"))

            try await submitEditor(for: book, access: .private, headers: headers, on: app)

            #expect(try await status(of: path, on: app) != .ok)
            #expect(try await status(of: api, on: app) == .unauthorized)
            #expect(try await !catalogue(on: app).contains("An item"))
            #expect(try await status(of: path, headers: headers, on: app) == .ok)

            try await submitEditor(for: book, access: .public, headers: headers, on: app)
            #expect(try await status(of: path, on: app) == .ok)
        }
    }

    @Test("Unpromoted tracks follow their album; songs promoted from it and other albums' tracks don't")
    func tracksFollowAlbum() async throws {
        try await withTestApp { app in
            let (owner, _) = try await makeTestUser(role: .author, on: app)
            let ownerID = try owner.requireID()
            let album = makeAlbum(ownerID: ownerID)
            let other = makeAlbum(ownerID: ownerID)
            try await create(album, on: app)
            try await create(other, on: app)
            let track = try await makeEntry("track", in: album, ownerID: ownerID, on: app)
            let promoted = try await makeEntry("song", in: album, ownerID: ownerID, on: app)
            let unrelated = try await makeEntry("track", in: other, ownerID: ownerID, on: app)

            album.access = .private
            try await album.save(on: app.db)
            #expect(try await access(of: track, on: app) == .private)
            #expect(try await access(of: promoted, on: app) == .public)
            #expect(try await access(of: unrelated, on: app) == .public)

            album.access = .public
            try await album.save(on: app.db)
            #expect(try await access(of: track, on: app) == .public)
        }
    }

    @Test("The migration repairs previews, tracks and notes saved before the fix")
    func migrationRepairsExistingRows() async throws {
        try await withTestApp { app in
            let (owner, _) = try await makeTestUser(role: .author, on: app)
            let ownerID = try owner.requireID()
            let album = makeAlbum(ownerID: ownerID)
            let book = makeBook(ownerID: ownerID)
            try await create(album, on: app)
            try await create(book, on: app)
            let track = try await makeEntry("track", in: album, ownerID: ownerID, on: app)
            let promoted = try await makeEntry("song", in: album, ownerID: ownerID, on: app)
            let hiddenNote = Note(attachmentID: album.$preview.id, authorID: ownerID, access: .public, body: "Hidden")
            let publicNote = Note(attachmentID: book.$preview.id, authorID: ownerID, access: .public, body: "Visible")
            try await hiddenNote.save(on: app.db)
            try await publicNote.save(on: app.db)

            // Straight to the table, past the middleware: the state the bug left behind.
            let sql = try #require(app.db as? SQLDatabase)
            try await sql.raw("UPDATE albums SET access = 'private'").run()
            #expect(try await access(of: album.$preview.id, on: app) == .public)

            try await SyncPreviewAccess().prepare(on: app.db)

            #expect(try await access(of: album.$preview.id, on: app) == .private)
            #expect(try await access(of: track, on: app) == .private)
            #expect(try await access(of: promoted, on: app) == .public)
            #expect(try await access(of: book.$preview.id, on: app) == .public)
            #expect(try await Note.find(hiddenNote.id, on: app.db)?.access == .private)
            #expect(try await Note.find(publicNote.id, on: app.db)?.access == .public)
        }
    }

    // MARK: - Helpers

    private func makeAlbum(ownerID: UserID) -> Album {
        Album(access: .public, artist: "Someone", artwork: nil, genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], title: "An item")
    }

    private func makeBook(ownerID: UserID) -> Book {
        Book(access: .public, author: "Someone", cover: nil, genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], title: "An item")
    }

    /// The item and its preview reference each other through deferred foreign keys.
    private func create(_ item: some Previewable, on app: Application) async throws {
        try await app.db.transaction { database in try await item.save(on: database) }
    }

    private func makeEntry(_ category: String, in album: Album, ownerID: UserID, on app: Application) async throws -> PreviewID {
        let category = try #require(try await CatalogueCategory.query(on: app.db).filter(\.$slug == category).first())
        let preview = Preview(id: UUID(), parentID: nil, parentAccess: .public, parentOwner: ownerID, categoryID: try category.requireID())
        preview.primaryInfo = "A track"
        preview.externalLinks = []
        try await preview.create(on: app.db)
        let id = try preview.requireID()
        try await ContainerEntry(containerType: "album", containerID: try album.requireID(), previewID: id, position: 1).create(on: app.db)
        return id
    }

    private func access(of previewID: PreviewID, on app: Application) async throws -> Access {
        try #require(try await Preview.find(previewID, on: app.db)).parentAccess
    }

    private func expectPreviewFollows<Item: Previewable>(_ item: Item, setAccess: (Access) -> Void, on app: Application) async throws {
        try await create(item, on: app)
        let id = try #require(try await Preview.query(on: app.db).first()).requireID()
        #expect(try await access(of: id, on: app) == .public)
        for access in [Access.private, .public] {
            setAccess(access)
            try await item.save(on: app.db)
            #expect(try await self.access(of: id, on: app) == access)
        }
    }

    private func status(of path: String, headers: HTTPHeaders = [:], on app: Application) async throws -> HTTPStatus {
        var status = HTTPStatus.internalServerError
        try await app.testing().test(.GET, path, headers: headers) { res async in status = res.status }
        return status
    }

    private func catalogue(on app: Application) async throws -> String {
        var body = ""
        try await app.testing().test(.GET, "/catalogue") { res async in
            #expect(res.status == .ok)
            body = res.body.string
        }
        return body
    }

    private func submitEditor(for book: Book, access: Access, headers: HTTPHeaders, on app: Application) async throws {
        let path = "/books/\(try book.requireID())"
        var editor = ""
        try await app.testing().test(.GET, "\(path)/edit", headers: headers) { res async in editor = res.body.string }
        let field = try #require(editor.firstMatch(of: #/<input[^>]*name="_csrf"[^>]*value="([^"]+)"/#))
        struct Form: Content {
            let _csrf: String
            let access: Access
            let author: String
            let notes: [String]
            let resourceURLs: [String]
            let title: String
        }
        let form = Form(_csrf: String(field.1), access: access, author: "Someone", notes: [], resourceURLs: [], title: "An item")
        try await app.testing().test(.POST, path, headers: headers, beforeRequest: { req in
            try req.content.encode(form, as: .json)
        }) { res async in
            #expect(res.status == .seeOther)
        }
    }
}
