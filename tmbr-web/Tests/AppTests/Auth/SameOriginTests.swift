@testable import Backend
import VaporTesting
import Testing
import Fluent
import TmbrCore
import Vapor
import WebAuth

/// The browser adds the session cookie to requests that other sites make too.
@Suite("Auth — writes from other sites", .serialized)
struct SameOriginTests {

    private struct Form: Content {
        var title = "A post"
        var body = "Text"
        var language = Language.en
        var state = PostState.published
        var type = PostType.essay
    }

    private func post(
        _ path: String = "/api/posts",
        headers: HTTPHeaders,
        app: Application
    ) async throws -> HTTPStatus {
        var status = HTTPStatus.ok
        try await app.testing().test(.POST, path, headers: headers, beforeRequest: { req in
            try req.content.encode(Form(), as: .urlEncodedForm)
        }) { res async in status = res.status }
        return status
    }

    /// The session cookie, and only the given headers.
    private func headers(_ session: HTTPHeaders, _ others: [String: String]) -> HTTPHeaders {
        var headers = HTTPHeaders()
        session[.cookie].forEach { headers.add(name: .cookie, value: $0) }
        others.forEach { headers.add(name: $0, value: $1) }
        return headers
    }

    @Test("A signed-in write from another site is rejected", arguments: [
        ["Sec-Fetch-Site": "cross-site"],
        ["Sec-Fetch-Site": "same-site"],
        ["Sec-Fetch-Site": "cross-site", "Host": "tmbr.me", "Origin": "https://tmbr.me"],
        ["Host": "tmbr.me", "Origin": "https://example.com"],
        ["Host": "tmbr.me", "Origin": "https://tmbr.me.example.com"],
        ["Host": "tmbr.me", "Origin": "null"],
        ["Host": "tmbr.me"]
    ])
    func otherSitesAreRejected(sent: [String: String]) async throws {
        try await withAuthenticatedApp(role: .author) { app, session async throws in
            #expect(try await post(headers: headers(session, sent), app: app) == .forbidden)
            #expect(try await post("/catalogue/new", headers: headers(session, sent), app: app) == .forbidden)
            #expect(try await Post.query(on: app.db).count() == 0)
        }
    }

    @Test("A signed-in write from this site works", arguments: [
        ["Sec-Fetch-Site": "same-origin"],
        ["Host": "tmbr.me", "Origin": "https://tmbr.me"],
        ["Host": "localhost:8080", "Origin": "http://localhost:8080"]
    ])
    func thisSiteWorks(sent: [String: String]) async throws {
        try await withAuthenticatedApp(role: .author) { app, session async throws in
            #expect(try await post(headers: headers(session, sent), app: app) == .ok)
        }
    }

    @Test("Reading, and writing signed out, don't need it")
    func othersAreNotChecked() async throws {
        try await withAuthenticatedApp(role: .author) { app, session async throws in
            try await app.testing().test(.GET, "/posts/new", headers: headers(session, ["Sec-Fetch-Site": "cross-site"])) { res async in
                #expect(res.status == .ok)
            }
            #expect(try await post(headers: ["Sec-Fetch-Site": "cross-site"], app: app) == .unauthorized)
        }
    }

    @Test("The session cookie isn't sent with other sites' forms")
    func sessionCookieIsLax() async throws {
        try await withAuthenticatedApp { app, session async throws in
            try await app.testing().test(.GET, "/profile", headers: session) { res async in
                #expect(res.headers.setCookie?["vapor-session"]?.sameSite == .lax)
            }
        }
    }
}
