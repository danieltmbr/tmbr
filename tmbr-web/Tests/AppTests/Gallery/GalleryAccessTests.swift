@testable import Backend
import VaporTesting
import Testing
import Fluent
import Foundation
import TmbrCore
import Vapor
import WebAuth

@Suite("Gallery — access and files", .serialized)
struct GalleryAccessTests {

    private static let png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00])

    private static let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10])

    private static let svg = Data("""
        <?xml version="1.0"?>
        <!-- drawing -->
        <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1 1"><rect width="1" height="1"/></svg>
        """.utf8)

    private func withGallery(_ test: (Application) async throws -> ()) async throws {
        try await withTestApp { app in
            app.imageService = DefaultImageService(storage: InMemoryFileStorage())
            try await test(app)
        }
    }

    private func upload(
        _ data: Data,
        named name: String = "image.png",
        to path: String = "/api/gallery/images",
        as headers: HTTPHeaders,
        app: Application,
        check: (TestingHTTPResponse) async throws -> ()
    ) async throws {
        try await app.testing().test(.POST, path, headers: headers, beforeRequest: { req in
            let file = File(data: ByteBuffer(data: data), filename: name)
            try req.content.encode(ImageUploadPayload(image: file, alt: nil), as: .formData)
        }, afterResponse: check)
    }

    private func saveImage(key: String, owner: User, sourceURL: String? = nil, app: Application) async throws -> Image {
        let image = Image(
            alt: key, key: key, thumbnailKey: key, width: 1, height: 1,
            ownerID: try owner.requireID(), sourceURL: sourceURL
        )
        try await image.save(on: app.db)
        return image
    }

    // MARK: Roles

    @Test("Readers can't add, import, list or look up images")
    func readersAreRejected() async throws {
        try await withGallery { app in
            let (_, headers) = try await makeTestUser(on: app)
            for path in ["/gallery", "/api/gallery/images"] {
                try await upload(Self.png, to: path, as: headers, app: app) { res in
                    #expect(res.status == .forbidden, "\(path)")
                }
            }
            try await app.testing().test(.POST, "/api/gallery/images/from-url", headers: headers, beforeRequest: { req in
                try req.content.encode(ImageURLPayload(url: "http://127.0.0.1:1/image.png", alt: nil))
            }) { res async in
                #expect(res.status == .forbidden)
            }
            for path in ["/gallery", "/api/gallery/images", "/api/gallery/images/lookup?url=https://example.com/a.png"] {
                try await app.testing().test(.GET, path, headers: headers) { res async in
                    #expect(res.status == .forbidden, "\(path)")
                }
            }
            #expect(try await Image.query(on: app.db).count() == 0)
        }
    }

    @Test("Authors see only their own images, admins see all")
    func imagesAreListedByOwner() async throws {
        try await withGallery { app in
            let (first, firstHeaders) = try await makeTestUser(role: .author, on: app)
            let (_, secondHeaders) = try await makeTestUser(role: .author, on: app)
            let (_, adminHeaders) = try await makeTestUser(role: .admin, on: app)
            let image = try await saveImage(key: "first.png", owner: first, app: app)

            for (headers, count, status) in [
                (firstHeaders, 1, HTTPStatus.ok), (secondHeaders, 0, .forbidden), (adminHeaders, 1, .ok)
            ] {
                try await app.testing().test(.GET, "/api/gallery/images", headers: headers) { res async throws in
                    #expect(try res.content.decode([ImageResponse].self).count == count)
                }
                for path in ["/api/gallery/images/\(try image.requireID())", "/gallery/\(try image.requireID())"] {
                    try await app.testing().test(.GET, path, headers: headers) { res async in
                        #expect(res.status == status, "\(path)")
                    }
                }
            }
        }
    }

    @Test("Looking up a source finds another author's image, so it isn't downloaded twice")
    func lookupFindsEveryImage() async throws {
        try await withGallery { app in
            let (first, _) = try await makeTestUser(role: .author, on: app)
            let (_, headers) = try await makeTestUser(role: .author, on: app)
            _ = try await saveImage(key: "a.png", owner: first, sourceURL: "https://example.com/a.png", app: app)
            try await app.testing().test(.GET, "/api/gallery/images/lookup?url=https://example.com/a.png", headers: headers) { res async in
                #expect(res.status == .ok)
            }
        }
    }

    // MARK: Files

    @Test("The stored type comes from the content, not from the declared type")
    func typeComesFromContent() async throws {
        try await withGallery { app in
            let (_, headers) = try await makeTestUser(role: .author, on: app)
            for (data, name, stored) in [
                (Self.png, "a.png", "png"), (Self.jpeg, "a.jpg", "jpg"), (Self.svg, "a.svg", "svg"),
                (Self.svg, "a.png", "svg"), (Self.jpeg, "a.svg", "jpg")
            ] {
                try await upload(data, named: name, as: headers, app: app) { res async throws in
                    #expect(res.status == .ok, "\(name)")
                    #expect(try res.content.decode(ImageResponse.self).path.hasSuffix(".\(stored)"), "\(name)")
                }
            }
        }
    }

    @Test("Files that aren't images are rejected", arguments: [
        "<html><script>alert(1)</script></html>", "<html><body><svg></svg></body></html>", "plain text", ""
    ])
    func otherFilesAreRejected(content: String) async throws {
        try await withGallery { app in
            let (_, headers) = try await makeTestUser(role: .author, on: app)
            try await upload(Data(content.utf8), as: headers, app: app) { res async in
                #expect(res.status == .unsupportedMediaType)
            }
        }
    }

    @Test("Image files can't run scripts when they are opened directly")
    func filesAreServedSandboxed() async throws {
        try await withGallery { app in
            let (_, headers) = try await makeTestUser(role: .author, on: app)
            var path = ""
            try await upload(Self.svg, named: "a.svg", as: headers, app: app) { res async throws in
                path = try res.content.decode(ImageResponse.self).path
            }
            var etag = ""
            try await app.testing().test(.GET, path) { res async in
                #expect(res.status == .ok)
                #expect(res.headers.contentType?.serialize() == "image/svg+xml")
                expectSandbox(res)
                etag = res.headers.first(name: .eTag) ?? ""
            }
            try await app.testing().test(.GET, path, headers: ["If-None-Match": etag]) { res async in
                #expect(res.status == .notModified)
                expectSandbox(res)
            }
        }
    }

    @Test("A photo uploaded without a description has none, instead of its file name")
    func missingDescription() async throws {
        try await withGallery { app in
            let (_, headers) = try await makeTestUser(role: .author, on: app)
            try await upload(Self.png, named: "IMG_2881.png", to: "/gallery", as: headers, app: app) { res async in
                #expect(res.status == .ok)
                #expect(res.body.string.hasPrefix("![]("))
            }
            for path in ["/gallery", "/gallery?embedded=true"] {
                try await app.testing().test(.GET, path, headers: headers) { res async in
                    #expect(res.status == .ok)
                    #expect(res.body.string.contains("aria-label=\"Photo without description\""), "\(path)")
                }
            }
            let image = try #require(try await Image.query(on: app.db).first())
            try await app.testing().test(.GET, "/gallery/\(try image.requireID())", headers: headers) { res async in
                #expect(res.body.string.contains("alt=\"\""))
            }
        }
    }

    private func expectSandbox(_ response: TestingHTTPResponse) {
        let policy = response.headers.first(name: "Content-Security-Policy") ?? ""
        #expect(policy.contains("default-src 'none'"))
        #expect(policy.contains("sandbox"))
        #expect(!policy.contains("allow-scripts"))
        #expect(response.headers.first(name: "X-Content-Type-Options") == "nosniff")
    }
}
