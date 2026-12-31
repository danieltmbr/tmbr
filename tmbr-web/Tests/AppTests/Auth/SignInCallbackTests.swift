@testable import Backend
import VaporTesting
import Testing
import Foundation
import JWT
import Vapor
import WebCore

/// Apple's answer is only accepted in the browser that opened the sign-in page.
///
/// Apple's token can't be made in a test, so a callback that passes the browser check fails right after it,
/// with 400: the test token isn't a token at all.
@Suite("Auth — sign-in callback", .serialized)
struct SignInCallbackTests {

    private struct Callback: Content {
        var code = "code"
        var id_token = "not-a-token"
        var state: String?
    }

    /// The sign-in page needs its settings, which tests run without.
    private func withSignInApp(_ test: (Application) async throws -> ()) async throws {
        for name in ["APP_ID", "NATIVE_APP_ID", "REDIRECT_URL", "TEAM_ID", "KEY_ID", "KEY", "STATE_SECRET"] {
            // The state secret has to be at least 32 bytes long.
            setenv("SIWA_\(name)", String(repeating: "test", count: 8), 0)
        }
        try await withTestApp(test)
    }

    private func openSignIn(_ address: String = "/signin", app: Application) async throws -> (state: String, cookie: HTTPCookies.Value) {
        var body = ""
        var cookie: HTTPCookies.Value?
        try await app.testing().test(.GET, address) { res async in
            #expect(res.status == .ok)
            body = res.body.string
            cookie = res.headers.setCookie?[HTTPCookies.signInName]
        }
        let start = try #require(body.range(of: "state : '")).upperBound
        return (String(body[start...].prefix { $0 != "'" }), try #require(cookie))
    }

    private func status(state: String?, cookie: String?, app: Application) async throws -> HTTPStatus {
        var headers = HTTPHeaders()
        if let cookie { headers.add(name: .cookie, value: "\(HTTPCookies.signInName)=\(cookie)") }
        var status = HTTPStatus.ok
        try await app.testing().test(.POST, "/apple/auth", headers: headers, beforeRequest: { req in
            try req.content.encode(Callback(state: state), as: .urlEncodedForm)
        }) { res async in
            status = res.status
            #expect(res.headers.setCookie?["vapor-session"] == nil)
        }
        return status
    }

    @Test("The sign-in page gives the browser a short-lived cookie that Apple's answer brings back")
    func signInPageSetsCookie() async throws {
        try await withSignInApp { app in
            let cookie = try await openSignIn(app: app).cookie
            #expect(!cookie.string.isEmpty)
            #expect(cookie.sameSite == HTTPCookies.SameSitePolicy.none)
            #expect(cookie.isSecure && cookie.isHTTPOnly)
            #expect(cookie.path == "/apple/auth")
            #expect(cookie.maxAge == 300)
        }
    }

    @Test("Another browser's answer is rejected")
    func answerNeedsTheSameBrowser() async throws {
        try await withSignInApp { app in
            let (state, cookie) = try await openSignIn(app: app)
            let other = try await openSignIn(app: app).cookie
            #expect(try await status(state: state, cookie: nil, app: app) == .forbidden)
            #expect(try await status(state: state, cookie: "", app: app) == .forbidden)
            #expect(try await status(state: state, cookie: other.string, app: app) == .forbidden)
            #expect(try await status(state: nil, cookie: cookie.string, app: app) == .forbidden)
            #expect(try await status(state: "forged", cookie: cookie.string, app: app) == .forbidden)
            // Past the browser check: Apple's token is next.
            #expect(try await status(state: state, cookie: cookie.string, app: app) != .forbidden)
        }
    }

    /// It is answered like any other invalid token.
    @Test("A token with an oversized number in its header is rejected")
    func oversizedHeaderNumberIsRejected() async throws {
        // {"alg":"HS256","x":1e300}.{"sub":"123"}
        let state = "eyJhbGciOiJIUzI1NiIsIngiOjFlMzAwfQ.eyJzdWIiOiIxMjMifQ.invalid"
        try await withSignInApp { app in
            let cookie = try await openSignIn(app: app).cookie
            #expect(try await status(state: state, cookie: cookie.string, app: app) == .forbidden)
        }
    }

    @Test("The return path travels in the signed state", arguments: [
        ("/signin?redirectReturn=/posts/59%23comments", "/posts/59#comments"),
        ("/signin?redirectReturn=https://example.com", nil),
        ("/signin?redirectReturn=//example.com", nil),
        ("/signin", nil)
    ])
    func stateCarriesReturnPath(address: String, returnPath: String?) async throws {
        try await withSignInApp { app in
            let state = try await openSignIn(address, app: app).state
            let payload = try await app.jwt.keys.verify(state, as: StatePayload.self)
            #expect(payload.r == returnPath)
        }
    }

    @Test("Apple's token has to carry the nonce of this sign-in, as it is or hashed")
    func nonceIsRequired() throws {
        let state = StatePayload(n: "abc", r: nil, iat: .init(value: .now), exp: .init(value: .now))
        let hash = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        #expect(state.matches(nonce: "abc"))
        #expect(state.matches(nonce: hash))
        #expect(!state.matches(nonce: "other"))
        #expect(!state.matches(nonce: nil))
    }
}
