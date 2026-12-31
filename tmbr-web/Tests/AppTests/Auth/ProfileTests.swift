@testable import Backend
import VaporTesting
import Testing
import Fluent
import Vapor
import WebAuth

@Suite("Auth — profile", .serialized)
struct ProfileTests {

    @Test("Signed out, /profile leads to sign-in and back; /signout leads to /profile")
    func signedOutRedirects() async throws {
        try await withTestApp { app in
            try await app.testing().test(.GET, "/profile") { res async in
                #expect(res.status == .seeOther)
                #expect(res.headers.first(name: .location) == "/signin?redirectReturn=/profile")
            }
            try await app.testing().test(.GET, "/signout") { res async in
                #expect(res.headers.first(name: .location) == "/profile")
            }
        }
    }

    @Test("The page shows the full name as text and isn't stored by the browser")
    func showsNames() async throws {
        try await withAuthenticatedApp { app, headers in
            try await app.testing().test(.GET, "/profile", headers: headers) { res async in
                #expect(res.status == .ok)
                #expect(res.headers.first(name: .cacheControl) == "no-store")
                #expect(res.body.string.contains("<dd>Test User</dd>"))
            }
        }
    }

    @Test("Without a name from Apple there is no full name on the page")
    func hidesMissingFullName() async throws {
        try await withTestApp { app in
            let (_, headers) = try await makeTestUser(firstName: nil, lastName: nil, on: app)
            try await app.testing().test(.GET, "/profile", headers: headers) { res async in
                #expect(res.status == .ok)
                #expect(!res.body.string.contains("Full name"))
            }
        }
    }

    @Test("A valid display name is trimmed and saved")
    func savesDisplayName() async throws {
        try await withTestApp { app in
            let (user, headers) = try await makeTestUser(on: app)
            try await submit("  Night   Owl ", as: headers, app: app)
            #expect(try await displayName(of: user, app: app) == "Night Owl")
            try await app.testing().test(.GET, "/profile", headers: headers) { res async in
                #expect(res.body.string.contains("value=\"Night Owl\""))
                #expect(!res.body.string.contains("role=\"alert\""))
            }
        }
    }

    @Test("A rejected name shows why once, and stays in the field", arguments: [
        ("   ", "Please enter a display name."),
        (String(repeating: "a", count: 51), "A display name can be at most 50 characters long.")
    ])
    func rejectsDisplayName(name: String, message: String) async throws {
        try await withTestApp { app in
            let (user, headers) = try await makeTestUser(on: app)
            let before = try await displayName(of: user, app: app)
            try await submit(name, as: headers, app: app)
            #expect(try await displayName(of: user, app: app) == before)
            try await app.testing().test(.GET, "/profile", headers: headers) { res async in
                #expect(res.body.string.contains(message))
                #expect(res.body.string.contains("value=\"\(name)\""))
            }
            try await app.testing().test(.GET, "/profile", headers: headers) { res async in
                #expect(!res.body.string.contains(message))
            }
        }
    }

    @Test("Forms without the page's token are refused", arguments: ["/profile/display-name", "/signout"])
    func missingTokenIsForbidden(path: String) async throws {
        try await withTestApp { app in
            let (user, headers) = try await makeTestUser(on: app)
            let before = try await displayName(of: user, app: app)
            try await app.testing().test(.POST, path, headers: headers, beforeRequest: { req in
                try req.content.encode(["displayName": "Night Owl"], as: .urlEncodedForm)
            }) { res async in
                #expect(res.status == .forbidden)
            }
            #expect(try await displayName(of: user, app: app) == before)
            try await app.testing().test(.GET, "/profile", headers: headers) { res async in
                #expect(res.status == .ok)
            }
        }
    }

    @Test("Signing out from the profile page ends the session")
    func signOut() async throws {
        try await withAuthenticatedApp { app, headers in
            let token = try await profileToken(as: headers, app: app)
            try await app.testing().test(.POST, "/signout", headers: headers, beforeRequest: { req in
                try req.content.encode(["_csrf": token], as: .urlEncodedForm)
            }) { res async in
                #expect(res.headers.first(name: .location) == "/")
            }
            try await app.testing().test(.GET, "/profile", headers: headers) { res async in
                #expect(res.status == .seeOther)
            }
        }
    }

    // MARK: - Helpers

    private func submit(_ name: String, as headers: HTTPHeaders, app: Application) async throws {
        let token = try await profileToken(as: headers, app: app)
        try await app.testing().test(.POST, "/profile/display-name", headers: headers, beforeRequest: { req in
            try req.content.encode(["_csrf": token, "displayName": name], as: .urlEncodedForm)
        }) { res async in
            #expect(res.status == .seeOther)
            #expect(res.headers.first(name: .location) == "/profile")
        }
    }

    private func displayName(of user: User, app: Application) async throws -> String? {
        try await User.find(user.requireID(), on: app.db)?.displayName
    }
}
