@testable import Backend
import VaporTesting
import Testing
import Fluent
import Vapor
import WebAuth

/// End-to-end rendering checks for a published post page. Post rendering has regressed twice
/// (incidents 008 and 009) on the three places where authored newlines matter: poem
/// indentation, cite spans on their own line, and hard breaks under `white-space: pre-wrap`.
@Suite("Posts — rendering", .serialized)
struct PostRenderingTests {

    private let nbsp = "\u{00A0}"

    @Test("GET /posts/:id keeps poem indentation and attaches the citation marker to the quoted line")
    func renderedPostKeepsAuthoredShape() async throws {
        try await withTestApp { app in
            let (user, _) = try await makeTestUser(on: app)
            let post = Post(
                authorID: try user.requireID(),
                content: """
                A   testem a konyhában,
                              a Dragons Trail-en.

                > No half-truths, just naked minds.
                > ^[Someone, A Book](cite: book)

                one line\\
                next line
                """,
                state: .published,
                title: "Rendering",
                type: .poem
            )
            try await post.save(on: app.db)
            let id = try post.requireID()

            try await app.testing().test(.GET, "/posts/\(id)") { res async in
                #expect(res.status == .ok)
                let body = res.body.string

                // Indentation survives as no-break spaces inside the paragraph.
                #expect(body.contains("A   testem a konyhában,\n\(String(repeating: nbsp, count: 14))a Dragons Trail-en."))

                // The marker follows the quoted sentence; it is not on a line of its own.
                #expect(body.contains("<p>No half-truths, just naked minds.<sup  class=\"reference-id\"><a href=\"#reference-1\">1</a></sup></p>"))
                #expect(body.contains("id=\"reference-1\""))

                // Hard breaks are not followed by a newline (which pre-wrap would show as a blank line).
                #expect(body.contains("one line<br />next line"))
                #expect(!body.contains("<br />\n"))
            }
        }
    }
}
