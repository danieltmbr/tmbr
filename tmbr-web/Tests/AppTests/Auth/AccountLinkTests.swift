@testable import Backend
import VaporTesting
import Testing
import Vapor

/// The icon in the corner of every page.
@Suite("Auth — profile icon", .serialized)
struct AccountLinkTests {

    @Test("Signed out, it leads to sign-in and back to the same page, filters included", arguments: [
        ("/posts", "/signin?redirectReturn=/posts"),
        ("/catalogue?types=music&languages=hu", "/signin?redirectReturn=/catalogue?types%3Dmusic%26languages%3Dhu"),
        ("/posts/999999", "/signin?redirectReturn=/posts/999999")
    ])
    func signedOut(path: String, link: String) async throws {
        try await withTestApp { app in
            try await app.testing().test(.GET, path) { res async in
                #expect(res.body.string.contains("href=\"\(link)\" aria-label=\"Sign in\""))
                #expect(!res.body.string.contains("aria-label=\"Your profile\""))
                #expect(res.headers.first(name: .cacheControl) == "private")
            }
        }
    }

    @Test("Signed in, it leads to the profile, also on error pages", arguments: ["/posts", "/posts/999999"])
    func signedIn(path: String) async throws {
        try await withAuthenticatedApp { app, headers in
            try await app.testing().test(.GET, path, headers: headers) { res async in
                #expect(res.body.string.contains("href=\"/profile\" aria-label=\"Your profile\""))
                #expect(!res.body.string.contains("aria-label=\"Sign in\""))
            }
        }
    }
}
