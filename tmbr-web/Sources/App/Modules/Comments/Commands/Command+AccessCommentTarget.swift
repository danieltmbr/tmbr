import Foundation
import Vapor
import WebCore
import Fluent
import WebAuth
import TmbrCore

/// Checks that the current viewer may read (`.read`) or comment on (`.write`) a target,
/// and returns the target's owner: the post's author or the catalogue item's owner.
///
/// - Posts: uses the post access permission; commenting additionally requires a published post.
/// - Catalogue items: uses the preview access permission; shallow (promotable) items have no comments.
struct AccessCommentTargetCommand: Command {

    typealias Input = FetchParameters<CommentTarget>

    typealias Output = UserID

    private let database: Database

    private let postAccess: BasePermissionResolver<Post>

    private let previewAccess: BasePermissionResolver<Preview>

    init(
        database: Database,
        postAccess: BasePermissionResolver<Post>,
        previewAccess: BasePermissionResolver<Preview>
    ) {
        self.database = database
        self.postAccess = postAccess
        self.previewAccess = previewAccess
    }

    func execute(_ params: FetchParameters<CommentTarget>) async throws -> UserID {
        switch params.itemID {
        case .post(let postID):
            guard let post = try await Post.find(postID, on: database) else {
                throw Abort(.notFound, reason: "Post not found")
            }
            try await postAccess.grant(post)
            if params.reason == .write, post.state != .published {
                throw Abort(.forbidden, reason: "Comments are only open on published posts.")
            }
            return post.$author.id

        case .catalogueItem(let previewID):
            guard let preview = try await Preview.query(on: database)
                .filter(\.$id == previewID)
                .with(\.$catalogueCategory)
                .first()
            else {
                throw Abort(.notFound, reason: "Catalogue item not found")
            }
            try await previewAccess.grant(preview)
            if preview.catalogueCategory?.kind.isShallow == true {
                throw Abort(.badRequest, reason: "This item can't have comments.")
            }
            return preview.ownerID
        }
    }
}

extension CommandFactory<FetchParameters<CommentTarget>, UserID> {

    static var accessCommentTarget: Self {
        CommandFactory { request in
            AccessCommentTargetCommand(
                database: request.commandDB,
                postAccess: request.permissions.posts.access,
                previewAccess: request.permissions.previews.access
            )
            .logged(logger: request.logger)
        }
    }
}
