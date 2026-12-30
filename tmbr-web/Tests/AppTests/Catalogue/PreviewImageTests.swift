@testable import Backend
import VaporTesting
import Testing
import Fluent
import SQLKit
import TmbrCore
import Vapor
import WebAuth

@Suite("Catalogue — preview image", .serialized)
struct PreviewImageTests {

    @Test("The preview shows the item's cover, also after changing or removing it")
    func previewFollowsCover() async throws {
        try await withTestApp { app in
            let (owner, _) = try await makeTestUser(role: .author, on: app)
            let ownerID = try owner.requireID()
            let first = try await makeImage("first", ownerID: ownerID, on: app)
            let second = try await makeImage("second", ownerID: ownerID, on: app)

            let song = Song(access: .public, album: nil, artist: "Someone", artwork: first, genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], title: "An item")
            try await expectPreviewFollows(song, cover: \.$artwork, from: first, to: second, on: app)
            let album = Album(access: .public, artist: "Someone", artwork: first, genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], title: "An item")
            try await expectPreviewFollows(album, cover: \.$artwork, from: first, to: second, on: app)
            let book = Book(access: .public, author: "Someone", cover: first, genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], title: "An item")
            try await expectPreviewFollows(book, cover: \.$cover, from: first, to: second, on: app)
            let movie = Movie(access: .public, cover: first, director: nil, genre: nil, owner: ownerID, releaseDate: .now, resourceURLs: [], title: "An item")
            try await expectPreviewFollows(movie, cover: \.$cover, from: first, to: second, on: app)
            let podcast = Podcast(access: .public, artwork: first, episodeNumber: nil, episodeTitle: "An item", genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], seasonNumber: nil, title: "A show")
            try await expectPreviewFollows(podcast, cover: \.$artwork, from: first, to: second, on: app)
            let playlist = Playlist(access: .public, artwork: first, description: nil, owner: ownerID, resourceURLs: [], title: "An item")
            try await expectPreviewFollows(playlist, cover: \.$artwork, from: first, to: second, on: app)
        }
    }

    @Test("The migration fills in missing images and keeps those of items without a model")
    func migrationRepairsExistingRows() async throws {
        try await withTestApp { app in
            let (owner, _) = try await makeTestUser(role: .author, on: app)
            let ownerID = try owner.requireID()
            let image = try await makeImage("cover", ownerID: ownerID, on: app)
            let song = Song(access: .public, album: nil, artist: "Someone", artwork: image, genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], title: "A song")
            let book = Book(access: .public, author: "Someone", cover: image, genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], title: "A book")
            try await create(song, on: app)
            try await create(book, on: app)
            let sql = try #require(app.db as? SQLDatabase)
            try await sql.raw("UPDATE previews SET image_id = NULL").run()
            let standalone = Preview(id: UUID(), parentID: nil, parentAccess: .public, parentOwner: ownerID)
            standalone.primaryInfo = "A link"
            standalone.externalLinks = []
            standalone.$image.id = image
            try await standalone.create(on: app.db)

            try await SyncPreviewImages().prepare(on: app.db)

            for id in [song.$preview.id, book.$preview.id, try standalone.requireID()] {
                #expect(try await Preview.find(id, on: app.db)?.$image.id == image)
            }
        }
    }

    // MARK: - Helpers

    private func makeImage(_ key: String, ownerID: UserID, on app: Application) async throws -> ImageID {
        let image = Image(alt: nil, key: key, thumbnailKey: "\(key)-thumbnail", width: 10, height: 10, ownerID: ownerID)
        try await image.save(on: app.db)
        return try image.requireID()
    }

    /// The item and its preview reference each other through deferred foreign keys.
    private func create(_ item: some Previewable, on app: Application) async throws {
        try await app.db.transaction { database in try await item.save(on: database) }
    }

    private func expectPreviewFollows<Item: Previewable>(
        _ item: Item,
        cover: KeyPath<Item, OptionalParentProperty<Item, Image>>,
        from first: ImageID,
        to second: ImageID,
        on app: Application
    ) async throws {
        try await create(item, on: app)
        #expect(try await previewImage(of: item, on: app) == first, "\(Item.previewType) created")

        // Edits start from a freshly found item, like the edit commands do.
        for image in [second, nil] {
            let found = try #require(try await Item.find(item.id, on: app.db))
            found[keyPath: cover].id = image
            try await found.save(on: app.db)
            #expect(try await previewImage(of: item, on: app) == image, "\(Item.previewType) edited")
        }
    }

    private func previewImage<Item: Previewable>(of item: Item, on app: Application) async throws -> ImageID? {
        let preview = try await Preview.query(on: app.db)
            .join(CatalogueCategory.self, on: \Preview.$catalogueCategory.$id == \CatalogueCategory.$id)
            .filter(CatalogueCategory.self, \.$slug == Item.previewType)
            .filter(\.$parentID == item.requireID())
            .first()
        return try #require(preview).$image.id
    }
}
