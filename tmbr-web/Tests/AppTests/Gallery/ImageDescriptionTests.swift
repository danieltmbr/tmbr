@testable import Backend
import VaporTesting
import Testing
import Fluent
import Foundation
import Vapor
import WebAuth
import TmbrCore

@Suite("Gallery — descriptions written in texts", .serialized)
struct ImageDescriptionTests {

    private func addImage(_ key: String, alt: String? = nil, owner: User, on app: Application) async throws {
        try await Image(alt: alt, key: key, thumbnailKey: key, width: 1, height: 1, ownerID: try owner.requireID()).save(on: app.db)
    }

    private func description(of key: String, on app: Application) async throws -> String? {
        try #require(try await Image.query(on: app.db).filter(\.$key == key).first()).alt
    }

    @Test("A post describes the photos without a description, and never replaces one")
    func post() async throws {
        try await withTestApp { app in
            let (author, headers) = try await makeTestUser(role: .author, on: app)
            let (other, _) = try await makeTestUser(role: .author, on: app)
            try await addImage("new.jpg", owner: author, on: app)
            try await addImage("old-address.jpg", alt: "", owner: author, on: app)
            try await addImage("camera.jpg", alt: "IMG_2881", owner: author, on: app)
            try await addImage("described.jpg", alt: "From the gallery", owner: author, on: app)
            try await addImage("empty.jpg", owner: author, on: app)
            try await addImage("other.jpg", owner: other, on: app)
            let body = """
            ![Fog](/gallery/data/new.jpg)

            ![Rain](https://tmbr.me/gallery/data/old-address.jpg)

            ^[![Sun](/gallery/data/camera.jpg)
            ![From the post](/gallery/data/described.jpg)
            ![](/gallery/data/empty.jpg)
            ![Not mine](/gallery/data/other.jpg)](gallery: 2)
            """
            try await app.testing().test(.POST, "/api/posts", headers: headers, beforeRequest: { req in
                try req.content.encode(["title": "Photos", "body": body, "language": "en", "state": "draft", "type": "essay"], as: .json)
            }) { res async in
                #expect(res.status == .ok)
            }
            #expect(try await description(of: "new.jpg", on: app) == "Fog")
            #expect(try await description(of: "old-address.jpg", on: app) == "Rain")
            #expect(try await description(of: "camera.jpg", on: app) == "Sun")
            #expect(try await description(of: "described.jpg", on: app) == "From the gallery")
            #expect(try await description(of: "empty.jpg", on: app) == nil)
            #expect(try await description(of: "other.jpg", on: app) == nil)

            let post = try #require(try await Post.query(on: app.db).first())
            post.content = "![Changed](/gallery/data/new.jpg) ![Added later](/gallery/data/empty.jpg)"
            try await post.save(on: app.db)
            #expect(try await description(of: "new.jpg", on: app) == "Fog")
            #expect(try await description(of: "empty.jpg", on: app) == "Added later")
        }
    }

    @Test("Notes describe photos when they are added with an item, added on its page, and edited")
    func notes() async throws {
        try await withTestApp { app in
            let (author, headers) = try await makeTestUser(role: .author, on: app)
            for key in ["a.jpg", "b.jpg", "c.jpg"] { try await addImage(key, owner: author, on: app) }

            try await app.testing().test(.POST, "/catalogue/new", headers: headers, beforeRequest: { req in
                req.headers.contentType = .urlEncodedForm
                req.body = .init(string: "title=Goulash&category=recipe&access=public&notes[0][body]=![Fog](/gallery/data/a.jpg)&notes[0][access]=public&notes[0][language]=en")
            }) { res async in
                #expect(res.status == .seeOther)
            }
            #expect(try await description(of: "a.jpg", on: app) == "Fog")

            let previewID = try #require(try await Preview.query(on: app.db).first()).requireID()
            try await app.testing().test(.POST, "/catalogue/item/\(previewID)/notes", headers: headers, beforeRequest: { req in
                try req.content.encode(["body": "![Rain](/gallery/data/b.jpg)", "access": "public", "language": "en"], as: .urlEncodedForm)
            }) { res async in
                #expect(res.status == .ok)
            }
            #expect(try await description(of: "b.jpg", on: app) == "Rain")

            let note = try #require(try await Note.query(on: app.db).first())
            note.body = "![Sun](/gallery/data/c.jpg)"
            try await note.save(on: app.db)
            #expect(try await description(of: "c.jpg", on: app) == "Sun")
        }
    }
}
