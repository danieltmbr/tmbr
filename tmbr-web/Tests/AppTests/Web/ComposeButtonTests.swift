@testable import Backend
import VaporTesting
import Testing
import Vapor
import WebAuth

/// Only people who write for the site get the compose button and the pages behind it.
@Suite("Web — compose button", .serialized)
struct ComposeButtonTests {

    private static let lists = [
        "/posts", "/catalogue", "/books", "/movies", "/podcasts", "/music", "/songs", "/albums", "/playlists"
    ]

    private static let editors = [
        "/posts/new", "/catalogue/new", "/books/new", "/movies/new", "/podcasts/new",
        "/music/new", "/songs/new", "/albums/new", "/playlists/new"
    ]

    @Test("Authors and admins see it on every list", arguments: [User.Role.author, .admin])
    func writersSeeIt(role: User.Role) async throws {
        try await withAuthenticatedApp(role: role) { app, headers in
            for path in Self.lists {
                try await app.testing().test(.GET, path, headers: headers) { res async in
                    #expect(res.status == .ok, "\(path)")
                    #expect(res.body.string.contains("id=\"compose\""), "\(path)")
                }
            }
        }
    }

    // "URL from clipboard" used to need only an account, which was enough to show the button.
    @Test("Standard users and visitors don't see it on any list")
    func readersDont() async throws {
        try await withAuthenticatedApp(role: .standard) { app, headers in
            for path in Self.lists {
                for session in [headers, [:]] {
                    try await app.testing().test(.GET, path, headers: session) { res async in
                        #expect(res.status == .ok, "\(path)")
                        #expect(!res.body.string.contains("id=\"compose\""), "\(path)")
                        #expect(!res.body.string.contains("compose-panel"), "\(path)")
                    }
                }
            }
        }
    }

    @Test("Standard users can't open an editor by its address either")
    func readersCantOpenEditors() async throws {
        try await withAuthenticatedApp(role: .standard) { app, headers in
            for path in Self.editors {
                try await app.testing().test(.GET, path, headers: headers) { res async in
                    #expect(res.status == .forbidden, "\(path)")
                }
            }
        }
    }
}
