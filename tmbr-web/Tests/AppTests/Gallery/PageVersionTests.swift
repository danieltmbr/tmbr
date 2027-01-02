@testable import Backend
import VaporTesting
import Testing
import Fluent
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vapor

@Suite("Gallery — page versions", .serialized)
struct PageVersionTests {

    /// A photo whose quarters have different colours, in the colours of an iPhone.
    private func photo(width: Int, height: Int, orientation: Int = 1) throws -> Data {
        let space = try #require(CGColorSpace(name: CGColorSpace.displayP3))
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        for (index, color) in [[1, 0, 0, 1], [0, 1, 0, 1], [0, 0, 1, 1], [1, 1, 1, 1]].enumerated() {
            let components = color.map { CGFloat($0) }
            context.setFillColor(try #require(CGColor(colorSpace: space, components: components)))
            context.fill(CGRect(x: index % 2 * width / 2, y: index / 2 * height / 2, width: width / 2, height: height / 2))
        }
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        let image = try #require(context.makeImage())
        CGImageDestinationAddImage(destination, image, [kCGImagePropertyOrientation: orientation] as CFDictionary)
        try #require(CGImageDestinationFinalize(destination))
        return data as Data
    }

    private func decode(_ data: Data?) throws -> CGImage {
        let data = try #require(data)
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        return try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }

    /// The colours in the middle of each quarter, as on or off.
    private func quarters(of image: CGImage) throws -> [[Bool]] {
        let (width, height) = (image.width, image.height)
        let space = try #require(image.colorSpace)
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let pixels = try #require(context.data).assumingMemoryBound(to: UInt8.self)
        return [(1, 1), (3, 1), (1, 3), (3, 3)].map { x, y in
            let start = (y * height / 4 * width + x * width / 4) * 4
            return (0..<3).map { pixels[start + $0] > 127 }
        }
    }

    @Test("The resizer of the server turns, scales and colours photos like the one of a Mac", arguments: 1...8)
    func resizersAgree(orientation: Int) throws {
        let original = try photo(width: 400, height: 200, orientation: orientation)
        let limit = CGSize(width: 100, height: 120)
        let server = try decode(CImageResizer().photo(original, fitting: limit))
        let mac = try decode(CGImageResizer().photo(original, fitting: limit))

        #expect((server.width, server.height) == (orientation < 5 ? (100, 50) : (60, 120)))
        #expect((server.width, server.height) == (mac.width, mac.height))
        #expect(try quarters(of: server) == quarters(of: mac))
        #expect(server.colorSpace?.name == CGColorSpace.displayP3)
    }

    @Test("Small photos aren't enlarged, and broken ones are refused")
    func limits() throws {
        let small = try photo(width: 40, height: 30)
        for resizer in [CImageResizer(), CGImageResizer()] as [ImageResizer] {
            let image = try decode(resizer.photo(small, fitting: CGSize(width: 1200, height: 1600)))
            #expect((image.width, image.height) == (40, 30))
            #expect(resizer.photo(Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]), fitting: CGSize(width: 10, height: 10)) == nil)
        }
    }

    @Test("Large and turned photos get a page version, others don't", arguments: [
        (2000, 1500, 1, 1200, 900), (1500, 2000, 1, 1200, 1600), (2000, 1500, 6, 1200, 1600), (400, 300, 6, 300, 400), (400, 300, 1, 0, 0)
    ])
    func upload(width: Int, height: Int, orientation: Int, pageWidth: Int, pageHeight: Int) async throws {
        let service = DefaultImageService(allowedMediaTypes: [.jpeg], resizer: CImageResizer(), storage: InMemoryFileStorage())
        let image = try await service.store(photo(width: width, height: height, orientation: orientation))
        guard pageWidth > 0 else {
            #expect(image.pageKey == nil)
            return
        }
        let pageKey = try #require(image.pageKey)
        let page = try decode(try await service.image(for: pageKey))
        #expect((page.width, page.height) == (pageWidth, pageHeight))
        let thumbnail = try decode(try await service.image(for: image.thumbnailKey))
        #expect((thumbnail.width > thumbnail.height) == (pageWidth > pageHeight))
    }

    @Test("prepare-photos completes old photos once, and continues after one that fails")
    func preparePhotos() async throws {
        try await withTestApp { app in
            let storage = InMemoryFileStorage()
            app.imageService = DefaultImageService(storage: storage)
            let ownerID = try await makeTestUser(role: .author, on: app).0.requireID()
            // As they were stored before: the size of a turned photo is that of its pixels.
            let files: [(String, Data, Int, Int)] = [
                ("large.jpg", try photo(width: 2000, height: 1500), 2000, 1500),
                ("small.jpg", try photo(width: 400, height: 300), 400, 300),
                ("turned.jpg", try photo(width: 2000, height: 1500, orientation: 6), 2000, 1500),
            ]
            for (key, data, width, height) in files {
                try await storage.store(data: data, contentType: "image/jpeg", name: key)
                try await Image(alt: nil, key: key, thumbnailKey: "thumbnail-\(key)", width: width, height: height, ownerID: ownerID)
                    .save(on: app.db)
            }
            try await Image(alt: nil, key: "missing.jpg", thumbnailKey: "a", width: 1, height: 1, ownerID: ownerID).save(on: app.db)

            func run() async throws -> [String: Image] {
                var context = CommandContext(console: app.console, input: CommandInput(arguments: ["prepare-photos"]))
                context.application = app
                try await PreparePhotosCommand().run(using: context, signature: .init())
                return Dictionary(uniqueKeysWithValues: try await Image.query(on: app.db).all().map { ($0.key, $0) })
            }

            let images = try await run()
            #expect(images["large.jpg"]?.pageKey != nil)
            #expect(images["large.jpg"]?.thumbnailKey == "thumbnail-large.jpg")
            #expect(images["small.jpg"]?.pageKey == nil)
            #expect(images["missing.jpg"]?.pageKey == nil)
            let turned = try #require(images["turned.jpg"])
            #expect(turned.pageKey != nil)
            #expect(turned.thumbnailKey != "thumbnail-turned.jpg")
            #expect((turned.size.width, turned.size.height) == (1500, 2000))
            #expect(try await storage.file(named: "turned.jpg") == files[2].1)

            let again = try await run()
            #expect(again["turned.jpg"]?.pageKey == turned.pageKey)
            #expect((again["turned.jpg"]?.size.width, again["turned.jpg"]?.size.height) == (1500, 2000))
        }
    }

    @Test("A page shows the page version, and deleting a photo deletes all its files")
    func pageAndDeletion() async throws {
        try await withTestApp { app in
            let storage = InMemoryFileStorage()
            app.imageService = DefaultImageService(storage: storage)
            let (user, headers) = try await makeTestUser(role: .author, on: app)
            let file = File(data: ByteBuffer(data: try photo(width: 2000, height: 1500)), filename: "a.jpg")
            try await app.testing().test(.POST, "/api/gallery/images", headers: headers, beforeRequest: { req in
                try req.content.encode(ImageUploadPayload(image: file, alt: nil), as: .formData)
            }) { res async in
                #expect(res.status == .ok)
            }
            let image = try #require(try await Image.query(on: app.db).first())
            let pageKey = try #require(image.pageKey)

            // Older posts have the full address.
            for original in [image.path, "https://tmbr.me\(image.path)"] {
                let post = Post(authorID: try user.requireID(), content: "![](\(original))", state: .published, title: "Photo", type: .essay)
                try await post.save(on: app.db)
                try await app.testing().test(.GET, "/posts/\(try post.requireID())") { res async in
                    #expect(res.body.string.contains("<img src=\"/gallery/data/\(pageKey)\""))
                    #expect(res.body.string.contains("data-original=\"\(original)\""))
                }
            }

            try await app.testing().test(.DELETE, "/api/gallery/images/\(try image.requireID())", headers: headers) { res async in
                #expect(res.status == .noContent)
            }
            for key in [image.key, image.thumbnailKey, pageKey] {
                await #expect(throws: (any Error).self) { try await storage.file(named: key) }
            }
        }
    }

    /// Set PHOTOS to a folder of photos and OUTPUT to another to look at what the server makes of them.
    @Test("Real photos", .enabled(if: Environment.get("PHOTOS") != nil))
    func realPhotos() throws {
        let folder = URL(fileURLWithPath: Environment.get("PHOTOS")!), output = URL(fileURLWithPath: Environment.get("OUTPUT")!)
        for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) where file.pathExtension == "jpg" {
            let start = Date.now
            let photo = try #require(CImageResizer().photo(try Data(contentsOf: file), fitting: CGSize(width: 1200, height: 1600)))
            print("PHOTO", file.lastPathComponent, photo.count / 1000, "kB", Date.now.timeIntervalSince(start), "s")
            try photo.write(to: output.appending(path: file.lastPathComponent))
        }
    }
}
