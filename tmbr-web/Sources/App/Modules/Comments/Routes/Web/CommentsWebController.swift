import Vapor
import WebAuth
import WebCore
import TmbrCore
import Foundation

struct CommentsWebController: RouteCollection {

    func boot(routes: RoutesBuilder) throws {
        routes.post("posts", ":postID", "comments") { req in
            guard let postID = req.parameters.get("postID", as: PostID.self) else {
                throw Abort(.badRequest, reason: "Invalid post ID")
            }
            return try await create(req, target: .post(postID))
        }
        routes.post("catalogue", "item", ":previewID", "comments") { req in
            guard let previewID = req.parameters.get("previewID", as: PreviewID.self) else {
                throw Abort(.badRequest, reason: "Invalid catalogue item ID")
            }
            return try await create(req, target: .catalogueItem(previewID))
        }

        routes.post("comments", "display-name", use: setDisplayName)
        routes.get("comments", "pending", page: .pendingComments)
        routes.post("comments", ":commentID", "edit", use: edit)
        routes.post("comments", ":commentID", "delete", use: delete)
        routes.post("comments", ":commentID", "moderate", use: moderate)
    }

    // MARK: - Handlers

    private func create(_ req: Request, target: CommentTarget) async throws -> Response {
        let payload = try req.content.decode(CommentFormPayload.self)
        try verify(payload._csrf, on: req)
        let section = target.webPath
        // Honeypot filled in: pretend it worked, store nothing.
        if let website = payload.website, !website.isEmpty {
            return req.redirect(to: "\(section)#comments")
        }
        do {
            let comment = try await req.commands.comments.create(
                CreateCommentInput(target: target, body: payload.body)
            )
            return req.redirect(to: "\(section)#comment-\(try comment.requireID().uuidString)")
        } catch {
            req.session.data[CommentSectionViewModel.errorKey] = message(for: error)
            req.session.data[CommentSectionViewModel.draftKey] = payload.body
            return req.redirect(to: "\(section)#comment-form")
        }
    }

    @Sendable
    private func edit(_ req: Request) async throws -> Response {
        let payload = try req.content.decode(CommentFormPayload.self)
        try verify(payload._csrf, on: req)
        let comment = try await req.commands.comments.edit(
            EditCommentInput(id: try commentID(req), body: payload.body)
        )
        let id = try comment.requireID().uuidString
        return req.redirect(to: "\(try comment.requireTarget().webPath)#comment-\(id)")
    }

    @Sendable
    private func delete(_ req: Request) async throws -> Response {
        struct DeleteForm: Content { let _csrf: String? }
        let payload = try req.content.decode(DeleteForm.self)
        try verify(payload._csrf, on: req)
        let target = try await req.commands.comments.delete(try commentID(req))
        return req.redirect(to: "\(target.webPath)#comments")
    }

    @Sendable
    private func moderate(_ req: Request) async throws -> Response {
        let payload = try req.content.decode(ModerationFormPayload.self)
        try verify(payload._csrf, on: req)
        guard let status = CommentStatus(rawValue: payload.status) else {
            throw Abort(.badRequest, reason: "Unknown status")
        }
        _ = try await req.commands.comments.moderate(
            ModerateCommentInput(id: try commentID(req), status: status)
        )
        return req.redirect(to: localPath(payload.returnPath) ?? "/comments/pending")
    }

    @Sendable
    private func setDisplayName(_ req: Request) async throws -> Response {
        let payload = try req.content.decode(DisplayNameFormPayload.self)
        try verify(payload._csrf, on: req)
        let destination = localPath(payload.returnPath) ?? "/"
        do {
            _ = try await req.commands.auth.displayName(payload.displayName)
        } catch {
            req.session.data[CommentSectionViewModel.errorKey] = message(for: error)
        }
        return req.redirect(to: destination)
    }

    // MARK: - Helpers

    private func verify(_ token: String?, on req: Request) throws {
        guard let token, token == req.session.data[CommentSectionViewModel.csrfKey] else {
            throw Abort(.forbidden, reason: "Invalid form token. Please reload the page and try again.")
        }
    }

    private func commentID(_ req: Request) throws -> CommentID {
        guard let id = req.parameters.get("commentID", as: CommentID.self) else {
            throw Abort(.badRequest, reason: "Invalid comment ID")
        }
        return id
    }

    /// Only same-site paths, so the form can't be used as an open redirect.
    private func localPath(_ path: String?) -> String? {
        guard let path, path.hasPrefix("/"), !path.hasPrefix("//"), !path.contains("\\") else {
            return nil
        }
        return path
    }

    private func message(for error: Error) -> String {
        guard let abort = error as? AbortError else {
            return "Something went wrong. Please try again."
        }
        switch abort.status {
        case .unauthorized:
            return "Please sign in to comment."
        case .badRequest, .forbidden, .tooManyRequests:
            return abort.reason
        case .notFound:
            return "This page isn't available any more."
        default:
            return "Something went wrong. Please try again."
        }
    }
}
