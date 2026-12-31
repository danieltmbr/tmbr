@testable import Backend
import VaporTesting
import Testing
import Fluent
import TmbrCore
import Vapor
import WebAuth

/// The responses embed the item's owner, cover and notes with their authors, and reading a relation
/// that isn't loaded stops the whole server.
@Suite("Catalogue — API", .serialized)
struct CatalogueAPITests {

    /// The fields of all item types together; each route ignores the ones it doesn't know.
    private struct Payload: Content {
        var access = Access.public
        var artist = "Someone"
        var artwork: ImageID?
        var author = "Someone"
        var cover: ImageID?
        var episodeTitle = "An episode"
        var notes: [NoteEntry]?
        var releaseDate = Date(timeIntervalSince1970: 0)
        var resourceURLs: [String] = []
        var title = "An item"
    }

    private struct NoteEntry: Content {
        var id: String?
        var body: String
        var access = Access.public
        var language = Language.en
    }

    /// What all six responses have in common.
    private struct Item: Content {
        let id: Int
        let artwork: ImageResponse?
        let cover: ImageResponse?
        let notes: [NoteResponse]
        let owner: UserResponse
        let preview: PreviewResponse
        let title: String
        let tracks: [TrackItem]?
    }

    @Test("Creating and editing an item return it with its owner, cover and notes", arguments: ["albums", "books", "movies", "playlists", "podcasts", "songs"])
    func createAndEdit(route: String) async throws {
        try await withTestApp { app in
            let (user, headers) = try await makeTestUser(role: .author, on: app)
            let image = Image(alt: nil, key: "cover", thumbnailKey: "thumbnail", width: 10, height: 10, ownerID: try user.requireID())
            try await image.save(on: app.db)
            let cover = try image.requireID()

            let payload = Payload(artwork: cover, cover: cover, notes: [NoteEntry(body: "A note")])
            let created = try await send(.POST, "/api/\(route)", payload, headers: headers, on: app)
            #expect(created.owner.id == user.id)
            #expect((created.cover ?? created.artwork)?.id == cover)
            #expect(created.preview.image?.id == cover)
            #expect(created.notes.map(\.body) == ["A note"])
            #expect(created.notes.first?.author.id == user.id)

            let edit = Payload(artwork: cover, cover: cover, title: "Edited")
            let edited = try await send(.PUT, "/api/\(route)/\(created.id)", edit, headers: headers, on: app)
            #expect(edited.title == "Edited")
            #expect(edited.owner.id == user.id)
            #expect((edited.cover ?? edited.artwork)?.id == cover)
            #expect(edited.notes.map(\.body) == ["A note"])
        }
    }

    @Test("Editing an album or a playlist returns its tracks in order", arguments: ["album", "playlist"])
    func editReturnsTracks(type: String) async throws {
        try await withTestApp { app in
            let (user, headers) = try await makeTestUser(role: .author, on: app)
            let userID = try user.requireID()
            let created = try await send(.POST, "/api/\(type)s", Payload(), headers: headers, on: app)
            let category = try #require(try await CatalogueCategory.query(on: app.db).filter(\.$slug == "track").first())
            for (position, title) in ["Second", "First"].enumerated() {
                let track = Preview(id: UUID(), parentID: nil, parentAccess: .public, parentOwner: userID, categoryID: try category.requireID())
                track.primaryInfo = title
                track.externalLinks = []
                try await track.create(on: app.db)
                try await ContainerEntry(containerType: type, containerID: created.id, previewID: try track.requireID(), position: 2 - position).create(on: app.db)
            }

            let edited = try await send(.PUT, "/api/\(type)s/\(created.id)", Payload(title: "Edited"), headers: headers, on: app)
            #expect(edited.tracks?.map(\.title) == ["First", "Second"])
        }
    }

    @Test("Promoting a track returns the song with its owner")
    func promoteTrack() async throws {
        try await withTestApp { app in
            let (user, headers) = try await makeTestUser(role: .author, on: app)
            let userID = try user.requireID()
            let album = Album(access: .public, artist: "Someone", artwork: nil, genre: nil, owner: userID, releaseDate: nil, resourceURLs: [], title: "An album")
            try await app.db.transaction { database in try await album.save(on: database) }
            let category = try #require(try await CatalogueCategory.query(on: app.db).filter(\.$slug == "track").first())
            let track = Preview(id: UUID(), parentID: nil, parentAccess: .public, parentOwner: userID, categoryID: try category.requireID())
            track.primaryInfo = "A track"
            track.externalLinks = []
            try await track.create(on: app.db)
            try await ContainerEntry(containerType: "album", containerID: try album.requireID(), previewID: try track.requireID(), position: 1).create(on: app.db)

            struct Promotion: Content { let previewID: UUID }
            let song = try await send(.POST, "/api/songs/promote", Promotion(previewID: try track.requireID()), headers: headers, on: app)
            #expect(song.title == "A track")
            #expect(song.owner.id == user.id)
        }
    }

    private func send(_ method: HTTPMethod, _ path: String, _ payload: some Content, headers: HTTPHeaders, on app: Application) async throws -> Item {
        var item: Item?
        try await app.testing().test(method, path, headers: headers, beforeRequest: { req in
            try req.content.encode(payload, as: .json)
        }) { res async throws in
            #expect(res.status == .ok, "\(res.body.string)")
            item = try res.content.decode(Item.self)
        }
        return try #require(item)
    }
}
