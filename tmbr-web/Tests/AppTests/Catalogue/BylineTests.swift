@testable import Backend
import VaporTesting
import Testing
import Fluent
import SQLKit
import TmbrCore
import Vapor
import WebAuth

@Suite("Catalogue — bylines", .serialized)
struct BylineTests {

    @Test("Songs, albums and books are listed with \"by\"; what isn't a creator is left as it is")
    func secondaryInfo() async throws {
        try await withTestApp { app in
            let ownerID = try await makeTestUser(role: .author, on: app).0.requireID()
            try await app.db.transaction { database in
                try await Song(access: .public, album: nil, artist: "Singer", artwork: nil, genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], title: "Song").save(on: database)
                try await Album(access: .public, artist: "Band", artwork: nil, genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], title: "Album").save(on: database)
                try await makeBook(ownerID: ownerID).save(on: database)
                try await Playlist(access: .public, artwork: nil, description: "For running", owner: ownerID, resourceURLs: [], title: "Playlist").save(on: database)
                try await Podcast(access: .public, artwork: nil, episodeNumber: nil, episodeTitle: "Podcast", genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], seasonNumber: nil, title: "The Show").save(on: database)
            }
            let previews = try await Preview.query(on: app.db).all()
            let infos = Dictionary(uniqueKeysWithValues: previews.map { ($0.primaryInfo, $0.secondaryInfo) })
            #expect(infos == ["Song": "by Singer", "Album": "by Band", "Book": "by Writer", "Playlist": "For running", "Podcast": "The Show"])
        }
    }

    @Test("The migration adds \"by\" to existing books once, and to nothing else")
    func migration() async throws {
        try await withTestApp { app in
            let ownerID = try await makeTestUser(role: .author, on: app).0.requireID()
            let book = makeBook(ownerID: ownerID)
            try await app.db.transaction { database in try await book.save(on: database) }
            let link = Preview(id: UUID(), parentID: nil, parentAccess: .public, parentOwner: ownerID)
            link.primaryInfo = "A link"
            link.secondaryInfo = "Writer"
            link.externalLinks = []
            try await link.create(on: app.db)
            let sql = try #require(app.db as? SQLDatabase)
            try await sql.raw("UPDATE previews SET secondary_info = 'Writer'").run()

            for _ in 1...2 { try await AddBylineToBookPreviews().prepare(on: app.db) }

            #expect(try await Preview.find(book.$preview.id, on: app.db)?.secondaryInfo == "by Writer")
            #expect(try await Preview.find(link.id, on: app.db)?.secondaryInfo == "Writer")
        }
    }

    private func makeBook(ownerID: UserID) -> Book {
        Book(access: .public, author: "Writer", cover: nil, genre: nil, owner: ownerID, releaseDate: nil, resourceURLs: [], title: "Book")
    }
}
