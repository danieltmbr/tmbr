import Vapor
import WebAuth
import Fluent
import WebCore
import TmbrCore

private struct AlbumLookupResponse: Content, Sendable {
    let id: Int
    let title: String
    let artist: String
    let detailURL: String
}

struct AlbumsAPIController: RouteCollection {

    func boot(routes: RoutesBuilder) throws {

        let albumsRoute = routes.grouped("api", "albums")

        // GET /api/albums — paginated list of the authenticated user's albums
        albumsRoute.get { request async throws -> PageResult<AlbumResponse> in
            let pageQuery = try request.query.decode(PageQuery.self)
            let input = PageInput(since: pageQuery.since, before: pageQuery.cursorDate, limit: pageQuery.limit)
            let albums = try await request.commands.albums.list(input)
            let previewIDs = albums.map { $0.$preview.id }
            async let notesByPreviewID = request.commands.notes.grouped(previewIDs)
            let albumIDs = albums.compactMap(\.id)
            let tracksByAlbumID: [AlbumID: [Preview]] = try await withThrowingTaskGroup(of: (AlbumID, [Preview]).self) { group in
                for albumID in albumIDs {
                    group.addTask { (albumID, try await request.commands.previews.listContainerPreviews("album", albumID)) }
                }
                return try await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
            }
            let resolvedNotes = try await notesByPreviewID
            let baseURL = request.baseURL
            return try PageResult(from: albums, limit: input.limit) { album in
                try AlbumResponse(
                    album: album,
                    notes: resolvedNotes[album.$preview.id] ?? [],
                    trackPreviews: album.id.flatMap { tracksByAlbumID[$0] } ?? [],
                    baseURL: baseURL
                )
            }
        }

        // GET /api/albums/lookup?url=...
        albumsRoute.get("lookup") { request async throws -> AlbumLookupResponse in
            let url = try request.query.get(String.self, at: "url")
            guard let album = try await request.commands.albums.lookup(url),
                  let albumID = album.id
            else {
                throw Abort(.notFound)
            }
            return AlbumLookupResponse(id: albumID, title: album.title, artist: album.artist, detailURL: "/albums/\(albumID)")
        }

        // GET /api/albums/:albumID
        albumsRoute.get(":albumID") { request async throws -> AlbumResponse in
            guard let albumID = request.parameters.get("albumID", as: Int.self) else {
                throw Abort(.badRequest, reason: "Invalid Album ID")
            }
            async let album = request.commands.albums.fetch(albumID, for: .read)
            async let notes = request.commands.notes.query(id: albumID, of: Album.previewType)
            async let trackPreviews = request.commands.previews.listContainerPreviews("album", albumID)
            return try AlbumResponse(
                album: await album,
                notes: await notes,
                trackPreviews: await trackPreviews,
                baseURL: request.baseURL
            )
        }

        // POST /api/albums
        albumsRoute.post { request async throws -> AlbumResponse in
            let payload = try request.content.decode(AlbumPayload.self)
            return try await request.commands.transaction { commands in
                let albumInput = AlbumInput(payload: payload)
                let created = try await commands.albums.create(albumInput)
                let album = try await commands.albums.fetch(created.requireID(), for: .read)
                let notesInput = payload.notes.map {
                    BatchCreateNoteInput(
                        attachment: album.preview,
                        notes: $0.map(NoteInput.init)
                    )
                }
                _ = try await notesInput.map(commands.notes.batchCreate)
                let notes = try await commands.notes.query(id: created.requireID(), of: Album.previewType)
                return try AlbumResponse(
                    album: album,
                    notes: notes,
                    baseURL: request.baseURL
                )
            }
        }

        // PUT /api/albums/:albumID
        albumsRoute.put(":albumID") { request async throws -> AlbumResponse in
            guard let albumID = request.parameters.get("albumID", as: Int.self) else {
                throw Abort(.badRequest, reason: "Invalid Album ID")
            }
            let payload = try request.content.decode(AlbumPayload.self)
            let input = AlbumInput(payload: payload)
            return try await request.commands.transaction { commands in
                let edited = try await commands.albums.edit(albumID, with: input)
                if let entries = payload.notes {
                    let preview = try await commands.previews.fetch(edited.$preview.id, for: .write)
                    let syncEntries = entries.map { entry in
                        SyncNoteEntry(id: entry.noteID, body: entry.body, access: entry.access, language: entry.language, deleted: entry.deleted ?? false)
                    }
                    _ = try await commands.notes.sync(
                        SyncNotesInput(attachment: preview, parentAccess: payload.access, entries: syncEntries)
                    )
                }
                let album = try await commands.albums.fetch(albumID, for: .read)
                let notes = try await commands.notes.query(id: albumID, of: Album.previewType)
                let trackPreviews = try await commands.previews.listContainerPreviews("album", albumID)
                return try AlbumResponse(
                    album: album,
                    notes: notes,
                    trackPreviews: trackPreviews,
                    baseURL: request.baseURL
                )
            }
        }

        // DELETE /api/albums/:albumID
        albumsRoute.delete(":albumID") { req async throws -> HTTPStatus in
            guard let albumID = req.parameters.get("albumID", as: Int.self) else {
                throw Abort(.badRequest, reason: "Invalid Album ID")
            }
            try await req.commands.transaction { commands in
                try await commands.previews.deleteContainerEntries(
                    DeleteContainerEntriesInput(containerType: "album", containerID: albumID)
                )
                try await commands.albums.delete(albumID)
            }
            return .noContent
        }

        // POST /api/albums/:albumID/notes
        albumsRoute.post(":albumID", "notes") { request async throws -> NoteResponse in
            guard let albumID = request.parameters.get("albumID", as: Int.self) else {
                throw Abort(.badRequest, reason: "Invalid Album ID")
            }
            let payload = try request.content.decode(NotePayload.self)
            let album = try await request.commands.albums.fetch(albumID, for: .write)
            let input = CreateNoteInput(
                body: payload.body,
                access: payload.access,
                attachmentID: album.$preview.id,
                language: payload.language ?? .en
            )
            let note = try await request.commands.notes.create(input)
            try await note.$attachment.load(on: request.commandDB)
            try await note.$author.load(on: request.commandDB)
            return NoteResponse(note: note, baseURL: request.baseURL)
        }
    }
}
