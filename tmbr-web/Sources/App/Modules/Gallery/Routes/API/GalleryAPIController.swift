import Vapor
import Fluent
import Foundation
import WebAuth
import TmbrCore

struct GalleryAPIController: RouteCollection {
    
    func boot(routes: RoutesBuilder) throws {        
        let galleryRoute = routes.grouped("api", "gallery")
        
        galleryRoute.get("images") { req async throws -> [ImageResponse] in
            let images = try await req.commands.gallery.list()
            return images.map { ImageResponse(image: $0) }
        }
        
        galleryRoute.get("images", ":id") { req async throws -> ImageResponse in
            guard let id = req.parameters.get("id", as: Int.self) else {
                throw Abort(.badRequest, reason: "Invalid image id.")
            }
            let image = try await req.commands.gallery.fetch(id, for: .read)
            return ImageResponse(image: image)
        }

        galleryRoute.on(.POST, "images", body: .collect(maxSize: "10mb")) { req async throws -> ImageResponse in
            let payload = try req.content.decode(ImageUploadPayload.self)
            let image = try await req.commands.gallery.add(AddImageInput(payload: payload))
            return ImageResponse(image: image)
        }
        
        galleryRoute.put("images", ":id") { req async throws -> ImageResponse in
            guard let id = req.parameters.get("id", as: Int.self) else {
                throw Abort(.badRequest, reason: "Invalid image id.")
            }
            let payload = try req.content.decode(ImageEditPayload.self)
            let input = EditImageCommand.Input(imageID: id, alt: payload.alt)
            let image = try await req.commands.gallery.edit(input)
            return ImageResponse(image: image)
        }
        
        galleryRoute.delete("images", ":id") { req async throws -> HTTPStatus in
            guard let id = req.parameters.get("id", as: Int.self) else {
                throw Abort(.badRequest, reason: "Invalid image id.")
            }
            try await req.commands.gallery.delete(id)
            return .noContent
        }

        galleryRoute.post("images", "from-url") { req async throws -> ImageResponse in
            let payload = try req.content.decode(ImageURLPayload.self)
            let image = try await req.commands.gallery.addFromURL(AddImageFromURLInput(payload: payload))
            return ImageResponse(image: image)
        }

        galleryRoute.get("images", "lookup") { req async throws -> ImageResponse in
            guard let url = req.query[String.self, at: "url"] else {
                throw Abort(.badRequest, reason: "Missing url query parameter")
            }
            guard let image = try await req.commands.gallery.lookup(url) else {
                throw Abort(.notFound)
            }
            return ImageResponse(image: image)
        }
    }
}
