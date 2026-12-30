@testable import Backend
import VaporTesting
import Testing
import Fluent
import Vapor

@Suite("Notes — Language", .serialized)
struct NoteLanguageTests {

    /// An editor form with its required fields, apart from the notes.
    struct Editor: CustomTestStringConvertible, Sendable {

        let path: String

        let fields: [String: String]

        var testDescription: String { path }
    }

    static let editors = [
        Editor(path: "/songs/new", fields: ["title": "Title", "artist": "Artist"]),
        Editor(path: "/albums/new", fields: ["title": "Title", "artist": "Artist"]),
        Editor(path: "/books/new", fields: ["title": "Title", "author": "Author"]),
        Editor(path: "/movies/new", fields: ["title": "Title", "director": "Director"]),
        Editor(path: "/podcasts/new", fields: ["title": "Title", "episodeTitle": "Episode"]),
        Editor(path: "/playlists/new", fields: ["title": "Title"]),
        Editor(path: "/catalogue/new", fields: ["title": "Title", "category": "book"]),
    ]

    // Every editor maps its own payload, so each one can forget the language.
    @Test("An editor saves the language of its notes, new and changed", arguments: editors)
    func editor_savesNoteLanguage(editor: Editor) async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            let itemPath = try await submit(
                editor, to: editor.path, note: ["body": "Megjegyzés", "language": "hu"], app: app, headers: headers
            )
            let created = try #require(try await Note.query(on: app.db).first())
            #expect(created.language == .hu)
            let noteID = try created.requireID().uuidString

            // Only the language changes.
            _ = try await submit(
                editor, to: itemPath, note: ["id": noteID, "body": "Megjegyzés", "language": "en"], app: app, headers: headers
            )
            let changed = try #require(try await Note.query(on: app.db).first())
            #expect(changed.language == .en)

            // A note added while editing.
            _ = try await submit(
                editor, to: itemPath, note: ["body": "Második", "language": "hu"], app: app, headers: headers
            )
            let added = try #require(try await Note.query(on: app.db).filter(\.$body == "Második").first())
            #expect(added.language == .hu)
        }
    }

    @Test("Editing a note without sending a language keeps the one it has")
    func editor_withoutLanguage_keepsNoteLanguage() async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            let editor = Self.editors[0]
            let itemPath = try await submit(
                editor, to: editor.path, note: ["body": "Megjegyzés", "language": "hu"], app: app, headers: headers
            )
            let noteID = try #require(try await Note.query(on: app.db).first()).requireID().uuidString
            _ = try await submit(
                editor, to: itemPath, note: ["id": noteID, "body": "Átírva"], app: app, headers: headers
            )
            let note = try #require(try await Note.query(on: app.db).first())
            #expect(note.body == "Átírva")
            #expect(note.language == .hu)
        }
    }

    /// Sends the form with one private note, and returns the path it redirects to.
    private func submit(
        _ editor: Editor,
        to path: String,
        note: [String: String],
        app: Application,
        headers: HTTPHeaders
    ) async throws -> String {
        var token: String?
        try await app.testing().test(.GET, editor.path, headers: headers) { res async in
            token = res.body.string
                .components(separatedBy: "name=\"_csrf\" value=\"").dropFirst().first?
                .components(separatedBy: "\"").first
        }

        var form = URLComponents()
        // The catalogue item editor has no token.
        form.queryItems = (token.map { [URLQueryItem(name: "_csrf", value: $0)] } ?? [])
            + [URLQueryItem(name: "access", value: "private"), URLQueryItem(name: "notes[0][access]", value: "private")]
            + editor.fields.map { URLQueryItem(name: $0.key, value: $0.value) }
            + note.map { URLQueryItem(name: "notes[0][\($0.key)]", value: $0.value) }
        let body = try #require(form.percentEncodedQuery)

        var location: String?
        try await app.testing().test(.POST, path, headers: headers, beforeRequest: { req in
            req.headers.contentType = .urlEncodedForm
            req.body = ByteBuffer(string: body)
        }, afterResponse: { res async in
            #expect(res.status == .seeOther || res.status == .found)
            location = res.headers.first(name: "Location")
        })
        return try #require(location)
    }
}
