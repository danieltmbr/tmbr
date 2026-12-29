import Foundation
import Vapor
import WebCore
import Fluent
import WebAuth
import TmbrCore

struct ModerateCommentInput: Sendable {

    let id: CommentID

    let status: CommentStatus

    init(id: CommentID, status: CommentStatus) {
        self.id = id
        self.status = status
    }
}

extension Command where Self == PlainCommand<ModerateCommentInput, Comment> {

    static func moderateComment(
        database: Database,
        permission: AuthPermissionResolver<Comment>
    ) -> Self {
        PlainCommand { input in
            guard let comment = try await Comment.find(input.id, on: database) else {
                throw Abort(.notFound, reason: "Comment not found")
            }
            try await permission.grant(comment)
            comment.status = input.status
            try await comment.save(on: database)
            try await comment.$author.load(on: database)
            return comment
        }
    }
}

extension CommandFactory<ModerateCommentInput, Comment> {

    static var moderateComment: Self {
        CommandFactory { request in
            .moderateComment(
                database: request.commandDB,
                permission: request.permissions.comments.moderate
            )
            .logged(name: "Moderate Comment", logger: request.logger)
        }
    }
}
