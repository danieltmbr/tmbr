@testable import Backend
import VaporTesting
import Testing
import Fluent
import Vapor
import WebAuth

@Suite("Session / Authentication", .serialized)
struct SessionTests {

    // MARK: Unauthenticated access

    @Test("Unauthenticated GET /albums/new redirects to /signin")
    func unauthenticated_getAlbumEditor_redirectsToSignIn() async throws {
        try await withTestApp { app in
            try await app.testing().test(.GET, "/albums/new") { res async in
                #expect(res.status == .seeOther || res.status == .found)
                #expect(res.headers.first(name: "Location")?.contains("/signin") == true)
            }
        }
    }

    @Test("Unauthenticated GET /posts/new redirects to /signin")
    func unauthenticated_getPostEditor_redirectsToSignIn() async throws {
        try await withTestApp { app in
            try await app.testing().test(.GET, "/posts/new") { res async in
                #expect(res.status == .seeOther || res.status == .found)
                #expect(res.headers.first(name: "Location")?.contains("/signin") == true)
            }
        }
    }

    // MARK: Authenticated access

    @Test("Authenticated GET /albums/new returns 200 with editor form")
    func authenticated_getAlbumEditor_returns200() async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            try await app.testing().test(.GET, "/albums/new", headers: headers) { res async in
                #expect(res.status == .ok)
                #expect(res.body.string.contains("id=\"editor-title\""))
            }
        }
    }

    // MARK: Sign out

    @Test("Signing out ends the session for anyone who still has its cookie")
    func signOut() async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            let token = try await profileToken(as: headers, app: app)
            try await app.testing().test(.POST, "/signout", headers: headers, beforeRequest: { req in
                try req.content.encode(["_csrf": token], as: .urlEncodedForm)
            }) { res async in
                #expect(res.status == .seeOther)
            }
            #expect(try await isSignedIn(headers, on: app) == false)
            #expect(try await StoredSession.query(on: app.db).count() == 0)
        }
    }

    // MARK: Storage

    @Test("People stay signed in when the server restarts")
    func restart() async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            let restarted = try await Application.make(.testing)
            do {
                try await configure(restarted)
                #expect(try await isSignedIn(headers, on: restarted))
            } catch {
                try? await restarted.asyncShutdown()
                throw error
            }
            try await restarted.asyncShutdown()
        }
    }

    @Test("A session lasts 30 days after it was last used")
    func expiry() async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            let lifetime: TimeInterval = 30 * 24 * 60 * 60
            try await app.testing().test(.GET, "/albums/new", headers: headers) { res async in
                #expect(res.headers.setCookie?.all.values.contains { $0.maxAge == Int(lifetime) } == true)
            }

            try await setExpiry(.now + 60, on: app)
            #expect(try await isSignedIn(headers, on: app))
            let extended = try #require(try await StoredSession.query(on: app.db).first()).expiresAt
            #expect(abs(extended.timeIntervalSinceNow - lifetime) < 60)

            try await setExpiry(.now - 60, on: app)
            #expect(try await isSignedIn(headers, on: app) == false)
            // The next sign-in clears it away.
            try await makeTestUser(on: app)
            #expect(try await StoredSession.query(on: app.db).count() == 1)
        }
    }

    @Test("The cookie can't be read from the database, and visitors leave nothing there")
    func storage() async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            let cookie = try #require(headers.first(name: .cookie))
            let id = try #require(try await StoredSession.query(on: app.db).first()?.id)
            #expect(!cookie.contains(id))

            let author = try #require(try await User.query(on: app.db).first())
            let post = try await makePost(by: author, title: "Post", on: app).requireID()
            let name = try #require(cookie.split(separator: "=").first)
            for headers in [[:], ["Cookie": "\(name)=unknown"], ["Cookie": "\(name)=\(id)"]] as [HTTPHeaders] {
                #expect(try await isSignedIn(headers, on: app) == false)
                for path in ["/", "/posts/\(post)"] {
                    try await app.testing().test(.GET, path, headers: headers) { res async in
                        #expect(res.status == .ok, "\(path)")
                    }
                }
            }
            #expect(try await StoredSession.query(on: app.db).count() == 1)
        }
    }

    // MARK: Editors

    @Test("An editor can still save after another one was opened")
    func twoEditors() async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            for path in ["/albums/new", "/posts/new"] {
                try await app.testing().test(.GET, path, headers: headers) { res async in
                    #expect(res.status == .ok)
                    #expect(!res.body.string.contains("_csrf"), "\(path)")
                }
            }
            try await app.testing().test(.POST, "/albums/new", headers: headers, beforeRequest: { req in
                try req.content.encode(["title": "Kind of Blue", "artist": "Miles Davis", "access": "private"], as: .urlEncodedForm)
            }) { res async in
                #expect(res.status == .seeOther)
            }
        }
    }

    @Test("A save that another site makes in the person's browser is rejected")
    func otherSite() async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            var headers = headers
            headers.replaceOrAdd(name: "Sec-Fetch-Site", value: "cross-site")
            try await app.testing().test(.POST, "/albums/new", headers: headers, beforeRequest: { req in
                try req.content.encode(["title": "Kind of Blue", "artist": "Miles Davis", "access": "private"], as: .urlEncodedForm)
            }) { res async in
                #expect(res.status == .forbidden)
            }
            #expect(try await Album.query(on: app.db).count() == 0)
        }
    }

    private func isSignedIn(_ headers: HTTPHeaders, on app: Application) async throws -> Bool {
        var isSignedIn = false
        try await app.testing().test(.GET, "/albums/new", headers: headers) { res async in
            isSignedIn = res.status == .ok
        }
        return isSignedIn
    }

    private func setExpiry(_ date: Date, on app: Application) async throws {
        try await StoredSession.query(on: app.db).set(\.$expiresAt, to: date).update()
    }
}
