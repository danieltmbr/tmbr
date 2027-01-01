@testable import Backend
import VaporTesting
import Testing
import Fluent
import Foundation
import ImageIO
import TmbrCore
import UniformTypeIdentifiers
import Vapor
import WebAuth

@Suite("Gallery — image sizes", .serialized)
struct ImageSizeTests {

    /// A photo of 40 x 30 pixels, taken with the camera held as `orientation` says.
    private func photo(orientation: Int) throws -> Data {
        let context = try #require(CGContext(
            data: nil, width: 40, height: 30, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        let data = NSMutableData()
        let destination = try #require(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        let properties = [kCGImagePropertyOrientation: orientation] as CFDictionary
        CGImageDestinationAddImage(destination, try #require(context.makeImage()), properties)
        try #require(CGImageDestinationFinalize(destination))
        return data as Data
    }

    @Test("A photo taken with the phone on its side is stored with the size it is shown at", arguments: [
        (1, 40, 30), (3, 40, 30), (6, 30, 40), (8, 30, 40)
    ])
    func rotatedPhoto(orientation: Int, width: Int, height: Int) async throws {
        let service = DefaultImageService(storage: InMemoryFileStorage())
        let size = try await service.store(photo(orientation: orientation)).size
        #expect(size == CGSize(width: width, height: height))
    }

    @Test("Reads both byte orders, and survives files that are cut off or broken")
    func orientation() {
        let bigEndian: [UInt8] = [0x4D, 0x4D, 0, 42, 0, 0, 0, 8, 0, 1, 0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, 6, 0, 0]
        let littleEndian: [UInt8] = [0x49, 0x49, 42, 0, 8, 0, 0, 0, 1, 0, 0x12, 0x01, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0]
        for tiff in [bigEndian, littleEndian] {
            let file = Data([0xFF, 0xD8, 0xFF, 0xE1, 0, UInt8(tiff.count + 8)] + Array("Exif\0\0".utf8) + tiff)
            #expect(ImageOrientation(of: file).upright(CGSize(width: 2, height: 1)) == CGSize(width: 1, height: 2))
            for length in 0..<file.count {
                #expect(ImageOrientation(of: file.prefix(length)).isUpright)
            }
        }
        var endless = bigEndian
        endless.replaceSubrange(4..<8, with: [0xFF, 0xFF, 0xFF, 0xFF])
        #expect(ImageOrientation(of: Data([0xFF, 0xD8, 0xFF, 0xE1, 0, 30] + Array("Exif\0\0".utf8) + endless)).isUpright)
    }

    @Test("Photos in posts and notes have their size, other images don't")
    func pages() async throws {
        try await withTestApp { app in
            let (user, headers) = try await makeTestUser(role: .author, on: app)
            let userID = try user.requireID()
            try await Image(alt: nil, key: "a.jpg", thumbnailKey: "a.jpg", width: 3024, height: 4032, ownerID: userID).save(on: app.db)
            let text = "![](https://tmbr.me/gallery/data/a.jpg)\n\n![](https://tmbr.me/gallery/data/b.jpg)\n\n![](https://example.com/a.jpg)"
            let sized = "a.jpg\" alt=\"\" width=\"3024\" height=\"4032\" style=\"--ratio: 3024 / 4032\" loading=\"lazy\" />"

            func expectSizes(_ body: String) {
                #expect(body.contains("https://tmbr.me/gallery/data/\(sized)"))
                #expect(body.contains("https://tmbr.me/gallery/data/b.jpg\" alt=\"\" />"))
                #expect(body.contains("https://example.com/a.jpg\" alt=\"\" />"))
            }

            let post = Post(authorID: userID, content: text, state: .published, title: "Photos", type: .essay)
            try await post.save(on: app.db)
            try await app.testing().test(.GET, "/posts/\(try post.requireID())") { res async in
                expectSizes(res.body.string)
            }

            let song = Song(access: .public, album: nil, artist: "Someone", artwork: nil, genre: nil, owner: userID, releaseDate: nil, resourceURLs: [], title: "A song")
            try await app.db.transaction { database in try await song.save(on: database) }
            let path = "/songs/\(try song.requireID())"
            try await app.testing().test(.POST, "\(path)/notes", headers: headers, beforeRequest: { req in
                try req.content.encode(["body": text, "access": "public", "language": "en"], as: .urlEncodedForm)
            }) { res async in
                #expect(res.status == .ok)
                expectSizes(res.body.string)
            }
            try await app.testing().test(.GET, path, headers: headers) { res async in
                expectSizes(res.body.string)
            }
        }
    }
}
