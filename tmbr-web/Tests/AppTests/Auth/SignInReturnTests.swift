@testable import Backend
import VaporTesting
import Testing
import Foundation
import Vapor
import WebCore

/// `/signin?redirectReturn=…` only leads back to pages on this site.
@Suite("Auth — return path after sign-in", .serialized)
struct SignInReturnTests {

    @Test("Paths on this site are kept", arguments: [
        "/", "/posts/59#comments", "/catalogue?types=music&languages=en|hu"
    ])
    func localPathsAreKept(path: String) {
        #expect(path.localPath == path)
    }

    @Test("Everything else is rejected", arguments: [
        "", "posts/59", "https://example.com", "//example.com", "/\\example.com", "\\\\example.com",
        "/\t/example.com", "/\n/example.com", "/posts\r\nSet-Cookie: a=b", "javascript:alert(1)"
    ])
    func otherAddressesAreRejected(address: String) {
        #expect(address.localPath == nil)
    }

    @Test("Opening /signin while signed in goes to the return path, or home when it isn't a local one", arguments: [
        ("/posts/59#comments", "/posts/59#comments"),
        ("/catalogue?types=music", "/catalogue?types=music"),
        ("https://example.com", "/"),
        ("//example.com", "/"),
        ("/\\example.com", "/"),
        ("", "/")
    ])
    func signedInFollowsReturnPath(returnPath: String, destination: String) async throws {
        try await withAuthenticatedApp { app, headers in
            var address = URLComponents()
            address.path = "/signin"
            address.queryItems = [.redirectReturn(path: returnPath)]
            try await app.testing().test(.GET, try #require(address.string), headers: headers) { res async in
                #expect(res.status == .seeOther)
                #expect(res.headers.first(name: .location) == destination)
            }
        }
    }
}
