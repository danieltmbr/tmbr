import Vapor
import WebAuth
import Fluent
import Foundation
import WebCore
import TmbrCore

struct GalleryWebController: RouteCollection {
    
    func boot(routes: RoutesBuilder) throws {
        
        routes.get("gallery", "data", ":key", use: fetchResource)
                
        routes.get("gallery", page: .gallery)
        
        routes.get("gallery", ":imageID", page: .image)
        routes.get("gallery", ":imageID", "edit", page: .imageEditor)
        routes.post("gallery", ":imageID", "edit", use: editImage)
        routes.post("gallery", ":imageID", "delete", use: deleteImage)
        
        routes.grouped("gallery")
            .on(.POST, body: .collect(maxSize: "10mb"), use: upload)

    }
    
    @Sendable
    private func deleteImage(_ request: Request) async throws -> Response {
        guard let imageID = request.parameters.get("imageID", as: ImageID.self) else {
            throw Abort(.badRequest, reason: "Missing image ID")
        }
        
        do {
            guard let csrf = try? request.content.get(String.self, at: "_csrf"),
                  csrf == request.session.data["csrf.image-editor"] else {
                throw Abort(.forbidden, reason: "Invalid form token. Please reload the editor and try again.")
            }
            try await request.commands.gallery.delete(imageID)
            return request.redirect(to: "/gallery")
        } catch {
            return try await recoverEditor(
                error: error,
                imageID: imageID,
                request: request
            )
        }
    }
    
    @Sendable
    private func editImage(_ request: Request) async throws -> Response {
        guard let imageID = request.parameters.get("imageID", as: ImageID.self) else {
            throw Abort(.badRequest, reason: "Missing image ID")
        }
        do {
            let payload = try request.content.decode(ImageEditPayload.self)
            guard let submittedCSRF = payload._csrf, submittedCSRF == request.session.data["csrf.image-editor"] else {
                // A signed-out user (e.g. expired session) has no valid token either: ask them to sign in.
                throw request.auth.has(User.self)
                    ? Abort(.forbidden, reason: "Invalid form token. Please reload the editor and try again.")
                    : Abort(.unauthorized)
            }
            let input = EditImageInput(imageID: imageID, alt: payload.alt)
            _ = try await request.commands.gallery.edit(input)
            request.session.data["csrf.image-editor"] = nil
            return request.redirect(to: "/gallery/\(imageID)")
        } catch {
            return try await recoverEditor(
                error: error,
                imageID: imageID,
                request: request
            )
        }
    }

    @Sendable
    private func fetchResource(_ req: Request) async throws -> Response {
        guard let key = req.parameters.get("key", as: String.self) else {
            throw Abort(.badRequest, reason: "Invalid image key")
        }
        let resource = try await req.commands.gallery.resource(key)
        
        let res = Response(status: .ok, body: .init(data: resource.data))
        res.headers.contentType = resource.mediaType
        res.headers.replaceOrAdd(
            name: .contentLength,
            value: "\(resource.contentLenght)"
        )
        
        let etag = SHA256.hash(data: resource.data)
            .compactMap { String(format: "%02x", $0) }
            .joined()
        
        if req.headers.first(name: .ifNoneMatch) == etag {
            let notModified = Response(status: .notModified)
            sandbox(notModified)
            return notModified
        }
        
        res.headers.replaceOrAdd(name: .eTag, value: etag)
        res.headers.replaceOrAdd(name: .cacheControl, value: "public, max-age=31536000, immutable")
        sandbox(res)
        
        return res
    }

    /// An SVG opened directly is a page on this site, and could run scripts as the person who opened it.
    /// Images in `<img>` never run scripts, so pages aren't affected.
    private func sandbox(_ response: Response) {
        response.headers.replaceOrAdd(name: .xContentTypeOptions, value: "nosniff")
        response.headers.replaceOrAdd(
            name: .contentSecurityPolicy,
            value: "default-src 'none'; style-src 'unsafe-inline'; img-src data:; sandbox"
        )
    }

    @Sendable
    private func upload(_ req: Request) async throws -> Response {
        let payload = try req.content.decode(ImageUploadPayload.self)
        let image = try await req.commands.gallery.add(AddImageInput(payload: payload))
        let alt = image.alt ?? image.key
        return Response(markdown: "![\(alt)](\(req.origin)\(image.path))")
    }

    @Sendable
    private func recoverEditor(
        error: Error,
        imageID: ImageID,
        request: Request
    ) async throws -> Response {
        let image = try await request.commands.gallery.fetch(imageID, for: .write)
        let model = ImageEditorViewModel(
            _csrf: UUID().uuidString,
            error: error.localizedDescription,
            image: ImageViewModel(
                imageID: imageID,
                image: image
            ),
            submit: Form.Submit(
                action: "/gallery/\(imageID)/edit",
                label: "Save"
            )
        )
        let view = try await Template.imageEditor.render(model, with: request.view)
        let response = try await view.encodeResponse(for: request)
        request.session.data["csrf.image-editor"] = model._csrf
        return response
    }
}

extension Response {
    convenience init(markdown: String) {
        self.init(status: .ok)
        headers.contentType = .plainText
        body = Body(string: markdown)
    }
}

private extension Request {

    /// The address the site was opened at. Only for links in Markdown: posts are also read in feeds,
    /// where a relative link leads nowhere. Everything else uses `Image.path`.
    var origin: String {
        let isSecure = application.http.server.configuration.tlsConfiguration != nil
        let scheme = headers.first(name: .xForwardedProto) ?? (isSecure ? "https" : "http")
        return "\(scheme)://\(headers.first(name: .host) ?? "localhost")"
    }
}
