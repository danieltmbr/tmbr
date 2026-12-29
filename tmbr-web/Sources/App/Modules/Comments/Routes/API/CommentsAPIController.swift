import Vapor
import WebAuth
import Fluent
import WebCore
import TmbrCore
import Foundation

struct CommentsAPIController: RouteCollection {

    func boot(routes: RoutesBuilder) throws {
        // GET|POST /api/posts/:postID/comments
        let postComments = routes.grouped("api", "posts", ":postID", "comments")
        postComments.get { req in try await list(req, target: postTarget(req)) }
        postComments.post { req in try await create(req, target: postTarget(req)) }

        // GET|POST /api/catalogue/item/:previewID/comments
        let itemComments = routes.grouped("api", "catalogue", "item", ":previewID", "comments")
        itemComments.get { req in try await list(req, target: catalogueItemTarget(req)) }
        itemComments.post { req in try await create(req, target: catalogueItemTarget(req)) }

        let comments = routes.grouped("api", "comments")

        // GET /api/comments/pending — moderation queue (admin)
        comments.get("pending") { req async throws -> [CommentResponse] in
            let viewerID = req.auth.get(User.self)?.id
            return try await req.commands.comments.pending().map {
                try CommentResponse(comment: $0, viewerID: viewerID)
            }
        }

        // PATCH /api/comments/:commentID
        comments.patch(":commentID") { req async throws -> CommentResponse in
            let payload = try req.content.decode(CommentPayload.self)
            let comment = try await req.commands.comments.edit(
                EditCommentInput(id: try commentID(req), body: payload.body)
            )
            return try CommentResponse(comment: comment, viewerID: req.auth.get(User.self)?.id)
        }

        // DELETE /api/comments/:commentID
        comments.delete(":commentID") { req async throws -> HTTPStatus in
            _ = try await req.commands.comments.delete(try commentID(req))
            return .noContent
        }

        // POST /api/comments/:commentID/moderate
        comments.post(":commentID", "moderate") { req async throws -> CommentResponse in
            let payload = try req.content.decode(CommentModerationPayload.self)
            let comment = try await req.commands.comments.moderate(
                ModerateCommentInput(id: try commentID(req), status: payload.status)
            )
            return try CommentResponse(comment: comment, viewerID: req.auth.get(User.self)?.id)
        }
    }

    // MARK: - Handlers

    private func list(_ req: Request, target: CommentTarget) async throws -> PageResult<CommentResponse> {
        let pageQuery = try req.query.decode(PageQuery.self)
        let page = PageInput(
            since: pageQuery.since,
            before: pageQuery.cursorDate,
            limit: min(max(pageQuery.limit, 1), 100)
        )
        let comments = try await req.commands.comments.list(ListCommentsInput(target: target, page: page))
        let viewerID = req.auth.get(User.self)?.id
        return try PageResult(from: comments, limit: page.limit) {
            try CommentResponse(comment: $0, viewerID: viewerID)
        }
    }

    private func create(_ req: Request, target: CommentTarget) async throws -> Response {
        let payload = try req.content.decode(CommentPayload.self)
        let comment = try await req.commands.comments.create(
            CreateCommentInput(target: target, body: payload.body)
        )
        let response = try CommentResponse(comment: comment, viewerID: req.auth.get(User.self)?.id)
        return try await response.encodeResponse(status: .created, for: req)
    }

    // MARK: - Parameters

    private func postTarget(_ req: Request) throws -> CommentTarget {
        guard let postID = req.parameters.get("postID", as: PostID.self) else {
            throw Abort(.badRequest, reason: "Invalid post ID")
        }
        return .post(postID)
    }

    private func catalogueItemTarget(_ req: Request) throws -> CommentTarget {
        guard let previewID = req.parameters.get("previewID", as: PreviewID.self) else {
            throw Abort(.badRequest, reason: "Invalid catalogue item ID")
        }
        return .catalogueItem(previewID)
    }

    private func commentID(_ req: Request) throws -> CommentID {
        guard let id = req.parameters.get("commentID", as: CommentID.self) else {
            throw Abort(.badRequest, reason: "Invalid comment ID")
        }
        return id
    }
}
