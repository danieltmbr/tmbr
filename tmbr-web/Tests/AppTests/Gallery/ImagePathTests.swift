@testable import Backend
import VaporTesting
import Testing
import Fluent
import Foundation
import TmbrCore
import Vapor
import WebAuth

@Suite("Gallery — image paths", .serialized)
struct ImagePathTests {

    private static let png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00])

    /// An item without a type, with an image.
    private func withItem(_ test: (Application, Preview, Image, HTTPHeaders) async throws -> ()) async throws {
        try await withTestApp { app in
            app.imageService = DefaultImageService(storage: InMemoryFileStorage())
            let (author, headers) = try await makeTestUser(role: .author, on: app)
            let authorID = try author.requireID()
            let image = Image(alt: "Goulash", key: "a.png", thumbnailKey: "a-thumbnail.png", width: 1, height: 1, ownerID: authorID)
            try await image.save(on: app.db)
            let category = try #require(try await CatalogueCategory.query(on: app.db).filter(\.$slug == "recipe").first())
            let preview = Preview(
                id: UUID(), parentID: nil, parentAccess: .public, parentOwner: authorID, categoryID: try category.requireID()
            )
            preview.primaryInfo = "Goulash"
            preview.externalLinks = []
            preview.$image.id = try image.requireID()
            try await preview.create(on: app.db)
            try await test(app, preview, image, headers)
        }
    }

    @Test("Image paths don't depend on the host of the request")
    func pathsAreRelative() async throws {
        try await withItem { app, preview, image, headers in
            var headers = headers
            headers.replaceOrAdd(name: .host, value: "somewhere.example")
            let previewID = try preview.requireID()
            let imageID = try image.requireID()

            try await app.testing().test(.GET, "/api/gallery/images/\(imageID)", headers: headers) { res async throws in
                let response = try res.content.decode(ImageResponse.self)
                #expect(response.path == "/gallery/data/a.png")
                #expect(response.thumbnailPath == "/gallery/data/a-thumbnail.png")
            }
            try await app.testing().test(.GET, "/api/catalogue/item/\(previewID)", headers: headers) { res async throws in
                #expect(try res.content.decode(PreviewResponse.self).image?.path == "/gallery/data/a.png")
            }
            for path in ["/catalogue/item/\(previewID)", "/gallery", "/gallery?embedded=true", "/gallery/\(imageID)"] {
                try await app.testing().test(.GET, path, headers: headers) { res async in
                    #expect(res.status == .ok, "\(path)")
                    #expect(res.body.string.contains("src=\"/gallery/data/"), "\(path)")
                    #expect(!res.body.string.contains("somewhere.example"), "\(path)")
                }
            }
        }
    }

    @Test("The Markdown of an upload has the path, and the feed adds the address of the site")
    func markdownHasPath() async throws {
        try await withItem { app, _, image, headers in
            var headers = headers
            headers.replaceOrAdd(name: .host, value: "somewhere.example")
            var markdown = ""
            try await app.testing().test(.POST, "/gallery", headers: headers, beforeRequest: { req in
                let file = File(data: ByteBuffer(data: Self.png), filename: "a.png")
                try req.content.encode(ImageUploadPayload(image: file, alt: "A photo"), as: .formData)
            }) { res async in
                #expect(res.status == .ok)
                markdown = res.body.string
            }
            #expect(markdown.hasPrefix("![A photo](/gallery/data/"), "\(markdown)")

            let post = Post(authorID: image.$owner.id, content: markdown, state: .published, title: "A post", type: .essay)
            post.publishedAt = .now
            try await post.save(on: app.db)
            try await app.testing().test(.GET, "/posts/\(try post.requireID())") { res async in
                #expect(res.body.string.contains("src=\"/gallery/data/"))
            }
            try await app.testing().test(.GET, "/rss.xml") { res async in
                #expect(res.body.string.contains("https://tmbr.me/gallery/data/"))
            }
        }
    }

    @Test("Saving an item again keeps its image instead of downloading it from this site, and can remove it")
    func savingKeepsImage() async throws {
        try await withItem { app, preview, image, headers in
            let path = "/catalogue/item/\(try preview.requireID())"
            let imageID = try image.requireID()
            for page in ["\(path)/edit", path] {
                let isFailedSave = page == path
                try await app.testing().test(isFailedSave ? .POST : .GET, page, headers: headers, beforeRequest: { req in
                    guard isFailedSave else { return }
                    req.headers.contentType = .urlEncodedForm
                    req.body = .init(string: "title=+&category=recipe&access=public&artwork-id=\(imageID)&artwork-source-url=")
                }) { res async in
                    #expect(res.status == .ok)
                    #expect(res.body.string.contains("id=\"editor-artwork-id\" value=\"\(imageID)\""), "\(page)")
                    #expect(res.body.string.contains("id=\"editor-artwork-source-url\" value=\"\""), "\(page)")
                    #expect(res.body.string.contains("src=\"/gallery/data/a-thumbnail.png\""), "\(page)")
                }
            }
            try await app.testing().test(.POST, path, headers: headers, beforeRequest: { req in
                req.headers.contentType = .urlEncodedForm
                req.body = .init(string: "title=Goulash&category=recipe&access=public&artwork-id=\(imageID)&artwork-source-url=")
            }) { res async in
                #expect(res.status == .seeOther)
            }
            #expect(try await Preview.find(preview.id, on: app.db)?.$image.id == imageID)
            #expect(try await Image.query(on: app.db).count() == 1)

            try await app.testing().test(.POST, path, headers: headers, beforeRequest: { req in
                req.headers.contentType = .urlEncodedForm
                req.body = .init(string: "title=Goulash&category=recipe&access=public&artwork-id=&artwork-source-url=")
            }) { res async in
                #expect(res.status == .seeOther)
            }
            #expect(try await Preview.find(preview.id, on: app.db)?.$image.id == nil, "Removing the image")
        }
    }
}
