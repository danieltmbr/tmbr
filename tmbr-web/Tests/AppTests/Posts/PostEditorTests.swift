@testable import Backend
import VaporTesting
import Testing
import TmbrCore
import Vapor

@Suite("Posts — editor", .serialized)
struct PostEditorTests {

    @Test("Publish is ticked only for a published post")
    func publishCheckbox() async throws {
        try await withTestApp { app in
            let (author, headers) = try await makeTestUser(role: .author, on: app)
            let draft = try await makePost(by: author, state: .draft, title: "Draft", on: app).requireID()
            let published = try await makePost(by: author, state: .published, title: "Published", on: app).requireID()

            for (path, isTicked) in [("/posts/new", false), ("/posts/\(draft)/edit", false), ("/posts/\(published)/edit", true)] {
                try await app.testing().test(.GET, path, headers: headers) { res async throws in
                    let start = try #require(res.body.string.components(separatedBy: "id=\"editor-post-published\"").dropFirst().first)
                    let checkbox = try #require(start.components(separatedBy: "/>").first)
                    #expect(checkbox.contains("checked") == isTicked, "\(path)")
                }
            }
        }
    }
}
