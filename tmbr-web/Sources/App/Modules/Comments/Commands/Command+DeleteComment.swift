import Foundation
import Vapor
import WebCore
import Fluent
import WebAuth
import TmbrCore

extension Command where Self == PlainCommand<CommentID, CommentTarget> {

    /// Deletes a comment and returns the target it was on, so callers can navigate back to it.
    static func deleteComment(
        database: Database,
        access: CommandResolver<FetchParameters<CommentTarget>, UserID>,
        permission: AuthPermissionResolver<CommentOwnership>
    ) -> Self {
        PlainCommand { commentID in
            guard let comment = try await Comment.find(commentID, on: database) else {
                throw Abort(.notFound, reason: "Comment not found")
            }
            let target = try comment.requireTarget()
            // If the viewer can't see the target any more, they can't act as its owner either.
            let ownerID = try? await access(target, for: .read)
            try await permission.grant((comment, ownerID))
            try await comment.delete(on: database)
            return target
        }
    }
}

extension CommandFactory<CommentID, CommentTarget> {

    static var deleteComment: Self {
        CommandFactory { request in
            .deleteComment(
                database: request.commandDB,
                access: request.commands.comments.access,
                permission: request.permissions.comments.delete
            )
            .logged(name: "Delete Comment", logger: request.logger)
        }
    }
}
