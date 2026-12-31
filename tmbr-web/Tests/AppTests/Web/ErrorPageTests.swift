@testable import Backend
import VaporTesting
import Testing
import Vapor

@Suite("Web — error pages", .serialized)
struct ErrorPageTests {

    @Test("A missing page renders the error page with a 404 status, not 200")
    func missingPostIs404() async throws {
        try await withTestApp { app in
            try await app.testing().test(.GET, "/posts/999999") { res async in
                #expect(res.status == .notFound)
                #expect(res.headers.contentType == .html)
            }
        }
    }

    @Test("A forbidden page renders the error page with a 403 status")
    func draftOfAnotherAuthorIs403() async throws {
        try await withTestApp { app in
            let (author, _) = try await makeTestUser(role: .author, on: app)
            let (_, reader) = try await makeTestUser(on: app)
            let draft = Post(authorID: try author.requireID(), content: "Secret", state: .draft, title: "Draft", type: .essay)
            try await draft.save(on: app.db)
            try await app.testing().test(.GET, "/posts/\(try draft.requireID())", headers: reader) { res async in
                #expect(res.status == .forbidden)
            }
        }
    }

    @Test("Signed-out visitors are still redirected to sign in (recovery redirects keep their status)")
    func unauthenticatedStillRedirects() async throws {
        try await withTestApp { app in
            try await app.testing().test(.GET, "/drafts") { res async in
                #expect(res.status == .seeOther)
                #expect(res.headers.first(name: "Location")?.hasPrefix("/signin?redirectReturn=") == true)
            }
        }
    }
}
