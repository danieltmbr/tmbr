@testable import Backend
import VaporTesting
import Testing
import Vapor

@Suite("Web — editor navigation", .serialized)
struct EditorNavigationTests {

    @Test("Every editor has the site navigation, with the list it belongs to marked", arguments: [
        ("/posts/new", "/posts"),
        ("/catalogue/new", "/catalogue"),
        ("/books/new", "/catalogue"),
        ("/movies/new", "/catalogue"),
        ("/podcasts/new", "/catalogue"),
        ("/music/new", "/catalogue"),
    ])
    func navigation(path: String, list: String) async throws {
        try await withAuthenticatedApp(role: .author) { app, headers in
            try await app.testing().test(.GET, path, headers: headers) { res async in
                #expect(res.status == .ok)
                let page = res.body.string
                #expect(page.contains("class=\"signature\""))
                #expect(page.components(separatedBy: "class=\"site-navigation\"").count == 2)
                #expect(page.contains("<a href=\"\(list)\" aria-current=\"true\">"))
                #expect(page.components(separatedBy: "aria-current=").count == 2)
            }
        }
    }
}
